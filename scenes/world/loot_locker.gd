extends StaticBody2D

const TEX_LOCKER: Texture2D = preload("res://assets/sprites/props/locker.png")
const TEX_LOCKER_OPEN: Texture2D = preload("res://assets/sprites/props/locker_open.png")

@export var loot_id: String = ""
@export var reward_currency: int = 20
@export var reward_medkits: int = 0
@export var reward_bandages: int = 1
@export var show_sprite: bool = true

var _opened: bool = false
var _player_in_range: bool = false

@onready var interact_area: Area2D = get_node_or_null("InteractArea")
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var shadow: Polygon2D = get_node_or_null("Shadow")
@onready var body_col: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var prompt_label: Label = get_node_or_null("PromptLabel")

func _ready() -> void:
	if loot_id.is_empty():
		var scene_root: Node = get_tree().current_scene
		var scene_tag: String = scene_root.scene_file_path if scene_root else "room"
		loot_id = "%s::%s" % [scene_tag, name]

	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("is_looted") and gs.is_looted(loot_id):
		_opened = true

	if sprite:
		sprite.visible = show_sprite
	if shadow:
		shadow.visible = show_sprite
	if body_col and not show_sprite:
		body_col.set_deferred("disabled", true)

	if interact_area:
		interact_area.body_entered.connect(_on_body_entered)
		interact_area.body_exited.connect(_on_body_exited)

	_refresh_visual()

func _refresh_visual() -> void:
	if sprite and show_sprite:
		sprite.texture = TEX_LOCKER_OPEN if _opened else TEX_LOCKER
	if prompt_label:
		prompt_label.text = "Обыскано" if _opened else "Нажмите E — Обыскать шкафчик"
		prompt_label.visible = _player_in_range and not _opened
	queue_redraw()

func _draw() -> void:
	if not show_sprite and _player_in_range and not _opened:
		draw_rect(Rect2(-26, -34, 52, 68), Color(1.0, 0.92, 0.55, 0.16), true)
		draw_rect(Rect2(-26, -34, 52, 68), Color(1.0, 0.92, 0.55, 0.78), false, 2.0)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_in_range = true
		_refresh_visual()

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
		_refresh_visual()

func _unhandled_input(event: InputEvent) -> void:
	if _opened or not _player_in_range or get_tree().paused:
		return
	if event.is_action_pressed("interact"):
		_open_locker()
		get_viewport().set_input_as_handled()

func _open_locker() -> void:
	_opened = true
	var gs: Node = get_node_or_null("/root/GameState")
	var audio: Node = get_node_or_null("/root/AudioManager")

	var msg_parts: Array[String] = []
	if gs:
		gs.register_looted(loot_id)
		if reward_currency > 0:
			gs.add_currency(reward_currency)
			msg_parts.append("+%d ₽" % reward_currency)
		if reward_medkits > 0:
			gs.add_medkit(reward_medkits)
			msg_parts.append("Аптечка +%d" % reward_medkits)
		if reward_bandages > 0:
			gs.add_bandage(reward_bandages)
			msg_parts.append("Бинт +%d" % reward_bandages)
		if gs.has_method("spawn_floating_text") and not msg_parts.is_empty():
			gs.spawn_floating_text(global_position, ", ".join(msg_parts), Color(0.98, 0.92, 0.4))

	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("coin_buy" if reward_currency > 0 else "heal", 0.05)

	_refresh_visual()
