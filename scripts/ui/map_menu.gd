class_name MapMenu
extends CanvasLayer
## The first screen: the sign of the game and what one can play, over a living village (TitleScene).
## Then a page: the campaign with its missions, single scenarios against the bandits, a skirmish
## against other villages or a game over the network, with a card for every map. A click on a card starts the game there. In a game over the
## network the host chooses the map, see NetGame.

signal resumed(slot: String)  # go on with a saved game
signal chosen(setup: MatchSetup)

enum Page { CAMPAIGN, SCENARIOS, SKIRMISH, NETWORK, FRONT }

const PAINTED := "res://data/maps/map_%02d.json"
const SMALL_MAP := "res://data/maps/meadow_01.json"
const CARD_WIDTH := 292.0
const GAP := 14
const MISSION_WIDTH := 232.0
const MISSION_HEIGHT := 246.0
const MISSION_GAP := 10
const RIVALS := 3
const NOBODY := -1

## In demos nothing waits for calls from the network.
static var quiet := false

var page := Page.FRONT
var cards: Array[Button] = []  # of the maps
var missions: Dictionary = {}  # of the campaign: id -> its card
var tabs: Array[Button] = []
## Three possible rivals: "level" (MatchSetup.Level or NOBODY) and "with": 0 alone, 1 with the
## player, 2 with the other rivals.
var rivals: Array = []
var bandits := false
var fog := true

var net_name: LineEdit
var net_address: LineEdit
var _network: Container      # opening or joining a game
var _found: Container        # games in the local network
var _beacon: LanBeacon
var _leave: Button
var _names: Array[Label] = []  # of the seats next to the player's own
var _me: Label
var _news := ""              # what went wrong with the connection
var _saved: Container
var _front: Control
var _pages: Control
var _hint: Label
var _skirmish: Container
var _campaign: Control
var _maps: Array[Control] = []  # what shows the maps
var _paths: Array[String] = []


## The pages that can be opened here.
static func ways() -> Array[Page]:
	var out: Array[Page] = [Page.CAMPAIGN, Page.SCENARIOS, Page.SKIRMISH]
	if not Browser.here:
		out.append(Page.NETWORK)
	return out


## The painted maps in their order.
static func maps() -> PackedStringArray:
	var out := PackedStringArray()
	var number := 1
	while FileAccess.file_exists(PAINTED % number):
		out.append(PAINTED % number)
		number += 1
	return out


func _ready() -> void:
	_read_choices()
	_front = _make_front()
	add_child(_front)
	var root := PanelContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = Carving.theme()
	var board := Hud.box(Color(0.09, 0.06, 0.045, 0.86), Color.TRANSPARENT, 0, 0)
	board.content_margin_top = 12.0
	board.content_margin_bottom = 4.0
	root.add_theme_stylebox_override("panel", board)
	add_child(root)
	_pages = root
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	scroll.add_child(column)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var back := Button.new()
	back.name = "back"
	back.text = "‹  " + tr("MENU_BACK")
	back.custom_minimum_size = Vector2(130, 44)
	back.pressed.connect(open.bind(Page.FRONT))
	row.add_child(back)
	row.add_child(_sign(66.0))
	for i in Page.FRONT:
		var tab := Button.new()
		tab.text = tr("MENU_" + String(Page.keys()[i]))
		tab.toggle_mode = true
		tab.custom_minimum_size = Vector2(190, 44)
		tab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tab.pressed.connect(open.bind(i))
		tab.visible = i in ways()
		row.add_child(tab)
		tabs.append(tab)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(Carving.embroidery())
	_hint = _label("", 18, Hud.MUTED)
	column.add_child(_hint)
	_network = _make_network()
	column.add_child(_network)
	_skirmish = _make_options()
	column.add_child(_skirmish)
	_campaign = _make_campaign()
	column.add_child(_campaign)
	var grid := HFlowContainer.new()
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	column.add_child(grid)
	for path in maps():
		var card := _card(MapData.load_file(path))
		grid.add_child(card)
		_add_card(card, path)
	var small := Button.new()
	small.text = tr("MENU_SMALL_MAP") % tr(MapData.load_file(SMALL_MAP).title_key)
	small.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(small)
	_add_card(small, SMALL_MAP)
	_maps = [grid, small]
	open(Page.FRONT)


