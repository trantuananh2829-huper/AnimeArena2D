extends Node

signal room_created(room_code: String)
signal room_join_started(room_code: String)
signal room_connected(is_host: bool)
signal opponent_joined(peer_id: int)
signal opponent_disconnected()
signal both_arenas_ready()
signal connection_failed(reason: String)

const DISCOVERY_PORT := 24559
const BASE_GAME_PORT := 24600
const BROADCAST_INTERVAL := 0.45
const JOIN_TIMEOUT := 8.0

var is_online: bool = false
var is_host: bool = false
var room_code: String = ""
var opponent_peer_id: int = 0
# Empty until the host commits one immutable roster for this room.
var p1_character: String = ""
var p2_character: String = ""
var _local_arena_ready := false
var _remote_arena_ready := false

var _broadcast_udp: PacketPeerUDP
var _listen_udp: PacketPeerUDP
var _broadcast_timer: float = 0.0
var _searching_code: String = ""
var _search_timer: float = 0.0
var _game_port: int = BASE_GAME_PORT


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	# Host: broadcast room code on LAN & localhost so clients only need the 6-digit code
	if is_host and is_online and opponent_peer_id == 0 and _broadcast_udp != null:
		_broadcast_timer -= delta
		if _broadcast_timer <= 0.0:
			_broadcast_timer = BROADCAST_INTERVAL
			_send_room_beacon()

	# Client: listen for UDP beacon matching the 6-digit room code
	if not _searching_code.is_empty() and _listen_udp != null:
		_search_timer += delta
		while _listen_udp.get_available_packet_count() > 0:
			var pkt := _listen_udp.get_packet()
			var sender_ip := _listen_udp.get_packet_ip()
			var text := pkt.get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(text)
			if parsed is Dictionary:
				var d := parsed as Dictionary
				if String(d.get("code", "")) == _searching_code:
					var port := int(d.get("port", BASE_GAME_PORT))
					var target_ip := sender_ip if not sender_ip.is_empty() else "127.0.0.1"
					_stop_discovery()
					_connect_enet(target_ip, port)
					return

		if _search_timer >= JOIN_TIMEOUT:
			var failed_code := _searching_code
			_stop_discovery()
			connection_failed.emit("Room %s was not found. Check the code or your LAN connection." % failed_code)


func create_room() -> String:
	leave_room()
	randomize()
	var code_num := randi_range(100000, 999999)
	room_code = str(code_num)
	_game_port = BASE_GAME_PORT + (code_num % 1000)

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(_game_port, 1)
	if err != OK:
		# Fallback to default port if derived port is busy
		_game_port = BASE_GAME_PORT
		err = peer.create_server(_game_port, 1)
		if err != OK:
			connection_failed.emit("Could not create the room (port %d is unavailable)." % _game_port)
			return ""

	multiplayer.multiplayer_peer = peer
	is_online = true
	is_host = true
	opponent_peer_id = 0

	_broadcast_udp = PacketPeerUDP.new()
	_broadcast_udp.set_broadcast_enabled(true)
	_broadcast_timer = 0.0
	_send_room_beacon()

	room_created.emit(room_code)
	return room_code


func join_room(code_str: String, optional_ip: String = "") -> void:
	var clean_code := code_str.strip_edges()
	if clean_code.length() != 6 or not clean_code.is_valid_int():
		connection_failed.emit("Room codes must contain exactly 6 digits!")
		return

	leave_room()
	room_code = clean_code
	var derived_port := BASE_GAME_PORT + (int(clean_code) % 1000)
	room_join_started.emit(clean_code)

	if not optional_ip.strip_edges().is_empty():
		_connect_enet(optional_ip.strip_edges(), derived_port)
		return

	# Listen on UDP discovery port to auto-find host by 6-digit code
	_listen_udp = PacketPeerUDP.new()
	var err := _listen_udp.bind(DISCOVERY_PORT)
	if err != OK:
		# If port is already bound on same machine, try connecting directly to localhost
		_listen_udp = null
		_connect_enet("127.0.0.1", derived_port)
		return

	_searching_code = clean_code
	_search_timer = 0.0


