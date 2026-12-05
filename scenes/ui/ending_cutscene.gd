extends CanvasLayer

## Полноценная кинематографическая катсцена для каждого из 4 финалов игры.
## Включает анимацию камеры/иллюстрации, полосы letterbox, печатный текст,
## звуковое сопровождение и защиту от наложения триггеров.

signal cutscene_finished(ending_id: String)

const CUTSCENE_DATA := {
	"secret": {
		"title": "ЭПИЛОГ: ПОЛНАЯ ЭВАКУАЦИЯ",
		"image": "res://assets/ui/cutscenes/ending_secret.png",
		"accent": Color(0.42, 1.0, 0.88),
		"music": "victory",
		"slides": [
			{
				"speaker": "Охранник Сергей",
				"text": "Канистра залита, ключ повернулся! Двигатель старого ПАЗика ревёт, разгоняя утренний туман!",
				"sfx": "generator_start",
				"zoom_from": 1.04, "zoom_to": 1.12,
				"pan_from": Vector2(-24.0, 8.0), "pan_to": Vector2(0.0, -4.0),
				"shake": 6.0, "flash": 0.45, "tint": Color(0.12, 0.24, 0.28, 0.14)
			},
			{
				"speaker": "Двор университета",
				"text": "Яркие фары пронзают баррикады! Орда несётся за автобусом, но тяжёлая машина прорывает заслон!",
				"sfx": "slam",
				"zoom_from": 1.10, "zoom_to": 1.18,
				"pan_from": Vector2(18.0, 4.0), "pan_to": Vector2(-18.0, -6.0),
				"shake": 8.0, "flash": 0.55, "tint": Color(0.25, 0.18, 0.08, 0.16)
			},
			{
				"speaker": "Отличница Лена и Староста Антон",
				"text": "В салоне все — Врач, Михалыч, Люда, Вова, Максим и профессор Соколов. Мы не бросили ни одного человека!",
				"sfx": "radio_signal",
				"zoom_from": 1.06, "zoom_to": 1.13,
				"pan_from": Vector2(-12.0, -8.0), "pan_to": Vector2(16.0, 4.0),
				"shake": 1.5, "flash": 0.15, "tint": Color(0.06, 0.18, 0.22, 0.10)
			},
			{
				"speaker": "Рация спасателей",
				"text": "«Борт Сессия-1», видим ваши огни на проспекте! Бронетранспортёры МЧС уже открывают для вас коридор!",
				"sfx": "heal",
				"zoom_from": 1.08, "zoom_to": 1.02,
				"pan_from": Vector2(10.0, 6.0), "pan_to": Vector2(0.0, 0.0),
				"shake": 0.0, "flash": 0.35, "tint": Color(0.18, 0.34, 0.30, 0.08)
			},
			{
				"speaker": "Студент",
				"text": "Зачётка осталась за спиной, город просыпается от кошмара. Главный экзамен жизни сдан на отлично.",
				"sfx": "coin_buy",
				"zoom_from": 1.02, "zoom_to": 1.10,
				"pan_from": Vector2(0.0, 0.0), "pan_to": Vector2(-10.0, -10.0),
				"shake": 0.0, "flash": 0.15, "tint": Color(0.10, 0.26, 0.24, 0.06)
			}
		]
	},
	"true": {
		"title": "ЭПИЛОГ: СПАСЕНИЕ КОРПУСА",
		"image": "res://assets/ui/cutscenes/ending_true.png",
		"accent": Color(0.45, 1.0, 0.68),
		"music": "victory",
		"slides": [
			{
				"speaker": "Врач",
				"text": "Печать с моей подписью и полевые отчёты приняты системой безопасности — главный карантинный шлюз разблокирован!",
				"sfx": "door_open",
				"zoom_from": 1.04, "zoom_to": 1.12,
				"pan_from": Vector2(-18.0, 6.0), "pan_to": Vector2(6.0, -4.0),
				"shake": 3.0, "flash": 0.35, "tint": Color(0.08, 0.24, 0.14, 0.14)
			},
			{
				"speaker": "Первый этаж",
				"text": "Тяжёлые створки разъезжаются со скрежетом, впуская в тёмный холл чистый золотой свет рассвета.",
				"sfx": "generator_start",
				"zoom_from": 1.10, "zoom_to": 1.04,
				"pan_from": Vector2(16.0, -4.0), "pan_to": Vector2(-8.0, 4.0),
				"shake": 2.0, "flash": 0.50, "tint": Color(0.24, 0.30, 0.14, 0.10)
			},
			{
				"speaker": "Староста Антон",
				"text": "Смотрите, горизонт чист! Все, кто укрылся в медпункте и столовой, выходят наружу целыми и невредимыми!",
				"sfx": "heal",
				"zoom_from": 1.05, "zoom_to": 1.14,
				"pan_from": Vector2(-10.0, 8.0), "pan_to": Vector2(14.0, -6.0),
				"shake": 0.0, "flash": 0.20, "tint": Color(0.10, 0.22, 0.16, 0.08)
			},
			{
				"speaker": "Профессор Соколов",
				"text": "Мутация остановлена в очаге, а штампы деканата потеряли власть. Мы сумели отстоять корпус своими руками.",
				"sfx": "radio_signal",
				"zoom_from": 1.08, "zoom_to": 1.15,
				"pan_from": Vector2(12.0, 6.0), "pan_to": Vector2(-6.0, -8.0),
				"shake": 0.0, "flash": 0.0, "tint": Color(0.08, 0.20, 0.14, 0.10)
			},
			{
				"speaker": "Деканат",
				"text": "После такой ночи пересдачу отменили официально — всему выжившему курсу выставлен зачёт автоматом.",
				"sfx": "coin_buy",
				"zoom_from": 1.02, "zoom_to": 1.09,
				"pan_from": Vector2(0.0, 0.0), "pan_to": Vector2(0.0, -10.0),
				"shake": 0.0, "flash": 0.25, "tint": Color(0.12, 0.28, 0.18, 0.06)
			}
		]
	},
	"standard": {
		"title": "ЭПИЛОГ: ОДИНОЧНЫЙ ПРОРЫВ",
		"image": "res://assets/ui/cutscenes/ending_standard.png",
		"accent": Color(0.55, 0.88, 1.0),
		"music": "calm",
		"slides": [
			{
				"speaker": "Кабинет профессора",
				"text": "Массивный замок щёлкнул. Сжимая Ключ выхода в окровавленной ладони, вы толкнули тяжёлую дверь...",
				"sfx": "door_open",
				"zoom_from": 1.05, "zoom_to": 1.13,
				"pan_from": Vector2(-14.0, 6.0), "pan_to": Vector2(10.0, -6.0),
				"shake": 3.5, "flash": 0.30, "tint": Color(0.10, 0.16, 0.28, 0.16)
			},
			{
				"speaker": "Внутренний голос",
				"text": "Холодный предрассветный ветер бьёт в лицо. Впервые за всю ночь вокруг нет рычания и запаха гнили.",
				"sfx": "flashlight_click",
				"zoom_from": 1.08, "zoom_to": 1.03,
				"pan_from": Vector2(16.0, -6.0), "pan_to": Vector2(-8.0, 4.0),
				"shake": 0.0, "flash": 0.18, "tint": Color(0.08, 0.14, 0.26, 0.14)
			},
			{
				"speaker": "Рация вдалеке",
				"text": "Позади в тёмных окнах корпуса всё ещё мерцают редкие фонари — там остались люди, ждущие подмоги.",
				"sfx": "radio_signal",
				"zoom_from": 1.04, "zoom_to": 1.14,
				"pan_from": Vector2(-8.0, -4.0), "pan_to": Vector2(12.0, 6.0),
				"shake": 1.5, "flash": 0.0, "tint": Color(0.06, 0.12, 0.24, 0.18)
			},
			{
				"speaker": "Двор",
				"text": "Сирены скорой помощи слышатся на соседней улице. Вы выжили, но побег оказался лишь половиной пути.",
				"sfx": "footstep",
				"zoom_from": 1.06, "zoom_to": 1.12,
				"pan_from": Vector2(8.0, 4.0), "pan_to": Vector2(-12.0, -4.0),
				"shake": 0.0, "flash": 0.12, "tint": Color(0.08, 0.14, 0.22, 0.14)
			},
			{
				"speaker": "Студент",
				"text": "Эта ночь позади, но главная битва за университет и незакрытые хвосты ещё не закончена.",
				"sfx": "hurt",
				"zoom_from": 1.02, "zoom_to": 1.09,
				"pan_from": Vector2(0.0, 0.0), "pan_to": Vector2(-8.0, -8.0),
				"shake": 0.0, "flash": 0.0, "tint": Color(0.06, 0.10, 0.20, 0.12)
			}
		]
	},
	"dark": {
		"title": "ЭПИЛОГ: ЦЕНА ДИПЛОМА",
		"image": "res://assets/ui/cutscenes/ending_dark.png",
		"accent": Color(0.95, 0.35, 0.55),
		"music": "basement",
		"slides": [
			{
				"speaker": "Профессорская",
				"text": "Журналы заражения вспыхнули в металлической корзине. Огонь быстро слизал имена пропавших студентов.",
				"sfx": "slam",
				"zoom_from": 1.04, "zoom_to": 1.14,
				"pan_from": Vector2(-18.0, 8.0), "pan_to": Vector2(12.0, -6.0),
				"shake": 5.5, "flash": 0.45, "tint": Color(0.28, 0.04, 0.10, 0.20)
			},
			{
				"speaker": "Зачётная книжка",
				"text": "На последней странице теперь красуется свежая, жирная красная печать: «ЗАЧТЕНО».",
				"sfx": "coin_buy",
				"zoom_from": 1.12, "zoom_to": 1.20,
				"pan_from": Vector2(14.0, -6.0), "pan_to": Vector2(-10.0, 6.0),
				"shake": 4.0, "flash": 0.35, "tint": Color(0.32, 0.04, 0.12, 0.22)
			},
			{
				"speaker": "Служебный выход",
				"text": "Тяжёлые магнитные замки захлопнулись за вашей спиной с глухим ударом, отрезая корпус от внешнего мира.",
				"sfx": "zombie_aggro",
				"zoom_from": 1.08, "zoom_to": 1.15,
				"pan_from": Vector2(-10.0, -6.0), "pan_to": Vector2(14.0, 4.0),
				"shake": 6.5, "flash": 0.25, "tint": Color(0.22, 0.02, 0.08, 0.26)
			},
			{
				"speaker": "Коридор позади",
				"text": "Из-за армированного стекла раздаются глухие удары рук и отчаянные крики тех, кому вы закрыли дорогу.",
				"sfx": "boss_roar",
				"zoom_from": 1.06, "zoom_to": 1.16,
				"pan_from": Vector2(8.0, 6.0), "pan_to": Vector2(-14.0, -6.0),
				"shake": 5.0, "flash": 0.18, "tint": Color(0.26, 0.02, 0.10, 0.28)
			},
			{
				"speaker": "Тишина",
				"text": "Диплом спасён. Но с этой красной печатью вы больше никогда не выйдете из своего кошмара.",
				"sfx": "boss_attack",
				"zoom_from": 1.04, "zoom_to": 1.12,
				"pan_from": Vector2(0.0, 0.0), "pan_to": Vector2(0.0, -10.0),
				"shake": 2.0, "flash": 0.10, "tint": Color(0.18, 0.02, 0.06, 0.30)
			}
		]
	}
}

