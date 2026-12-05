extends CharacterBody2D

signal boss_fight_started
signal boss_defeated

enum State { INACTIVE, INTRO, CHASE, SWEEP, CHARGE_TELEGRAPH, CHARGE_DASH, SUMMON, SLAM_TELEGRAPH, COMBO, ACID_VOLLEY, DEAD }

const ZOMBIE_SCENE: PackedScene = preload("res://scenes/entities/enemies/zombie.tscn")
const RUNNER_SCENE: PackedScene = preload("res://scenes/entities/enemies/zombie_runner.tscn")
const SPITTER_SCENE: PackedScene = preload("res://scenes/entities/enemies/zombie_spitter.tscn")
const ACID_SCENE: PackedScene = preload("res://scenes/entities/enemies/acid_projectile.tscn")
const PICKUP_SCENE: PackedScene = preload("res://scenes/world/pickup.tscn")

@export var boss_name: String = "ЗАРАЖЁННЫЙ ДЕКАН"
@export var max_health: int = 1450
@export var base_speed: float = 108.0
@export var sweep_damage: int = 28
@export var charge_damage: int = 36
@export var slam_damage: int = 40
@export var slam_radius: float = 180.0

var health: int = 1450
var phase: int = 1
var state: State = State.INACTIVE
var is_dead: bool = false
var player: CharacterBody2D = null

var _action_cooldown: float = 0.7
var _charge_dir: Vector2 = Vector2.DOWN
var _charge_timer: float = 0.0
var _charge_chain_left: int = 0
var _minion_resummon_timer: float = 11.0
var _flare_exposed_timer: float = 0.0
var _base_tint: Color = Color(0.95, 0.85, 0.85, 1.0)
var _spawned_minions: Array[Node] = []
var _attack_epoch: int = 0
var _active_telegraphs: Array[Node] = []
var _intro_layer: CanvasLayer = null

@onready var animated_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var body_collision: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var hurtbox: Area2D = get_node_or_null("Hurtbox")
@onready var rage_particles: CPUParticles2D = get_node_or_null("RageParticles")
@onready var blood_particles: CPUParticles2D = get_node_or_null("BloodParticles")
@onready var telegraph_line: Line2D = get_node_or_null("TelegraphLine")

func _ready() -> void:
	add_to_group("enemy")
	add_to_group("enemies")
	add_to_group("boss")
	health = max_health
	player = get_tree().get_first_node_in_group("player") as CharacterBody2D

	if telegraph_line:
		telegraph_line.visible = false
	if rage_particles:
		rage_particles.emitting = false

	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.boss_defeated:
		queue_free()

func _exit_tree() -> void:
	_attack_epoch += 1
	_clear_telegraphs()
	if is_instance_valid(_intro_layer):
		_intro_layer.queue_free()
		_intro_layer = null
	var hud: Node = get_node_or_null("/root/PlayerHud")
	if hud and hud.has_method("hide_boss_bar"):
		hud.hide_boss_bar()

func _clear_telegraphs() -> void:
	if telegraph_line and is_instance_valid(telegraph_line):
		telegraph_line.visible = false
	for node: Node in _active_telegraphs:
		if is_instance_valid(node):
			node.queue_free()
	_active_telegraphs.clear()

func _clamp_arena_pos(raw_pos: Vector2) -> Vector2:
	return Vector2(clampf(raw_pos.x, -340.0, 210.0), clampf(raw_pos.y, -15.0, 225.0))

func start_boss_fight() -> void:
	if state != State.INACTIVE or is_dead:
		return
	_attack_epoch += 1
	var epoch: int = _attack_epoch
	state = State.INTRO
	player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	boss_fight_started.emit()

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio:
		if audio.has_method("play_music"):
			audio.play_music("boss", 0.5)
		if audio.has_method("play_sfx"):
			audio.play_sfx("boss_roar", 0.03)

	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("request_camera_shake"):
		gs.request_camera_shake(14.0, 0.65)

	var hud: Node = get_node_or_null("/root/PlayerHud")
	if hud and hud.has_method("show_boss_bar"):
		hud.show_boss_bar(boss_name, health, max_health, phase)

	if animated_sprite:
		animated_sprite.play("walk")

	await _play_boss_intro_camera()
	if not is_dead and is_inside_tree() and epoch == _attack_epoch:
		state = State.CHASE