func _connect_enet(ip: String, port: int) -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		connection_failed.emit("Could not connect to room %s." % room_code)
		return
	multiplayer.multiplayer_peer = peer
	is_online = true
	is_host = false
	opponent_peer_id = 1


func _send_room_beacon() -> void:
	if _broadcast_udp == null:
		return
	var payload := JSON.stringify({
		"game": "2d-anime-arena",
		"code": room_code,
		"port": _game_port,
	}).to_utf8_buffer()
	_broadcast_udp.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	_broadcast_udp.put_packet(payload)
	_broadcast_udp.set_dest_address("127.0.0.1", DISCOVERY_PORT)
	_broadcast_udp.put_packet(payload)


func _stop_discovery() -> void:
	_searching_code = ""
	_search_timer = 0.0
	if _broadcast_udp != null:
		_broadcast_udp.close()
		_broadcast_udp = null
	if _listen_udp != null:
		_listen_udp.close()
		_listen_udp = null


func leave_room() -> void:
	_stop_discovery()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	is_online = false
	is_host = false
	room_code = ""
	opponent_peer_id = 0
	p1_character = ""
	p2_character = ""
	_local_arena_ready = false
	_remote_arena_ready = false


func _on_peer_connected(id: int) -> void:
	if not is_online or not is_host or opponent_peer_id != 0:
		return
	opponent_peer_id = id
	multiplayer.multiplayer_peer.refuse_new_connections = true
	_stop_discovery()
	opponent_joined.emit(id)


func _on_connected_to_server() -> void:
	if is_online and not is_host:
		_submit_selection.rpc_id(1, GameState.selected_character)


@rpc("any_peer", "reliable")
func _submit_selection(id: String) -> void:
	if not is_host or multiplayer.get_remote_sender_id() != opponent_peer_id or not p1_character.is_empty():
		return
	if not GameState.is_playable_character(id) or not GameState.is_playable_character(GameState.selected_character):
		_drop_room("Invalid fighter selection.")
		return
	p1_character = GameState.selected_character
	p2_character = id
	_receive_roster.rpc_id(opponent_peer_id, p1_character, p2_character)
	room_connected.emit(true)


@rpc("authority", "reliable")
func _receive_roster(host_pick: String, client_pick: String) -> void:
	if not is_online or is_host or not p1_character.is_empty():
		return
	if not GameState.is_playable_character(host_pick) or client_pick != GameState.selected_character or not GameState.is_playable_character(client_pick):
		_drop_room("Invalid room roster.")
		return
	p1_character = host_pick
	p2_character = client_pick
	room_connected.emit(false)


# Keep both readiness flags on the autoload: the client may finish loading first.
func mark_arena_ready() -> void:
	if not is_online or p1_character.is_empty() or _local_arena_ready:
		return
	_local_arena_ready = true
	if not is_host:
		_client_arena_loaded.rpc_id(1)
	elif _remote_arena_ready:
		both_arenas_ready.emit()


@rpc("any_peer", "reliable")
func _client_arena_loaded() -> void:
	if not is_host or multiplayer.get_remote_sender_id() != opponent_peer_id or p2_character.is_empty() or _remote_arena_ready:
		return
	_remote_arena_ready = true
	if _local_arena_ready:
		both_arenas_ready.emit()


func _on_peer_disconnected(id: int) -> void:
	if is_online and id == opponent_peer_id:
		_drop_room("Your opponent left the room.")


func _drop_room(reason: String) -> void:
	var had_roster := not p1_character.is_empty()
	leave_room()
	if had_roster:
		opponent_disconnected.emit()
	else:
		connection_failed.emit(reason)


func _on_connection_failed() -> void:
	leave_room()
	connection_failed.emit("Connection failed. Please try again.")


func _on_server_disconnected() -> void:
	if is_online:
		_drop_room("The host closed the room.")
