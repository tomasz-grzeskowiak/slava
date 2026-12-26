class_name SlotPool
extends RefCounted
## Unit places of one recruitment building (four by design).
## A place is taken from the moment a unit is ordered, so the queue cannot overfill.

var capacity: int
var _occupants: Array[int] = []
var reserved := 0


func _init(slots: int = 4) -> void:
	capacity = slots


func used() -> int:
	return _occupants.size() + reserved


func has_free() -> bool:
	return used() < capacity


func reserve() -> bool:
	if not has_free():
		return false
	reserved += 1
	return true


## Turns a reservation (or a free place) into a place held by a unit.
func occupy(unit_id: int) -> bool:
	if unit_id in _occupants:
		return true
	if reserved > 0:
		reserved -= 1
	elif not has_free():
		return false
	_occupants.append(unit_id)
	return true


func release(unit_id: int) -> void:
	_occupants.erase(unit_id)


func cancel_reservation() -> void:
	reserved = max(0, reserved - 1)