## The sign, the ways to play and the saved games on the left; the village is seen behind them.
func _make_front() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Carving.theme()
	var shade := TextureRect.new()
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0.08, 0.05, 0.04, 0.88), Color(0.08, 0.05, 0.04, 0.0)])
	fade.offsets = PackedFloat32Array([0.15, 1.0])
	var cloth := GradientTexture2D.new()
	cloth.gradient = fade
	shade.texture = cloth
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 860.0
	root.add_child(shade)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.position.x = 70.0
	column.add_theme_constant_override("separation", 12)
	root.add_child(column)
	column.add_child(_sign(232.0))
	var motto := _label(tr("MENU_MOTTO"), 22, Hud.LINEN)
	motto.theme_type_variation = Carving.HEADING
	column.add_child(motto)
	var gap := Control.new()
	gap.custom_minimum_size.y = 12.0
	column.add_child(gap)
	_saved = _make_saved()
	column.add_child(_saved)
	for i in ways():
		_way(column, tr("MENU_" + String(Page.keys()[i])), open.bind(i))
	if Browser.here:
		_way(column, tr("MENU_FULL_SCREEN"), Browser.toggle_full_screen)
	else:
		_way(column, tr("MENU_QUIT"), func(): get_tree().quit())
	var version := _label(str(ProjectSettings.get_setting("application/config/version")), 13, Hud.MUTED)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.offset_left = 14.0
	version.offset_top = -8.0
	version.offset_bottom = -8.0
	root.add_child(version)
	return root


func _way(column: Container, text: String, pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(330, 52)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 21)
	button.pressed.connect(pressed)
	column.add_child(button)


func _sign(height: float) -> TextureRect:
	var out := TextureRect.new()
	out.texture = Carving.picture("sign")
	out.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.custom_minimum_size = Vector2(height * out.texture.get_width() / out.texture.get_height(), height)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"deselect") and page != Page.FRONT:
		open(Page.FRONT)
		get_viewport().set_input_as_handled()


## What this player has set the last time.
func _read_choices() -> void:
	rivals = Settings.get_value("rivals", [{"level": MatchSetup.Level.EASY, "with": 0}, {"level": NOBODY, "with": 0}, {"level": NOBODY, "with": 0}])
	bandits = Settings.get_value("bandits", false)
	fog = Settings.get_value("fog", true)


func _add_card(card: Button, path: String) -> void:
	card.pressed.connect(func():
		if page == Page.NETWORK:
			NetGame.current.begin(make_setup(path))
		else:
			chosen.emit(make_setup(path)))
	cards.append(card)
	_paths.append(path)


func open(which: int) -> void:
	page = which as Page
	_front.visible = page == Page.FRONT
	_pages.visible = page != Page.FRONT
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i == which)
	if page != Page.NETWORK and _is_connected():
		_hang_up()
	_listen(page == Page.NETWORK)
	if page != Page.FRONT:
		_update()


## The game that a click on the card of this map starts.
func make_setup(path: String) -> MatchSetup:
	if page == Page.SCENARIOS:
		return MatchSetup.mission(path)
	var setup := MatchSetup.new()
	setup.mode = MatchSetup.Mode.SKIRMISH
	setup.map_path = path
	setup.seed_value = randi() % 1000000
	setup.bandits = bandits
	setup.fog = fog
	var people := _people()
	setup.add_seat(MatchSetup.PERSON)
	if not people.is_empty():
		setup.seats[0].merge({"name": NetGame.current.players[people[0]], "peer": people[0]}, true)
	for i in RIVALS:
		var seat: Dictionary
		if i + 1 < people.size():
			seat = setup.add_seat(MatchSetup.PERSON, -1, NetGame.current.players[people[i + 1]])
			seat["peer"] = people[i + 1]
		elif rivals[i]["level"] != NOBODY:
			seat = setup.add_seat(rivals[i]["level"])
		else:
			continue
		seat["team"] = [seat["team"], 0, 9][rivals[i]["with"]]
	return setup


# --- a game over the network ----------------------------------------------------------------

## The numbers of the people in the lobby, the host first; none outside a game over the network.
func _people() -> Array:
	return NetGame.current.players.keys() if page == Page.NETWORK and _is_connected() else []


func _is_guest() -> bool:
	return not _people().is_empty() and not NetGame.current.is_host


static func _is_connected() -> bool:
	return is_instance_valid(NetGame.current) and not NetGame.current.players.is_empty()


