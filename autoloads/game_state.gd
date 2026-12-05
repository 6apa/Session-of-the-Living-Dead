extends Node

signal stats_changed
signal speed_boost_updated(multiplier: float, remaining: float)
signal quests_changed
signal lore_changed
signal location_changed(location_name: String)
signal boss_defeated_signal
signal infection_changed(infected: bool, time_left: float, buildup: float)
signal noise_emitted(world_pos: Vector2, radius: float)

const WEAPONS := {
	"fist": {
		"name": "Кулаки",
		"is_firearm": false,
		"damage": 16,
		"range": 36.0,
		"attack_range": 36.0,
		"hitbox_width": 32.0,
		"attack_arc_deg": 65.0,
		"windup_time": 0.05,
		"active_time": 0.075,
		"recovery_time": 0.08,
		"knockback": 150.0,
		"cooldown": 0.18,
		"stamina_cost": 10.0,
		"crit_chance": 0.08,
		"crit_multiplier": 1.6,
		"dismember_chance": 0.0,
		"stagger_power": 0.8,
		"color": Color(0.65, 0.88, 1.0, 0.85),
		"icon": "res://assets/sprites/weapons/weapon_fist.png"
	},
	"knife": {
		"name": "Охотничий нож",
		"is_firearm": false,
		"damage": 21,
		"range": 40.0,
		"attack_range": 40.0,
		"hitbox_width": 28.0,
		"attack_arc_deg": 70.0,
		"windup_time": 0.035,
		"active_time": 0.065,
		"recovery_time": 0.065,
		"knockback": 110.0,
		"cooldown": 0.13,
		"stamina_cost": 8.0,
		"crit_chance": 0.26,
		"crit_multiplier": 1.85,
		"dismember_chance": 0.18,
		"stagger_power": 0.7,
		"color": Color(0.85, 0.94, 1.0, 0.92),
		"icon": "res://assets/sprites/weapons/weapon_knife.png"
	},
	"baton": {
		"name": "Дубинка вахтёра",
		"is_firearm": false,
		"damage": 25,
		"range": 50.0,
		"attack_range": 50.0,
		"hitbox_width": 40.0,
		"attack_arc_deg": 85.0,
		"windup_time": 0.065,
		"active_time": 0.085,
		"recovery_time": 0.09,
		"knockback": 270.0,
		"cooldown": 0.22,
		"stamina_cost": 12.0,
		"crit_chance": 0.12,
		"crit_multiplier": 1.65,
		"dismember_chance": 0.08,
		"stagger_power": 1.6,
		"color": Color(0.45, 0.72, 1.0, 0.92),
		"icon": "res://assets/sprites/weapons/weapon_baton.png"
	},
	"crowbar": {
		"name": "Монтировка",
		"is_firearm": false,
		"damage": 33,
		"range": 60.0,
		"attack_range": 60.0,
		"hitbox_width": 46.0,
		"attack_arc_deg": 95.0,
		"windup_time": 0.085,
		"active_time": 0.095,
		"recovery_time": 0.105,
		"knockback": 285.0,
		"cooldown": 0.24,
		"stamina_cost": 14.0,
		"crit_chance": 0.16,
		"crit_multiplier": 1.75,
		"dismember_chance": 0.20,
		"stagger_power": 1.7,
		"color": Color(1.0, 0.82, 0.30, 0.94),
		"icon": "res://assets/sprites/weapons/weapon_crowbar.png"
	},
	"axe": {
		"name": "Пожарный топор",
		"is_firearm": false,
		"damage": 48,
		"range": 80.0,
		"attack_range": 80.0,
		"hitbox_width": 64.0,
		"attack_arc_deg": 128.0,
		"windup_time": 0.16,
		"active_time": 0.115,
		"recovery_time": 0.15,
		"knockback": 365.0,
		"cooldown": 0.40,
		"stamina_cost": 20.0,
		"crit_chance": 0.22,
		"crit_multiplier": 1.9,
		"dismember_chance": 0.42,
		"stagger_power": 2.4,
		"color": Color(1.0, 0.26, 0.26, 0.95),
		"icon": "res://assets/sprites/weapons/weapon_axe.png"
	},
	"pistol": {
		"name": "ПМ охранника",
		"is_firearm": true,
		"damage": 17,
		"range": 390.0,
		"attack_range": 390.0,
		"hitbox_width": 16.0,
		"attack_arc_deg": 12.0,
		"knockback": 125.0,
		"cooldown": 0.36,
		"stamina_cost": 5.0,
		"crit_chance": 0.14,
		"crit_multiplier": 1.65,
		"dismember_chance": 0.12,
		"stagger_power": 0.95,
		"ammo_type": "9mm",
		"mag_size": 7,
		"reload_time": 1.85,
		"pellet_count": 1,
		"spread_deg": 6.5,
		"noise_radius": 640.0,
		"shake_intensity": 5.5,
		"color": Color(1.0, 0.88, 0.42, 0.95),
		"icon": "res://assets/sprites/weapons/weapon_pistol.png"
	},
	"shotgun": {
		"name": "Помповый дробовик",
		"is_firearm": true,
		"damage": 11,
		"range": 260.0,
		"attack_range": 260.0,
		"hitbox_width": 32.0,
		"attack_arc_deg": 24.0,
		"knockback": 240.0,
		"cooldown": 0.98,
		"stamina_cost": 10.0,
		"crit_chance": 0.12,
		"crit_multiplier": 1.6,
		"dismember_chance": 0.40,
		"stagger_power": 2.0,
		"ammo_type": "12gauge",
		"mag_size": 4,
		"reload_time": 2.45,
		"pellet_count": 6,
		"spread_deg": 26.0,
		"noise_radius": 880.0,
		"shake_intensity": 12.0,
		"color": Color(1.0, 0.56, 0.22, 0.95),
		"icon": "res://assets/sprites/weapons/weapon_shotgun.png"
	}
}

