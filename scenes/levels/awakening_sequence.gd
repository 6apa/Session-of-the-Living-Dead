extends Node
## Пробуждение в медпункте после катсцены: фокус камеры, субтитры, стартовый квест.
## Срабатывает один раз, если GameManager.pending_awakening == true.

const SUBTITLE_TIME := 2.8

var _subtitle: Label
var _running: bool = false


func _ready() -> void:
	if not GameManager.pending_awakening:
		return
	GameManager.pending_awakening = false
	_running = true
	_build_subtitle()
	_run_sequence()


func _build_subtitle() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 20
	add_child(canvas)

	_subtitle = Label.new()
	_subtitle.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_subtitle.anchor_top = 1.0
	_subtitle.anchor_bottom = 1.0
	_subtitle.offset_top = -160.0
	_subtitle.offset_bottom = -80.0
	_subtitle.offset_left = -800.0
	_subtitle.offset_right = 800.0
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 28)
	_subtitle.add_theme_color_override("font_color", Color.WHITE)
	_subtitle.add_theme_color_override("font_outline_color", Color.BLACK)
	_subtitle.add_theme_constant_override("outline_size", 6)
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_subtitle)


func _set_subtitle(text: String) -> void:
	if is_instance_valid(_subtitle):
		_subtitle.text = text


func _get_player_camera() -> Camera2D:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return null
	return player.get_node_or_null("Camera2D") as Camera2D


func _run_sequence() -> void:
	# Гасим музыку катсцены
	AudioManager.stop_music(2.0)

	var camera := _get_player_camera()
	if camera != null:
		var start_zoom := camera.zoom
		camera.zoom = start_zoom * 1.8
		var zoom_tween := create_tween()
		zoom_tween.tween_property(camera, "zoom", start_zoom, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(1.0).timeout
	_set_subtitle("...")
	await get_tree().create_timer(SUBTITLE_TIME * 0.6).timeout
	_set_subtitle("Ты приходишь в себя на койке медпункта.")
	await get_tree().create_timer(SUBTITLE_TIME).timeout
	_set_subtitle("Голова раскалывается. Что произошло в лаборатории?")
	await get_tree().create_timer(SUBTITLE_TIME).timeout
	_set_subtitle("Нужно поговорить с врачом.")

	# Стартовый квест: поговорить с врачом (выполнится через notify_talked в диалоге)
	QuestManager.start_quest(&"awakening")

	await get_tree().create_timer(SUBTITLE_TIME).timeout
	_set_subtitle("")
	if is_instance_valid(_subtitle):
		_subtitle.get_parent().queue_free()
	_running = false
