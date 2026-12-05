class_name StreetQuestObject
extends "res://scenes/world/interactable.gd"

## Специальный квестовый объект для Подвала (аварийный генератор) и Улицы (рация эвакуации).

static var _shared_radial_tex: GradientTexture2D = null

@export_enum("basement_generator", "street_radio") var object_mode: String = "street_radio"

var _pulse_t: float = 0.0
var _redraw_accum: float = 0.0
var _led_light: PointLight2D = null

func _ready() -> void:
	one_time_only = false
	prompt_offset_y = -68.0
	_update_prompt_state()
	super._ready()
	_setup_visuals()

func _setup_visuals() -> void:
	_led_light = PointLight2D.new()
	_led_light.texture = _make_radial_tex()
	_led_light.texture_scale = 2.0
	_led_light.energy = 0.85
	_led_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_led_light)
	_refresh_visual_state()

func _make_radial_tex() -> GradientTexture2D:
	if is_instance_valid(_shared_radial_tex):
		return _shared_radial_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = grad
	_shared_radial_tex = tex
	return tex

func _process(delta: float) -> void:
	_pulse_t += delta * 3.5
	_redraw_accum += delta
	if _redraw_accum < 0.08:
		return
	_redraw_accum = 0.0
	_update_prompt_state()
	_refresh_prompt()
	queue_redraw()

func _update_prompt_state() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if object_mode == "basement_generator":
		if gs and gs.basement_power_restored:
			prompt_text = "Генератор работает (Питание подано)"
		else:
			prompt_text = "[E] Запустить аварийный генератор"
	else:
		if gs and gs.secret_ending_unlocked:
			prompt_text = "[E] ЭВАКУИРОВАТЬСЯ (Секретная концовка!)"
		elif gs and gs.street_evac_holdout_active:
			prompt_text = "Удерживайте периметр: %d с..." % int(ceil(gs.street_evac_time_left))
		elif gs and gs.has_method("can_start_street_evac") and gs.can_start_street_evac():
			prompt_text = "[E] Запустить рацию и завести автобус"
		else:
			prompt_text = "[E] Осмотреть эвакуационный автобус / рацию"

func _refresh_visual_state() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if not is_instance_valid(_led_light):
		return
	if object_mode == "basement_generator":
		var on: bool = gs != null and gs.basement_power_restored
		_led_light.color = Color(0.35, 1.0, 0.55) if on else Color(1.0, 0.3, 0.2)
	else:
		var ready: bool = gs != null and gs.secret_ending_unlocked
		_led_light.color = Color(0.35, 1.0, 0.72) if ready else Color(1.0, 0.75, 0.25)

func _draw() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if object_mode == "basement_generator":
		var on: bool = gs != null and gs.basement_power_restored
		draw_rect(Rect2(-34, -28, 68, 46), Color(0.22, 0.25, 0.30, 1.0), true)
		draw_rect(Rect2(-34, -28, 68, 46), Color(0.45, 0.52, 0.62, 1.0), false, 2.0)
		draw_rect(Rect2(-24, -18, 28, 18), Color(0.14, 0.16, 0.2, 1.0), true)
		draw_circle(Vector2(18, -10), 6.0, Color(0.25, 1.0, 0.45) if on else Color(1.0, 0.25, 0.22))
	else:
		var ready: bool = gs != null and gs.secret_ending_unlocked
		draw_rect(Rect2(-26, -32, 52, 48), Color(0.18, 0.22, 0.28, 1.0), true)
		draw_rect(Rect2(-26, -32, 52, 48), Color(0.45, 0.72, 0.95, 1.0), false, 2.0)
		draw_line(Vector2(14, -32), Vector2(14, -56), Color(0.8, 0.85, 0.9), 2.5)
		var blink: float = 0.55 + 0.45 * sin(_pulse_t * 2.0)
		draw_circle(Vector2(14, -58), 4.5, Color(0.35, 1.0, 0.65, blink) if ready else Color(1.0, 0.75, 0.22, blink))