const WeaponDataClass = preload("res://scenes/weapons/weapon_data.gd")
const WEAPON_ORDER := ["fist", "knife", "baton", "crowbar", "axe", "pistol", "shotgun"]
const MAX_SKILL_RANK := 5

var max_health: int = 100
var current_health: int = 100
var max_stamina: float = 100.0
var current_stamina: float = 100.0
var currency: int = 15
var medkits: int = 1
var bandages: int = 1

# Опыт и прокачка
var level: int = 1
var xp: int = 0
var xp_to_next: int = 60
var skill_points: int = 0
var skill_strength: int = 0
var skill_vitality: int = 0
var skill_endurance: int = 0
var skill_agility: int = 0

# Оружие
var unlocked_weapons: Array[String] = ["fist"]
var equipped_weapon: String = "fist"
var ammo_reserve: Dictionary = {"9mm": 6, "12gauge": 2}
var mag_ammo: Dictionary = {"pistol": 7, "shotgun": 2}
var antidotes: int = 1
var flares: int = 2
var _weapon_resource_cache: Dictionary = {}

# Система заражения игрока
var infection_buildup: float = 0.0
var is_infected: bool = false
var infection_time_left: float = 0.0
var infection_max_time: float = 45.0
var _infection_tick_warn: float = 0.0

# Прогресс новых локаций и секретной концовки
var basement_power_restored: bool = false
var street_radio_activated: bool = false
var street_evac_holdout_active: bool = false
var street_evac_time_left: float = 0.0
var secret_ending_unlocked: bool = false

# Счётчики и квесты
var zombies_killed: int = 0
var corridor_zombies_killed: int = 0
var canteen_zombies_killed: int = 0
var aud201_zombies_killed: int = 0
var aud205_zombies_killed: int = 0
var canteen_survived: bool = false
var canteen_survival_active: bool = false
var canteen_survival_time_left: float = 0.0
var quest_items: Array[String] = []
var inspected_lore_ids: Array[String] = []
var quests: Dictionary = {
	"anton_main": 0,
	"anton_delivery": 0,
	"guard_q1": 0,
	"guard_q2": 0,
	"lena_q1": 0,
	"lena_q2": 0,
	"luda_delivery": 0,
	"vova_q1": 0,
	"vova_q2": 0,
	"basement_power": 0,
	"street_evac": 0
}
var ending_choice: String = ""
var unlocked_endings: Array[String] = []

var speed_boost_remaining: float = 0.0
var speed_boost_multiplier: float = 1.0

var has_boss_key: bool = false
var boss_defeated: bool = false
var quest_accepted: bool = false
var quest_completed: bool = false
var current_location_name: String = "Общежитие"
var pending_spawn_tag: String = ""

var looted_ids: Array[String] = []
var dead_enemies_by_scene: Dictionary = {}

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _is_transitioning: bool = false
var _hitstop_active: bool = false
var _attack_block_until_msec: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_fade_overlay()

func _process(delta: float) -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null or tree.paused or _is_transitioning:
		return
	if speed_boost_remaining > 0.0:
		speed_boost_remaining = maxf(0.0, speed_boost_remaining - delta)
		if speed_boost_remaining <= 0.0:
			speed_boost_multiplier = 1.0
			speed_boost_updated.emit(speed_boost_multiplier, 0.0)
			stats_changed.emit()
		else:
			speed_boost_updated.emit(speed_boost_multiplier, speed_boost_remaining)

	# Обработка таймера заражения игрока
	if is_infected:
		var player: Node = tree.get_first_node_in_group("player")
		if is_instance_valid(player) and not ("is_dead" in player and bool(player.is_dead)):
			infection_time_left = maxf(0.0, infection_time_left - delta)
			_infection_tick_warn += delta
			if _infection_tick_warn >= 1.0:
				_infection_tick_warn = 0.0
				infection_changed.emit(is_infected, infection_time_left, infection_buildup)
			if infection_time_left <= 0.0:
				is_infected = false
				infection_changed.emit(false, 0.0, 100.0)
				if player.has_method("turn_into_zombie"):
					player.turn_into_zombie()
				elif player.has_method("die"):
					player.die()

