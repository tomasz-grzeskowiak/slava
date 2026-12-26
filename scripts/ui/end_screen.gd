class_name EndScreen
extends PanelContainer
## The end of a game: who won and what every village has done. In a mission there is only ours.
## After a mission of the campaign the player also chooses who goes on; after the last one it shows
## who has come to the end.

signal again_wanted
signal maps_wanted
signal mission_wanted(id: String)

const SHOWN := 14  # people to choose from, the most experienced
const FACE := 92.0
const COLUMNS := ["PEOPLE", "FALLEN", "KILLS", "BUILT", "RAZED", "MILK", "HONEY"]


var people: Array[Button] = []  # one for everybody who can go on
var _chosen: Array = []
var _world: World


func setup(world: World, alone: bool) -> void:
	_world = world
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
	var words := _what_happened(world)
	if words != "":
		var text := Hud.big_label(tr(words), 18, Hud.LINEN)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(text)
	var t := int(world.time)
	rows.add_child(_line(tr("END_TIME") % [t / 60, t % 60]))
	rows.add_child(_table(world))
	var fallen := world.mine().fallen
	# After a long war the list would not fit on the screen.
	var names := ", ".join(fallen.slice(0, 24)) + (tr("END_AND_MORE") % (fallen.size() - 24) if fallen.size() > 24 else "")
	rows.add_child(_line(tr("END_FALLEN") % (names if names != "" else tr("END_NONE"))))
	if world.quest != null and world.won:
		var next := Campaign.neighbour(world.quest.id, 1)
		if next != "":
			_choose_party(rows)
			_button(rows, tr("CAMPAIGN_NEXT") % tr(MapData.load_file(Campaign.mission(next)["map"]).title_key), func(): mission_wanted.emit(next))
		else:
			_show_heroes(rows)
	elif alone:
		_button(rows, tr("END_AGAIN" if world.quest == null else "END_RETRY"), func(): again_wanted.emit())
	_button(rows, tr("END_MAPS" if world.quest == null else "MENU_CAMPAIGN"), func(): maps_wanted.emit())


static func _what_happened(world: World) -> String:
	if world.quest != null:
		return "" if world.won else world.quest.loss  # a victory has just been told
	if world.setup.is_skirmish():
		return "END_SKIRMISH_WON" if world.won else "END_SKIRMISH_LOST"
	return "END_VICTORY_TEXT" if world.won else "END_DEFEAT_TEXT"


# --- who goes on ------------------------------------------------------------------------------------

func _choose_party(rows: Container) -> void:
	rows.add_child(Carving.embroidery())
	var title := _line(tr("CAMPAIGN_WHO_GOES"))
	title.theme_type_variation = Carving.HEADING
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Hud.AMBER)
	rows.add_child(title)
	var list := HFlowContainer.new()
	list.alignment = FlowContainer.ALIGNMENT_CENTER
	list.custom_minimum_size.x = 920
	rows.add_child(list)
	for u: Unit in Campaign.candidates(_world).slice(0, SHOWN):
		var button := card(Campaign.remember(u), FACE)
		button.toggle_mode = true
		button.button_pressed = _chosen.size() < Campaign.PARTY
		if button.button_pressed:
			_chosen.append(u)
		button.toggled.connect(_on_chosen.bind(button, u))
		list.add_child(button)
		people.append(button)
	var note := _line(tr("CAMPAIGN_WHO_GOES_TIP"))
	note.add_theme_color_override("font_color", Hud.MUTED)
	rows.add_child(note)
	_mark()


## Everybody who has lived to see the end of the story.
func _show_heroes(rows: Container) -> void:
	rows.add_child(Carving.embroidery())
	var title := _line(tr("CAMPAIGN_TO_THE_END"))
	title.theme_type_variation = Carving.HEADING
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Hud.AMBER)
	rows.add_child(title)
	var list := HFlowContainer.new()
	list.alignment = FlowContainer.ALIGNMENT_CENTER
	list.custom_minimum_size.x = 920
	rows.add_child(list)
	for u: Unit in Campaign.candidates(_world).slice(0, SHOWN):
		var picture := card(Campaign.remember(u), FACE)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		list.add_child(picture)
		people.append(picture)


func _on_chosen(on: bool, button: Button, u: Unit) -> void:
	if on and _chosen.size() == Campaign.PARTY:
		button.set_pressed_no_signal(false)  # somebody has to stay first
		return
	if on:
		_chosen.append(u)
	else:
		_chosen.erase(u)
	Campaign.finish(_world.quest.id, _chosen.map(Campaign.remember), Campaign.met(_world))
	_mark()


func _mark() -> void:
	for button in people:
		button.modulate = Color.WHITE if button.button_pressed else Color(1, 1, 1, 0.68)


## A person of the campaign: the portrait, the name, the trade and what they carry.
static func card(person: Dictionary, face: float) -> Button:
	var def := Library.unit(StringName(person["id"]))
	var button := Button.new()
	button.custom_minimum_size = Vector2(face + 34.0, face + 64.0)
	button.focus_mode = Control.FOCUS_NONE
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var portrait := PersonPortrait.new()
	portrait.custom_minimum_size = Vector2(face, face)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.show_person(def.outfit_for(MotionLibrary.face_gender(person["face"])), person["face"], person["animal"] == "falcon")
	box.add_child(portrait)
	var name := _line(person["name"])
	name.add_theme_font_size_override("font_size", 16)
	box.add_child(name)
	var trade := _line(button.tr(def.name_key))
	trade.add_theme_font_size_override("font_size", 13)
	trade.add_theme_color_override("font_color", Color(Hud.LINEN, 0.85))
	box.add_child(trade)
	for label: Label in [name, trade]:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var carried: PackedStringArray = []
	if person["item"] != "":
		carried.append(button.tr(Library.item(StringName(person["item"])).name_key))
		var picture := TextureRect.new()
		picture.texture = Item.picture(Library.item(StringName(person["item"])))
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.position = Vector2(face - 8.0, 6.0)
		picture.size = Vector2(36, 36)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(picture)
	if person["animal"] != "":
		carried.append(button.tr(Library.companion(StringName(person["animal"])).name_key))
	button.tooltip_text = " · ".join([person["name"], button.tr(def.name_key)] + Array(carried))
	return button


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
	button.text = text
	button.custom_minimum_size = Vector2(260, 40)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(pressed)
	rows.add_child(button)
