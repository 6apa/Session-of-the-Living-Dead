extends Node
## Централизованное состояние квестов: журнал, цели, награды и прогресс сюжета.

signal quest_state_changed(quest_id: StringName, state: QuestState)
signal quest_objective_updated(quest_id: StringName, objective_id: StringName, current: int, required: int)
signal quest_completed(quest_id: StringName, rewards: Dictionary)
signal quest_notification(quest_id: StringName, message: String)

enum QuestState { LOCKED, AVAILABLE, ACTIVE, COMPLETED }

const QUESTS := {
	&"awakening": {
		"title": "Пробуждение",
		"description": "Вы пришли в себя в медпункте. Поговорите с врачом и выясните, что произошло.",
		"objectives": {
			&"talk_doctor": {
				"text": "Поговорить с врачом",
				"required": 1,
				"target": &"doctor"
			}
		},
		"rewards": {"experience": 40, "currency": 20},
		"unlocks": [&"supplies"]
	},
	&"supplies": {
		"title": "Медицинские припасы",
		"description": "Врачу не хватает лекарств. Найдите две аптечки в общежитии и вернитесь к нему.",
		"objectives": {
			&"collect_medkits": {
				"text": "Собрать аптечки",
				"required": 2,
				"target": &"medkit"
			},
			&"return_doctor": {
				"text": "Вернуться к врачу",
				"required": 1,
				"target": &"doctor"
			}
		},
		"rewards": {"experience": 70, "currency": 40, "items": {"medkit": 1}},
		"unlocks": [&"canteen_clear"]
	},
	&"canteen_clear": {
		"title": "Зачистка столовой",
		"description": "Продавщица заперта в столовой. Помогите ей и разберитесь с заражёнными.",
		"objectives": {
			&"reach_canteen": {
				"text": "Добраться до столовой",
				"required": 1,
				"target": &"canteen"
			},
			&"kill_zombies": {
				"text": "Уничтожить заражённых",
				"required": 4,
				"target": &"zombie"
			},
			&"talk_merchant": {
				"text": "Поговорить с продавщицей",
				"required": 1,
				"target": &"merchant"
			}
		},
		"rewards": {"experience": 120, "currency": 80, "items": {"energy_drink": 2}},
		"unlocks": []
	}
}

## id цели -> {"current": int, "completed": bool}
var objectives: Dictionary = {}
var states: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for quest_id: StringName in QUESTS:
		states[quest_id] = QuestState.LOCKED
		objectives[quest_id] = {}
		var quest: Dictionary = QUESTS[quest_id]
		var quest_objectives: Dictionary = quest.get("objectives", {})
		for objective_id: StringName in quest_objectives:
			objectives[quest_id][objective_id] = {"current": 0, "completed": false}
	states[&"awakening"] = QuestState.AVAILABLE
	quest_state_changed.emit(&"awakening", QuestState.AVAILABLE)

#region Состояние квестов

func get_quest_state(quest_id: StringName) -> QuestState:
	return states.get(quest_id, QuestState.LOCKED) as QuestState

func is_quest_active(quest_id: StringName) -> bool:
	return get_quest_state(quest_id) == QuestState.ACTIVE

func is_quest_completed(quest_id: StringName) -> bool:
	return get_quest_state(quest_id) == QuestState.COMPLETED

func get_quest_title(quest_id: StringName) -> String:
	var quest: Dictionary = QUESTS.get(quest_id, {})
	return str(quest.get("title", str(quest_id)))

func get_quest_description(quest_id: StringName) -> String:
	var quest: Dictionary = QUESTS.get(quest_id, {})
	return str(quest.get("description", ""))

func get_active_quests() -> Array[StringName]:
	var result: Array[StringName] = []
	for quest_id: StringName in QUESTS:
		if is_quest_active(quest_id):
			result.append(quest_id)
	return result

func start_quest(quest_id: StringName) -> bool:
	if not QUESTS.has(quest_id):
		return false
	var state: QuestState = get_quest_state(quest_id)
	if state != QuestState.AVAILABLE:
		return false
	states[quest_id] = QuestState.ACTIVE
	quest_state_changed.emit(quest_id, QuestState.ACTIVE)
	quest_notification.emit(quest_id, "Новое задание: %s" % get_quest_title(quest_id))
	return true

