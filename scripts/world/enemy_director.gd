class_name EnemyDirector
extends RefCounted
## The bandits' plan. Guards stay by the camp and fight anyone who comes near.
## Those in the watchtowers of the camp shoot at whoever comes in reach.
## Every few minutes the camp sends a raid that goes for the herd first, then
## for people, then for buildings. Raids grow with each wave.
## Timings come from the map file ("raids"), so each mission can differ.

var world: World
var first_raid := 150.0
var interval := 100.0
var sizes: Array = [2, 3, 3, 4, 4, 5]
## From this wave index on, one raider in each raid is an archer.
var archers_from := 2
## The camp keeps this many guards and sends a new one every `reinforce` seconds.
var guards := 3
var reinforce := 40.0
var wave := 0
var time_to_raid := 150.0
var _reinforce_timer := 40.0


func setup(game_world: World, config: Dictionary) -> void:
	world = game_world
	first_raid = float(config.get("first", first_raid))
	interval = float(config.get("interval", interval))
	sizes = config.get("sizes", sizes)
	archers_from = int(config.get("archers_from", archers_from))
	guards = int(config.get("guards", guards))
	reinforce = float(config.get("reinforce", reinforce))
	time_to_raid = first_raid
	_reinforce_timer = reinforce


func camp() -> Building:
	for b in world.buildings:
		if not b.dead and b.owner_id == World.ENEMY and b.def.id == &"bandit_camp":
			return b
	return null


func tick(delta: float) -> void:
	if camp() == null:
		return
	time_to_raid -= delta
	if time_to_raid <= 0.0:
		launch_raid()
		time_to_raid = interval
	_reinforce_timer -= delta
	if _reinforce_timer <= 0.0:
		_reinforce_timer = reinforce
		if guards_alive() < guards:
			var home := camp()
			var g := world.spawn_unit(&"bandit", home.door_point(), World.ENEMY)
			g.ai_mode = "guard"
			g.guard_post = home.door_point() + Vector2(world.rng.randf_range(-1.5, 1.5), world.rng.randf_range(0.5, 2.0))


func guards_alive() -> int:
	var n := 0
	for u in world.units:
		if not u.dead and u.owner_id == World.ENEMY and u.ai_mode == "guard":
			n += 1
	return n


func launch_raid() -> Array[Unit]:
	var raiders: Array[Unit] = []
	var home := camp()
	if home == null:
		return raiders
	var size := int(sizes[mini(wave, sizes.size() - 1)])
	var door := home.door_point()
	for i in size:
		var id := &"bandit_archer" if wave >= archers_from and i == 0 else &"bandit"
		var offset := Vector2(world.rng.randf_range(-0.6, 0.6), world.rng.randf_range(-0.6, 0.6))
		var u := world.spawn_unit(id, door + offset, World.ENEMY)
		u.ai_mode = "raid"
		raiders.append(u)
	wave += 1
	world.raid_started.emit(wave)
	world.message.emit(world.tr("MSG_RAID") % size)
	return raiders


func raiders_alive() -> int:
	var n := 0
	for u in world.units:
		if not u.dead and u.owner_id == World.ENEMY and u.ai_mode == "raid":
			n += 1
	return n


## Called every 0.4 s for an enemy unit that has no order.
func think(u: Unit) -> void:
	if u.post != null:
		var target := world.nearest_enemy(u, u.sight())
		if target != null and world.gap(u, target) <= u.reach():
			u.attack(target, true)
		return
	if u.ai_mode == "raid":
		var foe := world.nearest_enemy(u, u.def.sight, true)
		if foe != null:
			u.attack(foe)
			return
		var goal := world.raid_objective(u)
		if goal != null:
			u.attack(goal)
		return
	# Guard: fight near the post, otherwise walk back to it.
	var near := world.nearest_enemy(u, u.def.sight)
	if near != null and near.grid_pos.distance_to(u.guard_post) < 10.0:
		u.attack(near, true)
	elif u.grid_pos.distance_to(u.guard_post) > 1.5:
		u.command_move(u.guard_post)
