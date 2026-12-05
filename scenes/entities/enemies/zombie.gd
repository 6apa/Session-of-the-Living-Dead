extends "res://scenes/entities/enemies/base_zombie.gd"

## Обычный зомби (стандартный архетип). Наследует всю логику от BaseZombie.

func _configure_archetype() -> void:
	max_health = 52
	patrol_speed = 42.0
	chase_speed = 84.0
	detection_range = 320.0
	lose_target_range = 460.0
	attack_range = 48.0
	damage = 11
	attack_cooldown = 1.25
	knockback_resistance = 0.0
	infection_chance = 0.14
	infection_buildup = 26.0
	xp_reward = 20
	_base_tint = Color.WHITE
	if animated_sprite:
		animated_sprite.modulate = _base_tint
