class_name GrassField
extends RefCounted
## Grass on every map cell: how much there is, how fast it grows back and which
## cow is grazing where. Pure data, no nodes, so it is easy to test.

const NONE := Vector2i(-1, -1)
const LEVELS := 4  # 0 = lush, 1 = medium, 2 = low, 3 = bare (used by the view)

var width := 0
var height := 0
var amount := PackedFloat32Array()
var max_amount := PackedFloat32Array()
var regrow := PackedFloat32Array()
var _levels := PackedByteArray()
var _growing: Dictionary = {}  # index of every cell that is not full: most of a map is
var _reserved: Dictionary = {}  # Vector2i -> owner id


func setup(w: int, h: int) -> void:
	width = w
	height = h
	var n := w * h
	amount.resize(n)
	max_amount.resize(n)
	regrow.resize(n)
	_levels.resize(n)
	amount.fill(0.0)
	max_amount.fill(0.0)
	regrow.fill(0.0)
	_levels.fill(LEVELS - 1)
	_reserved.clear()
	_growing.clear()


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func _i(c: Vector2i) -> int:
	return c.y * width + c.x


func set_cell(c: Vector2i, maximum: float, regrow_per_second: float, start_fraction: float = 1.0) -> void:
	var i := _i(c)
	max_amount[i] = maximum
	regrow[i] = regrow_per_second
	amount[i] = maximum * clampf(start_fraction, 0.0, 1.0)
	_grows(i)
	_levels[i] = _level_for(i)


func clear_cell(c: Vector2i) -> void:
	set_cell(c, 0.0, 0.0, 0.0)


func get_amount(c: Vector2i) -> float:
	return amount[_i(c)] if in_bounds(c) else 0.0


func get_fraction(c: Vector2i) -> float:
	if not in_bounds(c):
		return 0.0
	var i := _i(c)
	return amount[i] / max_amount[i] if max_amount[i] > 0.0 else 0.0


func is_grass(c: Vector2i) -> bool:
	return in_bounds(c) and max_amount[_i(c)] > 0.0


func level(c: Vector2i) -> int:
	return _levels[_i(c)]


## Removes up to `want` grass from the cell and returns what was really eaten.
func eat(c: Vector2i, want: float) -> float:
	if not in_bounds(c):
		return 0.0
	var i := _i(c)
	var eaten := minf(want, amount[i])
	amount[i] -= eaten
	_grows(i)
	return eaten


func _grows(i: int) -> void:
	if amount[i] < max_amount[i]:
		_growing[i] = true
	else:
		_growing.erase(i)


## Grows grass back. Returns the cells whose visual level changed.
func tick(delta: float) -> Array[Vector2i]:
	var changed: Array[Vector2i] = []
	for i: int in _growing.keys():
		amount[i] = minf(max_amount[i], amount[i] + regrow[i] * delta)
		if amount[i] >= max_amount[i]:
			_growing.erase(i)
		var lv := _level_for(i)
		if lv != _levels[i]:
			_levels[i] = lv
			changed.append(Vector2i(i % width, i / width))
	return changed


## Flowers need tall grass: a grazed cell does not bloom until it has grown back.
func in_bloom(c: Vector2i) -> bool:
	return is_grass(c) and level(c) <= 1


## Refreshes the stored level of one cell right after eating.
func refresh_level(c: Vector2i) -> bool:
	var i := _i(c)
	var lv := _level_for(i)
	if lv == _levels[i]:
		return false
	_levels[i] = lv
	return true


## Works everything out again after `amount` was replaced as a whole.
func refresh_all() -> void:
	_growing.clear()
	for i in amount.size():
		if max_amount[i] > 0.0:
			_grows(i)
		_levels[i] = _level_for(i)


func _level_for(i: int) -> int:
	if max_amount[i] <= 0.0:
		return LEVELS - 1
	var f := amount[i] / max_amount[i]
	if f > 0.7:
		return 0
	if f > 0.4:
		return 1
	if f > 0.12:
		return 2
	return 3


func reserve(c: Vector2i, owner: int) -> void:
	release(owner)
	_reserved[c] = owner


func release(owner: int) -> void:
	for c in _reserved.keys():
		if _reserved[c] == owner:
			_reserved.erase(c)


func reserved_by(c: Vector2i) -> int:
	return _reserved.get(c, -1)


## Best free grass cell around `origin` (grid space) within `radius` cells.
## Prefers full cells, then near ones. `is_walkable` filters cells a cow cannot reach.
func find_best(origin: Vector2, radius: int, min_amount: float, owner: int, is_walkable: Callable) -> Vector2i:
	var best := NONE
	var best_score := -INF
	var oc := Iso.cell_of(origin)
	for y in range(oc.y - radius, oc.y + radius + 1):
		for x in range(oc.x - radius, oc.x + radius + 1):
			var c := Vector2i(x, y)
			if not is_grass(c) or get_amount(c) < min_amount:
				continue
			var holder := reserved_by(c)
			if holder != -1 and holder != owner:
				continue
			var dist := origin.distance_to(Iso.cell_center(c))
			if dist > radius:
				continue
			if is_walkable.is_valid() and not is_walkable.call(c):
				continue
			var score := get_fraction(c) * 4.0 - dist * 0.35
			if score > best_score:
				best_score = score
				best = c
	return best
