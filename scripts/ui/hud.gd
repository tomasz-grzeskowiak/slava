class_name Hud
extends CanvasLayer
## Game interface: resource counters at the top, the way back to the maps, the mission goal
## and raid timer at the top right, the selected unit or building at the bottom left
## with its actions (recruit, rally flag, build, promote, traps, artefact, companion), short messages, alerts, pause and the
## end-of-mission screen. How it looks is said in Carving.

signal again_wanted  # the same map from the start
signal maps_wanted   # back to the choice of maps
signal mission_wanted(id: String)  # the next one of the campaign
signal save_wanted
signal load_wanted

const WOOD := Color(0.16, 0.11, 0.075, 0.94)
const WOOD_LIGHT := Color(0.24, 0.17, 0.11, 1.0)
const AMBER := Color(0.86, 0.6, 0.24)
const LINEN := Color(0.95, 0.9, 0.78)
const MUTED := Color(0.78, 0.72, 0.6)
const ALERT := Color(1.0, 0.55, 0.42)
const PRICE_ICON := 18.0
const ROW_WIDTH := 720.0  # buttons that do not fit go to another row
const BUILD_ORDER: Array[StringName] = [&"barn", &"apiary", &"woodcutters_hut", &"hunters_hut", &"warriors_hut", &"shrine", &"gate", &"watchtower"]
const MAX_SPEED := 4
const HINT_TIME := 60.0
const SOON := 1800.0  # seconds; a raid that is farther away than this never comes
const ALERT_GAP := 6.0  # seconds between two "under attack" messages

var world: World
var selection: SelectionController

var _counters: Dictionary = {}
var _panel: PanelContainer
var _portrait: TextureRect  # buildings and animals
var _person: PersonPortrait
var _name: Label
var _kind: Label
var _hp: ProgressBar
var _status: Label
var minimap: Minimap
var _actions: VBoxContainer  # rows of buttons
var _allowed: Dictionary = {}  # button -> Callable, true when it can be pressed now
var _captions: Dictionary = {}  # button -> Callable, its text now
var _progress: ProgressBar
var _toast: Label
var _toast_time := 0.0
var _refresh := 0.0
var _theme: Theme
var _root: Control
var _objective: Label
var _goals: GoalList  # in a mission of the campaign
var _speech: SpeechBox
var _story: StoryScreen
var _raid: Label
var _herd: Label
var _advice: Label
var _paused: Label
var _placing_hint: Label
var _end: EndScreen
var _maps: Button
var menu: GameMenu
var _was_paused := false  # before the menu was opened
var _tempo: Label
var _hint: Label  # the first keys, only at the beginning
var _alarm_place := Vector2.INF  # where the last alert came from
var _alert_time := -100.0
var _villages: Dictionary = {}  # side -> its line in a skirmish


func bind(game_world: World, controller: SelectionController) -> void:
	world = game_world
	selection = controller
	_build()
	world.bank.changed.connect(func(_k, _v): _update_counters())
	selection.selection_changed.connect(func(_s): _rebuild_actions(); _update_info())
	world.message.connect(show_message)
	if world.quest != null:
		world.quest_changed.connect(_on_quest_changed)
		world.told.connect(func(who, key): _speech.say(who, key))
	if _net() != null:
		_net().said.connect(show_message)
	world.attacked.connect(_on_attacked)
	world.game_over.connect(_on_game_over)
	world.building_completed.connect(func(_b): _rebuild_actions())
	world.unit_promoted.connect(func(_u): _rebuild_actions(); _update_info())
	world.building_turned.connect(func(_b): _update_info())
	world.belongings_changed.connect(func(_u): _rebuild_actions(); _update_info())
	world.rally_changed.connect(func(_b): _rebuild_actions())
	world.gate_changed.connect(func(_g): _rebuild_actions(); _update_info())
	world.animal_tamed.connect(func(_a): _rebuild_actions(); _update_info())
	world.garrison_changed.connect(func(_t): _rebuild_actions(); _update_info())
	selection.placement_changed.connect(func(on):
		_placing_hint.visible = on
		_placing_hint.text = _placing_text())
	_update_counters()
	_update_info()


