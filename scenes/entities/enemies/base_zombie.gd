class_name BaseZombie
extends CharacterBody2D

## Базовый класс для всех архетипов зомби.
## Реализует State Machine (IDLE, PATROL, ALERT, CHASE, ATTACK, STAGGER, DEAD),
## навигацию через NavigationAgent2D, реакцию на шум/фонарик, расчленение и трупы.

enum State { IDLE, PATROL, ALERT, CHASE, ATTACK, STAGGER, DEAD }

const PICKUP_SCENE: PackedScene = preload("res://scenes/world/pickup.tscn")
const EnemyHealthBarClass = preload("res://scenes/ui/enemy_health_bar.gd")
const BloodDecalClass = preload("res://scenes/effects/blood_decal.gd")
const SeveredLimbClass = preload("res://scenes/effects/severed_limb.gd")
const ZombieCorpseClass = preload("res://scenes/effects/zombie_corpse.gd")

@export var max_health: int = 52
@export var patrol_speed: float = 42.0
@export var chase_speed: float = 84.0
@export var detection_range: float = 320.0
@export var lose_target_range: float = 460.0
@export var attack_range: float = 48.0
@export var patrol_radius: float = 130.0
@export var damage: int = 11
@export var attack_cooldown: float = 1.25
@export var attack_knockback: float = 180.0
@export var knockback_resistance: float = 0.0
@export var stagger_threshold: float = 1.15
@export var stagger_duration: float = 0.42
@export var infection_chance: float = 0.14
@export var infection_buildup: float = 28.0
@export var dismember_allowed: bool = true
@export var xp_reward: int = 20
@export var currency_drop_min: int = 12
@export var currency_drop_max: int = 22
@export var is_minion: bool = false

var state: State = State.IDLE
var health: int = 52
var is_dead: bool = false
var player: CharacterBody2D = null

var _spawn_pos: Vector2 = Vector2.ZERO
var _patrol_target: Vector2 = Vector2.ZERO
var _alert_target: Vector2 = Vector2.ZERO
var _state_timer: float = 0.0
var _flare_distract_until_msec: int = 0
var _attack_cd_timer: float = 0.0
var _stagger_timer: float = 0.0
var _facing_dir: Vector2 = Vector2.DOWN
var _has_aggroed: bool = false
var _attack_in_progress: bool = false
var _last_check_pos: Vector2 = Vector2.ZERO
var _stuck_timer: float = 0.0
var _shamble_phase: float = 0.0
var _hover_tick: int = 0
var _steer_tick: int = 0
var _cached_steer_dir: Vector2 = Vector2.ZERO
var _base_tint: Color = Color.WHITE
var _base_sprite_scale: Vector2 = Vector2(0.76, 0.76)

var _lost_arm: bool = false
var _lost_head: bool = false
var _alert_badge: Label = null
var _hp_bar: EnemyHealthBarClass = null
var _nav_agent: NavigationAgent2D = null
var _stump_marker: Polygon2D = null

@onready var animated_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var legacy_health_bar: Node = get_node_or_null("HealthBar")
@onready var body_collision: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var attack_hitbox: Area2D = get_node_or_null("AttackHitbox")
@onready var hurtbox: Area2D = get_node_or_null("Hurtbox")
@onready var blood_particles: CPUParticles2D = get_node_or_null("BloodParticles")

func _ready() -> void:
	add_to_group("enemy")
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 7
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	safe_margin = 0.25
	_spawn_pos = global_position
	_last_check_pos = global_position
	if animated_sprite:
		_base_sprite_scale = animated_sprite.scale
	_ensure_animations()
	_configure_archetype()

	if is_minion:
		_apply_minion_stats()

	health = max_health
	player = get_tree().get_first_node_in_group("player") as CharacterBody2D

	if attack_hitbox:
		attack_hitbox.monitoring = false

	_setup_modern_health_bar()
	_setup_navigation_agent()
	_setup_alert_badge()

	_pick_new_patrol_target()
	_state_timer = randf_range(0.4, 1.4)
	update_health_bar(false)
	call_deferred("_unstick_from_walls")

