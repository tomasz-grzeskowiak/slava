extends "res://tests/test_case.gd"
## The ready-made people of the village, the clothes that tell trades apart, and the enemy's look.

const FIELD := Vector2(21.5, 18.5)
const TRADES: Array[StringName] = [&"woodcutter", &"archer", &"warrior", &"spearman", &"shepherd", &"herbalist", &"priest", &"minstrel"]


func test_ten_characters_for_every_trade() -> void:
	var recruited := {}
	for id in Library.building_ids():
		for trainee: StringName in Library.building(id).recruits:
			if Library.unit(trainee) != null and not Library.unit(trainee).is_animal:
				recruited[trainee] = true
	check_eq(recruited.size(), TRADES.size(), "trades that a building recruits")
	var names := {}
	var cows: Array = JSON.parse_string(FileAccess.get_file_as_string(Library.NAMES))["cow"]
	for trade in TRADES:
		check(recruited.has(trade), "%s is recruited somewhere" % trade)
		var people := Library.characters(trade)
		check_eq(people.size(), 10, "ready-made people: %s" % trade)
		var women := people.filter(func(c): return c["gender"] == "f").size()
		check_eq(women, 10 if trade == &"herbalist" else 5, "%s: women among them" % trade)
		for c in people:
			check(MotionLibrary.has_face(c["id"]), "%s has a head" % c["name"])
			check_eq(MotionLibrary.face_gender(c["id"]), c["gender"], "%s: gender of the head" % c["name"])
			check(not names.has(c["name"]) and not c["name"] in cows, "only one %s in the village" % c["name"])
			names[c["name"]] = true


func test_recruits_are_the_characters_of_their_trade() -> void:
	for trade in TRADES:
		var w := make_world()
		var here := w.units.filter(func(u): return Library.trade(u.def) == trade and u.owner_id == World.PLAYER).size()
		var seen := {}
		for i in 10 - here:
			var u := w.spawn_unit(trade, FIELD, World.PLAYER)
			check_eq(u.display_name, Library.character_name(u.face_id), "%s: the name belongs to the face" % trade)
			check(Library.characters(trade).any(func(c): return c["id"] == u.face_id), "%s is a character of the trade %s" % [u.display_name, trade])
			seen[u.face_id] = true
		check_eq(seen.size(), 10 - here, "%s: everybody comes once" % trade)
		for i in 5:
			var u := w.spawn_unit(trade, FIELD, World.PLAYER)
			check_eq(Library.character_name(u.face_id), "", "%s: after ten characters somebody else comes" % trade)
			check_eq(w.units.filter(func(o): return o.display_name == u.display_name).size(), 1, "%s: nobody shares a name" % trade)


func test_the_fallen_do_not_come_back() -> void:
	var w := make_world()
	var u := w.spawn_unit(&"warrior", FIELD, World.PLAYER)
	var fallen := u.face_id
	w.kill_unit(u, null)
	for i in 12:
		check(w.spawn_unit(&"warrior", FIELD, World.PLAYER).face_id != fallen, "a recruit is not somebody who fell")


func test_promotion_keeps_the_person_and_brings_a_hat() -> void:
	var w := make_world()
	var u := w.spawn_unit(&"woodcutter", FIELD, World.PLAYER, null, "c03")
	check_eq(u.display_name, "Jarogniew", "a face from the list brings its name")
	check_eq(MotionLibrary.hat(u.visual_id, u.face_id), "headband", "a hat of his own")
	u.promote(Library.unit(&"carpenter"))
	check_eq([u.display_name, u.face_id], ["Jarogniew", "c03"], "still the same person")
	check_eq(MotionLibrary.hat(u.visual_id, u.face_id), "kerchief", "carpenters wear a kerchief")
	u.promote(Library.unit(&"axeman"))
	check_eq(MotionLibrary.hat(u.visual_id, u.face_id), "headband", "his own hat is back")


## A missing picture would leave a portrait without a coat or without a head.
func test_everyone_has_a_portrait() -> void:
	for id: StringName in Library.unit_ids():
		var def := Library.unit(id)
		if def.is_animal:
			continue
		for outfit: String in def.visual_ids:
			check(PersonPortrait.picture("coats", outfit.get_slice("_", 0)) != null, "a coat for %s" % outfit)
			var hat := MotionLibrary.hat(outfit, "")
			check(hat == "" or PersonPortrait.picture("hats", hat) != null, "the hat %s" % hat)
	for face: String in MotionLibrary.face_ids():
		check(PersonPortrait.picture("heads", face) != null, "a head for %s" % face)
		var own := MotionLibrary.hat("drwal_m", face)
		check(own == "" or PersonPortrait.picture("hats", own) != null, "the own hat of %s" % face)


