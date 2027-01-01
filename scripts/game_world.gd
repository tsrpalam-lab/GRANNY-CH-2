extends Node3D

const MAX_SPAWNS := 9

var spawn_points: Array[Vector3] = [
	Vector3(-5.0, 0.2, 5.0),
	Vector3(-2.5, 0.2, 5.5),
	Vector3(0.0, 0.2, 6.0),
	Vector3(2.5, 0.2, 5.5),
	Vector3(5.0, 0.2, 5.0),
	Vector3(-5.5, 0.2, 2.0),
	Vector3(5.5, 0.2, 2.0),
	Vector3(-3.0, 0.2, 3.0),
	Vector3(3.0, 0.2, 3.0),
]

var ammo_pickups: Array[Dictionary] = []
var debug_lbl: Label

func _ready() -> void:
	_build_environment()
	_build_house_arena()
	_build_ammo_pickups()
	_build_fallback_camera()
	_build_hud()
	_spawn_players()
	if multiplayer.is_server() or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_spawn_enemies()

func _build_fallback_camera() -> void:
	var fcam := Camera3D.new()
	fcam.name = "FallbackCamera"
	fcam.position = Vector3(0, 2.6, 8.5)
	fcam.rotation_degrees = Vector3(-10, 0, 0)
	fcam.fov = 72.0
	add_child(fcam)
	fcam.make_current()

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.03, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.34, 0.42)
	env.ambient_light_energy = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.07, 0.10)
	env.fog_density = 0.02

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-48, -32, 0)
	moon.light_color = Color(0.72, 0.80, 0.98)
	moon.light_energy = 1.0
	add_child(moon)

	var lantern := OmniLight3D.new()
	lantern.position = Vector3(0, 3.2, 2.0)
	lantern.light_color = Color(1.0, 0.72, 0.42)
	lantern.light_energy = 3.2
	lantern.omni_range = 18.0
	add_child(lantern)

func _add_box(pos: Vector3, size: Vector3, color: Color, label_name: String = "") -> StaticBody3D:
	var sb := StaticBody3D.new()
	if label_name != "":
		sb.name = label_name
	sb.position = pos
	add_child(sb)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	sb.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	sb.add_child(mi)
	return sb

func _build_house_arena() -> void:
	_add_box(Vector3(0, -0.25, 0), Vector3(22, 0.5, 22), Color(0.28, 0.20, 0.14), "Floor")
	_add_box(Vector3(0, 4.6, 0), Vector3(22, 0.4, 22), Color(0.16, 0.14, 0.13), "Ceiling")

	_add_box(Vector3(0, 2.2, -11), Vector3(22, 4.4, 0.6), Color(0.24, 0.19, 0.17), "NorthWall")
	_add_box(Vector3(0, 2.2, 11), Vector3(22, 4.4, 0.6), Color(0.24, 0.19, 0.17), "SouthWall")
	_add_box(Vector3(-11, 2.2, 0), Vector3(0.6, 4.4, 22), Color(0.24, 0.19, 0.17), "WestWall")
	_add_box(Vector3(11, 2.2, 0), Vector3(0.6, 4.4, 22), Color(0.24, 0.19, 0.17), "EastWall")

	# Inner wall with 1.05m tight crawl gap
	_add_box(Vector3(-4.2, 2.2, 0), Vector3(6.0, 4.4, 0.45), Color(0.32, 0.24, 0.18), "InnerLeft")
	_add_box(Vector3(0.0, 2.75, 0), Vector3(2.4, 3.3, 0.45), Color(0.32, 0.24, 0.18), "CrawlGapHeader")
	_add_box(Vector3(4.5, 2.2, 0), Vector3(6.6, 4.4, 0.45), Color(0.32, 0.24, 0.18), "InnerRight")

	# Raised Security Room platform + Ladder visual
	_add_box(Vector3(7.0, 3.4, -7.2), Vector3(6.0, 0.4, 4.6), Color(0.26, 0.28, 0.30), "SecurityRoomFloor")
	_add_box(Vector3(7.0, 1.8, -4.85), Vector3(0.9, 3.6, 0.18), Color(0.56, 0.38, 0.20), "SecurityLadder")

	var sec_light := OmniLight3D.new()
	sec_light.position = Vector3(7.0, 4.2, -7.0)
	sec_light.light_color = Color(0.85, 0.95, 1.0)
	sec_light.light_energy = 2.0
	sec_light.omni_range = 10.0
	add_child(sec_light)

