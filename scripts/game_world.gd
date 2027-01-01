extends Node3D

# Granny-style movement (NO running/sprinting — brisk walk!)
const WALK_SPEED: float = 5.0
const CRAWL_SPEED: float = 2.4
const LOOK_SENS: float = 0.0055
const STAND_H: float = 1.72
const CRAWL_H: float = 0.90
const STAND_CAM_Y: float = 1.54
const CRAWL_CAM_Y: float = 0.72

var gravity: float = 9.8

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
	gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_build_environment()
	_build_ch2_real_layout()
	_build_player()
	_build_granny_hud()

func _build_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.025, 0.035, 0.055)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.35, 0.44)
	env.ambient_light_energy = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.06, 0.09)
	env.fog_density = 0.014

	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-45, -35, 0)
	moon.light_color = Color(0.74, 0.82, 0.98)
	moon.light_energy = 0.95
	add_child(moon)

func _add_box(pos: Vector3, size: Vector3, color: Color, lbl: String = "") -> StaticBody3D:
	var sb: StaticBody3D = StaticBody3D.new()
	if lbl != "":
		sb.name = lbl
	sb.position = pos
	add_child(sb)

	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = size
	col.shape = bs
	sb.add_child(col)

	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.86
	mi.material_override = mat
	sb.add_child(mi)
	return sb

func _add_ramp(pos: Vector3, size: Vector3, rot_deg: Vector3, color: Color) -> void:
	var sb: StaticBody3D = _add_box(pos, size, color, "StairRamp")
	sb.rotation_degrees = rot_deg

func _add_light(pos: Vector3, col: Color, energy: float = 2.2, rng: float = 13.0) -> void:
	var l: OmniLight3D = OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	add_child(l)

