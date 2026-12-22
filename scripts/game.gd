extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const BOT_SCRIPT = preload("res://scripts/bot.gd")
const HUD_SCRIPT = preload("res://scripts/hud.gd")

var player: Variant
var hud: Variant
var bots: Array = []
var team := "CT"
var phase := "menu"
var round_number := 1
var round_time := 115.0
var buy_time := 15.0
var money := 800
var score_ct := 0
var score_t := 0
var bomb_planted := false
var bomb_time := 40.0
var look_sensitivity := 0.0025
var graphics_quality := 1
var bot_skill := 1.0
var round_resolving := false
var sun_light: DirectionalLight3D

func _ready() -> void:
	add_to_group("game")
	load_settings()
	_build_arena()
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	player.game = self
	player.team = team
	player.equip("USP-S" if team == "CT" else "Glock-18")
	player.position = Vector3(-22, 0.1, 0)
	add_child(player)
	hud = CanvasLayer.new()
	hud.set_script(HUD_SCRIPT)
	hud.game = self
	add_child(hud)
	hud.show_main_menu()

func _process(delta: float) -> void:
	if phase == "buy":
		buy_time -= delta
		if buy_time <= 0.0:
			begin_round()
	elif phase == "round":
		round_time -= delta
		if bomb_planted:
			bomb_time -= delta
			if bomb_time <= 0.0:
				_end_round("T")
		elif round_time <= 0.0:
			_end_round("CT")
		_check_team_elimination()
	if hud:
		hud.refresh()

func start_match(selected_team: String) -> void:
	team = selected_team
	player.team = team
	player.equip("USP-S" if team == "CT" else "Glock-18")
	player.position = Vector3(-22, 0.1, 0) if team == "CT" else Vector3(22, 0.1, 0)
	_spawn_bots()
	phase = "buy"
	buy_time = 25.0
	player.reset_for_round()
	player.can_move = false
	hud.show_buy_menu()

func _spawn_bots() -> void:
	for bot in bots:
		if is_instance_valid(bot):
			bot.queue_free()
	bots.clear()
	# 4 teammates + 5 opponents = 5 vs 5 including the human player.
	for i in range(9):
		var bot: Variant = CharacterBody3D.new()
		bot.set_script(BOT_SCRIPT)
		var ally := i < 4
		bot.team = team if ally else ("T" if team == "CT" else "CT")
		bot.skill = bot_skill
		bot.game = self
		if bot.team == "CT":
			bot.position = Vector3(-18.0 + float(i % 4) * 2.0, 0.1, -7.0 + (float(i) / 4.0) * 4.0)
		else:
			bot.position = Vector3(18.0 - float(i % 4) * 2.0, 0.1, 7.0 - (float(i) / 4.0) * 4.0)
		add_child(bot)
		bots.append(bot)

func begin_round() -> void:
	if phase not in ["buy", "menu"]:
		return
	phase = "round"
	round_time = 115.0
	bomb_planted = false
	bomb_time = 40.0
	player.can_move = true
	hud.hide_buy_menu()

func buy_weapon(id: String) -> void:
	if phase != "buy" or not player.weapon_stats.has(id):
		return
	var cost := int(player.weapon_stats[id].cost)
	if money < cost:
		hud.set_message("НЕ ХВАТАЕТ ДЕНЕГ")
		return
	money -= cost
	player.equip(id)

func buy_armor() -> void:
	if phase == "buy" and money >= 1000:
		money -= 1000
		player.armor = 100

func buy_grenade() -> void:
	if phase == "buy" and money >= 300:
		money -= 300
		hud.set_message("ГРАНАТА ДОБАВЛЕНА")

func bot_died(_bot: Node) -> void:
	if phase == "round":
		_check_team_elimination()

func _check_team_elimination() -> void:
	if phase != "round" or round_resolving:
		return
	var ct_alive := 0
	var t_alive := 0
	if player.is_alive:
		if team == "CT": ct_alive += 1
		else: t_alive += 1
	for bot in bots:
		if is_instance_valid(bot) and bot.alive:
			if bot.team == "CT": ct_alive += 1
			else: t_alive += 1
	if ct_alive == 0:
		_end_round("T")
	elif t_alive == 0:
		_end_round("CT")

func player_died() -> void:
	_check_team_elimination()

