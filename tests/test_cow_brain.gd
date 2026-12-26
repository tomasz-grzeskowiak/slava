extends "res://tests/test_case.gd"
## CowBrain with a fake body: checks the graze -> walk -> deliver cycle.


class FakeCow:
	extends RefCounted
	var cell := Vector2i(0, 0)
	var walking := false
	var walk_target := Vector2.ZERO
	var grass_left := 1000.0
	var delivered := 0
	var door := Vector2(0.5, 0.5)
	var has_grass := true

	func find_grass() -> Vector2i:
		return Vector2i(3, 3) if has_grass else GrassField.NONE

	func walk_to(point: Vector2) -> bool:
		walk_target = point
		walking = true
		return true

	func is_walking() -> bool:
		return walking

	## Test helper: finish the current walk instantly.
	func arrive() -> void:
		walking = false
		cell = Iso.cell_of(walk_target)

	func grid_cell() -> Vector2i:
		return cell

	func graze(_c: Vector2i, want: float) -> float:
		var eaten := minf(want, grass_left)
		grass_left -= eaten
		return eaten

	func stop_grazing() -> void:
		pass

	func barn_door() -> Vector2:
		return door

	func distance_to(point: Vector2) -> float:
		return Iso.cell_center(cell).distance_to(point)

	func deliver_milk(amount: int) -> void:
		delivered += amount


func _economy() -> EconomyConfig:
	var e := EconomyConfig.new()
	e.graze_rate = 10.0
	e.milk_per_grass = 0.1
	e.udder_capacity = 10.0
	e.deliver_time = 1.0
	return e


func test_full_cycle_delivers_milk() -> void:
	var body := FakeCow.new()
	var brain := CowBrain.new(body, _economy())
	brain.tick(0.1)
	check_eq(brain.state, CowBrain.State.TO_PASTURE, "goes to pasture")
	body.arrive()
	brain.tick(0.1)
	check_eq(brain.state, CowBrain.State.GRAZING, "grazes on arrival")
	for i in 100:
		brain.tick(0.1)
		if brain.state != CowBrain.State.GRAZING:
			break
	check_eq(brain.state, CowBrain.State.TO_BARN, "walks home with a full udder")
	check_near(brain.milk, 10.0, 0.01, "udder full")
	body.arrive()
	brain.tick(0.1)
	check_eq(brain.state, CowBrain.State.DELIVERING, "gives milk at the door")
	for i in 12:
		brain.tick(0.1)
	check_eq(body.delivered, 10, "ten milk delivered")
	check_near(brain.milk, 0.0, 0.01, "udder empty again")


func test_hungry_cow_waits_without_grass() -> void:
	var body := FakeCow.new()
	body.has_grass = false
	var brain := CowBrain.new(body, _economy())
	brain.tick(0.1)
	check_eq(brain.state, CowBrain.State.IDLE, "no grass: stays idle")
	check(not body.walking, "does not wander off")


func test_eaten_out_cell_makes_cow_move_on() -> void:
	var body := FakeCow.new()
	body.grass_left = 20.0
	var brain := CowBrain.new(body, _economy())
	brain.tick(0.1)
	body.arrive()
	brain.tick(0.1)
	for i in 40:
		brain.tick(0.1)
	check(brain.milk < 10.0, "not full from a small patch")
	check(brain.state == CowBrain.State.IDLE or brain.state == CowBrain.State.TO_PASTURE, "looks for new grass")