func set_quest_state(quest_id: StringName, state: QuestState) -> void:
	if not QUESTS.has(quest_id):
		return
	states[quest_id] = state
	quest_state_changed.emit(quest_id, state)

#endregion

#region Прогресс целей

func _advance_objective(quest_id: StringName, objective_id: StringName, amount: int = 1) -> void:
	if not is_quest_active(quest_id):
		return
	var quest_objectives: Dictionary = (QUESTS[quest_id] as Dictionary).get("objectives", {})
	if not quest_objectives.has(objective_id):
		return
	var progress: Dictionary = (objectives[quest_id] as Dictionary).get(objective_id, {})
	if bool(progress.get("completed", false)):
		return
	var required: int = int((quest_objectives[objective_id] as Dictionary).get("required", 1))
	var current: int = clampi(int(progress.get("current", 0)) + amount, 0, required)
	progress["current"] = current
	progress["completed"] = current >= required
	(objectives[quest_id] as Dictionary)[objective_id] = progress
	quest_objective_updated.emit(quest_id, objective_id, current, required)
	_check_quest_completion(quest_id)

func _check_quest_completion(quest_id: StringName) -> void:
	var quest_objectives: Dictionary = (QUESTS[quest_id] as Dictionary).get("objectives", {})
	for objective_id: StringName in quest_objectives:
		var progress: Dictionary = (objectives[quest_id] as Dictionary).get(objective_id, {})
		if not bool(progress.get("completed", false)):
			return
	_complete_quest(quest_id)

func _complete_quest(quest_id: StringName) -> void:
	if not is_quest_active(quest_id):
		return
	states[quest_id] = QuestState.COMPLETED
	var rewards: Dictionary = (QUESTS[quest_id] as Dictionary).get("rewards", {})
	var game_manager: Node = get_node_or_null(^"/root/GameManager")
	if game_manager != null:
		if game_manager.has_method("add_experience"):
			game_manager.add_experience(int(rewards.get("experience", 0)))
		if game_manager.has_method("add_currency"):
			game_manager.add_currency(int(rewards.get("currency", 0)))
		var reward_items: Variant = rewards.get("items", {})
		if typeof(reward_items) == TYPE_DICTIONARY:
			for raw_id: Variant in (reward_items as Dictionary):
				var item_id := StringName(str(raw_id))
				if game_manager.has_method("add_item"):
					game_manager.add_item(item_id, int((reward_items as Dictionary)[raw_id]))
	for unlocked_id: Variant in (QUESTS[quest_id] as Dictionary).get("unlocks", []):
		var unlocked_quest := StringName(str(unlocked_id))
		if get_quest_state(unlocked_quest) == QuestState.LOCKED:
			states[unlocked_quest] = QuestState.AVAILABLE
			quest_state_changed.emit(unlocked_quest, QuestState.AVAILABLE)
			quest_notification.emit(unlocked_quest, "Доступно новое задание: %s" % get_quest_title(unlocked_quest))
	quest_completed.emit(quest_id, rewards)
	quest_notification.emit(quest_id, "Задание выполнено: %s" % get_quest_title(quest_id))
	quest_state_changed.emit(quest_id, QuestState.COMPLETED)

func get_objective_progress(quest_id: StringName, objective_id: StringName) -> Dictionary:
	var quest_objectives: Dictionary = (QUESTS.get(quest_id, {}) as Dictionary).get("objectives", {})
	var info: Dictionary = quest_objectives.get(objective_id, {})
	var progress: Dictionary = (objectives.get(quest_id, {}) as Dictionary).get(objective_id, {})
	return {
		"text": str(info.get("text", str(objective_id))),
		"current": int(progress.get("current", 0)),
		"required": int(info.get("required", 1)),
		"completed": bool(progress.get("completed", false))
	}

