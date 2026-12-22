extends CanvasLayer

var game: Variant
var root: Control
var info: Label
var message: Label
var overlay: PanelContainer
var overlay_box: VBoxContainer
var overlay_scroll: ScrollContainer
var controls: Dictionary = {}
var settings_sensitivity := 0.0025
var settings_quality := 1
var settings_skill := 1.0
var look_touch_id := -1
var look_last := Vector2.ZERO
var fire_held := false

func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)
	info = Label.new()
	info.position = Vector2(18, 12)
	info.add_theme_font_size_override("font_size", 20)
	info.add_theme_color_override("font_color", Color.WHITE)
	info.add_theme_color_override("font_shadow_color", Color.BLACK)
	info.add_theme_constant_override("shadow_offset_x", 2)
	info.add_theme_constant_override("shadow_offset_y", 2)
	root.add_child(info)
	message = Label.new()
	message.anchor_left = 0.5
	message.anchor_right = 0.5
	message.position = Vector2(-250, 68)
	message.size = Vector2(500, 48)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 26)
	message.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	root.add_child(message)
	_make_control("ВПЕРЁД", Vector2(112, -202), Vector2(104, 58), "forward", false)
	_make_control("НАЗАД", Vector2(112, -72), Vector2(104, 58), "back", false)
	_make_control("◀", Vector2(8, -137), Vector2(92, 58), "left", false)
	_make_control("▶", Vector2(228, -137), Vector2(92, 58), "right", false)
	_make_control("ПРЫЖОК", Vector2(-132, -215), Vector2(120, 56), "jump", true)
	_make_control("ПРИСЕСТЬ", Vector2(-132, -151), Vector2(120, 56), "crouch", true)
	_make_control("ОГОНЬ", Vector2(-145, -84), Vector2(132, 70), "fire", true)
	_make_control("СМЕНА", Vector2(-280, -84), Vector2(120, 56), "weapon", true)
	_make_control("ПЕРЕЗАРЯДКА", Vector2(-280, -148), Vector2(120, 56), "reload", true)
	_make_overlay()
	get_viewport().size_changed.connect(_layout_ui)
	_layout_ui()
	set_controls_visible(false)
	refresh()

func _make_control(caption: String, pos: Vector2, dimensions: Vector2, action: String, right_side: bool) -> void:
	var button := Button.new()
	button.text = caption
	button.size = dimensions
	button.add_theme_font_size_override("font_size", 16)
	button.modulate = Color(1, 1, 1, 0.82)
	button.focus_mode = Control.FOCUS_NONE
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	if right_side:
		button.anchor_left = 1.0
		button.anchor_right = 1.0
	button.position = pos
	root.add_child(button)
	controls[action] = button
	button.button_down.connect(_control_down.bind(action))
	button.button_up.connect(_control_up.bind(action))

func _control_down(action: String) -> void:
	if not game.player or game.phase != "round":
		return
	var p = game.player
	match action:
		"forward": p.set_move(p.move_vector.x, -1.0)
		"back": p.set_move(p.move_vector.x, 1.0)
		"left": p.set_move(-1.0, p.move_vector.y)
		"right": p.set_move(1.0, p.move_vector.y)
		"jump":
			if p.is_on_floor(): p.velocity.y = p.jump_velocity
		"crouch": p.set_crouch(true)
		"fire":
			fire_held = true
			p.shoot()
		"weapon":
			var keys: Array = p.weapon_stats.keys()
			var index := keys.find(p.current_weapon)
			p.equip(str(keys[(index + 1) % keys.size()]))
		"reload": p.reload_weapon()

func _control_up(action: String) -> void:
	if not game.player:
		return
	var p = game.player
	if action == "fire":
		fire_held = false
	match action:
		"forward", "back": p.set_move(p.move_vector.x, 0.0)
		"left", "right": p.set_move(0.0, p.move_vector.y)
		"crouch": p.set_crouch(false)

