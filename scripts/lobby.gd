extends Control

const BG_PATH := "res://assets/lobby_bg.png"

var status_lbl: Label
var count_lbl: Label
var ip_lbl: Label
var host_btn: Button
var join_btn: Button
var name_btn: Button
var map_btn: Button
var diff_opt: OptionButton
var enemy_opt: OptionButton
var lantern_glow: TextureRect
var squad_layer: Control
var modal_layer: Control

var _pulse_time: float = 0.0
var _avatar_textures: Array[Texture2D] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preload_avatars()
	_build_background()
	_build_squad_layer()
	_build_top_left()
	_build_top_right()
	_build_bottom_bar()
	_build_modal_layer()

	GameState.players_updated.connect(_refresh_ui)
	GameState.status_changed.connect(func(msg): status_lbl.text = msg)
	GameState.room_state_changed.connect(_refresh_ui)
	_refresh_ui()

func _process(delta: float) -> void:
	_pulse_time += delta
	if lantern_glow != null:
		lantern_glow.modulate.a = 0.56 + 0.14 * sin(_pulse_time * 3.1) + 0.05 * sin(_pulse_time * 8.3)

func _preload_avatars() -> void:
	_avatar_textures.clear()
	for i in range(3):
		var path := "res://assets/avatars/survivor_%d.png" % i
		if ResourceLoader.exists(path):
			var tex := load(path)
			if tex is Texture2D:
				_avatar_textures.append(tex)

func _style_box(bg: Color, border: Color = Color(0.32, 0.28, 0.30), radius: int = 8, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	return sb

func _build_background() -> void:
	# Fallback dark backdrop if image isn't uploaded yet
	var fallback := ColorRect.new()
	fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback.color = Color(0.035, 0.045, 0.075)
	add_child(fallback)

	# Full-bleed locked 2D porch image (zero gray bars on any phone ratio)
	if ResourceLoader.exists(BG_PATH):
		var tex := load(BG_PATH)
		if tex is Texture2D:
			var bg_img := TextureRect.new()
			bg_img.texture = tex
			bg_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			bg_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			bg_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(bg_img)

	# Subtle animated warm radial lantern glow over the porch lamp
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 0.72, 0.28, 0.45),
		Color(0.90, 0.45, 0.12, 0.15),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	gtex.width = 256
	gtex.height = 256

	lantern_glow = TextureRect.new()
	lantern_glow.texture = gtex
	lantern_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lantern_glow.anchor_left = 0.28
	lantern_glow.anchor_right = 0.73
	lantern_glow.anchor_top = 0.0
	lantern_glow.anchor_bottom = 0.58
	lantern_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lantern_glow)

	# Soft bottom vignette so UI bar pops cleanly
	var vgrad := Gradient.new()
	vgrad.colors = PackedColorArray([Color(0.0, 0.0, 0.0, 0.0), Color(0.02, 0.02, 0.03, 0.78)])
	var vtex := GradientTexture2D.new()
	vtex.gradient = vgrad
	vtex.fill_from = Vector2(0.5, 0.0)
	vtex.fill_to = Vector2(0.5, 1.0)
	var vignette := TextureRect.new()
	vignette.texture = vtex
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.anchor_left = 0.0
	vignette.anchor_right = 1.0
	vignette.anchor_top = 0.65
	vignette.anchor_bottom = 1.0
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)

func _build_squad_layer() -> void:
	squad_layer = Control.new()
	squad_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	squad_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(squad_layer)