func _build() -> void:
	_theme = Carving.theme()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme
	add_child(root)
	_root = root
	if Scenery.is_rich():
		var edges := ColorRect.new()
		edges.set_anchors_preset(Control.PRESET_FULL_RECT)
		edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edges.material = ShaderMaterial.new()
		(edges.material as ShaderMaterial).shader = preload("res://scripts/ui/vignette.gdshader")
		root.add_child(edges)

	# Resources
	var top := PanelContainer.new()
	top.position = Vector2(10, 8)
	top.add_theme_stylebox_override("panel", Carving.panel(17.0))
	root.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	top.add_child(row)
	for kind in ResourceBank.KINDS:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 7)
		chip.tooltip_text = tr("RES_" + String(kind).to_upper())
		var icon := ResourceIcon.new()
		icon.kind = kind
		chip.add_child(icon)
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 22)
		label.custom_minimum_size.x = 26
		chip.add_child(label)
		var caption := Label.new()
		caption.text = tr("RES_" + String(kind).to_upper())
		caption.add_theme_color_override("font_color", MUTED)
		chip.add_child(caption)
		row.add_child(chip)
		_counters[kind] = label

	var corner_top := PanelContainer.new()
	corner_top.add_theme_stylebox_override("panel", Carving.panel(14.0))
	corner_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	corner_top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner_top.position = Vector2(-10, 8)
	root.add_child(corner_top)
	var corner_row := HBoxContainer.new()
	corner_row.add_theme_constant_override("separation", 16)
	corner_top.add_child(corner_row)
	var title := Label.new()
	title.text = "  " + tr(world.map.title_key)
	title.add_theme_color_override("font_color", AMBER)
	title.add_theme_font_size_override("font_size", 22)
	title.theme_type_variation = Carving.HEADING
	corner_row.add_child(title)
	_maps = Button.new()
	_maps.text = tr("HUD_MENU")
	_maps.tooltip_text = tr("HUD_MENU_TIP")
	_maps.focus_mode = Control.FOCUS_NONE
	_maps.pressed.connect(open_menu)
	corner_row.add_child(_maps)

	# Mission goal and raid timer
	var goal := PanelContainer.new()
	goal.anchor_left = 1.0
	goal.anchor_right = 1.0
	goal.offset_left = -384.0
	goal.offset_right = -10.0
	goal.offset_top = 76.0
	goal.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(goal)
	var goal_box := VBoxContainer.new()
	goal_box.add_theme_constant_override("separation", 2)
	goal.add_child(goal_box)
	var goal_title := Label.new()
	goal_title.text = tr("HUD_OBJECTIVE")
	goal_title.add_theme_color_override("font_color", AMBER)
	goal_title.add_theme_font_size_override("font_size", 19)
	goal_title.theme_type_variation = Carving.HEADING
	goal_box.add_child(goal_title)
	_objective = Label.new()
	_objective.text = tr(world.map.objective_key) if world.map.objective_key != "" else ""
	if world.setup.is_skirmish():
		_objective.text = tr("GOAL_SKIRMISH")
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.custom_minimum_size = Vector2(336, 0)
	goal_box.add_child(_objective)
	if world.setup.is_skirmish():
		goal_box.add_child(_make_villages())
	if world.quest != null:
		_objective.visible = false
		_goals = GoalList.new()
		_goals.setup(world.quest)
		_goals.place_wanted.connect(func(point): selection.camera.look_at_point(Iso.grid_to_world(point)))
		goal_box.add_child(_goals)
	_raid = Label.new()
	_raid.add_theme_color_override("font_color", ALERT)
	goal_box.add_child(_raid)
	_herd = Label.new()
	_herd.add_theme_color_override("font_color", MUTED)
	goal_box.add_child(_herd)
	_advice = Label.new()
	_advice.add_theme_color_override("font_color", AMBER)
	_advice.add_theme_font_size_override("font_size", 14)
	_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advice.custom_minimum_size = Vector2(336, 0)
	goal_box.add_child(_advice)

	# The whole map
	var corner := PanelContainer.new()
	corner.add_theme_stylebox_override("panel", Carving.frame())
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.position = Vector2(-10, -10)
	corner.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(corner)
	minimap = Minimap.new()
	minimap.setup(world, selection.camera)
	corner.add_child(minimap)

	# Selection panel
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.position = Vector2(10, -10)
	_panel.custom_minimum_size = Vector2(600, 176)
	root.add_child(_panel)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	_panel.add_child(body)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Carving.frame())
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	body.add_child(frame)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(PersonPortrait.SIZE, PersonPortrait.SIZE)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(_portrait)
	_person = PersonPortrait.new()
	frame.add_child(_person)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	body.add_child(info)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 28)
	_name.theme_type_variation = Carving.HEADING
	_name.add_theme_color_override("font_color", AMBER)
	info.add_child(_name)
	_kind = Label.new()
	_kind.add_theme_color_override("font_color", MUTED)
	info.add_child(_kind)
	_hp = ProgressBar.new()
	_hp.custom_minimum_size = Vector2(0, 14)
	_hp.show_percentage = false
	info.add_child(_hp)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(400, 0)
	info.add_child(_status)
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 6)
	info.add_child(_actions)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(0, 10)
	_progress.show_percentage = false
	_progress.visible = false
	info.add_child(_progress)

	# Messages and hint
	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.position.y = 100
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_color_override("font_color", LINEN)
	_toast.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.04))
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(_toast)
	_hint = Label.new()
	_hint.text = tr("HUD_HINT")
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_stylebox_override("normal", Carving.ribbon())
	_hint.position = Vector2(12, 76)  # under the resource bar, clear of the panels
	_hint.visible = world.time < HINT_TIME
	root.add_child(_hint)
	_speech = SpeechBox.new()
	_speech.position = Vector2(10, 108)
	root.add_child(_speech)
	_tempo = big_label("", 18, AMBER)
	_tempo.position = Vector2(16, 106)
	root.add_child(_tempo)

	_placing_hint = big_label(tr("HUD_PLACING"), 20, LINEN)
	_placing_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_placing_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_placing_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_placing_hint.visible = false
	root.add_child(_placing_hint)
	_paused = big_label(tr("HUD_PAUSED"), 48, AMBER)
	_paused.theme_type_variation = Carving.HEADING
	_paused.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_paused.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_paused.grow_vertical = Control.GROW_DIRECTION_BOTH
	_paused.visible = false
	root.add_child(_paused)


