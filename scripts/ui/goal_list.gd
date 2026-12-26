class_name GoalList
extends VBoxContainer
## The goals of this stage of a mission, each with a ring that fills when it is reached. A click on
## a goal that waits somewhere on the map shows the place; the next click shows the next one.

signal place_wanted(point: Vector2)

class Ring:
	extends Control
	var done := false:
		set(value):
			done = value
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(20, 20)
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var middle := Vector2(9.0, 12.0)
		if done:
			draw_circle(middle, 8.0, Hud.AMBER, true, -1.0, true)
			draw_polyline(PackedVector2Array([middle + Vector2(-4, 0), middle + Vector2(-1, 3.5), middle + Vector2(4.5, -4)]), Color(0.16, 0.10, 0.06), 2.5, true)
		else:
			draw_arc(middle, 7.0, 0.0, TAU, 24, Hud.MUTED, 2.0, true)


var _quest: Quest
var _rings: Array[Ring] = []
var _words: Array[Label] = []
var _turn := 0


func setup(quest: Quest) -> void:
	_quest = quest
	add_theme_constant_override("separation", 3)
	rebuild()


func rebuild() -> void:
	for old in get_children():
		remove_child(old)
		old.queue_free()
	_rings.clear()
	_words.clear()
	for goal: Dictionary in _quest.goals():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var ring := Ring.new()
		row.add_child(ring)
		var words := Label.new()
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size = Vector2(306, 0)
		row.add_child(words)
		row.gui_input.connect(_on_input.bind(goal))
		add_child(row)
		_rings.append(ring)
		_words.append(words)
	refresh()


func refresh() -> void:
	for i in mini(_words.size(), _quest.reached.size()):
		var goal: Dictionary = _quest.goals()[i]
		var done: bool = _quest.reached[i]
		if _rings[i].done != done:
			_rings[i].done = done
		var much := _quest.progress(i)
		_words[i].text = tr(goal["key"]) + ("  %s" % much if much != "" else "")
		_words[i].modulate.a = 0.65 if done else 1.0
		var row := get_child(i) as Control
		var can_show := not done and not _quest.where(goal).is_empty()
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_show else Control.CURSOR_ARROW
		row.tooltip_text = tr("QUEST_SHOW") if can_show else ""


func _on_input(event: InputEvent, goal: Dictionary) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var places := _quest.where(goal)
	if not places.is_empty():
		place_wanted.emit(places[_turn % places.size()])
		_turn += 1