func _build_ch2_real_layout() -> void:
	var base_floor: Color = Color(0.20, 0.18, 0.16)
	var base_wall: Color = Color(0.26, 0.24, 0.22)
	var sewer_floor: Color = Color(0.18, 0.22, 0.20)
	var water_c: Color = Color(0.06, 0.19, 0.26)
	var wood_floor: Color = Color(0.28, 0.21, 0.15)
	var wall_c: Color = Color(0.32, 0.29, 0.26)
	var stair_c: Color = Color(0.42, 0.30, 0.20)
	var roof_c: Color = Color(0.22, 0.24, 0.26)

	# ==============================================================
	# -2nd FLOOR (y = -7.0): SEWER & BOAT DOCK
	# ==============================================================
	_add_box(Vector3(0, -7.2, -14.0), Vector3(18.0, 0.4, 14.0), sewer_floor, "SewerDock")
	_add_box(Vector3(0, -7.35, -18.5), Vector3(14.0, 0.25, 5.5), water_c, "SewerWater")
	# Sewer walls + Grate marker
	_add_box(Vector3(0, -5.3, -21.0), Vector3(18.0, 3.8, 0.4), sewer_floor)
	_add_box(Vector3(-9.0, -5.3, -14.0), Vector3(0.4, 3.8, 14.0), sewer_floor)
	_add_box(Vector3(9.0, -5.3, -14.0), Vector3(0.4, 3.8, 14.0), sewer_floor)
	_add_box(Vector3(-4.5, -6.4, -13.5), Vector3(2.2, 1.4, 1.2), Color(0.35, 0.28, 0.20), "BoatCrates")
	_add_box(Vector3(2.0, -6.8, -17.5), Vector3(1.6, 0.6, 3.2), Color(0.36, 0.24, 0.14), "EscapeBoat")
	_add_light(Vector3(0, -4.6, -15.0), Color(0.55, 0.88, 0.78), 2.3, 16.0)

	# Ramp: Sewer (-2nd) UP to Basement (-1st)
	_add_ramp(Vector3(6.2, -5.25, -8.5), Vector3(2.4, 0.3, 9.0), Vector3(-22.9, 0, 0), stair_c)

	# ==============================================================
	# -1st FLOOR (y = -3.5): BASEMENT (PLAYER SPAWNS HERE!)
	# ==============================================================
	# Main Basement Floor (22m x 18m)
	_add_box(Vector3(0, -3.7, 0), Vector3(22.0, 0.4, 18.0), base_floor, "BasementFloor")
	# Outer Basement walls
	_add_box(Vector3(-11.0, -1.75, 0), Vector3(0.4, 3.5, 18.0), base_wall)
	_add_box(Vector3(11.0, -1.75, 0), Vector3(0.4, 3.5, 18.0), base_wall)
	_add_box(Vector3(0, -1.75, 9.0), Vector3(22.0, 3.5, 0.4), base_wall)
	# North wall with wide doorway opening (x=4.5..8.0) toward Sewer stairs
	_add_box(Vector3(-3.2, -1.75, -9.0), Vector3(15.6, 3.5, 0.4), base_wall)
	_add_box(Vector3(9.5, -1.75, -9.0), Vector3(3.0, 3.5, 0.4), base_wall)

	# Starting Cell / Victim Bunker (back-left, open doorway straight into Basement)
	_add_box(Vector3(-4.5, -1.75, 5.2), Vector3(0.35, 3.5, 7.2), base_wall)
	_add_box(Vector3(-8.5, -1.75, 1.6), Vector3(5.0, 3.5, 0.35), base_wall)
	# Simple bed block inside Starting Cell
	_add_box(Vector3(-9.2, -3.15, 6.6), Vector3(1.4, 0.65, 2.2), Color(0.32, 0.22, 0.22), "SpawnBed")
	_add_light(Vector3(-7.6, -0.8, 5.2), Color(1.0, 0.78, 0.44), 2.2, 10.0)

	# Iconic Basement center wooden pillar + long side shelf (crawl underneath!)
	_add_box(Vector3(0.0, -1.75, 0.0), Vector3(0.65, 3.5, 0.65), Color(0.38, 0.28, 0.20), "BasementPillar")
	_add_box(Vector3(-2.6, -2.55, -2.6), Vector3(4.2, 0.16, 0.9), Color(0.34, 0.25, 0.18), "BasementShelf")

	# Execution / Torture Room alcove (left-north)
	_add_box(Vector3(-5.0, -1.75, -5.2), Vector3(0.35, 3.5, 5.4), base_wall)
	_add_light(Vector3(0.0, -0.6, 0.0), Color(0.95, 0.76, 0.48), 2.3, 14.0)

	# Ramp: Basement (-1st) UP to Ground Floor (1st) — right side front->back
	_add_ramp(Vector3(8.2, -1.75, 2.5), Vector3(2.4, 0.3, 9.0), Vector3(22.9, 0, 0), stair_c)

	# ==============================================================
	# 1st FLOOR (y = 0.0): GROUND FLOOR / LOBBY
	# ==============================================================
	# Main slab with opening over the basement ramp on far right (x=6.8..9.6)
	_add_box(Vector3(-2.2, -0.2, 0), Vector3(17.6, 0.4, 18.0), wood_floor, "GroundFloorMain")
	_add_box(Vector3(9.8, -0.2, 0), Vector3(2.4, 0.4, 18.0), wood_floor, "GroundFloorEast")
	_add_box(Vector3(8.2, -0.2, -5.5), Vector3(2.6, 0.4, 7.0), wood_floor, "GroundFloorLanding")
	# Outer walls
	_add_box(Vector3(0, 1.75, -9.0), Vector3(22.0, 3.5, 0.4), wall_c)
	_add_box(Vector3(0, 1.75, 9.0), Vector3(22.0, 3.5, 0.4), wall_c)
	_add_box(Vector3(-11.0, 1.75, 0), Vector3(0.4, 3.5, 18.0), wall_c)
	_add_box(Vector3(11.0, 1.75, 0), Vector3(0.4, 3.5, 18.0), wall_c)
	# Front Door Exit marker (south center)
	_add_box(Vector3(0.0, 1.25, 8.72), Vector3(1.8, 2.5, 0.16), Color(0.50, 0.16, 0.12), "FrontDoorExit")
	# Living / Piano Room + TV Room dividers
	_add_box(Vector3(-3.5, 1.75, 2.0), Vector3(0.35, 3.5, 7.5), wall_c)
	_add_box(Vector3(3.5, 1.75, -2.5), Vector3(0.35, 3.5, 7.5), wall_c)
	_add_box(Vector3(-7.8, 0.65, -2.0), Vector3(1.6, 1.3, 0.7), Color(0.22, 0.14, 0.10), "PianoBlock")
	_add_light(Vector3(-1.5, 2.8, 3.0), Color(1.0, 0.80, 0.50), 2.2, 15.0)

	# Ramp: Ground Floor (1st) UP to First Floor (2nd)
	_add_ramp(Vector3(-8.2, 1.75, 2.5), Vector3(2.4, 0.3, 9.0), Vector3(22.9, 0, 0), stair_c)

	# ==============================================================
	# 2nd FLOOR (y = 3.5): KITCHEN, BEDROOMS, SECURITY ROOM
	# ==============================================================
	_add_box(Vector3(2.2, 3.3, 0), Vector3(17.6, 0.4, 18.0), wood_floor, "SecondFloorMain")
	_add_box(Vector3(-8.2, 3.3, -5.5), Vector3(2.6, 0.4, 7.0), wood_floor, "SecondFloorLanding")
	# Outer walls
	_add_box(Vector3(0, 5.25, -9.0), Vector3(22.0, 3.5, 0.4), wall_c)
	_add_box(Vector3(0, 5.25, 9.0), Vector3(22.0, 3.5, 0.4), wall_c)
	_add_box(Vector3(-11.0, 5.25, 0), Vector3(0.4, 3.5, 18.0), wall_c)
	_add_box(Vector3(11.0, 5.25, 0), Vector3(0.4, 3.5, 18.0), wall_c)
	# Security Room corner (back-right) + monitor desk block
	_add_box(Vector3(4.8, 5.25, -4.8), Vector3(0.35, 3.5, 7.6), wall_c)
	_add_box(Vector3(8.5, 4.1, -7.8), Vector3(3.2, 0.9, 0.9), Color(0.20, 0.22, 0.24), "SecurityDesk")
	_add_light(Vector3(8.2, 6.1, -6.0), Color(0.68, 0.88, 1.0), 2.3, 12.0)
	_add_light(Vector3(0.0, 6.1, 2.0), Color(1.0, 0.82, 0.56), 2.0, 14.0)

	# Ramp: First Floor (2nd) UP to Attic / Helipad (3rd)
	_add_ramp(Vector3(8.2, 5.25, 2.5), Vector3(2.4, 0.3, 9.0), Vector3(22.9, 0, 0), stair_c)

	# ==============================================================
	# 3rd FLOOR (y = 7.0): ATTIC, JAIL & HELIPAD ROOF
	# ==============================================================
	_add_box(Vector3(-1.5, 6.8, 0), Vector3(19.0, 0.4, 18.0), roof_c, "RoofDeck")
	_add_box(Vector3(8.2, 6.8, -5.5), Vector3(2.6, 0.4, 7.0), roof_c, "RoofLanding")
	# Helipad H marker
	_add_box(Vector3(-5.0, 7.05, -2.0), Vector3(0.45, 0.06, 4.2), Color(0.95, 0.80, 0.22))
	_add_box(Vector3(-1.8, 7.05, -2.0), Vector3(0.45, 0.06, 4.2), Color(0.95, 0.80, 0.22))
	_add_box(Vector3(-3.4, 7.05, -2.0), Vector3(3.2, 0.06, 0.45), Color(0.95, 0.80, 0.22))
	_add_light(Vector3(-3.4, 9.2, -2.0), Color(0.75, 0.88, 1.0), 2.0, 20.0)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "LocalPlayer"
	# Spawn inside BASEMENT STARTING CELL (-1st floor), facing the open doorway & pillar!
	player.position = Vector3(-7.4, -3.2, 5.2)
	player.rotation_degrees = Vector3(0, -90, 0)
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

	var flash: SpotLight3D = SpotLight3D.new()
	flash.light_color = Color(1.0, 0.94, 0.82)
	flash.light_energy = 3.0
	flash.spot_range = 20.0
	flash.spot_angle = 48.0
	cam.add_child(flash)