## A button for each saved game.
func _make_saved() -> Container:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for slot: String in SaveFile.SLOTS:
		var saved := SaveFile.header(slot)
		if saved.is_empty():
			continue
		var button := Button.new()
		button.name = slot
		var time := int(saved["time"])
		button.text = tr("MENU_RESUME_" + slot.to_upper()) % [tr(saved["title"]), tr(saved["kind"]), time / 60, time % 60]
		button.custom_minimum_size.y = 44
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(func(): resumed.emit(slot))
		row.add_child(button)
	return row


func _make_network() -> Container:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	box.add_child(rows)
	var first := HBoxContainer.new()
	first.add_theme_constant_override("separation", 10)
	rows.add_child(first)
	first.add_child(_label(tr("NET_YOUR_NAME"), 16, Hud.LINEN))
	net_name = _field(first, str(Settings.get_value("name", tr("NET_PLAYER"))), 180)
	net_name.max_length = 16
	var open_game := Button.new()
	open_game.text = tr("NET_OPEN")
	open_game.custom_minimum_size = Vector2(200, 36)
	open_game.pressed.connect(func(): host_game())
	first.add_child(open_game)
	var second := HBoxContainer.new()
	second.add_theme_constant_override("separation", 10)
	rows.add_child(second)
	second.add_child(_label(tr("NET_ADDRESS"), 16, Hud.LINEN))
	net_address = _field(second, str(Settings.get_value("address", "")), 180)
	net_address.placeholder_text = "192.168.0.10"
	var join_game := Button.new()
	join_game.text = tr("NET_JOIN")
	join_game.custom_minimum_size = Vector2(200, 36)
	join_game.pressed.connect(func(): join(net_address.text.strip_edges()))
	second.add_child(join_game)
	rows.add_child(_label(tr("NET_FOUND"), 16, Hud.MUTED))
	_found = VBoxContainer.new()
	rows.add_child(_found)
	return box


func _field(row: Container, text: String, width: float) -> LineEdit:
	var field := LineEdit.new()
	field.text = text
	field.custom_minimum_size = Vector2(width, 36)
	row.add_child(field)
	return field


func host_game(address := "*") -> void:
	_news = ""
	Settings.set_value("name", net_name.text)
	var net := _open_node()
	if net.host(net_name.text, NetGame.PORT, address) != OK:
		_news = tr("NET_CANNOT_OPEN")
		NetGame.close()
	_listen(false)
	_update()


func join(address: String) -> void:
	_news = tr("NET_CALLING") % address
	Settings.set_value("name", net_name.text)
	Settings.set_value("address", address)
	var net := _open_node()
	if not address.is_valid_ip_address() or net.join(address, net_name.text) != OK:
		_news = tr("NET_BAD_ADDRESS")
		NetGame.close()
	_update()


func _open_node() -> NetGame:
	var net := NetGame.open_node(get_tree())
	net.lobby_changed.connect(func():
		_news = ""
		_listen(false)
		_update())
	net.begun.connect(func(setup): chosen.emit(setup))
	net.ended.connect(func(why):
		_hang_up()
		_news = why
		_listen(page == Page.NETWORK)
		_update())
	return net


func _hang_up() -> void:
	_news = ""
	NetGame.close()
	_read_choices()  # a guest has looked at those of the host


## Looks for games in the local network while nobody is connected.
func _listen(on: bool) -> void:
	on = on and not _is_connected()
	if on and _beacon == null:
		_beacon = LanBeacon.new()
		add_child(_beacon)
		_beacon.found_changed.connect(_show_found)
		if not quiet:
			_beacon.listen()
		_show_found()
	elif not on and _beacon != null:
		_beacon.queue_free()
		_beacon = null


func _show_found() -> void:
	for old in _found.get_children():
		old.queue_free()
	for address: String in _beacon.found:
		var game: Dictionary = _beacon.found[address]
		var button := Button.new()
		button.text = tr("NET_GAME_OF") % [game["name"], game["players"], NetGame.PEOPLE, address]
		button.disabled = game["version"] != NetGame.version() or game["players"] >= NetGame.PEOPLE
		button.pressed.connect(join.bind(address))
		_found.add_child(button)
	if _beacon.found.is_empty():
		_found.add_child(_label(tr("NET_LOOKING"), 14, Hud.MUTED))


# --- the options of a skirmish --------------------------------------------------------------

