extends Node

const GAME_PORT := 8910
const DISCOVERY_PORT := 8911
const MAX_PLAYERS := 9
const STUN_DURATION := 5.0
const AMMO_RESPAWN_TIME := 30.0
const SAVE_PATH := "user://player.cfg"

var player_name: String = "HostPlayer"
var enemy_mode: String = "both" # "both", "granny", "grandpa"
var difficulty: String = "nightmare" # "easy", "hard", "nightmare"
var selected_chapter: int = 2 # 1, 2 (active), 3
var audio_muted: bool = false
var player_names: Dictionary = {}
var is_host: bool = false

var _peer: ENetMultiplayerPeer = null

signal players_updated
signal settings_updated
signal connection_status(msg: String)

func _ready() -> void:
	load_player_name()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func load_player_name() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		player_name = str(cfg.get_value("player", "name", "Survivor")).strip_edges()
		if player_name.is_empty():
			player_name = "Survivor"

func save_player_name(new_name: String) -> void:
	var clean := new_name.strip_edges()
	if clean.is_empty():
		clean = "Survivor"
	player_name = clean.substr(0, 16)
	var cfg := ConfigFile.new()
	cfg.set_value("player", "name", player_name)
	cfg.save(SAVE_PATH)
	if is_host and player_names.has(1):
		player_names[1] = player_name
		_register_player.rpc(1, player_name)
	elif multiplayer.has_multiplayer_peer() and multiplayer.get_unique_id() > 1:
		_register_player.rpc(multiplayer.get_unique_id(), player_name)
	players_updated.emit()

func get_local_ip() -> String:
	var addrs := IP.get_local_addresses()
	for a in addrs:
		var s := str(a)
		if s.begins_with("192.168.") or s.begins_with("10.") or s.begins_with("172."):
			return s
	return "192.168.43.1"

func toggle_audio() -> void:
	audio_muted = not audio_muted
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, audio_muted)

func host_game() -> bool:
	leave_game()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(GAME_PORT, MAX_PLAYERS)
	if err != OK:
		connection_status.emit("Could not start LAN room (port busy).")
		return false
	multiplayer.multiplayer_peer = _peer
	is_host = true
	player_names.clear()
	player_names[1] = player_name
	players_updated.emit()
	connection_status.emit("Hosting on LAN: " + get_local_ip())
	return true

func join_game(ip: String) -> bool:
	leave_game()
	var clean_ip := ip.strip_edges()
	if clean_ip.is_empty():
		connection_status.emit("Pick a room or enter host IP.")
		return false
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(clean_ip, GAME_PORT)
	if err != OK:
		connection_status.emit("Could not connect to " + clean_ip)
		return false
	multiplayer.multiplayer_peer = _peer
	is_host = false
	connection_status.emit("Connecting to " + clean_ip + "...")
	return true

func leave_game() -> void:
	if _peer != null:
		multiplayer.multiplayer_peer = null
		_peer.close()
		_peer = null
	is_host = false
	player_names.clear()
	players_updated.emit()

func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_register_player.rpc_id(id, 1, player_name)
		_sync_settings.rpc_id(id, enemy_mode, difficulty, selected_chapter)
		for pid in player_names.keys():
			_register_player.rpc_id(id, int(pid), str(player_names[pid]))

func _on_peer_disconnected(id: int) -> void:
	player_names.erase(id)
	players_updated.emit()

func _on_connected_to_server() -> void:
	var my_id := multiplayer.get_unique_id()
	_register_player.rpc(my_id, player_name)
	connection_status.emit("Joined room! Waiting for host to press START.")

func _on_connection_failed() -> void:
	leave_game()
	connection_status.emit("Connection failed. Same Wi-Fi / Hotspot?")

func _on_server_disconnected() -> void:
	leave_game()
	connection_status.emit("Host closed the room.")
	if get_tree().current_scene and get_tree().current_scene.scene_file_path != "res://scenes/lobby.tscn":
		get_tree().change_scene_to_file("res://scenes/lobby.tscn")

@rpc("any_peer", "call_local", "reliable")
func _register_player(id: int, p_name: String) -> void:
	player_names[id] = p_name
	players_updated.emit()

@rpc("authority", "call_local", "reliable")
func _sync_settings(e_mode: String, diff: String, chapter: int) -> void:
	enemy_mode = e_mode
	difficulty = diff
	selected_chapter = chapter
	settings_updated.emit()

@rpc("authority", "call_local", "reliable")
func start_match_rpc(e_mode: String, diff: String, chapter: int) -> void:
	enemy_mode = e_mode
	difficulty = diff
	selected_chapter = chapter
	get_tree().change_scene_to_file("res://scenes/game.tscn")