func _build_fade_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "TransitionFadeLayer"
	_fade_layer.layer = 95
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade_rect)

func block_player_attack(duration_sec: float = 0.22) -> void:
	var target_msec: int = Time.get_ticks_msec() + int(round(duration_sec * 1000.0))
	_attack_block_until_msec = maxi(_attack_block_until_msec, target_msec)

func is_player_attack_blocked() -> bool:
	return Time.get_ticks_msec() < _attack_block_until_msec

func reset_new_game() -> void:
	level = 1
	xp = 0
	xp_to_next = 60
	skill_points = 0
	skill_strength = 0
	skill_vitality = 0
	skill_endurance = 0
	skill_agility = 0

	max_health = 100
	current_health = 100
	max_stamina = 100.0
	current_stamina = 100.0
	currency = 15
	medkits = 1
	bandages = 1

	unlocked_weapons = ["fist"]
	equipped_weapon = "fist"
	ammo_reserve = {"9mm": 6, "12gauge": 2}
	mag_ammo = {"pistol": 7, "shotgun": 2}
	antidotes = 1
	flares = 2
	infection_buildup = 0.0
	is_infected = false
	infection_time_left = 0.0
	_infection_tick_warn = 0.0
	basement_power_restored = false
	street_radio_activated = false
	street_evac_holdout_active = false
	street_evac_time_left = 0.0
	secret_ending_unlocked = false

	zombies_killed = 0
	corridor_zombies_killed = 0
	canteen_zombies_killed = 0
	aud201_zombies_killed = 0
	aud205_zombies_killed = 0
	canteen_survived = false
	canteen_survival_active = false
	canteen_survival_time_left = 0.0
	quest_items.clear()
	inspected_lore_ids.clear()
	quests = {
		"anton_main": 0,
		"anton_delivery": 0,
		"guard_q1": 0,
		"guard_q2": 0,
		"lena_q1": 0,
		"lena_q2": 0,
		"luda_delivery": 0,
		"vova_q1": 0,
		"vova_q2": 0,
		"basement_power": 0,
		"street_evac": 0
	}
	ending_choice = ""

	speed_boost_remaining = 0.0
	speed_boost_multiplier = 1.0
	has_boss_key = false
	boss_defeated = false
	quest_accepted = false
	quest_completed = false
	current_location_name = "Общежитие"
	pending_spawn_tag = ""
	looted_ids.clear()
	dead_enemies_by_scene.clear()
	var sm: Node = get_node_or_null("/root/SaveManager") if is_inside_tree() else null
	if is_instance_valid(sm) and sm.has_method("clear_session_data"):
		sm.clear_session_data()
	_attack_block_until_msec = 0
	_hitstop_active = false
	_is_transitioning = false
	Engine.time_scale = 1.0
	lore_changed.emit()
	quests_changed.emit()
	stats_changed.emit()

func get_effective_max_health() -> int:
	return 100 + (level - 1) * 10 + skill_vitality * 30

func get_effective_max_stamina() -> float:
	return 100.0 + float(level - 1) * 6.0 + float(skill_endurance) * 25.0

func get_bonus_damage() -> int:
	return (level - 1) * 3 + skill_strength * 9

func get_bonus_speed() -> float:
	return float(skill_agility) * 15.0 + float(level - 1) * 2.0

func get_bonus_crit_chance() -> float:
	return float(level - 1) * 0.02 + float(skill_strength) * 0.03 + float(skill_agility) * 0.04

func get_damage_taken_multiplier() -> float:
	return maxf(0.55, 1.0 - float(skill_vitality) * 0.08)

func get_infection_resistance_multiplier() -> float:
	return maxf(0.40, 1.0 - float(skill_vitality) * 0.12)

func get_reload_time_multiplier() -> float:
	return maxf(0.45, 1.0 - float(skill_endurance) * 0.14)

func get_dash_cooldown_multiplier() -> float:
	return maxf(0.45, 1.0 - float(skill_agility) * 0.12)

func get_recoil_multiplier() -> float:
	return maxf(0.35, 1.0 - float(skill_agility) * 0.14)

func get_knockback_multiplier() -> float:
	return 1.0 + float(skill_strength) * 0.12

func get_weapon_data(w_id: String = "") -> Dictionary:
	var key: String = equipped_weapon if w_id.is_empty() else w_id
	return WEAPONS.get(key, WEAPONS["fist"])

## Возвращает типизированный ресурс WeaponData с кэшированием.
func get_weapon_resource(w_id: String = "") -> WeaponDataClass:
	var key: String = equipped_weapon if w_id.is_empty() else w_id
	if not WEAPONS.has(key):
		key = "fist"
	if not _weapon_resource_cache.has(key):
		_weapon_resource_cache[key] = WeaponDataClass.from_dict(key, WEAPONS[key])
	return _weapon_resource_cache[key] as WeaponDataClass

