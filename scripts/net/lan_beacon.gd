class_name LanBeacon
extends Node
## Finds games in the local network. The computer that opens a game calls out once a second
## (shout), the others listen for a few seconds and remember who called (listen).

signal found_changed

const PORT := 24691
const EVERY := 1.0
const FORGET := 4.0

var found: Dictionary = {}  # address -> {"name", "players", "version", "left"}
var _socket := PacketPeerUDP.new()
var _call := {}
var _wait := 0.0


func shout(player_name: String, version: String) -> void:
	_call = {"game": "SLAVA", "name": player_name, "version": version, "players": 1}
	_socket.set_broadcast_enabled(true)
	_socket.set_dest_address("255.255.255.255", PORT)


func set_players(count: int) -> void:
	_call["players"] = count


## Returns false when another program on this computer listens already.
func listen() -> bool:
	return _socket.bind(PORT) == OK


func _process(delta: float) -> void:
	if not _call.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			_wait = EVERY
			_socket.put_packet(JSON.stringify(_call).to_utf8_buffer())
		return
	var changed := false
	while _socket.is_bound() and _socket.get_available_packet_count() > 0:
		var packet := _socket.get_packet()
		var address := _socket.get_packet_ip()
		if packet.size() > 500:
			continue
		var data: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if data is Dictionary and data.get("game") == "SLAVA":
			changed = changed or not found.has(address) or found[address]["players"] != int(data.get("players", 1))
			found[address] = {"name": NetGame.clean_name(str(data.get("name", ""))), "players": int(data.get("players", 1)), "version": str(data.get("version", "")), "left": FORGET}
	for address: String in found.keys():
		found[address]["left"] -= delta
		if found[address]["left"] <= 0.0:
			found.erase(address)
			changed = true
	if changed:
		found_changed.emit()


func _exit_tree() -> void:
	_socket.close()
