class_name SpeechBox
extends PanelContainer
## Somebody of the story speaks during a mission: a face and a few sentences in the corner. The
## game goes on. The words go away by themselves after the time one needs to read them, or with a
## click. Whoever speaks next waits, but not long: old words about a goal that is reached only
## confuse.

const LETTERS := 13.0  # read in a second, slowly
const WIDTH := 400.0
const PATIENCE := 5.0  # seconds the next one waits

var _face: TextureRect
var _name: Label
var _text: Label
var _waiting: Array = []
var _left := 0.0


func _init() -> void:
	add_theme_stylebox_override("panel", Carving.panel(14.0))
	visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Carving.frame())
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(frame)
	_face = TextureRect.new()
	_face.custom_minimum_size = Vector2(104, 104)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.add_child(_face)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 3)
	row.add_child(rows)
	_name = Label.new()
	_name.theme_type_variation = Carving.HEADING
	_name.add_theme_font_size_override("font_size", 19)
	_name.add_theme_color_override("font_color", Hud.AMBER)
	rows.add_child(_name)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(WIDTH, 0)
	rows.add_child(_text)
	for child in find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func say(who: String, key: String) -> void:
	_waiting.append([who, key])
	if visible:
		_left = minf(_left, PATIENCE)
	else:
		_next()


func _next() -> void:
	visible = not _waiting.is_empty()
	if not visible:
		return
	var words: Array = _waiting.pop_front()
	_face.texture = StoryScreen.picture(words[0], true)
	_name.text = tr(Campaign.hero(words[0])["name"])
	_text.text = tr(words[1])
	_left = 4.0 + _text.text.length() / LETTERS
	size = Vector2.ZERO  # as small as the words allow
	modulate.a = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	modulate.a = minf(1.0, modulate.a + delta * 4.0)
	_left -= delta
	if _left <= 0.0:
		_next()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		accept_event()
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_next()
