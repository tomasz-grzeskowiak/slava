class_name NetGame
extends Node
## A game over the network for up to four people. One computer opens it (the host), the others join.
##
## Every computer counts the whole game itself; only orders travel. The host collects them and ten
## times a second sends a turn: a number and the orders for it. All carry them out in the same
## step, so all see the same game. Once a second the computers compare a fingerprint of the game.
## When one of them differs, the host sends it the whole state (Snapshot), and it goes on from there.
##
## The node lives at the root of the tree, so it stays while scenes change.

signal lobby_changed
signal begun(setup: MatchSetup)
signal state_came(state: Dictionary)  # this computer has to take over the game of the host
signal said(text: String)             # news about the connection, for the screen
signal ended(why: String)             # the lobby is closed

const PORT := 24690
const PEOPLE := 4
const TICKS := 3           # steps of the game in one turn
const AHEAD := 2           # turns that wait in stock, so that a late packet does not stop the game
const CHECK_EVERY := 10    # turns between two fingerprints
const TOO_FAR := 40        # turns; when somebody is so far behind, the host waits
const HOST := 1

static var current: NetGame

var is_host := false
var playing := false
var paused := false
var waits_for := ""        # the name of whoever is too slow, or ""
var players: Dictionary = {}  # peer -> name, in the order in which they came
var choices: Dictionary = {}  # what the host has set in the menu, for the others to see
var resyncs := 0

var _world: World
var _my_name := ""
var _turns: Dictionary = {}    # turns that have come: number -> orders
var _turn := 0                 # the turn that is played now
var _step := 0                 # the step in it
# Only the host uses these.
var _inbox: Array = []         # orders for the next turn: [side, what, args]
var _sent := 0                 # number of the next turn to send
var _ticks := 0
var _sides: Dictionary = {}    # peer -> side
var _prints: Dictionary = {}   # turn -> fingerprint
var _reports: Dictionary = {}  # turn -> {peer -> fingerprint} that came before our own was ready
var _reached: Dictionary = {}  # peer -> the last turn it has played
var _ill: Array = []           # peers that need the whole state
var _check_from := 0           # fingerprints of earlier turns do not count
var _beacon: LanBeacon


static func open_node(tree: SceneTree) -> NetGame:
	close()
	current = NetGame.new()
	current.name = "Net"
	tree.root.add_child(current)
	return current


static func close() -> void:
	if is_instance_valid(current):
		current._hang_up()
		current.queue_free()
		current.name = "NetClosed"  # its name is free at once
	current = null


static func clean_name(text: String) -> String:
	var out := ""
	for letter in text.strip_edges().left(16):
		out += letter if letter.unicode_at(0) >= 32 else ""
	return out if out != "" else "?"


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(HOST, _my_name, version()))
	multiplayer.connection_failed.connect(func(): ended.emit(tr("NET_NO_ANSWER")))
	multiplayer.server_disconnected.connect(_on_host_left)


# --- the lobby -------------------------------------------------------------------------------

