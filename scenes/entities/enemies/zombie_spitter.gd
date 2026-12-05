extends "res://scenes/entities/enemies/base_zombie.gd"

## Зомби-Плевальщик: держит среднюю дистанцию и плюётся кислотным сгустком, вызывающим сильное заражение.

const ACID_SCENE: PackedScene = preload("res://scenes/entities/enemies/acid_projectile.tscn")

@export var spit_min_range: float = 135.0
@export var spit_max_range: float = 255.0

func _configure_archetype() -> void:
	max_health = 44
	patrol_speed = 38.0
	chase_speed = 74.0
	detection_range = 360.0
	lose_target_range = 520.0
	attack_range = 245.0
	damage = 12
	attack_cooldown = 1.95
	knockback_resistance = 0.1
	infection_chance = 0.25
	infection_buildup = 34.0
	xp_reward = 32
	currency_drop_min = 16
	currency_drop_max = 30
	_base_tint = Color(0.56, 1.0, 0.52, 1.0)
	if animated_sprite:
		animated_sprite.modulate = _base_tint
		_base_sprite_scale = Vector2(0.74, 0.74)
		animated_sprite.scale = _base_sprite_scale

func _should_start_attack(dist: float) -> bool:
	if _attack_cd_timer > 0.0:
		return false
	if dist <= attack_range and player and is_instance_valid(player) and _has_line_of_sight_to_player(player):
		return true
	return false

func _process_chase(delta: float) -> void:
	if not player or not is_instance_valid(player) or ("is_dead" in player and bool(player.is_dead)):
		state = State.IDLE
		_state_timer = 1.0
		return

	var dist: float = global_position.distance_to(player.global_position)
	if not is_minion and dist > lose_target_range:
		_has_aggroed = false
		state = State.PATROL
		_pick_new_patrol_target()
		return

	if _should_start_attack(dist):
		state = State.ATTACK
		_start_attack()
		return

	# Если игрок слишком близко, Плевальщик старается немного отступить на среднюю дистанцию
	var nav_dir: Vector2 = _get_navigation_direction(player.global_position)
	if dist < spit_min_range:
		nav_dir = -global_position.direction_to(player.global_position)
	var steer_dir: Vector2 = _compute_steering_direction(nav_dir)
	var sep: Vector2 = _compute_separation()
	var move_dir: Vector2 = (steer_dir + sep * 0.5).normalized()
	if move_dir == Vector2.ZERO:
		move_dir = steer_dir

	velocity = move_dir * chase_speed
	_update_facing(global_position.direction_to(player.global_position))
	move_and_slide()
	_play_anim("walk")
	_check_if_stuck(delta, false)

func _execute_attack_hit() -> void:
	if not player or not is_instance_valid(player) or not is_inside_tree():
		return
	var dist: float = global_position.distance_to(player.global_position)
	if dist <= 52.0:
		# Вплотную бьёт когтями
		super._execute_attack_hit()
		return

	# На средней дистанции выпускает кислотный плевок
	var scene_root: Node = get_tree().current_scene
	if not is_instance_valid(scene_root):
		return
	var spit_dir: Vector2 = global_position.direction_to(player.global_position)
	var proj := ACID_SCENE.instantiate() as Area2D
	if proj:
		proj.global_position = global_position + spit_dir * 20.0
		scene_root.call_deferred("add_child", proj)
		if proj.has_method("setup"):
			proj.call_deferred("setup", spit_dir, maxi(6, int(round(float(damage) * (0.75 if _lost_arm else 1.0)))))
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("spit_shoot", 0.08)
