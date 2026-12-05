extends Area2D

const TEX_DOOR: Texture2D = preload("res://assets/sprites/furniture/door.png")
const TEX_DOOR_LOCKED: Texture2D = preload("res://assets/sprites/furniture/door_locked.png")

@export var target_scene: String = ""
@export var target_spawn_tag: String = ""
@export var door_label: String = "Дверь"
@export var is_locked: bool = false
@export var show_door_sprite: bool = false

var _player_in_range: bool = false
var _prompt_label: Label
var _door_sprite: Sprite2D

func _ready() -> void:
	add_to_group("door")
	_build_visual_if_needed()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh_prompt()
	call_deferred("_sync_initial_overlap")

func _sync_initial_overlap() -> void:
	if not is_inside_tree():
		return
	for body: Node2D in get_overlapping_bodies():
		if body.is_in_group("player"):
			_player_in_range = true
			_refresh_prompt()
			queue_redraw()
			break

func _build_visual_if_needed() -> void:
	_door_sprite = get_node_or_null("DoorSprite") as Sprite2D
	if _door_sprite == null:
		_door_sprite = Sprite2D.new()
		_door_sprite.name = "DoorSprite"
		_door_sprite.scale = Vector2(0.75, 0.75)
		_door_sprite.z_index = 3
		add_child(_door_sprite)

	_prompt_label = get_node_or_null("PromptLabel") as Label
	if _prompt_label == null:
		_prompt_label = Label.new()
		_prompt_label.name = "PromptLabel"
		_prompt_label.position = Vector2(-135, -52)
		_prompt_label.size = Vector2(270, 26)
		_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_prompt_label.z_index = 25
		_prompt_label.add_theme_font_size_override("font_size", 14)
		_prompt_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_prompt_label.add_theme_constant_override("outline_size", 4)
		add_child(_prompt_label)

	_update_visual_color()

func set_locked(locked: bool) -> void:
	is_locked = locked
	_update_visual_color()
	_refresh_prompt()

func _update_visual_color() -> void:
	if _door_sprite:
		if is_locked:
			_door_sprite.visible = true
			_door_sprite.texture = TEX_DOOR_LOCKED
		elif show_door_sprite:
			_door_sprite.visible = true
			_door_sprite.texture = TEX_DOOR
		else:
			_door_sprite.visible = false
	queue_redraw()

func _draw() -> void:
	if _player_in_range:
		var fill: Color = Color(1.0, 0.25, 0.25, 0.24) if is_locked else Color(1.0, 0.9, 0.45, 0.24)
		var border: Color = Color(1.0, 0.35, 0.35, 0.92) if is_locked else Color(1.0, 0.92, 0.55, 0.90)
		draw_rect(Rect2(-36, -26, 72, 52), fill, true)
		draw_rect(Rect2(-36, -26, 72, 52), border, false, 2.0)
	else:
		var idle_fill: Color = Color(1.0, 0.22, 0.22, 0.12) if is_locked else Color(1.0, 0.88, 0.45, 0.08)
		var idle_border: Color = Color(1.0, 0.35, 0.35, 0.45) if is_locked else Color(1.0, 0.90, 0.55, 0.32)
		draw_rect(Rect2(-32, -20, 64, 40), idle_fill, true)
		draw_rect(Rect2(-32, -20, 64, 40), idle_border, false, 1.5)

func _refresh_prompt() -> void:
	if not _prompt_label:
		return
	if is_locked:
		_prompt_label.text = "Заперто во время боя!"
		_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
	else:
		_prompt_label.text = "Нажмите E — %s" % door_label
		_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.65))
	_prompt_label.visible = _player_in_range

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

func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or get_tree().paused:
		return
	if event.is_action_pressed("interact"):
		_try_use_door()
		get_viewport().set_input_as_handled()

func _try_use_door() -> void:
	if is_locked:
		var gs_lock: Node = get_node_or_null("/root/GameState")
		if gs_lock and gs_lock.has_method("spawn_floating_text"):
			gs_lock.spawn_floating_text(global_position, "Дверь заблокирована!", Color(1.0, 0.35, 0.35))
		return

	if target_scene.is_empty():
		return

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("door_open", 0.04)

	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("transition_to_scene"):
		gs.transition_to_scene(target_scene, target_spawn_tag)
	else:
		get_tree().change_scene_to_file(target_scene)
