extends "res://tests/test_case.gd"
## People: the motion library, faces and outfits, and how attacks follow their clips.

const STEP := 1.0 / 60.0
const FIELD := Vector2(21.5, 18.5)


## A person and a bandit in reach of each other, both told to stand still otherwise.
func _duel(w: World, id: StringName, distance: float) -> Array[Unit]:
	var a := w.spawn_unit(id, FIELD, World.PLAYER)
	var b := w.spawn_unit(&"bandit", FIELD + Vector2(distance, 0.0), World.ENEMY)
	b.guard_post = b.grid_pos
	b._think = 1e9
	a._think = 1e9
	return [a, b]


func test_every_person_has_outfit_and_clips() -> void:
	for id in Library.unit_ids():
		var def := Library.unit(id)
		if def.is_animal:
			continue
		for i in def.visual_ids.size():
			check(MotionLibrary.has_actor(def.visual_ids[i]), "%s: outfit %s" % [id, def.visual_ids[i]])
			check_eq(MotionLibrary.actor_gender(def.visual_ids[i]), def.visual_genders[i], "%s: gender of the outfit" % id)
			check(not Library.faces(def.face_pool, def.visual_genders[i]).is_empty(), "%s: faces to choose from" % id)
		check(def.attack_clips.is_empty() == (def.damage == 0), "%s has motions of an attack if they can attack" % id)
		if def.ranged:
			check(def.missile == Arrow.WISP or def.bolt_radius > 0.0 or MotionLibrary.region(def.missile).has_area(), "%s: a picture of the %s" % [id, def.missile])
		for clip in def.attack_clips + def.melee_clips:
			check(MotionLibrary.has_clip(clip), "%s: clip %s" % [id, clip])
			check(MotionLibrary.event_time(clip, "strike") > 0.0 or MotionLibrary.event_time(clip, "release") > 0.0 or MotionLibrary.event_time(clip, "launch") > 0.0 or MotionLibrary.event_time(clip, "cast") > 0.0, "%s: %s marks its blow" % [id, clip])
		check(MotionLibrary.has_clip(def.work_clip), "%s: clip %s" % [id, def.work_clip])


func test_faces_are_valid_and_bandits_differ() -> void:
	for pool in ["village", "bandit"]:
		for gender in ["m", "f"]:
			for face in Library.faces(pool, gender):
				check(MotionLibrary.has_face(face), "face %s exists" % face)
				check_eq(MotionLibrary.face_gender(face), gender, "gender of face %s" % face)
	for gender in ["m", "f"]:
		for face in Library.faces("village", gender):
			check(not face in Library.faces("bandit", gender), "%s belongs to the village only" % face)
	var all := 0
	for pool in ["village", "bandit"]:
		for gender in ["m", "f"]:
			all += Library.faces(pool, gender).size()
	check_eq(all, 60, "faces besides the ready-made characters")


## A head is one picture from the front and one from behind, larger than the place a pose has
## for it when the hair is long.
func test_heads_have_a_front_and_a_back() -> void:
	var front := MotionLibrary.layer("@head")
	var rear := MotionLibrary.layer("@rear")
	var tallest := 0.0
	for gender in ["m", "f"]:
		for face in Library.faces("village", gender):
			var outfit := MotionLibrary.outfit("drwal_" + ("k" if gender == "f" else "m"), face)
			check(outfit.regions[front].has_area() and outfit.regions[rear].has_area(), "%s has a front and a back" % face)
			tallest = maxf(tallest, outfit.boxes[front].size.y)
	check(tallest > 1.2, "long hair is not cut off (%.2f)" % tallest)