func _make_overlay() -> void:
	overlay = PanelContainer.new()
	overlay.anchor_left = 0.5
	overlay.anchor_right = 0.5
	overlay.anchor_top = 0.5
	overlay.anchor_bottom = 0.5
	overlay.position = Vector2(-260, -250)
	overlay.size = Vector2(520, 500)
	overlay.custom_minimum_size = Vector2.ZERO
	overlay_scroll = ScrollContainer.new()
	overlay_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(overlay_scroll)
	overlay_box = VBoxContainer.new()
	overlay_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_box.add_theme_constant_override("separation", 7)
	overlay_scroll.add_child(overlay_box)
	root.add_child(overlay)
	overlay.visible = false

func _layout_ui() -> void:
	if not is_instance_valid(root):
		return
	var view_size := get_viewport().get_visible_rect().size
	var margin := 14.0
	# Keep the touch buttons attached to the screen corners on different phone sizes.
	var left_layout := {
		"forward": Vector2(112, -202), "back": Vector2(112, -72),
		"left": Vector2(8, -137), "right": Vector2(228, -137)
	}
	var right_layout := {
		"jump": Vector2(-132, -215), "crouch": Vector2(-132, -151),
		"fire": Vector2(-145, -84), "weapon": Vector2(-280, -84),
		"reload": Vector2(-280, -148)
	}
	for action in left_layout:
		if controls.has(action):
			controls[action].position = left_layout[action] + Vector2(margin, 0)
	for action in right_layout:
		if controls.has(action):
			controls[action].position = right_layout[action] - Vector2(margin, 0)
	if is_instance_valid(overlay):
		var panel_width := minf(520.0, maxf(280.0, view_size.x - 28.0))
		var panel_height := minf(500.0, maxf(240.0, view_size.y - 24.0))
		overlay.size = Vector2(panel_width, panel_height)
		overlay.position = Vector2(-panel_width * 0.5, -panel_height * 0.5)
		overlay.custom_minimum_size = Vector2.ZERO
	if is_instance_valid(info):
		info.position = Vector2(12, 10)
		info.add_theme_font_size_override("font_size", 16 if view_size.x < 900.0 else 20)

func _clear_overlay() -> void:
	for child in overlay_box.get_children():
		child.queue_free()

func _add_title(text_value: String) -> void:
	var label := Label.new()
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 27)
	overlay_box.add_child(label)

