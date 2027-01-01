extends Control

var _broadcaster: PacketPeerUDP = null
var _listener: PacketPeerUDP = null
var _broadcast_timer: float = 0.0
var _lantern_phase: float = 0.0
var _discovered_rooms: Dictionary = {}

var _lantern_glow: ColorRect
var _start_btn: Button
var _diff_option: OptionButton
var _enemy_option: OptionButton
var _map_btn: Button
var _name_btn: Button
var _audio_btn: Button
var _host_btn: Button
var _join_btn: Button
var _count_label: Label
var _ip_label: Label
var _status_label: Label
var _slots_layer: Control

var _modal_bg: ColorRect
var _modal_box: VBoxContainer
var _modal_title: Label
var _rooms_box: VBoxContainer

func _ready() -> void:
	_build_porch_background()
	_build_squad_layer()
	_build_top_left_stack()
	_build_top_right_bar()
	_build_bottom_bar()
	_build_modal()

	GameState.players_updated.connect(_refresh_ui)
	GameState.settings_updated.connect(_refresh_settings_ui)
	GameState.connection_status.connect(func(msg: String): _status_label.text = msg)

	_refresh_settings_ui()
	_refresh_ui()

func _process(delta: float) -> void:
	# Subtle flickering lantern glow on the haunted porch
	_lantern_phase += delta * 6.5
	if _lantern_glow:
		var flicker := 0.24 + 0.05 * sin(_lantern_phase) + 0.03 * sin(_lantern_phase * 2.7)
		_lantern_glow.color = Color(0.95, 0.56, 0.16, clamp(flicker, 0.14, 0.34))

	# LAN Host beacon
	if GameState.is_host and _broadcaster != null:
		_broadcast_timer -= delta
		if _broadcast_timer <= 0.0:
			_broadcast_timer = 1.0
			var payload := JSON.stringify({
				"type": "gch2_room",
				"host": GameState.player_name,
				"count": max(1, GameState.player_names.size()),
				"diff": GameState.difficulty,
				"ch": GameState.selected_chapter
			})
			_broadcaster.put_packet(payload.to_utf8_buffer())

	# LAN room scan listener
	if _listener != null:
		while _listener.get_available_packet_count() > 0:
			var pkt := _listener.get_packet().get_string_from_utf8()
			var sender_ip := _listener.get_packet_ip()
			var parsed = JSON.parse_string(pkt)
			if parsed is Dictionary and str(parsed.get("type", "")) == "gch2_room":
				_discovered_rooms[sender_ip] = {
					"host": str(parsed.get("host", "Host")),
					"count": int(parsed.get("count", 1)),
					"diff": str(parsed.get("diff", "nightmare")),
					"ch": int(parsed.get("ch", 2)),
					"time": Time.get_ticks_msec()
				}
				_rebuild_room_list()

func _exit_tree() -> void:
	_stop_udp()

func _stop_udp() -> void:
	if _broadcaster != null:
		_broadcaster.close()
		_broadcaster = null
	if _listener != null:
		_listener.close()
		_listener = null

func _make_style(bg: Color, border: Color, radius: int = 8, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border_w)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _style_button(b: Button, bg: Color, border: Color, font_col: Color = Color(0.95, 0.93, 0.9), radius: int = 6, bw: int = 1) -> void:
	b.add_theme_stylebox_override("normal", _make_style(bg, border, radius, bw))
	b.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.12), border.lightened(0.18), radius, bw))
	b.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.15), border, radius, bw))
	b.add_theme_stylebox_override("disabled", _make_style(Color(0.12, 0.12, 0.13, 0.65), Color(0.28, 0.28, 0.3, 0.5), radius, bw))
	b.add_theme_color_override("font_color", font_col)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))

