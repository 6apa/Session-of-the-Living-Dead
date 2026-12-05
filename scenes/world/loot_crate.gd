extends Interactable

const TEX_CRATE: Texture2D = preload("res://assets/sprites/props/loot_crate.png")
const TEX_CRATE_OPEN: Texture2D = preload("res://assets/sprites/props/loot_crate_open.png")

@export var loot_id: String = ""
@export var reward_currency: int = 25
@export var reward_medkits: int = 0
@export var reward_bandages: int = 1
@export var reward_xp: int = 10

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	one_time_only = true
	prompt_text = "Нажмите E — Открыть ящик"
	prompt_offset_y = -48.0
	if loot_id.is_empty():
		var scene_root: Node = get_tree().current_scene
		var scene_tag: String = scene_root.scene_file_path if scene_root else "room"
		loot_id = "%s::%s" % [scene_tag, name]

	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("is_looted") and gs.is_looted(loot_id):
		is_used = true

	super._ready()
	_update_crate_sprite()

func _update_crate_sprite() -> void:
	if sprite:
		sprite.texture = TEX_CRATE_OPEN if is_used else TEX_CRATE

func _on_interact(_player: Node2D) -> void:
	if is_used:
		return
	is_used = true
	var gs: Node = get_node_or_null("/root/GameState")
	var audio: Node = get_node_or_null("/root/AudioManager")

	var parts: Array[String] = []
	if gs:
		gs.register_looted(loot_id)
		if reward_currency > 0:
			gs.add_currency(reward_currency)
			parts.append("+%d ₽" % reward_currency)
		if reward_medkits > 0:
			gs.add_medkit(reward_medkits)
			parts.append("Аптечка +%d" % reward_medkits)
		if reward_bandages > 0:
			gs.add_bandage(reward_bandages)
			parts.append("Бинт +%d" % reward_bandages)
		if reward_xp > 0:
			gs.add_xp(reward_xp)
			parts.append("+%d XP" % reward_xp)
		if gs.has_method("spawn_floating_text") and not parts.is_empty():
			gs.spawn_floating_text(global_position, ", ".join(parts), Color(0.98, 0.92, 0.4))

	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("coin_buy" if reward_currency > 0 else "heal", 0.05)

	_update_crate_sprite()
	_refresh_prompt()