var _backdrop: ColorRect
var _art_holder: Control
var _art_rect: TextureRect
var _tint_rect: ColorRect
var _vignette: ColorRect
var _particles: CPUParticles2D
var _flash_rect: ColorRect
var _top_bar: ColorRect
var _top_bar_line: ColorRect
var _bottom_bar: ColorRect
var _bottom_bar_line: ColorRect
var _title_lbl: Label
var _speaker_lbl: Label
var _text_lbl: Label
var _slide_counter_lbl: Label
var _hint_lbl: Label
var _skip_btn: Button

var _is_playing: bool = false
var _current_ending_id: String = ""
var _slides: Array = []
var _slide_idx: int = 0
var _full_text: String = ""
var _typing: bool = false
var _type_tween: Tween = null
var _cam_tween: Tween = null
var _shake_tween: Tween = null
var _fade_rect: ColorRect = null

func _ready() -> void:
	layer = 112
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	hide()

func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.02, 0.03, 1.0)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_gui_input)
	add_child(_backdrop)

	_art_holder = Control.new()
	_art_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art_holder.clip_contents = true
	_art_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art_holder)

	_art_rect = TextureRect.new()
	_art_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_holder.add_child(_art_rect)

	_tint_rect = ColorRect.new()
	_tint_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tint_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_holder.add_child(_tint_rect)

	_particles = CPUParticles2D.new()
	_particles.amount = 36
	_particles.lifetime = 4.2
	_particles.preprocess = 1.5
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_particles.emission_rect_extents = Vector2(640.0, 320.0)
	_particles.direction = Vector2(-0.3, -1.0)
	_particles.spread = 35.0
	_particles.gravity = Vector2(-6.0, -14.0)
	_particles.initial_velocity_min = 12.0
	_particles.initial_velocity_max = 38.0
	_particles.scale_amount_min = 1.8
	_particles.scale_amount_max = 4.2
	_particles.color = Color(1.0, 0.85, 0.55, 0.55)
	_art_holder.add_child(_particles)

	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.color = Color(0.0, 0.0, 0.0, 0.28)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vignette)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	# Кинематографические полосы (letterbox)
	_top_bar = ColorRect.new()
	_top_bar.color = Color(0.02, 0.02, 0.03, 0.96)
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_bottom = 66.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_bar)

	_top_bar_line = ColorRect.new()
	_top_bar_line.color = Color(0.45, 0.9, 0.8, 0.6)
	_top_bar_line.anchor_left = 0.0
	_top_bar_line.anchor_right = 1.0
	_top_bar_line.anchor_top = 1.0
	_top_bar_line.anchor_bottom = 1.0
	_top_bar_line.offset_top = -2.0
	_top_bar_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(_top_bar_line)

	_title_lbl = Label.new()
	_title_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.48))
	_top_bar.add_child(_title_lbl)

	_skip_btn = Button.new()
	_skip_btn.text = "Пропустить [Esc]"
	_skip_btn.anchor_left = 1.0
	_skip_btn.anchor_right = 1.0
	_skip_btn.anchor_top = 0.5
	_skip_btn.anchor_bottom = 0.5
	_skip_btn.offset_left = -168.0
	_skip_btn.offset_right = -18.0
	_skip_btn.offset_top = -17.0
	_skip_btn.offset_bottom = 17.0
	_skip_btn.pressed.connect(_finish_cutscene)
	_top_bar.add_child(_skip_btn)

	_bottom_bar = ColorRect.new()
	_bottom_bar.color = Color(0.02, 0.02, 0.04, 0.94)
	_bottom_bar.anchor_left = 0.0
	_bottom_bar.anchor_right = 1.0
	_bottom_bar.anchor_top = 1.0
	_bottom_bar.anchor_bottom = 1.0
	_bottom_bar.offset_top = -176.0
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom_bar)

	_bottom_bar_line = ColorRect.new()
	_bottom_bar_line.color = Color(0.45, 0.9, 0.8, 0.6)
	_bottom_bar_line.anchor_left = 0.0
	_bottom_bar_line.anchor_right = 1.0
	_bottom_bar_line.anchor_top = 0.0
	_bottom_bar_line.anchor_bottom = 0.0
	_bottom_bar_line.offset_bottom = 2.0
	_bottom_bar_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_bar.add_child(_bottom_bar_line)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 14)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_bar.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_size_override("font_size", 19)
	_speaker_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	vbox.add_child(_speaker_lbl)

	_text_lbl = Label.new()
	_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.add_theme_font_size_override("font_size", 21)
	_text_lbl.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98))
	vbox.add_child(_text_lbl)

	var footer_row := HBoxContainer.new()
	footer_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(footer_row)

	_slide_counter_lbl = Label.new()
	_slide_counter_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slide_counter_lbl.text = "КАДР 1 / 5"
	_slide_counter_lbl.add_theme_font_size_override("font_size", 13)
	_slide_counter_lbl.add_theme_color_override("font_color", Color(0.68, 0.76, 0.88, 0.9))
	footer_row.add_child(_slide_counter_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_lbl.text = "[Пробел / E / Клик — продолжить]"
	_hint_lbl.add_theme_font_size_override("font_size", 13)
	_hint_lbl.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86, 0.85))
	footer_row.add_child(_hint_lbl)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)