func _add_rect(pos: Vector2, sz: Vector2, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = sz
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r

func _build_porch_background() -> void:
	# Night sky & mist
	_add_rect(Vector2(0, 0), Vector2(1280, 720), Color(0.035, 0.045, 0.065, 1.0))
	_add_rect(Vector2(0, 0), Vector2(1280, 260), Color(0.055, 0.075, 0.11, 0.85))
	# Moon glow
	_add_rect(Vector2(980, 62), Vector2(78, 78), Color(0.75, 0.82, 0.92, 0.14))
	_add_rect(Vector2(996, 78), Vector2(46, 46), Color(0.88, 0.92, 0.98, 0.24))
	# Haunted house silhouette & doorway
	_add_rect(Vector2(210, 80), Vector2(560, 460), Color(0.08, 0.065, 0.06, 1.0))
	_add_rect(Vector2(170, 58), Vector2(640, 46), Color(0.05, 0.04, 0.04, 1.0))
	_add_rect(Vector2(360, 220), Vector2(125, 310), Color(0.025, 0.02, 0.02, 1.0))
	# Broken window frames
	_add_rect(Vector2(248, 250), Vector2(74, 110), Color(0.03, 0.035, 0.045, 1.0))
	_add_rect(Vector2(540, 240), Vector2(92, 115), Color(0.03, 0.035, 0.045, 1.0))
	# Porch pillars & roof beam
	_add_rect(Vector2(0, 150), Vector2(1280, 26), Color(0.06, 0.05, 0.045, 1.0))
	_add_rect(Vector2(300, 170), Vector2(28, 390), Color(0.09, 0.07, 0.06, 1.0))
	_add_rect(Vector2(760, 170), Vector2(28, 390), Color(0.09, 0.07, 0.06, 1.0))
	_add_rect(Vector2(1140, 170), Vector2(30, 390), Color(0.08, 0.065, 0.055, 1.0))
	# Porch railing (right)
	_add_rect(Vector2(1130, 395), Vector2(150, 16), Color(0.09, 0.075, 0.065, 1.0))
	# Wooden deck floorboards
	_add_rect(Vector2(0, 520), Vector2(1280, 200), Color(0.085, 0.07, 0.06, 1.0))
	for i in range(6):
		_add_rect(Vector2(0, 535 + i * 26), Vector2(1280, 2), Color(0.04, 0.03, 0.025, 0.7))
	# Misty fog bands
	_add_rect(Vector2(0, 445), Vector2(1280, 95), Color(0.28, 0.34, 0.42, 0.12))
	_add_rect(Vector2(0, 505), Vector2(1280, 75), Color(0.32, 0.36, 0.44, 0.09))
	# Porch hanging lantern & warm flickering glow
	_add_rect(Vector2(560, 176), Vector2(4, 38), Color(0.15, 0.12, 0.1, 1.0))
	_add_rect(Vector2(548, 212), Vector2(28, 38), Color(0.96, 0.72, 0.28, 0.92))
	_lantern_glow = _add_rect(Vector2(410, 145), Vector2(304, 240), Color(0.95, 0.56, 0.16, 0.22))

func _build_squad_layer() -> void:
	_slots_layer = Control.new()
	_slots_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slots_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_slots_layer)