## Кинематографическое представление босса с наездом камеры и титром угрозы.
func _play_boss_intro_camera() -> void:
	var tree: SceneTree = get_tree() if is_inside_tree() else null
	if tree == null or not is_instance_valid(tree.current_scene):
		return
	var cam: Camera2D = player.get_node_or_null("Camera2D") as Camera2D if is_instance_valid(player) else null
	_intro_layer = CanvasLayer.new()
	_intro_layer.layer = 50
	var banner := Label.new()
	banner.text = "ЗАРАЖЁННЫЙ ДЕКАН — ХРАНИТЕЛЬ ЗАЧЁТКИ"
	banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner.offset_top = 48.0
	banner.offset_bottom = 96.0
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 24)
	banner.add_theme_color_override("font_color", Color(1.0, 0.32, 0.28))
	banner.add_theme_color_override("font_outline_color", Color.BLACK)
	banner.add_theme_constant_override("outline_size", 5)
	banner.modulate.a = 0.0
	_intro_layer.add_child(banner)
	tree.current_scene.call_deferred("add_child", _intro_layer)

	var btw: Tween = banner.create_tween()
	btw.tween_property(banner, "modulate:a", 1.0, 0.25)
	btw.tween_interval(0.75)
	btw.tween_property(banner, "modulate:a", 0.0, 0.30)

	if cam and is_instance_valid(cam):
		var c_tw: Tween = cam.create_tween()
		c_tw.tween_property(cam, "zoom", Vector2(1.52, 1.52), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tree.create_timer(0.95).timeout
		if is_instance_valid(cam):
			var r_tw: Tween = cam.create_tween()
			r_tw.tween_property(cam, "zoom", Vector2(1.35, 1.35), 0.35).set_trans(Tween.TRANS_CUBIC)
		if is_inside_tree():
			await tree.create_timer(0.32).timeout
		if is_instance_valid(cam):
			cam.zoom = Vector2(1.35, 1.35)
	else:
		await tree.create_timer(1.0).timeout

	if is_instance_valid(_intro_layer):
		_intro_layer.queue_free()
		_intro_layer = null

func _physics_process(delta: float) -> void:
	if is_dead or state == State.INACTIVE:
		return

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as CharacterBody2D

	if _action_cooldown > 0.0:
		_action_cooldown -= delta
	if _flare_exposed_timer > 0.0:
		_flare_exposed_timer = maxf(0.0, _flare_exposed_timer - delta)

	if phase >= 3:
		_minion_resummon_timer -= delta

	match state:
		State.INTRO:
			velocity = Vector2.ZERO
		State.CHASE:
			_process_chase(delta)
		State.CHARGE_DASH:
			_process_charge_dash(delta)
		State.SWEEP, State.CHARGE_TELEGRAPH, State.SUMMON, State.SLAM_TELEGRAPH, State.COMBO, State.ACID_VOLLEY:
			velocity = velocity.move_toward(Vector2.ZERO, 1200.0 * delta)
			move_and_slide()

func _process_chase(delta: float) -> void:
	if not player or not is_instance_valid(player) or ("is_dead" in player and bool(player.is_dead)):
		velocity = Vector2.ZERO
		return

	var speed_mult: float = 1.0 if phase == 1 else (1.32 if phase == 2 else 1.55)
	var dist: float = global_position.distance_to(player.global_position)
	var dir: Vector2 = global_position.direction_to(player.global_position)

	velocity = dir * (base_speed * speed_mult)
	if animated_sprite:
		if absf(dir.x) > 0.08:
			animated_sprite.flip_h = dir.x < 0.0
		if not animated_sprite.is_playing():
			animated_sprite.play("walk")
	move_and_slide()

	if _action_cooldown > 0.0:
		return

	# Выбор атаки по фазе и дистанции (исключает безопасный кайт издалека)
	if phase >= 3 and _minion_resummon_timer <= 0.0 and _count_alive_minions() < 3:
		_minion_resummon_timer = 11.0
		_perform_summon(2)
		return

	if dist > 165.0 and randf() < (0.48 if phase == 1 else 0.56):
		_perform_acid_volley()
	elif phase >= 2 and dist < 185.0 and randf() < (0.38 if phase == 2 else 0.48):
		_perform_ground_slam()
	elif phase >= 2 and dist < 120.0 and randf() < (0.44 if phase == 2 else 0.60):
		_perform_combo_attack()
	elif dist > 140.0 and dist < 460.0 and randf() < 0.72:
		_perform_charge(2 if phase >= 2 else 1)
	elif dist <= 116.0:
		_perform_sweep_attack()

func _perform_sweep_attack() -> void:
	var epoch: int = _attack_epoch
	state = State.SWEEP
	_action_cooldown = 1.1 if phase == 1 else 0.82

	var dir: Vector2 = global_position.direction_to(player.global_position) if player else Vector2.DOWN
	if animated_sprite:
		if absf(dir.x) > 0.08:
			animated_sprite.flip_h = dir.x < 0.0
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("attack"):
			animated_sprite.play("attack")
		animated_sprite.modulate = Color(1.0, 0.72, 0.45)

	var tele_cone := _spawn_sweep_telegraph(dir, 112.0)
	var windup: float = 0.36 if phase == 1 else 0.27
	var tree_sw: SceneTree = get_tree() if is_inside_tree() else null
	if tree_sw == null:
		return
	await tree_sw.create_timer(windup).timeout
	if is_instance_valid(tele_cone):
		_active_telegraphs.erase(tele_cone)
		tele_cone.queue_free()
	if is_dead or not is_inside_tree() or epoch != _attack_epoch:
		return

	_spawn_sweep_arc(dir, 102.0, Color(1.0, 0.45, 0.2, 0.88))
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("melee_swing", 0.06, 2.0)

	if player and is_instance_valid(player):
		var to_p: Vector2 = player.global_position - global_position
		if to_p.length() <= 116.0 and (to_p.length() <= 24.0 or to_p.normalized().dot(dir) >= 0.22):
			_hit_player_with_infection(player, sweep_damage, to_p.normalized(), 260.0, 0.22, 22.0)

	if animated_sprite:
		animated_sprite.modulate = _base_tint

	var tree_sw2: SceneTree = get_tree() if is_inside_tree() else null
	if tree_sw2 == null:
		return
	await tree_sw2.create_timer(0.22).timeout
	if not is_dead and is_inside_tree() and epoch == _attack_epoch:
		state = State.CHASE

## Универсальный удар босса с вероятностью заражения.
func _hit_player_with_infection(target: Node, dmg: int, kb_dir: Vector2, kb_force: float, inf_chance: float = 0.22, inf_buildup: float = 22.0) -> void:
	if not is_instance_valid(target) or not target.has_method("take_damage"):
		return
	var method_list: Array[Dictionary] = target.get_method_list()
	var arg_count: int = 3
	for m: Dictionary in method_list:
		if str(m.get("name", "")) == "take_damage":
			arg_count = (m.get("args", []) as Array).size()
			break
	if arg_count >= 6:
		target.call("take_damage", dmg, kb_dir, kb_force, true, inf_chance, inf_buildup)
	else:
		target.call("take_damage", dmg, kb_dir, kb_force)

func _spawn_sweep_telegraph(dir: Vector2, radius: float) -> Polygon2D:
	var cone := Polygon2D.new()
	var pts := PackedVector2Array([Vector2.ZERO])
	var base_a: float = dir.angle()
	for i: int in range(13):
		var a: float = base_a + lerpf(-1.28, 1.28, float(i) / 12.0)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	cone.polygon = pts
	cone.color = Color(1.0, 0.22, 0.16, 0.28)
	cone.z_index = 1
	add_child(cone)
	_active_telegraphs.append(cone)
	var tw: Tween = cone.create_tween()
	tw.tween_property(cone, "color:a", 0.5, 0.25)
	return cone

func _perform_charge(chain_count: int = 1) -> void:
	var epoch: int = _attack_epoch
	_charge_chain_left = maxi(1, chain_count) - 1
	state = State.CHARGE_TELEGRAPH
	_action_cooldown = 1.3 if phase == 1 else 0.95
	if not player or not is_instance_valid(player):
		state = State.CHASE
		return

	_charge_dir = global_position.direction_to(player.global_position)
	if animated_sprite and absf(_charge_dir.x) > 0.08:
		animated_sprite.flip_h = _charge_dir.x < 0.0

	if telegraph_line:
		telegraph_line.visible = true
		telegraph_line.clear_points()
		telegraph_line.add_point(Vector2.ZERO)
		telegraph_line.add_point(_charge_dir * 340.0)
		telegraph_line.default_color = Color(1.0, 0.15, 0.15, 0.78)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("zombie_aggro", 0.05, 2.0)

	var tree_ch: SceneTree = get_tree() if is_inside_tree() else null
	if tree_ch == null:
		return
	await tree_ch.create_timer(0.55 if phase == 1 else 0.42).timeout
	if telegraph_line:
		telegraph_line.visible = false
	if is_dead or not is_inside_tree() or epoch != _attack_epoch:
		return

	state = State.CHARGE_DASH
	_charge_timer = 0.44
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("dash", 0.05, 3.0)

func _process_charge_dash(delta: float) -> void:
	_charge_timer -= delta
	var dash_spd: float = 480.0 if phase == 1 else 560.0
	velocity = _charge_dir * dash_spd
	move_and_slide()

	if player and is_instance_valid(player) and global_position.distance_to(player.global_position) <= 62.0:
		_charge_chain_left = 0
		_hit_player_with_infection(player, charge_damage, _charge_dir, 340.0, 0.25, 26.0)
		_end_charge(false)
		return

	if get_slide_collision_count() > 0:
		_charge_chain_left = 0
		var gs: Node = get_node_or_null("/root/GameState")
		if gs:
			if gs.has_method("request_camera_shake"):
				gs.request_camera_shake(9.0, 0.25)
			if gs.has_method("spawn_floating_text"):
				gs.spawn_floating_text(global_position + Vector2(0, -30), "Оглушён!", Color(1.0, 0.9, 0.4))
		_end_charge(true)
	elif _charge_timer <= 0.0:
		if _charge_chain_left > 0 and player and is_instance_valid(player):
			_charge_chain_left -= 1
			_charge_dir = global_position.direction_to(player.global_position)
			if animated_sprite and absf(_charge_dir.x) > 0.08:
				animated_sprite.flip_h = _charge_dir.x < 0.0
			_charge_timer = 0.36
			var audio: Node = get_node_or_null("/root/AudioManager")
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("dash", 0.05, 3.0)
		else:
			_end_charge(false)

func _end_charge(wall_stun: bool = false) -> void:
	velocity = Vector2.ZERO
	if wall_stun:
		var epoch: int = _attack_epoch
		state = State.INTRO
		_action_cooldown = 1.45
		var tree_ec: SceneTree = get_tree() if is_inside_tree() else null
		if tree_ec == null:
			return
		await tree_ec.create_timer(0.45).timeout
		if not is_dead and is_inside_tree() and epoch == _attack_epoch:
			state = State.CHASE
	elif not is_dead:
		state = State.CHASE

func _perform_summon(count: int) -> void:
	var epoch: int = _attack_epoch
	state = State.SUMMON
	_action_cooldown = 1.4

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("minion_spawn", 0.05, 2.0)

	var to_spawn: int = mini(count, maxi(0, 4 - _count_alive_minions()))
	var tree_sum: SceneTree = get_tree() if is_inside_tree() else null
	if tree_sum == null:
		return
	var scene_root: Node = tree_sum.current_scene
	for i: int in range(to_spawn):
		var angle: float = (TAU / float(maxi(1, to_spawn))) * float(i) + randf_range(-0.3, 0.3)
		var spawn_pos: Vector2 = _clamp_arena_pos(global_position + Vector2(cos(angle), sin(angle)) * randf_range(75.0, 120.0))
		_spawn_portal_effect(spawn_pos)

		if is_instance_valid(scene_root):
			var packed: PackedScene = SPITTER_SCENE if (phase >= 3 and i == to_spawn - 1) else (RUNNER_SCENE if phase >= 2 else ZOMBIE_SCENE)
			var minion: Node = packed.instantiate()
			if minion is Node2D:
				(minion as Node2D).global_position = spawn_pos
			scene_root.call_deferred("add_child", minion)
			if minion.has_method("configure_as_minion"):
				minion.call_deferred("configure_as_minion")
			_spawned_minions.append(minion)

	await tree_sum.create_timer(0.7).timeout
	if not is_dead and is_inside_tree() and epoch == _attack_epoch:
		state = State.CHASE

func _spawn_portal_effect(world_pos: Vector2) -> void:
	var scene_root: Node = get_tree().current_scene if is_inside_tree() else null
	if not is_instance_valid(scene_root):
		return
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i: int in range(16):
		var a: float = (TAU / 16.0) * float(i)
		pts.append(Vector2(cos(a), sin(a)) * 26.0)
	ring.polygon = pts
	ring.color = Color(0.55, 0.15, 0.85, 0.78)
	ring.global_position = world_pos
	ring.z_index = 2
	scene_root.call_deferred("add_child", ring)

	var tw: Tween = ring.create_tween().set_parallel(true)
	ring.scale = Vector2(0.2, 0.2)
	tw.tween_property(ring, "scale", Vector2(1.4, 1.4), 0.55)
	tw.tween_property(ring, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(ring.queue_free)

func _perform_ground_slam() -> void:
	var epoch: int = _attack_epoch
	state = State.SLAM_TELEGRAPH
	_action_cooldown = 1.55

	var aoe_zone := Polygon2D.new()
	var pts := PackedVector2Array()
	for i: int in range(28):
		var a: float = (TAU / 28.0) * float(i)
		pts.append(Vector2(cos(a), sin(a)) * slam_radius)
	aoe_zone.polygon = pts
	aoe_zone.color = Color(1.0, 0.12, 0.12, 0.22)
	aoe_zone.z_index = 1
	add_child(aoe_zone)
	_active_telegraphs.append(aoe_zone)

	var fill_zone := Polygon2D.new()
	fill_zone.polygon = pts
	fill_zone.color = Color(1.0, 0.3, 0.15, 0.35)
	fill_zone.scale = Vector2(0.15, 0.15)
	aoe_zone.add_child(fill_zone)

	var tw: Tween = fill_zone.create_tween()
	tw.tween_property(fill_zone, "scale", Vector2.ONE, 0.84)

	var tree_sl: SceneTree = get_tree() if is_inside_tree() else null
	if tree_sl == null:
		return
	await tree_sl.create_timer(0.86).timeout
	if is_instance_valid(aoe_zone):
		_active_telegraphs.erase(aoe_zone)
		aoe_zone.queue_free()
	if is_dead or not is_inside_tree() or epoch != _attack_epoch:
		return

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("slam", 0.04, 3.0)

	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("request_camera_shake"):
		gs.request_camera_shake(15.0, 0.4)

	_spawn_shockwave_ring()

	if player and is_instance_valid(player):
		var d: float = global_position.distance_to(player.global_position)
		if d <= slam_radius:
			var kb: Vector2 = global_position.direction_to(player.global_position)
			_hit_player_with_infection(player, slam_damage, kb, 350.0, 0.22, 24.0)

	# В 3-й фазе — вторая расширенная ударная волна, не дающая просто стоять на краю круга
	if phase >= 3:
		await tree_sl.create_timer(0.42).timeout
		if not is_dead and is_inside_tree() and epoch == _attack_epoch:
			_spawn_shockwave_ring()
			if gs and gs.has_method("request_camera_shake"):
				gs.request_camera_shake(12.0, 0.3)
			if player and is_instance_valid(player):
				var d2: float = global_position.distance_to(player.global_position)
				if d2 <= slam_radius * 1.15:
					_hit_player_with_infection(player, int(round(float(slam_damage) * 0.72)), global_position.direction_to(player.global_position), 290.0, 0.18, 18.0)

	await tree_sl.create_timer(0.32).timeout
	if not is_dead and is_inside_tree() and epoch == _attack_epoch:
		state = State.CHASE

## Дальнобойный залп мутировавшей кислоты против безопасного кайта с расстояния.
func _perform_acid_volley() -> void:
	var epoch: int = _attack_epoch
	state = State.ACID_VOLLEY
	_action_cooldown = 1.45 if phase == 1 else 1.15
	if not player or not is_instance_valid(player):
		state = State.CHASE
		return

	var aim: Vector2 = global_position.direction_to(player.global_position)
	if animated_sprite:
		if absf(aim.x) > 0.08:
			animated_sprite.flip_h = aim.x < 0.0
		animated_sprite.modulate = Color(0.55, 1.0, 0.45, 1.0)

	var tele_cone := _spawn_sweep_telegraph(aim, 145.0)
	tele_cone.color = Color(0.35, 0.95, 0.25, 0.26)
	var tree_av: SceneTree = get_tree() if is_inside_tree() else null
	if tree_av == null:
		return
	await tree_av.create_timer(0.52).timeout
	if is_instance_valid(tele_cone):
		_active_telegraphs.erase(tele_cone)
		tele_cone.queue_free()
	if animated_sprite:
		animated_sprite.modulate = _base_tint
	if is_dead or not is_inside_tree() or epoch != _attack_epoch:
		return

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("spit_shoot", 0.05, 1.5)

	var scene_root: Node = tree_av.current_scene
	var count: int = 3 if phase == 1 else (5 if phase == 2 else 7)
	var arc_rad: float = deg_to_rad(38.0 if phase == 1 else 62.0)
	var base_aim: Vector2 = global_position.direction_to(player.global_position) if is_instance_valid(player) else aim
	var acid_dmg: int = 15 + phase * 2
	var acid_spd: float = 310.0 if phase == 1 else 360.0
	for i: int in range(count):
		var frac: float = 0.0 if count == 1 else (float(i) / float(count - 1) - 0.5)
		var dir: Vector2 = base_aim.rotated(frac * arc_rad).normalized()
		if is_instance_valid(scene_root):
			var proj := ACID_SCENE.instantiate() as Area2D
			if proj:
				proj.global_position = global_position + dir * 28.0
				scene_root.call_deferred("add_child", proj)
				if proj.has_method("setup"):
					proj.call_deferred("setup", dir, acid_dmg, acid_spd, 0.16, 18.0)

	await tree_av.create_timer(0.28).timeout
	if not is_dead and is_inside_tree() and epoch == _attack_epoch:
		state = State.CHASE

func _spawn_shockwave_ring() -> void:
	var ring := Line2D.new()
	ring.width = 9.0
	ring.default_color = Color(1.0, 0.35, 0.18, 0.9)
	ring.closed = true
	for i: int in range(24):
		var a: float = (TAU / 24.0) * float(i)
		ring.add_point(Vector2(cos(a), sin(a)) * 20.0)
	add_child(ring)

	var tw: Tween = ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(slam_radius / 20.0, slam_radius / 20.0), 0.32)
	tw.tween_property(ring, "modulate:a", 0.0, 0.32)
	tw.chain().tween_callback(ring.queue_free)

func _perform_combo_attack() -> void:
	var epoch: int = _attack_epoch
	state = State.COMBO
	_action_cooldown = 1.35
	var tree_cb: SceneTree = get_tree() if is_inside_tree() else null
	if tree_cb == null:
		return
	for i: int in range(3):
		if is_dead or not is_inside_tree() or epoch != _attack_epoch:
			return
		var dir: Vector2 = global_position.direction_to(player.global_position) if player else Vector2.DOWN
		velocity = dir * 245.0
		move_and_slide()
		_spawn_sweep_arc(dir, 95.0, Color(1.0, 0.18, 0.38, 0.9))
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio and audio.has_method("play_sfx"):
			audio.play_sfx("melee_swing", 0.1, 2.0)
		if player and is_instance_valid(player) and global_position.distance_to(player.global_position) <= 95.0:
			_hit_player_with_infection(player, int(round(sweep_damage * 0.78)), dir, 195.0, 0.18, 16.0)
		await tree_cb.create_timer(0.24).timeout

	if not is_dead and is_inside_tree() and epoch == _attack_epoch:
		state = State.CHASE

func _spawn_sweep_arc(dir: Vector2, radius: float, col: Color) -> void:
	var base_a: float = dir.angle()
	for layer_i: int in range(3):
		var arc := Line2D.new()
		arc.width = 14.0 - float(layer_i) * 3.5
		arc.default_color = col if layer_i == 0 else Color(1.0, 0.85, 0.45, 0.85)
		arc.begin_cap_mode = Line2D.LINE_CAP_ROUND
		arc.end_cap_mode = Line2D.LINE_CAP_ROUND
		arc.z_index = 12 + layer_i
		var r: float = radius - float(layer_i) * 10.0
		for i: int in range(13):
			var a: float = base_a + lerpf(-1.35, 1.35, float(i) / 12.0)
			arc.add_point(Vector2(cos(a), sin(a)) * r)
		add_child(arc)
		var tw: Tween = arc.create_tween().set_parallel(true)
		tw.tween_property(arc, "scale", Vector2(1.16, 1.16), 0.22)
		tw.tween_property(arc, "modulate:a", 0.0, 0.24)
		tw.chain().tween_callback(arc.queue_free)

## Ослепляет босса и сбивает пулевую броню при попадании аварийного фальшфейера.
func on_flare_flash(duration: float = 4.5) -> void:
	if is_dead or state == State.INACTIVE:
		return
	var was_armored: bool = _flare_exposed_timer <= 0.0 and phase >= 2
	_flare_exposed_timer = maxf(_flare_exposed_timer, duration)
	if was_armored:
		var gs: Node = get_node_or_null("/root/GameState")
		if gs and gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position + Vector2(0, -34), "ОСЛЕПЛЁН ВСПЫШКОЙ! Броня снята!", Color(1.0, 0.72, 0.32))

