extends Area2D

@export var highlight_fill: Color = Color(1.0, 0.92, 0.55, 0.18)
@export var highlight_border: Color = Color(1.0, 0.92, 0.55, 0.9)
@export var pulse_speed: float = 5.0
@export var max_distance: float = 160.0
@export var prompt_text: String = "Нажмите E для сохранения"

@onready var col_shape: CollisionShape2D = $CollisionShape2D

var _prompt_label: Label
var _hovered: bool = false
var _player_in_range: bool = false
var _pulse_t: float = 0.0
var _redraw_accum: float = 0.0

func _ready() -> void:
	collision_layer = 128
	collision_mask = 2
	input_pickable = true
	_ensure_prompt_label()
	_refresh_prompt()

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _ensure_prompt_label() -> void:
	_prompt_label = get_node_or_null("PromptLabel") as Label
	if _prompt_label == null:
		_prompt_label = Label.new()
		_prompt_label.name = "PromptLabel"
		add_child(_prompt_label)

	_prompt_label.text = prompt_text
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.z_index = 20
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78))
	_prompt_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_prompt_label.add_theme_constant_override("outline_size", 4)
	_prompt_label.add_theme_font_size_override("font_size", 14)

	var top_y: float = -48.0
	var center_x: float = 0.0
	if col_shape:
		center_x = col_shape.position.x
		if col_shape.shape is RectangleShape2D:
			var rect_shape: RectangleShape2D = col_shape.shape as RectangleShape2D
			top_y = col_shape.position.y - rect_shape.size.y * 0.5 - 28.0

	_prompt_label.size = Vector2(240.0, 24.0)
	_prompt_label.position = Vector2(center_x - 120.0, top_y)
	_prompt_label.visible = false

func _process(delta: float) -> void:
	var near: bool = _is_player_close()
	if near != _player_in_range:
		_player_in_range = near
		_refresh_prompt()

	var active: bool = _hovered or _player_in_range
	if active:
		_pulse_t += delta * pulse_speed
		_redraw_accum += delta
		if _redraw_accum >= 0.06:
			_redraw_accum = 0.0
			queue_redraw()
	elif _pulse_t != 0.0:
		_pulse_t = 0.0
		_redraw_accum = 0.0
		queue_redraw()

func _draw() -> void:
	if not (_hovered or _player_in_range):
		return
	if not col_shape or not (col_shape.shape is RectangleShape2D):
		return

	var rect_shape: RectangleShape2D = col_shape.shape as RectangleShape2D
	var half: Vector2 = rect_shape.size * 0.5
	var rect: Rect2 = Rect2(col_shape.position - half, rect_shape.size)

	var wave: float = 0.75 + 0.25 * sin(_pulse_t)
	var fill: Color = highlight_fill
	fill.a *= wave
	var border: Color = highlight_border
	border.a *= wave

	draw_rect(rect, fill, true)
	draw_rect(rect.grow(1.5), border, false, 1.5)

func _on_mouse_entered() -> void:
	_hovered = true
	_refresh_prompt()
	queue_redraw()

func _on_mouse_exited() -> void:
	_hovered = false
	_refresh_prompt()
	queue_redraw()

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_in_range = true
		_refresh_prompt()
		queue_redraw()

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
		_refresh_prompt()
		queue_redraw()

func _refresh_prompt() -> void:
	if _prompt_label:
		_prompt_label.text = prompt_text
		_prompt_label.visible = _hovered or _player_in_range

func _is_player_close() -> bool:
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if not player:
		return false
	var target_pos: Vector2 = col_shape.global_position if col_shape else global_position
	return target_pos.distance_squared_to(player.global_position) <= max_distance * max_distance

func _can_save() -> bool:
	if get_tree().paused:
		return false
	return _is_player_close()

func _input_event(_viewport: Viewport, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _can_save():
			_open_slots()
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not _can_save():
		return
	var pressed_key: bool = event.is_action_pressed("ui_accept") or (
		event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E
	)
	if pressed_key:
		_open_slots()
		get_viewport().set_input_as_handled()

func _find_slots_menu() -> Node:
	var node: Node = self
	while node != null:
		var found: Node = node.get_node_or_null("SaveSlotsMenus")
		if found == null:
			found = node.get_node_or_null("SaveSlotsMenu")
		if found != null:
			return found
		node = node.get_parent()

	var scene_root: Node = get_tree().current_scene
	if scene_root:
		var matches: Array[Node] = scene_root.find_children("SaveSlotsMenus", "", true, false)
		if matches.is_empty():
			matches = scene_root.find_children("SaveSlotsMenu", "", true, false)
		if not matches.is_empty():
			return matches[0]
	return null

func _open_slots() -> void:
	var slots_menu: Node = _find_slots_menu()
	if slots_menu and slots_menu.has_method("open_save_menu"):
		slots_menu.open_save_menu()
	else:
		push_warning("SaveComputerZone: узел SaveSlotsMenus/SaveSlotsMenu не найден.")
