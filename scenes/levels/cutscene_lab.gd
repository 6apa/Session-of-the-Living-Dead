extends Node2D
## Катсцена: лаборатория Б-12.
## Трескается колба -> вспышка -> тревога -> мутация лаборантов -> темнота.
## Пропуск: Space (ui_accept) или Esc (ui_cancel).
## Визуал рисуется процедурно (_LabView), звуки играют только если файлы существуют.

const MEDICAL_ROOM_SCENE := "res://scenes/levels/medical_room.tscn"
const SFX_GLASS := "res://assets/audio/glass_crack.wav"
const SFX_ALARM := "res://assets/audio/alarm.wav"
const SFX_FLASH := "res://assets/audio/explosion.wav"
const MUSIC_LAB := "res://assets/audio/music_lab.wav"

var _lab_view: _LabView
var _canvas: CanvasLayer
var _flash_rect: ColorRect
var _subtitle: Label
var _skip_hint: Label
var _tween: Tween
var _shake_time: float = 0.0
var _finished: bool = false


class _LabView:
	extends Control
	## Процедурный вид лаборатории: стены, пол, стол, колба, двое лаборантов.

	var crack: float = 0.0
	var glow: float = 0.4
	var alarm: float = 0.0
	var mutation: float = 0.0

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x <= 0.0 or s.y <= 0.0:
			return
		# Стены и пол
		draw_rect(Rect2(Vector2.ZERO, Vector2(s.x, s.y * 0.72)), Color(0.09, 0.11, 0.14))
		draw_rect(Rect2(Vector2(0.0, s.y * 0.72), Vector2(s.x, s.y * 0.28)), Color(0.13, 0.12, 0.11))
		# Окно (мерцающее)
		var window_col := Color(0.25, 0.32, 0.42).lerp(Color(0.7, 0.12, 0.12), alarm)
		draw_rect(Rect2(Vector2(s.x * 0.42, s.y * 0.12), Vector2(s.x * 0.16, s.y * 0.24)), window_col)
		# Красная тревога поверх стен
		if alarm > 0.0:
			draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0.1, 0.1, alarm * 0.22))
		# Лаборанты
		_draw_assistant(Vector2(s.x * 0.18, s.y * 0.52), Vector2(s.x, s.y), mutation)
		_draw_assistant(Vector2(s.x * 0.82, s.y * 0.52), Vector2(s.x, s.y), mutation)
		# Стол
		var table := Rect2(Vector2(s.x * 0.28, s.y * 0.55), Vector2(s.x * 0.44, s.y * 0.06))
		draw_rect(table, Color(0.35, 0.3, 0.25))
		draw_rect(Rect2(table.position + Vector2(s.x * 0.02, table.size.y), Vector2(s.x * 0.03, s.y * 0.15)), Color(0.28, 0.24, 0.2))
		draw_rect(Rect2(table.position + Vector2(s.x * 0.39, table.size.y), Vector2(s.x * 0.03, s.y * 0.15)), Color(0.28, 0.24, 0.2))
		# Колба
		_draw_flask(Vector2(s.x * 0.5, s.y * 0.55), s.y * 0.16)

	func _draw_assistant(base: Vector2, _s: Vector2, mut: float) -> void:
		var coat := Color(0.82, 0.84, 0.88).lerp(Color(0.35, 0.55, 0.3), mut)
		var skin := Color(0.87, 0.72, 0.6).lerp(Color(0.5, 0.62, 0.42), mut)
		var body := Rect2(base + Vector2(-26.0, -110.0), Vector2(52.0, 110.0))
		draw_rect(body, coat)
		draw_circle(base + Vector2(0.0, -130.0), 24.0, skin)
		# Глаза: у мутантов красные
		var eye := Color(0.1, 0.1, 0.1).lerp(Color(1.0, 0.15, 0.1), mut)
		draw_circle(base + Vector2(-8.0, -134.0), 4.0, eye)
		draw_circle(base + Vector2(8.0, -134.0), 4.0, eye)

	func _draw_flask(base: Vector2, h: float) -> void:
		var w := h * 0.55
		var glass := Color(0.75, 0.85, 0.9, 0.55)
		var liquid := Color(0.35, 0.95, 0.45, 0.85).lerp(Color(0.95, 0.95, 0.35, 0.95), glow)
		# Ножка и колба
		draw_rect(Rect2(base + Vector2(-w * 0.12, -h * 0.2), Vector2(w * 0.24, h * 0.2)), glass)
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(-w * 0.5, -h),
			base + Vector2(-w, -h * 0.25),
			base + Vector2(-w * 0.8, 0.0),
			base + Vector2(w * 0.8, 0.0),
			base + Vector2(w, -h * 0.25),
			base + Vector2(w * 0.5, -h),
		]), glass)
		# Жидкость
		draw_circle(base + Vector2(0.0, -h * 0.32), w * 0.62, liquid)
		# Трещины
		if crack > 0.0:
			var crack_col := Color(1.0, 1.0, 1.0, clampf(crack, 0.0, 1.0))
			draw_line(base + Vector2(-w * 0.3, -h * 0.85), base + Vector2(-w * 0.1, -h * 0.45), crack_col, 2.0)
			draw_line(base + Vector2(-w * 0.1, -h * 0.45), base + Vector2(-w * 0.35, -h * 0.2), crack_col, 2.0)
			draw_line(base + Vector2(w * 0.25, -h * 0.8), base + Vector2(w * 0.05, -h * 0.5), crack_col, 2.0)
			draw_line(base + Vector2(w * 0.05, -h * 0.5), base + Vector2(w * 0.35, -h * 0.3), crack_col, 2.0)
			if crack >= 0.99:
				draw_circle(base + Vector2(0.0, -h * 0.32), w * 0.75, Color(1.0, 1.0, 0.8, 0.35))