static func big_label(text: String, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.95))
	label.add_theme_constant_override("outline_size", 8)
	return label


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"help") or (event.is_action_pressed(&"deselect") and (menu != null or (selection.selected.is_empty() and not selection.is_busy()))):
		if menu == null:
			open_menu()
		else:
			close_menu()
	elif event.is_action_pressed(&"alarm") and _alarm_place != Vector2.INF:
		selection.camera.look_at_point(_alarm_place)
	elif event.is_action_pressed(&"home"):
		_go_home()
	elif event.is_action_pressed(&"faster"):
		_change_speed(1)
	elif event.is_action_pressed(&"slower"):
		_change_speed(-1)
	elif event.is_action_pressed(&"save") and not world.finished:
		save_wanted.emit()
	elif event.is_action_pressed(&"load"):
		load_wanted.emit()
	elif event.is_action_pressed(&"mute"):
		show_message(tr("MSG_SOUND_OFF" if SoundBoard.toggle() else "MSG_SOUND_ON"))
	elif event.is_action_pressed(&"pause") and not world.finished and menu == null:
		if _net() != null:
			_net().ask_for_pause()
		else:
			world.paused = not world.paused
			_paused.visible = world.paused
	else:
		return
	if is_inside_tree():  # loading a game takes this screen away
		get_viewport().set_input_as_handled()


## To the first house that still stands.
func _go_home() -> void:
	for b in world.buildings:
		if b.owner_id == world.me and not b.dead and World.is_house(b):
			selection.camera.look_at_point(b.position)
			return


func _change_speed(by: int) -> void:
	if _net() != null:
		show_message(tr("MSG_NET_SPEED"))
		return
	World.set_speed(clampi(World.speed() + by, 1, MAX_SPEED))
	_tempo.text = tr("HUD_SPEED") % World.speed() if World.speed() > 1 else ""


## The connection, in a game over the network.
static func _net() -> NetGame:
	return NetGame.current if is_instance_valid(NetGame.current) and NetGame.current.playing else null


func _process(delta: float) -> void:
	if _net() != null:
		_paused.visible = _net().paused or _net().waits_for != ""
		_paused.text = tr("HUD_PAUSED") if _net().paused else tr("NET_WAITS_FOR") % _net().waits_for
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)
	_refresh -= delta
	if _refresh <= 0.0 and world != null:
		_refresh = 0.15
		_update_info()
		_update_goal()
		if _hint.visible:
			_hint.modulate.a = clampf((HINT_TIME - world.time) / 2.0, 0.0, 1.0)
			_hint.visible = world.time < HINT_TIME
	if _placing_hint.visible:
		_placing_hint.text = _placing_text()
		var above := _panel.global_position.y if _panel.visible else get_viewport().get_visible_rect().size.y
		_placing_hint.position.y = above - _placing_hint.size.y - 8.0


