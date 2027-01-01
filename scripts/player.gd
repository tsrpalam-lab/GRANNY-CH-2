extends CharacterBody3D

const WALK_SPEED := 4.8
const CROUCH_SPEED := 2.7
const CLIMB_SPEED := 3.6
const GRAVITY := 14.0
const LOOK_SENS := 0.0055

var peer_id: int = 1
var display_name: String = "Survivor"
var is_crouching: bool = false
var is_stunned: bool = false
var stun_timer: float = 0.0
var ammo: int = 2
var has_key: bool = false
var is_caught: bool = false
var is_escaped: bool = false
var near_ladder: bool = false
var pitch: float = 0.0

var _move_vec: Vector2 = Vector2.ZERO
var _climb_held: bool = false
var _move_touch_id: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _look_touch_id: int = -1
var _last_look_pos: Vector2 = Vector2.ZERO
var _sync_timer: float = 0.0

var _cam: Camera3D
var _col: CollisionShape3D
var _capsule: CapsuleShape3D
var _body_mesh: MeshInstance3D
var _name_label: Label3D
var _hud: CanvasLayer
var _status_label: Label
var _ammo_label: Label
var _stun_overlay: ColorRect
var _stun_text: Label
var _crouch_btn: Button

signal fired_shot(shooter_id: int, origin: Vector3, dir: Vector3)
signal interact_pressed(player_node: Node3D)

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4

	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.34
	_capsule.height = 1.65
	_col = CollisionShape3D.new()
	_col.shape = _capsule
	_col.position = Vector3(0, 0.85, 0)
	add_child(_col)

	_body_mesh = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.32
	mesh.height = 1.55
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.58, 0.88)
	mesh.material = mat
	_body_mesh.mesh = mesh
	_body_mesh.position = Vector3(0, 0.8, 0)
	add_child(_body_mesh)

	_name_label = Label3D.new()
	_name_label.text = display_name
	_name_label.position = Vector3(0, 2.05, 0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 28
	add_child(_name_label)

	_cam = Camera3D.new()
	_cam.position = Vector3(0, 1.48, 0)
	_cam.far = 90.0
	add_child(_cam)

	if is_multiplayer_authority():
		_cam.current = true
		_body_mesh.visible = false
		_name_label.visible = false
		_build_hud()
	else:
		_cam.current = false

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	add_child(_hud)

	# Crosshair
	var ch := Label.new()
	ch.text = "+"
	ch.add_theme_font_size_override("font_size", 28)
	ch.set_anchors_preset(Control.PRESET_CENTER)
	ch.position = Vector2(-9, -18)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(ch)

	# Status & Ammo
	_status_label = Label.new()
	_status_label.position = Vector2(20, 14)
	_status_label.add_theme_font_size_override("font_size", 20)
	_status_label.text = "Find the Master Key & reach the Front Door!"
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_status_label)

	_ammo_label = Label.new()
	_ammo_label.position = Vector2(20, 44)
	_ammo_label.add_theme_font_size_override("font_size", 20)
	_ammo_label.text = "Stun Ammo: %d | Mode: %s" % [ammo, GameState.difficulty.to_upper()]
	_ammo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_ammo_label)

	# Buttons (right side)
	_crouch_btn = _make_btn("CROUCH", Vector2(1070, 560), Vector2(180, 62))
	_crouch_btn.pressed.connect(_toggle_crouch)

	var fire_btn := _make_btn("FIRE", Vector2(1070, 480), Vector2(180, 62))
	fire_btn.pressed.connect(_on_fire_pressed)

	var use_btn := _make_btn("USE / KEY", Vector2(880, 560), Vector2(170, 62))
	use_btn.pressed.connect(func(): interact_pressed.emit(self))

	var up_btn := _make_btn("CLIMB UP", Vector2(880, 480), Vector2(170, 62))
	up_btn.button_down.connect(func(): _climb_held = true)
	up_btn.button_up.connect(func(): _climb_held = false)

	var leave_btn := _make_btn("EXIT", Vector2(1140, 16), Vector2(116, 48))
	leave_btn.pressed.connect(func():
		GameState.leave_game()
		get_tree().change_scene_to_file("res://scenes/lobby.tscn")
	)

	# Stun overlay
	_stun_overlay = ColorRect.new()
	_stun_overlay.color = Color(0.85, 0.12, 0.12, 0.35)
	_stun_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stun_overlay.visible = false
	_stun_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_stun_overlay)

	_stun_text = Label.new()
	_stun_text.set_anchors_preset(Control.PRESET_CENTER)
	_stun_text.position = Vector2(-190, -30)
	_stun_text.add_theme_font_size_override("font_size", 36)
	_stun_text.text = "STUNNED!"
	_stun_text.visible = false
	_stun_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_stun_text)

