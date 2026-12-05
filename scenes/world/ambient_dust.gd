class_name AmbientDust
extends CPUParticles2D

## Атмосферная пыль и пепел в воздухе (для коридоров, подвала и улицы).

@export_enum("indoor", "basement", "street") var preset: String = "indoor"

func _ready() -> void:
	z_index = 18
	emitting = true
	amount = 34
	lifetime = 6.0
	preprocess = 2.0
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emission_rect_extents = Vector2(960, 420)
	spread = 180.0
	initial_velocity_min = 4.0
	initial_velocity_max = 16.0
	scale_amount_min = 1.4
	scale_amount_max = 3.2
	apply_preset(preset)

func apply_preset(p: String) -> void:
	preset = p
	match p:
		"basement":
			amount = 24
			gravity = Vector2(6.0, -4.0)
			color = Color(0.68, 0.78, 0.72, 0.28)
		"street":
			amount = 28
			gravity = Vector2(-18.0, 12.0)
			initial_velocity_min = 14.0
			initial_velocity_max = 32.0
			color = Color(0.85, 0.88, 0.96, 0.26)
		_:
			amount = 18
			gravity = Vector2(4.0, 2.0)
			color = Color(0.95, 0.92, 0.84, 0.22)