## Выталкивает зомби на свободную точку навигации, если он оказался внутри стены или мебели.
func _unstick_from_walls() -> void:
	if is_dead or not is_inside_tree():
		return
	if not test_move(global_transform, Vector2.ZERO):
		return
	if is_instance_valid(_nav_agent):
		var nav_map: RID = _nav_agent.get_navigation_map()
		if nav_map.is_valid() and NavigationServer2D.map_get_iteration_id(nav_map) > 0:
			var safe_pt: Vector2 = NavigationServer2D.map_get_closest_point(nav_map, global_position)
			var delta_pt: Vector2 = safe_pt - global_position
			if delta_pt.length() > 1.0 and not test_move(global_transform.translated(delta_pt), Vector2.ZERO):
				global_position = safe_pt
				return
	for r: float in [16.0, 28.0, 42.0, 58.0]:
		for i: int in range(12):
			var a: float = (TAU / 12.0) * float(i)
			var off := Vector2(cos(a), sin(a)) * r
			if not test_move(global_transform.translated(off), Vector2.ZERO):
				global_position += off
				return

## Переопределяется в подклассах архетипов для настройки статов и внешнего вида.
func _configure_archetype() -> void:
	pass

func _setup_modern_health_bar() -> void:
	if is_instance_valid(legacy_health_bar):
		legacy_health_bar.visible = false
		legacy_health_bar.queue_free()
		legacy_health_bar = null

	_hp_bar = EnemyHealthBarClass.new() as EnemyHealthBarClass
	_hp_bar.name = "ModernHealthBar"
	_hp_bar.position = Vector2(0, -54)
	add_child(_hp_bar)

func _setup_navigation_agent() -> void:
	_nav_agent = get_node_or_null("NavigationAgent2D") as NavigationAgent2D
	if _nav_agent == null:
		_nav_agent = NavigationAgent2D.new()
		_nav_agent.name = "NavigationAgent2D"
		_nav_agent.path_desired_distance = 18.0
		_nav_agent.target_desired_distance = 16.0
		_nav_agent.path_max_distance = 60.0
		_nav_agent.avoidance_enabled = false
		add_child(_nav_agent)

func _setup_alert_badge() -> void:
	_alert_badge = Label.new()
	_alert_badge.name = "AlertBadge"
	_alert_badge.position = Vector2(-18, -78)
	_alert_badge.size = Vector2(36, 26)
	_alert_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_badge.z_index = 25
	_alert_badge.visible = false
	_alert_badge.add_theme_font_size_override("font_size", 18)
	_alert_badge.add_theme_color_override("font_outline_color", Color.BLACK)
	_alert_badge.add_theme_constant_override("outline_size", 4)
	add_child(_alert_badge)

func _show_alert_badge(symbol: String, col: Color, duration: float = 1.2) -> void:
	if not is_instance_valid(_alert_badge):
		return
	_alert_badge.text = symbol
	_alert_badge.add_theme_color_override("font_color", col)
	_alert_badge.visible = true
	_alert_badge.modulate.a = 1.0
	var tw: Tween = _alert_badge.create_tween()
	tw.tween_property(_alert_badge, "modulate:a", 0.0, 0.35).set_delay(duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_alert_badge):
			_alert_badge.visible = false
	)

func configure_as_minion() -> void:
	is_minion = true
	if is_inside_tree():
		_apply_minion_stats()
		health = max_health
		update_health_bar(false)

func _apply_minion_stats() -> void:
	max_health = 26
	patrol_speed = 70.0
	chase_speed = 122.0
	detection_range = 700.0
	lose_target_range = 900.0
	damage = 7
	attack_cooldown = 0.95
	xp_reward = 12
	currency_drop_min = 5
	currency_drop_max = 10
	scale = Vector2(0.78, 0.78)
	_base_tint = Color(0.72, 1.0, 0.65, 1.0)
	if animated_sprite:
		animated_sprite.modulate = _base_tint
	state = State.CHASE

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as CharacterBody2D

	if _attack_cd_timer > 0.0:
		_attack_cd_timer -= delta

	_update_hover_hp_visibility()
	_check_flashlight_awareness()
	if is_instance_valid(_stump_marker) and animated_sprite:
		_stump_marker.position = Vector2((-10.0 if animated_sprite.flip_h else 10.0) * _base_sprite_scale.x, -4.0 * _base_sprite_scale.y)

	match state:
		State.IDLE:
			_process_idle(delta)
		State.PATROL:
			_process_patrol(delta)
		State.ALERT:
			_process_alert(delta)
		State.CHASE:
			_process_chase(delta)
		State.ATTACK:
			_process_attack(delta)
		State.STAGGER:
			_process_stagger(delta)
		State.DEAD:
			velocity = Vector2.ZERO

