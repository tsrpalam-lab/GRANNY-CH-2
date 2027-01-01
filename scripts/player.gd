extends CharacterBody3D

# Granny-style movement: NO running/sprinting — brisk walk faster than Easy/Hard Granny & Grandpa
const WALK_SPEED := 5.0
const CRAWL_SPEED := 2.4
const LOOK_SENSITIVITY := 0.0055

const STAND_HEIGHT := 1.72
const CRAWL_HEIGHT := 0.90
const STAND_CAM_Y := 1.54
const CRAWL_CAM_Y := 0.72

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

# Player state
var is_crouching: bool = false
var stun_timer: float = 0.0
var is_escaped: bool = false
var holding_item: bool = false
var pitch: float = 0.0

# Animation state
var anim_time: float = 0.0
var action_anim: String = "" # "pickup", "throw", "escape"
var action_timer: float = 0.0

# Touch state
var move_touch_id: int = -1
var look_touch_id: int = -1
var move_origin: Vector2 = Vector2.ZERO
var move_vec: Vector2 = Vector2.ZERO

# Nodes
var col_shape: CollisionShape3D
var capsule: CapsuleShape3D
var head_pivot: Node3D
var cam: Camera3D
var body_root: Node3D
var torso: Node3D
var head_mesh: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var hand_item_mesh: MeshInstance3D

# HUD nodes (local player only)
var hud: CanvasLayer
var crawl_btn: Button
var pick_btn: Button
var throw_btn: Button
var stun_lbl: Label
var joy_knob: Panel

func _ready() -> void:
	add_to_group("players")
	_build_collision()
	_build_3d_character()
	_build_camera()
	if _is_local():
		cam.current = true
		body_root.visible = false # Hide own body in first-person
		_build_touch_hud()
	else:
		cam.current = false

func _is_local() -> bool:
	if not multiplayer.has_multiplayer_peer():
		return true
	return is_multiplayer_authority()

func _build_collision() -> void:
	col_shape = CollisionShape3D.new()
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = STAND_HEIGHT
	col_shape.shape = capsule
	col_shape.position = Vector3(0, STAND_HEIGHT * 0.5, 0)
	add_child(col_shape)

func _make_mat(color: Color, roughness: float = 0.78) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

func _add_part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _build_3d_character() -> void:
	body_root = Node3D.new()
	add_child(body_root)

	# Auto-load real 3D .glb survivor model later if dropped into assets/models/
	if ResourceLoader.exists("res://assets/models/survivor.glb"):
		var packed := load("res://assets/models/survivor.glb")
		if packed is PackedScene:
			var model: Node3D = packed.instantiate()
			body_root.add_child(model)
			return

	var skin_mat := _make_mat(Color(0.84, 0.67, 0.56), 0.72)
	var hair_mat := _make_mat(Color(0.14, 0.11, 0.09), 0.85)
	var jacket_mat := _make_mat(Color(0.24, 0.30, 0.23), 0.88)
	var shirt_mat := _make_mat(Color(0.18, 0.19, 0.21), 0.9)
	var pants_mat := _make_mat(Color(0.16, 0.20, 0.28), 0.88)
	var boot_mat := _make_mat(Color(0.11, 0.10, 0.09), 0.68)
	var pack_mat := _make_mat(Color(0.20, 0.17, 0.14), 0.9)

	# Torso pivot (chest/hips)
	torso = Node3D.new()
	torso.position = Vector3(0, 0.90, 0)
	body_root.add_child(torso)

	var chest_m := BoxMesh.new()
	chest_m.size = Vector3(0.42, 0.54, 0.24)
	_add_part(torso, chest_m, Vector3(0, 0.28, 0), jacket_mat)

	var inner_m := BoxMesh.new()
	inner_m.size = Vector3(0.16, 0.44, 0.25)
	_add_part(torso, inner_m, Vector3(0, 0.29, -0.01), shirt_mat)

	# Backpack on back
	var pack_m := BoxMesh.new()
	pack_m.size = Vector3(0.30, 0.38, 0.16)
	_add_part(torso, pack_m, Vector3(0, 0.29, 0.19), pack_mat)

	# Head pivot
	head_mesh = Node3D.new()
	head_mesh.position = Vector3(0, 0.58, 0)
	torso.add_child(head_mesh)

	var h_m := SphereMesh.new()
	h_m.radius = 0.16
	h_m.height = 0.34
	_add_part(head_mesh, h_m, Vector3(0, 0.16, 0), skin_mat)

	var hair_m := SphereMesh.new()
	hair_m.radius = 0.168
	hair_m.height = 0.22
	_add_part(head_mesh, hair_m, Vector3(0, 0.23, 0.02), hair_mat)

	# Arms (pivoted at shoulders)
	arm_l = Node3D.new()
	arm_l.position = Vector3(-0.28, 0.50, 0)
	torso.add_child(arm_l)
	arm_r = Node3D.new()
	arm_r.position = Vector3(0.28, 0.50, 0)
	torso.add_child(arm_r)

	var arm_m := CapsuleMesh.new()
	arm_m.radius = 0.068
	arm_m.height = 0.52
	var hand_m := SphereMesh.new()
	hand_m.radius = 0.062
	_add_part(arm_l, arm_m, Vector3(0, -0.24, 0), jacket_mat)
	_add_part(arm_l, hand_m, Vector3(0, -0.50, 0), skin_mat)
	_add_part(arm_r, arm_m, Vector3(0, -0.24, 0), jacket_mat)
	_add_part(arm_r, hand_m, Vector3(0, -0.50, 0), skin_mat)

	# Held item slot on right hand
	hand_item_mesh = _add_part(arm_r, BoxMesh.new(), Vector3(0, -0.54, -0.14), _make_mat(Color(0.92, 0.72, 0.22), 0.45))
	hand_item_mesh.scale = Vector3(0.18, 0.18, 0.28)
	hand_item_mesh.visible = false

	# Legs (pivoted at hips)
	leg_l = Node3D.new()
	leg_l.position = Vector3(-0.12, 0.88, 0)
	body_root.add_child(leg_l)
	leg_r = Node3D.new()
	leg_r.position = Vector3(0.12, 0.88, 0)
	body_root.add_child(leg_r)

	var leg_m := CapsuleMesh.new()
	leg_m.radius = 0.088
	leg_m.height = 0.72
	var boot_m := BoxMesh.new()
	boot_m.size = Vector3(0.15, 0.12, 0.25)
	_add_part(leg_l, leg_m, Vector3(0, -0.38, 0), pants_mat)
	_add_part(leg_l, boot_m, Vector3(0, -0.82, -0.04), boot_mat)
	_add_part(leg_r, leg_m, Vector3(0, -0.38, 0), pants_mat)
	_add_part(leg_r, boot_m, Vector3(0, -0.82, -0.04), boot_mat)