func is_playing() -> bool:
	return _is_playing

func play_ending(ending_id: String) -> void:
	if _is_playing:
		return
	_is_playing = true
	_current_ending_id = ending_id if CUTSCENE_DATA.has(ending_id) else "standard"
	var data: Dictionary = CUTSCENE_DATA[_current_ending_id]

	_title_lbl.text = str(data.get("title", "ЭПИЛОГ"))
	var accent: Color = data.get("accent", Color(1.0, 0.88, 0.42)) as Color
	_title_lbl.add_theme_color_override("font_color", accent)
	_speaker_lbl.add_theme_color_override("font_color", accent)
	_top_bar_line.color = Color(accent.r, accent.g, accent.b, 0.65)
	_bottom_bar_line.color = Color(accent.r, accent.g, accent.b, 0.65)
	_particles.position = get_viewport().get_visible_rect().size * 0.5
	_particles.color = Color(accent.r, accent.g, accent.b, 0.55)
	_particles.emitting = true

	var img_path: String = str(data.get("image", ""))
	if not img_path.is_empty() and ResourceLoader.exists(img_path):
		_art_rect.texture = load(img_path) as Texture2D

	var audio: Node = get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio) and audio.has_method("play_music"):
		audio.play_music(str(data.get("music", "calm")), 0.7)

	_slides = (data.get("slides", []) as Array).duplicate(true)
	_slide_idx = 0

	show()
	get_tree().paused = true

	# Выезд кинематографических полос и плавное появление из затемнения
	_top_bar.position.y = -72.0
	var bar_tw := create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	bar_tw.tween_property(_top_bar, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_bottom_bar.position.y += 60.0
	bar_tw.tween_property(_bottom_bar, "position:y", _bottom_bar.position.y - 60.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_fade_rect.color.a = 1.0
	var f_tw: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	f_tw.tween_property(_fade_rect, "color:a", 0.0, 0.65)

	_show_slide(0)

func _animate_slide_camera(slide: Dictionary) -> void:
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()
	_art_rect.pivot_offset = get_viewport().get_visible_rect().size * 0.5
	var z_from: float = float(slide.get("zoom_from", 1.04))
	var z_to: float = float(slide.get("zoom_to", 1.12))
	var p_from: Vector2 = slide.get("pan_from", Vector2.ZERO) as Vector2
	var p_to: Vector2 = slide.get("pan_to", Vector2(-14.0, -6.0)) as Vector2

	_art_rect.scale = Vector2(z_from, z_from)
	_art_rect.position = p_from
	_cam_tween = create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_cam_tween.tween_property(_art_rect, "scale", Vector2(z_to, z_to), 7.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_property(_art_rect, "position", p_to, 7.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var shake_amt: float = float(slide.get("shake", 0.0))
	if shake_amt > 0.1:
		if _shake_tween and _shake_tween.is_valid():
			_shake_tween.kill()
		_art_holder.position = Vector2.ZERO
		_shake_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		for _i in range(6):
			var off := Vector2(randf_range(-shake_amt, shake_amt), randf_range(-shake_amt * 0.65, shake_amt * 0.65))
			_shake_tween.tween_property(_art_holder, "position", off, 0.045)
			shake_amt *= 0.72
		_shake_tween.tween_property(_art_holder, "position", Vector2.ZERO, 0.06)

func _show_slide(idx: int) -> void:
	if idx < 0 or idx >= _slides.size():
		_finish_cutscene()
		return
	_slide_idx = idx
	var slide: Dictionary = _slides[idx]
	_speaker_lbl.text = str(slide.get("speaker", ""))
	if _slide_counter_lbl:
		_slide_counter_lbl.text = "КАДР %d / %d" % [idx + 1, _slides.size()]
	_full_text = str(slide.get("text", ""))
	_text_lbl.text = _full_text
	_text_lbl.visible_ratio = 0.0
	_typing = true

	var tint: Color = slide.get("tint", Color(0.0, 0.0, 0.0, 0.1)) as Color
	if _tint_rect:
		var t_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		t_tw.tween_property(_tint_rect, "color", tint, 0.45)

	var flash_a: float = float(slide.get("flash", 0.0))
	if flash_a > 0.01 and _flash_rect:
		_flash_rect.color = Color(1.0, 0.98, 0.92, clampf(flash_a, 0.0, 0.75))
		var fl_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fl_tw.tween_property(_flash_rect, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_animate_slide_camera(slide)

	var sfx_name: String = str(slide.get("sfx", ""))
	if not sfx_name.is_empty():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if is_instance_valid(audio) and audio.has_method("play_sfx"):
			audio.play_sfx(sfx_name, 0.04)

	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	var dur: float = clampf(float(_full_text.length()) * 0.022, 0.6, 2.4)
	_type_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_type_tween.tween_property(_text_lbl, "visible_ratio", 1.0, dur)
	_type_tween.tween_callback(func() -> void:
		_typing = false
	)

func _advance_or_complete() -> void:
	if not _is_playing:
		return
	if _typing:
		if _type_tween and _type_tween.is_valid():
			_type_tween.kill()
		_text_lbl.visible_ratio = 1.0
		_typing = false
	else:
		_show_slide(_slide_idx + 1)

func _finish_cutscene() -> void:
	if not _is_playing:
		return
	_is_playing = false
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	if _cam_tween and _cam_tween.is_valid():
		_cam_tween.kill()
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	if _particles:
		_particles.emitting = false
	hide()
	cutscene_finished.emit(_current_ending_id)

func _on_gui_input(event: InputEvent) -> void:
	if not _is_playing:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance_or_complete()
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if not _is_playing or not visible:
		return
	var is_esc: bool = event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)
	if is_esc:
		_finish_cutscene()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("dash") or event.is_action_pressed("ui_accept"):
		_advance_or_complete()
		get_viewport().set_input_as_handled()
