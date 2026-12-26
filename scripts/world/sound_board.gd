class_name SoundBoard
extends Node2D
## Plays the sounds of the world at their places, what belongs to the screen, and the music.
## The files are made by tools/make_sounds.py.
##
## The world only says what can be heard and where (World.sounded). Here is decided whether it
## is heard: not from the fog, not too far away, and not twenty blows at the same moment.

const VOICES := 18
const HEARD_FROM := 1700.0   # pixels from the middle of the screen
const GAP := 0.07            # seconds between two sounds of the same kind
const FIGHT_LASTS := 9.0     # seconds after the last blow until the calm music comes back
const FIGHT_NEEDS := 3       # blows on our people within that time that start the war music
const CALM: Array[StringName] = [&"song_meadow", &"song_evening"]
const WAR := &"song_war"
const SILENT := -60.0
const BUSES := ["Sounds", "Music"]
const FOLDER := "res://assets/audio/"

static var _files: Dictionary = {}  # name -> its versions
static var _muted := false

var world: World
var camera: RtsCamera
var fog: FogOfWar

var _voices: Array[AudioStreamPlayer2D] = []
var _screen: AudioStreamPlayer
var _calm: AudioStreamPlayer
var _war: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _last: Dictionary = {}
var _clock := 0.0
var _blows: Array[float] = []
var _song := 0
var _rest := 4.0        # seconds until the next calm song
var _moo := 6.0


# --- volume -------------------------------------------------------------------------------

static func volume(bus: String) -> float:
	return Settings.get_value("volume_" + bus.to_lower(), 0.7 if bus == "Sounds" else 0.5)


static func set_volume(bus: String, value: float) -> void:
	Settings.set_value("volume_" + bus.to_lower(), value)
	_apply_volume()


## Returns whether it is quiet now.
static func toggle() -> bool:
	_muted = not _muted
	_apply_volume()
	return _muted


static func _apply_volume() -> void:
	for bus: String in BUSES:
		var at := AudioServer.get_bus_index(bus)
		if at < 0:
			at = AudioServer.bus_count
			AudioServer.add_bus(at)
			AudioServer.set_bus_name(at, bus)
		AudioServer.set_bus_volume_db(at, linear_to_db(maxf(0.0001, volume(bus))))
		AudioServer.set_bus_mute(at, _muted or volume(bus) <= 0.0)


static func sound(id: StringName) -> AudioStream:
	if not _files.has(id):
		var list: Array[AudioStream] = []
		if ResourceLoader.exists("%s%s.wav" % [FOLDER, id]):
			list.append(load("%s%s.wav" % [FOLDER, id]))
		while ResourceLoader.exists("%s%s_%d.wav" % [FOLDER, id, list.size() + 1]):
			list.append(load("%s%s_%d.wav" % [FOLDER, id, list.size() + 1]))
		if list.is_empty():
			push_error("No sound %s" % id)
		_files[id] = list
	return _files[id].pick_random() if not _files[id].is_empty() else null


# --- the world -----------------------------------------------------------------------------

func _ready() -> void:
	name = "SoundBoard"
	_apply_volume()
	_screen = _make_player("Sounds")
	_calm = _make_player("Music")
	_war = _make_player("Music")
	_war.volume_db = SILENT
	_wind = _make_player("Sounds")
	get_tree().node_added.connect(_on_node_added)