func test_portrait_follows_the_person() -> void:
	var portrait := PersonPortrait.new()
	portrait.show_person("drwal_m", "c01")
	var coat: Texture2D = portrait._coat.texture
	check(portrait._head.texture != null and not portrait._hat.visible, "a woodcutter with his own hair")
	portrait.show_person("ciesla_m", "c01")
	check(portrait._hat.visible and portrait._coat.texture != coat, "after a promotion: a kerchief and another coat")
	portrait.show_person("ciesla_m", "c01", true, World.ENEMY)
	check(portrait._falcon.visible, "the falcon is on the shoulder")
	check_eq((portrait._coat.material as ShaderMaterial).get_shader_parameter("side"), PersonFigure.dye(World.ENEMY), "the colour of the other side")
	portrait.free()


## Under a hat the head is drawn in three pieces that meet at the brim.
func test_hats_fit_heads() -> void:
	for layer_name in ["@head", "@rear"]:
		var layer := MotionLibrary.layer(layer_name)
		for face in ["c02", "c18", "c44", "t30"]:
			var actor := "straznik_" + ("k" if MotionLibrary.face_gender(face) == "f" else "m")
			var outfit := MotionLibrary.outfit(actor, face)
			var stack: Array = outfit.stacks[layer]
			check_eq(stack.size(), 3, "forehead, the rest of the head and the helmet")
			var head := outfit.boxes[layer]
			var rest: Rect2 = stack[1][1]
			check(rest.position.y > head.position.y, "%s: the helmet hides the hair on top" % face)
			check_near(rest.end.y, head.end.y, 0.001, "%s: long hair still hangs out" % face)
			check((stack[0][1] as Rect2).end.y >= rest.position.y - 0.002, "%s: no gap at the brim" % face)
			check_eq(stack.map(func(p): return p[2]), [false, false, true], "only the hat is cloth")


## How much of the clothes, as they lie in the atlas, has the colour of each trade.
func _shares(image: Image, actor: String) -> Dictionary:
	var outfit := MotionLibrary.outfit(actor, "")
	var shares := {"green": 0.0, "red": 0.0, "blue": 0.0, "white": 0.0, "all": 0.0}
	for layer_name in ["@chest", "@upper", "@tails", "trousers"]:
		var r := outfit.regions[MotionLibrary.layer(layer_name)]
		for y in range(int(r.position.y), int(r.end.y), 3):
			for x in range(int(r.position.x), int(r.end.x), 3):
				var c := image.get_pixel(x, y)
				if c.a > 0.9 and c.v > 0.2:
					shares["all"] += 1.0
					shares["green"] += float(c.g > c.r * 1.1 and c.g > c.b * 1.2)
					shares["red"] += float(c.r > c.g * 2.4 and c.r > c.b * 2.0)
					shares["blue"] += float(c.b > c.r * 1.15)
					shares["white"] += float(c.v > 0.55 and c.s < 0.42)
	for colour: String in ["green", "red", "blue", "white"]:
		shares[colour] /= shares["all"]
	return shares


func test_trades_have_their_own_colours_and_shapes() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(MotionLibrary.ATLAS))
	var colours := {"lucznik": "green", "woj": "red", "wlocznik": "blue", "pasterz": "white"}
	for sex in ["m", "k"]:
		var of := {}
		for trade in ["drwal", "lucznik", "woj", "wlocznik", "pasterz"]:
			of[trade] = _shares(image, trade + "_" + sex)
		for trade: String in colours:
			var mine: float = of[trade][colours[trade]]
			for other: String in of:
				if other != trade:
					check(mine > 0.25 and mine > 1.7 * of[other][colours[trade]], "%s_%s: %d%% %s, %s %d%%" % [trade, sex, roundi(mine * 100), colours[trade], other, roundi(of[other][colours[trade]] * 100)])
	var chest := MotionLibrary.layer("@chest")
	var broad := MotionLibrary.outfit("drwal_m", "")
	var slim := MotionLibrary.outfit("lucznik_m", "")
	check(broad.stretch[chest].x > slim.stretch[chest].x * 1.25, "a woodcutter is much broader than an archer")
	check(slim.height > MotionLibrary.outfit("pasterz_m", "").height, "an archer is taller than a shepherd")


func test_only_enemies_wear_black() -> void:
	var w := make_world()
	for id: StringName in [&"archer", &"warrior", &"bandit", &"bandit_archer"]:
		for owner in [World.PLAYER, World.ENEMY]:
			var u := w.spawn_unit(id, FIELD, owner)
			check_eq((u.view as PersonView).figure.side, owner, "%s of owner %d" % [id, owner])
	var outfit := MotionLibrary.outfit("drwal_m", "c01")
	check_eq(outfit.is_cloth[MotionLibrary.layer("@chest")], 1, "a shirt turns black")
	for layer in ["@head", "@lower", "axe"]:
		check_eq(outfit.is_cloth[MotionLibrary.layer(layer)], 0, "%s stays as it is" % layer)
