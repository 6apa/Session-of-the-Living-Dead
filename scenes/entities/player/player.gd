extends CharacterBody2D

const WeaponDataClass = preload("res://scenes/weapons/weapon_data.gd")

@export var speed: float = 142.0
@export var run_speed: float = 228.0
@export var dash_speed: float = 475.0
@export var dash_duration: float = 0.16
@export var dash_cooldown: float = 0.52
@export var dash_stamina_cost: float = 22.0
@export var light_attack_stamina: float = 12.0
@export var heavy_attack_stamina: float = 30.0
@export var heavy_damage_multiplier: float = 1.85
@export var sprint_stamina_drain: float = 24.0
@export var stamina_regen_rate: float = 22.0
@export var acceleration: float = 1650.0
@export var friction: float = 1400.0
@export var attack_damage: int = 16
@export var attack_knockback: float = 190.0
@export var max_health: int = 100
@export var max_stamina: float = 100.0

var current_health: int = 100
var current_stamina: float = 100.0
var can_attack: bool = true
var can_dash: bool = true
var is_dashing: bool = false
var is_attacking: bool = false
var is_hurt: bool = false
var is_dead: bool = false
var is_reloading: bool = false
var is_turning_zombie: bool = false
var invulnerable: bool = false
var flashlight_on: bool = true

var facing_dir: Vector2 = Vector2.DOWN
var _dash_dir: Vector2 = Vector2.DOWN
var _stamina_regen_delay: float = 0.0
var _stamina_warn_cd: float = 0.0
var _footstep_timer: float = 0.0
var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_timer: float = 0.0
var _reload_epoch: int = 0

var _flashlight_pivot: Node2D = null
var _flashlight: PointLight2D = null
var _flashlight_beam: Polygon2D = null
var _ambient_light: PointLight2D = null
var _reload_bar_bg: ColorRect = null
var _reload_bar_fill: ColorRect = null
var _hand_pivot: Node2D = null
var _hand_sprite: Sprite2D = null
var _offhand_flashlight: Sprite2D = null
var _aim_dir: Vector2 = Vector2.DOWN
var _last_mouse_move_msec: int = 0
var _hand_swing_active: bool = false
var _hand_temp_item_until_msec: int = 0
var _hand_reach_offset: float = 10.0
var _walk_bob_t: float = 0.0
var _gun_bloom_deg: float = 0.0
var _last_flare_msec: int = 0
var _last_safe_pos: Vector2 = Vector2.ZERO
var _was_shaking: bool = false
var _last_beam_origin: Vector2 = Vector2(999999.0, 999999.0)
var _last_beam_angle: float = 999999.0
var _cached_hud: Node = null
var _last_ui_hp: int = -1
var _last_ui_max_hp: int = -1
var _last_ui_stam: float = -1.0

static var _cached_cone_tex: ImageTexture = null
static var _cached_radial_textures: Dictionary = {}

@onready var hitbox: Area2D = get_node_or_null("Hitbox")
@onready var animated_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var camera: Camera2D = get_node_or_null("Camera2D")
@onready var hurt_particles: CPUParticles2D = get_node_or_null("HurtParticles")

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 5
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	safe_margin = 0.25
	_ensure_animations()
	_setup_flashlight_and_ui()
	_setup_hand_item_visuals()

	var gs_ready: Node = _get_game_state()
	if gs_ready and gs_ready.has_signal("stats_changed") and not gs_ready.stats_changed.is_connected(_refresh_held_item_visual):
		gs_ready.stats_changed.connect(_refresh_held_item_visual)

	if hitbox:
		hitbox.monitoring = false

	sync_stats_from_game_state()

	var save_mgr: Node = get_node_or_null("/root/SaveManager")
	if save_mgr and save_mgr.has_method("apply_pending_data"):
		save_mgr.apply_pending_data(self)

	_apply_pending_spawn()
	_last_safe_pos = global_position
	_sync_to_game_state()
	update_ui_health(true)
	call_deferred("_ensure_not_stuck_in_wall")

## Защита от застревания игрока в стенах и препятствиях после спавна или рывка.
func _ensure_not_stuck_in_wall() -> void:
	if not is_inside_tree():
		return
	if not test_move(global_transform, Vector2.ZERO):
		_last_safe_pos = global_position
		return
	if _last_safe_pos != Vector2.ZERO and _last_safe_pos.distance_squared_to(global_position) > 1.0:
		var back_vec: Vector2 = _last_safe_pos - global_position
		if not test_move(global_transform.translated(back_vec), Vector2.ZERO):
			for step: int in range(6, 0, -1):
				var t: float = float(step) / 6.0
				var cand: Vector2 = back_vec * t
				if not test_move(global_transform.translated(cand), Vector2.ZERO):
					global_position += cand
					velocity = Vector2.ZERO
					return
	for r: float in [12.0, 24.0, 36.0, 48.0, 64.0]:
		for i: int in range(12):
			var a: float = (TAU / 12.0) * float(i)
			var offset := Vector2(cos(a), sin(a)) * r
			if not test_move(global_transform.translated(offset), Vector2.ZERO):
				global_position += offset
				_last_safe_pos = global_position
				velocity = Vector2.ZERO
				return

func sync_stats_from_game_state() -> void:
	var gs: Node = _get_game_state()
	if gs:
		max_health = gs.get_effective_max_health() if gs.has_method("get_effective_max_health") else gs.max_health
		current_health = clampi(gs.current_health, 1, max_health)
		max_stamina = gs.get_effective_max_stamina() if gs.has_method("get_effective_max_stamina") else gs.max_stamina
		current_stamina = clampf(gs.current_stamina, 0.0, max_stamina)
	else:
		current_health = max_health
		current_stamina = max_stamina

func _apply_pending_spawn() -> void:
	var gs: Node = _get_game_state()
	if not gs:
		return
	var tag: String = str(gs.pending_spawn_tag)
	if tag.is_empty():
		return
	gs.pending_spawn_tag = ""

	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var scene_root: Node = tree.current_scene
	if not is_instance_valid(scene_root):
		return
	for node: Node in scene_root.find_children("*", "Marker2D", true, false):
		if node.name == tag or (node.has_meta("spawn_tag") and str(node.get_meta("spawn_tag")) == tag):
			global_position = (node as Node2D).global_position
			velocity = Vector2.ZERO
			return

func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
		move_and_slide()
		return

	_update_camera_shake(delta)
	if _stamina_warn_cd > 0.0:
		_stamina_warn_cd -= delta
	if _gun_bloom_deg > 0.0:
		_gun_bloom_deg = maxf(0.0, _gun_bloom_deg - delta * 14.0)

	if is_dashing:
		velocity = _dash_dir * dash_speed
		move_and_slide()
		if get_slide_collision_count() > 0:
			for c_idx: int in range(get_slide_collision_count()):
				var col_obj: Object = get_slide_collision(c_idx).get_collider()
				if col_obj is StaticBody2D:
					velocity = Vector2.ZERO
					is_dashing = false
					invulnerable = false
					if is_instance_valid(animated_sprite) and not is_hurt and not is_dead:
						animated_sprite.modulate = Color.WHITE
					break
		if test_move(global_transform, Vector2.ZERO):
			_ensure_not_stuck_in_wall()
		else:
			_last_safe_pos = global_position
		return

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_dir != Vector2.ZERO and not is_attacking:
		facing_dir = input_dir.normalized()

	var is_sprinting: bool = _is_sprint_pressed() and input_dir != Vector2.ZERO and current_stamina > 1.0 and not is_attacking
	var gs: Node = _get_game_state()
	var speed_mult: float = gs.speed_boost_multiplier if gs else 1.0
	var bonus_spd: float = gs.get_bonus_speed() if (gs and gs.has_method("get_bonus_speed")) else 0.0
	var active_speed: float = ((run_speed if is_sprinting else speed) + bonus_spd) * speed_mult
	var regen_rate: float = stamina_regen_rate + (float(gs.skill_endurance) * 4.0 if gs else 0.0)
	var effective_dash_cost: float = maxf(10.0, dash_stamina_cost - (float(gs.skill_agility) * 2.5 if gs else 0.0))

	if is_sprinting:
		current_stamina = maxf(0.0, current_stamina - sprint_stamina_drain * delta)
		_stamina_regen_delay = 0.55
	else:
		if _stamina_regen_delay > 0.0:
			_stamina_regen_delay -= delta
		elif current_stamina < max_stamina:
			current_stamina = minf(max_stamina, current_stamina + regen_rate * delta)

	if input_dir != Vector2.ZERO and not is_attacking:
		velocity = velocity.move_toward(input_dir * active_speed, acceleration * delta)
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			_footstep_timer = 0.23 if is_sprinting else 0.34
			var audio: Node = _get_audio()
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("footstep", 0.12, -8.0)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	move_and_slide()
	if not test_move(global_transform, Vector2.ZERO):
		_last_safe_pos = global_position
	_update_flashlight_aim(delta)
	_update_hand_transform(delta, input_dir != Vector2.ZERO)
	_update_animation(input_dir, is_sprinting)
	_sync_to_game_state()
	update_ui_health()

	if _is_dash_just_pressed() and can_dash and not is_attacking:
		if current_stamina >= effective_dash_cost:
			_perform_dash(input_dir, effective_dash_cost)
		else:
			_notify_low_stamina()
	elif Input.is_action_just_pressed("attack_light") and can_attack:
		if not (gs and gs.has_method("is_player_attack_blocked") and gs.is_player_attack_blocked()):
			attack(false)
	elif Input.is_action_just_pressed("attack_heavy") and can_attack:
		if not (gs and gs.has_method("is_player_attack_blocked") and gs.is_player_attack_blocked()):
			attack(true)
	elif _is_heal_just_pressed():
		use_quick_heal()
	elif _is_antidote_just_pressed():
		use_antidote()
	elif _is_flashlight_just_pressed():
		toggle_flashlight()
	elif _is_flare_just_pressed():
		_throw_signal_flare()
	elif _is_reload_or_bandage_just_pressed():
		_handle_reload_or_bandage()