func _make_options() -> Container:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	box.add_child(rows)
	_me = _seat_row(rows, 0).get_child(1)
	for i in RIVALS:
		var row := _seat_row(rows, i + 1)
		_names.append(row.get_child(1))
		var level := _cycle(row, 190, func():
			rivals[i]["level"] = NOBODY if rivals[i]["level"] == MatchSetup.Level.HARD else int(rivals[i]["level"]) + 1)
		level.set_meta("text", func(): return tr("MENU_NOBODY" if rivals[i]["level"] == NOBODY else "LEVEL_" + String(MatchSetup.Level.keys()[rivals[i]["level"]])))
		var with := _cycle(row, 250, func(): rivals[i]["with"] = (int(rivals[i]["with"]) + 1) % 3)
		with.set_meta("text", func():
			if rivals[i]["with"] == 1 and _is_guest():
				return tr("MENU_WITH_THEM") % NetGame.current.players.values()[0]
			return tr("MENU_WITH_%d" % rivals[i]["with"]))
		level.set_meta("shown", func(): return i + 1 >= _people().size())
		with.set_meta("shown", func(): return rivals[i]["level"] != NOBODY or i + 1 < _people().size())
	var last := HBoxContainer.new()
	last.alignment = BoxContainer.ALIGNMENT_CENTER
	last.add_theme_constant_override("separation", 12)
	rows.add_child(last)
	_cycle(last, 250, func(): bandits = not bandits).set_meta("text", func(): return tr("MENU_BANDITS_ON" if bandits else "MENU_BANDITS_OFF"))
	_cycle(last, 250, func(): fog = not fog).set_meta("text", func(): return tr("MENU_FOG_ON" if fog else "MENU_FOG_OFF"))
	_leave = Button.new()
	_leave.text = tr("NET_LEAVE")
	_leave.pressed.connect(func():
		_hang_up()
		_listen(true)
		_update())
	last.add_child(_leave)
	return box


