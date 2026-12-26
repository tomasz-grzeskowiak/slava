extends Node
## Entry point: the choice of maps, then the world, camera, selection and HUD of a mission.
##
## Command-line options (after `--`):
##   --map=res://data/maps/map_01.json      start this mission at once, without the menu
##   --rivals=easy,normal,hard              a skirmish there against these computer players
##   --chapter=meadow                       this mission of the campaign; --story=1 keeps its story open
##   --menu=1 --page=1                      with --screenshot: a page of the menu
##   --bandits=1  --fog=1  --seed=5  --me=normal   its rules; a computer also plays the first village
##   --locale=en                            interface language (default pl)
##   --advance=60                           simulate N seconds before showing
##   --screenshot=path.png                  save one frame and quit (without --map: the small
##                                          map meadow_01, or the menu with --menu=1)
##   --hour=0.8                             the hour of the day in the picture, see Daylight
##   --camera=x,y  --zoom=1.0               camera point (grid) and zoom
##   --select=woodcutters_hut               select the first such building or unit
##   --demo=select_move|build|apiary|promote|attack   with --screenshot: drive the game with real mouse events
##   --net=host|127.0.0.1                   a game over the network, see scripts/debug/net_demo.gd
##   --wait=3                               seconds the demo waits before the screenshot

const DEFAULT_MAP := "res://data/maps/meadow_01.json"
## The maps are large: a wider view shows the pasture and the way out of it.
const START_ZOOM := 0.75
const AUTOSAVE := 180.0  # seconds of the game between two saves
const AUTOSAVE_ON_A_PAGE := 60.0  # a page does not tell the game that it is being closed

var world: World
var camera: RtsCamera
var selection: SelectionController
var hud: Hud
var sound: SoundBoard
var _args := {}
var _saved_at := 0.0
## The game to play after the scene loads again; null = show the menu.
static var _next: MatchSetup
## The state it goes on from, or {} for a new game; see Snapshot.
static var _next_state := {}
static var _next_view := {}  # and what was on the screen then, see _view()
## A demo that goes from one scene to the next meets the same command line there.
static var _picture_taken := false
static var _started := false  # the command line counts only for the first scene
static var _page := -1  # of the menu that comes next, -1 for its first screen


func _ready() -> void:
	_args = _parse_args()
	InputSetup.register()
	Carving.set_pointers()
	if Browser.here:
		Browser.fit(get_window())
	if not get_tree().node_added.is_connected(Carving.on_node_added):  # the scene is loaded again for every game
		get_tree().node_added.connect(Carving.on_node_added)
	Daylight.held = float(_args.get("hour", "-1"))
	if _args.has("screenshot"):
		MapMenu.quiet = true
		SaveFile.folder = "user://saves_demo"
		Settings.path = "user://settings_demo.cfg"  # a demo leaves the player's choices alone
	TranslationServer.set_locale(_args.get("locale", "pl"))
	var path: String = _args.get("map", "")
	if path == "" and _args.has("screenshot") and not (_args.has("menu") or _args.has("net")):
		path = DEFAULT_MAP
	if _next == null and _args.has("chapter") and not _started:
		_next = Campaign.setup_for(_args["chapter"])
	elif _next == null and path != "" and not _started and not _args.has("net"):
		_next = _setup_from_args(path)
	_started = true
	if _next != null:
		if Browser.here:
			await _get_ready()
		_start(_next, _next_state, _next_view)
		return
	var menu := MapMenu.new()
	menu.chosen.connect(func(setup): _play(setup))
	menu.resumed.connect(_load)
	add_child(SoundBoard.new())
	if not _args.has("net"):
		add_child(TitleScene.new())
	add_child(menu)
	if _args.has("page"):
		_page = int(_args["page"])
	if _page >= 0:
		menu.open(_page)
		_page = -1
	if _args.has("net"):
		_hide_from_mouse()
		load("res://scripts/debug/net_demo.gd").meet(self, menu, _args)
	elif _args.has("screenshot"):
		_hide_from_mouse()
		_take_screenshot.call_deferred(String(_args["screenshot"]))


## On a web page: says that a game begins, because that takes the whole time of the page for a
## moment, and waits for the animals that are still being fetched.
func _get_ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var board := ColorRect.new()
	board.color = Color(0.09, 0.06, 0.045)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(board)
	var words := Hud.big_label("", 30, Hud.LINEN)
	words.theme = Carving.theme()
	words.theme_type_variation = Carving.HEADING
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layer.add_child(words)
	while not AnimalLibrary.missing().is_empty():
		words.text = tr("WEB_ANIMALS") % (AnimalLibrary.skins().size() - AnimalLibrary.missing().size()) + " / %d" % AnimalLibrary.skins().size()
		await get_tree().create_timer(0.2).timeout
	words.text = tr("WEB_GAME")
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	layer.queue_free()


