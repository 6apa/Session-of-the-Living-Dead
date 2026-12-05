extends CharacterBody2D

@export var npc_name: String = "Продавщица Люда"
@export_multiline var dialogue_text: String = "Забегай в столовую, сынок! Свежие пирожки, обеды и энергетик — силы пригодятся против декана!"

var player_in_range: bool = false
var _prompt_label: Label
var _quest_marker: Label
var _idle_t: float = 0.0
var _base_sprite_y: float = 0.0
var _game_state: Node = null

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var interact_area: Area2D = get_node_or_null("InteractArea")

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	if sprite:
		_base_sprite_y = sprite.position.y
	_ensure_labels()
	if interact_area:
		interact_area.collision_layer = 128
		interact_area.collision_mask = 2
		interact_area.body_entered.connect(_on_body_entered)
		interact_area.body_exited.connect(_on_body_exited)
	_game_state = get_node_or_null("/root/GameState")
	_refresh_marker()

	if is_instance_valid(_game_state):
		if _game_state.has_signal("quests_changed") and not _game_state.quests_changed.is_connected(_refresh_marker):
			_game_state.quests_changed.connect(_refresh_marker)
		elif _game_state.has_signal("stats_changed") and not _game_state.stats_changed.is_connected(_refresh_marker):
			_game_state.stats_changed.connect(_refresh_marker)

func _exit_tree() -> void:
	if is_instance_valid(_game_state):
		if _game_state.has_signal("quests_changed") and _game_state.quests_changed.is_connected(_refresh_marker):
			_game_state.quests_changed.disconnect(_refresh_marker)
		if _game_state.has_signal("stats_changed") and _game_state.stats_changed.is_connected(_refresh_marker):
			_game_state.stats_changed.disconnect(_refresh_marker)

func _get_game_state() -> Node:
	if is_instance_valid(_game_state):
		return _game_state
	if not is_inside_tree():
		return null
	_game_state = get_node_or_null("/root/GameState")
	return _game_state

func _process(delta: float) -> void:
	_idle_t += delta
	if sprite:
		sprite.position.y = _base_sprite_y + sin(_idle_t * 2.4) * 1.2
	if _quest_marker:
		_quest_marker.position.y = -66.0 + sin(_idle_t * 3.8) * 2.5

func _ensure_labels() -> void:
	_prompt_label = get_node_or_null("PromptLabel") as Label
	if _prompt_label == null:
		_prompt_label = Label.new()
		_prompt_label.name = "PromptLabel"
		_prompt_label.position = Vector2(-135, -80)
		_prompt_label.size = Vector2(270, 26)
		_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_prompt_label.z_index = 25
		_prompt_label.text = "Нажмите E — Столовая (%s)" % npc_name
		_prompt_label.add_theme_font_size_override("font_size", 14)
		_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
		_prompt_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_prompt_label.add_theme_constant_override("outline_size", 4)
		_prompt_label.visible = false
		add_child(_prompt_label)

	_quest_marker = get_node_or_null("QuestMarker") as Label
	if _quest_marker == null:
		_quest_marker = Label.new()
		_quest_marker.name = "QuestMarker"
		_quest_marker.position = Vector2(-16, -66)
		_quest_marker.size = Vector2(32, 26)
		_quest_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_quest_marker.z_index = 24
		_quest_marker.add_theme_font_size_override("font_size", 22)
		_quest_marker.add_theme_color_override("font_outline_color", Color.BLACK)
		_quest_marker.add_theme_constant_override("outline_size", 4)
		add_child(_quest_marker)

func _refresh_marker() -> void:
	if not is_instance_valid(self) or is_queued_for_deletion() or not is_inside_tree():
		return
	if not is_instance_valid(_quest_marker):
		return
	var gs: Node = _get_game_state()
	if not is_instance_valid(gs):
		return
	if gs.get_quest_status("luda_delivery") == 11 and gs.has_quest_item("empty_thermos"):
		_quest_marker.visible = true
		_quest_marker.text = "?"
		_quest_marker.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))
	elif gs.get_quest_status("luda_delivery") == 0:
		_quest_marker.visible = true
		_quest_marker.text = "!"
		_quest_marker.add_theme_color_override("font_color", Color(1.0, 0.85, 0.15))
	else:
		_quest_marker.visible = false

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		if _prompt_label:
			_prompt_label.visible = true
		if sprite:
			sprite.modulate = Color(1.16, 1.14, 1.02, 1.0)
			if absf(body.global_position.x - global_position.x) > 12.0:
				sprite.flip_h = body.global_position.x < global_position.x

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		if _prompt_label:
			_prompt_label.visible = false
		if sprite:
			sprite.modulate = Color.WHITE

func _unhandled_input(event: InputEvent) -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null or tree.paused:
		return
	if player_in_range and event.is_action_pressed("interact"):
		open_canteen_shop()
		get_viewport().set_input_as_handled()

func open_canteen_shop() -> void:
	if not is_inside_tree():
		return
	var gs: Node = _get_game_state()
	var greeting: String = dialogue_text
	if is_instance_valid(gs) and gs.get_quest_status("luda_delivery") == 0:
		gs.set_quest_status("luda_delivery", 1)
		gs.add_quest_item("thermos_tea")
		greeting = "Кстати, сынок, отнеси этот Горячий термос Вове в конец коридора у Профессорской, а потом верни пустой термос обратно! А себе выбери поесть:"
		if gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "Получен Термос для Вовы!", Color(1.0, 0.88, 0.4))
		_refresh_marker()
	elif is_instance_valid(gs) and gs.get_quest_status("luda_delivery") == 11 and gs.has_quest_item("empty_thermos"):
		gs.remove_quest_item("empty_thermos")
		gs.set_quest_status("luda_delivery", 2)
		gs.add_currency(45)
		gs.add_xp(50)
		var tree: SceneTree = get_tree()
		var p: Node = tree.get_first_node_in_group("player") if tree != null else null
		if is_instance_valid(p) and p.has_method("heal"):
			p.heal(30, "Угощение от Люды")
		gs.apply_speed_boost(1.22, 20.0)
		greeting = "Вернул термос, молодец! Держи +45 ₽, +50 XP и горячий чай (+30 HP и ускорение)! Вот что осталось на витрине:"
		if gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "Доставка завершена! +45 ₽, +50 XP", Color(0.45, 1.0, 0.55))
		_refresh_marker()

	var shop: Node = get_node_or_null("/root/ShopUI")
	if is_instance_valid(shop) and shop.has_method("open_shop"):
		var items: Array[Dictionary] = [
			{
				"name": "Пирожок с картошкой",
				"desc": "Горячая выпечка. Мгновенно восстанавливает +30 HP.",
				"price": 15,
				"type": "food_heal",
				"heal": 30
			},
			{
				"name": "Энергетик «Сессия»",
				"desc": "Восстанавливает +20 HP и ускоряет бег на +30% на 18 сек.",
				"price": 25,
				"type": "food_boost",
				"heal": 20,
				"speed_mult": 1.30,
				"duration": 18.0
			},
			{
				"name": "Комплексный обед",
				"desc": "Восстанавливает +65 HP и даёт +18% к скорости на 25 сек.",
				"price": 42,
				"type": "food_boost",
				"heal": 65,
				"speed_mult": 1.18,
				"duration": 25.0
			},
			{
				"name": "Сигнальная шашка [X]",
				"desc": "Приманивает зомби, поджигает врагов и сбивает броню босса!",
				"price": 18,
				"type": "flare_inv"
			}
		]
		shop.open_shop(npc_name, greeting, items)