func _end_round(winner: String) -> void:
	if phase != "round" or round_resolving:
		return
	round_resolving = true
	phase = "end"
	player.can_move = false
	if winner == "CT":
		score_ct += 1
	else:
		score_t += 1
	money += 3250
	hud.show_round_result("ПОБЕДА: " + ("СПЕЦНАЗ" if winner == "CT" else "ТЕРРОРИСТЫ"))
	await get_tree().create_timer(3.0).timeout
	round_number += 1
	round_resolving = false
	if is_instance_valid(player):
		player.reset_for_round()
		player.position = Vector3(-22, 0.1, 0) if team == "CT" else Vector3(22, 0.1, 0)
		for bot in bots:
			if is_instance_valid(bot):
				bot.queue_free()
		bots.clear()
		_spawn_bots()
		phase = "buy"
		buy_time = 25.0
		hud.show_buy_menu()

func apply_settings(sensitivity: float, quality: int, skill: float) -> void:
	look_sensitivity = sensitivity
	graphics_quality = quality
	bot_skill = skill
	if player:
		player.walk_speed = 5.2 if quality >= 1 else 4.8
	for bot in bots:
		if is_instance_valid(bot):
			bot.skill = skill
	if sun_light:
		sun_light.shadow_enabled = quality >= 2
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "sensitivity", sensitivity)
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("bots", "skill", skill)
	cfg.save("user://settings.cfg")

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		look_sensitivity = float(cfg.get_value("controls", "sensitivity", 0.0025))
		graphics_quality = int(cfg.get_value("graphics", "quality", 1))
		bot_skill = float(cfg.get_value("bots", "skill", 1.0))

func _build_arena() -> void:
	var sand := _material(Color(0.58, 0.48, 0.34))
	var plaster := _material(Color(0.72, 0.62, 0.47))
	var dark := _material(Color(0.36, 0.31, 0.25))
	var wood := _material(Color(0.35, 0.22, 0.12))
	var stone := _material(Color(0.49, 0.43, 0.34))
	_box("Ground", Vector3(0, -0.5, 0), Vector3(72, 1, 48), sand)
	# Original three-lane desert arena layout inspired by classic bomb-defusal maps.
	_box("NorthBoundary", Vector3(0, 3, -24), Vector3(72, 6, 1), plaster)
	_box("SouthBoundary", Vector3(0, 3, 24), Vector3(72, 6, 1), plaster)
	_box("WestBoundary", Vector3(-36, 3, 0), Vector3(1, 6, 48), plaster)
	_box("EastBoundary", Vector3(36, 3, 0), Vector3(1, 6, 48), plaster)
	# Mid lane, long corridor and lower tunnel-like route.
	_box("MidNorth", Vector3(-2, 2, -12), Vector3(27, 4, 1), plaster)
	_box("MidSouth", Vector3(5, 2, 12), Vector3(24, 4, 1), plaster)
	_box("LongOuter", Vector3(24, 2, -8), Vector3(1, 4, 19), plaster)
	_box("LongEnd", Vector3(29, 2, 2), Vector3(13, 4, 1), plaster)
	_box("TunnelOuter", Vector3(-25, 2, 8), Vector3(1, 4, 17), dark)
	_box("TunnelEnd", Vector3(-29, 2, -1), Vector3(13, 4, 1), dark)
	# Cover, site structures and recognizable desert architecture.
	_box("MidCrate1", Vector3(-4, 0.8, -4), Vector3(2.2, 1.6, 2.2), wood)
	_box("MidCrate2", Vector3(4, 0.8, 4), Vector3(2.2, 1.6, 2.2), wood)
	_box("LongCrate", Vector3(20, 0.8, -2), Vector3(2.5, 1.6, 2.5), wood)
	_box("TunnelCrate", Vector3(-20, 0.8, 5), Vector3(2.5, 1.6, 2.5), wood)
	_box("SiteAPlatform", Vector3(23, 0.25, 14), Vector3(12, 0.5, 8), stone)
	_box("SiteBBox", Vector3(-23, 0.25, -14), Vector3(10, 0.5, 8), stone)
	_box("PillarA", Vector3(18, 1.5, 15), Vector3(1.5, 3, 1.5), plaster)
	_box("PillarB", Vector3(28, 1.5, 15), Vector3(1.5, 3, 1.5), plaster)
	_box("ArchLeft", Vector3(-8, 2, 0), Vector3(1.2, 4, 8), plaster)
	_box("ArchRight", Vector3(0, 2, 0), Vector3(1.2, 4, 8), plaster)
	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = graphics_quality >= 2
	sun_light.rotation_degrees = Vector3(-48, -32, 0)
	sun_light.light_energy = 1.15
	add_child(sun_light)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.76, 0.72, 0.63)
	environment.ambient_light_energy = 0.65
	world.environment = environment
	add_child(world)

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material

func _box(label: String, position: Vector3, size: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = position
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh.mesh = box_mesh
	mesh.material_override = material
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	collision.shape = box_shape
	body.add_child(collision)
	add_child(body)
