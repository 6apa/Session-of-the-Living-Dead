extends Node
## Плавные переходы между локациями: затемнение, смена сцены, точка входа игрока.
## Autoload с именем SceneTransition.

signal transition_started(target_scene: String)
signal transition_finished()

@export var fade_color: Color = Color.BLACK
@export var fade_in_time: float = 0.45
@export var fade_out_time: float = 0.45

const PLAYER_SCENE := "res://scenes/entities/player/player.tscn"

var _layer: CanvasLayer
var _fade_rect: ColorRect
var _busy: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.name = "SceneTransitionLayer"
	_layer.layer = 100
	add_child(_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.color = fade_color
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.modulate.a = 0.0
	_layer.add_child(_fade_rect)

func is_busy() -> bool:
	return _busy

## Плавно затемнить экран (a = 0 прозрачно, a = 1 чёрный).
func fade_to(alpha: float, duration: float = -1.0) -> void:
	var dur: float = fade_in_time if duration < 0.0 else duration
	if dur <= 0.0:
		_fade_rect.modulate.a = alpha
		return
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_fade_rect, "modulate:a", alpha, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished

## Переход на другую сцену с плавным затемнением.
func change_scene(scene_path: String, spawn_name: String = "", save_before: bool = false, save_slot: int = 1) -> void:
	if _busy:
		return
	if not ResourceLoader.exists(scene_path):
		push_error("SceneTransition: сцена не найдена: %s" % scene_path)
		return
	_busy = true
	transition_started.emit(scene_path)

	await fade_to(1.0, fade_in_time)

	if save_before:
		SaveManager.save_to_slot(save_slot)

	get_tree().paused = false
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("SceneTransition: ошибка смены сцены (%s)" % err)
		_busy = false
		await fade_to(0.0, fade_out_time)
		return

	# Ждём один кадр, чтобы сцена создалась, затем расставляем игрока.
	await get_tree().process_frame
	await get_tree().process_frame

	if spawn_name != "":
		_move_player_to_spawn(spawn_name)

	await fade_to(0.0, fade_out_time)
	_busy = false
	transition_finished.emit()

## Мгновенная смена сцены без анимации (для загрузки сейва).
func change_scene_instant(scene_path: String) -> void:
	if not ResourceLoader.exists(scene_path):
		push_error("SceneTransition: сцена не найдена: %s" % scene_path)
		return
	_fade_rect.modulate.a = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	await get_tree().process_frame
	await fade_to(0.0, fade_out_time)

func _move_player_to_spawn(spawn_name: String) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var spawn: Node = scene.get_node_or_null(spawn_name)
	var player: Node = scene.get_node_or_null("Player")
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if spawn is Node2D and player is Node2D:
		(player as Node2D).global_position = (spawn as Node2D).global_position

## Показать/скрыть мгновенную подсказку-затемнение (используется дверьми).
func flash(color: Color, duration: float = 0.12) -> void:
	_fade_rect.color = color
	await fade_to(1.0, duration)
	await fade_to(0.0, duration)
	_fade_rect.color = fade_color
