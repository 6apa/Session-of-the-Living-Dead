extends CharacterBody2D

const TEX_GUARD: Texture2D = preload("res://assets/sprites/security_guard.png")
const TEX_LENA: Texture2D = preload("res://assets/sprites/student_lena.png")
const TEX_VOVA: Texture2D = preload("res://assets/sprites/senior_vova.png")

@export_enum("guard", "lena", "vova") var npc_id: String = "guard"

var npc_name: String = "Вахтёр Михалыч"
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
	_idle_t = randf() * 3.0
	if sprite:
		_base_sprite_y = sprite.position.y
	_apply_identity()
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
		if _game_state.has_signal("lore_changed") and not _game_state.lore_changed.is_connected(_refresh_quest_marker):
			_game_state.lore_changed.connect(_refresh_quest_marker)
		if not _game_state.has_signal("quests_changed") and _game_state.has_signal("stats_changed") and not _game_state.stats_changed.is_connected(_refresh_quest_marker):
			_game_state.stats_changed.connect(_refresh_quest_marker)

func _exit_tree() -> void:
	if is_instance_valid(_game_state):
		if _game_state.has_signal("quests_changed") and _game_state.quests_changed.is_connected(_refresh_quest_marker):
			_game_state.quests_changed.disconnect(_refresh_quest_marker)
		if _game_state.has_signal("lore_changed") and _game_state.lore_changed.is_connected(_refresh_quest_marker):
			_game_state.lore_changed.disconnect(_refresh_quest_marker)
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
		sprite.position.y = _base_sprite_y + sin(_idle_t * 2.5) * 1.4
	if _quest_marker:
		_quest_marker.position.y = -66.0 + sin(_idle_t * 3.8) * 2.5

func _apply_identity() -> void:
	match npc_id:
		"guard":
			npc_name = "Вахтёр Михалыч"
			if sprite:
				sprite.texture = TEX_GUARD
		"lena":
			npc_name = "Отличница Лена"
			if sprite:
				sprite.texture = TEX_LENA
		"vova":
			npc_name = "Старшекурсник Вова"
			if sprite:
				sprite.texture = TEX_VOVA

func _ensure_labels() -> void:
	_prompt_label = get_node_or_null("PromptLabel") as Label
	if _prompt_label == null:
		_prompt_label = Label.new()
		_prompt_label.name = "PromptLabel"
		_prompt_label.position = Vector2(-145, -80)
		_prompt_label.size = Vector2(290, 26)
		_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_prompt_label.z_index = 25
		_prompt_label.text = "Нажмите E — %s" % npc_name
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
		_quest_marker.position = Vector2(-18, -66)
		_quest_marker.size = Vector2(36, 26)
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

	var q1: int = 0
	var q2: int = 0
	var ready_turn_in: bool = false

	match npc_id:
		"guard":
			q1 = gs.get_quest_status("guard_q1")
			q2 = gs.get_quest_status("guard_q2")
			if (q1 == 1 and gs.corridor_zombies_killed >= 3) or (q1 == 11 and gs.is_lore_inspected("corridor_notice_board") and gs.is_lore_inspected("corridor_evacuation_plan")) or (q2 == 1 and gs.has_quest_item("guard_badge") and gs.aud201_zombies_killed >= 3):
				ready_turn_in = true
		"lena":
			q1 = gs.get_quest_status("lena_q1")
			q2 = gs.get_quest_status("lena_q2")
			if (q1 == 1 and gs.has_quest_item("lena_notes") and gs.is_lore_inspected("aud201_schedule")) or (q2 == 11 and gs.canteen_survived):
				ready_turn_in = true
		"vova":
			q1 = gs.get_quest_status("vova_q1")
			q2 = gs.get_quest_status("vova_q2")
			if (gs.get_quest_status("luda_delivery") == 1 and gs.has_quest_item("thermos_tea")) or (q1 == 1 and gs.zombies_killed >= 6) or (q2 == 1 and gs.has_quest_item("usb_tickets") and gs.is_lore_inspected("aud205_terminal") and gs.aud205_zombies_killed >= 2) or (q2 == 11 and gs.is_lore_inspected("prof_dean_diary")):
				ready_turn_in = true

	if q1 == 2 and q2 == 2 and not ready_turn_in:
		_quest_marker.text = "✓"
		_quest_marker.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))
	elif ready_turn_in:
		_quest_marker.text = "?"
		_quest_marker.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))
	elif q1 == 0 or (q1 == 2 and q2 == 0):
		_quest_marker.text = "!"
		_quest_marker.add_theme_color_override("font_color", Color(1.0, 0.85, 0.15))
	else:
		_quest_marker.text = "..."
		_quest_marker.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		if _prompt_label:
			_prompt_label.visible = true
		if sprite:
			sprite.modulate = Color(1.18, 1.15, 1.02, 1.0)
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
		_interact()
		get_viewport().set_input_as_handled()