func add_ammo(ammo_type: String, count: int) -> void:
	if ammo_type.is_empty() or count == 0:
		return
	ammo_reserve[ammo_type] = maxi(0, int(ammo_reserve.get(ammo_type, 0)) + count)
	stats_changed.emit()
	_sync_hud()

func get_ammo_reserve(ammo_type: String) -> int:
	return int(ammo_reserve.get(ammo_type, 0))

func get_mag_ammo(w_id: String) -> int:
	var res: WeaponDataClass = get_weapon_resource(w_id)
	return int(mag_ammo.get(w_id, res.mag_size))

func set_mag_ammo(w_id: String, count: int) -> void:
	var res: WeaponDataClass = get_weapon_resource(w_id)
	mag_ammo[w_id] = clampi(count, 0, res.mag_size)
	stats_changed.emit()
	_sync_hud()

## Заряжает магазин оружия из запаса боеприпасов и возвращает число дозаряженных патронов.
func reload_weapon_ammo(w_id: String) -> int:
	var res: WeaponDataClass = get_weapon_resource(w_id)
	if not res.is_firearm or res.mag_size <= 0:
		return 0
	var cur_mag: int = get_mag_ammo(w_id)
	var needed: int = res.mag_size - cur_mag
	if needed <= 0:
		return 0
	var reserve: int = get_ammo_reserve(res.ammo_type)
	if reserve <= 0:
		return 0
	var loaded: int = mini(needed, reserve)
	ammo_reserve[res.ammo_type] = reserve - loaded
	mag_ammo[w_id] = cur_mag + loaded
	stats_changed.emit()
	_sync_hud()
	return loaded

func add_antidote(count: int = 1) -> void:
	antidotes = maxi(0, antidotes + count)
	stats_changed.emit()
	_sync_hud()

func add_flare(count: int = 1) -> void:
	flares = maxi(0, flares + count)
	stats_changed.emit()
	_sync_hud()

## Накапливает инфекцию или с заданным шансом вызывает активное заражение игрока.
func apply_infection_exposure(chance: float, buildup_amount: float) -> void:
	if is_infected:
		# Повторный укус немного ускоряет развитие инфекции
		infection_time_left = maxf(3.0, infection_time_left - 2.5)
		infection_changed.emit(is_infected, infection_time_left, infection_buildup)
		return
	infection_buildup = clampf(infection_buildup + buildup_amount, 0.0, 100.0)
	var triggered: bool = infection_buildup >= 100.0 or randf() < clampf(chance, 0.0, 1.0)
	if triggered:
		is_infected = true
		infection_time_left = infection_max_time
		infection_buildup = 100.0
		var audio: Node = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
		if is_instance_valid(audio) and audio.has_method("play_sfx"):
			audio.play_sfx("infection_warn", 0.04, 2.0)
		var tree: SceneTree = get_tree() if is_inside_tree() else null
		var player: Node2D = tree.get_first_node_in_group("player") as Node2D if tree != null else null
		if is_instance_valid(player):
			spawn_floating_text(player.global_position + Vector2(0, -34), "☣ ЗАРАЖЕНИЕ! Исп. Антидот [T]!", Color(0.35, 1.0, 0.42))
	infection_changed.emit(is_infected, infection_time_left, infection_buildup)
	stats_changed.emit()
	_sync_hud()

## Полностью излечивает заражение и сбрасывает шкалу инфекции.
func cure_infection() -> bool:
	var had_any: bool = is_infected or infection_buildup > 0.0
	is_infected = false
	infection_time_left = 0.0
	infection_buildup = 0.0
	infection_changed.emit(false, 0.0, 0.0)
	stats_changed.emit()
	_sync_hud()
	return had_any

## Распространяет шум (от выстрела или объекта) на всех врагов в радиусе.
func emit_noise(world_pos: Vector2, radius: float) -> void:
	noise_emitted.emit(world_pos, radius)
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for enemy: Node in tree.get_nodes_in_group("enemy"):
		if is_instance_valid(enemy) and enemy.has_method("on_noise_heard"):
			enemy.call("on_noise_heard", world_pos, radius)

func unlock_weapon(w_id: String) -> void:
	if WEAPONS.has(w_id) and not unlocked_weapons.has(w_id):
		unlocked_weapons.append(w_id)
		equipped_weapon = w_id
		stats_changed.emit()
		_sync_hud()

func equip_weapon(w_id: String) -> bool:
	if unlocked_weapons.has(w_id):
		equipped_weapon = w_id
		stats_changed.emit()
		_sync_hud()
		return true
	return false

