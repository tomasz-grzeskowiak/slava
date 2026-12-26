extends "res://tests/test_case.gd"
## The picture around the game: hours of the day, lamps, roofs, the first screen, the camera. The
## most important rule: none of it may change the game.

const MEADOW := "res://data/maps/meadow_01.json"
## How many colours every land has.
const COLOURS := {"grass": 3, "wood": 2, "soil": 3, "water": 4, "stone": 2, "sand": 2, "crop": 2, "petal": 3}


func _world(setup: MatchSetup) -> World:
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	w.start(setup)
	return w


func _with_scenery(w: World) -> Scenery:
	var camera := RtsCamera.new()
	camera.edge_scroll = false
	w.add_child(camera)
	camera.make_current()
	var scenery := Scenery.new()
	w.add_child(scenery)
	scenery.setup(w, camera)
	return scenery


func test_scenery_does_not_touch_the_game() -> void:
	var prints := []
	for with_scenery in [false, true]:
		var w := _world(MatchSetup.skirmish(MapMenu.maps()[3], [MatchSetup.Level.HARD], true, 11))
		var parts := []
		if with_scenery:
			parts = [_with_scenery(w)]
			parts += parts[0].get_children() + w.burns.get_children().filter(func(n): return n is Tracks)
			check(parts.size() >= 8, "all of the scenery is there: %d" % parts.size())
		for i in 1200:
			w.tick(World.STEP)
			if i % 6 == 0:
				for part: Node in parts:
					if part.has_method(&"_process"):
						part._process(0.2)
		w.destroy_building(w.buildings[0])
		for i in 60:
			w.tick(World.STEP)
		prints.append(w.fingerprint())
	check_eq(prints[0], prints[1], "the same game with and without scenery")


func test_the_hours_go_round() -> void:
	check_eq(Daylight.hour_at(0.0), Daylight.START, "a game begins in the morning")
	check(absf(Daylight.hour_at(Daylight.DAY * 3.0) - Daylight.START) < 0.001, "and every day is the same")
	var last := Daylight.light_at(1.0)
	var first := Daylight.light_at(0.0)
	check(last[0].is_equal_approx(first[0]) and is_equal_approx(last[1], first[1]), "midnight has no jump")
	var before := first
	for i in range(1, 501):
		var now := Daylight.light_at(i / 500.0)
		check(absf(now[1] - before[1]) < 0.03 and absf(now[0].r - before[0].r) < 0.03, "the light changes slowly at %.3f" % (i / 500.0))
		check(now[0].get_luminance() > 0.6, "it is never dark, at %.3f" % (i / 500.0))
		before = now
	check(Daylight.light_at(0.8)[3] > 0.9 and Daylight.light_at(0.35)[3] == 0.0, "lamps burn at night only")


func test_every_house_has_a_roof_and_lamps() -> void:
	for id in Library.building_ids():
		var def := Library.building(id)
		if def.recruits.is_empty() and id != &"apiary":
			continue
		for front in def.sides():
			var picture := def.picture(front)
			var size := Library.texture(picture).get_size()
			var roof := Library.roof(picture)
			check(id == &"apiary" or roof.size() == 4, "%s has a roof" % picture)
			for p in roof:
				check(Rect2(Vector2.ZERO, size).grow(1.0).has_point(p), "the roof of %s lies in its picture" % picture)
			if roof.size() == 4:
				check(roof[0].x < roof[1].x and roof[3].x < roof[2].x and roof[0].y < roof[3].y and roof[1].y < roof[2].y, "%s: ridge above the eaves, left before right" % picture)
	var points: Dictionary = Lamps.points()
	for picture: String in points:
		if picture == "_note":
			continue
		for p: Array in points[picture]:
			check(Lamps.KINDS.has(p[2]), "%s: %s is a kind of light" % [picture, p[2]])
			check(Rect2(Vector2.ZERO, Library.texture(picture).get_size()).has_point(Vector2(p[0], p[1])), "a light of %s lies in its picture" % picture)


func test_every_land_says_how_it_lives() -> void:
	var looks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/looks.json"))
	for id: String in looks:
		if id == "_note":
			continue
		var look: Dictionary = looks[id]
		check(look["falling"] in ["", "snow", "leaves", "petals", "seeds"], "%s: %s falls" % [id, look["falling"]])
		check(look["birds"] == "" or Wildlife.BIRDS.has(look["birds"]), "%s: %s fly" % [id, look["birds"]])
		check(look["sky"] == "" or Daylight.FIXED.has(look["sky"]), "%s: the sky %s" % [id, look["sky"]])
		check(look["shore"].size() == 3 and look["growth"] > 0.0 and look["clouds"] >= 0.0, "%s: numbers" % id)
		for part: String in COLOURS:
			var wrong: Array = look[part].filter(func(c): return not Color.html_is_valid(c))
			check(look[part].size() == COLOURS[part] and wrong.is_empty(), "%s: %d colours of %s" % [id, COLOURS[part], part])
		check(look["bits"] in Undergrowth.SEASONS and look["stones"] <= 1.0 and look["brush"] > 0.0, "%s: what grows on the ground" % id)