func _on_interact(_player: Node2D) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var audio: Node = get_node_or_null("/root/AudioManager")
	if not is_instance_valid(gs):
		return

	if object_mode == "basement_generator":
		if gs.basement_power_restored:
			if gs.has_method("spawn_floating_text"):
				gs.spawn_floating_text(global_position, "Генератор уже запущен!", Color(0.55, 1.0, 0.65))
			return
		gs.basement_power_restored = true
		gs.set_quest_status("basement_power", 2)
		gs.add_xp(45)
		gs.add_currency(35)
		if audio and audio.has_method("play_sfx"):
			audio.play_sfx("generator_start", 0.02, 1.5)
		gs.request_camera_shake(6.0, 0.35)
		gs.spawn_floating_text(global_position, "ЭЛЕКТРИЧЕСТВО ПОДАНО! +45 XP, +35 ₽", Color(0.45, 1.0, 0.68))
		_refresh_visual_state()
		# Включаем свет в подвале
		var scene_root: Node = get_tree().current_scene
		if is_instance_valid(scene_root):
			for fl: Node in scene_root.find_children("*", "Node2D", true, false):
				if fl.has_method("set_light_active"):
					fl.call("set_light_active", true)
			var mod: CanvasModulate = scene_root.get_node_or_null("DarknessModulate") as CanvasModulate
			if mod:
				var tw: Tween = mod.create_tween()
				tw.tween_property(mod, "color", Color(0.68, 0.74, 0.82, 1.0), 0.7)
		return

	# Режим уличной рации / эвакуации
	if gs.secret_ending_unlocked:
		var victory: Node = get_node_or_null("/root/VictoryScreen")
		if is_instance_valid(victory) and victory.has_method("show_secret_ending"):
			victory.call("show_secret_ending")
		elif is_instance_valid(victory) and victory.has_method("show_victory_screen"):
			victory.show_victory_screen()
		return

	if gs.street_evac_holdout_active:
		gs.spawn_floating_text(global_position, "Идёт передача сигнала (%d с)!" % int(ceil(gs.street_evac_time_left)), Color(1.0, 0.86, 0.35))
		return

	var ready_to_start: bool = gs.has_method("can_start_street_evac") and gs.can_start_street_evac()
	if not ready_to_start:
		if gs.get_quest_status("street_evac") == 0:
			gs.set_quest_status("street_evac", 1)
		var req: Dictionary = gs.get_secret_ending_requirements() if gs.has_method("get_secret_ending_requirements") else {}
		var checklist: String = "Для полной эвакуации всех выживших нужно выполнить все 5 условий:\n"
		checklist += "• Генератор в Подвале: %s\n" % ("✓ Запущен" if bool(req.get("power_ok", false)) else "✗ Не включён")
		checklist += "• Канистра топлива (Ауд. 202): %s\n" % ("✓ Заправлено" if bool(req.get("fuel_ok", false)) else "✗ Не найдена")
		checklist += "• Заражённый Декан (Профессорская): %s\n" % ("✓ Повержен" if bool(req.get("boss_ok", false)) else "✗ Ещё жив")
		checklist += "• Помощь выжившим (квесты %d/3): %s\n" % [mini(3, int(req.get("quests_count", 0))), "✓ Выполнено" if bool(req.get("quests_ok", false)) else "✗ Мало"]
		checklist += "• Ключ от автобуса (восток Улицы): %s" % ("✓ Найден" if bool(req.get("key_ok", false)) else "✗ Не найден")
		var dlg: Node = get_node_or_null("/root/DialogueUI")
		if is_instance_valid(dlg) and dlg.has_method("show_dialogue") and not dlg.visible:
			dlg.show_dialogue("Автобус и рация эвакуации", checklist)
		return

	# Запускаем передачу сигнала на 25 с и отражаем 3 волны заражённых
	gs.street_radio_activated = true
	gs.street_evac_holdout_active = true
	gs.street_evac_time_left = 25.0
	gs.set_quest_status("street_evac", 11)
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("radio_signal", 0.03, 2.0)
	if gs.has_method("emit_noise"):
		gs.emit_noise(global_position, 1100.0)
	gs.spawn_floating_text(global_position, "СИРЕНА! ОБОРОНЯЙТЕ АВТОБУС 25 с (3 ВОЛНЫ)!", Color(0.45, 1.0, 0.85))
	_refresh_visual_state()