func _placing_text() -> String:
	if selection.trapping:
		return tr("HUD_TRAPPING") % selection.traps_left()
	if selection.paving:
		return tr("HUD_PAVING")
	if selection.clearing:
		return tr("HUD_CLEARING") % selection.drawn_clearing().size()
	if selection.walling:
		var plan := selection.drawn_wall()
		return tr("HUD_WALLING") % [plan.size(), world.wall_price(plan)]
	if selection.aiming:
		return tr("HUD_AIMING")
	if selection.flagging:
		return tr("HUD_FLAGGING")
	if selection.placing == null:
		return ""
	var text := tr("HUD_PLACING" if selection.moving == null else "HUD_MOVING")
	if selection.placing.makes_honey:
		var flowers := selection.ghost_flowers().size()
		text = tr("HUD_PLACING_APIARY") % [flowers, Apiary.rate_text(flowers * world.economy.honey_per_flower)]
	return text if selection.ghost_error == "" else "%s\n%s" % [tr(selection.ghost_error), text]


func show_message(text: String) -> void:
	_toast.add_theme_color_override("font_color", LINEN)
	_toast.text = text
	_toast_time = 2.5
	_toast.modulate.a = 1.0


## Who plays: a line for each village in its colour.
func _make_villages() -> Control:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	for v: Village in world.villages.values():
		var line := Label.new()
		line.add_theme_color_override("font_color", World.colour_of(v.side).lightened(0.15))
		var swatch := ColorRect.new()  # not a letter: a web page has no font with a full square
		swatch.color = World.colour_of(v.side).lightened(0.15)
		swatch.custom_minimum_size = Vector2(10, 10)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(swatch)
		row.add_child(line)
		list.add_child(row)
		_villages[v.side] = line
	return list


func _update_villages() -> void:
	for side: int in _villages:
		var v := world.village(side)
		var line: Label = _villages[side]
		line.text = world.name_of(side)
		if side == world.me:
			line.text += "  ·  " + tr("HUD_YOU")
		elif world.allied(side, world.me):
			line.text += "  ·  " + tr("HUD_ALLY")
		if v.is_computer():
			line.text += "  ·  " + tr("LEVEL_" + String(MatchSetup.Level.keys()[v.mind.level]))
		if v.is_over:
			line.text += "  ·  " + tr("HUD_FELL")
			(line.get_parent() as Control).modulate.a = 0.55


func _update_goal() -> void:
	_update_villages()
	var ai := world.enemy_ai
	var parts: PackedStringArray = []
	var stage_left := world.quest.time_left() if world.quest != null else -1.0
	if stage_left >= 0.0:
		parts.append(tr(world.quest.current()["until_key"]) % [int(ceil(stage_left)) / 60, int(ceil(stage_left)) % 60])
	if _goals != null:
		_goals.refresh()
	if ai.camp() != null and ai.time_to_raid < SOON:
		var left := maxi(0, int(ceil(ai.time_to_raid)))
		parts.append(tr("HUD_NEXT_RAID") % [left / 60, left % 60])
	var raiders := ai.raiders_alive()
	if raiders > 0:
		parts.append(tr("HUD_RAIDERS") % raiders)
	_raid.text = "\n".join(parts)
	_raid.visible = not parts.is_empty()
	var cows := world.count_units(&"cow")
	_herd.text = tr("HUD_HERD") % [cows, world.count_alive(world.me) - cows]
	var idle := world.idle_builders().size()
	if idle > 0:
		_herd.text += "\n" + tr("HUD_IDLE") % idle
	var advice := Advisor.advice(world) if Advisor.is_on() else ""
	_advice.visible = advice != ""
	_advice.text = tr("HUD_ADVICE") % tr(advice)


## A short alert when the enemy hits the herd or the village (not too often). An army far away
## from the village knows by itself that it is fighting.
func _on_attacked(node: Node2D) -> void:
	if node.owner_id != world.me or world.time - _alert_time < ALERT_GAP:
		return
	if node is Unit and not (node as Unit).def.is_animal and not world.is_near_village((node as Unit).grid_pos):
		return
	_alert_time = world.time
	_alarm_place = node.position
	var herd := node is Unit and (node as Unit).def.is_animal
	show_message(tr("MSG_HERD_ATTACKED" if herd else "MSG_VILLAGE_ATTACKED"))
	world.sounded.emit(&"alarm", selection.camera.position)
	_toast.add_theme_color_override("font_color", ALERT)


func _whose(side: int) -> String:
	if side == World.WILD or not world.setup.is_skirmish():
		return tr("HUD_WILD" if side == World.WILD else "HUD_ENEMY")
	return "%s  ·  %s" % [world.name_of(side), tr("HUD_ALLY" if world.allied(side, world.me) else "HUD_ENEMY")]


