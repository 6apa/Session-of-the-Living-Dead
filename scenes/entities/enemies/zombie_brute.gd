extends "res://scenes/entities/enemies/base_zombie.gd"

## Зомби-Громила (бронированный): много здоровья, медленный, сильный удар и высокое сопротивление отбрасыванию.

func _configure_archetype() -> void:
	max_health = 150
	patrol_speed = 28.0
	chase_speed = 56.0
	detection_range = 310.0
	lose_target_range = 480.0
	attack_range = 58.0
	damage = 22
	attack_cooldown = 1.65
	attack_knockback = 310.0
	knockback_resistance = 0.78
	stagger_threshold = 2.15
	stagger_duration = 0.34
	infection_chance = 0.18
	infection_buildup = 34.0
	xp_reward = 45
	currency_drop_min = 28
	currency_drop_max = 46
	_base_tint = Color(0.68, 0.76, 0.96, 1.0)
	if animated_sprite:
		animated_sprite.modulate = _base_tint
		animated_sprite.speed_scale = 0.78
		_base_sprite_scale = Vector2(0.98, 0.96)
		animated_sprite.scale = _base_sprite_scale
	if is_instance_valid(_hp_bar):
		_hp_bar.position = Vector2(0, -68)
		_hp_bar.bar_width = 64.0
	# Визуальная накладка брони на плечи/грудь
	var armor := Polygon2D.new()
	armor.name = "ArmorPlates"
	armor.polygon = PackedVector2Array([
		Vector2(-16, -24), Vector2(16, -24), Vector2(19, 4), Vector2(-19, 4)
	])
	armor.color = Color(0.24, 0.28, 0.36, 0.85)
	armor.z_index = 1
	add_child(armor)
