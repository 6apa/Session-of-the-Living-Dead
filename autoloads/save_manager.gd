extends Node

const SLOT_COUNT := 6
const SLOT_PATH_TEMPLATE := "user://save_slot_%d.json"
const META_PATH := "user://save_meta.json"

signal slot_saved(slot: int, save_data: Dictionary)
signal slot_loaded(slot: int, save_data: Dictionary)

var pending_load_data: Dictionary = {}
var _session_dead_enemies: Array[String] = []

func clear_session_data() -> void:
	pending_load_data.clear()
	_session_dead_enemies.clear()

func get_slot_path(slot: int) -> String:
	return SLOT_PATH_TEMPLATE % slot

func has_slot(slot: int) -> bool:
	return FileAccess.file_exists(get_slot_path(slot))

func has_any_save() -> bool:
	for slot: int in range(1, SLOT_COUNT + 1):
		if has_slot(slot):
			return true
	return false

func get_slot_info(slot: int) -> Dictionary:
	var path: String = get_slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}

	var content: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	if json.parse(content) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}

	var data: Dictionary = json.data
	return data

func get_last_slot() -> int:
	if FileAccess.file_exists(META_PATH):
		var file: FileAccess = FileAccess.open(META_PATH, FileAccess.READ)
		if file:
			var json: JSON = JSON.new()
			if json.parse(file.get_as_text()) == OK and typeof(json.data) == TYPE_DICTIONARY:
				var meta: Dictionary = json.data
				var last_slot: int = int(meta.get("last_slot", 0))
				if last_slot >= 1 and last_slot <= SLOT_COUNT and has_slot(last_slot):
					return last_slot

	var latest_slot: int = 0
	var latest_unix: float = -1.0
	for slot: int in range(1, SLOT_COUNT + 1):
		var info: Dictionary = get_slot_info(slot)
		if not info.is_empty():
			var t: float = float(info.get("unix_time", 0.0))
			if t >= latest_unix:
				latest_unix = t
				latest_slot = slot
	return latest_slot

func _set_last_slot(slot: int) -> void:
	var file: FileAccess = FileAccess.open(META_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"last_slot": slot}))
		file.close()

func save_to_slot(slot: int) -> bool:
	var current_scene: Node = get_tree().current_scene
	if not current_scene or current_scene.scene_file_path.is_empty():
		push_warning("SaveManager: текущая сцена не имеет scene_file_path.")
		return false

	var game_state: Node = get_node_or_null("/root/GameState")
	var display_scene_name: String = current_scene.name
	if game_state and "current_location_name" in game_state and not str(game_state.current_location_name).is_empty():
		display_scene_name = str(game_state.current_location_name)

	var save_data: Dictionary = {
		"version": 2,
		"slot": slot,
		"scene_path": current_scene.scene_file_path,
		"scene_name": display_scene_name,
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"unix_time": Time.get_unix_time_from_system(),
		"dead_enemies": _collect_dead_enemies(current_scene)
	}

	var player: Node2D = _find_player()
	if player:
		save_data["player_pos"] = {
			"x": player.global_position.x,
			"y": player.global_position.y
		}
		var hp: Variant = _extract_hp(player)
		if hp != null:
			save_data["player_hp"] = hp

	if game_state and game_state.has_method("serialize_state"):
		save_data["game_state"] = game_state.serialize_state()

	var file: FileAccess = FileAccess.open(get_slot_path(slot), FileAccess.WRITE)
	if not file:
		push_error("SaveManager: ошибка записи слота %d (%s)" % [slot, FileAccess.get_open_error()])
		return false

	file.store_string(JSON.stringify(save_data, "\t"))
	file.close()
	_set_last_slot(slot)

	print("SaveManager: слот %d сохранён (%s)" % [slot, save_data["timestamp"]])
	slot_saved.emit(slot, save_data)
	return true

