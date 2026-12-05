class_name BloodDecal
extends Node2D

## Постоянная лужа / брызги крови на полу с глобальным ограничением числа на сцене.

const MAX_DECALS: int = 45
const DECAL_GROUP: String = "blood_decals"

var _blobs: Array[Dictionary] = []

static func spawn_at(scene_root: Node, world_pos: Vector2, base_scale: float = 1.0, tint: Color = Color(0.55, 0.03, 0.05, 0.82)) -> Node2D:
	if not is_instance_valid(scene_root) or not scene_root.is_inside_tree():
		return null
	var tree: SceneTree = scene_root.get_tree()
	if tree != null:
		var existing: Array[Node] = tree.get_nodes_in_group(DECAL_GROUP)
		while existing.size() >= MAX_DECALS:
			var oldest: Node = existing[0]
			existing.remove_at(0)
			if is_instance_valid(oldest):
				oldest.queue_free()

	var decal := new()
	decal.global_position = world_pos
	decal.scale = Vector2(base_scale, base_scale)
	decal._generate_blobs(tint)
	scene_root.call_deferred("add_child", decal)
	return decal

func _ready() -> void:
	add_to_group(DECAL_GROUP)
	z_index = -5
	modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.14)

func _generate_blobs(tint: Color) -> void:
	_blobs.clear()
	var count: int = randi_range(3, 6)
	for i: int in range(count):
		var offset := Vector2(randf_range(-14.0, 14.0), randf_range(-7.0, 7.0))
		if i == 0:
			offset = Vector2.ZERO
		var rx: float = randf_range(12.0, 22.0) if i == 0 else randf_range(4.0, 11.0)
		var ry: float = rx * randf_range(0.45, 0.68)
		var col: Color = tint.darkened(randf_range(0.0, 0.25))
		_blobs.append({"pos": offset, "rx": rx, "ry": ry, "col": col})
	queue_redraw()

func _draw() -> void:
	for b: Dictionary in _blobs:
		var pos: Vector2 = b["pos"] as Vector2
		var rx: float = float(b["rx"])
		var ry: float = float(b["ry"])
		var col: Color = b["col"] as Color
		var pts := PackedVector2Array()
		var segs: int = 12
		for s: int in range(segs):
			var a: float = (TAU / float(segs)) * float(s)
			pts.append(pos + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polygon(pts, PackedColorArray([col]))
