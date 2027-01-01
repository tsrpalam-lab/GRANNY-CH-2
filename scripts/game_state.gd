extends Node

signal room_found(room_info: Dictionary)
signal players_updated()
signal status_changed(msg: String)
signal room_state_changed()

const GAME_PORT := 8910
const DISCOVERY_PORT := 8911
const MAX_PLAYERS := 9
const DISCOVERY_MAGIC := "GRANNY_CH2_LAN_V1"

const SAVE_PATH := "user://player.cfg"

var player_name: String = "Survivor"
var enemy_mode: int = 0 # 0=Both, 1=Granny Only, 2=Grandpa Only
var difficulty: int = 0 # 0=Easy, 1=Hard (Chaos), 2=Nightmare (Possessed)
var selected_chapter: int = 2 # 1, 2, or 3
var audio_muted: bool = false

var players: Dictionary = {} # peer_id -> {"name": String}
var is_hosting: bool = false
var is_connected_client: bool = false
var auto_joining: bool = false

var _udp_host: PacketPeerUDP = null
var _udp_client: PacketPeerUDP = null
var _broadcast_timer: float = 0.0
var _scan_timer: float = 0.0
var discovered_rooms: Dictionary = {} # ip -> room_info

func _ready() -> void:
	_load_player_name()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _load_player_name() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		player_name = str(cfg.get_value("player", "name", "Survivor")).strip_edges()
	if player_name == "":
		player_name = "Survivor"

func set_player_name(new_name: String) -> void:
	var cleaned := new_name.strip_edges().substr(0, 16)
	if cleaned == "":
		return
	player_name = cleaned
	var cfg := ConfigFile.new()
	cfg.set_value("player", "name", player_name)
	cfg.save(SAVE_PATH)
	if is_hosting and players.has(1):
		players[1] = {"name": player_name}
		players_updated.emit()
		_sync_lobby.rpc(players, enemy_mode, difficulty, selected_chapter)
	elif is_connected_client:
		_register_player.rpc_id(1, player_name)

func toggle_audio() -> void:
	audio_muted = not audio_muted
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, audio_muted)

func get_local_ip() -> String:
	var best := ""
	for addr in IP.get_local_addresses():
		if ":" in addr or addr.begins_with("127.") or addr.begins_with("169.254."):
			continue
		if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
			return addr
		if best == "":
			best = addr
	return best if best != "" else "127.0.0.1"

func _get_subnet_prefix(ip: String) -> String:
	var parts := ip.split(".")
	if parts.size() == 4:
		return "%s.%s.%s" % [parts[0], parts[1], parts[2]]
	return ""

func host_room() -> bool:
	leave_room()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(GAME_PORT, MAX_PLAYERS)
	if err != OK:
		status_changed.emit("Could not start hotspot room (port busy).")
		return false

	multiplayer.multiplayer_peer = peer
	is_hosting = true
	is_connected_client = false
	players = {1: {"name": player_name}}

	_udp_host = PacketPeerUDP.new()
	_udp_host.set_broadcast_enabled(true)
	_udp_host.bind(DISCOVERY_PORT)
	_broadcast_timer = 0.0

	status_changed.emit("Room open! Friends on your Hotspot can tap JOIN.")
	players_updated.emit()
	room_state_changed.emit()
	return true

func start_auto_join() -> void:
	if is_hosting or is_connected_client:
		leave_room()
	stop_scan()
	discovered_rooms.clear()
	auto_joining = true

	_udp_client = PacketPeerUDP.new()
	_udp_client.set_broadcast_enabled(true)
	_udp_client.bind(0)
	_scan_timer = 0.0
	_send_discovery_pings()

	status_changed.emit("Searching Hotspot for Host room...")
	room_state_changed.emit()

func stop_scan() -> void:
	auto_joining = false
	if _udp_client != null:
		_udp_client.close()
		_udp_client = null

func join_room_ip(ip: String) -> bool:
	stop_scan()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, GAME_PORT)
	if err != OK:
		status_changed.emit("Could not connect to room.")
		return false
	multiplayer.multiplayer_peer = peer
	status_changed.emit("Connecting to %s..." % ip)
	return true

func leave_room() -> void:
	stop_scan()
	if _udp_host != null:
		_udp_host.close()
		_udp_host = null
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	is_hosting = false
	is_connected_client = false
	players.clear()
	players_updated.emit()
	room_state_changed.emit()