func _is_sprint_pressed() -> bool:
	if InputMap.has_action("sprint") and Input.is_action_pressed("sprint"):
		return true
	return Input.is_physical_key_pressed(KEY_SHIFT)

func _is_dash_just_pressed() -> bool:
	if InputMap.has_action("dash") and Input.is_action_just_pressed("dash"):
		return true
	return false

func _is_heal_just_pressed() -> bool:
	if InputMap.has_action("heal") and Input.is_action_just_pressed("heal"):
		return true
	return false

func _is_bandage_just_pressed() -> bool:
	if InputMap.has_action("use_bandage") and Input.is_action_just_pressed("use_bandage"):
		return true
	return false

func _is_antidote_just_pressed() -> bool:
	if InputMap.has_action("use_antidote") and Input.is_action_just_pressed("use_antidote"):
		return true
	return false

func _is_flashlight_just_pressed() -> bool:
	if InputMap.has_action("toggle_flashlight") and Input.is_action_just_pressed("toggle_flashlight"):
		return true
	return false

func _is_flare_just_pressed() -> bool:
	if InputMap.has_action("throw_flare") and Input.is_action_just_pressed("throw_flare"):
		return true
	return false

func _is_reload_or_bandage_just_pressed() -> bool:
	if InputMap.has_action("reload") and Input.is_action_just_pressed("reload"):
		return true
	return _is_bandage_just_pressed()

func _handle_reload_or_bandage() -> void:
	var gs: Node = _get_game_state()
	var w_res: WeaponDataClass = gs.get_weapon_resource() if (gs and gs.has_method("get_weapon_resource")) else null
	if Input.is_physical_key_pressed(KEY_B):
		use_bandage()
		return
	if w_res and w_res.is_firearm:
		start_reload()
	else:
		use_bandage()

func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_weapon(-1)
			get_viewport().set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_weapon(1)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev := event as InputEventKey
		if key_ev.keycode in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7]:
			var idx: int = key_ev.keycode - KEY_1
			_switch_weapon_by_index(idx)
			get_viewport().set_input_as_handled()
		elif key_ev.keycode == KEY_SPACE and not InputMap.has_action("dash"):
			var gs: Node = _get_game_state()
			var effective_dash_cost: float = maxf(10.0, dash_stamina_cost - (float(gs.skill_agility) * 2.5 if gs else 0.0))
			if can_dash and not is_attacking:
				if current_stamina >= effective_dash_cost:
					var move_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
					_perform_dash(move_vec, effective_dash_cost)
				else:
					_notify_low_stamina()
				get_viewport().set_input_as_handled()
		elif (key_ev.keycode == KEY_Q or key_ev.keycode == KEY_H) and not InputMap.has_action("heal"):
			use_quick_heal()
			get_viewport().set_input_as_handled()
		elif key_ev.keycode == KEY_T and not InputMap.has_action("use_antidote"):
			use_antidote()
			get_viewport().set_input_as_handled()
		elif key_ev.keycode == KEY_F and not InputMap.has_action("toggle_flashlight"):
			toggle_flashlight()
			get_viewport().set_input_as_handled()
		elif key_ev.keycode == KEY_X and not InputMap.has_action("throw_flare"):
			_throw_signal_flare()
			get_viewport().set_input_as_handled()
		elif key_ev.keycode == KEY_R and not InputMap.has_action("reload"):
			_handle_reload_or_bandage()
			get_viewport().set_input_as_handled()

func _cycle_weapon(step: int) -> void:
	var gs: Node = _get_game_state()
	if not gs or gs.unlocked_weapons.size() <= 1:
		return
	var unlocked: Array = gs.unlocked_weapons
	var cur_idx: int = unlocked.find(gs.equipped_weapon)
	if cur_idx == -1:
		cur_idx = 0
	var next_idx: int = wrapi(cur_idx + step, 0, unlocked.size())
	var w_id: String = str(unlocked[next_idx])
	if gs.equip_weapon(w_id):
		_cancel_reload()
		var w_data: Dictionary = gs.get_weapon_data(w_id)
		gs.spawn_floating_text(global_position, "Оружие: %s" % str(w_data.get("name", w_id)), Color(0.7, 0.95, 1.0))

func _switch_weapon_by_index(idx: int) -> void:
	var gs: Node = _get_game_state()
	if not gs:
		return
	var order: Array = gs.WEAPON_ORDER
	if idx < 0 or idx >= order.size():
		return
	var w_id: String = str(order[idx])
	if gs.equip_weapon(w_id):
		_cancel_reload()
		var w_data: Dictionary = gs.get_weapon_data(w_id)
		gs.spawn_floating_text(global_position, "Оружие: %s" % str(w_data.get("name", w_id)), Color(0.7, 0.95, 1.0))

func _notify_low_stamina() -> void:
	if _stamina_warn_cd > 0.0:
		return
	_stamina_warn_cd = 0.45
	var audio: Node = _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("stamina_empty", 0.05)
	var gs: Node = _get_game_state()
	if gs and gs.has_method("spawn_floating_text"):
		gs.spawn_floating_text(global_position, "Мало выносливости!", Color(1.0, 0.62, 0.28))
	var tree: SceneTree = get_tree() if is_inside_tree() else null
	var hud: Node = tree.get_first_node_in_group("player_ui") if tree != null else null
	if hud and hud.has_method("flash_stamina_low"):
		hud.flash_stamina_low()
	if animated_sprite and not is_hurt and not is_dead:
		animated_sprite.modulate = Color(1.0, 0.72, 0.45, 1.0)
		var tw: Tween = create_tween()
		tw.tween_property(animated_sprite, "modulate", Color.WHITE, 0.18)

func _perform_dash(input_dir: Vector2, cost: float = 22.0) -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	is_dashing = true
	can_dash = false
	invulnerable = true
	current_stamina = maxf(0.0, current_stamina - cost)
	_stamina_regen_delay = 0.65
	_dash_dir = input_dir.normalized() if input_dir != Vector2.ZERO else facing_dir

	var audio: Node = _get_audio()
	if is_instance_valid(audio) and audio.has_method("play_sfx"):
		audio.play_sfx("dash", 0.08)

	if is_instance_valid(animated_sprite):
		animated_sprite.modulate = Color(0.75, 0.92, 1.0, 0.85)

	_spawn_dash_afterimage()

	await tree.create_timer(dash_duration).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	is_dashing = false
	invulnerable = false
	if is_instance_valid(animated_sprite) and not is_hurt and not is_dead:
		animated_sprite.modulate = Color.WHITE

	var cd_tree: SceneTree = get_tree()
	if cd_tree == null:
		return
	var gs_cd: Node = _get_game_state()
	var eff_cd: float = dash_cooldown * (gs_cd.get_dash_cooldown_multiplier() if (gs_cd and gs_cd.has_method("get_dash_cooldown_multiplier")) else 1.0)
	await cd_tree.create_timer(eff_cd).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	can_dash = true

func _spawn_dash_afterimage() -> void:
	if not is_inside_tree() or not is_instance_valid(animated_sprite) or not animated_sprite.sprite_frames:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var tex: Texture2D = animated_sprite.sprite_frames.get_frame_texture(animated_sprite.animation, animated_sprite.frame)
	if not tex:
		return
	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.flip_h = animated_sprite.flip_h
	ghost.scale = animated_sprite.scale
	ghost.global_position = animated_sprite.global_position
	ghost.modulate = Color(0.5, 0.85, 1.0, 0.55)
	ghost.z_index = z_index - 1
	var scene_root: Node = tree.current_scene
	if is_instance_valid(scene_root):
		scene_root.add_child(ghost)
		var tw: Tween = ghost.create_tween()
		tw.tween_property(ghost, "modulate:a", 0.0, 0.22)
		tw.tween_callback(ghost.queue_free)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.relative.length_squared() > 2.0:
			_last_mouse_move_msec = Time.get_ticks_msec()