func load_from_slot(slot: int) -> bool:
	var save_data: Dictionary = get_slot_info(slot)
	if save_data.is_empty():
		push_warning("SaveManager: слот %d пуст или повреждён." % slot)
		return false

	var scene_path: String = str(save_data.get("scene_path", ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		push_error("SaveManager: сцена не найдена: %s" % scene_path)
		return false

	_set_last_slot(slot)
	pending_load_data = save_data.duplicate(true)
	_session_dead_enemies.clear()

	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state:
		if save_data.has("game_state") and game_state.has_method("deserialize_state"):
			game_state.deserialize_state(save_data["game_state"])
		elif game_state.has_method("reset_new_game"):
			game_state.reset_new_game()

	get_tree().paused = false
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		pending_load_data.clear()
		push_error("SaveManager: ошибка загрузки сцены (%s)" % err)
		return false

	slot_loaded.emit(slot, save_data)
	return true

func load_latest() -> bool:
	var last_slot: int = get_last_slot()
	if last_slot <= 0:
		return false
	return load_from_slot(last_slot)

func apply_pending_data(player: Node2D) -> void:
	var current_scene: Node = get_tree().current_scene
	var game_state: Node = get_node_or_null("/root/GameState")

	# При обычных переходах между локациями удаляем уже убитых врагов текущей комнаты
	if current_scene and not current_scene.scene_file_path.is_empty() and game_state and game_state.has_method("get_scene_dead_enemies"):
		var scene_dead: Array = game_state.get_scene_dead_enemies(current_scene.scene_file_path)
		if not scene_dead.is_empty():
			_apply_dead_enemies(current_scene, scene_dead)

	if pending_load_data.is_empty():
		return

	if current_scene and pending_load_data.has("dead_enemies"):
		_apply_dead_enemies(current_scene, pending_load_data["dead_enemies"])

	if player:
		if pending_load_data.has("player_pos"):
			var pos_data: Dictionary = pending_load_data["player_pos"]
			player.global_position = Vector2(
				float(pos_data.get("x", player.global_position.x)),
				float(pos_data.get("y", player.global_position.y))
			)
			if "velocity" in player:
				player.velocity = Vector2.ZERO

		if pending_load_data.has("player_hp"):
			_apply_hp(player, pending_load_data["player_hp"])
			if game_state and "current_health" in game_state:
				var eff_max: int = game_state.get_effective_max_health() if game_state.has_method("get_effective_max_health") else int(game_state.max_health)
				game_state.max_health = eff_max
				game_state.current_health = clampi(int(pending_load_data["player_hp"]), 1, eff_max)
		if player.has_method("sync_stats_from_game_state"):
			player.sync_stats_from_game_state()
		if player.has_method("update_ui_health"):
			player.update_ui_health()
		if game_state and game_state.has_signal("stats_changed"):
			game_state.stats_changed.emit()

	pending_load_data.clear()

func register_dead_enemy(enemy: Node) -> void:
	var scene_root: Node = get_tree().current_scene
	if not scene_root or not is_instance_valid(enemy) or not scene_root.is_ancestor_of(enemy):
		return
	var rel_path: String = str(scene_root.get_path_to(enemy))
	if not _session_dead_enemies.has(rel_path):
		_session_dead_enemies.append(rel_path)

	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state and not scene_root.scene_file_path.is_empty() and game_state.has_method("register_scene_dead_enemy"):
		game_state.register_scene_dead_enemy(scene_root.scene_file_path, rel_path)

func _collect_dead_enemies(scene_root: Node) -> Array[String]:
	var result: Array[String] = _session_dead_enemies.duplicate()
	for grp: String in ["enemy", "enemies"]:
		for node: Node in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(node):
				continue
			if not scene_root.is_ancestor_of(node):
				continue
			if _is_enemy_dead(node):
				var rel_path: String = str(scene_root.get_path_to(node))
				if not result.has(rel_path):
					result.append(rel_path)
	return result

func _apply_dead_enemies(scene_root: Node, dead_paths: Variant) -> void:
	if typeof(dead_paths) != TYPE_ARRAY:
		return
	for raw_path: Variant in dead_paths:
		var rel_path := NodePath(str(raw_path))
		var enemy: Node = scene_root.get_node_or_null(rel_path)
		if enemy and is_instance_valid(enemy):
			enemy.queue_free()

func _is_enemy_dead(enemy: Node) -> bool:
	if enemy.is_queued_for_deletion() or not enemy.visible:
		return true
	for prop_name: String in ["is_dead", "dead"]:
		if prop_name in enemy and bool(enemy.get(prop_name)):
			return true
	for hp_name: String in ["hp", "health", "current_hp", "current_health"]:
		if hp_name in enemy and float(enemy.get(hp_name)) <= 0.0:
			return true
	return false

func _find_player() -> Node2D:
	var player: Node = get_tree().get_first_node_in_group("player")
	if player is Node2D:
		return player as Node2D
	return null

func _extract_hp(node: Object) -> Variant:
	for prop_name: String in ["hp", "health", "current_hp", "current_health"]:
		if prop_name in node:
			return node.get(prop_name)
	return null

func _apply_hp(node: Object, value: Variant) -> void:
	for prop_name: String in ["hp", "health", "current_hp", "current_health"]:
		if prop_name in node:
			var current_val: Variant = node.get(prop_name)
			if typeof(current_val) == TYPE_FLOAT:
				node.set(prop_name, float(value))
			else:
				node.set(prop_name, int(value))
			return

func delete_slot(slot: int) -> bool:
	var path: String = get_slot_path(slot)
	if not FileAccess.file_exists(path):
		return false

	var abs_path: String = ProjectSettings.globalize_path(path)
	var err: Error = DirAccess.remove_absolute(abs_path)
	if err != OK:
		push_error("SaveManager: ошибка удаления слота %d (%s)" % [slot, err])
		return false

	if get_last_slot() == slot:
		var fallback_slot: int = 0
		for i: int in range(1, SLOT_COUNT + 1):
			if has_slot(i):
				fallback_slot = i
				break
		_set_last_slot(fallback_slot)

	print("SaveManager: слот %d удалён" % slot)
	return true
