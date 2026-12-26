class_name Minstrel
extends Helper
## Plays the gęśle and does not fight. People of the same side in the circle of the song hit
## faster; the storyteller's song also protects them, the skomorokh's makes them run. The songs
## of several musicians do not add up (World._sing()).

var _notes: Notes


func setup(game_world: World, unit_def: UnitDef, at: Vector2, owner: int, rng: RandomNumberGenerator, look := "", given_name := "") -> void:
	super.setup(game_world, unit_def, at, owner, rng, look, given_name)
	_notes = Notes.new()
	_notes.z_index = 5
	add_child(_notes)


## Standing still, a musician always plays.
func is_playing() -> bool:
	return not dead and not is_walking() and act_time < 0.0


## Everybody who hears the song now, without the musician.
func listeners() -> int:
	var n := 0
	for u in world.units:
		n += int(u != self and world.hears(u, self))
	return n


func _has_own_ideas() -> bool:
	return World.is_village(owner_id)


## Useful things on the ground, and back to the old place. The rest is music.
func _idle_think() -> void:
	if order == Order.NONE and post == null:
		_look_for_errand()


## A blow does not stop the music: the others deal with it.
func _on_hurt(_attacker: Node2D) -> void:
	pass


# --- presentation -------------------------------------------------------------

func _process(delta: float) -> void:
	super._process(delta)
	_notes.playing = is_playing() and post == null and not world.paused and not world.finished


func _draw() -> void:
	if selected and not dead and post == null:
		_draw_circle(def.song_radius, Color(0.45, 0.85, 0.8))
	super._draw()


func status_text() -> String:
	return super.status_text() + "\n" + Unit.song_text("HUD_SONG", def.song_rate, def.song_guard, def.song_pace) + "\n" + tr("HUD_LISTENERS") % listeners()