func _interact() -> void:
	if not is_inside_tree():
		return
	var gs: Node = _get_game_state()
	if not is_instance_valid(gs):
		return
	var msg: String = ""
	match npc_id:
		"guard":
			msg = _handle_guard(gs)
		"lena":
			msg = _handle_lena(gs)
		"vova":
			msg = _handle_vova(gs)

	_refresh_quest_marker()
	var dlg: Node = get_node_or_null("/root/DialogueUI")
	if is_instance_valid(dlg) and dlg.has_method("show_dialogue") and not dlg.visible:
		dlg.show_dialogue(npc_name, msg)

func _handle_guard(gs: Node) -> String:
	var q1: int = gs.get_quest_status("guard_q1")
	var q2: int = gs.get_quest_status("guard_q2")
	if q1 == 0:
		gs.set_quest_status("guard_q1", 1)
		return "Стой, студент! Весь длинный коридор кишит тварями. Этап 1/2: зачисти коридор — убей 3 зомби (%d/3), затем доложи мне!" % mini(3, gs.corridor_zombies_killed)
	elif q1 == 1:
		if gs.corridor_zombies_killed >= 3:
			gs.set_quest_status("guard_q1", 11)
			gs.add_currency(20)
			gs.add_xp(25)
			return "Отлично (+20 ₽, +25 XP)! Этап 2/2: подойди к подсвеченным стендам на верхней стене коридора (метка «!») — осмотри Доску объявлений (справа от меня перед Ауд. 201) и зелёный План эвакуации (между Медпунктом и Столовой)!"
		return "Этап 1/2: убито %d/3 зомби в коридоре. Бей смелее и возвращайся!" % mini(3, gs.corridor_zombies_killed)
	elif q1 == 11:
		var has_notice: bool = gs.is_lore_inspected("corridor_notice_board")
		var has_plan: bool = gs.is_lore_inspected("corridor_evacuation_plan")
		if has_notice and has_plan:
			gs.set_quest_status("guard_q1", 2)
			gs.add_currency(45)
			gs.add_medkit(1)
			gs.add_xp(55)
			gs.set_quest_status("guard_q2", 1)
			return "Маршрут ясен! Держи награду: +45 ₽, Аптечку и +55 XP! Новое задание: зачисти Аудиторию №201 (3 зомби) и верни мой пропуск — отдам Дубинку вахтёра!"
		return "Этап 2/2 (верхняя стена коридора): Доска объявлений (до Ауд. 201): %s | План эвакуации (между Медпунктом и Столовой): %s." % ["✓" if has_notice else "не осмотрена", "✓" if has_plan else "не осмотрен"]
	elif q2 == 0:
		gs.set_quest_status("guard_q2", 1)
		return "В Аудитории №201 засели заражённые. Убей там 3 зомби (%d/3) и найди мой пропуск — получишь Дубинку вахтёра!" % mini(3, gs.aud201_zombies_killed)
	elif q2 == 1:
		var has_badge: bool = gs.has_quest_item("guard_badge")
		if has_badge and gs.aud201_zombies_killed >= 3:
			gs.set_quest_status("guard_q2", 2)
			gs.remove_quest_item("guard_badge")
			gs.add_currency(65)
			gs.add_xp(65)
			gs.unlock_weapon("baton")
			return "Чистая работа! И пропуск на месте, и аудитория зачищена! Держи +65 ₽, +65 XP и новое оружие: «Дубинка вахтёра» (клавиша 2)!"
		return "Ауд. №201: зомби %d/3, пропуск: %s." % [mini(3, gs.aud201_zombies_killed), "найден" if has_badge else "не найден"]
	return "Держись крепче, парень! Дубинка не подведёт. А на южной стороне коридора открыты Ауд. 202, 204, спуск в Подвал и выход на Улицу!"

func _handle_lena(gs: Node) -> String:
	var q1: int = gs.get_quest_status("lena_q1")
	var q2: int = gs.get_quest_status("lena_q2")
	if q1 == 0:
		gs.set_quest_status("lena_q1", 1)
		return "Привет! Я еле добежала до Медпункта. В Ауд. №201 остались мой Конспект по матану и Ведомость группы на столе — проверь ведомость и принеси конспект!"
	elif q1 == 1:
		var has_notes: bool = gs.has_quest_item("lena_notes")
		var has_sched: bool = gs.is_lore_inspected("aud201_schedule")
		if has_notes and has_sched:
			gs.set_quest_status("lena_q1", 2)
			gs.remove_quest_item("lena_notes")
			gs.add_currency(40)
			gs.add_bandage(2)
			gs.add_xp(55)
			var tree: SceneTree = get_tree() if is_inside_tree() else null
			var p: Node = tree.get_first_node_in_group("player") if tree != null else null
			if is_instance_valid(p) and p.has_method("heal"):
				p.heal(25, "Забота Лены")
			gs.set_quest_status("lena_q2", 1)
			return "Спасибо огромное! Вот +40 ₽, +2 Бинта, +55 XP и перевязка (+25 HP)! Следующая цель: зайди в Столовую и удерживай её 15 секунд от волны зомби!"
		return "Ауд. №201 — Конспект: %s, Ведомость: %s." % ["найден" if has_notes else "не найден", "изучена" if has_sched else "не осмотрена"]
	elif q2 == 0:
		gs.set_quest_status("lena_q2", 1)
		return "В Столовой заперта тётя Люда! Зайди туда, продержись 15 секунд обороны и зачисти всех зомби — дам +65 ₽ и Аптечку!"
	elif q2 == 1:
		return "Зайди в Столовую и выдержи 15 секунд обороны (двери закроются до зачистки зала)!"
	elif q2 == 11:
		gs.set_quest_status("lena_q2", 2)
		gs.add_currency(65)
		gs.add_medkit(1)
		gs.add_xp(75)
		return "Невероятно, ты отбил Столовую! Держи +65 ₽, Аптечку и +75 XP! Теперь у Люды можно спокойно закупиться перед боем с Деканом!"
	return "Удачи с Деканом! С собранными данными и отчётом Врача мы сможем спасти весь корпус!"