func _build_camera() -> void:
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, STAND_CAM_Y, 0)
	add_child(head_pivot)

	cam = Camera3D.new()
	cam.fov = 72.0
	cam.near = 0.08
	head_pivot.add_child(cam)

func _style_btn(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(28)
	return sb

func _build_touch_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)

	# Virtual joystick base (visual cue bottom-left)
	var joy_base := Panel.new()
	joy_base.anchor_left = 0.05
	joy_base.anchor_right = 0.17
	joy_base.anchor_top = 0.68
	joy_base.anchor_bottom = 0.90
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_theme_stylebox_override("panel", _style_btn(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.25)))
	hud.add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(46, 46)
	joy_knob.position = Vector2(42, 42)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.add_theme_stylebox_override("panel", _style_btn(Color(1, 1, 1, 0.28), Color(1, 1, 1, 0.5)))
	joy_base.add_child(joy_knob)

	# Action buttons bottom-right
	var btn_box := HBoxContainer.new()
	btn_box.anchor_left = 0.68
	btn_box.anchor_right = 0.97
	btn_box.anchor_top = 0.78
	btn_box.anchor_bottom = 0.92
	btn_box.alignment = BoxContainer.ALIGNMENT_END
	btn_box.add_theme_constant_override("separation", 10)
	hud.add_child(btn_box)

	crawl_btn = Button.new()
	crawl_btn.text = "CRAWL"
	crawl_btn.custom_minimum_size = Vector2(78, 56)
	crawl_btn.add_theme_stylebox_override("normal", _style_btn(Color(0.10, 0.12, 0.16, 0.78), Color(0.75, 0.75, 0.85)))
	crawl_btn.pressed.connect(func(): set_crouching(not is_crouching))
	btn_box.add_child(crawl_btn)

	pick_btn = Button.new()
	pick_btn.text = "PICK"
	pick_btn.custom_minimum_size = Vector2(78, 56)
	pick_btn.add_theme_stylebox_override("normal", _style_btn(Color(0.14, 0.26, 0.18, 0.80), Color(0.45, 0.85, 0.55)))
	pick_btn.pressed.connect(trigger_pickup)
	btn_box.add_child(pick_btn)

	throw_btn = Button.new()
	throw_btn.text = "THROW"
	throw_btn.custom_minimum_size = Vector2(78, 56)
	throw_btn.add_theme_stylebox_override("normal", _style_btn(Color(0.32, 0.16, 0.10, 0.80), Color(0.95, 0.65, 0.35)))
	throw_btn.pressed.connect(trigger_throw)
	btn_box.add_child(throw_btn)

	stun_lbl = Label.new()
	stun_lbl.anchor_left = 0.30
	stun_lbl.anchor_right = 0.70
	stun_lbl.anchor_top = 0.18
	stun_lbl.anchor_bottom = 0.28
	stun_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stun_lbl.add_theme_font_size_override("font_size", 24)
	stun_lbl.add_theme_color_override("font_color", Color(1.0, 0.32, 0.28))
	stun_lbl.visible = false
	hud.add_child(stun_lbl)