func _build_top_left_stack() -> void:
	var stack := VBoxContainer.new()
	stack.position = Vector2(28, 24)
	stack.size = Vector2(246, 290)
	stack.add_theme_constant_override("separation", 8)
	add_child(stack)

	# Big PUBG-style START button
	_start_btn = Button.new()
	_start_btn.text = "START"
	_start_btn.custom_minimum_size = Vector2(246, 74)
	_start_btn.add_theme_font_size_override("font_size", 32)
	_style_button(_start_btn, Color(0.48, 0.11, 0.09, 0.96), Color(0.92, 0.68, 0.28, 0.95), Color(1.0, 0.93, 0.68), 6, 2)
	_start_btn.pressed.connect(_on_start_pressed)
	stack.add_child(_start_btn)

	# Difficulty selector (Easy / Hard Chaos / Nightmare)
	_diff_option = OptionButton.new()
	_diff_option.custom_minimum_size = Vector2(246, 40)
	_diff_option.add_item("EASY  (Normal)")
	_diff_option.add_item("HARD  (Chaos)")
	_diff_option.add_item("NIGHTMARE")
	_style_button(_diff_option, Color(0.08, 0.09, 0.11, 0.86), Color(0.32, 0.35, 0.4, 0.85), Color(0.93, 0.93, 0.95), 5, 1)
	_diff_option.item_selected.connect(_on_setting_changed)
	stack.add_child(_diff_option)

	# Enemies + 9 MAX selector
	_enemy_option = OptionButton.new()
	_enemy_option.custom_minimum_size = Vector2(246, 40)
	_enemy_option.add_item("BOTH  |  9 MAX")
	_enemy_option.add_item("GRANNY  |  9 MAX")
	_enemy_option.add_item("GRANDPA  |  9 MAX")
	_style_button(_enemy_option, Color(0.08, 0.09, 0.11, 0.86), Color(0.32, 0.35, 0.4, 0.85), Color(0.93, 0.93, 0.95), 5, 1)
	_enemy_option.item_selected.connect(_on_setting_changed)
	stack.add_child(_enemy_option)

	# Selected Map Picker (Ch 1 / Ch 2 / Ch 3)
	_map_btn = Button.new()
	_map_btn.custom_minimum_size = Vector2(246, 68)
	_map_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_map_btn.text = "Selected:\nChapter 2  (Grandpa's)"
	_map_btn.add_theme_font_size_override("font_size", 16)
	_style_button(_map_btn, Color(0.11, 0.14, 0.18, 0.88), Color(0.45, 0.56, 0.66, 0.85), Color(0.95, 0.97, 1.0), 6, 1)
	_map_btn.pressed.connect(_open_map_modal)
	stack.add_child(_map_btn)

func _build_top_right_bar() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(960, 24)
	row.size = Vector2(292, 46)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	add_child(row)

	_name_btn = Button.new()
	_name_btn.text = GameState.player_name
	_name_btn.custom_minimum_size = Vector2(168, 44)
	_style_button(_name_btn, Color(0.08, 0.09, 0.11, 0.86), Color(0.35, 0.38, 0.44, 0.85), Color(0.96, 0.96, 0.96), 6, 1)
	_name_btn.pressed.connect(_open_name_modal)
	row.add_child(_name_btn)

	var settings_btn := Button.new()
	settings_btn.text = "SET"
	settings_btn.custom_minimum_size = Vector2(54, 44)
	_style_button(settings_btn, Color(0.08, 0.09, 0.11, 0.86), Color(0.35, 0.38, 0.44, 0.85), Color(0.92, 0.92, 0.92), 6, 1)
	settings_btn.pressed.connect(_open_settings_modal)
	row.add_child(settings_btn)

	_audio_btn = Button.new()
	_audio_btn.text = "SND"
	_audio_btn.custom_minimum_size = Vector2(54, 44)
	_style_button(_audio_btn, Color(0.08, 0.09, 0.11, 0.86), Color(0.35, 0.38, 0.44, 0.85), Color(0.92, 0.92, 0.92), 6, 1)
	_audio_btn.pressed.connect(func():
		GameState.toggle_audio()
		_audio_btn.text = "OFF" if GameState.audio_muted else "SND"
	)
	row.add_child(_audio_btn)