func _setup_flashlight_and_ui() -> void:
	# Мягкий локальный свет, чтобы игрок не терялся в темноте
	_ambient_light = PointLight2D.new()
	_ambient_light.name = "PlayerAmbientLight"
	_ambient_light.texture = _make_radial_light_texture(64)
	_ambient_light.texture_scale = 5.2
	_ambient_light.energy = 0.42
	_ambient_light.color = Color(0.85, 0.92, 1.0, 1.0)
	_ambient_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_ambient_light)

	# Узел поворота фонарика в центре туловища без смещённого pivot
	_flashlight_pivot = Node2D.new()
	_flashlight_pivot.name = "FlashlightPivot"
	_flashlight_pivot.position = Vector2(0, -2)
	add_child(_flashlight_pivot)

	# Центрированный конус света с тенями от стен LightOccluder2D
	_flashlight = PointLight2D.new()
	_flashlight.name = "Flashlight"
	_flashlight.texture = _make_centered_cone_texture(128)
	_flashlight.texture_scale = 4.8
	_flashlight.energy = 1.05
	_flashlight.color = Color(1.0, 0.96, 0.84, 1.0)
	_flashlight.blend_mode = Light2D.BLEND_MODE_ADD
	_flashlight.offset = Vector2.ZERO
	_flashlight.shadow_enabled = true
	_flashlight.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	_flashlight.shadow_color = Color(0.0, 0.0, 0.0, 0.88)
	_flashlight.enabled = flashlight_on
	_flashlight_pivot.add_child(_flashlight)

	# Полупрозрачный визуальный луч с рейкастом, перекрываемый стенами
	_flashlight_beam = Polygon2D.new()
	_flashlight_beam.name = "FlashlightBeam"
	_flashlight_beam.color = Color(1.0, 0.96, 0.78, 0.14)
	_flashlight_beam.z_index = 2
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flashlight_beam.material = mat
	_flashlight_pivot.add_child(_flashlight_beam)

	# Компактный индикатор перезарядки над головой игрока
	_reload_bar_bg = ColorRect.new()
	_reload_bar_bg.color = Color(0.08, 0.09, 0.12, 0.88)
	_reload_bar_bg.position = Vector2(-24, -46)
	_reload_bar_bg.size = Vector2(48, 6)
	_reload_bar_bg.visible = false
	_reload_bar_bg.z_index = 25
	add_child(_reload_bar_bg)

	_reload_bar_fill = ColorRect.new()
	_reload_bar_fill.color = Color(1.0, 0.84, 0.25, 1.0)
	_reload_bar_fill.position = Vector2(1, 1)
	_reload_bar_fill.size = Vector2(0, 4)
	_reload_bar_bg.add_child(_reload_bar_fill)

func _setup_hand_item_visuals() -> void:
	_hand_pivot = Node2D.new()
	_hand_pivot.name = "HandPivot"
	_hand_pivot.position = Vector2(10, 4)
	_hand_pivot.z_index = 3
	add_child(_hand_pivot)

	_hand_sprite = Sprite2D.new()
	_hand_sprite.name = "HeldWeaponSprite"
	_hand_sprite.position = Vector2(11, 0)
	_hand_sprite.scale = Vector2(0.62, 0.62)
	_hand_pivot.add_child(_hand_sprite)

	_offhand_flashlight = Sprite2D.new()
	_offhand_flashlight.name = "OffhandFlashlightSprite"
	_offhand_flashlight.scale = Vector2(0.45, 0.45)
	_offhand_flashlight.position = Vector2(-10, 6)
	var fl_path: String = "res://assets/sprites/weapons/item_flashlight.png"
	if ResourceLoader.exists(fl_path):
		_offhand_flashlight.texture = load(fl_path) as Texture2D
	add_child(_offhand_flashlight)

	_refresh_held_item_visual()

func _refresh_held_item_visual() -> void:
	if not is_instance_valid(_hand_sprite):
		return
	if Time.get_ticks_msec() < _hand_temp_item_until_msec:
		return
	var gs: Node = _get_game_state()
	var w_id: String = gs.equipped_weapon if (is_instance_valid(gs) and "equipped_weapon" in gs) else "fist"
	var w_data: Dictionary = gs.get_weapon_data(w_id) if (is_instance_valid(gs) and gs.has_method("get_weapon_data")) else {}
	var icon_path: String = str(w_data.get("icon", ""))
	if w_id == "fist":
		_hand_sprite.visible = false
		return
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		_hand_sprite.texture = load(icon_path) as Texture2D
		_hand_sprite.visible = true
		if w_id == "shotgun":
			_hand_sprite.scale = Vector2(0.78, 0.78)
			_hand_reach_offset = 12.0
		elif w_id == "axe":
			_hand_sprite.scale = Vector2(0.74, 0.74)
			_hand_reach_offset = 12.0
		elif w_id == "pistol":
			_hand_sprite.scale = Vector2(0.55, 0.55)
			_hand_reach_offset = 10.0
		else:
			_hand_sprite.scale = Vector2(0.62, 0.62)
			_hand_reach_offset = 10.0
		_update_hand_transform(0.0, false)
	else:
		_hand_sprite.visible = false

## Временно показывает в руке использованный расходник (аптечку, бинт, антидот).
func _flash_hand_item(tex_path: String, duration: float = 0.55) -> void:
	if not is_instance_valid(_hand_sprite) or tex_path.is_empty() or not ResourceLoader.exists(tex_path):
		return
	_hand_temp_item_until_msec = Time.get_ticks_msec() + int(round(duration * 1000.0))
	_hand_sprite.texture = load(tex_path) as Texture2D
	_hand_sprite.scale = Vector2(0.62, 0.62)
	_hand_reach_offset = 10.0
	_hand_sprite.visible = true
	_update_hand_transform(0.0, false)
	if is_inside_tree():
		get_tree().create_timer(duration + 0.04).timeout.connect(func() -> void:
			if is_instance_valid(self):
				_refresh_held_item_visual()
		)

func _make_radial_light_texture(sz: int) -> GradientTexture2D:
	var key: int = mini(sz, 128)
	if _cached_radial_textures.has(key):
		var cached: Variant = _cached_radial_textures[key]
		if is_instance_valid(cached):
			return cached as GradientTexture2D
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var tex := GradientTexture2D.new()
	tex.width = key
	tex.height = key
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = grad
	_cached_radial_textures[key] = tex
	return tex

## Генерирует центрированный конус света с вершиной в центре (0.5, 0.5), направленный в +X (кэшируется).
func _make_centered_cone_texture(sz: int) -> ImageTexture:
	if is_instance_valid(_cached_cone_tex):
		return _cached_cone_tex
	var use_sz: int = mini(sz, 128)
	var img := Image.create(use_sz, use_sz, false, Image.FORMAT_RGBA8)
	var half: float = float(use_sz) * 0.5
	var half_angle: float = deg_to_rad(32.0)
	for y: int in range(use_sz):
		for x: int in range(use_sz):
			var dx: float = float(x) - half
			var dy: float = float(y) - half
			var dist: float = sqrt(dx * dx + dy * dy) / half
			if dist > 1.0:
				img.set_pixel(x, y, Color(1, 1, 1, 0))
				continue
			if dist < 0.04:
				img.set_pixel(x, y, Color(1, 1, 1, 0.85))
				continue
			var ang: float = absf(atan2(dy, dx))
			if ang > half_angle:
				img.set_pixel(x, y, Color(1, 1, 1, 0))
			else:
				var ang_fade: float = pow(clampf(1.0 - (ang / half_angle), 0.0, 1.0), 0.75)
				var rad_fade: float = pow(clampf(1.0 - dist, 0.0, 1.0), 1.05)
				img.set_pixel(x, y, Color(1, 1, 1, clampf(ang_fade * rad_fade, 0.0, 1.0)))
	_cached_cone_tex = ImageTexture.create_from_image(img)
	return _cached_cone_tex

func _update_flashlight_aim(delta: float = 0.016) -> void:
	if not is_instance_valid(_flashlight_pivot):
		return
	var origin: Vector2 = _flashlight_pivot.global_position
	var mouse_vec: Vector2 = get_global_mouse_position() - origin
	var recent_mouse: bool = (Time.get_ticks_msec() - _last_mouse_move_msec) < 650
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if is_attacking or recent_mouse or input_vec == Vector2.ZERO:
		if mouse_vec.length() > 6.0:
			_aim_dir = mouse_vec.normalized()
		elif facing_dir != Vector2.ZERO:
			_aim_dir = facing_dir.normalized()
	else:
		_aim_dir = _aim_dir.slerp(facing_dir.normalized(), minf(1.0, delta * 14.0)).normalized()

	var ang: float = _aim_dir.angle()
	_flashlight_pivot.rotation = ang
	if is_instance_valid(_flashlight):
		_flashlight.enabled = flashlight_on and not is_dead

	if is_instance_valid(_flashlight_beam):
		_flashlight_beam.visible = flashlight_on and not is_dead
		if _flashlight_beam.visible:
			_rebuild_raycast_beam()

	if is_instance_valid(_offhand_flashlight):
		var face: StringName = _get_character_facing_state()
		_offhand_flashlight.visible = flashlight_on and not is_dead
		_offhand_flashlight.flip_v = false
		match face:
			&"right":
				_offhand_flashlight.position = Vector2(-10.0, 6.0)
				_offhand_flashlight.rotation = 0.0
				_offhand_flashlight.flip_h = false
				_offhand_flashlight.z_index = 2
			&"left":
				_offhand_flashlight.position = Vector2(10.0, 6.0)
				_offhand_flashlight.rotation = 0.0
				_offhand_flashlight.flip_h = true
				_offhand_flashlight.z_index = 2
			&"up":
				_offhand_flashlight.position = Vector2(-9.0, 1.0)
				_offhand_flashlight.rotation = -0.15
				_offhand_flashlight.flip_h = false
				_offhand_flashlight.z_index = -1
			_:
				_offhand_flashlight.position = Vector2(-10.0, 8.0)
				_offhand_flashlight.rotation = 0.12
				_offhand_flashlight.flip_h = false
				_offhand_flashlight.z_index = 2