func _make_btn(title: String, pos: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.text = title
	b.position = pos
	b.size = sz
	_hud.add_child(b)
	return b

func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			if te.position.x < 540.0 and _move_touch_id == -1:
				_move_touch_id = te.index
				_move_origin = te.position
			elif te.position.x >= 540.0 and _look_touch_id == -1:
				_look_touch_id = te.index
				_last_look_pos = te.position
		else:
			if te.index == _move_touch_id:
				_move_touch_id = -1
				_move_vec = Vector2.ZERO
			elif te.index == _look_touch_id:
				_look_touch_id = -1
	elif event is InputEventScreenDrag:
		var td := event as InputEventScreenDrag
		if td.index == _move_touch_id:
			var diff := (td.position - _move_origin) / 85.0
			_move_vec = diff.limit_length(1.0)
		elif td.index == _look_touch_id and not is_stunned and not is_caught:
			var d := td.position - _last_look_pos
			_last_look_pos = td.position
			rotate_y(-d.x * LOOK_SENS)
			pitch = clamp(pitch - d.y * LOOK_SENS, -1.25, 1.25)
			_cam.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	if is_stunned:
		stun_timer -= delta
		if _stun_overlay:
			_stun_overlay.visible = true
			_stun_text.visible = true
			_stun_text.text = "STUNNED! %.1fs" % max(0.0, stun_timer)
		velocity = Vector3.ZERO
		move_and_slide()
		if stun_timer <= 0.0:
			is_stunned = false
			if _stun_overlay:
				_stun_overlay.visible = false
				_stun_text.visible = false
		_broadcast_state(delta)
		return

	if is_caught or is_escaped:
		velocity = Vector3.ZERO
		return

	# Keyboard fallback for laptop testing
	var input_dir := _move_vec
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): kb.y -= 1.0
	if Input.is_key_pressed(KEY_S): kb.y += 1.0
	if Input.is_key_pressed(KEY_A): kb.x -= 1.0
	if Input.is_key_pressed(KEY_D): kb.x += 1.0
	if kb.length() > 0.01:
		input_dir = kb.normalized()

	var spd := CROUCH_SPEED if is_crouching else WALK_SPEED
	var wish := (transform.basis * Vector3(input_dir.x, 0, input_dir.y))
	velocity.x = wish.x * spd
	velocity.z = wish.z * spd

	if near_ladder and (_climb_held or Input.is_key_pressed(KEY_SPACE)):
		velocity.y = CLIMB_SPEED
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	move_and_slide()
	_broadcast_state(delta)

func _broadcast_state(delta: float) -> void:
	_sync_timer -= delta
	if _sync_timer <= 0.0:
		_sync_timer = 0.06
		_sync_transform_rpc.rpc(global_position, rotation.y, is_crouching, is_stunned)

@rpc("any_peer", "unreliable")
func _sync_transform_rpc(pos: Vector3, yaw: float, crouching: bool, stunned: bool) -> void:
	if is_multiplayer_authority():
		return
	global_position = pos
	rotation.y = yaw
	is_crouching = crouching
	is_stunned = stunned
	_apply_crouch_visual()

func _toggle_crouch() -> void:
	if is_stunned or is_caught:
		return
	is_crouching = not is_crouching
	_apply_crouch_visual()
	if _crouch_btn:
		_crouch_btn.text = "STAND" if is_crouching else "CROUCH"

func _apply_crouch_visual() -> void:
	if is_crouching:
		_capsule.height = 0.85
		_col.position.y = 0.45
		_cam.position.y = 0.72
		_body_mesh.scale.y = 0.55
		_body_mesh.position.y = 0.42
	else:
		_capsule.height = 1.65
		_col.position.y = 0.85
		_cam.position.y = 1.48
		_body_mesh.scale.y = 1.0
		_body_mesh.position.y = 0.8

func _on_fire_pressed() -> void:
	if is_stunned or is_caught or is_escaped or ammo <= 0:
		return
	ammo -= 1
	update_hud()
	var origin := _cam.global_position
	var dir := -_cam.global_transform.basis.z.normalized()
	fired_shot.emit(peer_id, origin, dir)

func apply_stun(duration: float) -> void:
	is_stunned = true
	stun_timer = duration

func is_standing_exposed() -> bool:
	return (not is_crouching) and (not is_caught) and (not is_escaped)

func update_hud(extra_msg: String = "") -> void:
	if not is_multiplayer_authority() or _ammo_label == null:
		return
	var key_txt := " | KEY: YES" if has_key else ""
	_ammo_label.text = "Stun Ammo: %d | Mode: %s%s" % [ammo, GameState.difficulty.to_upper(), key_txt]
	if not extra_msg.is_empty() and _status_label != null:
		_status_label.text = extra_msg

func set_caught_state() -> void:
	is_caught = true
	update_hud("CAUGHT! Wait for match end or tap EXIT.")

func set_escaped_state() -> void:
	is_escaped = true
	update_hud("YOU ESCAPED THE HOUSE!")
