extends Node2D

const ZOMBIE_SCENE: PackedScene = preload("res://scenes/entities/enemies/zombie.tscn")
const RUNNER_SCENE: PackedScene = preload("res://scenes/entities/enemies/zombie_runner.tscn")
const SPITTER_SCENE: PackedScene = preload("res://scenes/entities/enemies/zombie_spitter.tscn")
const BRUTE_SCENE: PackedScene = preload("res://scenes/entities/enemies/zombie_brute.tscn")
const AMBIENT_DUST_SCRIPT: Script = preload("res://scenes/world/ambient_dust.gd")

@export var location_name: String = "Локация"
@export var music_track: String = "calm"
@export var is_boss_arena: bool = false
@export var nav_bounds: Rect2 = Rect2(-560.0, -140.0, 1120.0, 480.0)
@export_enum("indoor", "basement", "street") var dust_preset: String = "indoor"

var _arena_triggered: bool = false
var _canteen_wave_started: bool = false
var _canteen_reinforcement_spawned: bool = false
var _street_waves_spawned: int = 0
var _nav_region: NavigationRegion2D = null

func _ready() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("set_location"):
		gs.set_location(location_name, music_track)

	_setup_ambient_dust()
	call_deferred("_setup_navigation")
	call_deferred("_setup_light_occluders")

	if is_boss_arena:
		_setup_boss_arena()
	elif location_name == "Столовая":
		_check_canteen_survival_start()

func _setup_ambient_dust() -> void:
	if get_node_or_null("AmbientDust") != null:
		return
	var dust := AMBIENT_DUST_SCRIPT.new() as CPUParticles2D
	dust.name = "AmbientDust"
	dust.set("preset", dust_preset)
	add_child(dust)

func _setup_navigation() -> void:
	if not is_inside_tree() or get_node_or_null("LevelNavRegion") != null:
		return
	_nav_region = NavigationRegion2D.new()
	_nav_region.name = "LevelNavRegion"
	var nav_poly := NavigationPolygon.new()
	nav_poly.agent_radius = 16.0
	nav_poly.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_poly.parsed_collision_mask = 1
	nav_poly.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	var outline := PackedVector2Array([
		Vector2(nav_bounds.position.x, nav_bounds.position.y),
		Vector2(nav_bounds.end.x, nav_bounds.position.y),
		Vector2(nav_bounds.end.x, nav_bounds.end.y),
		Vector2(nav_bounds.position.x, nav_bounds.end.y)
	])
	nav_poly.add_outline(outline)
	var source_data := NavigationMeshSourceGeometryData2D.new()
	NavigationServer2D.parse_source_geometry_data(nav_poly, source_data, self)
	NavigationServer2D.bake_from_source_geometry_data(nav_poly, source_data)
	if nav_poly.get_polygon_count() == 0:
		nav_poly.make_polygons_from_outlines()
	_nav_region.navigation_polygon = nav_poly
	add_child(_nav_region)

## Автоматически создаёт LightOccluder2D для стен и укрытий, чтобы фонарик игрока перекрывался препятствиями.
func _setup_light_occluders() -> void:
	if not is_inside_tree():
		return
	var bodies: Array[Node] = find_children("*", "StaticBody2D", true, false)
	for sb_node: Node in bodies:
		var sb := sb_node as StaticBody2D
		if sb == null or (sb.collision_layer & 1) == 0:
			continue
		if sb.get_node_or_null("AutoLightOccluder") != null:
			continue
		for child: Node in sb.get_children():
			if child is CollisionShape2D:
				var col := child as CollisionShape2D
				if col.disabled or not (col.shape is RectangleShape2D):
					continue
				var sz: Vector2 = (col.shape as RectangleShape2D).size
				# Пропускаем широкие внешние границы комнат, чтобы не затемнять двери по краям
				if sz.x > 800.0 or sz.y > 420.0:
					continue
				var occ := LightOccluder2D.new()
				occ.name = "AutoLightOccluder"
				var poly := OccluderPolygon2D.new()
				var hw: float = sz.x * 0.5
				var hh: float = sz.y * 0.5
				poly.polygon = PackedVector2Array([
					Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)
				])
				occ.occluder = poly
				occ.position = col.position
				occ.rotation = col.rotation
				sb.add_child(occ)
				break

func _exit_tree() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and "canteen_survival_active" in gs and gs.canteen_survival_active:
		gs.canteen_survival_active = false
		gs.canteen_survival_time_left = 0.0
	if gs and "street_evac_holdout_active" in gs and gs.street_evac_holdout_active:
		gs.street_evac_holdout_active = false
		gs.street_evac_time_left = 0.0

func _check_canteen_survival_start() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if not gs:
		return
	if gs.get_quest_status("lena_q2") == 1 and not gs.canteen_survived:
		_canteen_wave_started = true
		gs.canteen_survival_active = true
		gs.canteen_survival_time_left = 15.0
		_set_doors_locked(true)
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio and audio.has_method("play_sfx"):
			audio.play_sfx("zombie_aggro", 0.04)
		var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		if player and gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(player.global_position + Vector2(0, -32), "ОБОРОНА СТОЛОВОЙ: 15 с!", Color(1.0, 0.72, 0.28))

