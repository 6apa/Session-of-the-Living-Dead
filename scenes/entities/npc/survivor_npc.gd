class_name SurvivorNPC
extends CharacterBody2D

## Дружественный или нейтральный NPC-выживший:
## умеет общаться с игроком, давать подсказки о Подвале/Улице, выдавать полезные предметы
## и помогать в бою (стрелять по ближайшим зомби).

const TEX_SOKOLOV: Texture2D = preload("res://assets/sprites/npc_sokolov.png")
const TEX_MAKSIM: Texture2D = preload("res://assets/sprites/npc_maksim.png")
const TEX_SERGEY: Texture2D = preload("res://assets/sprites/npc_sergey.png")

@export_enum("sokolov", "maksim", "sergey") var preset_id: String = "maksim"
@export var npc_name: String = "Выживший"
@export var can_assist_in_combat: bool = false
@export var assist_range: float = 340.0
@export var assist_damage: int = 16
@export var assist_cooldown: float = 1.05

var player_in_range: bool = false
var _prompt_label: Label = null
var _marker_label: Label = null
var _idle_t: float = 0.0
var _base_sprite_y: float = 0.0
var _attack_cd: float = 0.0
var _gift_id: String = ""

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var interact_area: Area2D = get_node_or_null("InteractArea")

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_idle_t = randf() * 3.0
	if sprite:
		_base_sprite_y = sprite.position.y
	_apply_preset()
	_ensure_labels()
	if interact_area:
		interact_area.collision_layer = 128
		interact_area.collision_mask = 2
		interact_area.body_entered.connect(_on_body_entered)
		interact_area.body_exited.connect(_on_body_exited)
	_refresh_marker()

func _apply_preset() -> void:
	match preset_id:
		"sokolov":
			npc_name = "Учёный Соколов"
			can_assist_in_combat = false
			_gift_id = "gift_sokolov_antidote"
			if sprite:
				sprite.texture = TEX_SOKOLOV
				sprite.modulate = Color.WHITE
		"maksim":
			npc_name = "Студент Максим"
			can_assist_in_combat = true
			assist_damage = 14
			assist_cooldown = 1.15
			_gift_id = "gift_maksim_ammo"
			if sprite:
				sprite.texture = TEX_MAKSIM
				sprite.modulate = Color.WHITE
		"sergey":
			npc_name = "Охранник Сергей"
			can_assist_in_combat = true
			assist_damage = 22
			assist_cooldown = 0.85
			_gift_id = "gift_sergey_shells"
			if sprite:
				sprite.texture = TEX_SERGEY
				sprite.modulate = Color.WHITE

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
		_prompt_label.add_theme_color_override("font_color", Color(0.75, 0.96, 1.0))
		_prompt_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_prompt_label.add_theme_constant_override("outline_size", 4)
		_prompt_label.visible = false
		add_child(_prompt_label)

	_marker_label = get_node_or_null("MarkerLabel") as Label
	if _marker_label == null:
		_marker_label = Label.new()
		_marker_label.name = "MarkerLabel"
		_marker_label.position = Vector2(-18, -66)
		_marker_label.size = Vector2(36, 26)
		_marker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_marker_label.z_index = 24
		_marker_label.add_theme_font_size_override("font_size", 20)
		_marker_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_marker_label.add_theme_constant_override("outline_size", 4)
		add_child(_marker_label)

func _refresh_marker() -> void:
	if not is_instance_valid(_marker_label):
		return
	var gs: Node = get_node_or_null("/root/GameState")
	var gifted: bool = gs != null and gs.has_method("is_looted") and gs.is_looted(_gift_id)
	if not gifted:
		_marker_label.text = "!"
		_marker_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
	elif can_assist_in_combat:
		_marker_label.text = "★"
		_marker_label.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	else:
		_marker_label.text = "..."
		_marker_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))

func _physics_process(delta: float) -> void:
	_idle_t += delta
	if sprite:
		sprite.position.y = _base_sprite_y + sin(_idle_t * 2.4) * 1.3
	if _marker_label:
		_marker_label.position.y = -66.0 + sin(_idle_t * 3.6) * 2.2

	if can_assist_in_combat:
		_process_combat_assist(delta)

func _process_combat_assist(delta: float) -> void:
	if _attack_cd > 0.0:
		_attack_cd -= delta
		return
	var target: Node2D = _find_nearest_enemy()
	if not is_instance_valid(target):
		return
	if not _has_los(target):
		return

	_attack_cd = assist_cooldown
	var dir: Vector2 = global_position.direction_to(target.global_position)
	if sprite and absf(dir.x) > 0.1:
		sprite.flip_h = dir.x < 0.0

	_spawn_assist_tracer(global_position + dir * 18.0, target.global_position)
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("gun_pistol", 0.08, -4.0)

	if target.has_method("take_damage"):
		target.call("take_damage", assist_damage, dir, 130.0, {"is_crit": false, "is_firearm": true, "stagger_power": 0.9})