## `address` = "*" lets the whole network in, "127.0.0.1" only this computer (tests).
func host(my_name: String, port := PORT, address := "*") -> Error:
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(address)
	var err := peer.create_server(port, PEOPLE - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	is_host = true
	players = {HOST: clean_name(my_name)}
	if address == "*":
		_beacon = LanBeacon.new()
		add_child(_beacon)
		_beacon.shout(players[HOST], version())
	return OK


func join(address: String, my_name: String, port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	_my_name = clean_name(my_name)
	return OK


@rpc("any_peer", "reliable")
func _hello(their_name: String, their_version: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not is_host or playing or players.has(peer):
		return
	if their_version != version():
		_refuse.rpc_id(peer, tr("NET_OTHER_VERSION") % [version(), clean_name(their_version)])
		return
	players[peer] = clean_name(their_name)
	_show_players()


func _show_players() -> void:
	if _beacon != null:
		_beacon.set_players(players.size())
	_lobby.rpc(players, choices)
	lobby_changed.emit()


## The host has changed something in the menu.
func tell(chosen: Dictionary) -> void:
	if is_host and not playing and chosen != choices:
		choices = chosen
		_lobby.rpc(players, choices)


@rpc("authority", "reliable")
func _lobby(everybody: Dictionary, chosen: Dictionary) -> void:
	players = everybody
	choices = chosen
	lobby_changed.emit()


@rpc("authority", "reliable")
func _refuse(why: String) -> void:
	ended.emit(why)


## The host starts the game. `setup` has a seat with a "peer" for everybody in the lobby.
func begin(setup: MatchSetup) -> void:
	for seat in setup.seats:
		if seat["level"] == MatchSetup.PERSON:
			_sides[int(seat["peer"])] = int(seat["side"])
			_reached[int(seat["peer"])] = 0
	multiplayer.multiplayer_peer.refuse_new_connections = true
	if _beacon != null:
		_beacon.queue_free()
		_beacon = null
	_begin.rpc(setup.to_data())


@rpc("authority", "call_local", "reliable")
func _begin(data: Dictionary) -> void:
	playing = true
	begun.emit(MatchSetup.from_data(data))


## The village of the person at this computer.
func side_in(setup: MatchSetup) -> int:
	for seat in setup.seats:
		if seat["level"] == MatchSetup.PERSON and int(seat["peer"]) == multiplayer.get_unique_id():
			return seat["side"]
	return World.PLAYER


# --- playing ---------------------------------------------------------------------------------

## From now on this world moves with the turns.
func attach(world: World) -> void:
	_world = world
	world.driver = _drive
	world.orders.post = _send_order


func _send_order(what: StringName, args: Array) -> void:
	_order.rpc_id(HOST, what, args)


@rpc("any_peer", "call_local", "reliable")
func _order(what: StringName, args: Array) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if is_host and _sides.has(peer) and _inbox.size() < 400:
		_inbox.append([_sides[peer], what, args])


## Called once in every physics step in place of World.tick(). Returns whether the game has moved.
func _drive() -> bool:
	if is_host:
		_send_turn()
	# Somebody who has fallen behind plays faster until the stock is small again.
	var steps := 1 if _turns.size() <= AHEAD + 1 else mini(12, (_turns.size() - AHEAD) * TICKS)
	var moved := false
	for i in steps:
		if _step == 0:
			if not _turns.has(_turn):
				break
			for order: Array in _turns[_turn]:
				_carry_out(order[0], order[1], order[2])
		_world.tick(World.STEP)
		moved = true
		_step = (_step + 1) % TICKS
		if _step == 0:
			_turns.erase(_turn)
			_turn += 1
			if _turn % CHECK_EVERY == 0:
				_compare(_turn, _world.fingerprint())
	return moved


func _carry_out(side: int, what: StringName, args: Array) -> void:
	if what == &"leave":
		_world.hand_over(side)
	else:
		_world.orders.carry_out(side, what, _world.orders.unpack(args))


func _send_turn() -> void:
	_ticks += 1
	var slowest := _slowest()
	var name_of_slowest: String = players.get(slowest, "") if slowest != 0 else ""
	if name_of_slowest != waits_for:
		_wait_for.rpc(name_of_slowest)
	if not _ill.is_empty():
		if _turn == _sent and _step == 0:  # everything that was sent has been played here
			_heal()
		return
	if _ticks % TICKS != 0 or paused or slowest != 0:
		return
	_take_turn.rpc(_sent, _inbox)
	_sent += 1
	_inbox = []


## Somebody who is so far behind that the others have to wait, or 0.
func _slowest() -> int:
	for peer: int in _reached:
		if _sent - int(_reached[peer]) > TOO_FAR:
			return peer
	return 0


@rpc("authority", "call_local", "reliable")
func _wait_for(who: String) -> void:
	waits_for = who


@rpc("authority", "call_local", "reliable")
func _take_turn(number: int, orders: Array) -> void:
	_turns[number] = orders


## Anybody may stop the game and let it go on.
func ask_for_pause() -> void:
	_pause.rpc_id(HOST)


@rpc("any_peer", "call_local", "reliable")
func _pause() -> void:
	if is_host and playing:
		var peer := multiplayer.get_remote_sender_id()
		_set_paused.rpc(not paused, str(players.get(peer, "?")))


@rpc("authority", "call_local", "reliable")
func _set_paused(on: bool, who: String) -> void:
	paused = on
	said.emit(tr("NET_PAUSED" if on else "NET_GOES_ON") % who)


# --- staying in step ----------------------------------------------------------------------------

func _compare(turn: int, fingerprint: int) -> void:
	if not is_host:
		_report.rpc_id(HOST, turn, fingerprint)
		return
	_reached[HOST] = turn
	_prints[turn] = fingerprint
	_prints.erase(turn - 40 * CHECK_EVERY)
	for peer: int in _reports.get(turn, {}):
		_judge(peer, turn, _reports[turn][peer])
	_reports.erase(turn)


@rpc("any_peer", "reliable")
func _report(turn: int, fingerprint: int) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not is_host or not _sides.has(peer):
		return
	_reached[peer] = maxi(int(_reached[peer]), turn)
	if _prints.has(turn):
		_judge(peer, turn, fingerprint)
	else:
		_reports.get_or_add(turn, {})[peer] = fingerprint


func _judge(peer: int, turn: int, fingerprint: int) -> void:
	if turn >= _check_from and fingerprint != _prints[turn] and not peer in _ill:
		_ill.append(peer)


## Sends the whole game to those who are out of step.
func _heal() -> void:
	var bytes := Snapshot.to_bytes(Snapshot.take(_world))
	for peer: int in _ill:
		if _sides.has(peer):
			_take_state.rpc_id(peer, _turn, bytes)
	resyncs += 1
	_check_from = _turn + 1
	_ill.clear()


@rpc("authority", "reliable")
func _take_state(turn: int, bytes: PackedByteArray) -> void:
	var state := Snapshot.from_bytes(bytes)
	if state.is_empty():
		return
	resyncs += 1
	_turns.clear()
	_turn = turn
	_step = 0
	state_came.emit(state)


# --- leaving -----------------------------------------------------------------------------------

func _on_peer_left(peer: int) -> void:
	if not is_host:
		return
	var who := str(players.get(peer, "?"))
	players.erase(peer)
	if playing:
		if _sides.has(peer):
			_inbox.append([_sides[peer], &"leave", []])
		_sides.erase(peer)
		_reached.erase(peer)
		_ill.erase(peer)
		_tell.rpc(who)
	else:
		_show_players()


@rpc("authority", "call_local", "reliable")
func _tell(who: String) -> void:
	said.emit(tr("NET_LEFT") % who)


## Without the host the game goes on here alone, and computers take over the other villages.
func _on_host_left() -> void:
	if not playing or _world == null:
		ended.emit(tr("NET_HOST_LEFT"))
		return
	for seat in _world.setup.seats:
		if seat["level"] == MatchSetup.PERSON and seat["side"] != _world.me:
			_world.hand_over(seat["side"])
	_world.driver = Callable()
	_world.orders.post = Callable()
	said.emit(tr("NET_ALONE"))
	_hang_up()
	playing = false


func _hang_up() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