func _rebuild_raycast_beam() -> void:
	if not is_inside_tree() or not is_instance_valid(_flashlight_beam):
		return
	var origin: Vector2 = _flashlight_pivot.global_position
	var cur_ang: float = _aim_dir.angle()
	if origin.distance_squared_to(_last_beam_origin) < 1.0 and absf(angle_difference(_last_beam_angle, cur_ang)) < 0.015:
		return
	_last_beam_origin = origin
	_last_beam_angle = cur_ang
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var max_dist: float = 275.0
	var pts := PackedVector2Array([Vector2.ZERO])
	var steps: int = 10
	var half_rad: float = deg_to_rad(28.0)
	for i: int in range(steps + 1):
		var local_a: float = lerpf(-half_rad, half_rad, float(i) / float(steps))
		var world_dir: Vector2 = _aim_dir.rotated(local_a).normalized()
		var query := PhysicsRayQueryParameters2D.create(origin, origin + world_dir * max_dist)
		query.collision_mask = 1
		query.collide_with_areas = false
		var hit: Dictionary = space_state.intersect_ray(query)
		var dist: float = max_dist if hit.is_empty() else origin.distance_to(hit["position"] as Vector2)
		pts.append(Vector2(cos(local_a), sin(local_a)) * dist)
	_flashlight_beam.polygon = pts

## Возвращает дискретное направление взгляда персонажа без привязки к курсору мыши.
func _get_character_facing_state() -> StringName:
	if absf(facing_dir.y) > absf(facing_dir.x) * 1.15:
		return &"up" if facing_dir.y < 0.0 else &"down"
	if absf(facing_dir.x) > 0.05:
		return &"left" if facing_dir.x < 0.0 else &"right"
	if is_instance_valid(animated_sprite):
		if animated_sprite.animation == "walk_up":
			return &"up"
		if animated_sprite.animation == "walk_lr":
			return &"left" if animated_sprite.flip_h else &"right"
		return &"left" if animated_sprite.flip_h else &"down"
	return &"down"

## Возвращает фиксированную точку хвата, угол и глубину предмета в руке по направлению персонажа.
func _get_hand_pose(face: StringName) -> Dictionary:
	var sprite_flip: bool = is_instance_valid(animated_sprite) and animated_sprite.flip_h
	match face:
		&"right":
			return {
				"pivot_pos": Vector2(10.0, 5.0),
				"sprite_pos": Vector2(9.0, -1.0),
				"rot": 0.0,
				"flip_h": false,
				"z": 3
			}
		&"left":
			return {
				"pivot_pos": Vector2(-10.0, 5.0),
				"sprite_pos": Vector2(-9.0, -1.0),
				"rot": 0.0,
				"flip_h": true,
				"z": 3
			}
		&"up":
			return {
				"pivot_pos": Vector2(-9.0 if sprite_flip else 9.0, 0.0),
				"sprite_pos": Vector2(-7.0 if sprite_flip else 7.0, -2.0),
				"rot": 0.18 if sprite_flip else -0.18,
				"flip_h": sprite_flip,
				"z": -1
			}
		_:
			return {
				"pivot_pos": Vector2(-10.0 if sprite_flip else 10.0, 7.0),
				"sprite_pos": Vector2(-7.0 if sprite_flip else 7.0, 1.0),
				"rot": -0.18 if sprite_flip else 0.18,
				"flip_h": sprite_flip,
				"z": 3
			}

func _update_hand_transform(delta: float, is_moving: bool) -> void:
	if not is_instance_valid(_hand_pivot) or _hand_swing_active:
		return
	var face: StringName = _get_character_facing_state()
	var pose: Dictionary = _get_hand_pose(face)
	var base_offset: Vector2 = pose["pivot_pos"] as Vector2
	if is_moving:
		_walk_bob_t += delta * 11.0
		base_offset.y += sin(_walk_bob_t) * 1.6
	_hand_pivot.position = base_offset
	_hand_pivot.rotation = float(pose["rot"])
	_hand_pivot.z_index = int(pose["z"])
	if is_instance_valid(_hand_sprite):
		var flip_h: bool = bool(pose["flip_h"])
		var sprite_y: float = (pose["sprite_pos"] as Vector2).y
		_hand_sprite.flip_h = flip_h
		_hand_sprite.flip_v = false
		_hand_sprite.position = Vector2((-1.0 if flip_h else 1.0) * _hand_reach_offset, sprite_y)

func toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	if is_instance_valid(_flashlight):
		_flashlight.enabled = flashlight_on and not is_dead
	if is_instance_valid(_flashlight_beam):
		_flashlight_beam.visible = flashlight_on and not is_dead
	if is_instance_valid(_offhand_flashlight):
		_offhand_flashlight.visible = flashlight_on and not is_dead
	var audio: Node = _get_audio()
	if is_instance_valid(audio) and audio.has_method("play_sfx"):
		audio.play_sfx("flashlight_click", 0.04)

## Проверяет, попадает ли мировая точка в конус света включённого фонарика и не закрыта ли стеной.
func is_point_in_flashlight(point: Vector2) -> bool:
	if not flashlight_on or is_dead or not is_inside_tree():
		return false
	var origin: Vector2 = _flashlight_pivot.global_position if is_instance_valid(_flashlight_pivot) else global_position
	var to_pt: Vector2 = point - origin
	var dist: float = to_pt.length()
	if dist > 280.0 or dist < 10.0:
		return false
	if _aim_dir.dot(to_pt.normalized()) < 0.78:
		return false
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(origin, point)
	query.collision_mask = 1
	query.collide_with_areas = false
	return space_state.intersect_ray(query).is_empty()

func attack(is_heavy: bool = false) -> void:
	if not is_instance_valid(self) or not is_inside_tree() or is_dead:
		return
	var gs: Node = _get_game_state()
	var w_res: WeaponDataClass = gs.get_weapon_resource() if (is_instance_valid(gs) and gs.has_method("get_weapon_resource")) else WeaponDataClass.new()
	if w_res.is_firearm:
		await _fire_weapon(w_res)
	else:
		await _attack_melee(w_res, is_heavy)

