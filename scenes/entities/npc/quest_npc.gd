extends CharacterBody2D

@export var npc_name: String = "Староста Антон"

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
	_refresh_quest_marker()

	if is_instance_valid(_game_state):
		if _game_state.has_signal("quests_changed") and not _game_state.quests_changed.is_connected(_refresh_quest_marker):
			_game_state.quests_changed.connect(_refresh_quest_marker)
		elif _game_state.has_signal("stats_changed") and not _game_state.stats_changed.is_connected(_refresh_quest_marker):
			_game_state.stats_changed.connect(_refresh_quest_marker)

func _exit_tree() -> void:
	if is_instance_valid(_game_state):
		if _game_state.has_signal("quests_changed") and _game_state.quests_changed.is_connected(_refresh_quest_marker):
			_game_state.quests_changed.disconnect(_refresh_quest_marker)
		if _game_state.has_signal("stats_changed") and _game_state.stats_changed.is_connected(_refresh_quest_marker):
			_game_state.stats_changed.disconnect(_refresh_quest_marker)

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
		sprite.position.y = _base_sprite_y + sin(_idle_t * 2.6) * 1.4
	if _quest_marker:
		_quest_marker.position.y = -66.0 + sin(_idle_t * 3.8) * 2.5

func _ensure_labels() -> void:
	_prompt_label = get_node_or_null("PromptLabel") as Label
	if _prompt_label == null:
		_prompt_label = Label.new()
		_prompt_label.name = "PromptLabel"
		_prompt_label.position = Vector2(-145, -80)
		_prompt_label.size = Vector2(290, 26)
		_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_prompt_label.z_index = 25
		_prompt_label.text = "Нажмите E — Поговорить (%s)" % npc_name
		_prompt_label.add_theme_font_size_override("font_size", 14)
		_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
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

func _refresh_quest_marker() -> void:
	if not is_instance_valid(self) or is_queued_for_deletion() or not is_inside_tree():
		return
	if not is_instance_valid(_quest_marker):
		return
	var gs: Node = _get_game_state()
	if not is_instance_valid(gs):
		return
	if gs.get_quest_status("anton_delivery") == 11 and gs.has_quest_item("stamped_pass"):
		_quest_marker.text = "?"
		_quest_marker.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))
	elif gs.quest_completed:
		_quest_marker.text = "✓"
		_quest_marker.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))
	elif gs.quest_accepted:
		_quest_marker.text = "?"
		_quest_marker.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	else:
		_quest_marker.text = "!"
		_quest_marker.add_theme_color_override("font_color", Color(1.0, 0.85, 0.15))

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		if _prompt_label:
			_prompt_label.visible = true
		if sprite:
			sprite.modulate = Color(1.16, 1.14, 1.02, 1.0)
			if absf(body.global_position.x - global_position.x) > 8.0:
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
		_give_or_update_quest()
		get_viewport().set_input_as_handled()

func _give_or_update_quest() -> void:
	if not is_inside_tree():
		return
	var gs: Node = _get_game_state()
	var dlg: Node = get_node_or_null("/root/DialogueUI")
	var text: String = ""

	if gs and gs.get_quest_status("anton_delivery") == 11 and gs.has_quest_item("stamped_pass"):
		gs.set_quest_status("anton_delivery", 2)
		gs.remove_quest_item("stamped_pass")
		gs.add_currency(35)
		gs.add_bandage(1)
		gs.add_xp(45)
		text = "Отлично, бланк со штампом Врача у нас! Теперь с этим допуском можно эвакуировать весь корпус, если поможет команда! (+35 ₽, +1 Бинт, +45 XP)"
	elif gs and gs.quest_completed:
		text = "Невероятно! Ты одолел Декана и добыл ключ выхода! Сессия зачтена — мы спасены!"
	elif gs and gs.quest_accepted:
		var d_st: int = gs.get_quest_status("anton_delivery")
		var deliv_note: String = ""
		if d_st == 1:
			deliv_note = " Занеси Мед-отчёт Врачу в Медпункте и верни заверенный бланк!"
		elif d_st == 11:
			deliv_note = " Загляни ко мне с бланком Врача!"
		text = "Задание: очисти Коридор, помоги выжившим в Медпункте, Столовой и Аудиториях и одолей Декана в Профессорской.%s (Детали — Телефон на Esc)" % deliv_note
	else:
		if gs:
			gs.accept_quest()
			gs.set_quest_status("anton_delivery", 1)
			gs.add_quest_item("med_report")
			gs.add_currency(15)
		text = "Привет! Весь корпус захватили зомби, а Декан заперся в Профессорской! Одолей его, но по пути занеси Мед-отчёт Врачу в Медпункте и принеси мне обратно его заверенный пропуск. Держи +15 ₽ на старт!"

	_refresh_quest_marker()
	if dlg and dlg.has_method("show_dialogue") and not dlg.visible:
		dlg.show_dialogue(npc_name, text)