func _build_top_left() -> void:
	var box := VBoxContainer.new()
	box.anchor_left = 0.02
	box.anchor_top = 0.035
	box.anchor_right = 0.22
	box.anchor_bottom = 0.42
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	var start_btn := Button.new()
	start_btn.text = "START"
	start_btn.custom_minimum_size = Vector2(0, 62)
	start_btn.add_theme_font_size_override("font_size", 26)
	start_btn.add_theme_color_override("font_color", Color(1.0, 0.90, 0.58))
	start_btn.add_theme_stylebox_override("normal", _style_box(Color(0.52, 0.11, 0.09, 0.95), Color(0.95, 0.62, 0.26), 8, 2))
	start_btn.add_theme_stylebox_override("pressed", _style_box(Color(0.68, 0.16, 0.12), Color(1.0, 0.78, 0.35), 8, 2))
	start_btn.pressed.connect(func(): GameState.start_match())
	box.add_child(start_btn)

	diff_opt = OptionButton.new()
	diff_opt.add_item("EASY")
	diff_opt.add_item("HARD (CHAOS)")
	diff_opt.add_item("NIGHTMARE")
	diff_opt.selected = GameState.difficulty
	diff_opt.custom_minimum_size = Vector2(0, 38)
	diff_opt.add_theme_stylebox_override("normal", _style_box(Color(0.06, 0.07, 0.10, 0.88), Color(0.38, 0.38, 0.45), 6, 1))
	diff_opt.item_selected.connect(func(idx):
		GameState.difficulty = idx
		GameState.push_settings()
	)
	box.add_child(diff_opt)

	enemy_opt = OptionButton.new()
	enemy_opt.add_item("BOTH  |  9 MAX")
	enemy_opt.add_item("GRANNY  |  9 MAX")
	enemy_opt.add_item("GRANDPA  |  9 MAX")
	enemy_opt.selected = GameState.enemy_mode
	enemy_opt.custom_minimum_size = Vector2(0, 38)
	enemy_opt.add_theme_stylebox_override("normal", _style_box(Color(0.06, 0.07, 0.10, 0.88), Color(0.38, 0.38, 0.45), 6, 1))
	enemy_opt.item_selected.connect(func(idx):
		GameState.enemy_mode = idx
		GameState.push_settings()
	)
	box.add_child(enemy_opt)

	map_btn = Button.new()
	map_btn.custom_minimum_size = Vector2(0, 52)
	map_btn.add_theme_stylebox_override("normal", _style_box(Color(0.08, 0.10, 0.14, 0.90), Color(0.45, 0.50, 0.58), 6, 1))
	map_btn.pressed.connect(_open_map_modal)
	box.add_child(map_btn)

func _build_top_right() -> void:
	var row := HBoxContainer.new()
	row.anchor_left = 0.68
	row.anchor_right = 0.98
	row.anchor_top = 0.035
	row.anchor_bottom = 0.10
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	add_child(row)

	name_btn = Button.new()
	name_btn.custom_minimum_size = Vector2(140, 40)
	name_btn.add_theme_stylebox_override("normal", _style_box(Color(0.07, 0.08, 0.11, 0.88), Color(0.44, 0.44, 0.50), 6, 1))
	name_btn.pressed.connect(_open_name_modal)
	row.add_child(name_btn)

	var set_btn := Button.new()
	set_btn.text = "SET"
	set_btn.custom_minimum_size = Vector2(54, 40)
	set_btn.add_theme_stylebox_override("normal", _style_box(Color(0.07, 0.08, 0.11, 0.88), Color(0.44, 0.44, 0.50), 6, 1))
	set_btn.pressed.connect(_open_settings_modal)
	row.add_child(set_btn)

	var snd_btn := Button.new()
	snd_btn.text = "SND"
	snd_btn.custom_minimum_size = Vector2(54, 40)
	snd_btn.add_theme_stylebox_override("normal", _style_box(Color(0.07, 0.08, 0.11, 0.88), Color(0.44, 0.44, 0.50), 6, 1))
	snd_btn.pressed.connect(func():
		GameState.toggle_audio()
		snd_btn.text = "OFF" if GameState.audio_muted else "SND"
	)
	row.add_child(snd_btn)

