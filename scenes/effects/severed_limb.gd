class_name SeveredLimb
extends RigidBody2D

## Физический объект отсечённой головы или руки зомби (на базе оригинального спрайт-листа зомби).

const TEX_HEAD: Texture2D = preload("res://assets/sprites/zombie_head_gib.png")
const TEX_ARM: Texture2D = preload("res://assets/sprites/zombie_arm_gib.png")
const BloodDecalClass = preload("res://scenes/effects/blood_decal.gd")

const MAX_LIMBS: int = 24
const LIMB_GROUP: String = "severed_limbs"

var _limb_type: String = "arm"
var _tint: Color = Color.WHITE
var _sprite_scale: Vector2 = Vector2(0.76, 0.76)
var _flip_h: bool = false
var _sprite: Sprite2D = null
var _blood_trail: CPUParticles2D = null

static func spawn_limb(
	scene_root: Node,
	world_pos: Vector2,
	limb_type: String,
	impulse_dir: Vector2,
	tint: Color = Color.WHITE,
	sprite_scale: Vector2 = Vector2(0.76, 0.76),
	flip_h: bool = false
) -> RigidBody2D:
	if not is_instance_valid(scene_root) or not scene_root.is_inside_tree():
		return null
	var tree: SceneTree = scene_root.get_tree()
	if tree != null:
		var existing: Array[Node] = tree.get_nodes_in_group(LIMB_GROUP)
		while existing.size() >= MAX_LIMBS:
			var oldest: Node = existing[0]
			existing.remove_at(0)
			if is_instance_valid(oldest):
				oldest.queue_free()

	var limb := new()
	limb.global_position = world_pos
	limb._limb_type = limb_type
	limb._tint = tint
	limb._sprite_scale = sprite_scale
	limb._flip_h = flip_h
	scene_root.call_deferred("add_child", limb)

	var dir: Vector2 = impulse_dir.normalized() if impulse_dir != Vector2.ZERO else Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	dir = dir.rotated(randf_range(-0.45, 0.45))
	var speed: float = randf_range(175.0, 310.0)
	limb.linear_velocity = dir * speed
	limb.angular_velocity = randf_range(-12.0, 12.0)
	return limb

func _ready() -> void:
	add_to_group(LIMB_GROUP)
	z_index = 2
	gravity_scale = 0.0
	linear_damp = 4.2
	angular_damp = 3.2
	collision_layer = 0
	collision_mask = 1

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 6.0
	col.shape = shape
	add_child(col)

	_sprite = Sprite2D.new()
	_sprite.name = "GibSprite"
	_sprite.texture = TEX_HEAD if _limb_type == "head" else TEX_ARM
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = _sprite_scale
	_sprite.flip_h = _flip_h
	_sprite.modulate = _tint
	_sprite.z_index = 1
	add_child(_sprite)

	_blood_trail = CPUParticles2D.new()
	_blood_trail.amount = 12
	_blood_trail.lifetime = 0.35
	_blood_trail.emitting = true
	_blood_trail.spread = 180.0
	_blood_trail.gravity = Vector2(0, 60)
	_blood_trail.initial_velocity_min = 18.0
	_blood_trail.initial_velocity_max = 48.0
	_blood_trail.scale_amount_min = 2.0
	_blood_trail.scale_amount_max = 4.2
	_blood_trail.color = Color(0.72, 0.04, 0.06, 0.9)
	add_child(_blood_trail)

	queue_redraw()

	# Через 0.55 с останавливаем кровавый след, оставляем лужу крови и фрагмент на полу
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.create_timer(0.55).timeout.connect(func() -> void:
			if is_instance_valid(self):
				if is_instance_valid(_blood_trail):
					_blood_trail.emitting = false
				var scene_root: Node = get_tree().current_scene if is_inside_tree() else null
				if is_instance_valid(scene_root):
					BloodDecalClass.spawn_at(scene_root, global_position + Vector2(0, 4), 0.58)
				z_index = -2
		)

func _draw() -> void:
	# Мягкая тень под оторванной частью тела зомби
	var rx: float = 9.0 * _sprite_scale.x if _limb_type == "head" else 8.5 * _sprite_scale.x
	draw_circle(Vector2(0, 4), rx, Color(0, 0, 0, 0.30))