func _update_counters() -> void:
	for kind in _counters:
		_counters[kind].text = str(world.bank.get_amount(kind))


func _update_info() -> void:
	var sel: Array = selection.selected.filter(func(n): return is_instance_valid(n))
	_panel.visible = not sel.is_empty()
	if sel.is_empty():
		return
	var first: Node2D = sel[0]
	for n in sel:  # people before animals in the portrait
		if n is Unit and not n.def.is_animal:
			first = n
			break
	if sel.size() > 1:
		_name.text = tr("HUD_SELECTED_MANY") % sel.size()
		_kind.text = ", ".join(sel.map(func(n): return n.display_name))
		_set_portrait(first)
		_hp.visible = false
		var foes := selection.targets()
		_status.text = Unit.attack_text(foes[0]) if foes.size() == 1 else ""
		if foes.size() > 1:
			_status.text = tr("HUD_TARGETS") % ", ".join(foes.map(func(n): return n.display_name))
		_progress.visible = false
		_update_buttons()
		return
	_hp.visible = true
	_set_portrait(first)
	_name.text = first.display_name
	if first is Unit:
		var u := first as Unit
		var kind := tr(u.def.name_key)
		if not u.def.is_animal and u.owner_id == world.me:
			kind += "  ·  " + tr("HUD_LEVEL") % u.def.tier
		if u.owner_id != world.me:
			kind += "  ·  " + _whose(u.owner_id)
		_kind.text = kind
		_hp.max_value = u.def.max_hp
		_hp.value = u.hp
		_status.text = u.status_text()
		_progress.visible = false
	elif first is Companion:
		_kind.text = tr("HUD_WILD" if first.is_wild() else "HUD_COMPANION_KIND")
		_hp.visible = false
		_status.text = first.status_text()
		_progress.visible = false
	elif first is Item:
		_kind.text = tr("HUD_ITEM_KIND") % first.def.power
		_hp.visible = false
		_status.text = first.status_text()
		_progress.visible = false
	elif first is Building:
		var b := first as Building
		if b.owner_id != world.me:
			_kind.text = _whose(b.owner_id)
		else:
			_kind.text = tr("HUD_SLOTS") % [b.slots.used(), b.slots.capacity] if b.slots.capacity > 0 else ""
			if b.def.companion_slots > 0:
				_kind.text += "  ·  " + tr("HUD_ANIMALS") % [b.companions_kept(), b.def.companion_slots]
		_hp.max_value = b.def.max_hp
		_hp.value = b.hp
		_status.text = b.status_text()
		_progress.visible = not b.queue.is_empty() or not b.constructed or b is Apiary
		if not b.constructed:
			_progress.value = b.build_progress * 100.0
		elif b is Apiary:
			_progress.value = b.honey * 100.0
		elif _progress.visible:
			_progress.value = b.progress * 100.0
			_status.text += "\n" + tr("HUD_RECRUITING") % tr(Library.trainee(b.queue[0]).name_key) + ("  (+%d)" % (b.queue.size() - 1) if b.queue.size() > 1 else "")
	_update_buttons()


func _set_portrait(node: Node2D) -> void:
	var person: bool = node is Unit and not (node as Unit).def.is_animal
	_person.visible = person
	_portrait.visible = not person
	if person:
		_person.show_person((node as Unit).visual_id, (node as Unit).face_id, (node as Unit).companion is FlyingCompanion, (node as Unit).owner_id)
	elif node is Companion:
		_portrait.texture = Companion.portrait((node as Companion).def)
	elif node is Item:
		_portrait.texture = Item.picture((node as Item).def)
	elif node is Unit:
		_portrait.texture = AnimalLibrary.portrait((node as Unit).visual_id)
	else:
		var b := node as Building
		_portrait.texture = Library.portrait(b.def.picture(b.front))
	_portrait.flip_h = node is Building and (node as Building).def.is_mirrored((node as Building).front)


func _update_buttons() -> void:
	for button in _allowed:
		button.disabled = not _allowed[button].call()
		for icon in button.get_children():
			icon.modulate.a = 0.4 if button.disabled else 1.0
	for button in _captions:
		button.text = _captions[button].call()