func _add_button(caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 42
	button.pressed.connect(callback)
	overlay_box.add_child(button)

func show_main_menu() -> void:
	set_controls_visible(false)
	overlay.visible = true
	_clear_overlay()
	_add_title("DUST FRONTLINE")
	var subtitle := Label.new()
	subtitle.text = "ТАКТИЧЕСКИЙ ШУТЕР • 5 НА 5"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_box.add_child(subtitle)
	_add_button("ИГРАТЬ ЗА СПЕЦНАЗ", func(): game.start_match("CT"))
	_add_button("ИГРАТЬ ЗА ТЕРРОРИСТОВ", func(): game.start_match("T"))
	_add_button("НАСТРОЙКИ", show_settings)
	_add_button("ВЫХОД", func(): get_tree().quit())

func show_buy_menu() -> void:
	set_controls_visible(false)
	overlay.visible = true
	_clear_overlay()
	_add_title("ЗАКУПКА ОРУЖИЯ")
	var money_label := Label.new()
	money_label.text = "ДЕНЬГИ: $%d  •  ВРЕМЯ: %d" % [game.money, int(game.buy_time)]
	money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_box.add_child(money_label)
	var weapons := ["Glock-18", "USP-S", "P250", "Desert Eagle", "MP5", "P90", "M3", "AK-47", "M4A1", "AUG", "AWP", "Scout"]
	for weapon in weapons:
		var cost := int(game.player.weapon_stats[weapon].cost)
		_add_button("%s   $%d" % [weapon, cost], game.buy_weapon.bind(weapon))
	_add_button("БРОНЯ + ШЛЕМ   $1000", game.buy_armor)
	_add_button("ГРАНАТА   $300", game.buy_grenade)
	_add_button("НАЧАТЬ РАУНД", game.begin_round)
	_add_button("НАСТРОЙКИ", show_settings)

func hide_buy_menu() -> void:
	overlay.visible = false
	set_controls_visible(true)

func show_settings() -> void:
	overlay.visible = true
	_clear_overlay()
	_add_title("НАСТРОЙКИ")
	var sens_label := Label.new()
	sens_label.text = "ЧУВСТВИТЕЛЬНОСТЬ ПОВОРОТА"
	overlay_box.add_child(sens_label)
	var sens := HSlider.new()
	sens.min_value = 0.001
	sens.max_value = 0.006
	sens.step = 0.0001
	sens.value = game.look_sensitivity
	overlay_box.add_child(sens)
	var quality_label := Label.new()
	quality_label.text = "ГРАФИКА: 0 — НИЗКАЯ, 1 — СРЕДНЯЯ, 2 — ВЫСОКАЯ"
	overlay_box.add_child(quality_label)
	var quality := OptionButton.new()
	quality.add_item("НИЗКАЯ", 0)
	quality.add_item("СРЕДНЯЯ", 1)
	quality.add_item("ВЫСОКАЯ", 2)
	quality.select(game.graphics_quality)
	overlay_box.add_child(quality)
	var bot_label := Label.new()
	bot_label.text = "СЛОЖНОСТЬ БОТОВ"
	overlay_box.add_child(bot_label)
	var skill := OptionButton.new()
	skill.add_item("НОРМАЛЬНАЯ", 0)
	skill.add_item("СЛОЖНАЯ", 1)
	skill.add_item("ОЧЕНЬ СЛОЖНАЯ", 2)
	skill.select(2 if game.bot_skill >= 1.2 else (1 if game.bot_skill >= 1.0 else 0))
	overlay_box.add_child(skill)
	_add_button("СОХРАНИТЬ", func():
		var skill_value := 0.75 if skill.selected == 0 else (1.0 if skill.selected == 1 else 1.25)
		game.apply_settings(sens.value, quality.selected, skill_value)
		set_message("НАСТРОЙКИ СОХРАНЕНЫ")
		if game.phase == "menu": show_main_menu()
		elif game.phase == "buy": show_buy_menu()
		else: hide_buy_menu()
	)
	_add_button("НАЗАД", func():
		if game.phase == "menu": show_main_menu()
		elif game.phase == "buy": show_buy_menu()
		else: hide_buy_menu()
	)

func show_round_result(text_value: String) -> void:
	set_message(text_value)

func set_message(text_value: String) -> void:
	message.text = text_value
	await get_tree().create_timer(2.5).timeout
	if is_instance_valid(message) and message.text == text_value:
		message.text = ""

func set_controls_visible(value: bool) -> void:
	for button in controls.values():
		button.visible = value
	info.visible = value

func _input(event: InputEvent) -> void:
	if game.phase != "round" or (is_instance_valid(overlay) and overlay.visible):
		return
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x > get_viewport().get_visible_rect().size.x * 0.42:
			look_touch_id = event.index
			look_last = event.position
		elif not event.pressed and event.index == look_touch_id:
			look_touch_id = -1
	elif event is InputEventScreenDrag and event.index == look_touch_id:
		var delta := event.position - look_last
		look_last = event.position
		game.player.rotate_camera(delta)

func _process(_delta: float) -> void:
	if fire_held and game and game.phase == "round" and game.player:
		game.player.shoot()

func refresh() -> void:
	if not game or not game.player or not info:
		return
	var p = game.player
	var phase_text := "ЗАКУПКА" if game.phase == "buy" else "БОЙ"
	info.text = "ЗДОРОВЬЕ %d   БРОНЯ %d   $%d\n%s  %d/%d   РАУНД %d   СЧЁТ %d:%d   %s %d" % [p.health, p.armor, game.money, p.current_weapon, p.ammo, p.reserve_ammo, game.round_number, game.score_ct, game.score_t, phase_text, int(game.buy_time if game.phase == "buy" else game.round_time)]
