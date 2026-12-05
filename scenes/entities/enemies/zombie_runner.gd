extends "res://scenes/entities/enemies/base_zombie.gd"

## Зомби-Бегун: быстрый, мало здоровья, агрессивно преследует игрока с большой дистанции.

func _configure_archetype() -> void:
	max_health = 34
	patrol_speed = 76.0
	chase_speed = 152.0
	detection_range = 430.0
	lose_target_range = 620.0
	attack_range = 46.0
	damage = 9
	attack_cooldown = 0.78
	attack_knockback = 135.0
	knockback_resistance = 0.0
	stagger_threshold = 0.75
	infection_chance = 0.16
	infection_buildup = 24.0
	xp_reward = 26
	currency_drop_min = 14
	currency_drop_max = 26
	_base_tint = Color(1.0, 0.76, 0.72, 1.0)
	if animated_sprite:
		animated_sprite.modulate = _base_tint
		animated_sprite.speed_scale = 1.45
		_base_sprite_scale = Vector2(0.71, 0.78)
		animated_sprite.scale = _base_sprite_scale