func _process(delta: float) -> void:
	if is_hosting and _udp_host != null:
		# Listen for active pings from joining phones and reply directly
		while _udp_host.get_available_packet_count() > 0:
			var pkt := _udp_host.get_packet().get_string_from_utf8()
			var sender_ip := _udp_host.get_packet_ip()
			var sender_port := _udp_host.get_packet_port()
			if pkt.begins_with(DISCOVERY_MAGIC + "|PING"):
				_send_room_reply(sender_ip, sender_port)

		# Also broadcast room beacon every 0.5s
		_broadcast_timer -= delta
		if _broadcast_timer <= 0.0:
			_broadcast_timer = 0.5
			_broadcast_room_beacon()

	if auto_joining and _udp_client != null:
		while _udp_client.get_available_packet_count() > 0:
			var pkt := _udp_client.get_packet().get_string_from_utf8()
			var host_ip := _udp_client.get_packet_ip()
			if pkt.begins_with(DISCOVERY_MAGIC + "|ROOM|"):
				var parts := pkt.split("|")
				var host_name := parts[2] if parts.size() > 2 else "Host"
				var count := int(parts[3]) if parts.size() > 3 else 1
				var info := {"ip": host_ip, "host": host_name, "count": count}
				discovered_rooms[host_ip] = info
				room_found.emit(info)
				# Mini Militia style: immediately join the discovered host room!
				if not is_connected_client and not is_hosting:
					join_room_ip(host_ip)
					return

		_scan_timer -= delta
		if _scan_timer <= 0.0:
			_scan_timer = 0.7
			_send_discovery_pings()

func _room_packet() -> PackedByteArray:
	var msg := "%s|ROOM|%s|%d|%d" % [DISCOVERY_MAGIC, player_name, players.size(), selected_chapter]
	return msg.to_utf8_buffer()

func _send_room_reply(ip: String, port: int) -> void:
	if _udp_host == null or ip == "":
		return
	_udp_host.set_dest_address(ip, port)
	_udp_host.put_packet(_room_packet())

func _broadcast_room_beacon() -> void:
	var data := _room_packet()
	var targets := ["255.255.255.255"]
	var prefix := _get_subnet_prefix(get_local_ip())
	if prefix != "":
		targets.append(prefix + ".255")
	for t in targets:
		_udp_host.set_dest_address(t, DISCOVERY_PORT)
		_udp_host.put_packet(data)

func _send_discovery_pings() -> void:
	if _udp_client == null:
		return
	var ping := (DISCOVERY_MAGIC + "|PING").to_utf8_buffer()
	var targets: Array[String] = [
		"255.255.255.255",
		"192.168.43.1",   # Classic Android hotspot host
		"192.168.137.1",  # Windows hotspot host
		"172.20.10.1",    # iPhone hotspot host
	]
	var prefix := _get_subnet_prefix(get_local_ip())
	if prefix != "":
		var bcast := prefix + ".255"
		var gw := prefix + ".1"
		if not targets.has(bcast):
			targets.append(bcast)
		if not targets.has(gw):
			targets.append(gw)
	for t in targets:
		_udp_client.set_dest_address(t, DISCOVERY_PORT)
		_udp_client.put_packet(ping)

func _on_peer_connected(id: int) -> void:
	if is_hosting:
		if players.size() >= MAX_PLAYERS:
			multiplayer.disconnect_peer(id)
			return
		players[id] = {"name": "Player_%d" % id}
		players_updated.emit()
		_sync_lobby.rpc(players, enemy_mode, difficulty, selected_chapter)

func _on_peer_disconnected(id: int) -> void:
	players.erase(id)
	players_updated.emit()
	if is_hosting:
		_sync_lobby.rpc(players, enemy_mode, difficulty, selected_chapter)

func _on_connected_to_server() -> void:
	stop_scan()
	is_connected_client = true
	_register_player.rpc_id(1, player_name)
	status_changed.emit("Joined lobby!")
	room_state_changed.emit()

func _on_connection_failed() -> void:
	status_changed.emit("Connection failed. Retrying...")
	start_auto_join()

func _on_server_disconnected() -> void:
	is_connected_client = false
	players.clear()
	status_changed.emit("Host closed the room.")
	players_updated.emit()
	room_state_changed.emit()

@rpc("any_peer", "reliable")
func _register_player(p_name: String) -> void:
	if not is_hosting:
		return
	var sender := multiplayer.get_remote_sender_id()
	players[sender] = {"name": p_name.strip_edges().substr(0, 16)}
	players_updated.emit()
	_sync_lobby.rpc(players, enemy_mode, difficulty, selected_chapter)

@rpc("authority", "reliable")
func _sync_lobby(p_dict: Dictionary, e_mode: int, diff: int, ch: int) -> void:
	players = p_dict
	enemy_mode = e_mode
	difficulty = diff
	selected_chapter = ch
	players_updated.emit()

func push_settings() -> void:
	if is_hosting:
		_sync_lobby.rpc(players, enemy_mode, difficulty, selected_chapter)

func start_match() -> void:
	if is_hosting:
		_load_game_scene.rpc()
	elif not is_connected_client:
		get_tree().change_scene_to_file("res://scenes/game.tscn")

@rpc("authority", "call_local", "reliable")
func _load_game_scene() -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")
