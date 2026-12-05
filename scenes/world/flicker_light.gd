extends Node2D

## Мерцающий светильник на базе PointLight2D с мягким аддитивным ореолом.

const TEX_GLOW: Texture2D = preload("res://assets/sprites/light_glow.png")
static var _shared_radial_tex: GradientTexture2D = null

@export var base_alpha: float = 0.28
@export var flicker_chance: float = 0.09
@export var min_alpha: float = 0.06
@export var light_scale: float = 1.4
@export var light_color: Color = Color(1.0, 0.94, 0.72, 1.0)
@export var light_energy: float = 0.72
@export var light_radius_scale: float = 2.6

var _glow: Sprite2D = null
var _point_light: PointLight2D = null
var _base_energy: float = 0.72
var _flicker_accum: float = 0.0

func _ready() -> void:
	_base_energy = light_energy
	_glow = get_node_or_null("GlowSprite") as Sprite2D
	if _glow == null:
		_glow = Sprite2D.new()
		_glow.name = "GlowSprite"
		_glow.texture = TEX_GLOW
		_glow.scale = Vector2(light_scale, light_scale)
		_glow.z_index = -4
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_glow.material = mat
		_glow.modulate = Color(light_color.r, light_color.g, light_color.b, base_alpha)
		add_child(_glow)

	_point_light = get_node_or_null("PointLight2D") as PointLight2D
	if _point_light == null:
		_point_light = PointLight2D.new()
		_point_light.name = "PointLight2D"
		_point_light.texture = _create_radial_gradient()
		_point_light.texture_scale = light_radius_scale
		_point_light.color = light_color
		_point_light.energy = light_energy
		_point_light.blend_mode = Light2D.BLEND_MODE_ADD
		add_child(_point_light)

func _create_radial_gradient() -> GradientTexture2D:
	if is_instance_valid(_shared_radial_tex):
		return _shared_radial_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = grad
	_shared_radial_tex = tex
	return tex

func set_light_active(active: bool) -> void:
	base_alpha = 0.28 if active else 0.06
	light_energy = _base_energy if active else 0.16
	if is_instance_valid(_point_light):
		_point_light.energy = light_energy

func _process(delta: float) -> void:
	if not _glow:
		return
	_flicker_accum += delta
	if _flicker_accum < 0.065:
		return
	_flicker_accum = 0.0
	if randf() < flicker_chance:
		var ratio: float = randf_range(0.25, 1.25)
		_glow.modulate.a = clampf(base_alpha * ratio, min_alpha, base_alpha * 1.25)
		if is_instance_valid(_point_light):
			_point_light.energy = light_energy * ratio
	else:
		_glow.modulate.a = lerpf(_glow.modulate.a, base_alpha, 0.25)
		if is_instance_valid(_point_light):
			_point_light.energy = lerpf(_point_light.energy, light_energy, 0.25)
