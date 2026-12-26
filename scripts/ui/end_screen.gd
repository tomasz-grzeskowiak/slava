class_name EndScreen
extends PanelContainer
## The end of a game: who won and what every village has done. In a mission there is only ours.

signal again_wanted
signal maps_wanted

const COLUMNS := ["PEOPLE", "FALLEN", "KILLS", "BUILT", "RAZED", "MILK", "HONEY"]


func setup(world: World, alone: bool) -> void:
	add_theme_stylebox_override("panel", Carving.panel(28.0))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(560, 0)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	add_child(rows)
	var title := Hud.big_label(tr("END_VICTORY" if world.won else "END_DEFEAT"), 46, Hud.AMBER if world.won else Hud.ALERT)
	title.theme_type_variation = Carving.HEADING
	rows.add_child(title)
	rows.add_child(Carving.embroidery())
	var kind := "END_SKIRMISH_" if world.setup.is_skirmish() else "END_"
	var text := Hud.big_label(tr(kind + (("WON" if world.won else "LOST") if world.setup.is_skirmish() else ("VICTORY_TEXT" if world.won else "DEFEAT_TEXT"))), 18, Hud.LINEN)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(text)
	var t := int(world.time)
	rows.add_child(_line(tr("END_TIME") % [t / 60, t % 60]))
	rows.add_child(_table(world))
	var fallen := world.mine().fallen
	# After a long war the list would not fit on the screen.
	var names := ", ".join(fallen.slice(0, 24)) + (tr("END_AND_MORE") % (fallen.size() - 24) if fallen.size() > 24 else "")
	rows.add_child(_line(tr("END_FALLEN") % (names if names != "" else tr("END_NONE"))))
	if alone:
		_button(rows, "END_AGAIN", func(): again_wanted.emit())
	_button(rows, "END_MAPS", func(): maps_wanted.emit())


static func _line(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _table(world: World) -> Control:
	var table := GridContainer.new()
	table.columns = COLUMNS.size() + 1
	table.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	table.add_theme_constant_override("h_separation", 20)
	table.add_child(Label.new())
	for column: String in COLUMNS:
		_cell(table, tr("END_COL_" + column), Hud.MUTED)
	for v: Village in world.villages.values():
		var who := Label.new()
		who.text = world.name_of(v.side)
		who.add_theme_color_override("font_color", World.colour_of(v.side).lightened(0.15))
		table.add_child(who)
		for number: int in [v.recruited, v.fallen.size(), v.enemies_killed, v.built, v.razed, v.milk_total, v.honey_total]:
			_cell(table, str(number), Hud.LINEN)
	return table


static func _cell(table: Container, text: String, colour: Color) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_color_override("font_color", colour)
	table.add_child(label)


func _button(rows: Container, text: String, pressed: Callable) -> void:
	var button := Button.new()
	button.text = tr(text)
	button.custom_minimum_size = Vector2(220, 40)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(pressed)
	rows.add_child(button)