func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	var leveled_up: bool = false
	var gained_points: int = 0
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		var pts: int = 2 if (level in [3, 5, 7]) else 1
		skill_points += pts
		gained_points += pts
		xp_to_next = int(round(float(xp_to_next) * 1.38))
		max_health = get_effective_max_health()
		max_stamina = get_effective_max_stamina()
		current_health = clampi(current_health + int(round(float(max_health) * 0.5)), 1, max_health)
		current_stamina = max_stamina
		leveled_up = true

	if leveled_up:
		var audio: Node = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
		if is_instance_valid(audio) and audio.has_method("play_sfx"):
			audio.play_sfx("heal", 0.02, 2.0)
		var tree: SceneTree = get_tree() if is_inside_tree() else null
		var player: Node2D = tree.get_first_node_in_group("player") as Node2D if tree != null else null
		if is_instance_valid(player):
			if player.has_method("sync_stats_from_game_state"):
				player.sync_stats_from_game_state()
			elif "current_health" in player:
				player.current_health = current_health
			spawn_floating_text(player.global_position + Vector2(0, -28), "УРОВЕНЬ %d! +10 HP, +3 Урон, +%d Очк.!" % [level, gained_points], Color(0.45, 1.0, 0.95))

	stats_changed.emit()
	_sync_hud()

func upgrade_skill(skill_id: String) -> bool:
	if skill_points <= 0:
		return false
	match skill_id:
		"strength":
			if skill_strength >= MAX_SKILL_RANK:
				return false
			skill_strength += 1
		"vitality":
			if skill_vitality >= MAX_SKILL_RANK:
				return false
			skill_vitality += 1
			max_health = get_effective_max_health()
			current_health = clampi(current_health + 30, 1, max_health)
		"endurance":
			if skill_endurance >= MAX_SKILL_RANK:
				return false
			skill_endurance += 1
			max_stamina = get_effective_max_stamina()
			current_stamina = max_stamina
		"agility":
			if skill_agility >= MAX_SKILL_RANK:
				return false
			skill_agility += 1
		_:
			return false

	skill_points -= 1
	var audio: Node = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if is_instance_valid(audio) and audio.has_method("play_sfx"):
		audio.play_sfx("coin_buy", 0.03)

	var tree: SceneTree = get_tree() if is_inside_tree() else null
	var player: Node = tree.get_first_node_in_group("player") if tree != null else null
	if is_instance_valid(player) and player.has_method("sync_stats_from_game_state"):
		player.sync_stats_from_game_state()

	stats_changed.emit()
	_sync_hud()
	return true

func register_zombie_kill(scene_path: String, xp_reward: int) -> void:
	zombies_killed += 1
	if scene_path.ends_with("corridor.tscn"):
		corridor_zombies_killed += 1
	elif scene_path.ends_with("canteen.tscn"):
		canteen_zombies_killed += 1
	elif scene_path.ends_with("lecture_room.tscn"):
		aud201_zombies_killed += 1
	elif scene_path.ends_with("lecture_room_2.tscn"):
		aud205_zombies_killed += 1
	add_xp(xp_reward)
	quests_changed.emit()

func get_completed_side_quests_count() -> int:
	var count: int = 0
	for k: String in ["anton_delivery", "guard_q1", "guard_q2", "lena_q1", "lena_q2", "luda_delivery", "vova_q1", "vova_q2"]:
		if get_quest_status(k) == 2:
			count += 1
	return count

func get_secret_ending_requirements() -> Dictionary:
	var side_count: int = get_completed_side_quests_count()
	return {
		"power_ok": basement_power_restored,
		"fuel_ok": has_quest_item("bus_fuel"),
		"boss_ok": boss_defeated,
		"quests_count": side_count,
		"quests_ok": side_count >= 3,
		"key_ok": has_quest_item("evac_bus_key")
	}

func can_start_street_evac() -> bool:
	var req: Dictionary = get_secret_ending_requirements()
	return bool(req["power_ok"]) and bool(req["fuel_ok"]) and bool(req["boss_ok"]) and bool(req["quests_ok"]) and bool(req["key_ok"])

func can_unlock_true_ending() -> bool:
	return get_completed_side_quests_count() >= 4 and get_quest_status("anton_delivery") == 2 and inspected_lore_ids.size() >= 3

func register_ending(ending_id: String) -> void:
	ending_choice = ending_id
	if not ending_id.is_empty() and not unlocked_endings.has(ending_id):
		unlocked_endings.append(ending_id)
	stats_changed.emit()

func add_quest_item(item_id: String) -> void:
	if not item_id.is_empty() and not quest_items.has(item_id):
		quest_items.append(item_id)
		quests_changed.emit()
		stats_changed.emit()
		_sync_hud()

func remove_quest_item(item_id: String) -> void:
	if quest_items.has(item_id):
		quest_items.erase(item_id)
		quests_changed.emit()
		stats_changed.emit()
		_sync_hud()

func has_quest_item(item_id: String) -> bool:
	return quest_items.has(item_id)