func _attack_melee(w_res: WeaponDataClass, is_heavy: bool) -> void:
	var start_tree: SceneTree = get_tree()
	if start_tree == null:
		return
	_cancel_reload()

	var base_cost: float = w_res.stamina_cost if w_res.stamina_cost > 0.0 else light_attack_stamina
	var stamina_cost: float = (base_cost * 2.1) if is_heavy else base_cost
	if current_stamina < stamina_cost:
		_notify_low_stamina()
		return

	can_attack = false
	is_attacking = true
	current_stamina = maxf(0.0, current_stamina - stamina_cost)
	_stamina_regen_delay = 0.65
	_sync_to_game_state()
	update_ui_health()

	var mouse_dir: Vector2 = (get_global_mouse_position() - global_position)
	if mouse_dir.length() > 8.0:
		facing_dir = mouse_dir.normalized()
		_aim_dir = facing_dir

	if is_instance_valid(animated_sprite) and absf(facing_dir.x) > 0.15:
		animated_sprite.flip_h = facing_dir.x < 0.0

	# Анимация замаха и удара предметом в руке строго от позы персонажа (без вращения за мышью)
	if is_instance_valid(_hand_pivot):
		_hand_swing_active = true
		var face: StringName = _get_character_facing_state()
		var pose: Dictionary = _get_hand_pose(face)
		var base_rot: float = float(pose["rot"])
		var base_pos: Vector2 = pose["pivot_pos"] as Vector2
		var side_sign: float = -1.0 if bool(pose["flip_h"]) else 1.0
		if is_instance_valid(_hand_sprite):
			var flip_h: bool = bool(pose["flip_h"])
			_hand_sprite.flip_h = flip_h
			_hand_sprite.flip_v = false
			_hand_sprite.position = Vector2(side_sign * _hand_reach_offset, (pose["sprite_pos"] as Vector2).y)
		_hand_pivot.z_index = int(pose["z"])
		var lunge_offset := Vector2(side_sign * 6.0, 0.0)
		var h_tw: Tween = _hand_pivot.create_tween()
		h_tw.tween_property(_hand_pivot, "rotation", base_rot - 0.55 * side_sign, maxf(0.03, w_res.windup_time))
		h_tw.parallel().tween_property(_hand_pivot, "position", base_pos - lunge_offset * 0.4, maxf(0.03, w_res.windup_time))
		h_tw.tween_property(_hand_pivot, "rotation", base_rot + 0.75 * side_sign, 0.11)
		h_tw.parallel().tween_property(_hand_pivot, "position", base_pos + lunge_offset, 0.11)
		h_tw.tween_property(_hand_pivot, "rotation", base_rot, 0.08)
		h_tw.parallel().tween_property(_hand_pivot, "position", base_pos, 0.08)
		h_tw.tween_callback(func() -> void:
			_hand_swing_active = false
		)

	if is_instance_valid(animated_sprite):
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("attack_melee"):
			animated_sprite.speed_scale = 0.72 if is_heavy else clampf(0.22 / maxf(w_res.cooldown, 0.1), 0.7, 1.5)
			animated_sprite.play("attack_melee")

	var gs: Node = _get_game_state()
	var bonus_dmg: int = gs.get_bonus_damage() if (is_instance_valid(gs) and gs.has_method("get_bonus_damage")) else 0
	var base_dmg: int = w_res.damage + bonus_dmg
	var w_range: float = w_res.attack_range + (10.0 if is_heavy else 0.0)
	var w_arc_deg: float = w_res.attack_arc_deg + (18.0 if is_heavy else 0.0)
	var w_kb: float = w_res.knockback
	var w_cd: float = w_res.cooldown

	var audio: Node = _get_audio()
	if is_instance_valid(audio) and audio.has_method("play_sfx"):
		var pitch_offset: float = clampf(50.0 / maxf(w_range, 20.0), 0.7, 1.35)
		audio.play_sfx("melee_swing", 0.08, (1.5 if is_heavy else 0.0) - (1.0 - pitch_offset) * 3.0)

	# Замах перед активацией хитбокса зависит от конкретного оружия
	var windup_time: float = w_res.windup_time * (1.75 if is_heavy else 1.0)
	await start_tree.create_timer(windup_time).timeout
	if not is_instance_valid(self) or not is_inside_tree() or is_dead:
		return

	_spawn_slash_arc(is_heavy, w_range, w_res.color, w_res.icon_path, w_arc_deg)

	var bonus_crit: float = gs.get_bonus_crit_chance() if (is_instance_valid(gs) and gs.has_method("get_bonus_crit_chance")) else 0.0
	var kb_mult: float = gs.get_knockback_multiplier() if (is_instance_valid(gs) and gs.has_method("get_knockback_multiplier")) else 1.0
	var dmg_base: int = int(round(float(base_dmg) * heavy_damage_multiplier)) if is_heavy else base_dmg
	var kb: float = w_kb * kb_mult * (1.42 if is_heavy else 1.0)
	var hit_any: bool = false
	var any_crit: bool = false
	var damaged_targets: Array[Node] = []

	if is_instance_valid(hitbox):
		hitbox.rotation = facing_dir.angle()
		hitbox.position = facing_dir * (w_range * 0.56)
		var scale_x: float = w_range / 38.0
		var scale_y: float = maxf(w_res.hitbox_width, 24.0) / 36.0 * (1.2 if is_heavy else 1.0)
		hitbox.scale = Vector2(scale_x, scale_y)
		hitbox.monitoring = true

	var active_time: float = w_res.active_time * (1.25 if is_heavy else 1.0)
	var elapsed: float = 0.0
	while elapsed < active_time and not is_dead:
		if not is_inside_tree():
			return
		var tree := get_tree()
		if tree == null:
			return
		await tree.physics_frame
		if not is_instance_valid(self) or not is_inside_tree():
			return
		if is_dead:
			break
		elapsed += get_physics_process_delta_time()
		if is_instance_valid(hitbox):
			for area: Area2D in hitbox.get_overlapping_areas():
				if not is_instance_valid(area):
					continue
				var owner_node: Node = area.get_parent()
				if is_instance_valid(owner_node) and owner_node != self and not damaged_targets.has(owner_node) and owner_node.has_method("take_damage"):
					if _can_melee_reach_target(owner_node, w_range + 26.0, w_arc_deg):
						damaged_targets.append(owner_node)
						var is_crit: bool = randf() < (w_res.crit_chance + bonus_crit + (0.12 if is_heavy else 0.0))
						var final_dmg: int = int(round(float(dmg_base) * w_res.crit_multiplier)) if is_crit else dmg_base
						if is_crit:
							any_crit = true
						var hit_info: Dictionary = {
							"is_crit": is_crit,
							"is_heavy": is_heavy,
							"dismember_chance": w_res.dismember_chance + (0.22 if is_heavy else 0.0),
							"stagger_power": w_res.stagger_power * (1.55 if is_heavy else 1.0),
							"is_firearm": false,
							"distance": global_position.distance_to((owner_node as Node2D).global_position) if owner_node is Node2D else w_range
						}
						_apply_hit_to_target(owner_node, final_dmg, kb, hit_info)
						hit_any = true

	if is_instance_valid(hitbox):
		hitbox.monitoring = false
		hitbox.position = Vector2.ZERO
		hitbox.rotation = 0.0
		hitbox.scale = Vector2.ONE

	if hit_any:
		if is_instance_valid(audio) and audio.has_method("play_sfx"):
			audio.play_sfx("melee_hit", 0.1, 2.5 if (is_heavy or any_crit) else 0.0)
		shake_camera(7.5 if (is_heavy or any_crit) else 3.5, 0.15)
		if is_instance_valid(gs) and gs.has_method("hitstop"):
			gs.hitstop(0.08 if any_crit else 0.10, 0.065 if (is_heavy or any_crit) else 0.042)

	var recovery_time: float = w_res.recovery_time * (1.5 if is_heavy else 1.0)
	if not is_inside_tree():
		return
	var rec_tree := get_tree()
	if rec_tree == null:
		return
	await rec_tree.create_timer(recovery_time).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	is_attacking = false
	if is_instance_valid(animated_sprite):
		animated_sprite.speed_scale = 1.0

	var post_cd: float = (w_cd * 1.55) if is_heavy else w_cd
	var cd_tree := get_tree()
	if cd_tree == null:
		return
	await cd_tree.create_timer(post_cd).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	can_attack = true

func _fire_weapon(w_res: WeaponDataClass) -> void:
	if is_reloading:
		return
	var gs: Node = _get_game_state()
	if not is_instance_valid(gs):
		return
	var audio: Node = _get_audio()

	var cur_mag: int = gs.get_mag_ammo(w_res.id)
	if cur_mag <= 0:
		if is_instance_valid(audio) and audio.has_method("play_sfx"):
			audio.play_sfx("gun_empty", 0.05)
		if gs.get_ammo_reserve(w_res.ammo_type) > 0:
			start_reload()
		elif gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "Нет патронов!", Color(1.0, 0.45, 0.3))
		can_attack = false
		await get_tree().create_timer(0.22).timeout
		if is_instance_valid(self):
			can_attack = true
		return

	can_attack = false
	gs.set_mag_ammo(w_res.id, cur_mag - 1)

	# Расход выносливости и динамическая отдача при стрельбе
	var exhausted_shot: bool = current_stamina < w_res.stamina_cost
	current_stamina = maxf(0.0, current_stamina - w_res.stamina_cost)
	_stamina_regen_delay = 0.50
	var recoil_mult: float = gs.get_recoil_multiplier() if gs.has_method("get_recoil_multiplier") else 1.0
	var active_spread_deg: float = (w_res.spread_deg + _gun_bloom_deg) * recoil_mult * (1.45 if exhausted_shot else 1.0)
	var bloom_step: float = (7.0 if w_res.id == "shotgun" else 3.8) * recoil_mult * (1.6 if exhausted_shot else 1.0)
	_gun_bloom_deg = minf(12.0, _gun_bloom_deg + bloom_step)

	var mouse_dir: Vector2 = (get_global_mouse_position() - global_position)
	if mouse_dir.length() > 6.0:
		facing_dir = mouse_dir.normalized()
		_aim_dir = facing_dir
	if is_instance_valid(animated_sprite) and absf(facing_dir.x) > 0.12:
		animated_sprite.flip_h = facing_dir.x < 0.0

	# Отдача оружия в руке при выстреле (без поворота за мышью)
	if is_instance_valid(_hand_pivot):
		var face: StringName = _get_character_facing_state()
		var pose: Dictionary = _get_hand_pose(face)
		var rest_pos: Vector2 = pose["pivot_pos"] as Vector2
		_hand_pivot.rotation = float(pose["rot"])
		_hand_pivot.z_index = int(pose["z"])
		var kick_dir: Vector2 = Vector2.LEFT
		match face:
			&"right":
				kick_dir = Vector2(-5.0, 0.0)
			&"left":
				kick_dir = Vector2(5.0, 0.0)
			&"up":
				kick_dir = Vector2(0.0, 4.0)
			_:
				kick_dir = Vector2(0.0, -4.0)
		var r_tw: Tween = _hand_pivot.create_tween()
		r_tw.tween_property(_hand_pivot, "position", rest_pos + kick_dir, 0.04)
		r_tw.tween_property(_hand_pivot, "position", rest_pos, 0.10)

	var muzzle_pos: Vector2 = global_position + facing_dir * 22.0 + Vector2(0, -4)
	_spawn_muzzle_flash(muzzle_pos, facing_dir, w_res.color)
	_spawn_shell_casing(global_position + Vector2(0, -4), facing_dir)

	if is_instance_valid(audio) and audio.has_method("play_sfx"):
		var sfx_key: String = "gun_shotgun" if w_res.id == "shotgun" else "gun_pistol"
		audio.play_sfx(sfx_key, 0.06, 1.5)

	# Шум выстрела привлекает ближайших зомби
	if gs.has_method("emit_noise"):
		gs.emit_noise(global_position, w_res.noise_radius)

	shake_camera(w_res.shake_intensity, 0.16)

	var bonus_dmg: int = int(round(float(gs.get_bonus_damage()) * 0.40)) if gs.has_method("get_bonus_damage") else 0
	var bonus_crit: float = gs.get_bonus_crit_chance() if gs.has_method("get_bonus_crit_chance") else 0.0
	var kb_mult: float = gs.get_knockback_multiplier() if gs.has_method("get_knockback_multiplier") else 1.0
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var any_crit: bool = false
	var any_hit: bool = false

	for p_idx: int in range(w_res.pellet_count):
		var spread_rad: float = deg_to_rad(randf_range(-active_spread_deg * 0.5, active_spread_deg * 0.5))
		var shot_dir: Vector2 = facing_dir.rotated(spread_rad).normalized()
		var end_pos: Vector2 = muzzle_pos + shot_dir * w_res.attack_range

		var query := PhysicsRayQueryParameters2D.create(muzzle_pos, end_pos)
		query.collision_mask = 1 | 16
		query.collide_with_bodies = true
		query.collide_with_areas = true
		query.exclude = [get_rid()]

		var hit: Dictionary = space_state.intersect_ray(query)
		var tracer_end: Vector2 = end_pos
		if not hit.is_empty():
			tracer_end = hit["position"] as Vector2
			var collider: Object = hit.get("collider", null)
			var target: Node = null
			if collider is Area2D:
				target = (collider as Area2D).get_parent()
			elif collider is Node:
				target = collider as Node

			if is_instance_valid(target) and target != self and target.has_method("take_damage"):
				var dist: float = global_position.distance_to(tracer_end)
				var point_blank: bool = dist <= 115.0
				var is_crit: bool = randf() < (w_res.crit_chance + bonus_crit + (0.10 if point_blank else 0.0))
				var raw_dmg: int = w_res.damage + bonus_dmg
				# Падение эффективности пули и дроби на дистанции
				var dist_mult: float = 1.0
				if w_res.id == "shotgun":
					if dist > 105.0:
						var frac: float = clampf((dist - 105.0) / maxf(1.0, w_res.attack_range - 105.0), 0.0, 1.0)
						dist_mult = lerpf(1.0, 0.38, frac)
					elif point_blank:
						dist_mult = 1.18
				elif dist > 190.0:
					var frac_p: float = clampf((dist - 190.0) / maxf(1.0, w_res.attack_range - 190.0), 0.0, 1.0)
					dist_mult = lerpf(1.0, 0.55, frac_p)
				var scaled_dmg: int = maxi(1, int(round(float(raw_dmg) * dist_mult)))
				var final_dmg: int = int(round(float(scaled_dmg) * w_res.crit_multiplier)) if is_crit else scaled_dmg
				if is_crit:
					any_crit = true
				any_hit = true
				var hit_info: Dictionary = {
					"is_crit": is_crit,
					"is_heavy": point_blank,
					"dismember_chance": w_res.dismember_chance + (0.30 if point_blank else 0.0),
					"stagger_power": w_res.stagger_power,
					"is_firearm": true,
					"distance": dist
				}
				_apply_hit_to_target(target, final_dmg, w_res.knockback * kb_mult, hit_info)
			else:
				_spawn_wall_sparks(tracer_end, hit.get("normal", -shot_dir) as Vector2)

		_spawn_bullet_tracer(muzzle_pos, tracer_end, w_res.color)

	_sync_to_game_state()
	update_ui_health()

	if any_hit and any_crit and gs.has_method("hitstop"):
		gs.hitstop(0.09, 0.04)

	await get_tree().create_timer(w_res.cooldown).timeout
	if is_instance_valid(self) and is_inside_tree():
		can_attack = true