## Loads the scene again with this game, or with the menu for null.
func _play(setup: MatchSetup, state := {}, view := {}) -> void:
	_next = setup
	_next_state = state
	_next_view = view
	World.set_speed(1)
	if setup == null:
		NetGame.close()
	get_tree().reload_current_scene()


## The game of the host in place of the one here, which has got out of step.
func _take_over(state: Dictionary) -> void:
	var view := _view()
	selection.set_selection([])
	hud.free()
	world.free()
	_start(MatchSetup.from_data(state["setup"]), state, view)


## What belongs to the person at the screen and not to the game: where they look, whom they have
## selected and which groups they have made.
func _view() -> Dictionary:
	var numbers := func(nodes: Array) -> Array: return nodes.filter(World.alive).map(func(n): return n.uid)
	var groups := {}
	for digit: int in selection.groups:
		groups[digit] = numbers.call(selection.groups[digit])
	return {"camera": camera.position, "zoom": camera.zoom, "selected": numbers.call(selection.selected), "groups": groups, "fog": world.fog.to_data() if world.fog != null else {}}


func _set_view(view: Dictionary) -> void:
	var things := func(numbers: Array) -> Array: return numbers.map(world.find_thing).filter(World.alive)
	camera.zoom = view["zoom"]
	camera.look_at_point(view["camera"])
	for digit: int in view["groups"]:
		selection.groups[digit] = things.call(view["groups"][digit])
	selection.set_selection(things.call(view["selected"]))
	if world.fog != null and not view["fog"].is_empty():
		world.fog.from_data(view["fog"])


# --- saved games -------------------------------------------------------------------------

func _save(slot := SaveFile.QUICK, wait := true) -> void:
	if world == null or world.finished or _is_net():
		return
	SaveFile.write(slot, world, _view(), wait)
	if slot == SaveFile.QUICK:
		hud.show_message(tr("MSG_SAVED"))


func _load(slot := SaveFile.QUICK) -> void:
	if _is_net():
		return
	var saved := SaveFile.read(slot)
	if saved.is_empty():
		if hud != null:
			hud.show_message(tr("MSG_NO_SAVE"))
		return
	_play(MatchSetup.from_data(saved["state"]["setup"]), saved["state"], saved["view"])


static func _is_net() -> bool:
	return is_instance_valid(NetGame.current) and NetGame.current.playing