func _handle_vova(gs: Node) -> String:
	if gs.get_quest_status("luda_delivery") == 1 and gs.has_quest_item("thermos_tea"):
		gs.remove_quest_item("thermos_tea")
		gs.add_quest_item("empty_thermos")
		gs.set_quest_status("luda_delivery", 11)
		gs.add_currency(30)
		gs.add_xp(35)
		var tree: SceneTree = get_tree() if is_inside_tree() else null
		var p: Node = tree.get_first_node_in_group("player") if tree != null else null
		if is_instance_valid(p) and p.has_method("heal"):
			p.heal(25, "Чай от Люды")
		return "Горячий термос от тёти Люды! Спасибо, братан (+30 ₽, +35 XP, +25 HP)! Забери пустой термос и занеси его Люде обратно при случае!"

	var q1: int = gs.get_quest_status("vova_q1")
	var q2: int = gs.get_quest_status("vova_q2")
	if q1 == 0:
		gs.set_quest_status("vova_q1", 1)
		return "Здорово! За дверью — Профессорская с Деканом. С кулаками туда не суйся: убей 6 зомби (%d/6), чтобы доказать готовность — отдам Монтировку!" % mini(6, gs.zombies_killed)
	elif q1 == 1:
		if gs.zombies_killed >= 6:
			gs.set_quest_status("vova_q1", 2)
			gs.add_currency(50)
			gs.add_xp(70)
			gs.unlock_weapon("crowbar")
			gs.set_quest_status("vova_q2", 1)
			return "Мощно! Держи +50 ₽, +70 XP и «Монтировку» (клавиша 3)! Этап 1/2 нового задания: в Ауд. №205 добудь Флешку с билетами, проверь Терминал кафедры и зачисти 2 зомби!"
		return "На счету %d/6 зомби. Пройдись по коридору и аудиториям!" % gs.zombies_killed
	elif q2 == 0:
		gs.set_quest_status("vova_q2", 1)
		return "В Ауд. №205 проверь Терминал кафедры, убей 2 зомби и забери Флешку с билетами — получишь Пожарный топор!"
	elif q2 == 1:
		var has_usb: bool = gs.has_quest_item("usb_tickets")
		var has_term: bool = gs.is_lore_inspected("aud205_terminal")
		if has_usb and has_term and gs.aud205_zombies_killed >= 2:
			gs.set_quest_status("vova_q2", 11)
			gs.remove_quest_item("usb_tickets")
			gs.add_currency(75)
			gs.add_xp(85)
			gs.unlock_weapon("axe")
			return "Флешка и логи у нас! Держи +75 ₽, +85 XP и «Пожарный топор» (клавиша 4)! Этап 2/2: у входа в Профессорскую лежит Дневник декана — прочти его и загляни ко мне перед боем!"
		return "Ауд. №205 — Флешка: %s, Терминал: %s, зомби: %d/2." % ["✓" if has_usb else "нет", "✓" if has_term else "нет", mini(2, gs.aud205_zombies_killed)]
	elif q2 == 11:
		if gs.is_lore_inspected("prof_dean_diary"):
			gs.set_quest_status("vova_q2", 2)
			gs.add_currency(40)
			gs.add_xp(50)
			var tree2: SceneTree = get_tree() if is_inside_tree() else null
			var p2: Node = tree2.get_first_node_in_group("player") if tree2 != null else null
			if is_instance_valid(p2) and p2.has_method("heal"):
				p2.heal(20, "Боевой настрой")
			return "Теперь ты знаешь слабость Декана! Лови +40 ₽, +50 XP и +20 HP. Иди в Профессорскую — если выполнил 4+ квеста и отчёт Врача, сможешь спасти весь корпус!"
		return "Дневник декана лежит прямо у входа в Профессорскую слева от ковра — обязательно прочти его и вернись!"
	return "Пожарный топор готов, навыки качаются в Телефоне — удачи на пересдаче у Декана!"