func _make_player(bus: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


## Without a world only the music plays and the buttons click.
func bind(game_world: World, game_camera: RtsCamera, game_fog: FogOfWar) -> void:
	world = game_world
	camera = game_camera
	fog = game_fog
	for i in VOICES:
		var voice := AudioStreamPlayer2D.new()
		voice.bus = "Sounds"
		voice.max_distance = HEARD_FROM * 1.4
		voice.attenuation = 1.6
		voice.panning_strength = 0.7
		add_child(voice)
		_voices.append(voice)
	_wind.stream = sound(&"meadow")
	_wind.finished.connect(_wind.play)
	_wind.play()
	world.sounded.connect(hear)
	world.attacked.connect(_on_attacked)
	world.building_completed.connect(func(b: Building): if b.owner_id == world.me and not (b is Wall and not (b as Wall).is_gate()): tell(&"built"))
	world.building_destroyed.connect(func(b: Building): if b.constructed and not b is Wall: hear(&"collapse", b.position))
	world.unit_died.connect(func(u: Unit): hear(&"moo" if u.def.is_animal else &"fall", u.position))
	world.unit_promoted.connect(func(u: Unit): if u.owner_id == world.me: tell(&"promote"))
	world.unit_spawned.connect(func(u: Unit): if u.owner_id == world.me and world.time > 1.0: tell(&"moo" if u.def.is_animal else &"ready"))
	world.milk_delivered.connect(func(at: Vector2, _amount: int): hear(&"milk", at))
	world.raid_started.connect(func(_wave: int): tell(&"war_horn"))
	world.game_over.connect(_on_game_over)


## Something can be heard at a point of the map.
func hear(id: StringName, at: Vector2) -> void:
	if _clock - _last.get(id, -1.0) < GAP or at.distance_to(camera.position) > HEARD_FROM / camera.zoom.x:
		return
	if fog != null and not fog.sees_point(at):
		return
	for voice in _voices:
		if not voice.playing:
			_last[id] = _clock
			voice.stream = sound(id)
			voice.position = at
			# From high above everything is farther away.
			voice.volume_db = linear_to_db(clampf(camera.zoom.x * 1.2, 0.35, 1.0))
			voice.pitch_scale = randf_range(0.94, 1.06)
			voice.play()
			return


## A sound that belongs to the screen: it is as loud wherever the camera is.
func tell(id: StringName) -> void:
	if _clock - _last.get(id, -1.0) < GAP * 2.0 or not _screen.is_inside_tree():
		return  # the last click closes this screen
	_last[id] = _clock
	_screen.stream = sound(id)
	_screen.play()


func _on_attacked(node: Node2D) -> void:
	if node.owner_id != world.me:
		return
	_blows.append(_clock)


func _on_game_over(won: bool) -> void:
	_blows.clear()
	_calm.stop()
	_rest = 14.0
	tell(&"victory" if won else &"defeat")


## Every button clicks, wherever it is made.
func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta(&"clicks"):
		node.set_meta(&"clicks", true)
		node.pressed.connect(tell.bind(&"click"))


# --- music ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	if world != null and world.paused:
		return
	while not _blows.is_empty() and _clock - _blows[0] > FIGHT_LASTS:
		_blows.pop_front()
	var fighting := _blows.size() >= FIGHT_NEEDS or (_war.playing and not _blows.is_empty())
	_mix(delta, fighting)
	_rest -= delta if not _calm.playing and not fighting else 0.0
	if _rest <= 0.0 and not _calm.playing:
		_calm.stream = sound(CALM[_song % CALM.size()])
		_song += 1
		_rest = randf_range(10.0, 25.0)  # silence between two songs is a part of it too
		_calm.play()
	if world != null:
		_moo -= delta
		if _moo <= 0.0:
			_moo = randf_range(9.0, 22.0)
			_let_a_cow_moo()


func _mix(delta: float, fighting: bool) -> void:
	if fighting and not _war.playing:
		_war.stream = sound(WAR)
		_war.play()
	_war.volume_db = move_toward(_war.volume_db, 0.0 if fighting else SILENT, delta * (60.0 if fighting else 14.0))
	_calm.volume_db = move_toward(_calm.volume_db, SILENT if fighting else 0.0, delta * (30.0 if fighting else 14.0))
	if _war.playing and _war.volume_db <= SILENT:
		_war.stop()


func _let_a_cow_moo() -> void:
	var near := world.units.filter(func(u): return u is Cow and not u.dead and u.position.distance_to(camera.position) < HEARD_FROM * 0.6)
	if not near.is_empty():
		hear(&"moo", near.pick_random().position)