func start_reload() -> void:
	if is_reloading or is_dead:
		return
	var gs: Node = _get_game_state()
	if not is_instance_valid(gs):
		return
	var w_res: WeaponDataClass = gs.get_weapon_resource() if gs.has_method("get_weapon_resource") else null
	if not w_res or not w_res.is_firearm:
		return
	var cur_mag: int = gs.get_mag_ammo(w_res.id)
	if cur_mag >= w_res.mag_size:
		return
	if gs.get_ammo_reserve(w_res.ammo_type) <= 0:
		if gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "Нет запасных патронов!", Color(1.0, 0.55, 0.35))
		return

	is_reloading = true
	_reload_epoch += 1
	var epoch: int = _reload_epoch
	var audio: Node = _get_audio()
	if is_instance_valid(audio) and audio.has_method("play_sfx"):
		audio.play_sfx("gun_reload", 0.04)

	var eff_reload: float = w_res.reload_time * (gs.get_reload_time_multiplier() if gs.has_method("get_reload_time_multiplier") else 1.0)
	if is_instance_valid(_reload_bar_bg) and is_instance_valid(_reload_bar_fill):
		_reload_bar_bg.visible = true
		_reload_bar_fill.size.x = 0.0
		var tw: Tween = _reload_bar_fill.create_tween()
		tw.tween_property(_reload_bar_fill, "size:x", 46.0, eff_reload)

	var weapon_id_snapshot: String = w_res.id
	await get_tree().create_timer(eff_reload).timeout
	if not is_instance_valid(self) or not is_inside_tree() or epoch != _reload_epoch or is_dead:
		return

	is_reloading = false
	if is_instance_valid(_reload_bar_bg):
		_reload_bar_bg.visible = false
	if gs.equipped_weapon == weapon_id_snapshot:
		var loaded: int = gs.reload_weapon_ammo(weapon_id_snapshot)
		if loaded > 0 and gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "Перезарядка +%d" % loaded, Color(0.75, 0.92, 1.0))

func _cancel_reload() -> void:
	if is_reloading:
		_reload_epoch += 1
		is_reloading = false
	if is_instance_valid(_reload_bar_bg):
		_reload_bar_bg.visible = false

func _spawn_muzzle_flash(pos: Vector2, dir: Vector2, col: Color) -> void:
	var scene_root: Node = get_tree().current_scene
	if not is_instance_valid(scene_root):
		return
	var flash := Polygon2D.new()
	flash.polygon = PackedVector2Array([
		Vector2(0, -4), Vector2(18, -9), Vector2(12, -2),
		Vector2(24, 0), Vector2(12, 2), Vector2(18, 9), Vector2(0, 4)
	])
	flash.color = Color(1.0, 0.95, 0.65, 0.95).lerp(col, 0.3)
	flash.global_position = pos
	flash.rotation = dir.angle()
	flash.z_index = 20
	scene_root.add_child(flash)

	var light := PointLight2D.new()
	light.texture = _make_radial_light_texture(64)
	light.texture_scale = 1.8
	light.energy = 1.4
	light.color = Color(1.0, 0.85, 0.45)
	light.blend_mode = Light2D.BLEND_MODE_ADD
	flash.add_child(light)

	var tw: Tween = flash.create_tween()
	tw.tween_property(flash, "modulate:a", 0.0, 0.07)
	tw.tween_callback(flash.queue_free)

func _spawn_bullet_tracer(start_pos: Vector2, end_pos: Vector2, col: Color) -> void:
	var scene_root: Node = get_tree().current_scene
	if not is_instance_valid(scene_root):
		return
	var line := Line2D.new()
	line.width = 2.4
	line.default_color = Color(1.0, 0.95, 0.72, 0.9).lerp(col, 0.35)
	line.add_point(start_pos)
	line.add_point(end_pos)
	line.z_index = 18
	scene_root.add_child(line)
	var tw: Tween = line.create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.09)
	tw.tween_callback(line.queue_free)

func _spawn_shell_casing(origin: Vector2, shot_dir: Vector2) -> void:
	var scene_root: Node = get_tree().current_scene
	if not is_instance_valid(scene_root):
		return
	var casing := Polygon2D.new()
	casing.polygon = PackedVector2Array([Vector2(-3, -1.5), Vector2(3, -1.5), Vector2(3, 1.5), Vector2(-3, 1.5)])
	casing.color = Color(0.95, 0.78, 0.28, 1.0)
	casing.global_position = origin
	casing.z_index = 3
	scene_root.add_child(casing)

	var eject_dir: Vector2 = Vector2(-shot_dir.y, shot_dir.x) * randf_range(22.0, 42.0) + Vector2(randf_range(-10, 10), randf_range(8, 22))
	var tw: Tween = casing.create_tween().set_parallel(true)
	tw.tween_property(casing, "global_position", origin + eject_dir, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(casing, "rotation", randf_range(-8.0, 8.0), 0.32)
	tw.tween_property(casing, "modulate:a", 0.0, 0.35).set_delay(0.45)
	tw.chain().tween_callback(casing.queue_free)

func _spawn_wall_sparks(pos: Vector2, normal: Vector2) -> void:
	var scene_root: Node = get_tree().current_scene
	if not is_instance_valid(scene_root):
		return
	var sparks := CPUParticles2D.new()
	sparks.global_position = pos
	sparks.emitting = true
	sparks.one_shot = true
	sparks.amount = 6
	sparks.lifetime = 0.2
	sparks.explosiveness = 0.95
	sparks.direction = normal
	sparks.spread = 55.0
	sparks.initial_velocity_min = 60.0
	sparks.initial_velocity_max = 130.0
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 3.5
	sparks.color = Color(1.0, 0.88, 0.45)
	sparks.z_index = 18
	scene_root.add_child(sparks)
	get_tree().create_timer(0.35).timeout.connect(func() -> void:
		if is_instance_valid(sparks):
			sparks.queue_free()
	)

func _can_melee_reach_target(target: Node, max_dist: float, arc_deg: float = 130.0) -> bool:
	if not is_inside_tree() or not is_instance_valid(target):
		return false
	if not (target is Node2D):
		return true
	var t_pos: Vector2 = (target as Node2D).global_position
	var dist: float = global_position.distance_to(t_pos)
	if dist > max_dist:
		return false
	if dist > 20.0:
		var dir_to_target: Vector2 = global_position.direction_to(t_pos)
		var min_dot: float = cos(deg_to_rad(clampf(arc_deg * 0.72, 35.0, 170.0)))
		if facing_dir.dot(dir_to_target) < min_dot:
			return false
	# Проверка прямой видимости до цели через слой стен (World = Layer 1)
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, 12), t_pos + Vector2(0, 12))
	query.collision_mask = 1
	query.collide_with_areas = false
	var hit: Dictionary = space_state.intersect_ray(query)
	return hit.is_empty()