func _build_bottom_bar() -> void:
	status_lbl = Label.new()
	status_lbl.anchor_left = 0.02
	status_lbl.anchor_right = 0.65
	status_lbl.anchor_top = 0.835
	status_lbl.anchor_bottom = 0.88
	status_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.38))
	status_lbl.add_theme_font_size_override("font_size", 15)
	status_lbl.text = "Hotspot Host: tap HOST ROOM. Friends: connect Wi-Fi & tap JOIN."
	add_child(status_lbl)

	var bar := Panel.new()
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 0.885
	bar.anchor_bottom = 1.0
	bar.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.035, 0.045, 0.90), Color(0.32, 0.24, 0.20), 0, 1))
	add_child(bar)

	var row := HBoxContainer.new()
	row.anchor_left = 0.02
	row.anchor_right = 0.98
	row.anchor_top = 0.90
	row.anchor_bottom = 0.985
	row.add_theme_constant_override("separation", 10)
	add_child(row)

	host_btn = Button.new()
	host_btn.text = "HOST ROOM"
	host_btn.custom_minimum_size = Vector2(145, 44)
	host_btn.add_theme_stylebox_override("normal", _style_box(Color(0.14, 0.14, 0.16, 0.95), Color(0.76, 0.60, 0.30), 6, 1))
	host_btn.pressed.connect(func():
		if GameState.is_hosting or GameState.is_connected_client:
			GameState.leave_room()
		else:
			GameState.host_room()
		_refresh_ui()
	)
	row.add_child(host_btn)

	join_btn = Button.new()
	join_btn.text = "JOIN (AUTO)"
	join_btn.custom_minimum_size = Vector2(145, 44)
	join_btn.add_theme_stylebox_override("normal", _style_box(Color(0.12, 0.24, 0.18, 0.95), Color(0.42, 0.82, 0.56), 6, 1))
	join_btn.pressed.connect(func():
		if GameState.auto_joining:
			GameState.stop_scan()
			status_lbl.text = "Stopped searching."
		else:
			GameState.start_auto_join()
		_refresh_ui()
	)
	row.add_child(join_btn)

	var cust_btn := Button.new()
	cust_btn.text = "CUSTOMIZE (SOON)"
	cust_btn.custom_minimum_size = Vector2(175, 44)
	cust_btn.add_theme_color_override("font_color", Color(0.95, 0.65, 0.65))
	cust_btn.add_theme_stylebox_override("normal", _style_box(Color(0.12, 0.08, 0.09, 0.95), Color(0.55, 0.22, 0.24), 6, 1))
	cust_btn.pressed.connect(func():
		status_lbl.text = "Custom outfits & Granny/Grandpa parkas coming soon!"
	)
	row.add_child(cust_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	count_lbl = Label.new()
	count_lbl.text = " 1/9 "
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_lbl.custom_minimum_size = Vector2(64, 40)
	count_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.38))
	var cp := PanelContainer.new()
	cp.add_theme_stylebox_override("panel", _style_box(Color(0.24, 0.17, 0.08, 0.95), Color(0.85, 0.62, 0.24), 6, 1))
	cp.add_child(count_lbl)
	row.add_child(cp)

	ip_lbl = Label.new()
	ip_lbl.text = GameState.get_local_ip()
	ip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ip_lbl.custom_minimum_size = Vector2(124, 40)
	ip_lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	var ip_panel := PanelContainer.new()
	ip_panel.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.09, 0.12, 0.95), Color(0.32, 0.35, 0.42), 6, 1))
	ip_panel.add_child(ip_lbl)
	row.add_child(ip_panel)

func _build_modal_layer() -> void:
	modal_layer = Control.new()
	modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.visible = false
	add_child(modal_layer)

func _clear_modal() -> void:
	for c in modal_layer.get_children():
		c.queue_free()
	modal_layer.visible = false

func _open_modal_card(title_text: String) -> VBoxContainer:
	_clear_modal()
	modal_layer.visible = true

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.62)
	modal_layer.add_child(dim)

	var card := PanelContainer.new()
	card.anchor_left = 0.28
	card.anchor_right = 0.72
	card.anchor_top = 0.22
	card.anchor_bottom = 0.78
	card.add_theme_stylebox_override("panel", _style_box(Color(0.09, 0.08, 0.11), Color(0.75, 0.32, 0.26), 12, 2))
	modal_layer.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	vb.add_child(title)
	return vb