func _rebuild_actions() -> void:
	for c in _actions.get_children():
		_actions.remove_child(c)
		c.queue_free()
	_allowed.clear()
	_captions.clear()
	var own := selection.own_units()
	if own.any(func(u): return u.def.build_rate > 0.0):
		_add_build_row()
	if own.size() == 1 and selection.selected.size() == 1:
		_add_promotion_row(own[0])
		_add_item_row(own[0])
		_add_companion_row(own[0])
	elif own.size() > 1:
		_add_group_promotions(own)
	if own.any(func(u): return u.def.damage > 0):
		var row := _add_row("HUD_FIGHT_TITLE")
		_add_button(row, "attack", tr("HUD_ATTACK"), "HUD_ATTACK_TIP", func(): return true, selection.start_aiming)
		if own.any(func(u): return u.def.trap_limit > 0):
			_add_button(row, "set_traps", tr("HUD_TRAP"), "HUD_TRAP_TIP", func(): return selection.traps_left() > 0, selection.start_trapping)
	if selection.selected.size() == 1 and selection.selected[0] is Building and selection.selected[0].owner_id == world.me:
		_add_building_row(selection.selected[0])
	_update_buttons()


func _add_build_row() -> void:
	var row := _add_row("HUD_BUILD_TITLE")
	_add_button(row, "build_road", tr("HUD_ROAD"), "HUD_ROAD_TIP", func(): return true, selection.start_road)
	_add_button(row, "clear_road", tr("HUD_CLEAR"), "HUD_CLEAR_TIP", func(): return true, selection.start_clearing)
	var defence := _add_row("HUD_DEFENCE_TITLE")
	var stakes := Library.building(&"palisade")
	_show_price(_add_button(defence, "build_palisade", tr("HUD_WALL") % int(stakes.cost["milk"]), "HUD_WALL_TIP",
			func(): return world.bank.can_afford(stakes.cost), selection.start_wall, PRICE_ICON))
	for id in BUILD_ORDER + Library.building_ids().filter(func(other): return not other in BUILD_ORDER):
		var def := Library.building(id)
		if def.buildable and def != stakes:
			_show_price(_add_button(defence if def.wall or def.garrison > 0 else row, "build_" + id, tr("HUD_BUILD") % [tr(def.name_key), int(def.cost.get("milk", 0))], def.role_key,
					func(): return world.bank.can_afford(def.cost), selection.start_placement.bind(id), PRICE_ICON))


## A small milk jug after the number, instead of a word.
func _show_price(button: Button) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var icon := ResourceIcon.new()
	icon.kind = &"milk"
	icon.scale = Vector2.ONE * 0.7
	button.add_child(icon)
	icon.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	icon.offset_left = -icon.custom_minimum_size.x * icon.scale.x - 3.0
	icon.offset_top = -icon.custom_minimum_size.y * icon.scale.y * 0.5


func _add_promotion_row(unit: Unit) -> void:
	if unit.def.specializations.is_empty():
		return
	var row := _add_row("HUD_PROMOTE_TITLE")
	for id in unit.def.specializations:
		var def := Library.unit(id)
		_add_button(row, "promote_" + id, tr("HUD_PROMOTE") % [tr(def.name_key), int(def.upgrade_cost.get("honey", 0))], def.role_key,
				func(): return world.bank.can_afford(def.upgrade_cost), _on_promote.bind(unit, id))


## Two buttons for each trade in the group. One promotes as many people as the honey is enough
## for and says how many that is.
func _add_group_promotions(group: Array) -> void:
	var row: HBoxContainer = null
	var seen := {}
	for u in group:
		if u.def.specializations.is_empty() or seen.has(u.def.id):
			continue
		seen[u.def.id] = true
		if row == null:
			row = _add_row("HUD_PROMOTE_TITLE")
		for id in u.def.specializations:
			var def := Library.unit(id)
			var button := _add_button(row, "promote_" + id, _group_promotion_text(group, def), def.role_key,
					func(): return world.bank.can_afford(def.upgrade_cost) and not world.can_become(group, id).is_empty(), _on_promote_group.bind(group, id))
			button.tooltip_text += "\n" + tr("HUD_PROMOTE_MANY_TIP")
			_captions[button] = _group_promotion_text.bind(group, def)


func _group_promotion_text(group: Array, def: UnitDef) -> String:
	var price := int(def.upgrade_cost["honey"])
	var people := world.can_become(group, def.id).size()
	var paid := mini(people, world.bank.get_amount(&"honey") / price)
	if paid == 0:
		return tr("HUD_PROMOTE") % [tr(def.name_key), price]
	return tr("HUD_PROMOTE_MANY") % [tr(def.name_key), paid, people, paid * price]


