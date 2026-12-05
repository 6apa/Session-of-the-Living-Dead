class_name Interactable
extends Area2D

@export var prompt_text: String = "Нажмите E — Осмотреть"
@export var prompt_offset_y: float = -54.0
@export var highlight_color: Color = Color(1.0, 0.92, 0.55, 0.85)
@export var one_time_only: bool = false

var player_in_range: bool = false
var is_used: bool = false
var _prompt_label: Label

func _ready() -> void:
	collision_layer = 128
	collision_mask = 2
	monitoring = true
	monitorable = false
	_ensure_prompt_label()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh_prompt()

func _ensure_prompt_label() -> void:
	_prompt_label = get_node_or_null("PromptLabel") as Label
	if _prompt_label == null:
		_prompt_label = Label.new()
		_prompt_label.name = "PromptLabel"
		_prompt_label.position = Vector2(-150.0, prompt_offset_y)
		_prompt_label.size = Vector2(300.0, 26.0)
		_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_prompt_label.z_index = 26
		_prompt_label.add_theme_font_size_override("font_size", 14)
		_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.65))
		_prompt_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_prompt_label.add_theme_constant_override("outline_size", 4)
		add_child(_prompt_label)

func _refresh_prompt() -> void:
	if not _prompt_label:
		return
	_prompt_label.text = prompt_text
	_prompt_label.visible = player_in_range and not (one_time_only and is_used)
	var spr: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	if spr:
		spr.modulate = Color(1.18, 1.15, 1.02, 1.0) if (player_in_range and not (one_time_only and is_used)) else Color.WHITE

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		_refresh_prompt()

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		_refresh_prompt()

func _unhandled_input(event: InputEvent) -> void:
	if not player_in_range or get_tree().paused:
		return
	if one_time_only and is_used:
		return
	if event.is_action_pressed("interact"):
		var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		_on_interact(player)
		get_viewport().set_input_as_handled()

func _on_interact(_player: Node2D) -> void:
	pass
