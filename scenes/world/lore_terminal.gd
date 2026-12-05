extends Interactable

@export var lore_id: String = ""
@export var title_text: String = "Записка"
@export_multiline var body_text: String = "Текст записки..."
@export var xp_reward: int = 15
@export var show_sprite: bool = true
@export var wall_highlight_size: Vector2 = Vector2(72.0, 56.0)
@export var trigger_radius: float = 0.0

var _badge_label: Label
var _pulse_time: float = 0.0
var _inspected: bool = false
var _game_state: Node = null

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var col_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")

func _ready() -> void:
	if trigger_radius > 0.0 and col_shape and col_shape.shape is CircleShape2D:
		var circle_dup := (col_shape.shape as CircleShape2D).duplicate() as CircleShape2D
		circle_dup.radius = trigger_radius
		col_shape.shape = circle_dup

	super._ready()
	if sprite:
		sprite.visible = show_sprite

	_ensure_badge()
	_game_state = get_node_or_null("/root/GameState")
	_sync_inspected_state()

	if is_instance_valid(_game_state):
		if _game_state.has_signal("lore_changed") and not _game_state.lore_changed.is_connected(_sync_inspected_state):
			_game_state.lore_changed.connect(_sync_inspected_state)
		elif _game_state.has_signal("stats_changed") and not _game_state.stats_changed.is_connected(_sync_inspected_state):
			_game_state.stats_changed.connect(_sync_inspected_state)

func _exit_tree() -> void:
	if is_instance_valid(_game_state):
		if _game_state.has_signal("lore_changed") and _game_state.lore_changed.is_connected(_sync_inspected_state):
			_game_state.lore_changed.disconnect(_sync_inspected_state)
		if _game_state.has_signal("stats_changed") and _game_state.stats_changed.is_connected(_sync_inspected_state):
			_game_state.stats_changed.disconnect(_sync_inspected_state)

func _get_game_state() -> Node:
	if is_instance_valid(_game_state):
		return _game_state
	if not is_inside_tree():
		return null
	_game_state = get_node_or_null("/root/GameState")
	return _game_state

func _ensure_badge() -> void:
	_badge_label = get_node_or_null("InspectBadge") as Label
	if _badge_label == null:
		_badge_label = Label.new()
		_badge_label.name = "InspectBadge"
		_badge_label.position = Vector2(-14, -44)
		_badge_label.size = Vector2(28, 24)
		_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_badge_label.z_index = 24
		_badge_label.text = "!"
		_badge_label.add_theme_font_size_override("font_size", 18)
		_badge_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.25))
		_badge_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_badge_label.add_theme_constant_override("outline_size", 4)
		add_child(_badge_label)

func _sync_inspected_state() -> void:
	if not is_instance_valid(self) or is_queued_for_deletion() or not is_inside_tree():
		return
	var gs: Node = _get_game_state()
	_inspected = is_instance_valid(gs) and not lore_id.is_empty() and gs.has_method("is_lore_inspected") and gs.is_lore_inspected(lore_id)
	if is_instance_valid(_badge_label):
		_badge_label.visible = not _inspected and (not show_sprite or player_in_range)
	queue_redraw()

func _process(delta: float) -> void:
	if not show_sprite and not _inspected:
		_pulse_time += delta * 3.5
		if _badge_label:
			_badge_label.position.y = -44.0 + sin(_pulse_time * 1.4) * 2.5
		queue_redraw()

func _draw() -> void:
	if show_sprite:
		return
	var half: Vector2 = wall_highlight_size * 0.5
	var rect := Rect2(-half, wall_highlight_size)
	if player_in_range:
		draw_rect(rect, Color(1.0, 0.92, 0.45, 0.22), true)
		draw_rect(rect, Color(1.0, 0.94, 0.52, 0.95), false, 2.5)
	elif not _inspected:
		var pulse: float = 0.45 + 0.35 * sin(_pulse_time)
		draw_rect(rect, Color(0.45, 0.88, 1.0, 0.08 * pulse), true)
		draw_rect(rect, Color(1.0, 0.88, 0.32, 0.72 * pulse), false, 2.0)

func _on_interact(_player: Node2D) -> void:
	if not is_inside_tree():
		return
	var gs: Node = _get_game_state()
	if is_instance_valid(gs) and not lore_id.is_empty() and gs.has_method("register_lore_inspected"):
		if gs.register_lore_inspected(lore_id) and xp_reward > 0:
			gs.add_xp(xp_reward)
			if gs.has_method("spawn_floating_text"):
				gs.spawn_floating_text(global_position, "+%d XP (Изучено)" % xp_reward, Color(0.55, 0.92, 1.0))

	_sync_inspected_state()
	var dlg: Node = get_node_or_null("/root/DialogueUI")
	if is_instance_valid(dlg) and dlg.has_method("show_dialogue") and not dlg.visible:
		dlg.show_dialogue(title_text, body_text)
