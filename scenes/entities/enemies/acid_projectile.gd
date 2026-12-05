extends Area2D

const BloodDecalClass = preload("res://scenes/effects/blood_decal.gd")

## Кислотный снаряд зомби-Плевальщика. Наносит урон и повышает заражение игрока.

@export var speed: float = 285.0
@export var damage: int = 12
@export var max_lifetime: float = 2.2
@export var infection_chance: float = 0.30
@export var infection_buildup: float = 38.0

var _dir: Vector2 = Vector2.RIGHT
var _life: float = 0.0
var _hit_done: bool = false

func setup(dir: Vector2, dmg: int = 12, spd: float = -1.0, inf_chance: float = 0.30, inf_buildup: float = 38.0) -> void:
	_dir = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	damage = dmg
	if spd > 0.0:
		speed = spd
	infection_chance = clampf(inf_chance, 0.0, 1.0)
	infection_buildup = maxf(0.0, inf_buildup)
	rotation = _dir.angle()

func _ready() -> void:
	collision_layer = 32
	collision_mask = 1 | 64
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if _hit_done:
		return
	global_position += _dir * speed * delta
	_life += delta
	if _life >= max_lifetime:
		queue_free()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 8.0, Color(0.28, 0.96, 0.24, 0.88))
	draw_circle(Vector2(2, 0), 4.5, Color(0.75, 1.0, 0.55, 0.95))

func _on_body_entered(body: Node) -> void:
	if _hit_done:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		_apply_acid_hit(body)
	elif body is StaticBody2D or body is TileMapLayer:
		_splash_and_free()

func _on_area_entered(area: Area2D) -> void:
	if _hit_done or not is_instance_valid(area):
		return
	var owner_node: Node = area.get_parent()
	if is_instance_valid(owner_node) and owner_node.is_in_group("player") and owner_node.has_method("take_damage"):
		_apply_acid_hit(owner_node)

func _apply_acid_hit(target: Node) -> void:
	_hit_done = true
	target.call("take_damage", damage, _dir, 110.0, true, infection_chance, infection_buildup)
	_splash_and_free()

func _splash_and_free() -> void:
	_hit_done = true
	var scene_root: Node = get_tree().current_scene if is_inside_tree() else null
	if is_instance_valid(scene_root):
		BloodDecalClass.spawn_at(scene_root, global_position, 0.72, Color(0.22, 0.78, 0.16, 0.72))
	queue_free()