## The artefact of a person: picture, name, what it does.
func _add_item_row(unit: Unit) -> void:
	if unit.item == null:
		return
	var item := unit.item
	var row := _add_row("HUD_ITEM_TITLE")
	var icon := TextureRect.new()
	icon.texture = Item.picture(item.def)
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var title := Label.new()
	title.text = tr("HUD_ITEM_NAME") % [item.display_name, item.def.power]
	text.add_child(title)
	var effect := Label.new()
	effect.text = item.def.effect_text()
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.custom_minimum_size.x = 280
	effect.add_theme_font_size_override("font_size", 13)
	effect.add_theme_color_override("font_color", MUTED)
	text.add_child(effect)
	_add_button(row, "lay_item", tr("HUD_ITEM_LAY"), "HUD_ITEM_LAY_TIP", func(): return unit.item != null, _on_take_away.bind(unit, item))


func _add_companion_row(unit: Unit) -> void:
	if unit.companion == null:
		return
	_add_button(_add_row("HUD_COMPANION_TITLE"), "put_down", tr("HUD_PUT_DOWN") % unit.companion.display_name, "HUD_PUT_DOWN_TIP",
			func(): return unit.companion != null, _on_take_away.bind(unit, unit.companion))


func _add_building_row(b: Building) -> void:
	var row := _add_row("")
	var animals := _add_row("HUD_COMPANION_TITLE") if not b.def.companions.is_empty() else row
	for id in b.def.recruits:
		var def := Library.unit(id)
		_add_button(row, "recruit_" + id, tr("HUD_RECRUIT") % [tr(def.name_key), int(def.cost.get("milk", 0))], def.role_key,
				func(): return World.alive(b) and b.can_recruit(id) == "", _on_recruit.bind(b, id))
	for id in b.def.companions:
		var def := Library.companion(id)
		_add_button(animals, "buy_" + id, tr("HUD_BUY") % [tr(def.name_key), int(def.cost.get("milk", 0))], def.role_key,
				func(): return World.alive(b) and b.can_recruit(id) == "", _on_recruit.bind(b, id))
	if b is Tower:
		_add_button(row, "come_down", tr("HUD_COME_DOWN"), "HUD_COME_DOWN_TIP", func(): return b.guest != null, world.orders.give.bind(&"leave_tower", [b]))
	if b is Wall:
		if b.is_gate():
			_add_gate_row(b)
		_add_button(row, "take_down", tr("HUD_TAKE_DOWN"), "HUD_TAKE_DOWN_TIP", func(): return World.alive(b), world.orders.give.bind(&"demolish", [b]))
		return
	if not b.def.recruits.is_empty():
		_add_button(row, "flag", tr("HUD_FLAG"), "HUD_FLAG_TIP", func(): return true, selection.start_flag)
		if b.rally != Building.NOWHERE:
			_add_button(row, "no_flag", tr("HUD_NO_FLAG"), "HUD_NO_FLAG_TIP", func(): return true, world.orders.give.bind(&"rally", [b, b.center_grid()]))
	_add_place_row(b)


## Everything about where the building stands. Demolishing takes two clicks.
func _add_place_row(b: Building) -> void:
	var row := _add_row("HUD_PLOT_TITLE")
	_add_button(row, "turn", tr("HUD_TURN"), "HUD_TURN_TIP" if b.def.needs_road else "HUD_TURN_FREE_TIP",
			func(): return world.can_turn(b), selection.turn_selected)
	_add_button(row, "move", tr("HUD_MOVE"), "HUD_MOVE_DECOR_TIP" if b.def.decor else "HUD_MOVE_TIP",
			func(): return world.can_move(b), selection.move_selected)
	var button := _add_button(row, "demolish", tr("HUD_DEMOLISH"), "HUD_DEMOLISH_TIP", func(): return World.alive(b), _on_demolish)
	_captions[button] = _demolish_text.bind(b)


func _demolish_text(b: Building) -> String:
	if selection.asks_to_confirm():
		return tr("HUD_DEMOLISH_SURE")
	var milk := int(world.refund_for(b).get("milk", 0)) if World.alive(b) else 0
	return tr("HUD_DEMOLISH") if milk == 0 else tr("HUD_DEMOLISH_FOR") % milk


func _on_demolish() -> void:
	selection.demolish_selected()
	_update_buttons()


## Who may go through: the button of the present setting is lit.
func _add_gate_row(gate: Wall) -> void:
	var row := _add_row("HUD_GATE_TITLE")
	_actions.move_child(row, 0)
	for mode in [Wall.Mode.AUTO, Wall.Mode.OPEN, Wall.Mode.SHUT]:
		var id: String = ["auto", "open", "shut"][mode]
		var button := _add_button(row, "gate_" + id, tr("HUD_GATE_" + id.to_upper()), "GATE_" + id.to_upper(), func(): return World.alive(gate), world.orders.give.bind(&"gate", [gate, mode]))
		button.toggle_mode = true
		button.set_pressed_no_signal(gate.mode == mode)


