class_name DestructibleProp
extends StaticBody2D

## Разрушаемый объект окружения (деревянный ящик или стеклянная витрина),
## ломается оружием ближнего боя и выстрелами, оставляет осколки и лут.

const PICKUP_SCENE: PackedScene = preload("res://scenes/world/pickup.tscn")
const TEX_CRATE: Texture2D = preload("res://assets/sprites/props/loot_crate.png")

@export_enum("crate", "glass") var prop_style: String = "crate"
@export var max_hp: int = 24
@export var loot_id: String = ""
@export_enum("currency", "ammo_pistol", "ammo_shotgun", "bandage", "antidote") var drop_type: String = "ammo_pistol"
@export var drop_amount: int = 6

var hp: int = 24
var _broken: bool = false
var _hurtbox: Area2D = null
var _sprite: Sprite2D = null
var _glass_visual: Polygon2D = null

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	y_sort_enabled = true
	hp = max_hp

	if loot_id.is_empty():
		var scene_root: Node = get_tree().current_scene
		var scene_tag: String = scene_root.scene_file_path if scene_root else "room"
		loot_id = "%s::prop_%s" % [scene_tag, name]

	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("is_looted") and gs.is_looted(loot_id):
		queue_free()
		return

	_ensure_nodes()

func _ensure_nodes() -> void:
	if get_node_or_null("CollisionShape2D") == null:
		var body_col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(40, 28)
		body_col.shape = rect
		body_col.position = Vector2(0, 6)
		add_child(body_col)

	_hurtbox = get_node_or_null("Hurtbox") as Area2D
	if _hurtbox == null:
		_hurtbox = Area2D.new()
		_hurtbox.name = "Hurtbox"
		_hurtbox.collision_layer = 16
		_hurtbox.collision_mask = 8
		_hurtbox.monitoring = false
		var h_col := CollisionShape2D.new()
		var h_rect := RectangleShape2D.new()
		h_rect.size = Vector2(46, 44)
		h_col.shape = h_rect
		_hurtbox.add_child(h_col)
		add_child(_hurtbox)

	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if prop_style == "crate":
		if _sprite == null:
			_sprite = Sprite2D.new()
			_sprite.name = "Sprite2D"
			_sprite.texture = TEX_CRATE
			_sprite.scale = Vector2(0.92, 0.92)
			add_child(_sprite)
		else:
			_sprite.texture = TEX_CRATE
	else:
		if _sprite:
			_sprite.visible = false
		if _glass_visual == null:
			_glass_visual = Polygon2D.new()
			_glass_visual.polygon = PackedVector2Array([
				Vector2(-22, -22), Vector2(22, -22), Vector2(22, 16), Vector2(-22, 16)
			])
			_glass_visual.color = Color(0.45, 0.82, 0.96, 0.62)
			add_child(_glass_visual)
			var frame := Line2D.new()
			frame.closed = true
			frame.width = 2.5
			frame.default_color = Color(0.75, 0.94, 1.0, 0.85)
			frame.points = _glass_visual.polygon
			_glass_visual.add_child(frame)

func take_damage(amount: int, _knockback_dir: Vector2 = Vector2.ZERO, _knockback_force: float = 0.0, _hit_info: Dictionary = {}) -> void:
	if _broken:
		return
	hp -= maxi(1, amount)
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("spawn_damage_number"):
		gs.call("spawn_damage_number", global_position, amount, false)

	# Визуальная тряска объекта при ударе
	var tw: Tween = create_tween()
	tw.tween_property(self, "position:x", position.x + 3.0, 0.04)
	tw.tween_property(self, "position:x", position.x - 3.0, 0.04)
	tw.tween_property(self, "position:x", position.x, 0.04)

	if hp <= 0:
		_shatter()

func _shatter() -> void:
	if _broken:
		return
	_broken = true

	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("register_looted"):
		gs.register_looted(loot_id)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("glass_break" if prop_style == "glass" else "crate_break", 0.08)

	var scene_root: Node = get_tree().current_scene if is_inside_tree() else null
	if is_instance_valid(scene_root):
		_spawn_debris(scene_root)
		_spawn_drop(scene_root)

	queue_free()

func _spawn_debris(scene_root: Node) -> void:
	var debris := CPUParticles2D.new()
	debris.global_position = global_position
	debris.emitting = true
	debris.one_shot = true
	debris.amount = 18
	debris.lifetime = 0.45
	debris.explosiveness = 0.95
	debris.spread = 180.0
	debris.gravity = Vector2(0, 180)
	debris.initial_velocity_min = 75.0
	debris.initial_velocity_max = 170.0
	debris.scale_amount_min = 2.5
	debris.scale_amount_max = 5.5
	debris.color = Color(0.65, 0.92, 1.0, 0.88) if prop_style == "glass" else Color(0.62, 0.42, 0.22, 0.95)
	debris.z_index = 14
	scene_root.call_deferred("add_child", debris)
	get_tree().create_timer(0.65).timeout.connect(func() -> void:
		if is_instance_valid(debris):
			debris.queue_free()
	)

func _spawn_drop(scene_root: Node) -> void:
	var pickup := PICKUP_SCENE.instantiate() as Area2D
	if not pickup:
		return
	pickup.set("is_dynamic_drop", true)
	pickup.global_position = global_position
	scene_root.call_deferred("add_child", pickup)
	var p_type: int = 0
	match drop_type:
		"ammo_pistol":
			p_type = 5
		"ammo_shotgun":
			p_type = 6
		"bandage":
			p_type = 2
		"antidote":
			p_type = 7
		_:
			p_type = 0
	pickup.call_deferred("setup", p_type, drop_amount)