func register_lore_inspected(lore_id: String) -> bool:
	if lore_id.is_empty() or inspected_lore_ids.has(lore_id):
		return false
	inspected_lore_ids.append(lore_id)
	lore_changed.emit()
	stats_changed.emit()
	return true

func is_lore_inspected(lore_id: String) -> bool:
	return inspected_lore_ids.has(lore_id)

func get_quest_status(quest_id: String) -> int:
	return int(quests.get(quest_id, 0))

func set_quest_status(quest_id: String, status_val: int) -> void:
	quests[quest_id] = status_val
	quests_changed.emit()
	stats_changed.emit()
	_sync_hud()

func set_location(loc_name: String, music_track: String = "") -> void:
	current_location_name = loc_name
	location_changed.emit(loc_name)
	if not music_track.is_empty() and is_inside_tree():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if is_instance_valid(audio) and audio.has_method("play_music"):
			audio.play_music(music_track)
	_sync_hud()

func add_currency(amount: int) -> void:
	if amount == 0:
		return
	currency = maxi(0, currency + amount)
	stats_changed.emit()
	_sync_hud()

func spend_currency(amount: int) -> bool:
	if amount < 0 or currency < amount:
		return false
	currency -= amount
	stats_changed.emit()
	_sync_hud()
	return true

func add_medkit(count: int = 1) -> void:
	medkits = maxi(0, medkits + count)
	stats_changed.emit()
	_sync_hud()

func add_bandage(count: int = 1) -> void:
	bandages = maxi(0, bandages + count)
	stats_changed.emit()
	_sync_hud()

func apply_speed_boost(multiplier: float, duration: float) -> void:
	speed_boost_multiplier = maxf(speed_boost_multiplier, multiplier)
	speed_boost_remaining = maxf(speed_boost_remaining, duration)
	stats_changed.emit()
	_sync_hud()

func register_looted(loot_id: String) -> void:
	if not loot_id.is_empty() and not looted_ids.has(loot_id):
		looted_ids.append(loot_id)

func is_looted(loot_id: String) -> bool:
	return looted_ids.has(loot_id)

func register_scene_dead_enemy(scene_path: String, rel_path: String) -> void:
	if scene_path.is_empty() or rel_path.is_empty():
		return
	var arr: Array = dead_enemies_by_scene.get(scene_path, [])
	if not arr.has(rel_path):
		arr.append(rel_path)
		dead_enemies_by_scene[scene_path] = arr

func get_scene_dead_enemies(scene_path: String) -> Array:
	return dead_enemies_by_scene.get(scene_path, [])

func accept_quest() -> void:
	quest_accepted = true
	set_quest_status("anton_main", 1)

func mark_boss_defeated() -> void:
	boss_defeated = true
	has_boss_key = true
	quest_completed = true
	quests["anton_main"] = 2
	boss_defeated_signal.emit()
	quests_changed.emit()
	stats_changed.emit()
	_sync_hud()

func transition_to_scene(scene_path: String, spawn_tag: String = "") -> void:
	if _is_transitioning or not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		push_warning("GameState: сцена не найдена: %s" % scene_path)
		return

	_is_transitioning = true
	pending_spawn_tag = spawn_tag
	Engine.time_scale = 1.0

	if is_instance_valid(_fade_rect):
		var tween_out: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween_out.tween_property(_fade_rect, "color:a", 1.0, 0.22)
		await tween_out.finished

	if not is_instance_valid(self) or not is_inside_tree():
		_is_transitioning = false
		return
	tree = get_tree()
	if tree == null:
		_is_transitioning = false
		return

	tree.paused = false
	var err: Error = tree.change_scene_to_file(scene_path)
	if err != OK:
		push_error("GameState: ошибка перехода в сцену %s (%s)" % [scene_path, err])

	await tree.process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		_is_transitioning = false
		return
	tree = get_tree()
	if tree == null:
		_is_transitioning = false
		return
	await tree.process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		_is_transitioning = false
		return

	if is_instance_valid(_fade_rect):
		var tween_in: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween_in.tween_property(_fade_rect, "color:a", 0.0, 0.25)
		await tween_in.finished
	_is_transitioning = false

func is_transitioning() -> bool:
	return _is_transitioning

func request_camera_shake(intensity: float, duration: float) -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var player: Node = tree.get_first_node_in_group("player")
	if is_instance_valid(player) and player.has_method("shake_camera"):
		player.shake_camera(intensity, duration)

func hitstop(time_scale: float = 0.08, duration: float = 0.055) -> void:
	if _hitstop_active or not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null or tree.paused:
		return
	_hitstop_active = true
	Engine.time_scale = clampf(time_scale, 0.02, 1.0)
	await tree.create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_active = false