func get_quest_objectives(quest_id: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var quest_objectives: Dictionary = (QUESTS.get(quest_id, {}) as Dictionary).get("objectives", {})
	for objective_id: StringName in quest_objectives:
		result.append(get_objective_progress(quest_id, objective_id))
	return result

#endregion

#region Уведомления от игровых систем

func notify_talked(npc_id: StringName) -> void:
	if npc_id == &"doctor":
		if is_quest_active(&"awakening"):
			_advance_objective(&"awakening", &"talk_doctor")
		elif is_quest_active(&"supplies"):
			var game_manager: Node = get_node_or_null(^"/root/GameManager")
			if game_manager != null and game_manager.has_method("has_item") \
					and bool(game_manager.has_item(&"medkit", 2)):
				if game_manager.has_method("remove_item"):
					game_manager.remove_item(&"medkit", 2)
				_advance_objective(&"supplies", &"return_doctor")
			else:
				quest_notification.emit(&"supplies", "Врачу нужно ещё две аптечки.")
	elif npc_id == &"merchant":
		_advance_objective(&"canteen_clear", &"talk_merchant")

func notify_location_reached(location_id: StringName) -> void:
	if location_id == &"canteen":
		_advance_objective(&"canteen_clear", &"reach_canteen")

func notify_item_collected(item_id: StringName, _count: int = 1) -> void:
	if item_id == &"medkit":
		var game_manager: Node = get_node_or_null(^"/root/GameManager")
		if game_manager != null and game_manager.has_method("get_item_count"):
			var have: int = int(game_manager.get_item_count(&"medkit"))
			var progress: Dictionary = get_objective_progress(&"supplies", &"collect_medkits")
			var target: int = clampi(have, 0, int(progress.get("required", 2)))
			var delta: int = target - int(progress.get("current", 0))
			if delta > 0:
				_advance_objective(&"supplies", &"collect_medkits", delta)

func notify_enemy_killed(enemy_id: StringName) -> void:
	if enemy_id == &"zombie" or enemy_id == &"boss" or enemy_id == &"minion":
		_advance_objective(&"canteen_clear", &"kill_zombies")

#endregion

#region Сохранение

func serialize_state() -> Dictionary:
	var quests_out: Dictionary = {}
	for quest_id: StringName in QUESTS:
		var objectives_out: Dictionary = {}
		var quest_objectives: Dictionary = (objectives[quest_id] as Dictionary)
		for objective_id: StringName in quest_objectives:
			var progress: Dictionary = quest_objectives[objective_id]
			objectives_out[str(objective_id)] = {
				"current": int(progress.get("current", 0)),
				"completed": bool(progress.get("completed", false))
			}
		quests_out[str(quest_id)] = {
			"state": int(get_quest_state(quest_id)),
			"objectives": objectives_out
		}
	return {"quests": quests_out}

func restore_state(data: Dictionary) -> void:
	var quests_in: Variant = data.get("quests", {})
	if typeof(quests_in) != TYPE_DICTIONARY:
		return
	for quest_id: StringName in QUESTS:
		var quest_data: Variant = (quests_in as Dictionary).get(str(quest_id), {})
		if typeof(quest_data) != TYPE_DICTIONARY:
			continue
		var raw_state: int = int((quest_data as Dictionary).get("state", QuestState.LOCKED))
		states[quest_id] = clampi(raw_state, int(QuestState.LOCKED), int(QuestState.COMPLETED)) as QuestState
		var objectives_in: Variant = (quest_data as Dictionary).get("objectives", {})
		if typeof(objectives_in) == TYPE_DICTIONARY:
			for objective_id: StringName in (objectives[quest_id] as Dictionary):
				var progress_in: Variant = (objectives_in as Dictionary).get(str(objective_id), {})
				if typeof(progress_in) != TYPE_DICTIONARY:
					continue
				(objectives[quest_id] as Dictionary)[objective_id] = {
					"current": int((progress_in as Dictionary).get("current", 0)),
					"completed": bool((progress_in as Dictionary).get("completed", false))
				}
	for quest_id: StringName in QUESTS:
		quest_state_changed.emit(quest_id, get_quest_state(quest_id))

#endregion
