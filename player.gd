extends CharacterBody3D

@export var walk_speed := 5.2
@export var jump_velocity := 5.0
var can_move := false
var team := "CT"
var health := 100
var armor := 0
var current_weapon := "USP"
var ammo := 12
var reserve_ammo := 48
var fire_cooldown := 0.0
var pitch := 0.0
var move_vector := Vector2.ZERO
var camera: Camera3D
var game: Variant
var is_alive := true
var is_crouching := false
var weapon_stats := {
	"Glock-18":{"damage":20,"rate":0.16,"mag":20,"reserve":120,"cost":400,"range":55.0},
	"USP-S":{"damage":24,"rate":0.20,"mag":12,"reserve":100,"cost":500,"range":65.0},
	"P250":{"damage":26,"rate":0.17,"mag":13,"reserve":52,"cost":300,"range":60.0},
	"Desert Eagle":{"damage": 53,"rate":0.42,"mag":7,"reserve":35,"cost":700,"range":80.0},
	"MP5":{"damage":22,"rate":0.075,"mag":30,"reserve":120,"cost":1500,"range":48.0},
	"P90":{"damage":19,"rate":0.065,"mag":50,"reserve":100,"cost":2350,"range":48.0},
	"M3":{"damage":12,"rate":0.85,"mag":8,"reserve":32,"cost":1700,"range":22.0},
	"AK-47":{"damage": 36,"rate":0.105,"mag":30,"reserve":90,"cost":2500,"range":85.0},
	"M4A1":{"damage": 32,"rate":0.095,"mag":30,"reserve":90,"cost":3100,"range":85.0},
	"AUG":{"damage": 33,"rate":0.105,"mag":30,"reserve":90,"cost":3500,"range":90.0},
	"AWP":{"damage":100,"rate":1.35,"mag":10,"reserve":30,"cost":4750,"range":140.0},
	"Scout":{"damage":75,"rate":1.0,"mag":10,"reserve":90,"cost":2750,"range":120.0}
}

func _ready() -> void:
	add_to_group("players")
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.75
	collision.shape = capsule
	collision.position.y = 0.88
	add_child(collision)
	camera = Camera3D.new()
	camera.position = Vector3(0, 1.52, 0)
	camera.current = true
	camera.fov = 78.0
	add_child(camera)
	floor_snap_length = 0.25

func _physics_process(delta: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if not is_alive:
		return
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	if can_move:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") + move_vector
		input = input.limit_length(1.0)
		var direction := (global_transform.basis * Vector3(input.x, 0, input.y)).normalized()
		var speed := walk_speed * (0.62 if is_crouching else 1.0)
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jump_velocity
	else:
		velocity.x = move_toward(velocity.x, 0.0, 22.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 22.0 * delta)
	move_and_slide()
	if Input.is_action_pressed("fire"):
		shoot()
	if Input.is_action_just_pressed("reload"):
		reload_weapon()
	if Input.is_action_just_pressed("crouch"):
		set_crouch(not is_crouching)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		rotate_camera(event.relative)

func rotate_camera(relative: Vector2) -> void:
	var sensitivity := 0.0025
	if game:
		sensitivity = game.look_sensitivity
	rotate_y(-relative.x * sensitivity)
	pitch = clampf(pitch - relative.y * sensitivity, -1.35, 1.35)
	camera.rotation.x = pitch

func shoot() -> void:
	if not is_alive or not can_move or fire_cooldown > 0.0:
		return
	if ammo <= 0:
		reload_weapon()
		return
	var stats: Dictionary = weapon_stats[current_weapon]
	fire_cooldown = float(stats.rate)
	ammo -= 1
	var spread := 0.012 if current_weapon in ["AWP", "Scout"] else 0.025
	var direction := -camera.global_transform.basis.z
	direction += camera.global_transform.basis.x * randf_range(-spread, spread)
	direction += camera.global_transform.basis.y * randf_range(-spread, spread)
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + direction.normalized() * float(stats.range))
	query.exclude = [self]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider.is_in_group("bots"):
		hit.collider.take_damage(int(stats.damage))

func reload_weapon() -> void:
	var capacity := int(weapon_stats[current_weapon].mag)
	var amount := mini(capacity - ammo, reserve_ammo)
	if amount > 0:
		ammo += amount
		reserve_ammo -= amount

func equip(id: String) -> void:
	if not weapon_stats.has(id):
		return
	current_weapon = id
	ammo = int(weapon_stats[id].mag)
	reserve_ammo = int(weapon_stats[id].reserve)

func set_move(x: float, y: float) -> void:
	move_vector = Vector2(x, y).limit_length(1.0)

func set_crouch(value: bool) -> void:
	is_crouching = value
	if camera:
		camera.position.y = 1.05 if value else 1.52

func take_damage(amount: int) -> void:
	if not is_alive:
		return
	var absorbed := mini(armor, int(amount * 0.45))
	armor -= absorbed
	health -= amount - absorbed
	if health <= 0:
		health = 0
		is_alive = false
		can_move = false
		if game:
			game.player_died()

func reset_for_round() -> void:
	health = 100
	armor = 0
	is_alive = true
	can_move = false
	move_vector = Vector2.ZERO
	set_crouch(false)