## Flowers mark the places for an apiary and roads must be seen, so nothing may confuse them.
func test_small_plants_do_not_mislead() -> void:
	for path in MapMenu.maps():
		var map := MapData.load_file(path)
		var small := Undergrowth.new(map, LandView.look_of(map))
		var on_roads := 0
		var on_beds := 0
		var lone_flowers := 0
		for thing: Array in small.things():
			var at := Iso.world_to_grid(thing[0])
			var c := Vector2i(at.floor())
			if not map.in_bounds(c):
				continue
			on_roads += int(map.is_road(c) and thing[1] >= Undergrowth.STONES)
			on_beds += int(map.is_flower_meadow(c) and thing[1] >= Undergrowth.STONES)
			if thing[1] == Undergrowth.FLOWERS:
				var woods := false
				for y in range(-1, 2):
					for x in range(-1, 2):
						var near := c + Vector2i(x, y)
						woods = woods or map.in_bounds(near) and map.terrain_at(near) in [MapData.Terrain.FOREST, MapData.Terrain.THICKET]
				lone_flowers += int(not woods)
		check(small.count() > 1000, "%s: there are small plants and stones: %d" % [map.id, small.count()])
		check_eq([on_roads, on_beds, lone_flowers], [0, 0, 0], "%s: plants on roads, plants on flower meadows, flowers away from the woods" % map.id)
		small.free()


func test_the_village_behind_the_menu_can_be_loaded() -> void:
	var state := Snapshot.from_bytes(FileAccess.get_file_as_bytes(TitleScene.VILLAGE))
	check(not state.is_empty(), "the file is a saved game of this version")
	if state.is_empty():
		return
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	Snapshot.restore(w, state)
	var houses := w.buildings.filter(func(b): return b.owner_id == World.PLAYER and World.is_house(b))
	check(houses.size() >= 8 and w.units.size() > 30, "a big village: %d houses, %d people and cows" % [houses.size(), w.units.size()])
	var before := w.time
	run_world(w, 5.0)
	check(w.time > before and not w.finished, "it goes on living")


func test_the_look_is_complete() -> void:
	for id: String in Carving.POINTERS:
		check(Carving.picture(id) != null and Carving.picture(id).get_width() <= 64, "pointer %s" % id)
	for kind in ResourceBank.KINDS:
		var icon := ResourceIcon.new()
		icon.kind = kind
		add_node(icon)
		icon.notification(CanvasItem.NOTIFICATION_DRAW)
	var theme := Carving.theme()
	for state in ["normal", "hover", "pressed", "disabled"]:
		check(theme.get_stylebox(state, "Button") is StyleBoxTexture, "button %s" % state)
	check(theme.get_stylebox("pressed", "Button").get_minimum_size() == theme.get_stylebox("normal", "Button").get_minimum_size(), "a button keeps its size when pressed")


func test_the_heading_font_has_every_sign_we_use() -> void:
	var font := Carving.theme().get_font("font", Carving.HEADING)
	check(font.get_font_name() == "Bona Nova", "headings are in Bona Nova")
	var missing := {}
	for path in ["res://translations/ui.csv", "res://data/names.json", "res://data/characters.json"]:
		for sign in FileAccess.get_file_as_string(path):
			if sign.unicode_at(0) > 32 and not font.has_char(sign.unicode_at(0)):
				missing[sign] = path
	check(missing.is_empty(), "missing signs: %s" % missing)


func test_the_camera_glides_only_for_a_player() -> void:
	var w := _world(MatchSetup.mission(MEADOW))
	var camera := RtsCamera.new()
	camera.edge_scroll = false
	camera.bounds = w.world_bounds()
	w.add_child(camera)
	camera.make_current()
	camera._zoom_at(1.2, Vector2(100, 100))
	check(is_equal_approx(camera.zoom.x, 1.2), "at once in a demo")
	camera.smooth = true
	camera._zoom_at(1.2, Vector2(100, 100))
	check(is_equal_approx(camera.zoom.x, 1.2), "not yet")
	camera._process(1.0 / 60.0)
	check(camera.zoom.x > 1.2 and camera.zoom.x < 1.43, "on the way: %.3f" % camera.zoom.x)
	for i in 60:
		camera._process(1.0 / 60.0)
	check(is_equal_approx(camera.zoom.x, 1.44), "there after a second: %.3f" % camera.zoom.x)
	camera.shake(5.0)
	for i in 60:
		camera._process(1.0 / 60.0)
	check(camera.offset.length() < 0.01, "a shake ends where it began: %s" % camera.offset)