func test_neighbours_look_different() -> void:
	var w := make_world()
	var seen := {}
	for i in 12:
		w.spawn_unit(&"woodcutter", FIELD, World.PLAYER)
	var people := w.units.filter(func(u): return u.owner_id == World.PLAYER and not u.def.is_animal)
	for u in people:
		check(not seen.has(u.face_id), "%s has a face of their own (%s)" % [u.display_name, u.face_id])
		seen[u.face_id] = true
		check_eq(MotionLibrary.actor_gender(u.visual_id), u.gender, "%s wears an outfit of the right cut" % u.display_name)
	var witomir: Unit = people.filter(func(u): return u.display_name == "Witomir")[0]
	check_eq(witomir.face_id, "c01", "the map file decides the face of named people")


## Eight ways to walk on the grid and the picture for each: 0 = east, clockwise.
func test_direction_of_grid_vectors() -> void:
	var expected := {
		Vector2(1, -1): 0, Vector2(1, 0): 1, Vector2(1, 1): 2, Vector2(0, 1): 3,
		Vector2(-1, 1): 4, Vector2(-1, 0): 5, Vector2(-1, -1): 6, Vector2(0, -1): 7,
	}
	for v in expected:
		check_eq(MotionLibrary.direction_of(v), expected[v], "direction of %s" % v)
		# The picture must look where the person moves on the screen.
		var on_screen := Iso.grid_to_world(v)
		var angle: float = expected[v] * PI / 4.0
		check(on_screen.normalized().dot(Vector2(cos(angle), sin(angle) * 0.5).normalized()) > 0.95, "%s looks along its way on the screen" % v)


## Every reference in the baked poses must point at an existing picture.
func test_pose_data_is_consistent() -> void:
	var layers := MotionLibrary.outfit("drwal_m", "t01").regions.size()
	var bad := 0
	for clip in ["Run", "Attack_Bow", "Death", "Work_Hammer", "Trap_Place", "Companion_Call", "Axes_Left"]:
		var who := "topornik_m" if clip == "Axes_Left" else "drwal_m"
		var count := MotionLibrary.frames(clip)
		for direction in MotionLibrary.DIRECTIONS:
			for frame in count:
				var at := MotionLibrary.pose_address(who, clip, direction, frame)
				var following := (frame + 1) % count if MotionLibrary.is_loop(clip) else mini(frame + 1, count - 1)
				var next := MotionLibrary.pose_address(who, clip, direction, following)
				var pictures := MotionLibrary.poses[at]
				for i in pictures:
					var layer := MotionLibrary.poses.decode_s16(at + MotionLibrary.POSE_HEAD + i * MotionLibrary.POSE_PART)
					var partner := MotionLibrary.poses[at + MotionLibrary.POSE_HEAD + pictures * MotionLibrary.POSE_PART + i]
					if layer < 0 or layer >= layers or (partner != MotionLibrary.NO_PARTNER and partner >= MotionLibrary.poses[next]):
						bad += 1
	check_eq(bad, 0, "broken references in motion.bin")


func test_blow_lands_on_its_frame() -> void:
	var w := make_world()
	var duel := _duel(w, &"woodcutter", 0.8)
	duel[0].attack(duel[1])
	w.tick(STEP)
	check(duel[0].swing_time >= 0.0, "a target in reach starts a swing")
	var landing := MotionLibrary.hit_time(duel[0].swing_clip)
	var t := 0.0
	while duel[1].hp == duel[1].def.max_hp and t < 2.0:
		w.tick(STEP)
		t += STEP
	check_near(t, landing, 2.0 * STEP, "the damage comes with the blow of %s" % duel[0].swing_clip)
	check_eq(duel[1].hp, duel[1].def.max_hp - duel[0].def.damage, "one blow, one hit")


func test_new_order_stops_a_swing() -> void:
	var w := make_world()
	var duel := _duel(w, &"woodcutter", 0.8)
	duel[0].attack(duel[1])
	for i in 6:
		w.tick(STEP)
	check(duel[0].swing_time > 0.0, "the swing has begun")
	duel[0].attack(duel[1])
	check(duel[0].swing_time > 0.0, "the same order again does not break it off")
	duel[0].command_move(FIELD + Vector2(-2.0, 0.0))
	check_eq(duel[0].swing_time, -1.0, "walking away does")
	for i in 60:
		w.tick(STEP)
	check_eq(duel[1].hp, duel[1].def.max_hp, "and the bandit is not hurt")