func _input(event: InputEvent) -> void:
	if not _is_local() or stun_timer > 0.0:
		return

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
			elif event.index == look_touch_id:
				look_touch_id = -1

	elif event is InputEventScreenDrag:
		if event.index == move_touch_id:
			var delta := (event.position - move_origin) / 60.0
			if delta.length() > 1.0:
				delta = delta.normalized()
			move_vec = delta
		elif event.index == look_touch_id:
			rotate_y(-event.relative.x * LOOK_SENSITIVITY)
			pitch = clamp(pitch - event.relative.y * LOOK_SENSITIVITY, -1.25, 1.25)
			head_pivot.rotation.x = pitch

func set_crouching(crouch: bool) -> void:
	is_crouching = crouch
	if crawl_btn != null:
		crawl_btn.text = "STAND" if is_crouching else "CRAWL"

func trigger_pickup() -> void:
	if stun_timer > 0.0:
		return
	holding_item = true
	hand_item_mesh.visible = true
	_play_action("pickup", 0.42)
	if multiplayer.has_multiplayer_peer():
		_rpc_play_action.rpc("pickup")

func trigger_throw() -> void:
	if stun_timer > 0.0 or not holding_item:
		return
	holding_item = false
	hand_item_mesh.visible = false
	_play_action("throw", 0.38)
	if multiplayer.has_multiplayer_peer():
		_rpc_play_action.rpc("throw")

func trigger_escape() -> void:
	is_escaped = true
	_play_action("escape", 2.5)
	if multiplayer.has_multiplayer_peer():
		_rpc_play_action.rpc("escape")

func _play_action(name: String, dur: float) -> void:
	action_anim = name
	action_timer = dur

@rpc("any_peer", "reliable")
func _rpc_play_action(name: String) -> void:
	_play_action(name, 0.42 if name != "escape" else 2.5)

@rpc("any_peer", "reliable")
func apply_stun(duration: float = 5.0) -> void:
	stun_timer = max(stun_timer, duration)
	# Hard Mode Chaos: notify server to alert enemies ONLY if standing!
	if _is_local() and get_parent() != null and get_parent().has_method("notify_stun_alert"):
		get_parent().notify_stun_alert.rpc_id(1, global_position, is_crouching)

func take_hit(from_enemy: String) -> void:
	if _is_local() and stun_lbl != null:
		stun_lbl.text = "CAUGHT BY %s!" % from_enemy.to_upper()
		stun_lbl.visible = true

func _physics_process(delta: float) -> void:
	if action_timer > 0.0:
		action_timer -= delta
		if action_timer <= 0.0:
			action_anim = ""

	# Smoothly blend collider & camera height for crouch/crawl
	var target_h := CRAWL_HEIGHT if is_crouching else STAND_HEIGHT
	var target_cam_y := CRAWL_CAM_Y if is_crouching else STAND_CAM_Y
	capsule.height = lerp(capsule.height, target_h, delta * 10.0)
	col_shape.position.y = capsule.height * 0.5
	head_pivot.position.y = lerp(head_pivot.position.y, target_cam_y, delta * 10.0)

	if _is_local():
		if stun_timer > 0.0:
			stun_timer -= delta
			velocity.x = 0.0
			velocity.z = 0.0
			if stun_lbl != null:
				stun_lbl.visible = true
				stun_lbl.text = "STUNNED %.1fs" % stun_timer
		else:
			if stun_lbl != null and stun_lbl.text.begins_with("STUNNED"):
				stun_lbl.visible = false

			# Read virtual joystick + desktop keyboard fallback
			var inp := move_vec
			if inp.length() < 0.05:
				var kb_x := Input.get_axis("ui_left", "ui_right")
				var kb_y := Input.get_axis("ui_up", "ui_down")
				inp = Vector2(kb_x, kb_y)

			var spd := CRAWL_SPEED if is_crouching else WALK_SPEED
			var forward := -transform.basis.z
			var right := transform.basis.x
			var dir := (right * inp.x - forward * inp.y)
			if dir.length() > 1.0:
				dir = dir.normalized()
			velocity.x = dir.x * spd
			velocity.z = dir.z * spd

		if not is_on_floor():
			velocity.y -= gravity * delta
		else:
			velocity.y = 0.0

		move_and_slide()

		# Subtle first-person walk/crawl head-bob
		var hspeed := Vector2(velocity.x, velocity.z).length()
		if hspeed > 0.2:
			var bob_freq := 6.5 if is_crouching else 10.5
			var bob_amp := 0.032 if is_crouching else 0.048
			head_pivot.position.y += sin(anim_time * bob_freq) * bob_amp

		if multiplayer.has_multiplayer_peer():
			_sync_transform.rpc(global_position, rotation.y, is_crouching, velocity.length(), stun_timer > 0.0)

	_update_procedural_anim(delta, Vector2(velocity.x, velocity.z).length())