func _ready() -> void:
	_build_ui()
	if ResourceLoader.exists(MUSIC_LAB):
		AudioManager.play_music_from_path(MUSIC_LAB, 2.0)
	_start_sequence()


func _build_ui() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 10
	add_child(_canvas)

	_lab_view = _LabView.new()
	_lab_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lab_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_lab_view)

	_flash_rect = ColorRect.new()
	_flash_rect.color = Color.WHITE
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.modulate.a = 0.0
	_canvas.add_child(_flash_rect)

	_subtitle = Label.new()
	_subtitle.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_subtitle.anchor_top = 1.0
	_subtitle.anchor_bottom = 1.0
	_subtitle.offset_top = -140.0
	_subtitle.offset_bottom = -60.0
	_subtitle.offset_left = -800.0
	_subtitle.offset_right = 800.0
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 30)
	_subtitle.add_theme_color_override("font_color", Color.WHITE)
	_subtitle.add_theme_color_override("font_outline_color", Color.BLACK)
	_subtitle.add_theme_constant_override("outline_size", 6)
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_subtitle)

	_skip_hint = Label.new()
	_skip_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_hint.anchor_top = 1.0
	_skip_hint.anchor_bottom = 1.0
	_skip_hint.offset_top = -48.0
	_skip_hint.offset_right = -32.0
	_skip_hint.text = "Пробел / Esc — пропустить"
	_skip_hint.add_theme_font_size_override("font_size", 18)
	_skip_hint.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.6))
	_skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_skip_hint)


func _set_subtitle(text: String) -> void:
	if is_instance_valid(_subtitle):
		_subtitle.text = text


func _set_crack(value: float) -> void:
	if is_instance_valid(_lab_view):
		_lab_view.crack = value


func _set_glow(value: float) -> void:
	if is_instance_valid(_lab_view):
		_lab_view.glow = value


func _set_alarm(value: float) -> void:
	if is_instance_valid(_lab_view):
		_lab_view.alarm = value


func _set_mutation(value: float) -> void:
	if is_instance_valid(_lab_view):
		_lab_view.mutation = value


func _shake(duration: float) -> void:
	_shake_time = maxf(_shake_time, duration)


func _play_sfx(path: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if ResourceLoader.exists(path):
		AudioManager.play_sfx_from_path(path, volume_db, pitch)


func _start_sequence() -> void:
	_tween = create_tween()
	# 1. Знакомство с лабораторией
	_tween.tween_callback(_set_subtitle.bind("Лаборатория Б-12. Ночь. Последняя смена перед каникулами."))
	_tween.tween_interval(3.5)
	# 2. Профессор начинает синтез
	_tween.tween_callback(_set_subtitle.bind("Профессор: Образец стабилен. Начинаем синтез."))
	_tween.tween_callback(_set_glow.bind(0.7))
	_tween.tween_interval(3.0)
	# 3. Колба трескается
	_tween.tween_callback(_set_subtitle.bind("Треск... Колба пошла трещинами!"))
	_tween.tween_callback(func() -> void:
		_play_sfx(SFX_GLASS, 4.0)
		_shake(1.2)
	)
	_tween.tween_method(_set_crack, 0.0, 0.6, 1.0)
	_tween.tween_interval(0.6)
	_tween.tween_method(_set_crack, 0.6, 1.0, 0.5)
	# 4. Вспышка
	_tween.tween_callback(func() -> void:
		_set_subtitle("Вспышка!")
		_play_sfx(SFX_FLASH, 6.0)
		_shake(1.5)
	)
	_tween.tween_property(_flash_rect, "modulate:a", 1.0, 0.08)
	_tween.tween_property(_flash_rect, "modulate:a", 0.0, 1.2)
	# 5. Тревога и мутация лаборантов
	_tween.tween_callback(func() -> void:
		_set_subtitle("Сирена! Образец вырвался наружу!")
		_play_sfx(SFX_ALARM, 2.0)
		_set_alarm(1.0)
	)
	_tween.tween_method(_set_mutation, 0.0, 1.0, 1.5)
	_tween.tween_interval(1.5)
	# 6. Лаборанты теряют человеческий облик
	_tween.tween_callback(_set_subtitle.bind("Лаборанты кричат... их тела меняются на глазах."))
	_tween.tween_interval(3.0)
	# 7. Темнота
	_tween.tween_callback(_set_subtitle.bind("Темнота."))
	_tween.tween_interval(1.5)
	_tween.tween_callback(_finish_cutscene)


func _process(delta: float) -> void:
	if _shake_time <= 0.0:
		return
	_shake_time -= delta
	if is_instance_valid(_lab_view):
		_lab_view.position = Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
	if _shake_time <= 0.0 and is_instance_valid(_lab_view):
		_lab_view.position = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if _finished:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish_cutscene()


func _finish_cutscene() -> void:
	if _finished:
		return
	_finished = true
	if _tween and _tween.is_valid():
		_tween.kill()
	GameManager.pending_awakening = true
	QuestManager.start_quest(&"awakening")
	SceneTransition.change_scene(MEDICAL_ROOM_SCENE)