func _open_name_modal() -> void:
	var vb := _open_modal_card("PLAYER NAME")
	var inp := LineEdit.new()
	inp.text = GameState.player_name
	inp.max_length = 16
	inp.placeholder_text = "Enter your name"
	inp.custom_minimum_size = Vector2(0, 44)
	vb.add_child(inp)

	var save := Button.new()
	save.text = "SAVE"
	save.custom_minimum_size = Vector2(0, 44)
	save.pressed.connect(func():
		GameState.set_player_name(inp.text)
		_clear_modal()
		_refresh_ui()
	)
	vb.add_child(save)

	var close := Button.new()
	close.text = "CANCEL"
	close.pressed.connect(_clear_modal)
	vb.add_child(close)

func _open_map_modal() -> void:
	var vb := _open_modal_card("SELECT CHAPTER")
	var maps := [
		{"id": 1, "label": "Chapter 1 — Granny's House (SOON)", "active": false},
		{"id": 2, "label": "Chapter 2 — Grandpa's House", "active": true},
		{"id": 3, "label": "Chapter 3 — Manor (SOON)", "active": false},
	]
	for m in maps:
		var b := Button.new()
		b.text = m["label"]
		b.custom_minimum_size = Vector2(0, 46)
		b.disabled = not m["active"]
		b.pressed.connect(func():
			GameState.selected_chapter = m["id"]
			GameState.push_settings()
			_clear_modal()
			_refresh_ui()
		)
		vb.add_child(b)

	var close := Button.new()
	close.text = "CLOSE"
	close.pressed.connect(_clear_modal)
	vb.add_child(close)

func _open_settings_modal() -> void:
	var vb := _open_modal_card("SETTINGS")
	var info := Label.new()
	info.text = "Zero Login • Zero Ads • Offline Hotspot LAN\nHost: turn on Hotspot & tap HOST ROOM.\nFriends: connect to Host Wi-Fi & tap JOIN."
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(info)

	var close := Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(0, 44)
	close.pressed.connect(_clear_modal)
	vb.add_child(close)

func _draw_avatar(slot_idx: int, slot_x: float, slot_y: float, p_name: String, is_host: bool, occupied: bool) -> void:
	if not occupied:
		var plus := Label.new()
		plus.text = "+"
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plus.anchor_left = slot_x - 0.016
		plus.anchor_right = slot_x + 0.016
		plus.anchor_top = slot_y - 0.04
		plus.anchor_bottom = slot_y + 0.015
		plus.add_theme_color_override("font_color", Color(0.82, 0.85, 0.92, 0.72))
		var circle := Panel.new()
		circle.anchor_left = slot_x - 0.016
		circle.anchor_right = slot_x + 0.016
		circle.anchor_top = slot_y - 0.04
		circle.anchor_bottom = slot_y + 0.015
		circle.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.07, 0.10, 0.55), Color(0.58, 0.62, 0.72, 0.55), 24, 1))
		squad_layer.add_child(circle)
		squad_layer.add_child(plus)
		return

	var scale_h := 1.0 if is_host else 0.84
	var base_y := slot_y + (0.04 if is_host else 0.02)

	# Grounded contact shadow on the wooden porch deck
	var shadow := Panel.new()
	shadow.anchor_left = slot_x - 0.046 * scale_h
	shadow.anchor_right = slot_x + 0.046 * scale_h
	shadow.anchor_top = base_y - 0.015
	shadow.anchor_bottom = base_y + 0.014
	shadow.add_theme_stylebox_override("panel", _style_box(Color(0.0, 0.0, 0.0, 0.52), Color(0, 0, 0, 0), 20, 0))
	squad_layer.add_child(shadow)

	# Use transparent PNG cutout from assets/avatars/ if present
	if _avatar_textures.size() > 0:
		var sprite := TextureRect.new()
		sprite.texture = _avatar_textures[slot_idx % _avatar_textures.size()]
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.anchor_left = slot_x - 0.08 * scale_h
		sprite.anchor_right = slot_x + 0.08 * scale_h
		sprite.anchor_top = base_y - 0.44 * scale_h
		sprite.anchor_bottom = base_y
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		squad_layer.add_child(sprite)
	else:
		# Fallback clean silhouette until PNG cutouts are uploaded
		var w := 0.044 * scale_h
		var legs := Panel.new()
		legs.anchor_left = slot_x - w * 0.42
		legs.anchor_right = slot_x + w * 0.42
		legs.anchor_top = base_y - 0.12 * scale_h
		legs.anchor_bottom = base_y
		legs.add_theme_stylebox_override("panel", _style_box(Color(0.11, 0.13, 0.18), Color(0.05, 0.05, 0.07), 5, 1))
		squad_layer.add_child(legs)

		var torso := Panel.new()
		torso.anchor_left = slot_x - w * 0.55
		torso.anchor_right = slot_x + w * 0.55
		torso.anchor_top = base_y - 0.28 * scale_h
		torso.anchor_bottom = base_y - 0.11 * scale_h
		var shirt := Color(0.24, 0.29, 0.26) if is_host else Color(0.22, 0.24, 0.30)
		torso.add_theme_stylebox_override("panel", _style_box(shirt, Color(0.08, 0.08, 0.10), 8, 1))
		squad_layer.add_child(torso)

		var head := Panel.new()
		head.anchor_left = slot_x - w * 0.34
		head.anchor_right = slot_x + w * 0.34
		head.anchor_top = base_y - 0.37 * scale_h
		head.anchor_bottom = base_y - 0.275 * scale_h
		head.add_theme_stylebox_override("panel", _style_box(Color(0.84, 0.69, 0.58), Color(0.15, 0.12, 0.10), 16, 1))
		squad_layer.add_child(head)

	var tag := PanelContainer.new()
	tag.anchor_left = slot_x - 0.055
	tag.anchor_right = slot_x + 0.055
	tag.anchor_top = base_y + 0.012
	tag.anchor_bottom = base_y + 0.062
	var bcol := Color(0.88, 0.68, 0.28) if is_host else Color(0.45, 0.48, 0.56)
	tag.add_theme_stylebox_override("panel", _style_box(Color(0.07, 0.07, 0.10, 0.92), bcol, 6, 1))
	var lbl := Label.new()
	lbl.text = ("★ " + p_name) if is_host else p_name
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55) if is_host else Color(0.92, 0.92, 0.95))
	tag.add_child(lbl)
	squad_layer.add_child(tag)

