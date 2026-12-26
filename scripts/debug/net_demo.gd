extends Node
## Tries a game over the network with the real program in two or more windows on one computer:
##   godot --path . -- --net=host --players=2 --map=res://data/maps/map_01.json --rivals=hard --play=60 --screenshot=a.png
##   godot --path . -- --net=127.0.0.1 --play=60 --screenshot=b.png
## Each window gives random orders for some seconds and then says whether the games stayed the same.
## It only listens to this computer itself.

var main: Node
var _dice := RandomNumberGenerator.new()
var _wait := 1.0


static func meet(main: Node, menu: MapMenu, args: Dictionary) -> void:
	await main.get_tree().process_frame
	menu.open(MapMenu.Page.NETWORK)
	menu.net_name.text = "Ala" if args["net"] == "host" else "Olek"
	if args["net"] == "host":
		menu.host_game("127.0.0.1")
		menu.rivals = [{"level": MapMenu.NOBODY, "with": 0}, {"level": MatchSetup.Level.HARD if args.has("rivals") else MapMenu.NOBODY, "with": 0}, {"level": MapMenu.NOBODY, "with": 0}]
		menu.fog = args.has("fog")
		while NetGame.current.players.size() < int(args.get("players", "2")):
			await main.get_tree().process_frame
		await main.get_tree().create_timer(1.0).timeout
		NetGame.current.begin(menu.make_setup(args["map"]))
	else:
		await main.get_tree().create_timer(2.0).timeout
		menu.join(args["net"])


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or main.world.finished:
		return
	_wait = _dice.randf_range(0.1, 0.8)
	var w: World = main.world
	var ours := w.units.filter(func(u): return u.owner_id == w.me and not u.dead)
	var people := ours.filter(func(u): return not u.def.is_animal and _dice.randf() < 0.5)
	var houses := w.buildings.filter(func(b): return b.owner_id == w.me and not b.dead and not b.def.recruits.is_empty())
	if ours.is_empty() or houses.is_empty():
		return
	var place: Vector2 = houses[0].center_grid() + Vector2.from_angle(_dice.randf() * TAU) * _dice.randf_range(3.0, 14.0)
	var house: Building = houses[_dice.randi() % houses.size()]
	match _dice.randi() % 9:
		0, 1:
			w.orders.give(&"move", [people, place])
		2, 3:
			w.orders.give(&"recruit", [house, house.def.recruits[_dice.randi() % house.def.recruits.size()]])
		4, 5:
			var id: StringName = [&"barn", &"hunters_hut", &"warriors_hut", &"shrine", &"watchtower"][_dice.randi() % 5]
			w.orders.give(&"place", [id, Iso.cell_of(place), Library.building(id).sides()[_dice.randi() % 4 % Library.building(id).sides().size()], people])
		6:
			var foes := w.buildings.filter(func(b): return World.is_village(b.owner_id) and b.owner_id != w.me and not b.dead)
			if not foes.is_empty() and people.size() > 4:
				w.orders.give(&"attack", [people, foes[_dice.randi() % foes.size()]])
		7:
			w.orders.give(&"plan_road", [w.road_line(Iso.cell_of(place), house.door_cell()), people])
		8:
			w.orders.give(&"wall", [w.road_line(Iso.cell_of(place), Iso.cell_of(place) + Vector2i(4, 3)), people])