func _update_hover_hp_visibility() -> void:
	if not is_instance_valid(_hp_bar):
		return
	_hover_tick = (_hover_tick + 1) & 3
	if _hover_tick != 0:
		return
	var mouse_pos: Vector2 = get_global_mouse_position()
	var hovered: bool = mouse_pos.distance_squared_to(global_position) <= 1936.0
	_hp_bar.set_hovered(hovered)

func _check_flashlight_awareness() -> void:
	if state in [State.CHASE, State.ATTACK, State.STAGGER, State.DEAD]:
		return
	if player and is_instance_valid(player) and player.has_method("is_point_in_flashlight"):
		if bool(player.call("is_point_in_flashlight", global_position)):
			_enter_alert(player.global_position, "!")

## Вызывается из GameState.emit_noise при выстреле или срабатывании шума.
func on_noise_heard(source_pos: Vector2, radius: float) -> void:
	if is_dead or state == State.DEAD:
		return
	var dist: float = global_position.distance_to(source_pos)
	if dist <= radius:
		if state in [State.IDLE, State.PATROL, State.ALERT]:
			_enter_alert(source_pos, "!")

func on_flare_attracted(flare_pos: Vector2) -> void:
	if is_dead or state == State.DEAD or state == State.ATTACK:
		return
	if player and is_instance_valid(player) and global_position.distance_to(player.global_position) < 75.0:
		return
	_flare_distract_until_msec = Time.get_ticks_msec() + 2200
	_alert_target = flare_pos
	if state != State.ALERT:
		_enter_alert(flare_pos, "!")
	_state_timer = maxf(_state_timer, 2.6)

func apply_flare_burn(dmg: int) -> void:
	if is_dead or state == State.DEAD:
		return
	if is_instance_valid(animated_sprite):
		animated_sprite.modulate = Color(1.0, 0.55, 0.25, 1.0)
	take_damage(dmg, Vector2.ZERO, false)

func _enter_alert(target_pos: Vector2, symbol: String = "?") -> void:
	_alert_target = target_pos
	if state != State.ALERT:
		state = State.ALERT
		_state_timer = 4.2
		_show_alert_badge(symbol, Color(1.0, 0.88, 0.28), 1.4)