func _process(delta: float) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and "street_evac_holdout_active" in gs and gs.street_evac_holdout_active and not gs.secret_ending_unlocked:
		gs.street_evac_time_left = maxf(0.0, gs.street_evac_time_left - delta)
		if _street_waves_spawned == 0 and gs.street_evac_time_left <= 24.0:
			_street_waves_spawned = 1
			_spawn_street_wave(1)
		elif _street_waves_spawned == 1 and gs.street_evac_time_left <= 15.5:
			_street_waves_spawned = 2
			_spawn_street_wave(2)
		elif _street_waves_spawned == 2 and gs.street_evac_time_left <= 7.5:
			_street_waves_spawned = 3
			_spawn_street_wave(3)
		if gs.street_evac_time_left <= 0.0:
			gs.street_evac_holdout_active = false
			gs.secret_ending_unlocked = true
			gs.set_quest_status("street_evac", 2)
			gs.add_xp(120)
			_activate_street_bus_lights()
			var audio: Node = get_node_or_null("/root/AudioManager")
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("heal", 0.02, 2.0)
			var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
			if player and gs.has_method("spawn_floating_text"):
				gs.spawn_floating_text(player.global_position + Vector2(0, -34), "АВТОБУС ЗАВЕДЁН! Подойдите к рации [E]!", Color(0.45, 1.0, 0.72))

	if not _canteen_wave_started:
		return
	if not gs or not gs.canteen_survival_active:
		return

	if gs.canteen_survival_time_left > 0.0:
		gs.canteen_survival_time_left = maxf(0.0, gs.canteen_survival_time_left - delta)
		if not _canteen_reinforcement_spawned and (gs.canteen_survival_time_left <= 9.5 or _count_alive_room_enemies() == 0):
			_canteen_reinforcement_spawned = true
			_spawn_canteen_reinforcement()
	elif _count_alive_room_enemies() == 0:
		gs.canteen_survival_active = false
		gs.canteen_survived = true
		gs.set_quest_status("lena_q2", 11)
		_canteen_wave_started = false
		_set_doors_locked(false)
		var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		if player and gs.has_method("spawn_floating_text"):
			gs.spawn_floating_text(player.global_position + Vector2(0, -32), "СТОЛОВАЯ ЗАЩИЩЕНА! Вернитесь к Лене!", Color(0.45, 1.0, 0.58))

func _spawn_street_wave(wave_num: int) -> void:
	if _count_alive_room_enemies() >= 12:
		return
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("zombie_aggro", 0.05)
	var gs: Node = get_node_or_null("/root/GameState")
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player and gs and gs.has_method("spawn_floating_text"):
		gs.spawn_floating_text(player.global_position + Vector2(0, -36), "ВОЛНА %d/3: ЗАРАЖЁННЫЕ ПРОРЫВАЮТСЯ!" % wave_num, Color(1.0, 0.42, 0.25))

	var specs: Array = []
	match wave_num:
		1:
			specs = [[RUNNER_SCENE, Vector2(-950, 145)], [RUNNER_SCENE, Vector2(920, 130)], [ZOMBIE_SCENE, Vector2(650, -90)]]
		2:
			specs = [[RUNNER_SCENE, Vector2(-960, -85)], [RUNNER_SCENE, Vector2(940, 185)], [SPITTER_SCENE, Vector2(780, 110)]]
		_:
			specs = [[BRUTE_SCENE, Vector2(880, 140)], [RUNNER_SCENE, Vector2(-950, 165)], [RUNNER_SCENE, Vector2(920, -65)]]

	for entry: Array in specs:
		var packed: PackedScene = entry[0] as PackedScene
		var pt: Vector2 = entry[1] as Vector2
		if packed == null:
			continue
		var z: Node = packed.instantiate()
		if z is Node2D:
			(z as Node2D).global_position = pt
		add_child(z)
		if z.has_method("configure_as_minion"):
			z.configure_as_minion()

func _activate_street_bus_lights() -> void:
	for l_name: String in ["BusHeadlightL", "BusHeadlightR"]:
		var pl: PointLight2D = get_node_or_null("EvacBus/" + l_name) as PointLight2D
		if pl:
			pl.enabled = true
			pl.energy = 1.6

func _spawn_canteen_reinforcement() -> void:
	if _count_alive_room_enemies() >= 3:
		return
	var spawn_points: Array[Vector2] = [Vector2(-240, 110), Vector2(240, 110)]
	for pt: Vector2 in spawn_points:
		var z: Node = ZOMBIE_SCENE.instantiate()
		if z is Node2D:
			(z as Node2D).global_position = pt
		add_child(z)
		if z.has_method("configure_as_minion"):
			z.configure_as_minion()

func _count_alive_room_enemies() -> int:
	var alive: int = 0
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			if "is_dead" in n and not bool(n.is_dead):
				alive += 1
	return alive

func _setup_boss_arena() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.boss_defeated:
		return

	var trigger: Area2D = get_node_or_null("BossTrigger") as Area2D
	if trigger and not trigger.body_entered.is_connected(_on_boss_trigger_entered):
		trigger.body_entered.connect(_on_boss_trigger_entered)

	var boss: Node = get_node_or_null("BossZombie")
	if boss:
		if boss.has_signal("boss_defeated") and not boss.boss_defeated.is_connected(_on_boss_defeated):
			boss.boss_defeated.connect(_on_boss_defeated)

func _on_boss_trigger_entered(body: Node) -> void:
	if _arena_triggered or not body.is_in_group("player"):
		return
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.boss_defeated:
		return

	_arena_triggered = true
	_set_doors_locked(true)

	var boss: Node = get_node_or_null("BossZombie")
	if boss and boss.has_method("start_boss_fight"):
		boss.start_boss_fight()

func _on_boss_defeated() -> void:
	_set_doors_locked(false)
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_music"):
		audio.play_music("calm", 1.0)

func _set_doors_locked(locked: bool) -> void:
	for door: Node in get_tree().get_nodes_in_group("door"):
		if door.has_method("set_locked"):
			door.set_locked(locked)