@rpc("any_peer", "unreliable_ordered")
func _sync_transform(pos: Vector3, yaw: float, crouch: bool, spd: float, stunned: bool) -> void:
	if _is_local():
		return
	global_position = global_position.lerp(pos, 0.45)
	rotation.y = lerp_angle(rotation.y, yaw, 0.45)
	is_crouching = crouch
	velocity = Vector3(spd, 0, 0)
	stun_timer = 0.2 if stunned else 0.0

func _update_procedural_anim(delta: float, hspeed: float) -> void:
	anim_time += delta
	if torso == null:
		return

	# Stunned shiver animation (Hard Mode Chaos 5s stun)
	if stun_timer > 0.0:
		torso.position.y = lerp(torso.position.y, 0.86, delta * 8.0)
		torso.rotation_degrees = Vector3(14, sin(anim_time * 38.0) * 6.0, sin(anim_time * 42.0) * 4.0)
		arm_l.rotation_degrees = Vector3(-55, 0, -20)
		arm_r.rotation_degrees = Vector3(-55, 0, 20)
		leg_l.rotation_degrees = Vector3(0, 0, 0)
		leg_r.rotation_degrees = Vector3(0, 0, 0)
		return

	# Action overrides: pickup, throw, escape
	if action_anim == "pickup":
		torso.rotation_degrees.x = lerp(torso.rotation_degrees.x, -26.0, delta * 14.0)
		arm_r.rotation_degrees = Vector3(-85, 0, 0)
		return
	elif action_anim == "throw":
		var t := clamp(action_timer / 0.38, 0.0, 1.0)
		arm_r.rotation_degrees = Vector3(lerp(-125.0, 35.0, 1.0 - t), 0, 0)
		torso.rotation_degrees.x = lerp(torso.rotation_degrees.x, -10.0, delta * 12.0)
		return
	elif action_anim == "escape":
		arm_l.rotation_degrees = Vector3(-165, 0, -18)
		arm_r.rotation_degrees = Vector3(-165, 0, 18)
		torso.position.y = 0.90 + abs(sin(anim_time * 9.0)) * 0.08
		return

	# Base locomotion: Crouch/Crawl vs Fast Walk vs Idle Breathing
	if is_crouching:
		torso.position.y = lerp(torso.position.y, 0.52, delta * 10.0)
		torso.rotation_degrees.x = lerp(torso.rotation_degrees.x, -24.0, delta * 10.0)
		var swing := sin(anim_time * 6.8) * (24.0 if hspeed > 0.2 else 0.0)
		leg_l.rotation_degrees.x = -38.0 + swing
		leg_r.rotation_degrees.x = -38.0 - swing
		arm_l.rotation_degrees.x = -26.0 - swing * 0.7
		arm_r.rotation_degrees.x = -26.0 + swing * 0.7
	elif hspeed > 0.2:
		# Brisk Granny-style walk cycle
		torso.position.y = lerp(torso.position.y, 0.90 + abs(sin(anim_time * 10.5)) * 0.035, delta * 12.0)
		torso.rotation_degrees.x = lerp(torso.rotation_degrees.x, -6.0, delta * 10.0)
		var swing := sin(anim_time * 10.5) * 32.0
		leg_l.rotation_degrees.x = swing
		leg_r.rotation_degrees.x = -swing
		arm_l.rotation_degrees.x = -swing * 0.78
		arm_r.rotation_degrees.x = swing * 0.78
	else:
		# Idle breathing
		torso.position.y = lerp(torso.position.y, 0.90 + sin(anim_time * 2.2) * 0.014, delta * 6.0)
		torso.rotation_degrees.x = lerp(torso.rotation_degrees.x,