func _process_idle(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()
	_play_anim("idle")

	if _can_see_player():
		_enter_chase()
		return

	_state_timer -= delta
	if _state_timer <= 0.0:
		_pick_new_patrol_target()
		state = State.PATROL
		_state_timer = randf_range(2.2, 4.0)

func _process_patrol(delta: float) -> void:
	if _can_see_player():
		_enter_chase()
		return

	_state_timer -= delta
	var to_target: Vector2 = _patrol_target - global_position
	if to_target.length() <= 16.0 or _state_timer <= 0.0:
		state = State.IDLE
		_state_timer = randf_range(0.7, 1.8)
		return

	var nav_dir: Vector2 = _get_navigation_direction(_patrol_target)
	var steer_dir: Vector2 = _compute_steering_direction(nav_dir)
	velocity = steer_dir * patrol_speed
	_update_facing(steer_dir)
	move_and_slide()
	_play_anim("walk")
	_check_if_stuck(delta, true)

func _process_alert(delta: float) -> void:
	if Time.get_ticks_msec() >= _flare_distract_until_msec and _can_see_player():
		_enter_chase()
		return

	_state_timer -= delta
	if global_position.distance_to(_alert_target) <= 26.0 or _state_timer <= 0.0:
		state = State.IDLE
		_state_timer = randf_range(0.8, 1.6)
		return

	var nav_dir: Vector2 = _get_navigation_direction(_alert_target)
	var steer_dir: Vector2 = _compute_steering_direction(nav_dir)
	velocity = steer_dir * (patrol_speed * 1.45)
	_update_facing(steer_dir)
	move_and_slide()
	_play_anim("walk")
	_check_if_stuck(delta, false)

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

	var nav_dir: Vector2 = _get_navigation_direction(player.global_position)
	var steer_dir: Vector2 = _compute_steering_direction(nav_dir)
	var sep: Vector2 = _compute_separation()
	var move_dir: Vector2 = (steer_dir + sep * 0.55).normalized()
	if move_dir == Vector2.ZERO:
		move_dir = steer_dir

	velocity = move_dir * chase_speed
	_update_facing(move_dir)
	move_and_slide()
	_play_anim("walk")
	_check_if_stuck(delta, false)

func _should_start_attack(dist: float) -> bool:
	return dist <= attack_range and _attack_cd_timer <= 0.0

func _process_attack(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 1200.0 * delta)
	move_and_slide()

func _process_stagger(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 950.0 * delta)
	move_and_slide()
	_stagger_timer -= delta
	if _stagger_timer <= 0.0 and not is_dead:
		state = State.CHASE

func _enter_chase() -> void:
	state = State.CHASE
	if not _has_aggroed:
		_has_aggroed = true
		_show_alert_badge("!", Color(1.0, 0.25, 0.25), 0.9)
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio and audio.has_method("play_sfx"):
			audio.play_sfx("zombie_aggro", 0.14, -4.0)

func _can_see_player() -> bool:
	if not player or not is_instance_valid(player):
		return false
	if "is_dead" in player and bool(player.is_dead):
		return false
	var dist: float = global_position.distance_to(player.global_position)
	if dist > detection_range:
		return false
	if dist <= detection_range * 0.5:
		return true
	return _has_line_of_sight_to_player(player)

func _get_navigation_direction(target_pos: Vector2) -> Vector2:
	if is_instance_valid(_nav_agent):
		var nav_map: RID = _nav_agent.get_navigation_map()
		if nav_map.is_valid() and NavigationServer2D.map_get_iteration_id(nav_map) > 0:
			_nav_agent.target_position = target_pos
			if not _nav_agent.is_navigation_finished():
				var next_pt: Vector2 = _nav_agent.get_next_path_position()
				var dir: Vector2 = global_position.direction_to(next_pt)
				if dir != Vector2.ZERO:
					return dir
	return global_position.direction_to(target_pos)

func _start_attack() -> void:
	if _attack_in_progress or is_dead:
		return
	_attack_in_progress = true
	_attack_cd_timer = attack_cooldown

	if player and is_instance_valid(player):
		_facing_dir = global_position.direction_to(player.global_position)
		_update_facing(_facing_dir)

	# 1. Замах перед атакой
	_play_anim("attack")
	if animated_sprite:
		var windup_tw: Tween = create_tween().set_parallel(true)
		windup_tw.tween_property(animated_sprite, "scale", _base_sprite_scale * Vector2(0.92, 1.08), 0.16)
		windup_tw.tween_property(animated_sprite, "position", -_facing_dir * 6.0, 0.16)
		windup_tw.tween_property(animated_sprite, "modulate", Color(1.25, 0.72, 0.65, 1.0), 0.16)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("zombie_attack", 0.12)

	await get_tree().create_timer(0.20).timeout
	if is_dead or state == State.STAGGER or not is_inside_tree():
		_reset_sprite_pose()
		_attack_in_progress = false
		return

	# 2. Выпад и удар
	if animated_sprite:
		var lunge_tw: Tween = create_tween().set_parallel(true)
		lunge_tw.tween_property(animated_sprite, "scale", _base_sprite_scale * Vector2(1.12, 0.92), 0.08)
		lunge_tw.tween_property(animated_sprite, "position", _facing_dir * 14.0, 0.08)
		lunge_tw.tween_property(animated_sprite, "modulate", _base_tint, 0.12)

	_spawn_zombie_claw_slash(_facing_dir)
	_execute_attack_hit()

	await get_tree().create_timer(0.18).timeout
	_reset_sprite_pose()
	_attack_in_progress = false
	if not is_dead and state == State.ATTACK:
		state = State.CHASE

func _execute_attack_hit() -> void:
	if attack_hitbox:
		attack_hitbox.position = _facing_dir * 24.0
		attack_hitbox.rotation = _facing_dir.angle()
		attack_hitbox.monitoring = true

	await get_tree().physics_frame
	if not is_dead and state != State.STAGGER and is_inside_tree():
		var hit_player: bool = false
		if attack_hitbox:
			for area: Area2D in attack_hitbox.get_overlapping_areas():
				var owner_node: Node = area.get_parent()
				if owner_node and owner_node.is_in_group("player") and owner_node.has_method("take_damage"):
					if _has_line_of_sight_to_player(owner_node as Node2D):
						_deal_damage_to_player(owner_node)
						hit_player = true
						break
		if not hit_player and player and is_instance_valid(player) and global_position.distance_to(player.global_position) <= attack_range + 12.0:
			if player.has_method("take_damage") and _has_line_of_sight_to_player(player):
				_deal_damage_to_player(player)

	if is_instance_valid(attack_hitbox):
		attack_hitbox.monitoring = false
		attack_hitbox.rotation = 0.0
		attack_hitbox.position = Vector2.ZERO

func _reset_sprite_pose() -> void:
	if animated_sprite:
		var rec_tw: Tween = create_tween().set_parallel(true)
		rec_tw.tween_property(animated_sprite, "scale", _base_sprite_scale, 0.12)
		rec_tw.tween_property(animated_sprite, "position", Vector2.ZERO, 0.12)
		rec_tw.tween_property(animated_sprite, "modulate", _base_tint, 0.12)

func _spawn_zombie_claw_slash(dir: Vector2) -> void:
	var base_a: float = dir.angle()
	var perp := Vector2(-dir.y, dir.x)
	for claw_idx: int in range(-1, 2):
		var claw := Line2D.new()
		claw.width = 5.5 if claw_idx == 0 else 3.5
		claw.default_color = Color(1.0, 0.18, 0.22, 0.92) if claw_idx == 0 else Color(0.92, 0.08, 0.14, 0.8)
		claw.begin_cap_mode = Line2D.LINE_CAP_ROUND
		claw.end_cap_mode = Line2D.LINE_CAP_ROUND
		claw.z_index = 14
		var offset_vec: Vector2 = perp * (float(claw_idx) * 8.0) + dir * 16.0
		var r: float = 28.0 if claw_idx == 0 else 23.0
		for step: int in range(8):
			var a: float = base_a + lerpf(-0.95, 0.95, float(step) / 7.0)
			claw.add_point(offset_vec + Vector2(cos(a), sin(a)) * r)
		add_child(claw)
		var tw: Tween = claw.create_tween().set_parallel(true)
		tw.tween_property(claw, "scale", Vector2(1.22, 1.22), 0.18)
		tw.tween_property(claw, "modulate:a", 0.0, 0.20)
		tw.chain().tween_callback(claw.queue_free)

func _has_line_of_sight_to_player(target: Node2D) -> bool:
	if not target or not is_inside_tree():
		return false
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, 12), target.global_position + Vector2(0, 12))
	query.collision_mask = 1
	query.collide_with_areas = false
	return space_state.intersect_ray(query).is_empty()

