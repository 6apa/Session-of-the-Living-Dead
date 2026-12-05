extends CharacterBody2D

@export var npc_name: String = "Врач"
@export_multiline var dialogue_text: String = "Слава богу, ты живой! Вирус распространяется. Могу подлатать тебя или продать аптечки и бинты за талоны."

var player_in_range: bool = false
var _prompt_label: Label
var _quest_marker: Label
var _idle_t: float = 0.0
var _base_sprite_y: float = 0.0
var _game_state: Node = null

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var interact_area: Area2D = get_node_or_null("InteractArea")

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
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
		sprite.position.y = _base_sprite_y + sin(_idle_t * 2.4) * 1.3
	if _quest_marker:
		_quest_marker.position.y = -66.0 + sin(_idle_t * 3.8) * 2.5

func _ensure_labels() -> void:
	_prompt_label = get_node_or_null("PromptLabel") as Label
	if _prompt_label == null:
		_prompt_label = Label.new()
		_prompt_label.name = "PromptLabel"
		_prompt_label.position = Vector2(-130, -80)
		_prompt_label.size = Vector2(260, 26)
		_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_prompt_label.z_index = 25
		_prompt_label.text = "Нажмите E — %s (Медпункт)" % npc_name
		_prompt_label.add_theme_font_size_override("font_size", 14)
		_prompt_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.8))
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
	if is_instance_valid(gs) and gs.get_quest_status("anton_delivery") == 1 and gs.has_quest_item("med_report"):
		_quest_marker.visible = true
		_quest_marker.text = "?"
		_quest_marker.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))
	else:
		_quest_marker.visible = false

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		if _prompt_label:
			_prompt_label.visible = true
		if sprite:
			sprite.modulate = Color(1.16, 1.14, 1.02, 1.0)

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
		start_dialogue_and_shop()
		get_viewport().set_input_as_handled()

func start_dialogue_and_shop() -> void:
	if not is_inside_tree():
		return
	var gs: Node = _get_game_state()
	var greeting: String = dialogue_text
	if gs and gs.get_quest_status("anton_delivery") == 1 and gs.has_quest_item("med_report"):
		gs.remove_quest_item("med_report")
		gs.add_quest_item("stamped_pass")
		gs.set_quest_status("anton_delivery", 11)
		gs.add_currency(25)
		gs.add_xp(30)
		greeting = "Отчёт Антона принят (+25 ₽, +30 XP)! Держи Заверенный пропуск и верни его Антону в Общежитие — пригодится для эвакуации! А пока вот медикаменты:"
		if gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "Этап 2: верните пропуск Антону!", Color(0.45, 1.0, 0.55))
		_refresh_marker()

	var shop: Node = get_node_or_null("/root/ShopUI")
	if shop and shop.has_method("open_shop"):
		var items: Array[Dictionary] = [
			{
				"name": "Аптечка (в инвентарь)",
				"desc": "Кладётся в быстрый слот [Q/H]. Восстанавливает +55 HP.",
				"price": 30,
				"type": "medkit_inv"
			},
			{
				"name": "Бинты (в инвентарь)",
				"desc": "Кладётся в слот [R]. Восстанавливает +25 HP.",
				"price": 14,
				"type": "bandage_inv"
			},
			{
				"name": "Применить аптечку сразу",
				"desc": "Мгновенное восстановление +55 HP на месте.",
				"price": 22,
				"type": "medkit_use",
				"heal": 55
			},
			{
				"name": "Полный медосмотр",
				"desc": "Полное восстановление здоровья до максимума.",
				"price": 35,
				"type": "full_heal"
			},
			{
				"name": "Антидот (в инвентарь)",
				"desc": "Кладётся в слот [T]. Снимает смертельное заражение от укусов.",
				"price": 25,
				"type": "antidote_inv"
			},
			{
				"name": "Экстренная очистка крови",
				"desc": "Мгновенно выводит вирус из организма и обнуляет шкалу заражения.",
				"price": 15,
				"type": "cure_infection"
			},
			{
				"name": "Патроны 9мм (6 шт.)",
				"desc": "Дефицитные боеприпасы для пистолета ПМ охранника.",
				"price": 38,
				"type": "ammo_pistol",
				"amount": 6
			},
			{
				"name": "Сигнальная шашка [X]",
				"desc": "Отвлекает зомби на 14с, обжигает и сбивает броню Декана!",
				"price": 18,
				"type": "flare_inv"
			}
		]
		shop.open_shop(npc_name, greeting, items)
	else:
		var dlg: Node = get_node_or_null("/root/DialogueUI")
		if dlg and not dlg.visible:
			dlg.show_dialogue(npc_name, greeting)
