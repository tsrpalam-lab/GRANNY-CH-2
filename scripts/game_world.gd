extends Node3D

# Granny-style movement (NO running/sprinting — brisk walk!)
const WALK_SPEED := 5.0
const CRAWL_SPEED := 2.4
const LOOK_SENS := 0.0055
const STAND_H := 1.72
const CRAWL_H := 0.90
const STAND_CAM_Y := 1.54
const CRAWL_CAM_Y := 0.72

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var player: CharacterBody3D
var player_col: CollisionShape3D
var player_cap: CapsuleShape3D
var head_pivot: Node3D
var cam: Camera3D

var is_crouching: bool = false
var pitch: float = 0.0
var bob_time: float = 0.0

var move_touch_id: int = -1
var look_touch_id: int = -1
var move_origin: Vector2 = Vector2.ZERO
var move_vec: Vector2 = Vector2.ZERO

var crouch_btn: Button
var room_lbl: Label
var joy_knob: Control

func _ready() -> void:
	_build_environment()
	_build_ch2_layout()
	_build_player()
	_build_granny_style_hud()

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.065)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.33, 0.42)
	env.ambient_light_energy = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.06, 0.09)
	env.fog_density = 0.015

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-45, -35, 0)
	moon.light_color = Color(0.72, 0.80, 0.98)
	moon.light_energy = 0.9
	add_child(moon)

func _add_box(pos: Vector3, size: Vector3, color: Color, lbl: String = "") -> StaticBody3D:
	var sb := StaticBody3D.new()
	if lbl != "":
		sb.name = lbl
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
	mat.roughness = 0.85
	mi.material_override = mat
	sb.add_child(mi)
	return sb

func _add_ramp(pos: Vector3, size: Vector3, rot_deg: Vector3, color: Color) -> void:
	var sb := _add_box(pos, size, color, "Ramp")
	sb.rotation_degrees = rot_deg

func _add_light(pos: Vector3, col: Color, energy: float = 2.0, rng: float = 12.0) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	add_child(l)