func _apply_hit_to_target(target: Node, dmg: int, kb: float, hit_info: Dictionary = {}) -> void:
	var dir: Vector2 = facing_dir
	if target is Node2D:
		dir = global_position.direction_to((target as Node2D).global_position)
		if dir == Vector2.ZERO:
			dir = facing_dir
	var method_list: Array[Dictionary] = target.get_method_list()
	var arg_count: int = 1
	for m: Dictionary in method_list:
		if str(m.get("name", "")) == "take_damage":
			arg_count = (m.get("args", []) as Array).size()
			break
	if arg_count >= 4:
		target.call("take_damage", dmg, dir, kb, hit_info)
	elif arg_count == 3:
		target.call("take_damage", dmg, dir, kb)
	elif arg_count == 2:
		target.call("take_damage", dmg, dir)
	else:
		target.call("take_damage", dmg)

func _spawn_slash_arc(is_heavy: bool, w_range: float = 38.0, w_color: Color = Color(0.65, 0.88, 1.0, 0.85), w_icon_path: String = "", arc_deg: float = 110.0) -> void:
	var base_angle: float = facing_dir.angle()
	var half_arc: float = deg_to_rad(clampf(arc_deg * 0.5, 25.0, 145.0))
	var radius: float = w_range + (8.0 if is_heavy else 0.0)
	for layer_idx: int in range(2):
		var arc := Line2D.new()
		arc.width = (13.0 if is_heavy else 8.0) - float(layer_idx) * 3.5
		arc.default_color = w_color if layer_idx == 0 else Color(1.0, 0.98, 0.9, 0.95)
		arc.begin_cap_mode = Line2D.LINE_CAP_ROUND
		arc.end_cap_mode = Line2D.LINE_CAP_ROUND
		arc.z_index = 15 + layer_idx
		var r: float = radius - float(layer_idx) * 4.0
		var steps: int = 14
		for i: int in range(steps + 1):
			var frac: float = float(i) / float(steps)
			var a: float = base_angle + lerpf(-half_arc, half_arc, frac)
			arc.add_point(Vector2(cos(a), sin(a)) * r)
		add_child(arc)
		var tw: Tween = arc.create_tween().set_parallel(true)
		tw.tween_property(arc, "scale", Vector2(1.18, 1.18), 0.16)
		tw.tween_property(arc, "modulate:a", 0.0, 0.18)
		tw.chain().tween_callback(arc.queue_free)

	if not w_icon_path.is_empty() and ResourceLoader.exists(w_icon_path):
		var w_tex: Texture2D = load(w_icon_path) as Texture2D
		if w_tex:
			var w_sprite := Sprite2D.new()
			w_sprite.texture = w_tex
			w_sprite.scale = Vector2(1.18, 1.18) if is_heavy else Vector2(0.95, 0.95)
			w_sprite.z_index = 17
			w_sprite.position = facing_dir * (w_range * 0.62)
			w_sprite.rotation = base_angle - half_arc * 0.8
			add_child(w_sprite)
			var w_tw: Tween = w_sprite.create_tween().set_parallel(true)
			w_tw.tween_property(w_sprite, "rotation", base_angle + half_arc * 0.85, 0.15)
			w_tw.tween_property(w_sprite, "modulate:a", 0.0, 0.17)
			w_tw.chain().tween_callback(w_sprite.queue_free)

func take_damage(amount: int, knockback_dir: Vector2 = Vector2.ZERO, knockback_force: float = 170.0, can_infect: bool = false, infect_chance: float = 0.0, infect_buildup: float = 0.0) -> void:
	if is_dead or invulnerable:
		return

	var gs: Node = _get_game_state()
	var dmg_mult: float = gs.get_damage_taken_multiplier() if (is_instance_valid(gs) and gs.has_method("get_damage_taken_multiplier")) else 1.0
	var inf_mult: float = gs.get_infection_resistance_multiplier() if (is_instance_valid(gs) and gs.has_method("get_infection_resistance_multiplier")) else 1.0
	var final_amount: int = maxi(1, int(round(float(amount) * dmg_mult)))
	var final_buildup: float = infect_buildup * inf_mult

	current_health = clampi(current_health - final_amount, 0, max_health)
	invulnerable = true
	is_hurt = true
	_sync_to_game_state()
	update_ui_health()

	if knockback_dir != Vector2.ZERO:
		velocity = knockback_dir.normalized() * knockback_force

	var audio: Node = _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("player_hurt", 0.06)

	if gs:
		if gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "-%d HP" % final_amount, Color(1.0, 0.25, 0.25))
		if gs.has_method("hitstop"):
			gs.hitstop(0.08, 0.055)
		if can_infect and current_health > 0 and gs.has_method("apply_infection_exposure"):
			gs.apply_infection_exposure(infect_chance * inf_mult, final_buildup)

	shake_camera(9.0, 0.22)

	if hurt_particles:
		hurt_particles.restart()
		hurt_particles.emitting = true

	if animated_sprite:
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("hurt"):
			animated_sprite.play("hurt")
		var flash_tw: Tween = create_tween()
		animated_sprite.modulate = Color(1.0, 0.2, 0.2, 1.0)
		flash_tw.tween_property(animated_sprite, "modulate", Color.WHITE, 0.24)

	if current_health <= 0:
		die()
		return

	if not is_inside_tree():
		return
	var hurt_tree: SceneTree = get_tree()
	if hurt_tree == null:
		return
	await hurt_tree.create_timer(0.22).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	is_hurt = false
	var invuln_tree: SceneTree = get_tree()
	if invuln_tree == null:
		return
	await invuln_tree.create_timer(0.35).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	invulnerable = false

func heal(amount: int, source_label: String = "") -> int:
	if is_dead or amount <= 0:
		return 0
	var old_hp: int = current_health
	current_health = clampi(current_health + amount, 0, max_health)
	var gained: int = current_health - old_hp
	_sync_to_game_state()
	update_ui_health()

	var audio: Node = _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("heal", 0.04)

	var gs: Node = _get_game_state()
	if gs and gs.has_method("spawn_floating_text"):
		var txt: String = "+%d HP" % gained if gained > 0 else "HP макс."
		if not source_label.is_empty() and gained > 0:
			txt = "%s +%d HP" % [source_label, gained]
		gs.spawn_floating_text(global_position, txt, Color(0.35, 1.0, 0.45))
	return gained

func use_quick_heal() -> void:
	var gs: Node = _get_game_state()
	if not gs:
		return
	if current_health >= max_health:
		if gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "Здоровье полное", Color(0.8, 0.9, 1.0))
		return
	if gs.medkits > 0:
		gs.add_medkit(-1)
		_flash_hand_item("res://assets/sprites/props/medkit.png", 0.55)
		heal(55, "Аптечка")
	elif gs.bandages > 0:
		gs.add_bandage(-1)
		_flash_hand_item("res://assets/sprites/props/bandage.png", 0.5)
		heal(25, "Бинт")
	else:
		if gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "Нет аптечек!", Color(1.0, 0.55, 0.3))

func use_bandage() -> void:
	var gs: Node = _get_game_state()
	if not gs:
		return
	if current_health >= max_health:
		return
	if gs.bandages > 0:
		gs.add_bandage(-1)
		_flash_hand_item("res://assets/sprites/props/bandage.png", 0.5)
		heal(25, "Бинт")
	elif gs.has_method("spawn_floating_text"):
		gs.spawn_floating_text(global_position, "Нет бинтов!", Color(1.0, 0.55, 0.3))

func use_antidote() -> void:
	var gs: Node = _get_game_state()
	if not gs:
		return
	if not gs.is_infected and gs.infection_buildup <= 0.0:
		if gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "Вы не заражены", Color(0.75, 0.92, 1.0))
		return
	if gs.antidotes > 0:
		gs.add_antidote(-1)
		_flash_hand_item("res://assets/sprites/weapons/item_antidote.png", 0.6)
		gs.cure_infection()
		var audio: Node = _get_audio()
		if is_instance_valid(audio) and audio.has_method("play_sfx"):
			audio.play_sfx("antidote_use", 0.03)
		if is_instance_valid(animated_sprite):
			animated_sprite.modulate = Color(0.55, 1.0, 0.72, 1.0)
			var tw: Tween = create_tween()
			tw.tween_property(animated_sprite, "modulate", Color.WHITE, 0.35)
		if gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "Антидот: инфекция нейтрализована!", Color(0.45, 1.0, 0.65))
	elif gs.has_method("spawn_floating_text"):
		gs.spawn_floating_text(global_position, "Нет антидота! Ищите у Врача или в ящиках!", Color(1.0, 0.45, 0.3))

func _throw_signal_flare() -> void:
	if is_dead or is_turning_zombie:
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_flare_msec < 600:
		return
	var gs: Node = _get_game_state()
	if not gs:
		return
	var fl_cnt: int = int(gs.flares) if "flares" in gs else 0
	if fl_cnt <= 0:
		if gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(global_position, "Нет шашек [X]! Ищите в ящиках или у торговцев", Color(1.0, 0.52, 0.3))
		return

	_last_flare_msec = now
	if gs.has_method("add_flare"):
		gs.add_flare(-1)
	_flash_hand_item("res://assets/sprites/weapons/item_flare.png", 0.45)

	var dir: Vector2 = _aim_dir.normalized() if _aim_dir.length_squared() > 0.01 else Vector2.DOWN
	var flare: RigidBody2D = (preload("res://scenes/effects/signal_flare.gd")).new() as RigidBody2D
	if flare and get_parent():
		get_parent().add_child(flare)
		flare.global_position = global_position + dir * 16.0
		flare.linear_velocity = dir * 320.0

	var audio: Node = _get_audio()
	if is_instance_valid(audio) and audio.has_method("play_sfx"):
		audio.play_sfx("flare_throw", 0.05)
	if gs.has_method("spawn_floating_text"):
		gs.spawn_floating_text(global_position + Vector2(0, -24), "ШАШКА БРОШЕНА!", Color(1.0, 0.45, 0.25))