func _build_bottom_bar() -> void:
	# Subtle status line right above bottom bar
	_status_label = Label.new()
	_status_label.position = Vector2(28, 616)
	_status_label.size = Vector2(680, 28)
	_status_label.text = "Tap HOST ROOM or JOIN LAN to play on Wi-Fi / Hotspot."
	_status_label.add_theme_font_size_override("font_size", 15)
	_status_label.add_theme_color_override("font_color", Color(0.92, 0.82, 0.56, 0.95))
	add_child(_status_label)

	# Bottom bar container
	var bar := PanelContainer.new()
	bar.position = Vector2(0, 650)
	bar.size = Vector2(1280, 70)
	var bar_sb := _make_style(Color(0.04, 0.04, 0.05, 0.90), Color(0.24, 0.22, 0.22, 0.65), 0, 1)
	bar.add_theme_stylebox_override("panel", bar_sb)
	add_child(bar)

	var left := HBoxContainer.new()
	left.position = Vector2(24, 661)
	left.size = Vector2(620, 48)
	left.add_theme_constant_override("separation", 12)
	add_child(left)

	_host_btn = Button.new()
	_host_btn.text = "HOST ROOM"
	_host_btn.custom_minimum_size = Vector2(150, 46)
	_style_button(_host_btn, Color(0.14, 0.14, 0.16, 0.92), Color(0.55, 0.42, 0.26, 0.9), Color(0.98, 0.94, 0.84), 6, 1)
	_host_btn.pressed.connect(_on_host_pressed)
	left.add_child(_host_btn)

	_join_btn = Button.new()
	_join_btn.text = "JOIN LAN"
	_join_btn.custom_minimum_size = Vector2(140, 46)
	_style_button(_join_btn, Color(0.12, 0.13, 0.15, 0.92), Color(0.38, 0.42, 0.48, 0.9), Color(0.95, 0.96, 0.98), 6, 1)
	_join_btn.pressed.connect(_open_join_modal)
	left.add_child(_join_btn)

	var custom_btn := Button.new()
	custom_btn.text = "CUSTOMIZE (SOON)"
	custom_btn.custom_minimum_size = Vector2(190, 46)
	_style_button(custom_btn, Color(0.11, 0.10, 0.12, 0.90), Color(0.62, 0.20, 0.20, 0.85), Color(0.92, 0.84, 0.84), 6, 1)
	custom_btn.pressed.connect(func(): _status_label.text = "Custom outfits & Granny/Grandpa skins coming in next update!")
	left.add_child(custom_btn)

	var right := HBoxContainer.new()
	right.position = Vector2(930, 661)
	right.size = Vector2(326, 48)
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 10)
	add_child(right)

	var count_panel := PanelContainer.new()
	count_panel.add_theme_stylebox_override("panel", _make_style(Color(0.28, 0.20, 0.08, 0.92), Color(0.88, 0.68, 0.28, 0.9), 6, 1))
	_count_label = Label.new()
	_count_label.text = "1/9"
	_count_label.add_theme_font_size_override("font_size", 18)
	_count_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.68))
	count_panel.add_child(_count_label)
	right.add_child(count_panel)

	var ip_panel := PanelContainer.new()
	ip_panel.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.10, 0.12, 0.92), Color(0.35, 0.38, 0.44, 0.85), 6, 1))
	_ip_label = Label.new()
	_ip_label.text = GameState.get_local_ip()
	_ip_label.add_theme_font_size_override("font_size", 16)
	_ip_label.add_theme_color_override("font_color", Color(0.90, 0.92, 0.95))
	ip_panel.add_child(_ip_label)
	right.add_child(ip_panel)

func _build_modal() -> void:
	_modal_bg = ColorRect.new()
	_modal_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_bg.color = Color(0.0, 0.0, 0.0, 0.68)
	_modal_bg.visible = false
	add_child(_modal_bg)

	var card := PanelContainer.new()
	card.position = Vector2(390, 150)
	card.size = Vector2(500, 390)
	card.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.08, 0.10, 0.97), Color(0.68, 0.24, 0.22, 0.9), 10, 2))
	_modal_bg.add_child(card)

	_modal_box = VBoxContainer.new()
	_modal_box.add_theme_constant_override("separation", 12)
	card.add_child(_modal_box)

	_modal_title = Label.new()
	_modal_title.add_theme_font_size_override("font_size", 22)
	_modal_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56))
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_box.add_child(_modal_title)

func _clear_modal_body() -> void:
	for c in _modal_box.get_children():
		if c != _modal_title:
			c.queue_free()

func _add_close_btn() -> void:
	var close := Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(0, 42)
	_style_button(close, Color(0.18, 0.15, 0.16, 0.95), Color(0.45, 0.4, 0.42, 0.9))
	close.pressed.connect(func():
		_modal_bg.visible = false
		if _listener != null:
			_listener.close()
			_listener = null
	)
	_modal_box.add_child(close)