func _build_ammo_pickups() -> void:
	var positions := [Vector3(-7.0, 0.4, -7.0), Vector3(0.0, 0.4, -7.5)]
	for p in positions:
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.45, 0.30, 0.35)
		box.mesh = bm
		box.position = p
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.72, 0.18)
		box.material_override = mat
		add_child(box)
		ammo_pickups.append({"node": box, "respawn_timer": 0.0, "available": true})

func _process(delta: float) -> void:
	for item in ammo_pickups:
		if not item["available"]:
			item["respawn_timer"] -= delta
			if item["respawn_timer"] <= 0.0:
				item["available"] = true
				item["node"].visible = true

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var top_bar := HBoxContainer.new()
	top_bar.position = Vector2(18, 14)
	top_bar.add_theme_constant_override("separation", 12)
	canvas.add_child(top_bar)

	var back_btn := Button.new()
	back_btn.text = "← LOBBY"
	back_btn.custom_minimum_size = Vector2(110, 42)
	back_btn.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/lobby.tscn")
	)
	top_bar.add_child(back_btn)

	var info := Label.new()
	var diff_names := ["EASY", "HARD (CHAOS)", "NIGHTMARE"]
	var d_idx := 0
	var ch := 2
	if has_node("/root/GameState"):
		var gs = get_node("/root/GameState")
		if "difficulty" in gs:
			d_idx = clamp(int(gs.difficulty), 0, 2)
		if "selected_chapter" in gs:
			ch = int(gs.selected_chapter)
	info.text = "CH %d • %s" % [ch, diff_names[d_idx]]
	info.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	top_bar.add_child(info)

	debug_lbl = Label.new()
	debug_lbl.text = ""
	debug_lbl.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
	top_bar.add_child(debug_lbl)

func _spawn_players() -> void:
	var peer_ids: Array = []
	if has_node("/root/GameState"):
		var gs = get_node("/root/GameState")
		if "players" in gs and gs.players.size() > 0:
			peer_ids = gs.players.keys()
	if peer_ids.is_empty():
		peer_ids = [multiplayer.get_unique_id()]

	var player_script := load("res://scripts/player.gd")
	if player_script == null:
		debug_lbl.text = " | PLAYER_SCRIPT_FAIL"
		return

	debug_lbl.text = " | P_OK(%d)" % peer_ids.size()
	for i in range(min(peer_ids.size(), MAX_SPAWNS)):
		var pid: int = int(peer_ids[i])
		var p := CharacterBody3D.new()
		p.name = "Player_%d" % pid
		p.set_script(player_script)
		p.set_multiplayer_authority(pid)
		p.add_to_group("players")
		p.position = spawn_points[i % spawn_points.size()]
		p.rotation = Vector3.ZERO
		add_child(p)

func _spawn_enemies() -> void:
	var enemy_mode := 0
	if has_node("/root/GameState"):
		var gs = get_node("/root/GameState")
		if "enemy_mode" in gs:
			enemy_mode = int(gs.enemy_mode)

	var enemy_script := load("res://scripts/enemy.gd")
	if enemy_script == null:
		debug_lbl.text += " | ENEMY_SCRIPT_FAIL"
		return

	debug_lbl.text += " | E_OK"
	if enemy_mode == 0 or enemy_mode == 1:
		var granny := CharacterBody3D.new()
		granny.name = "Granny"
		granny.set_script(enemy_script)
		granny.set("enemy_type", "granny")
		granny.position = Vector3(-6.0, 0.2, -6.5)
		add_child(granny)

	if enemy_mode == 0 or enemy_mode == 2:
		var grandpa := CharacterBody3D.new()
		grandpa.name = "Grandpa"
		grandpa.set_script(enemy_script)
		grandpa.set("enemy_type", "grandpa")
		grandpa.position = Vector3(4.0, 0.2, -6.5)
		add_child(grandpa)

@rpc("any_peer", "reliable")
func notify_stun_alert(pos: Vector3, victim_is_crouching: bool) -> void:
	if not multiplayer.is_server():
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("alert_to_position"):
			e.alert_to_position(pos, victim_is_crouching)
		