func _deal_damage_to_player(target: Node) -> void:
	var kb_dir: Vector2 = global_position.direction_to((target as Node2D).global_position) if target is Node2D else _facing_dir
	var eff_dmg: int = maxi(4, int(round(float(damage) * (0.65 if _lost_arm else 1.0))))
	var method_list: Array[Dictionary] = target.get_method_list()
	var arg_count: int = 3
	for m: Dictionary in method_list:
		if str(m.get("name", "")) == "take_damage":
			arg_count = (m.get("args", []) as Array).size()
			break
	if arg_count >= 6:
		target.call("take_damage", eff_dmg, kb_dir, attack_knockback, true, infection_chance, infection_buildup)
	else:
		target.call("take_damage", eff_dmg, kb_dir, attack_knockback)

func take_damage(amount: int, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 180.0, hit_info: Dictionary = {}) -> void:
	if is_dead:
		return

	var is_crit: bool = bool(hit_info.get("is_crit", false))
	var stagger_power: float = float(hit_info.get("stagger_power", 1.0))
	var dismember_chance: float = float(hit_info.get("dismember_chance", 0.12))
	var final_amount: int = amount

	var gore_tag: String = ""
	if dismember_allowed and not is_minion:
		gore_tag = _try_dismember(is_crit, dismember_chance, knockback_dir, hit_info)
		if _lost_head:
			final_amount = maxi(final_amount, health + 10)

	health = maxi(0, health - final_amount)
	update_health_bar(true)

	var gs: Node = get_node_or_null("/root/GameState")
	if gs:
		if gs.has_method("spawn_damage_number"):
			gs.call("spawn_damage_number", global_position, final_amount, is_crit, gore_tag)
		elif gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "-%d" % final_amount, Color(1.0, 0.9, 0.4))

	if blood_particles:
		blood_particles.restart()
		blood_particles.emitting = true

	var scene_root: Node = get_tree().current_scene if is_inside_tree() else null
	if is_instance_valid(scene_root) and randf() < 0.65:
		BloodDecalClass.spawn_at(scene_root, global_position + Vector2(randf_range(-10, 10), 28))

	if animated_sprite:
		animated_sprite.modulate = Color(1.0, 0.25, 0.25, 1.0)
		var tw: Tween = create_tween()
		tw.tween_property(animated_sprite, "modulate", _base_tint, 0.2)

	if knockback_dir != Vector2.ZERO:
		var effective_kb: float = knockback_force * clampf(1.0 - knockback_resistance, 0.12, 1.0)
		velocity = knockback_dir.normalized() * effective_kb

	if health <= 0:
		_die()
		return

	if stagger_power >= stagger_threshold or is_crit:
		state = State.STAGGER
		_stagger_timer = stagger_duration * (1.35 if is_crit else 1.0)
		_attack_in_progress = false
		_play_anim("hurt")
		_show_alert_badge("✦", Color(1.0, 0.92, 0.4), 0.45)
	elif state in [State.IDLE, State.PATROL, State.ALERT]:
		_enter_chase()

