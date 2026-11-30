extends CanvasLayer

@export var slide_duration: float = 0.28
@export var offscreen_offset_y: float = 650.0
@export var main_menu_scene_path: String = "res://scenes/ui/main_menu.tscn"
@export var hover_color: Color = Color(0.65, 0.65, 0.65, 1.0)

@onready var dimmer: CanvasItem = $Dimmer
@onready var phone_root: Control = $PhoneRoot
@onready var icons_grid: GridContainer = $PhoneRoot/GridContainer

@onready var load_button: BaseButton = $PhoneRoot/GridContainer/Load
@onready var exit_button: BaseButton = $PhoneRoot/GridContainer/Exit
# Остальные кнопки из сетки можно дописать сюда, когда появится их логика:
# @onready var quest_button: BaseButton = $PhoneRoot/GridContainer/Quest
# @onready var email_button: BaseButton = $PhoneRoot/GridContainer/Email
# @onready var backpack_button: BaseButton = $PhoneRoot/GridContainer/Backpack
# @onready var map_button: BaseButton = $PhoneRoot/GridContainer/Map
# @onready var character_button: BaseButton = $PhoneRoot/GridContainer/Main_Character
# @onready var internet_button: BaseButton = $PhoneRoot/GridContainer/Internet
# @onready var settings_button: BaseButton = $PhoneRoot/GridContainer/Settings

var _is_open: bool = false
var _open_pos: Vector2
var _closed_pos: Vector2
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_open_pos = phone_root.position
	_closed_pos = _open_pos + Vector2(0.0, offscreen_offset_y)

	_is_open = false
	phone_root.position = _closed_pos
	phone_root.visible = false
	if dimmer:
		dimmer.modulate.a = 0.0
		dimmer.visible = false

	_connect_buttons()
	_setup_hover_effects()


func _connect_buttons() -> void:
	if load_button and not load_button.pressed.is_connected(_on_load_pressed):
		load_button.pressed.connect(_on_load_pressed)
	if exit_button and not exit_button.pressed.is_connected(_on_exit_pressed):
		exit_button.pressed.connect(_on_exit_pressed)


func _setup_hover_effects() -> void:
	if not icons_grid:
		return
	for child in icons_grid.get_children():
		if child is BaseButton:
			var btn := child as BaseButton
			if not btn.mouse_entered.is_connected(_on_button_hover_enter):
				btn.mouse_entered.connect(_on_button_hover_enter.bind(btn))
			if not btn.mouse_exited.is_connected(_on_button_hover_exit):
				btn.mouse_exited.connect(_on_button_hover_exit.bind(btn))


func _on_button_hover_enter(btn: BaseButton) -> void:
	btn.modulate = hover_color


func _on_button_hover_exit(btn: BaseButton) -> void:
	btn.modulate = Color.WHITE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		toggle_phone()
		get_viewport().set_input_as_handled()


func toggle_phone() -> void:
	if _is_open:
		close_phone()
	else:
		open_phone()


func open_phone() -> void:
	if _is_open:
		return
	_is_open = true
	get_tree().paused = true

	phone_root.visible = true
	phone_root.position = _closed_pos
	if dimmer:
		dimmer.visible = true

	if _tween and _tween.is_valid():
		_tween.kill()

	_tween = create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(phone_root, "position", _open_pos, slide_duration)\
		.set_trans(Tween.TRANS_CUBIC)\
		.set_ease(Tween.EASE_OUT)
	if dimmer:
		_tween.tween_property(dimmer, "modulate:a", 0.5, slide_duration)\
			.set_trans(Tween.TRANS_LINEAR)


func close_phone() -> void:
	if not _is_open:
		return
	_is_open = false

	if _tween and _tween.is_valid():
		_tween.kill()

	_tween = create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(phone_root, "position", _closed_pos, slide_duration * 0.8)\
		.set_trans(Tween.TRANS_CUBIC)\
		.set_ease(Tween.EASE_IN)
	if dimmer:
		_tween.tween_property(dimmer, "modulate:a", 0.0, slide_duration * 0.8)\
			.set_trans(Tween.TRANS_LINEAR)

	_tween.finished.connect(func() -> void:
		if not _is_open:
			phone_root.visible = false
			if dimmer:
				dimmer.visible = false
			get_tree().paused = false
	, CONNECT_ONE_SHOT)


func _on_load_pressed() -> void:
	# Подключи сюда свой менеджер загрузок/сохранений, когда будет готов
	close_phone()


func _on_exit_pressed() -> void:
	get_tree().paused = false
	if ResourceLoader.exists(main_menu_scene_path):
		get_tree().change_scene_to_file(main_menu_scene_path)