func _refresh_ui() -> void:
	name_btn.text = GameState.player_name
	map_btn.text = "Selected:\nChapter %d (Grandpa's)" % GameState.selected_chapter
	diff_opt.selected = GameState.difficulty
	enemy_opt.selected = GameState.enemy_mode
	ip_lbl.text = GameState.get_local_ip()

	if GameState.is_hosting:
		host_btn.text = "CLOSE ROOM"
	elif GameState.is_connected_client:
		host_btn.text = "LEAVE ROOM"
	else:
		host_btn.text = "HOST ROOM"

	join_btn.text = "STOP SCAN" if GameState.auto_joining else "JOIN (AUTO)"

	# Refresh 9-slot staggered squad lineup on the porch deck
	for c in squad_layer.get_children():
		c.queue_free()

	var slot_coords := [
		Vector2(0.50, 0.72), # Host front-center
		Vector2(0.39, 0.66),
		Vector2(0.61, 0.66),
		Vector2(0.30, 0.60),
		Vector2(0.70, 0.60),
		Vector2(0.22, 0.65),
		Vector2(0.78, 0.65),
		Vector2(0.15, 0.58),
		Vector2(0.85, 0.58),
	]

	var roster: Array[Dictionary] = []
	if GameState.players.size() > 0:
		var ids := GameState.players.keys()
		ids.sort()
		for id in ids:
			roster.append({"name": GameState.players[id]["name"], "is_host": int(id) == 1})
	else:
		roster.append({"name": GameState.player_name, "is_host": true})

	count_lbl.text = " %d/%d " % [roster.size(), GameState.MAX_PLAYERS]
	for i in range(slot_coords.size()):
		var pt: Vector2 = slot_coords[i]
		if i < roster.size():
			_draw_avatar(i, pt.x, pt.y, roster[i]["name"], roster[i]["is_host"], true)
		else:
			_draw_avatar(i, pt.x, pt.y, "", false, false)