## The game saves itself now and then, and when it is left in the middle.
func _process(_delta: float) -> void:
	if world != null and not _args.has("screenshot") and world.time - _saved_at > (AUTOSAVE_ON_A_PAGE if Browser.here else AUTOSAVE):
		_saved_at = world.time
		_save(SaveFile.AUTO, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _args.has("screenshot"):
		_save(SaveFile.AUTO)


func _exit_tree() -> void:
	SaveFile.finish()


## A game from the command line: a mission, or with --rivals a skirmish.
func _setup_from_args(path: String) -> MatchSetup:
	if not _args.has("rivals"):
		return MatchSetup.mission(path)
	var levels := Array(String(_args["rivals"]).split(",")).map(func(l): return MatchSetup.Level[String(l).to_upper()])
	var setup := MatchSetup.skirmish(path, levels, _args.has("bandits"), int(_args.get("seed", "698")))
	setup.fog = _args.has("fog")
	if _args.has("me"):  # a computer plays this village too
		setup.seats[0]["level"] = MatchSetup.Level[String(_args["me"]).to_upper()]
	return setup


func _start(setup: MatchSetup, state := {}, view := {}) -> void:
	world = World.new()
	world.name = "World"
	add_child(world)
	var net := NetGame.current if is_instance_valid(NetGame.current) and NetGame.current.playing else null
	if net != null:
		world.me = net.side_in(setup)
	if state.is_empty():
		world.start(setup)
	else:
		Snapshot.restore(world, state)
		world.start_camera = Iso.grid_to_world(world.mine().start) if setup.is_skirmish() else world.start_camera
	if net != null:
		net.attach(world)
		for connection in net.state_came.get_connections():
			net.state_came.disconnect(connection["callable"])
		net.state_came.connect(_take_over)

	camera = RtsCamera.new()
	camera.bounds = world.world_bounds()
	camera.keep_inside = world.map.has_frame()
	if camera.keep_inside:
		camera.zoom = Vector2.ONE * START_ZOOM
	world.add_child(camera)
	camera.make_current()
	camera.look_at_point(world.start_camera)
	camera.smooth = not _args.has("screenshot")

	if setup.fog:
		world.fog = FogOfWar.new()
		world.add_child(world.fog)
		world.fog.setup(world)
	var scenery := Scenery.new()
	world.add_child(scenery)
	scenery.setup(world, camera)
	sound = SoundBoard.new()
	world.add_child(sound)
	sound.bind(world, camera, world.fog)

	selection = SelectionController.new()
	selection.world = world
	selection.camera = camera
	world.add_child(selection)

	hud = Hud.new()
	add_child(hud)
	hud.bind(world, selection)
	hud.again_wanted.connect(func(): _play(setup))
	hud.maps_wanted.connect(func():
		_save(SaveFile.AUTO)
		_page = MapMenu.Page.CAMPAIGN if world.finished and setup.is_campaign() else -1
		_play(null))
	hud.mission_wanted.connect(func(id): _play(Campaign.setup_for(id)))
	hud.save_wanted.connect(func(): _save())
	hud.load_wanted.connect(func(): _load())
	world.game_over.connect(func(_won):
		if not _args.has("screenshot"):
			SaveFile.remove(SaveFile.AUTO))  # nothing left to go on with
	if not view.is_empty():
		_set_view(view)
	if world.quest != null:
		if state.is_empty() and (not _args.has("screenshot") or _args.has("story")):
			hud.tell_beginning()
		else:
			hud.say_again()
	_saved_at = world.time
	world.unit_spawned.connect(_on_unit_spawned)

	if _args.has("advance"):
		var seconds := float(_args["advance"])
		var step := 1.0 / 30.0
		for i in int(seconds / step):
			world.tick(step)
		for fx in world.effects.get_children():
			if not fx is Arrow:
				fx.free()  # floating texts from skipped time would pile up
		for n in world.entities.get_children():
			if n is Unit and n.dead and not n in world.units:  # who fell just now goes the usual way
				n.free()  # death animations of skipped time
		for u in world.units:
			u.view.animate(1.0)  # the pictures catch up with the skipped time
		world.terrain.catch_up()
	if _args.has("zoom"):
		camera.zoom = Vector2.ONE * float(_args["zoom"])
	if _args.has("camera"):
		var p: PackedStringArray = String(_args["camera"]).split(",")
		camera.look_at_point(Iso.grid_to_world(Vector2(float(p[0]), float(p[1]))))
	else:
		camera.look_at_point(camera.position)
	camera.panel_height = 200.0  # from now on the edge of the map can be moved out from under the panel
	if _args.has("select"):
		_select_first(StringName(_args["select"]))
	if _args.has("screenshot"):
		camera.edge_scroll = false
		_hide_from_mouse()
		_take_screenshot.call_deferred(String(_args["screenshot"]))


## The real mouse must not disturb a picture or a demo: it goes to the window below.
func _hide_from_mouse() -> void:
	get_window().unfocusable = true
	get_window().mouse_passthrough = true


func _take_screenshot(path: String) -> void:
	if _picture_taken:
		return
	_picture_taken = true
	if _args.has("net"):
		var player: Node = load("res://scripts/debug/net_demo.gd").new()
		player.main = self
		player._dice.seed = hash(_args["net"])
		add_child(player)
		await get_tree().create_timer(float(_args.get("play", "30"))).timeout
		print("%s: %d s played, %d people and cows, out of step %d times, %d frames a second" % [_args["net"], world.time, world.units.size(), NetGame.current.resyncs, Engine.get_frames_per_second()])
	if _args.has("demo"):
		var demo: Node = load("res://scripts/debug/input_demo.gd").new()
		add_child(demo)
		await demo.run(self)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(path)
	print("Saved screenshot ", path)
	get_tree().quit()


func _on_unit_spawned(unit: Unit) -> void:
	if unit.owner_id == world.me and not unit.def.is_animal:
		hud.show_message(tr("MSG_RECRUITED") % unit.display_name)


func _select_first(id: StringName) -> void:
	for b in world.buildings:
		if b.def.id == id:
			selection.set_selection([b])
			return
	for u in world.units:
		if u.def.id == id:
			selection.set_selection([u])
			return


func _parse_args() -> Dictionary:
	var out := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			var kv := arg.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1]
	return out