func _try_dismember(is_crit: bool, chance: float, impulse_dir: Vector2, hit_info: Dictionary) -> String:
	var dist: float = float(hit_info.get("distance", 150.0))
	var close_shot: bool = bool(hit_info.get("is_firearm", false)) and dist <= 130.0
	var effective_chance: float = chance + (0.28 if is_crit else 0.0) + (0.25 if close_shot else 0.0)
	if randf() > effective_chance:
		return ""

	var scene_root: Node = get_tree().current_scene if is_inside_tree() else null
	var audio: Node = get_node_or_null("/root/AudioManager")
	var flip_h: bool = animated_sprite.flip_h if animated_sprite else false

	# Обезглавливание (при крите, выстреле в упор или когда у зомби мало HP)
	if not _lost_head and (is_crit or close_shot or float(health) <= float(max_health) * 0.45) and randf() < 0.55:
		_lost_head = true
		if is_instance_valid(scene_root):
			var head_pos: Vector2 = global_position + Vector2(0.0, -32.0 * _base_sprite_scale.y)
			SeveredLimbClass.spawn_limb(scene_root, head_pos, "head", impulse_dir, _base_tint, _base_sprite_scale, flip_h)
			BloodDecalClass.spawn_at(scene_root, global_position + Vector2(0, 24), 1.3)
		if audio and audio.has_method("play_sfx"):
			audio.play_sfx("dismember", 0.08, 2.0)
		return "ХЕДШОТ!"

	# Отсечение руки (снижает урон и скорость атаки)
	if not _lost_arm:
		_lost_arm = true
		attack_cooldown *= 1.32
		if is_instance_valid(scene_root):
			var arm_pos: Vector2 = global_position + Vector2((-12.0 if flip_h else 12.0) * _base_sprite_scale.x, -8.0 * _base_sprite_scale.y)
			SeveredLimbClass.spawn_limb(scene_root, arm_pos, "arm", impulse_dir, _base_tint, _base_sprite_scale, flip_h)
		if audio and audio.has_method("play_sfx"):
			audio.play_sfx("dismember", 0.1, 0.5)
		if is_instance_valid(animated_sprite) and not is_instance_valid(_stump_marker):
			_stump_marker = Polygon2D.new()
			_stump_marker.polygon = PackedVector2Array([Vector2(-4, -3), Vector2(4, -3), Vector2(5, 3), Vector2(-5, 3)])
			_stump_marker.color = Color(0.76, 0.05, 0.07, 0.95)
			_stump_marker.position = Vector2((-10.0 if flip_h else 10.0) * _base_sprite_scale.x, -4.0 * _base_sprite_scale.y)
			_stump_marker.z_index = 2
			add_child(_stump_marker)
		return "ОТСЕЧЕНИЕ!"

	return ""

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	state = State.DEAD
	velocity = Vector2.ZERO

	if body_collision:
		body_collision.set_deferred("disabled", true)
	if attack_hitbox:
		attack_hitbox.set_deferred("monitoring", false)
	if hurtbox:
		hurtbox.set_deferred("monitoring", false)
		hurtbox.set_deferred("monitorable", false)
	if is_instance_valid(_alert_badge):
		_alert_badge.visible = false
	if is_instance_valid(_hp_bar):
		_hp_bar.set_health(0, max_health, false)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("zombie_death", 0.1)

	_play_anim("death")
	if blood_particles:
		blood_particles.amount = 26 if _lost_head else 20
		blood_particles.restart()
		blood_particles.emitting = true

	var scene_root: Node = get_tree().current_scene if is_inside_tree() else null
	if is_instance_valid(scene_root):
		BloodDecalClass.spawn_at(scene_root, global_position + Vector2(0, 28), 1.35 if _lost_head else 1.05)
		if dismember_allowed and not is_minion and not _lost_head and not _lost_arm and randf() < 0.25:
			_lost_arm = true
			var death_flip: bool = animated_sprite.flip_h if animated_sprite else false
			var arm_pos: Vector2 = global_position + Vector2((-12.0 if death_flip else 12.0) * _base_sprite_scale.x, -8.0 * _base_sprite_scale.y)
			SeveredLimbClass.spawn_limb(scene_root, arm_pos, "arm", -_facing_dir, _base_tint, _base_sprite_scale, death_flip)

	if not is_minion:
		var save_mgr: Node = get_node_or_null("/root/SaveManager")
		if save_mgr and save_mgr.has_method("register_dead_enemy"):
			save_mgr.register_dead_enemy(self)

	var gs: Node = get_node_or_null("/root/GameState")
	var scene_path: String = scene_root.scene_file_path if scene_root else ""
	var final_xp: int = 12 if is_minion else xp_reward
	if gs and gs.has_method("register_zombie_kill"):
		gs.register_zombie_kill(scene_path, final_xp)
	if gs and gs.has_method("spawn_floating_text"):
		gs.spawn_floating_text(global_position + Vector2(0, -16), "+%d XP" % final_xp, Color(0.55, 0.92, 1.0))

	_spawn_loot_drops()

	# Спавним постоянный труп и проигрываем анимацию падения
	var corpse_tex: Texture2D = null
	var corpse_flip: bool = false
	if animated_sprite and animated_sprite.sprite_frames:
		corpse_flip = animated_sprite.flip_h
		var anim_name: String = "death" if animated_sprite.sprite_frames.has_animation("death") else animated_sprite.animation
		if animated_sprite.sprite_frames.get_frame_count(anim_name) > 0:
			corpse_tex = animated_sprite.sprite_frames.get_frame_texture(anim_name, 0)

	if animated_sprite:
		var fall_angle: float = -88.0 if animated_sprite.flip_h else 88.0
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(animated_sprite, "rotation_degrees", fall_angle, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(animated_sprite, "position:y", 14.0, 0.28)
		tw.chain().tween_callback(func() -> void:
			if is_instance_valid(scene_root):
				ZombieCorpseClass.spawn_corpse(scene_root, global_position, corpse_tex, corpse_flip, _base_sprite_scale, _base_tint, _lost_head, _lost_arm)
			queue_free()
		)
	else:
		queue_free()

func _spawn_loot_drops() -> void:
	if is_minion:
		return
	var scene_root: Node = get_tree().current_scene if is_inside_tree() else null
	if not scene_root:
		return
	var coin_amount: int = randi_range(currency_drop_min, currency_drop_max)
	var coin: Area2D = PICKUP_SCENE.instantiate() as Area2D
	if coin:
		coin.set("is_dynamic_drop", true)
		coin.global_position = global_position + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
		scene_root.call_deferred("add_child", coin)
		coin.call_deferred("setup", 0, coin_amount)

	var roll: float = randf()
	if roll < 0.22:
		var bandage: Area2D = PICKUP_SCENE.instantiate() as Area2D
		if bandage:
			bandage.set("is_dynamic_drop", true)
			bandage.global_position = global_position + Vector2(randf_range(12.0, 22.0), randf_range(-8.0, 12.0))
			scene_root.call_deferred("add_child", bandage)
			bandage.call_deferred("setup", 2, 1)
	elif roll < 0.29:
		var ammo: Area2D = PICKUP_SCENE.instantiate() as Area2D
		if ammo:
			ammo.set("is_dynamic_drop", true)
			ammo.global_position = global_position + Vector2(randf_range(-20.0, 20.0), randf_range(6.0, 16.0))
			scene_root.call_deferred("add_child", ammo)
			ammo.call_deferred("setup", 5, randi_range(2, 3))

func update_health_bar(show_on_damage: bool = true) -> void:
	if is_instance_valid(_hp_bar):
		_hp_bar.set_health(float(health), float(max_health), show_on_damage)

func _pick_new_patrol_target() -> void:
	var angle: float = randf() * TAU
	var dist: float = randf_range(35.0, patrol_radius)
	var raw_pt: Vector2 = _spawn_pos + Vector2(cos(angle), sin(angle)) * dist
	if is_instance_valid(_nav_agent):
		var nav_map: RID = _nav_agent.get_navigation_map()
		if nav_map.is_valid() and NavigationServer2D.map_get_iteration_id(nav_map) > 0:
			raw_pt = NavigationServer2D.map_get_closest_point(nav_map, raw_pt)
	_patrol_target = raw_pt

func _check_if_stuck(delta: float, is_patrol: bool) -> void:
	_stuck_timer += delta
	if _stuck_timer < 0.55:
		return
	var moved: float = global_position.distance_to(_last_check_pos)
	_last_check_pos = global_position
	_stuck_timer = 0.0
	_unstick_from_walls()
	if moved < 6.0:
		if is_patrol:
			_pick_new_patrol_target()
		else:
			var tangent := Vector2(-_facing_dir.y, _facing_dir.x)
			if randf() < 0.5:
				tangent = -tangent
			velocity = tangent * chase_speed
			move_and_slide()

func _compute_steering_direction(desired_dir: Vector2) -> Vector2:
	if desired_dir == Vector2.ZERO:
		return Vector2.ZERO
	_steer_tick = (_steer_tick + 1) % 3
	if _steer_tick != 0 and _cached_steer_dir != Vector2.ZERO and _cached_steer_dir.dot(desired_dir) > 0.7:
		return _cached_steer_dir
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var origin: Vector2 = global_position + Vector2(0, 32)
	var angles: Array[float] = [0.0, 0.55, -0.55, 1.1, -1.1, 1.7, -1.7]
	var exclude: Array[RID] = [get_rid()]
	if player:
		exclude.append(player.get_rid())

	for a: float in angles:
		var cand: Vector2 = desired_dir.rotated(a).normalized()
		var query := PhysicsRayQueryParameters2D.create(origin, origin + cand * 40.0)
		query.collision_mask = 1
		query.exclude = exclude
		query.collide_with_areas = false
		var hit: Dictionary = space_state.intersect_ray(query)
		if hit.is_empty():
			_cached_steer_dir = cand
			return cand
	_cached_steer_dir = desired_dir
	return desired_dir

func _compute_separation() -> Vector2:
	var push := Vector2.ZERO
	for other: Node in get_tree().get_nodes_in_group("enemy"):
		if other == self or not (other is Node2D) or not is_instance_valid(other):
			continue
		var diff: Vector2 = global_position - (other as Node2D).global_position
		var d2: float = diff.length_squared()
		if d2 > 0.0001 and d2 < 1024.0:
			var d: float = sqrt(d2)
			push += (diff / d) * ((32.0 - d) / 32.0)
	return push

func _update_facing(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		_facing_dir = dir.normalized()
	if animated_sprite and absf(dir.x) > 0.08:
		animated_sprite.flip_h = dir.x < 0.0

func _play_anim(anim_name: String) -> void:
	if not animated_sprite or not animated_sprite.sprite_frames:
		return
	var target_anim: String = anim_name
	if not animated_sprite.sprite_frames.has_animation(target_anim):
		target_anim = "walk"
	if target_anim == "walk":
		_shamble_phase += get_physics_process_delta_time() * 9.5
		animated_sprite.rotation_degrees = sin(_shamble_phase) * 3.5
	else:
		animated_sprite.rotation_degrees = lerpf(animated_sprite.rotation_degrees, 0.0, 0.25)
	if animated_sprite.animation != target_anim or not animated_sprite.is_playing():
		animated_sprite.play(target_anim)

func _ensure_animations() -> void:
	if not animated_sprite:
		return
	var sf: SpriteFrames = animated_sprite.sprite_frames
	if sf == null:
		sf = SpriteFrames.new()
		animated_sprite.sprite_frames = sf

	var tex: Texture2D = load("res://assets/sprites/zombie_student_sheet.png") as Texture2D
	if not tex:
		return

	if not sf.has_animation("idle"):
		sf.add_animation("idle")
		sf.set_animation_loop("idle", true)
		sf.set_animation_speed("idle", 2.0)
		var f := AtlasTexture.new()
		f.atlas = tex
		f.region = Rect2(570, 0, 95, 130)
		sf.add_frame("idle", f)

	if not sf.has_animation("attack"):
		sf.add_animation("attack")
		sf.set_animation_loop("attack", false)
		sf.set_animation_speed("attack", 10.0)
		for rx: int in [570, 665]:
			var af := AtlasTexture.new()
			af.atlas = tex
			af.region = Rect2(rx, 0, 95, 130)
			sf.add_frame("attack", af)

	if not sf.has_animation("hurt"):
		sf.add_animation("hurt")
		sf.set_animation_loop("hurt", false)
		sf.set_animation_speed("hurt", 8.0)
		var hf := AtlasTexture.new()
		hf.atlas = tex
		hf.region = Rect2(95, 0, 95, 130)
		sf.add_frame("hurt", hf)

	if not sf.has_animation("death"):
		sf.add_animation("death")
		sf.set_animation_loop("death", false)
		sf.set_animation_speed("death", 6.0)
		for rx: int in [665, 285]:
			var df := AtlasTexture.new()
			df.atlas = tex
			df.region = Rect2(rx, 0, 95, 130)
			sf.add_frame("death", df)