func _circle_style(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(64)
	return sb

func _build_granny_hud() -> void:
	var canvas: CanvasLayer = CanvasLayer.new()
	add_child(canvas)

	var back: Button = Button.new()
	back.text = "← LOBBY"
	back.position = Vector2(18, 16)
	back.custom_minimum_size = Vector2(105, 42)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/lobby.tscn"))
	canvas.add_child(back)

	room_lbl = Label.new()
	room_lbl.position = Vector2(138, 25)
	room_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48))
	room_lbl.text = "BASEMENT (-1) • STARTING CELL"
	canvas.add_child(room_lbl)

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

	# Center Granny crosshair ring
	var ring: Panel = Panel.new()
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

	# Bottom-left white circle joystick
	var joy_ring: Panel = Panel.new()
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

	var use_btn: Button = Button.new()
	use_btn.text = "USE"
	use_btn.anchor_left = 0.86
	use_btn.anchor_top = 0.58
	use_btn.offset_right = 76
	use_btn.offset_bottom = 76
	use_btn.add_theme_stylebox_override("normal", _circle_style(Color(0.08, 0.08, 0.10, 0.50), Color(1, 1, 1, 0.92), 2))
	canvas.add_child(use_btn)

func _input(event: InputEvent) -> void:
	var half_x: float = get_viewport().get_visible_rect().size.x * 0.45
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if te.pressed:
			if te.position.x < half_x and move_touch_id == -1:
				move_touch_id = te.index
				move_origin = te.position
			elif te.position.x >= half_x and look_touch_id == -1:
				look_touch_id = te.index
		else:
			if te.index == move_touch_id:
				move_touch_id = -1
				move_vec = Vector2.ZERO
				if joy_knob != null:
					joy_knob.position = Vector2(33, 33)
			elif te.index == look_touch_id:
				look_touch_id = -1
	elif event is InputEventScreenDrag:
		var de: InputEventScreenDrag = event as InputEventScreenDrag
		if de.index == move_touch_id:
			var d: Vector2 = (de.position - move_origin) / 56.0
			if d.length() > 1.0:
				d = d.normalized()
			move_vec = d
			if joy_knob != null:
				joy_knob.position = Vector2(33, 33) + d * 28.0
		elif de.index == look_touch_id:
			player.rotate_y(-de.relative.x * LOOK_SENS)
			pitch = clamp(pitch - de.relative.y * LOOK_SENS, -1.25, 1.25)
			head_pivot.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if player == null:
		return

	var th: float = CRAWL_H if is_crouching else STAND_H
	var tc: float = CRAWL_CAM_Y if is_crouching else STAND_CAM_Y
	player_cap.height = lerp(player_cap.height, th, delta * 10.0)
	player_col.position.y = player_cap.height * 0.5
	head_pivot.position.y = lerp(head_pivot.position.y, tc, delta * 10.0)

	var inp: Vector2 = move_vec
	if inp.length() < 0.05:
		inp = Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))

	var spd: float = CRAWL_SPEED if is_crouching else WALK_SPEED
	var fwd: Vector3 = -player.transform.basis.z
	var right: Vector3 = player.transform.basis.x
	var dir: Vector3 = right * inp.x - fwd * inp.y
	if dir.length() > 1.0:
		dir = dir.normalized()

	player.velocity.x = dir.x * spd
	player.velocity.z = dir.z * spd
	if not player.is_on_floor():
		player.velocity.y -= gravity * delta
	else:
		player.velocity.y = 0.0
	player.move_and_slide()

	var hs: float = Vector2(player.velocity.x, player.velocity.z).length()
	if hs > 0.2:
		bob_time += delta * (6.5 if is_crouching else 10.5)
		head_pivot.position.y += sin(bob_time) * (0.025 if is_crouching else 0.04)

	if room_lbl != null:
		var y: float = player.global_position.y
		if y < -5.2:
			room_lbl.text = "SEWER / BOAT DOCK (-2)"
		elif y < -1.5:
			room_lbl.text = "BASEMENT (-1)"
		elif y < 1.9:
			room_lbl.text = "GROUND FLOOR (1)"
		elif y < 5.4:
			room_lbl.text = "FIRST FLOOR (2) • SECURITY"
		else:
			room_lbl.text = "ATTIC / HELIPAD (3)"