func spawn_floating_text(world_pos: Vector2, text_str: String, color: Color = Color.WHITE) -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var scene_root: Node = tree.current_scene
	if not is_instance_valid(scene_root):
		return

	var container := Node2D.new()
	container.z_index = 50
	container.global_position = world_pos + Vector2(randf_range(-10.0, 10.0), -18.0)

	var label := Label.new()
	label.text = text_str
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-95.0, -14.0)
	label.size = Vector2(190.0, 28.0)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	label.add_theme_constant_override("outline_size", 4)
	container.add_child(label)
	scene_root.add_child(container)

	var tween: Tween = container.create_tween().set_parallel(true)
	tween.tween_property(container, "global_position:y", container.global_position.y - 34.0, 0.85)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.85).set_delay(0.18)
	tween.chain().tween_callback(container.queue_free)

## Всплывающие цифры урона с поддержкой критов и дополнительных меток.
func spawn_damage_number(world_pos: Vector2, amount: int, is_crit: bool = false, extra_tag: String = "") -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var scene_root: Node = tree.current_scene
	if not is_instance_valid(scene_root):
		return

	var container := Node2D.new()
	container.z_index = 55
	container.global_position = world_pos + Vector2(randf_range(-14.0, 14.0), -22.0)

	var label := Label.new()
	var txt: String = ("CRIT -%d!" % amount) if is_crit else ("-%d" % amount)
	if not extra_tag.is_empty():
		txt += " " + extra_tag
	label.text = txt
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-100.0, -16.0)
	label.size = Vector2(200.0, 32.0)
	label.add_theme_font_size_override("font_size", 21 if is_crit else 16)
	label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.18) if is_crit else Color(1.0, 0.93, 0.52))
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.98))
	label.add_theme_constant_override("outline_size", 4)
	container.add_child(label)
	scene_root.add_child(container)

	if is_crit:
		container.scale = Vector2(1.42, 1.42)
	var drift_x: float = randf_range(-18.0, 18.0)
	var tw: Tween = container.create_tween().set_parallel(true)
	tw.tween_property(container, "global_position", container.global_position + Vector2(drift_x, -38.0), 0.72)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(container, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	tw.tween_property(label, "modulate:a", 0.0, 0.72).set_delay(0.18)
	tw.chain().tween_callback(container.queue_free)

func _sync_hud() -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var hud: Node = tree.get_first_node_in_group("player_ui")
	if is_instance_valid(hud) and hud.has_method("sync_from_state"):
		hud.sync_from_state()

func serialize_state() -> Dictionary:
	return {
		"level": level,
		"xp": xp,
		"xp_to_next": xp_to_next,
		"skill_points": skill_points,
		"skill_strength": skill_strength,
		"skill_vitality": skill_vitality,
		"skill_endurance": skill_endurance,
		"skill_agility": skill_agility,
		"max_health": max_health,
		"current_health": current_health,
		"max_stamina": max_stamina,
		"current_stamina": current_stamina,
		"currency": currency,
		"medkits": medkits,
		"bandages": bandages,
		"unlocked_weapons": unlocked_weapons.duplicate(),
		"equipped_weapon": equipped_weapon,
		"ammo_reserve": ammo_reserve.duplicate(true),
		"mag_ammo": mag_ammo.duplicate(true),
		"antidotes": antidotes,
		"flares": flares,
		"infection_buildup": infection_buildup,
		"is_infected": is_infected,
		"infection_time_left": infection_time_left,
		"basement_power_restored": basement_power_restored,
		"street_radio_activated": street_radio_activated,
		"secret_ending_unlocked": secret_ending_unlocked,
		"zombies_killed": zombies_killed,
		"corridor_zombies_killed": corridor_zombies_killed,
		"canteen_zombies_killed": canteen_zombies_killed,
		"aud201_zombies_killed": aud201_zombies_killed,
		"aud205_zombies_killed": aud205_zombies_killed,
		"canteen_survived": canteen_survived,
		"quest_items": quest_items.duplicate(),
		"inspected_lore_ids": inspected_lore_ids.duplicate(),
		"quests": quests.duplicate(true),
		"ending_choice": ending_choice,
		"unlocked_endings": unlocked_endings.duplicate(),
		"has_boss_key": has_boss_key,
		"boss_defeated": boss_defeated,
		"quest_accepted": quest_accepted,
		"quest_completed": quest_completed,
		"current_location_name": current_location_name,
		"looted_ids": looted_ids.duplicate(),
		"dead_enemies_by_scene": dead_enemies_by_scene.duplicate(true)
	}

func deserialize_state(data: Dictionary) -> void:
	level = maxi(1, int(data.get("level", 1)))
	xp = maxi(0, int(data.get("xp", 0)))
	xp_to_next = maxi(20, int(data.get("xp_to_next", 60)))
	skill_points = maxi(0, int(data.get("skill_points", 0)))
	skill_strength = clampi(int(data.get("skill_strength", 0)), 0, MAX_SKILL_RANK)
	skill_vitality = clampi(int(data.get("skill_vitality", 0)), 0, MAX_SKILL_RANK)
	skill_endurance = clampi(int(data.get("skill_endurance", 0)), 0, MAX_SKILL_RANK)
	skill_agility = clampi(int(data.get("skill_agility", 0)), 0, MAX_SKILL_RANK)

	max_health = get_effective_max_health()
	current_health = clampi(int(data.get("current_health", max_health)), 1, max_health)
	max_stamina = get_effective_max_stamina()
	current_stamina = clampf(float(data.get("current_stamina", max_stamina)), 0.0, max_stamina)
	currency = int(data.get("currency", 15))
	medkits = int(data.get("medkits", 1))
	bandages = int(data.get("bandages", 1))

	unlocked_weapons.clear()
	var raw_w: Variant = data.get("unlocked_weapons", ["fist"])
	if typeof(raw_w) == TYPE_ARRAY:
		for w: Variant in raw_w:
			unlocked_weapons.append(str(w))
	if unlocked_weapons.is_empty():
		unlocked_weapons.append("fist")
	equipped_weapon = str(data.get("equipped_weapon", "fist"))
	if not unlocked_weapons.has(equipped_weapon):
		equipped_weapon = "fist"

	var raw_ammo: Variant = data.get("ammo_reserve", {"9mm": 6, "12gauge": 2})
	ammo_reserve = (raw_ammo as Dictionary).duplicate(true) if typeof(raw_ammo) == TYPE_DICTIONARY else {"9mm": 6, "12gauge": 2}
	var raw_mag: Variant = data.get("mag_ammo", {"pistol": 7, "shotgun": 2})
	mag_ammo = (raw_mag as Dictionary).duplicate(true) if typeof(raw_mag) == TYPE_DICTIONARY else {"pistol": 7, "shotgun": 2}
	antidotes = maxi(0, int(data.get("antidotes", 1)))
	flares = maxi(0, int(data.get("flares", 2)))
	infection_buildup = clampf(float(data.get("infection_buildup", 0.0)), 0.0, 100.0)
	is_infected = bool(data.get("is_infected", false))
	infection_time_left = maxf(0.0, float(data.get("infection_time_left", 0.0)))
	_infection_tick_warn = 0.0
	basement_power_restored = bool(data.get("basement_power_restored", false))
	street_radio_activated = bool(data.get("street_radio_activated", false))
	street_evac_holdout_active = false
	street_evac_time_left = 0.0
	secret_ending_unlocked = bool(data.get("secret_ending_unlocked", false))

	zombies_killed = int(data.get("zombies_killed", 0))
	corridor_zombies_killed = int(data.get("corridor_zombies_killed", 0))
	canteen_zombies_killed = int(data.get("canteen_zombies_killed", 0))
	aud201_zombies_killed = int(data.get("aud201_zombies_killed", 0))
	aud205_zombies_killed = int(data.get("aud205_zombies_killed", 0))
	canteen_survived = bool(data.get("canteen_survived", false))
	canteen_survival_active = false
	canteen_survival_time_left = 0.0
	ending_choice = str(data.get("ending_choice", ""))

	unlocked_endings.clear()
	var raw_endings: Variant = data.get("unlocked_endings", [])
	if typeof(raw_endings) == TYPE_ARRAY:
		for e_id: Variant in raw_endings:
			unlocked_endings.append(str(e_id))

	quest_items.clear()
	var raw_qi: Variant = data.get("quest_items", [])
	if typeof(raw_qi) == TYPE_ARRAY:
		for q: Variant in raw_qi:
			quest_items.append(str(q))

	inspected_lore_ids.clear()
	var raw_lore: Variant = data.get("inspected_lore_ids", [])
	if typeof(raw_lore) == TYPE_ARRAY:
		for l: Variant in raw_lore:
			inspected_lore_ids.append(str(l))

	var raw_q: Variant = data.get("quests", {})
	if typeof(raw_q) == TYPE_DICTIONARY:
		for k: String in quests.keys():
			if (raw_q as Dictionary).has(k):
				quests[k] = int((raw_q as Dictionary)[k])

	speed_boost_remaining = 0.0
	speed_boost_multiplier = 1.0
	has_boss_key = bool(data.get("has_boss_key", false))
	boss_defeated = bool(data.get("boss_defeated", false))
	quest_accepted = bool(data.get("quest_accepted", false))
	quest_completed = bool(data.get("quest_completed", false))
	current_location_name = str(data.get("current_location_name", "Общежитие"))
	pending_spawn_tag = ""

	looted_ids.clear()
	var raw_looted: Variant = data.get("looted_ids", [])
	if typeof(raw_looted) == TYPE_ARRAY:
		for item: Variant in raw_looted:
			looted_ids.append(str(item))

	dead_enemies_by_scene.clear()
	var raw_dead: Variant = data.get("dead_enemies_by_scene", {})
	if typeof(raw_dead) == TYPE_DICTIONARY:
		dead_enemies_by_scene = (raw_dead as Dictionary).duplicate(true)

	lore_changed.emit()
	quests_changed.emit()
	stats_changed.emit()
	_sync_hud()