func _find_nearest_enemy() -> Node2D:
	if not is_inside_tree():
		return null
	var best: Node2D = null
	var best_dist: float = assist_range
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if "is_dead" in n and bool(n.is_dead):
			continue
		var d: float = global_position.distance_to((n as Node2D).global_position)
		if d <= best_dist:
			best_dist = d
			best = n as Node2D
	return best

func _has_los(target: Node2D) -> bool:
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, 6), target.global_position + Vector2(0, 6))
	query.collision_mask = 1
	query.collide_with_areas = false
	return space_state.intersect_ray(query).is_empty()

func _spawn_assist_tracer(from_pos: Vector2, to_pos: Vector2) -> void:
	var scene_root: Node = get_tree().current_scene if is_inside_tree() else null
	if not is_instance_valid(scene_root):
		return
	var line := Line2D.new()
	line.width = 2.0
	line.default_color = Color(0.55, 0.92, 1.0, 0.9)
	line.add_point(from_pos)
	line.add_point(to_pos)
	line.z_index = 18
	scene_root.add_child(line)
	var tw: Tween = line.create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.1)
	tw.tween_callback(line.queue_free)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		if _prompt_label:
			_prompt_label.visible = true
		if sprite:
			sprite.modulate = sprite.modulate.lightened(0.14)

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		if _prompt_label:
			_prompt_label.visible = false
		_apply_preset()

func _unhandled_input(event: InputEvent) -> void:
	if not is_inside_tree() or get_tree().paused:
		return
	if player_in_range and event.is_action_pressed("interact"):
		_interact()
		get_viewport().set_input_as_handled()

func _interact() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if not is_instance_valid(gs):
		return

	var already_gifted: bool = gs.has_method("is_looted") and gs.is_looted(_gift_id)
	var msg: String = ""

	match preset_id:
		"sokolov":
			if not already_gifted:
				gs.register_looted(_gift_id)
				gs.add_antidote(1)
				gs.add_xp(25)
				msg = "Тише! Это штамм «Сессия-09»... При укусе зомби или плевке зелёной твари инфекция убьёт тебя за 45 секунд! Держи экспериментальный Антидот [T] (+25 XP). Запусти генератор рядом и не забудь про канистру топлива в хим-кабинете (Ауд. 202) — без неё уличный автобус не заведётся!"
			elif not gs.basement_power_restored:
				msg = "Аварийный генератор стоит в правом углу электрощитовой. Включи его — и сможешь выйти на связь на Улице!"
			else:
				msg = "Питание восстановлено! Чтобы уехать на эвакуационном автобусе, проверь также: канистру топлива в Ауд. 202, победу над Деканом, помощь 3+ выжившим и Ключ автобуса на Улице!"
		"maksim":
			if not already_gifted:
				gs.register_looted(_gift_id)
				gs.add_ammo("9mm", 10)
				gs.add_bandage(1)
				gs.add_xp(20)
				msg = "Ого, живой человек! Я забаррикадировался в 204-й с пистолетом. Вот тебе 10 патронов 9мм и бинт (+20 XP)! Если заманишь сюда тварей, я прикрою огнём!"
			else:
				msg = "Держись ближе ко мне, если набегут Бегуны — я прикрою тебя огнём. А на Улице, говорят, стоит эвакуационный автобус!"
		"sergey":
			if not already_gifted:
				gs.register_looted(_gift_id)
				gs.add_ammo("12gauge", 4)
				gs.add_antidote(1)
				gs.add_xp(25)
				if gs.get_quest_status("street_evac") == 0:
					gs.set_quest_status("street_evac", 1)
				msg = "Студент, осторожнее! Чтобы завести автобус и вывезти всех, нужно: 1) свет в Подвале, 2) топливо в Ауд. 202, 3) победа над Деканом в Профессорской, 4) помочь 3+ выжившим, 5) Ключ автобуса на востоке Улицы! Держи картечь (+4) и Антидот (+25 XP)!"
			elif gs.secret_ending_unlocked:
				msg = "Сигнал передан, автобус прогрет! Жми E у рации эвакуации, чтобы забрать всех выживших и открыть Секретную концовку!"
			elif gs.has_method("can_start_street_evac") and gs.can_start_street_evac():
				msg = "Всё готово для запуска! Подойди к рации у автобуса [E] и отбейся от 3 волн заражённых (25 с)!"
			else:
				msg = "Подойди к рации рядом с автобусом [E] — она покажет, какие этапы подготовки к эвакуации ещё остались. Я прикрою огнём!"

	_refresh_marker()
	var dlg: Node = get_node_or_null("/root/DialogueUI")
	if is_instance_valid(dlg) and dlg.has_method("show_dialogue") and not dlg.visible:
		dlg.show_dialogue(npc_name, msg)
