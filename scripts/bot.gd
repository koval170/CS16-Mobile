extends CharacterBody3D

@export var team := "T"
@export var skill := 1.0
var health := 100
var armor := 0
var alive := true
var target: Variant
var think_timer := 0.0
var shoot_timer := 0.0
var destination := Vector3.ZERO
var move_speed := 3.5
var game: Variant
var weapon_damage := 12

func _ready() -> void:
	add_to_group("bots")
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.7
	collision.shape = shape
	collision.position.y = 0.85
	add_child(collision)
	var mesh := MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.34
	body.height = 1.7
	mesh.mesh = body
	mesh.position.y = 0.85
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.62, 0.30, 0.18) if team == "T" else Color(0.18, 0.36, 0.62)
	mesh.material_override = material
	add_child(mesh)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.44
	head.mesh = head_mesh
	head.position.y = 1.72
	head.material_override = material
	add_child(head)
	destination = global_position

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if game and game.phase != "round":
		velocity = Vector3.ZERO
		return
	think_timer -= delta
	shoot_timer -= delta
	if think_timer <= 0.0:
		think_timer = randf_range(0.35, 0.8) / maxf(skill, 0.5)
		_choose_target()
		_update_tactics()
	if target and is_instance_valid(target) and target.get("is_alive") != false:
		var distance := global_position.distance_to(target.global_position)
		if distance < 25.0 and shoot_timer <= 0.0 and _has_line_of_sight():
			var accuracy := clampf(skill * (1.0 - distance / 45.0), 0.12, 0.78)
			if randf() < accuracy:
				target.take_damage(randi_range(5, 11))
			shoot_timer = randf_range(0.45, 0.9) / maxf(skill, 0.55)
	var offset := destination - global_position
	offset.y = 0.0
	if offset.length() > 0.8:
		var direction := offset.normalized()
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
		look_at(Vector3(destination.x, global_position.y, destination.z), Vector3.UP)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	move_and_slide()

func _choose_target() -> void:
	target = null
	var candidates: Array[Node] = []
	var player: Variant = get_tree().get_first_node_in_group("players")
	if player and player.team != team and player.is_alive:
		candidates.append(player)
	for other in get_tree().get_nodes_in_group("bots"):
		if other == self or not other.alive or other.team == team:
			continue
		candidates.append(other)
	var best := INF
	for candidate in candidates:
		var distance := global_position.distance_to(candidate.global_position)
		if distance < best:
			best = distance
			target = candidate

func _update_tactics() -> void:
	if target and is_instance_valid(target):
		var distance := global_position.distance_to(target.global_position)
		if distance > 9.0:
			destination = target.global_position
		elif distance < 5.0:
			destination = global_position + (global_position - target.global_position).normalized() * 3.0
		else:
			destination = global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
	else:
		var points := [Vector3(-17, 0, -10), Vector3(-4, 0, -13), Vector3(7, 0, 0), Vector3(18, 0, 10), Vector3(0, 0, 13)]
		destination = points[randi() % points.size()]

func _has_line_of_sight() -> bool:
	if not target or not is_instance_valid(target):
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.3, target.global_position + Vector3.UP * 1.0)
	query.exclude = [self]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return result.is_empty() or result.collider == target

func take_damage(amount: int) -> void:
	if not alive:
		return
	var absorbed := mini(armor, int(amount * 0.35))
	armor -= absorbed
	health -= amount - absorbed
	if health <= 0:
		health = 0
		alive = false
		if game:
			game.bot_died(self)
		queue_free()

func reset_for_round() -> void:
	health = 100
	armor = 0
	alive = true