func _build_ch2_layout() -> void:
	var floor_c := Color(0.24, 0.19, 0.15)
	var wall_c := Color(0.30, 0.27, 0.25)
	var base_c := Color(0.18, 0.20, 0.23)
	var water_c := Color(0.08, 0.20, 0.28)
	var roof_c := Color(0.20, 0.22, 0.24)
	var stair_c := Color(0.36, 0.26, 0.18)

	# ==========================================
	# GROUND FLOOR (y = 0.0) — 26m x 22m
	# ==========================================
	# Main floor left + center + right (open hole at back-left for basement stairs)
	_add_box(Vector3(0, -0.2, 0), Vector3(26, 0.4, 22), floor_c, "GroundFloor")
	# Outer walls
	_add_box(Vector3(0, 1.8, -11), Vector3(26, 3.6, 0.4), wall_c, "GF_North")
	_add_box(Vector3(0, 1.8, 11), Vector3(26, 3.6, 0.4), wall_c, "GF_South")
	_add_box(Vector3(-13, 1.8, 0), Vector3(0.4, 3.6, 22), wall_c, "GF_West")
	_add_box(Vector3(13, 1.8, 0), Vector3(0.4, 3.6, 22), wall_c, "GF_East")

	# Start Room (front-left, open doorway to Central Hall)
	_add_box(Vector3(-5, 1.8, 4.5), Vector3(0.35, 3.6, 5.5), wall_c)
	_add_box(Vector3(-5, 1.8, 9.8), Vector3(0.35, 3.6, 2.4), wall_c) # doorway gap z=7.2..8.6
	_add_box(Vector3(-9.5, 1.8, 2.0), Vector3(7.0, 3.6, 0.35), wall_c)
	_add_light(Vector3(-9, 2.9, 6.5), Color(1.0, 0.78, 0.45), 2.2, 10.0)

	# Central Hall divider walls (with wide open doorways)
	_add_box(Vector3(4.5, 1.8, 4.5), Vector3(0.35, 3.6, 5.5), wall_c)
	_add_box(Vector3(4.5, 1.8, 9.8), Vector3(0.35, 3.6, 2.4), wall_c)
	# Front Door Exit marker on South wall (center)
	_add_box(Vector3(0, 1.35, 10.72), Vector3(1.8, 2.7, 0.16), Color(0.45, 0.16, 0.12), "FrontDoorExit")
	_add_light(Vector3(0, 2.8, 8.5), Color(1.0, 0.65, 0.35), 2.0, 10.0)

	# Kitchen / Dining wall with 1.05m tight CRAWL GAP!
	_add_box(Vector3(-7.0, 1.8, -3.0), Vector3(6.0, 3.6, 0.35), wall_c)
	_add_box(Vector3(-2.6, 2.35, -3.0), Vector3(2.8, 2.5, 0.35), wall_c, "CrawlGapHeader") # 1.1m gap underneath!
	_add_box(Vector3(1.5, 1.8, -3.0), Vector3(5.4, 3.6, 0.35), wall_c)
	_add_light(Vector3(-6.5, 2.9, -7.0), Color(0.95, 0.88, 0.68), 1.8, 12.0)

	# Wide ramp UP from Ground Floor to Floor 2 (Living Room -> Upper Hall)
	_add_ramp(Vector3(9.5, 1.75, 2.5), Vector3(2.6, 0.3, 8.2), Vector3(25.5, 0, 0), stair_c)

	# ==========================================
	# FLOOR 2 — UPPER FLOOR (y = 3.6)
	# ==========================================
	_add_box(Vector3(-2.5, 3.55, -2.0), Vector3(21, 0.35, 18), floor_c, "UpperFloor")
	# Outer walls Floor 2
	_add_box(Vector3(0, 5.4, -11), Vector3(26, 3.6, 0.4), wall_c)
	_add_box(Vector3(0, 5.4, 11), Vector3(26, 3.6, 0.4), wall_c)
	_add_box(Vector3(-13, 5.4, 0), Vector3(0.4, 3.6, 22), wall_c)
	_add_box(Vector3(13, 5.4, 0), Vector3(0.4, 3.6, 22), wall_c)
	# Security Room corner wall (back-right)
	_add_box(Vector3(5.5, 5.4, -6.5), Vector3(0.35, 3.6, 6.0), wall_c)
	_add_box(Vector3(9.8, 5.4, -3.5), Vector3(6.4, 3.6, 0.35), wall_c)
	_add_light(Vector3(9.5, 6.4, -7.2), Color(0.70, 0.88, 1.0), 2.2, 11.0)
	_add_light(Vector3(-4.0, 6.4, -2.0), Color(1.0, 0.82, 0.55), 1.8, 14.0)

	# Ramp UP from Floor 2 to ROOF / HELIPAD (y = 7.0)
	_add_ramp(Vector3(-9.5, 5.25, -4.5), Vector3(2.4, 0.3, 8.2), Vector3(-25.0, 0, 0), stair_c)

	# ==========================================
	# FLOOR 3 — ROOF / HELIPAD (y = 7.0)
	# ==========================================
	_add_box(Vector3(1.5, 7.0, 0.0), Vector3(23, 0.35, 22), roof_c, "RoofDeck")
	# Helipad H marker
	_add_box(Vector3(3.0, 7.20, -2.0), Vector3(0.45, 0.06, 4.2), Color(0.95, 0.80, 0.22))
	_add_box(Vector3(6.2, 7.20, -2.0), Vector3(0.45, 0.06, 4.2), Color(0.95, 0.80, 0.22))
	_add_box(Vector3(4.6, 7.20, -2.0), Vector3(3.2, 0.06, 0.45), Color(0.95, 0.80, 0.22))
	_add_light(Vector3(4.6, 9.2, -2.0), Color(0.75, 0.86, 1.0), 1.6, 18.0)

	# ==========================================
	# BASEMENT / SEWER BOAT DOCK (outside North door via ramp)
	# ==========================================
	_add_box(Vector3(0, -3.4, -20.0), Vector3(20, 0.4, 16), base_c, "BasementFloor")
	_add_box(Vector3(0, -3.55, -24.0), Vector3(16, 0.25, 7.5), water_c, "SewerWater")
	_add_ramp(Vector3(0.0, -1.7, -14.2), Vector3(2.8, 0.3, 8.0), Vector3(-25.0, 0, 0), stair_c)
	_add_light(Vector3(0, -0.8, -21.0), Color(0.55, 0.85, 0.78), 2.0, 15.0)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "LocalPlayer"
	player.position = Vector3(-9.0, 0.2, 6.5) # Start Room!
	add_child(player)

	player_col = CollisionShape3D.new()
	player_cap = CapsuleShape3D.new()
	player_cap.radius = 0.32
	player_cap.height = STAND_H
	player_col.shape = player_cap
	player_col.position = Vector3(0, STAND_H * 0.5, 0)
	player.add_child(player_col)

	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, STAND_CAM_Y, 0)
	player.add_child(head_pivot)

	cam = Camera3D.new()
	cam.fov = 74.0
	cam.near = 0.08
	head_pivot.add_child(cam)
	cam.make_current()

	var flash := SpotLight3D.new()
	flash.light_color = Color(1.0, 0.94, 0.82)
	flash.light_energy = 2.8
	flash.spot_range = 20.0
	flash.spot_angle = 46.0
	cam.add_child(flash)