func _open_name_modal() -> void:
	_clear_modal_body()
	_modal_title.text = "PLAYER NAME"
	var inp := LineEdit.new()
	inp.text = GameState.player_name
	inp.placeholder_text = "Enter name (max 16)"
	inp.max_length = 16
	inp.custom_minimum_size = Vector2(0, 46)
	_modal_box.add_child(inp)

	var save_b := Button.new()
	save_b.text = "SAVE NAME"
	save_b.custom_minimum_size = Vector2(0, 46)
	_style_button(save_b, Color(0.48, 0.12, 0.10, 0.96), Color(0.92, 0.68, 0.28, 0.95))
	save_b.pressed.connect(func():
		GameState.save_player_name(inp.text)
		_modal_bg.visible = false
		_refresh_ui()
	)
	_modal_box.add_child(save_b)
	_add_close_btn()
	_modal_bg.visible = true

func _open_map_modal() -> void:
	_clear_modal_body()
	_modal_title.text = "SELECT CHAPTER"
	var chapters := [
		{"id": 1, "label": "Chapter 1 — Granny's House (Coming Soon)", "active": false},
		{"id": 2, "label": "Chapter 2 — Grandpa's House (ACTIVE)", "active": true},
		{"id": 3, "label": "Chapter 3 — The Manor (Coming Soon)", "active": false}
	]
	for ch in chapters:
		var b := Button.new()
		b.text = str(ch["label"])
		b.custom_minimum_size = Vector2(0, 50)
		b.disabled = not bool(ch["active"])
		_style_button(b, Color(0.14, 0.18, 0.22, 0.95), Color(0.55, 0.68, 0.80, 0.9))
		var cid: int = int(ch["id"])
		b.pressed.connect(func():
			GameState.selected_chapter = cid
			_modal_bg.visible = false
			_push_settings()
			_refresh_settings_ui()
		)
		_modal_box.add_child(b)
	_add_close_btn()
	_modal_bg.visible = true

func _open_join_modal() -> void:
	_clear_modal_body()
	_modal_title.text = "JOIN LAN ROOM"

	_rooms_box = VBoxContainer.new()
	_rooms_box.add_theme_constant_override("separation", 6)
	_modal_box.add_child(_rooms_box)

	var ip_inp := LineEdit.new()
	ip_inp.placeholder_text = "Or type Host IP (e.g. 192.168.43.1)"
	ip_inp.custom_minimum_size = Vector2(0, 44)
	_modal_box.add_child(ip_inp)

	var join_ip := Button.new()
	join_ip.text = "JOIN BY IP"
	join_ip.custom_minimum_size = Vector2(0, 46)
	_style_button(join_ip, Color(0.18, 0.36, 0.22, 0.95), Color(0.45, 0.78, 0.50, 0.9))
	join_ip.pressed.connect(func():
		_stop_udp()
		_modal_bg.visible = false
		GameState.join_game(ip_inp.text)
		_refresh_ui()
	)
	_modal_box.add_child(join_ip)

	_add_close_btn()
	_modal_bg.visible = true

	_discovered_rooms.clear()
	if _listener != null:
		_listener.close()
	_listener = PacketPeerUDP.new()
	var err := _listener.bind(GameState.DISCOVERY_PORT)
	if err == OK:
		_status_label.text = "Scanning Wi-Fi / Hotspot for rooms..."
	_rebuild_room_list()

