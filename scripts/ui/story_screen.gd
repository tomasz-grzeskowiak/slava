class_name StoryScreen
extends Control
## Before and after a mission of the campaign: somebody of the story stands on the left and speaks,
## one page after another. The village is seen behind them. On a page with a "choice" the player
## answers; the pages with that "answer" follow.

signal finished
signal chosen(answer: String)

const HERO_HEIGHT := 560.0

var _pages: Array = []
var _page := -1
var _last_word := ""  # what the button of the last page says
var _hero: TextureRect
var _name: Label
var _text: Label
var _next: Button
var _skip: Button
var _where: Label
var _answers: VBoxContainer
var _answer := ""


## `pages`: [{"who": a hero, "key": the words, "choice": [{"id", "key", "more"}], "answer": id}].
static func open(pages: Array, title: String, last_word: String) -> StoryScreen:
	var screen := StoryScreen.new()
	screen._pages = pages
	screen._last_word = last_word
	screen._build(title)
	screen._turn()
	return screen


## The whole picture of a hero, or only the face for a small frame.
static func picture(who: String, only_face := false) -> Texture2D:
	var hero := Campaign.hero(who)
	var whole: Texture2D = load(hero["picture"])
	if not only_face:
		return whole
	var face := AtlasTexture.new()
	face.atlas = whole
	face.region = Rect2(hero["face"][0], hero["face"][1], hero["face"][2], hero["face"][2])
	return face


func _build(title: String) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = Carving.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.07, 0.045, 0.035, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	middle.add_child(row)
	_hero = TextureRect.new()
	_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hero.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_hero.custom_minimum_size = Vector2(440, HERO_HEIGHT)
	row.add_child(_hero)
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", Carving.panel(30.0))
	board.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(board)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size = Vector2(600, 0)
	rows.add_theme_constant_override("separation", 14)
	board.add_child(rows)
	var heading := Label.new()
	heading.text = title
	heading.theme_type_variation = Carving.HEADING
	heading.add_theme_font_size_override("font_size", 34)
	heading.add_theme_color_override("font_color", Hud.AMBER)
	rows.add_child(heading)
	rows.add_child(Carving.embroidery())
	_name = Label.new()
	_name.theme_type_variation = Carving.HEADING
	_name.add_theme_font_size_override("font_size", 22)
	_name.add_theme_color_override("font_color", Hud.MUTED)
	rows.add_child(_name)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 21)
	_text.add_theme_constant_override("line_spacing", 6)
	_text.custom_minimum_size = Vector2(600, 190)
	rows.add_child(_text)
	_answers = VBoxContainer.new()
	_answers.add_theme_constant_override("separation", 10)
	rows.add_child(_answers)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 12)
	rows.add_child(last)
	_where = Label.new()
	_where.add_theme_color_override("font_color", Hud.MUTED)
	_where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	last.add_child(_where)
	_skip = _button(last, tr("STORY_SKIP"), 130, _skip_ahead)
	_next = _button(last, "", 190, _turn)


func _button(row: Container, text: String, width: float, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 46)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	row.add_child(button)
	return button


## What can be said now: without the pages that wait for another answer.
func _next_page(from: int) -> int:
	var next := from + 1
	while next < _pages.size() and _pages[next].get("answer", _answer) != _answer:
		next += 1
	return next


## To the end, but nobody can skip a decision.
func _skip_ahead() -> void:
	if _is_question():
		return
	for i in range(_page + 1, _pages.size()):
		if _pages[i].has("choice"):
			_page = i - 1
			_turn()
			return
	finished.emit()


func _is_question() -> bool:
	return _pages[_page].has("choice") and _answer == ""


func _offer(choice: Array) -> void:
	for option: Dictionary in choice:
		var button := _button(_answers, tr(option["key"]), 600, _on_answered.bind(option["id"]))
		button.add_theme_font_size_override("font_size", 20)
		button.set_meta("answer", option["id"])
		var more := Label.new()
		more.text = tr(option["more"])
		more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		more.custom_minimum_size.x = 600
		more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		more.add_theme_font_size_override("font_size", 15)
		more.add_theme_color_override("font_color", Hud.MUTED)
		_answers.add_child(more)


func _on_answered(answer: String) -> void:
	_answer = answer
	chosen.emit(answer)
	_turn()


func _turn() -> void:
	if _page >= 0 and _is_question():
		return
	var next := _next_page(_page)
	if next >= _pages.size():
		finished.emit()
		return
	var before: String = _pages[_page]["who"] if _page >= 0 else ""
	_page = next
	var words: Dictionary = _pages[_page]
	var is_new: bool = before != words["who"]
	_hero.texture = picture(words["who"])
	_name.text = tr(Campaign.hero(words["who"])["name"])
	_text.text = tr(words["key"])
	for old in _answers.get_children():
		old.queue_free()
	if _is_question():
		_offer(words["choice"])
	_answers.visible = _is_question()
	var is_last := _next_page(_page) == _pages.size()
	_next.text = _last_word if is_last else tr("STORY_NEXT")
	_next.visible = not _is_question()
	_skip.visible = not is_last and not _is_question()
	# Pages for another answer do not count.
	var shown := range(_pages.size()).filter(func(i): return i <= _page or not _pages[i].has("answer") or _pages[i]["answer"] == _answer)
	_where.text = "%d / %d" % [shown.filter(func(i): return i <= _page and _pages[i].get("answer", _answer) == _answer).size(), shown.filter(func(i): return _pages[i].get("answer", _answer) == _answer).size()] if _pages.size() > 1 and not _is_question() else ""
	if is_new and is_inside_tree():
		_hero.modulate.a = 0.0
		create_tween().tween_property(_hero, "modulate:a", 1.0, 0.25)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()  # nothing in the village moves while somebody speaks
	if (event as InputEventKey).keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_turn()
	elif (event as InputEventKey).keycode == KEY_ESCAPE:
		_skip_ahead()