func _circle_style(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(64)
	return sb

func _build_granny_style_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	# Back button + live floor indicator top-left
	var back := Button.new()
	back.text = "← LOBBY"
	back.position = Vector2(18, 16)
	back.custom_minimum_size = Vector2(105, 42)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/lobby.tscn"))
	canvas.add_child(back)

	room_lbl = Label.new()
	room_lbl.position = Vector2(138, 25)
	room_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48))
	room_lbl.text = "FLOOR 1"
	canvas.add_child(room_lbl)

	# Granny-style white Crouch / Stand toggle (top-left below LOBBY)
	crouch_btn = Button.new()
	crouch_btn.text = "CRAWL"
	crouch_btn.position = Vector2(22, 82)
	crouch_btn.custom_minimum_size = Vector2(82, 52)
	crouch_btn.add_theme_stylebox_override("normal", _circle_style(Color(0.08, 0.08, 0.10, 0.55), Color(1, 1, 1, 0.90), 2))
	crouch_btn.pressed.connect(func():
		is_crouching = not is_crouching
		crouch_btn.text = "STAND" if is_crouching else "CRAWL"
	)
	canvas.add_child(crouch_btn)

	# Center Granny crosshair ring + dot
	var ring := Panel.new()
	ring.anchor_left = 0.5
	ring.anchor_right = 0.5
	ring.anchor_top = 0.5
	ring.anchor_bottom = 0.5
	ring.offset_left = -12
	ring.offset_right = 12
	ring.offset_top = -12
	ring.offset_bottom = 12
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override("panel", _circle_style(Color(0, 0, 0, 0), Color(1, 1, 1, 0.85), 2))
	canvas.add_child(ring)

	# Bottom-left white circle joystick (matches Granny mobile UI)
	var joy_ring := Panel.new()
	joy_ring.anchor_left = 0.05
	joy_ring.anchor_top = 0.64
	joy_ring.offset_right = 112
	joy_ring.offset_bottom = 112
	joy_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_ring.add_theme_stylebox_override("panel", _circle_style(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.88), 3))
	canvas.add_child(joy_ring)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(46, 46)
	joy_knob.position = Vector2(33, 33)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.add_theme_stylebox_override("panel", _circle_style(Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.90), 2))
	joy_ring.add_child(joy_knob)

	# Right-side Granny Hand / Use button
	var use_btn := Button.new()
	use_btn.text = "USE"
	use_btn.anchor_left = 0.86
	use_btn.anchor_top = 0.58
	use_btn.offset_right = 76
	use_btn.offset_bottom = 76
	use_btn.add_theme_stylebox_override("normal", _circle_style(Color(0.08, 0.08, 0.10, 0.50), Color(1, 1, 1, 0.92), 2))
	canvas.add_child(use_btn)

func _input(event: InputEvent) -> void:
	var half_x := get_viewport().get_visible_rect().size.x * 0.45
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < half_x and move_touch_id == -1:
				move_touch_id = event.index
				move_origin = event.position
			elif event.position.x >= half_x and look_touch_id == -1:
				look_touch_id = event.index
		else:
			if event.index == move_touch_id:
				move_touch_id = -1
				move_vec = Vector2.ZERO
				if joy_knob != null:
					joy_knob.position = Vector2(33, 33)
			elif event.index == look_touch_id:
				look_touch_id = -1
	elif event is InputEventScreenDrag:
		if event.index == move_touch_id:
			var d := (event.position - move_origin) / 56.0
			if d.length() > 1.0:
				d = d.normalized()
			move_vec = d
			if joy_knob != null:
				joy_knob.position = Vector2(33, 33) + d * 28.0
		elif event.index == look_touch_id:
			player.rotate_y(-event.relative.x * LOOK_SENS)
			pitch = clamp(pitch - event.relative.y * LOOK_SENS, -1.25, 1.25)
			head_pivot.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if player == null:
		return

	var th := CRAWL_H if is_crouching else STAND_H
	var tc := CRAWL_CAM_Y if is_crouching else STAND_CAM_Y
	player_cap.height = lerp(player_cap.height, th, delta * 10.0)
	player_col.position.y = player_cap.height * 0.5
	head_pivot.position.y = lerp(head_pivot.position.y, tc, delta * 10.0)

	var inp := move_vec
	if inp.length() < 0.05:
		inp = Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))

	var spd := CRAWL_SPEED if is_crouching else WALK_SPEED
	var fwd := -player.transform.basis.z
	var right := player.transform.basis.x
	var dir := right * inp.x - fwd * inp.y
	if dir.length() > 1.0:
		dir = dir.normalized()

	player.velocity.x = dir.x * spd
	player.velocity.z = dir.z * spd
	if not player.is_on_floor():
		player.velocity.y -= gravity * delta
	else:
		player.velocity.y = 0.0
	player.move_and_slide()

	var hs := Vector2(player.velocity.x, player.velocity.z).length()
	if hs > 0.2:
		bob_time += delta * (6.5 if is_crouching else 10.5)
		head_pivot.position.y += sin(bob_time) * (0.025 if is_crouching else 0.04)

	if room_lbl != null:
		if player.global_position.y < -1.2:
			room_lbl.text = "BASEMENT / BOAT DOCK"
		elif player.global_position.y < 2.2:
			room_lbl.text = "FLOOR 1"
		elif player.global_position.y < 5.6:
			room_lbl.text = "FLOOR 2 (SECURITY ROOM)"
		else:
			room_lbl.text = "ROOF / HELIPAD"