func _rebuild_room_list() -> void:
	if _rooms_box == null or not is_instance_valid(_rooms_box):
		return
	for c in _rooms_box.get_children():
		c.queue_free()
	var now := Time.get_ticks_msec()
	var found := 0
	for ip in _discovered_rooms.keys():
		var info: Dictionary = _discovered_rooms[ip]
		if now - int(info["time"]) > 5000:
			continue
		found += 1
		var b := Button.new()
		b.text = "Join %s (%d/9) · CH %d · %s" % [str(info["host"]), int(info["count"]), int(info["ch"]), str(info["diff"]).to_upper()]
		b.custom_minimum_size = Vector2(0, 44)
		_style_button(b, Color(0.16, 0.20, 0.28, 0.95), Color(0.55, 0.70, 0.90, 0.9))
		var target_ip := str(ip)
		b.pressed.connect(func():
			_stop_udp()
			_modal_bg.visible = false
			GameState.join_game(target_ip)
			_refresh_ui()
		)
		_rooms_box.add_child(b)
	if found == 0:
		var lbl := Label.new()
		lbl.text = "No rooms found yet — make sure Host tapped HOST ROOM."
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rooms_box.add_child(lbl)

func _open_settings_modal() -> void:
	_clear_modal_body()
	_modal_title.text = "SETTINGS"
	var info := Label.new()
	info.text = "Your LAN IP: %s\n\nAd-Free • Zero Login\nControls & sensitivity sliders coming next!" % GameState.get_local_ip()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_box.add_child(info)
	_add_close_btn()
	_modal_bg.visible = true

func _on_setting_changed(_idx: int) -> void:
	match _diff_option.selected:
		0: GameState.difficulty = "easy"
		1: GameState.difficulty = "hard"
		_: GameState.difficulty = "nightmare"
	match _enemy_option.selected:
		1: GameState.enemy_mode = "granny"
		2: GameState.enemy_mode = "grandpa"
		_: GameState.enemy_mode = "both"
	_push_settings()

func _push_settings() -> void:
	if GameState.is_host and multiplayer.has_multiplayer_peer():
		GameState._sync_settings.rpc(GameState.enemy_mode, GameState.difficulty, GameState.selected_chapter)

func _refresh_settings_ui() -> void:
	match GameState.difficulty:
		"easy": _diff_option.select(0)
		"hard": _diff_option.select(1)
		_: _diff_option.select(2)
	match GameState.enemy_mode:
		"granny": _enemy_option.select(1)
		"grandpa": _enemy_option.select(2)
		_: _enemy_option.select(0)
	var ch_name := "Grandpa's" if GameState.selected_chapter == 2 else ("Granny's" if GameState.selected_chapter == 1 else "Manor")
	_map_btn.text = "Selected:\nChapter %d  (%s)" % [GameState.selected_chapter, ch_name]

func _on_host_pressed() -> void:
	if GameState.is_host:
		_stop_udp()
		GameState.leave_game()
		_refresh_ui()
		return
	_stop_udp()
	if GameState.host_game():
		_broadcaster = PacketPeerUDP.new()
		_broadcaster.set_broadcast_enabled(true)
		_broadcaster.set_dest_address("255.255.255.255", GameState.DISCOVERY_PORT)
		_broadcast_timer = 0.0
		_refresh_ui()

func _on_start_pressed() -> void:
	if not multiplayer.has_multiplayer_peer():
		# Solo instant play!
		GameState.player_names = {1: GameState.player_name}
		GameState.is_host = true
		get_tree().change_scene_to_file("res://scenes/game.tscn")
		return
	if GameState.is_host:
		_stop_udp()
		GameState.start_match_rpc.rpc(GameState.enemy_mode, GameState.difficulty, GameState.selected_chapter)

func _refresh_ui() -> void:
	_name_btn.text = GameState.player_name
	_ip_label.text = GameState.get_local_ip()

	var in_room := multiplayer.has_multiplayer_peer()
	var player_list: Array = []
	if in_room and not GameState.player_names.is_empty():
		var ids := GameState.player_names.keys()
		ids.sort()
		for pid in ids:
			player_list.append({"id": int(pid), "name": str(GameState.player_names[pid])})
	else:
		player_list.append({"id": 1, "name": GameState.player_name})

	_count_label.text = "%d/9" % player_list.size()
	_host_btn.text = "CLOSE ROOM" if GameState.is_host else "HOST ROOM"
	_start_btn.text = "START" if (not in_room or GameState.is_host) else "WAIT..."
	_start_btn.disabled = (in_room and not GameState.is_host)
	_diff_option.disabled = (in_room and not GameState.is_host)
	_enemy_option.disabled = (in_room and not GameState.is_host)
	_map_btn.disabled = (in_room and not GameState.is_host)

	_render_squad_lineup(player_list)