func take_damage(amount: int, _knockback_dir: Vector2 = Vector2.ZERO, _knockback_force: float = 0.0, hit_info: Dictionary = {}) -> void:
	if is_dead or state == State.INACTIVE:
		return

	var final_amount: int = amount
	var is_firearm: bool = bool(hit_info.get("is_firearm", false))
	var armor_blocked: bool = false
	if is_firearm and phase >= 2 and _flare_exposed_timer <= 0.0:
		final_amount = maxi(1, int(round(float(amount) * 0.65)))
		armor_blocked = true

	health = maxi(0, health - final_amount)

	var gs: Node = get_node_or_null("/root/GameState")
	if gs:
		var tag: String = "БРОНЯ!" if armor_blocked else ""
		if gs.has_method("spawn_damage_number"):
			gs.call("spawn_damage_number", global_position, final_amount, bool(hit_info.get("is_crit", false)), tag)
		elif gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "-%d %s" % [final_amount, tag], Color(1.0, 0.88, 0.35))

	if blood_particles:
		blood_particles.restart()
		blood_particles.emitting = true

	if animated_sprite:
		animated_sprite.modulate = Color(1.0, 0.3, 0.3, 1.0)
		var tw: Tween = create_tween()
		tw.tween_property(animated_sprite, "modulate", _base_tint, 0.15)

	_check_phase_transition()

	var hud: Node = get_node_or_null("/root/PlayerHud")
	if hud and hud.has_method("update_boss_bar"):
		hud.update_boss_bar(boss_name, health, max_health, phase)

	if health <= 0:
		_die()

