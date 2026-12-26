class_name GameMenu
extends PanelContainer
## The menu during a game: go on, save, load, sound, the keys, back to the maps. In a game for one
## the world waits while it is open.

signal closed
signal save_wanted
signal load_wanted
signal maps_wanted

const KEYS := ["SELECT", "SAME", "ORDER", "CHARGE", "GROUPS", "IDLE", "ALARM", "HOME", "BUILDING", "CAMERA", "SPEED", "PAUSE", "SAVE", "SOUND"]

var _rows: VBoxContainer
var _keys: Control


## `alone` is false in a game over the network, which can be neither saved nor loaded.
func setup(alone: bool) -> void:
	add_theme_stylebox_override("panel", Carving.panel(26.0))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 14)
	add_child(all)
	var title := Hud.big_label(tr("HUD_MENU"), 32, Hud.AMBER)
	title.theme_type_variation = Carving.HEADING
	all.add_child(title)
	all.add_child(Carving.embroidery())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	all.add_child(columns)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	columns.add_child(_rows)
	_button("stay", "HUD_STAY", func(): closed.emit())
	if alone:
		_button("save", "MENU_SAVE", func(): save_wanted.emit())
		var load_game := _button("load", "MENU_LOAD", func(): load_wanted.emit())
		load_game.disabled = SaveFile.header(SaveFile.QUICK).is_empty()
	for bus: String in ["Sounds", "Music"]:
		_rows.add_child(_volume(bus))
	_switch("advice", "MENU_ADVICE")
	_switch("days", "MENU_DAYS")
	_switch("scenery", "MENU_SCENERY")
	if Browser.here:
		_button("full", "MENU_FULL_SCREEN", Browser.toggle_full_screen)
	_button("leave", "END_MAPS", func(): maps_wanted.emit())
	var note := Label.new()
	note.text = tr("MENU_LEAVE_NOTE" if alone else "MENU_LEAVE_NET")
	note.add_theme_color_override("font_color", Hud.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 250
	note.add_theme_font_size_override("font_size", 14)
	_rows.add_child(note)
	columns.add_child(_make_keys())


func _button(id: String, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = tr(text)
	button.custom_minimum_size = Vector2(250, 40)
	button.pressed.connect(pressed)
	_rows.add_child(button)
	return button


## Something that is either on or off; it is on until the player says no.
func _switch(id: String, text: String) -> void:
	var button := CheckButton.new()
	button.name = id
	button.text = tr(text)
	button.tooltip_text = tr(text + "_TIP")
	button.button_pressed = Settings.get_value(id, true)
	button.toggled.connect(func(on: bool): Settings.set_value(id, on))
	_rows.add_child(button)


func _volume(bus: String) -> Control:
	var row := HBoxContainer.new()
	var caption := Label.new()
	caption.text = tr("MENU_VOLUME_" + bus.to_upper())
	caption.custom_minimum_size.x = 90
	row.add_child(caption)
	var slider := HSlider.new()
	slider.name = bus
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = SoundBoard.volume(bus)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float): SoundBoard.set_volume(bus, value))
	row.add_child(slider)
	return row


## Every key and what it does.
func _make_keys() -> Control:
	var table := GridContainer.new()
	table.columns = 2
	table.add_theme_constant_override("h_separation", 18)
	table.add_theme_constant_override("v_separation", 5)
	for key: String in KEYS:
		var name_label := Label.new()
		name_label.text = tr("KEY_" + key)
		name_label.add_theme_color_override("font_color", Hud.AMBER)
		table.add_child(name_label)
		var what := Label.new()
		what.text = tr("KEY_" + key + "_DOES")
		table.add_child(what)
	return table