func _render_squad_lineup(player_list: Array) -> void:
	for c in _slots_layer.get_children():
		c.queue_free()

	# 9 staggered positions across the porch (slot 0 is Host front-center!)
	var slot_pos: Array[Vector2] = [
		Vector2(640, 560), # Host center
		Vector2(500, 520), # 2
		Vector2(780, 520), # 3
		Vector2(365, 488), # 4
		Vector2(915, 488), # 5
		Vector2(245, 466), # 6
		Vector2(1035, 466), # 7
		Vector2(430, 442), # 8
		Vector2(850, 442)  # 9
	]
	var jacket_cols: Array[Color] = [
		Color(0.24, 0.28, 0.30),
		Color(0.26, 0.39, 0.22),
		Color(0.38, 0.34, 0.30),
		Color(0.22, 0.27, 0.36),
		Color(0.34, 0.26, 0.26),
		Color(0.32, 0.34, 0.24),
		Color(0.28, 0.24, 0.34),
		Color(0.36, 0.30, 0.22),
		Color(0.22, 0.32, 0.34)
	]

	for i in range(9):
		var p := slot_pos[i]
		var sc := 1.0 if i == 0 else (0.86 if i <= 2 else 0.72)

		if i < player_list.size():
			var info: Dictionary = player_list[i]
			var is_h := (int(info["id"]) == 1)
			var jcol: Color = jacket_cols[i % jacket_cols.size()]

			# Stylized survivor avatar silhouette
			var legs := ColorRect.new()
			legs.position = p + Vector2(-22 * sc, -95 * sc)
			legs.size = Vector2(44 * sc, 92 * sc)
			legs.color = Color(0.11, 0.12, 0.15, 1.0)
			_slots_layer.add_child(legs)

			var torso := ColorRect.new()
			torso.position = p + Vector2(-34 * sc, -198 * sc)
			torso.size = Vector2(68 * sc, 110 * sc)
			torso.color = jcol
			_slots_layer.add_child(torso)

			var head := ColorRect.new()
			head.position = p + Vector2(-22 * sc, -248 * sc)
			head.size = Vector2(44 * sc, 48 * sc)
			head.color = Color(0.76, 0.62, 0.52, 1.0)
			_slots_layer.add_child(head)

			var hood := ColorRect.new()
			hood.position = p + Vector2(-26 * sc, -258 * sc)
			hood.size = Vector2(52 * sc, 24 * sc)
			hood.color = jcol.darkened(0.28)
			_slots_layer.add_child(hood)

			# Floating PUBG-style name tag
			var tag := PanelContainer.new()
			tag.position = p + Vector2(-72, 6)
			tag.size = Vector2(144, 30)
			var bcol := Color(0.92, 0.70, 0.28, 0.95) if is_h else Color(0.42, 0.46, 0.52, 0.85)
			tag.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.06, 0.08, 0.88), bcol, 5, 1))
			var lbl := Label.new()
			lbl.text = ("★ " if is_h else "") + str(info["name"])
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", 14)
			lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.58) if is_h else Color(0.94, 0.94, 0.96))
			tag.add_child(lbl)
			_slots_layer.add_child(tag)
		else:
			# Subtle empty slot marker for friends joining over LAN
			var empty_dot := PanelContainer.new()
			empty_dot.position = p + Vector2(-18, -110)
			empty_dot.size = Vector2(36, 36)
			empty_dot.add_theme_stylebox_override("panel", _make_style(Color(0.18, 0.20, 0.24, 0.28), Color(0.55, 0.60, 0.68, 0.30), 18, 1))
			var plus := Label.new()
			plus.text = "+"
			plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			plus.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92, 0.45))
			empty_dot.add_child(plus)
			_slots_layer.add_child(empty_dot)