func _check_phase_transition() -> void:
	var hp_ratio: float = float(health) / maxf(float(max_health), 1.0)
	if phase == 1 and hp_ratio <= 0.68 and health > 0:
		phase = 2
		_attack_epoch += 1
		_clear_telegraphs()
		_base_tint = Color(1.0, 0.58, 0.45, 1.0)
		if animated_sprite:
			animated_sprite.modulate = _base_tint
		if rage_particles:
			rage_particles.emitting = true
		_on_phase_roar("ФАЗА 2: ЯРОСТЬ ДЕКАНА!")
		_perform_summon(2)
	elif phase == 2 and hp_ratio <= 0.35 and health > 0:
		phase = 3
		_attack_epoch += 1
		_clear_telegraphs()
		_base_tint = Color(1.0, 0.32, 0.55, 1.0)
		if animated_sprite:
			animated_sprite.modulate = _base_tint
		_on_phase_roar("ФАЗА 3: ФИНАЛЬНОЕ БЕЗУМИЕ!")
		_perform_summon(3)

func _on_phase_roar(banner_text: String) -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("boss_roar", 0.03, 2.0)
	var gs: Node = get_node_or_null("/root/GameState")
	if gs:
		if gs.has_method("request_camera_shake"):
			gs.request_camera_shake(13.0, 0.45)
		if gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position + Vector2(0, -35), banner_text, Color(1.0, 0.25, 0.25))

