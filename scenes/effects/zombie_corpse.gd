class_name ZombieCorpse
extends Node2D

## Постоянный труп зомби на земле с глобальным лимитом на сцену (для сохранения FPS).

const MAX_CORPSES: int = 20
const CORPSE_GROUP: String = "zombie_corpses"

static func spawn_corpse(scene_root: Node, world_pos: Vector2, tex: Texture2D, flip_h: bool, sprite_scale: Vector2, tint: Color, lost_head: bool, lost_arm: bool) -> Node2D:
	if not is_instance_valid(scene_root) or not scene_root.is_inside_tree():
		return null
	var tree: SceneTree = scene_root.get_tree()
	if tree != null:
		var existing: Array[Node] = tree.get_nodes_in_group(CORPSE_GROUP)
		while existing.size() >= MAX_CORPSES:
			var oldest: Node = existing[0]
			existing.remove_at(0)
			if is_instance_valid(oldest):
				oldest.queue_free()

	var corpse := new()
	corpse.global_position = world_pos
	corpse._build_visual(tex, flip_h, sprite_scale, tint, lost_head, lost_arm)
	scene_root.call_deferred("add_child", corpse)
	return corpse

func _ready() -> void:
	add_to_group(CORPSE_GROUP)
	z_index = -3

func _build_visual(tex: Texture2D, flip_h: bool, sprite_scale: Vector2, tint: Color, lost_head: bool, lost_arm: bool) -> void:
	# Тёмная подложка тени под телом
	var shadow := Polygon2D.new()
	shadow.polygon = PackedVector2Array([
		Vector2(-32, -8), Vector2(32, -8), Vector2(38, 6), Vector2(-38, 6)
	])
	shadow.color = Color(0.0, 0.0, 0.0, 0.34)
	shadow.position = Vector2(0, 18)
	add_child(shadow)

	if tex:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.flip_h = flip_h
		spr.scale = sprite_scale
		spr.rotation_degrees = -88.0 if flip_h else 88.0
		spr.position = Vector2(0, 14)
		spr.modulate = tint.darkened(0.28)
		if lost_head:
			# Отсекаем верхнюю область головы у упавшего спрайта и сдвигаем торс к шее
			spr.region_enabled = true
			var r_size: Vector2 = tex.get_size()
			spr.region_rect = Rect2(0, r_size.y * 0.30, r_size.x, r_size.y * 0.70)
		add_child(spr)

	if lost_head or lost_arm:
		var gore := Polygon2D.new()
		gore.polygon = PackedVector2Array([
			Vector2(-9, -5), Vector2(9, -5), Vector2(11, 5), Vector2(-11, 5)
		])
		gore.color = Color(0.62, 0.03, 0.05, 0.92)
		var neck_x: float = (-18.0 if flip_h else 18.0) * sprite_scale.x if lost_head else 0.0
		gore.position = Vector2(neck_x, 12.0)
		add_child(gore)