func test_swing_is_dropped_when_the_target_falls() -> void:
	var w := make_world()
	var duel := _duel(w, &"woodcutter", 0.8)
	duel[0].attack(duel[1])
	for i in 6:
		w.tick(STEP)
	duel[1].take_damage(1000, null)
	w.tick(STEP)
	check_eq(duel[0].swing_time, -1.0, "no blow into the air")
	check_eq(duel[0].order, Unit.Order.NONE, "the woodcutter looks for something else to do")


func test_arrow_leaves_the_bow_on_release() -> void:
	var w := make_world()
	var duel := _duel(w, &"archer", 4.0)
	duel[0].attack(duel[1])
	var t := 0.0
	while w.arrows.is_empty() and t < 3.0:
		w.tick(STEP)
		duel[0].view.animate(STEP)
		t += STEP
	check(not w.arrows.is_empty(), "an arrow flies")
	var release := MotionLibrary.event_time("Attack_Bow", "release") / duel[0].def.attack_rate
	check_near(t, release, 3.0 * STEP, "it leaves when the string is let go")
	var muzzle := duel[0].view.muzzle()
	check(muzzle.y < -40.0 and muzzle.x > 10.0, "it starts at the bow, held to the right (%s)" % muzzle)


## Bows are shown from a corner view; waiting for the next shot must not turn the archer away.
func test_archer_keeps_the_view_between_shots() -> void:
	for way in [Vector2(3, 3), Vector2(-3, -3)]:  # straight down and straight up the screen
		var w := make_world()
		var a := w.spawn_unit(&"archer", FIELD, World.PLAYER)
		var b := w.spawn_unit(&"bandit", FIELD + way, World.ENEMY)
		a._think = 1e9
		b._think = 1e9
		b.hp = 10000
		a.attack(b)
		var looks := {}
		var shots := 0
		var t := 0.0
		while t < 6.0:
			var before := a.swing_time
			w.tick(STEP)
			b.path.clear()
			a.view.animate(STEP)
			t += STEP
			shots += int(before < 0.0 and a.swing_time >= 0.0)
			if t > 0.5:
				looks[(a.view as PersonView).figure.direction] = true
		check(shots >= 3, "several shots were watched (%d)" % shots)
		check_eq(looks.size(), 1, "one view while shooting at %s, got %s" % [way, looks.keys()])


## The legs move by the ground covered, not by time: one cycle per `travel`.
func test_steps_follow_the_distance() -> void:
	var w := make_world()
	var u := w.spawn_unit(&"woodcutter", FIELD, World.PLAYER)
	u._think = 1e9
	u.command_move(FIELD + Vector2(3.0, 0.0))
	var view := u.view as PersonView
	var cycles := 0.0
	var last := 0.0
	while u.is_walking():
		w.tick(STEP)
		if not u.is_walking():
			break
		view.animate(STEP)
		cycles += fposmod(view._cycle - last, 1.0)
		last = view._cycle
	check_eq(view.figure.clip, "Run", "people run at this speed")
	var expected := u.walked * PersonView.CELL_LENGTH / (MotionLibrary.travel("Run") * PersonView.FIGURE_SCALE)
	check_near(cycles, expected, 0.15, "step cycles on the way")
	check_eq(view.figure.direction, 1, "running along +x looks south-east")


func test_fallen_body_is_cleared() -> void:
	var w := make_world()
	var u := w.spawn_unit(&"bandit", FIELD, World.ENEMY)
	u.take_damage(1000, null)
	w.tick(STEP)
	var t := 0.0
	while not u.view.is_gone() and t < 30.0:
		u.view.animate(0.1)
		t += 0.1
	check(t > MotionLibrary.length("Death") + PersonView.BODY_TIME, "the body stays for a while")
	check(t < 15.0, "and then disappears (%.1f s)" % t)
