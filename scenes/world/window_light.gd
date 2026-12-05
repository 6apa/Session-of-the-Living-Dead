class_name WindowLight
extends Node2D

@export var beam_width_top: float = 98.0
@export var beam_width_bottom: float = 210.0
@export var beam_length: float = 220.0
@export var slant_x: float = 16.0
@export var light_color: Color = Color(0.58, 0.78, 1.0, 1.0)
@export var intensity: float = 0.24
@export var pulse_speed: float = 0.85

var _beam_poly: Polygon2D
var _shaft_left: Polygon2D
var _shaft_right: Polygon2D
var _pane_glow: Sprite2D
var _time: float = 0.0

static var _soft_beam_tex: Texture2D
static var _soft_radial_tex: Texture2D

func _ready() -> void:
	z_index = -5
	_ensure_textures()
	_build_layers()

func _ensure_textures() -> void:
	if _soft_beam_tex == null:
		var w := 96
		var h := 96
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			var v: float = float(y) / float(h - 1)
			# Soft fade-in at top sill (first 12%), smooth falloff toward floor
			var v_fade: float = clampf(v / 0.12, 0.0, 1.0) * pow(1.0 - v, 1.45)
			for x in range(w):
				var u: float = float(x) / float(w - 1)
				var h_fade: float = pow(sin(clampf(u, 0.0, 1.0) * PI), 1.65)
				var a: float = clampf(v_fade * h_fade, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_soft_beam_tex = ImageTexture.create_from_image(img)

	if _soft_radial_tex == null:
		var size := 96
		var img_r := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var center := Vector2(size * 0.5, size * 0.5)
		var max_r := float(size) * 0.5
		for y in range(size):
			for x in range(size):
				var d: float = Vector2(x, y).distance_to(center) / max_r
				var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.1)
				img_r.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_soft_radial_tex = ImageTexture.create_from_image(img_r)

func _build_layers() -> void:
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var half_top: float = beam_width_top * 0.5
	var half_bot: float = beam_width_bottom * 0.5

	# Main soft volumetric trapezoid using UV falloff texture
	_beam_poly = Polygon2D.new()
	_beam_poly.polygon = PackedVector2Array([
		Vector2(-half_top, 0.0),
		Vector2(half_top, 0.0),
		Vector2(slant_x + half_bot, beam_length),
		Vector2(slant_x - half_bot, beam_length)
	])
	_beam_poly.uv = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0)
	])
	_beam_poly.texture = _soft_beam_tex
	_beam_poly.color = Color(light_color.r, light_color.g, light_color.b, intensity)
	_beam_poly.material = add_mat
	add_child(_beam_poly)

	# Two delicate inner pane rays for mullion silhouette depth
	_shaft_left = _create_shaft(-half_top * 0.65, -half_top * 0.08, slant_x - half_bot * 0.52, slant_x - half_bot * 0.05, add_mat)
	_shaft_right = _create_shaft(half_top * 0.08, half_top * 0.65, slant_x + half_bot * 0.05, slant_x + half_bot * 0.52, add_mat)
	add_child(_shaft_left)
	add_child(_shaft_right)

	# Gentle diffuse halo centered on the glass pane itself
	_pane_glow = Sprite2D.new()
	_pane_glow.texture = _soft_radial_tex
	_pane_glow.position = Vector2(0.0, -24.0)
	_pane_glow.scale = Vector2(beam_width_top / 58.0, 1.15)
	_pane_glow.material = add_mat
	_pane_glow.modulate = Color(light_color.r, light_color.g, light_color.b, intensity * 0.65)
	add_child(_pane_glow)

func _create_shaft(x1_t: float, x2_t: float, x1_b: float, x2_b: float, mat: Material) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([
		Vector2(x1_t, 2.0),
		Vector2(x2_t, 2.0),
		Vector2(x2_b, beam_length * 0.88),
		Vector2(x1_b, beam_length * 0.88)
	])
	poly.uv = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0)
	])
	poly.texture = _soft_beam_tex
	poly.color = Color(light_color.r, light_color.g, light_color.b, intensity * 0.48)
	poly.material = mat
	return poly

func _process(delta: float) -> void:
	_time += delta * pulse_speed
	var wave: float = 0.92 + 0.08 * sin(_time)
	if _beam_poly:
		_beam_poly.color.a = intensity * wave
	if _shaft_left:
		_shaft_left.color.a = intensity * 0.48 * wave
	if _shaft_right:
		_shaft_right.color.a = intensity * 0.48 * (0.94 + 0.06 * cos(_time * 1.1))
	if _pane_glow:
		_pane_glow.modulate.a = intensity * 0.65 * wave
