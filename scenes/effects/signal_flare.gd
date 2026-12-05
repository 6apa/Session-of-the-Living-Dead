class_name SignalFlare
extends RigidBody2D

## Сигнальная шашка ([X]): приманивает зомби в радиусе 360 px, обжигает ближайших,
## освещает сцену с тенями и ослепляет Босса Декана, снимая с него броню 2/3 фаз.

const TEX_FLARE: Texture2D = preload("res://assets/sprites/weapons/item_flare.png")
static var _shared_radial_tex: GradientTexture2D = null

@export var burn_duration: float = 14.0
@export var lure_radius: float = 360.0
@export var burn_radius: float = 62.0
@export var boss_flash_radius: float = 135.0
@export var burn_damage: int = 7

var _sprite: Sprite2D = null
var _light: PointLight2D = null
var _sparks: CPUParticles2D = null
var _smoke: CPUParticles2D = null
var _age: float = 0.0
var _pulse_timer: float = 0.15
var _boss_flash_cooldown: float = 0.0
var _fading: bool = false

func _ready() -> void:
	gravity_scale = 0.0
	linear_damp = 4.2
	angular_damp = 5.0
	collision_layer = 0
	collision_mask = 1
	lock_rotation = false
	z_index = 4

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 6.0
	col.shape = shape
	add_child(col)

	_sprite = Sprite2D.new()
	_sprite.texture = TEX_FLARE
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(0.75, 0.75)
	add_child(_sprite)

	_light = PointLight2D.new()
	_light.name = "FlareLight"
	_light.texture = _create_radial_tex()
	_light.texture_scale = 3.2
	_light.color = Color(1.0, 0.30, 0.14, 1.0)
	_light.energy = 1.7
	_light.shadow_enabled = true
	_light.shadow_filter = PointLight2D.SHADOW_FILTER_PCF5
	_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_light)

	_smoke = CPUParticles2D.new()
	_smoke.amount = 14
	_smoke.lifetime = 1.4
	_smoke.direction = Vector2(0, -1)
	_smoke.spread = 28.0
	_smoke.gravity = Vector2(0, -24)
	_smoke.initial_velocity_min = 14.0
	_smoke.initial_velocity_max = 32.0
	_smoke.scale_amount_min = 3.5
	_smoke.scale_amount_max = 6.5
	_smoke.color = Color(0.78, 0.56, 0.52, 0.28)
	add_child(_smoke)

	_sparks = CPUParticles2D.new()
	_sparks.amount = 24
	_sparks.lifetime = 0.55
	_sparks.direction = Vector2(0.25, -1.0)
	_sparks.spread = 52.0
	_sparks.gravity = Vector2(0, 48)
	_sparks.initial_velocity_min = 34.0
	_sparks.initial_velocity_max = 88.0
	_sparks.scale_amount_min = 1.6
	_sparks.scale_amount_max = 3.4
	_sparks.color = Color(1.0, 0.58, 0.20, 0.95)
	add_child(_sparks)

	angular_velocity = randf_range(-10.0, 10.0)

func _physics_process(delta: float) -> void:
	_age += delta
	_boss_flash_cooldown = maxf(0.0, _boss_flash_cooldown - delta)

	if is_instance_valid(_light):
		var fade_factor: float = 1.0
		if _age > burn_duration - 1.5:
			fade_factor = clampf((burn_duration - _age) / 1.5, 0.0, 1.0)
		_light.energy = randf_range(1.42, 2.02) * fade_factor
		_light.texture_scale = randf_range(3.05, 3.38)

	if not _fading and _age >= burn_duration - 1.5:
		_fading = true
		if is_instance_valid(_sparks):
			_sparks.emitting = false
		if is_instance_valid(_smoke):
			_smoke.emitting = false
		if is_instance_valid(_sprite):
			var tw := create_tween()
			tw.tween_property(_sprite, "modulate:a", 0.0, 1.45)

	if _age >= burn_duration:
		queue_free()
		return

	_pulse_timer -= delta
	if _pulse_timer <= 0.0:
		_pulse_timer = 0.45
		_pulse_effects()

func _pulse_effects() -> void:
	if not is_inside_tree():
		return
	var enemies: Array[Node] = get_tree().get_nodes_in_group("enemies")
	for n: Node in enemies:
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if "is_dead" in n and bool(n.get("is_dead")):
			continue
		var enemy_pos: Vector2 = (n as Node2D).global_position
		var dist: float = global_position.distance_to(enemy_pos)

		if dist <= boss_flash_radius and n.has_method("on_flare_flash") and _boss_flash_cooldown <= 0.0:
			n.on_flare_flash(4.5)
			_boss_flash_cooldown = 4.2

		if dist <= lure_radius and n.has_method("on_flare_attracted"):
			n.on_flare_attracted(global_position)

		if dist <= burn_radius:
			if n.has_method("apply_flare_burn"):
				n.apply_flare_burn(burn_damage)
			elif n.has_method("take_damage"):
				n.take_damage(burn_damage, Vector2.ZERO, false)

func _create_radial_tex() -> GradientTexture2D:
	if is_instance_valid(_shared_radial_tex):
		return _shared_radial_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 0.72, 0.55, 0.42), Color(1, 0.25, 0.1, 0)])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = grad
	_shared_radial_tex = tex
	return tex
