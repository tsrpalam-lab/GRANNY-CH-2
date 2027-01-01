extends CharacterBody3D

@export var enemy_type: String = "granny" # "granny" or "grandpa"

var speed: float = 3.2
var detect_range: float = 12.0
var attack_range: float = 1.65
var attack_cooldown: float = 0.0
var stun_timer: float = 0.0

var is_crawling: bool = false
var is_climbing: bool = false
var alert_target_pos: Vector3 = Vector3.ZERO
var alert_timer: float = 0.0
var patrol_points: Array[Vector3] = []
var patrol_idx: int = 0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var col_shape: CollisionShape3D
var visual_root: Node3D
var capsule_shape: CapsuleShape3D

# Nightmare Security Room ladder coordinates (matches game_world.gd)
const LADDER_BOTTOM := Vector3(7.0, 0.0, -5.0)
const LADDER_TOP := Vector3(7.0, 3.6, -5.0)

func _ready() -> void:
	add_to_group("enemies")
	_build_body()
	_apply_difficulty()
	patrol_points = [
		Vector3(-6, 0, -6),
		Vector3(6, 0, -6),
		Vector3(6, 0, 6),
		Vector3(-6, 0, 6),
		Vector3(0, 0, 0),
	]

func _build_body() -> void:
	col_shape = CollisionShape3D.new()
	capsule_shape = CapsuleShape3D.new()
	capsule_shape.radius = 0.36
	capsule_shape.height = 1.7
	col_shape.shape = capsule_shape
	col_shape.position = Vector3(0, 0.85, 0)
	add_child(col_shape)

	visual_root = Node3D.new()
	add_child(visual_root)

	var body_mesh := MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.32
	bm.height = 1.15
	body_mesh.mesh = bm
	body_mesh.position = Vector3(0, 0.72, 0)
	var body_mat := StandardMaterial3D.new()
	if enemy_type == "granny":
		body_mat.albedo_color = Color(0.55, 0.50, 0.46)
	else:
		body_mat.albedo_color = Color(0.28, 0.36, 0.30)
	body_mesh.material_override = body_mat
	visual_root.add_child(body_mesh)

	var head_mesh := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.24
	head_mesh.mesh = hm
	head_mesh.position = Vector3(0, 1.52, 0)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.76, 0.68, 0.62)
	head_mesh.material_override = head_mat
	visual_root.add_child(head_mesh)

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 0.15, 0.15)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.1, 0.1)
	eye_mat.emission_energy_multiplier = 2.0
	for sx in [-0.09, 0.09]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.04
		eye.mesh = em
		eye.position = Vector3(sx, 1.55, -0.20)
		eye.material_override = eye_mat
		visual_root.add_child(eye)

func _get_difficulty() -> int:
	if has_node("/root/GameState"):
		var gs = get_node("/root/GameState")
		if "difficulty" in gs:
			return int(gs.difficulty)
	return 0

func _apply_difficulty() -> void:
	var diff := _get_difficulty()
	if diff == 0: # Easy
		speed = 3.0 if enemy_type == "granny" else 2.6
		detect_range = 10.5 if enemy_type == "granny" else 8.0
		_set_crawl_pose(false)
	elif diff == 1: # Hard (Chaos)
		speed = 4.3 if enemy_type == "granny" else 3.9
		detect_range = 15.0 if enemy_type == "granny" else 12.5
		_set_crawl_pose(false)
	else: # Nightmare (Possessed)
		if enemy_type == "granny":
			speed = 6.0
			detect_range = 24.0
			_set_crawl_pose(true)
		else:
			speed = 5.4
			detect_range = 22.0
			_set_crawl_pose(false)

func _set_crawl_pose(crawl: bool) -> void:
	is_crawling = crawl
	if crawl:
		# Lowered hitbox so Nightmare Granny fits through the 1.05m crawl gap
		capsule_shape.height = 0.72
		col_shape.position = Vector3(0, 0.36, 0)
		visual_root.position = Vector3(0, 0.45, 0)
		visual_root.rotation_degrees = Vector3(85, 0, 180) # Upside-down crawl
	else:
		capsule_shape.height = 1.7
		col_shape.position = Vector3(0, 0.85, 0)
		visual_root.position = Vector3.ZERO
		visual_root.rotation_degrees = Vector3.ZERO

func alert_to_position(pos: Vector3, victim_is_crouching: bool = false) -> void:
	# Hard Mode Chaos anti-bait rule: ignore stunned teammates who are crouched/hiding
	if victim_is_crouching:
		return
	alert_target_pos = pos
	alert_timer = 6.0

func apply_stun(duration: float = 5.0) -> void:
	stun_timer = max(stun_timer, duration)

func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	if attack_cooldown > 0.0:
		attack_cooldown -= delta
	if stun_timer > 0.0:
		stun_timer -= delta
		velocity = Vector3.ZERO
		move_and_slide()
		return
	if alert_timer > 0.0:
		alert_timer -= delta

	var diff := _get_difficulty()
	var target_player := _find_nearest_player()
	var target_pos: Vector3

	if target_player != null:
		target_pos = target_player.global_position
	elif alert_timer > 0.0:
		target_pos = alert_target_pos
	else:
		target_pos = patrol_points[patrol_idx]
		if global_position.distance_to(target_pos) < 1.2:
			patrol_idx = (patrol_idx + 1) % patrol_points.size()

	var dist := global_position.distance_to(target_pos)

	# Nightmare Granny climbs Security Room ladder when player is upstairs
	if diff == 2 and enemy_type == "granny" and target_pos.y > 2.2 and global_position.y < 2.8:
		var flat_to_ladder := Vector2(LADDER_BOTTOM.x - global_position.x, LADDER_BOTTOM.z - global_position.z)
		if flat_to_ladder.length() < 1.4:
			is_climbing = true
			velocity = Vector3(0, speed * 0.65, 0)
			_set_crawl_pose(false)
			move_and_slide()
			return
		else:
			target_pos = LADDER_BOTTOM
	is_climbing = false

	# Nightmare Granny snaps upright to strike when in attack range
	if diff == 2 and enemy_type == "granny":
		if dist <= attack_range + 0.35:
			_set_crawl_pose(false)
		else:
			_set_crawl_pose(true)

	var dir := target_pos - global_position
	dir.y = 0.0
	if dir.length() > 0.15:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		look_at(global_position + dir, Vector3.UP)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	if target_player != null and dist <= attack_range and attack_cooldown <= 0.0:
		attack_cooldown = 1.6
		if target_player.has_method("take_hit"):
			target_player.take_hit(enemy_type)

func _find_nearest_player() -> Node3D:
	var best: Node3D = null
	var best_dist: float = detect_range
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D):
			continue
		var d := global_position.distance_to(p.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	return best