func _seat_row(rows: Container, number: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	rows.add_child(row)
	var swatch := Panel.new()
	swatch.custom_minimum_size = Vector2(26, 26)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.add_theme_stylebox_override("panel", Hud.box(World.colour_of(World.VILLAGES[number]), Color(0.1, 0.07, 0.05), 2, 4))
	row.add_child(swatch)
	var who := _label("", 18, Hud.LINEN)
	who.custom_minimum_size.x = 190
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(who)
	return row


## A button that shows the next choice with every click.
func _cycle(row: Container, width: float, next: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(width, 36)
	button.add_to_group(&"cycles")
	button.pressed.connect(func():
		next.call()
		Settings.set_value("rivals", rivals.duplicate(true))
		Settings.set_value("bandits", bandits)
		Settings.set_value("fog", fog)
		_update())
	row.add_child(button)
	return button


func _update() -> void:
	var people := _people()
	var is_guest := _is_guest()
	if is_guest and not NetGame.current.choices.is_empty():
		var theirs := NetGame.current.choices
		rivals = theirs["rivals"].duplicate(true)
		bandits = theirs["bandits"]
		fog = theirs["fog"]
	elif not people.is_empty():
		NetGame.current.tell({"rivals": rivals.duplicate(true), "bandits": bandits, "fog": fog})
	_network.visible = page == Page.NETWORK and people.is_empty()
	_skirmish.visible = page == Page.SKIRMISH or not people.is_empty()
	_campaign.visible = page == Page.CAMPAIGN
	for part in _maps:
		part.visible = page != Page.CAMPAIGN
	_leave.visible = not people.is_empty()
	_me.get_parent().visible = not people.is_empty()
	for i in people.size():
		(_names[i - 1] if i > 0 else _me).text = NetGame.current.players[people[i]]
	for i in range(people.size(), RIVALS + 1):
		if i > 0:
			_names[i - 1].text = tr("SIDE_VILLAGE_%d" % i)
	for button in get_tree().get_nodes_in_group(&"cycles"):
		button.text = button.get_meta("text").call()
		var shown: bool = not button.has_meta("shown") or button.get_meta("shown").call()
		button.modulate.a = 1.0 if shown else 0.0
		button.disabled = not shown or is_guest
	# Somebody has to be there to play against.
	var is_match := page == Page.SKIRMISH or page == Page.NETWORK
	var seats: Array = make_setup("").seats if is_match else []
	var rivals_there := seats.any(func(s): return s["team"] != seats[0]["team"])
	_hint.visible = page != Page.CAMPAIGN
	_hint.text = tr("MENU_CHOOSE")
	if page == Page.SKIRMISH:
		_hint.text = tr("MENU_SKIRMISH_HINT" if rivals_there else "MENU_NO_RIVAL")
	elif page == Page.NETWORK:
		_hint.text = tr("NET_HINT")
		if is_guest:
			_hint.text = tr("NET_WAIT")
		elif not people.is_empty():
			_hint.text = tr("NET_HOST_HINT" if rivals_there else "NET_ALONE_YET") % ", ".join(own_addresses())
		if _news != "":
			_hint.text = _news
	for i in cards.size():
		var room := MapData.load_file(_paths[i]).starts.size() if is_match else 9
		var closed := is_match and (not rivals_there or room < seats.size())
		cards[i].disabled = closed or is_guest or (page == Page.NETWORK and people.is_empty())
		if cards[i].has_meta("picture"):
			cards[i].get_meta("picture").texture = cards[i].get_meta("pictures")[int(is_match)]
		cards[i].modulate = Color(1, 1, 1, 0.45) if cards[i].disabled else Color.WHITE


## The addresses of this computer in the local network, to tell the others.
static func own_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10.") or RegEx.create_from_string("^172\\.(1[6-9]|2[0-9]|3[01])\\.").search(address) != null:
			out.append(address)
	return out


# --- the campaign -------------------------------------------------------------------------------

## Who tells the story, the missions in their order and the people who go on to the next one.
func _make_campaign() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	var teller := TextureRect.new()
	teller.texture = StoryScreen.picture("bard")
	teller.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	teller.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	teller.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	teller.custom_minimum_size = Vector2(330, 590)
	teller.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(teller)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	row.add_child(column)
	var title := _label(tr("CAMPAIGN_TITLE"), 40, Hud.AMBER)
	title.theme_type_variation = Carving.HEADING
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(title)
	var intro := _label(tr("CAMPAIGN_INTRO"), 19, Hud.LINEN)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	intro.custom_minimum_size.x = 4 * MISSION_WIDTH + 3 * MISSION_GAP
	column.add_child(intro)
	var list := GridContainer.new()
	list.columns = 4
	list.add_theme_constant_override("h_separation", MISSION_GAP)
	list.add_theme_constant_override("v_separation", MISSION_GAP)
	column.add_child(list)
	for id: String in Campaign.missions():
		var map := MapData.load_file(Campaign.mission(id)["map"])
		var number := tr("CAMPAIGN_NUMBER") % (Campaign.missions().find(id) + 1)
		if Campaign.is_done(id):
			number += " · " + tr("CAMPAIGN_DONE")
		var card := _card(map, number, tr(Campaign.mission(id)["brief_key"] if Campaign.is_open(id) else "CAMPAIGN_LOCKED"), Campaign.mission(id).has("camera"), Vector2(MISSION_WIDTH, MISSION_HEIGHT))
		card.disabled = not Campaign.is_open(id)
		card.modulate = Color(1, 1, 1, 0.5) if card.disabled else Color.WHITE
		card.pressed.connect(func(): chosen.emit(Campaign.setup_for(id)))
		list.add_child(card)
		missions[id] = card
	var next := Campaign.next_open()
	var party: Array = Campaign.setup_for(next).party if next != "" else Campaign.progress()[Campaign.missions()[-1]]["party"]
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 12)
	column.add_child(last)
	if not party.is_empty():
		last.add_child(_label(tr("CAMPAIGN_PARTY" if next != "" else "CAMPAIGN_TO_THE_END"), 18, Hud.MUTED))
		for person: Dictionary in party:
			var who := EndScreen.card(person, 64.0)
			who.mouse_filter = Control.MOUSE_FILTER_IGNORE
			last.add_child(who)
	return row


## A map with its name and a few words, by default those of the map itself.
func _card(map: MapData, second_line := "", words := "", empty := false, room := Vector2(CARD_WIDTH, 336)) -> Button:
	var card := Button.new()
	card.custom_minimum_size = room
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	card.add_child(box)
	var picture := TextureRect.new()
	picture.texture = map.small_picture(empty)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.custom_minimum_size = Vector2(room.x - 16, room.y - 148.0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(picture)
	card.set_meta("pictures", [map.small_picture(), map.small_picture(true)])
	card.set_meta("picture", picture)
	var title := _label(tr(map.title_key), 22, Hud.AMBER)
	title.theme_type_variation = Carving.HEADING
	box.add_child(title)
	box.add_child(_label(second_line if second_line != "" else tr(map.subtitle_key), 14, Hud.MUTED))
	var brief := _label(words if words != "" else tr(map.brief_key), 13, Hud.LINEN)
	brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(brief)
	return card


func _label(text: String, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