## Запускает анимацию превращения игрока в зомби при истечении таймера инфекции.
func turn_into_zombie() -> void:
	if is_dead or is_turning_zombie:
		return
	is_turning_zombie = true
	is_dead = true
	invulnerable = true
	can_attack = false
	is_attacking = false
	_cancel_reload()
	velocity = Vector2.ZERO
	_sync_to_game_state()
	update_ui_health()

	var audio: Node = _get_audio()
	if is_instance_valid(audio) and audio.has_method("play_sfx"):
		audio.play_sfx("scream", 0.02, 2.0)

	var gs: Node = _get_game_state()
	if gs and gs.has_method("spawn_floating_text"):
		gs.spawn_floating_text(global_position + Vector2(0, -32), "☣ ПОЛНОЕ ЗАРАЖЕНИЕ!", Color(0.35, 1.0, 0.32))

	if hurt_particles:
		hurt_particles.color = Color(0.32, 0.92, 0.25, 1.0)
		hurt_particles.amount = 26
		hurt_particles.restart()
		hurt_particles.emitting = true

	shake_camera(14.0, 0.9)

	if is_instance_valid(animated_sprite):
		var origin_pos: Vector2 = animated_sprite.position
		for i: int in range(8):
			if not is_instance_valid(animated_sprite) or not is_inside_tree():
				return
			animated_sprite.position = origin_pos + Vector2(randf_range(-5.0, 5.0), randf_range(-3.0, 3.0))
			animated_sprite.modulate = Color(0.45, 0.95, 0.38, 1.0) if i % 2 == 0 else Color(0.28, 0.72, 0.25, 1.0)
			await get_tree().create_timer(0.11).timeout
		if is_instance_valid(animated_sprite):
			animated_sprite.position = origin_pos
			var mut_tw: Tween = create_tween().set_parallel(true)
			mut_tw.tween_property(animated_sprite, "modulate", Color(0.38, 0.85, 0.34, 0.95), 0.35)
			mut_tw.tween_property(animated_sprite, "scale", animated_sprite.scale * Vector2(1.12, 1.08), 0.35)
			mut_tw.tween_property(animated_sprite, "rotation_degrees", -18.0, 0.45)

	if not is_inside_tree():
		return
	await get_tree().create_timer(0.65).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var death_screen: Node = get_node_or_null("/root/DeathScreen")
	if is_instance_valid(death_screen) and death_screen.has_method("show_death_screen"):
		death_screen.call("show_death_screen", "ВЫ ЗАРАЗИЛИСЬ И ПРЕВРАТИЛИСЬ В ЗОМБИ!")

func die() -> void:
	if is_dead:
		return
	is_dead = true
	invulnerable = true
	velocity = Vector2.ZERO
	_sync_to_game_state()
	update_ui_health()

	if animated_sprite:
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("death"):
			animated_sprite.play("death")
		var death_tw: Tween = create_tween()
		death_tw.tween_property(animated_sprite, "modulate", Color(0.55, 0.1, 0.1, 0.85), 0.5)
		death_tw.parallel().tween_property(animated_sprite, "rotation_degrees", 90.0, 0.45)

	if not is_inside_tree():
		return
	var death_tree: SceneTree = get_tree()
	if death_tree == null:
		return
	await death_tree.create_timer(0.75).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var death_screen: Node = get_node_or_null("/root/DeathScreen")
	if is_instance_valid(death_screen) and death_screen.has_method("show_death_screen"):
		death_screen.show_death_screen()

func shake_camera(intensity: float, duration: float) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_timer = _shake_duration

func _update_camera_shake(delta: float) -> void:
	if not camera:
		return
	if _shake_timer > 0.0:
		_was_shaking = true
		_shake_timer -= delta
		var ratio: float = clampf(_shake_timer / maxf(_shake_duration, 0.001), 0.0, 1.0)
		var mag: float = _shake_intensity * ratio
		camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	elif _was_shaking:
		_was_shaking = false
		_shake_intensity = 0.0
		camera.offset = Vector2.ZERO

func _update_animation(input_dir: Vector2, is_sprinting: bool) -> void:
	if not animated_sprite or is_attacking or is_hurt or is_dead:
		return

	if input_dir != Vector2.ZERO:
		var anim_name: String = "walk"
		if is_sprinting and animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("run"):
			if absf(input_dir.x) > absf(input_dir.y):
				anim_name = "walk_lr"
				animated_sprite.flip_h = input_dir.x < 0.0
			elif input_dir.y < 0.0:
				anim_name = "walk_up"
			else:
				anim_name = "run"
			animated_sprite.speed_scale = 1.45
		else:
			animated_sprite.speed_scale = 1.0
			if absf(input_dir.x) > absf(input_dir.y):
				anim_name = "walk_lr"
				animated_sprite.flip_h = input_dir.x < 0.0
			elif input_dir.y < 0.0:
				anim_name = "walk_up"
			else:
				anim_name = "walk"

		if animated_sprite.animation != anim_name or not animated_sprite.is_playing():
			animated_sprite.play(anim_name)
	else:
		animated_sprite.speed_scale = 1.0
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("idle"):
			if animated_sprite.animation != "idle" or not animated_sprite.is_playing():
				animated_sprite.play("idle")
		elif animated_sprite.is_playing():
			animated_sprite.stop()

func _ensure_animations() -> void:
	if not animated_sprite:
		return
	var sf: SpriteFrames = animated_sprite.sprite_frames
	if sf == null:
		sf = SpriteFrames.new()
		animated_sprite.sprite_frames = sf

	var tex_down: Texture2D = load("res://assets/sprites/player_walk_down.png") as Texture2D
	var tex_lr: Texture2D = load("res://assets/sprites/player_walk_lr.png") as Texture2D

	if not sf.has_animation("idle") and tex_down:
		sf.add_animation("idle")
		sf.set_animation_loop("idle", true)
		sf.set_animation_speed("idle", 2.0)
		var f0 := AtlasTexture.new()
		f0.atlas = tex_down
		f0.region = Rect2(0, 0, 160, 135)
		sf.add_frame("idle", f0)

	if not sf.has_animation("run") and sf.has_animation("walk"):
		sf.add_animation("run")
		sf.set_animation_loop("run", true)
		sf.set_animation_speed("run", 9.0)
		for i: int in range(sf.get_frame_count("walk")):
			sf.add_frame("run", sf.get_frame_texture("walk", i))

	if not sf.has_animation("attack_melee") and tex_lr:
		sf.add_animation("attack_melee")
		sf.set_animation_loop("attack_melee", false)
		sf.set_animation_speed("attack_melee", 14.0)
		for x_off: int in [320, 640, 1120, 0]:
			var af := AtlasTexture.new()
			af.atlas = tex_lr
			af.region = Rect2(x_off, 0, 160, 134)
			sf.add_frame("attack_melee", af)

	if not sf.has_animation("hurt") and tex_down:
		sf.add_animation("hurt")
		sf.set_animation_loop("hurt", false)
		sf.set_animation_speed("hurt", 10.0)
		var hf := AtlasTexture.new()
		hf.atlas = tex_down
		hf.region = Rect2(640, 0, 160, 135)
		sf.add_frame("hurt", hf)

	if not sf.has_animation("death") and tex_down:
		sf.add_animation("death")
		sf.set_animation_loop("death", false)
		sf.set_animation_speed("death", 6.0)
		var df1 := AtlasTexture.new()
		df1.atlas = tex_down
		df1.region = Rect2(800, 0, 160, 135)
		var df2 := AtlasTexture.new()
		df2.atlas = tex_down
		df2.region = Rect2(1120, 0, 160, 135)
		sf.add_frame("death", df1)
		sf.add_frame("death", df2)

func _sync_to_game_state() -> void:
	var gs: Node = _get_game_state()
	if gs:
		gs.max_health = max_health
		gs.current_health = current_health
		gs.max_stamina = max_stamina
		gs.current_stamina = current_stamina

func update_ui_health(force_sync: bool = false) -> void:
	if not is_inside_tree():
		return
	if not is_instance_valid(_cached_hud):
		var tree: SceneTree = get_tree()
		if tree == null:
			return
		_cached_hud = tree.get_first_node_in_group("player_ui")
	var ui: Node = _cached_hud
	if is_instance_valid(ui):
		if force_sync and ui.has_method("show"):
			ui.show()
		if (force_sync or current_health != _last_ui_hp or max_health != _last_ui_max_hp) and ui.has_method("update_health"):
			ui.update_health(current_health, max_health)
			_last_ui_hp = current_health
			_last_ui_max_hp = max_health
		if (force_sync or absf(current_stamina - _last_ui_stam) >= 0.35) and ui.has_method("update_stamina"):
			ui.update_stamina(current_stamina, max_stamina)
			_last_ui_stam = current_stamina
		if force_sync and ui.has_method("sync_from_state"):
			ui.sync_from_state()

func _get_game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/GameState")

func _get_audio() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/AudioManager")