func _add_row(title_key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_actions.add_child(row)
	if title_key != "":
		var caption := Label.new()
		caption.text = tr(title_key)
		caption.add_theme_color_override("font_color", AMBER)
		caption.custom_minimum_size.x = 64  # buttons of all rows start in one line
		row.add_child(caption)
	return row


## `more` is room for something after the text.
func _add_button(row: HBoxContainer, id: String, text: String, tip_key: String, allowed: Callable, pressed: Callable, more := 0.0) -> Button:
	var button := Button.new()
	button.name = id
	button.text = text
	button.tooltip_text = tr(tip_key)
	button.pressed.connect(pressed)
	_allowed[button] = allowed
	var last: HBoxContainer = row.get_meta("last", row)
	last.add_child(button)
	if more > 0.0:
		button.custom_minimum_size.x = button.get_combined_minimum_size().x + more
	if last.get_combined_minimum_size().x > ROW_WIDTH and last.get_child_count() > 2:
		last.remove_child(button)
		var next := _add_row("")
		_actions.move_child(next, last.get_index() + 1)
		var indent := Control.new()
		indent.custom_minimum_size.x = 64
		next.add_child(indent)
		next.add_child(button)
		row.set_meta("last", next)
	return button


func _on_promote(unit: Unit, into: StringName) -> void:
	if World.alive(unit):
		world.orders.give(&"promote", [[unit], into])


func _on_promote_group(group: Array, into: StringName) -> void:
	world.orders.give(&"promote", [group, into])


func _on_take_away(unit: Unit, thing: Node2D) -> void:
	if World.alive(unit):
		world.orders.give(&"take_away", [unit, thing])


func _on_recruit(b: Building, unit_id: StringName) -> void:
	world.orders.give(&"recruit", [b, unit_id])
	_update_info()


# --- leaving the map -------------------------------------------------------------

## The game waits while the menu is open, unless others play too.
func open_menu() -> void:
	if _end != null or menu != null or _story != null:
		return
	_was_paused = world.paused
	world.paused = _net() == null
	_paused.visible = false
	menu = GameMenu.new()
	menu.setup(_net() == null)
	menu.closed.connect(close_menu)
	menu.maps_wanted.connect(func(): maps_wanted.emit())
	menu.load_wanted.connect(func(): load_wanted.emit())
	menu.save_wanted.connect(func():
		close_menu()
		save_wanted.emit())
	_root.add_child(menu)


func close_menu() -> void:
	world.paused = _was_paused
	_paused.visible = _was_paused
	menu.queue_free()
	menu = null


# --- the story of the campaign -----------------------------------------------------

func _on_quest_changed() -> void:
	_goals.rebuild()


## The people of the story say what this mission is about; the village waits.
func tell_beginning() -> void:
	world.paused = true
	_tell(world.quest.mission()["story"], tr("STORY_START"), func():
		world.paused = false
		say_again())


## The words of this stage, for somebody who has just come to the screen.
func say_again() -> void:
	var words: Dictionary = world.quest.current().get("say", {})
	if not words.is_empty():
		_speech.say(words["who"], words["key"])


func _tell(pages: Array, last_word: String, after: Callable) -> void:
	_story = StoryScreen.open(pages, tr(world.map.title_key), last_word)
	_story.chosen.connect(func(answer): Campaign.choose(world.quest.id, answer))
	_story.finished.connect(func():
		_story.queue_free()
		_story = null
		after.call())
	_root.add_child(_story)


# --- end of the game --------------------------------------------------------------

func _on_game_over(victory: bool) -> void:
	selection.cancel_placement()
	if menu != null:
		close_menu()
	_paused.visible = false
	_speech.visible = false
	if victory and world.quest != null:
		Campaign.finish(world.quest.id, Campaign.candidates(world).slice(0, Campaign.PARTY).map(Campaign.remember), Campaign.met(world))
		_tell(world.quest.mission()["ending"], tr("STORY_NEXT"), _show_end)
	else:
		_show_end()


func _show_end() -> void:
	_end = EndScreen.new()
	_end.setup(world, _net() == null)
	_end.again_wanted.connect(func(): again_wanted.emit())
	_end.maps_wanted.connect(func(): maps_wanted.emit())
	_end.mission_wanted.connect(func(id): mission_wanted.emit(id))
	_root.add_child(_end)


## A plain panel in the colours of the game.
static func box(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(10)
	return box