func _count_alive_minions() -> int:
	var count: int = 0
	for m: Node in _spawned_minions:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			if "is_dead" in m and not bool(m.is_dead):
				count += 1
	return count

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	state = State.DEAD
	_attack_epoch += 1
	_clear_telegraphs()
	velocity = Vector2.ZERO
	if body_collision:
		body_collision.set_deferred("disabled", true)
	if hurtbox:
		hurtbox.set_deferred("monitoring", false)
		hurtbox.set_deferred("monitorable", false)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("boss_roar", 0.02, 2.0)

	var hud: Node = get_node_or_null("/root/PlayerHud")
	if hud and hud.has_method("hide_boss_bar"):
		hud.hide_boss_bar()

	var gs: Node = get_node_or_null("/root/GameState")
	if gs:
		if gs.has_method("request_camera_shake"):
			gs.request_camera_shake(16.0, 0.7)
		if gs.has_method("add_xp"):
			gs.add_xp(160)
		if gs.has_method("mark_boss_defeated"):
			gs.mark_boss_defeated()

	var save_mgr: Node = get_node_or_null("/root/SaveManager")
	if save_mgr and save_mgr.has_method("register_dead_enemy"):
		save_mgr.register_dead_enemy(self)

	# Убиваем оставшихся миньонов
	for m: Node in _spawned_minions:
		if is_instance_valid(m) and m.has_method("take_damage"):
			m.take_damage(999)

	_spawn_boss_rewards()
	boss_defeated.emit()

	if animated_sprite:
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("death"):
			animated_sprite.play("death")
		var tw: Tween = create_tween()
		tw.tween_property(animated_sprite, "modulate:a", 0.0, 0.9)
		tw.tween_callback(queue_free)
	else:
		queue_free()

func _spawn_boss_rewards() -> void:
	var scene_root: Node = get_tree().current_scene
	if not scene_root:
		return

	var base_pos: Vector2 = _clamp_arena_pos(global_position)

	# Крупный дроп валюты (5 х 30₽ = 150₽)
	for i: int in range(5):
		var angle: float = (TAU / 5.0) * float(i)
		var coin := PICKUP_SCENE.instantiate() as Area2D
		if coin:
			coin.set("is_dynamic_drop", true)
			coin.global_position = _clamp_arena_pos(base_pos + Vector2(cos(angle), sin(angle)) * 42.0)
			scene_root.call_deferred("add_child", coin)
			coin.call_deferred("setup", 0, 30)

	# Ключ выхода / предмет финала
	var key_pickup := PICKUP_SCENE.instantiate() as Area2D
	if key_pickup:
		key_pickup.set("is_dynamic_drop", true)
		key_pickup.global_position = base_pos
		scene_root.call_deferred("add_child", key_pickup)
		key_pickup.call_deferred("setup", 3, 1)
