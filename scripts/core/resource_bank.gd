class_name ResourceBank
extends RefCounted
## Stock of the three resources of one player: milk, honey and amber.

signal changed(kind: StringName, value: int)

const KINDS: Array[StringName] = [&"milk", &"honey", &"amber"]

var _stock: Dictionary = {}


func _init(start: Dictionary = {}) -> void:
	for kind in KINDS:
		_stock[kind] = int(start.get(String(kind), start.get(kind, 0)))


func get_amount(kind: StringName) -> int:
	return _stock.get(kind, 0)


func add(kind: StringName, amount: int) -> void:
	assert(kind in KINDS, "Unknown resource %s" % kind)
	if amount == 0:
		return
	_stock[kind] = max(0, _stock[kind] + amount)
	changed.emit(kind, _stock[kind])


## A cost is a Dictionary such as {"milk": 30, "honey": 5}.
func can_afford(cost: Dictionary) -> bool:
	for key in cost:
		if get_amount(StringName(key)) < int(cost[key]):
			return false
	return true


func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for key in cost:
		add(StringName(key), -int(cost[key]))
	return true
