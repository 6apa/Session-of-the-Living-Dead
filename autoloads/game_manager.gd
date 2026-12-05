extends Node
## Глобальное состояние игры: уровни, опыт, валюта, инвентарь, экипировка и режимы.

signal currency_changed(new_amount: int, delta: int)
signal experience_changed(experience: int, required: int)
signal level_up(new_level: int, skill_points: int)
signal stat_changed(stat_name: StringName, new_value: float)
signal inventory_changed()
signal equipment_changed(slot: StringName, item_id: StringName)
signal game_mode_changed(mode: GameMode)

const MAX_LEVEL := 50
const INVENTORY_CAPACITY := 24
const STARTING_CURRENCY := 50

enum GameMode { GAMEPLAY, CUTSCENE, DIALOGUE, PHONE, MENU }

const STAT_LABELS := {
	&"vitality": "Живучесть",
	&"endurance": "Выносливость",
	&"strength": "Сила",
	&"agility": "Ловкость",
	&"luck": "Удача"
}

const ITEMS := {
	&"medkit": {
		"name": "Аптечка",
		"slot": &"consumable",
		"description": "Восстанавливает 40 единиц здоровья.",
		"heal": 40,
		"price": 30
	},
	&"energy_drink": {
		"name": "Энергетик",
		"slot": &"consumable",
		"description": "Полностью восстанавливает выносливость.",
		"stamina": 100,
		"price": 25
	},
	&"crowbar": {
		"name": "Монтировка",
		"slot": &"weapon",
		"description": "Тяжёлая стальная монтировка лаборанта.",
		"damage": 12,
		"stat_bonuses": {&"strength": 3.0},
		"price": 120
	},
	&"fire_axe": {
		"name": "Пожарный топор",
		"slot": &"weapon",
		"description": "Рубящее оружие из щита пожарной безопасности.",
		"damage": 20,
		"stat_bonuses": {&"strength": 5.0, &"agility": -1.0},
		"price": 260
	},
	&"lab_coat": {
		"name": "Халат лаборанта",
		"slot": &"outfit",
		"description": "Лёгкий халат. Почти не защищает, но не мешает двигаться.",
		"defense": 2,
		"stat_bonuses": {&"agility": 2.0},
		"price": 80
	},
	&"security_jacket": {
		"name": "Куртка охраны",
		"slot": &"outfit",
		"description": "Плотная куртка с нашивками службы безопасности.",
		"defense": 6,
		"stat_bonuses": {&"vitality": 3.0},
		"price": 200
	},
	&"lucky_charm": {
		"name": "Талисман удачи",
		"slot": &"accessory",
		"description": "Странный кулон из лаборатории. Пахнет озоном.",
		"stat_bonuses": {&"luck": 4.0},
		"price": 150
	}
}

var level: int = 1
var experience: int = 0
var skill_points: int = 0
var currency: int = STARTING_CURRENCY
var current_mode: GameMode = GameMode.GAMEPLAY
var pending_spawn: StringName = &""
## Флаг: после катсцены в медпункте проигрывается пробуждение (фокус камеры + стартовый квест).
var pending_awakening: bool = false

var base_stats: Dictionary = {
	&"vitality": 5.0,
	&"endurance": 5.0,
	&"strength": 5.0,
	&"agility": 5.0,
	&"luck": 5.0
}

var inventory: Array[Dictionary] = []
var equipment: Dictionary = {
	&"weapon": &"",
	&"outfit": &"",
	&"accessory": &""
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

#region Режимы игры

func is_gameplay_active() -> bool:
	return current_mode == GameMode.GAMEPLAY

func set_game_mode(mode: GameMode) -> void:
	if current_mode == mode:
		return
	current_mode = mode
	game_mode_changed.emit(mode)

#endregion

#region Прокачка

func experience_to_next(level_value: int = -1) -> int:
	var lvl: int = level if level_value < 0 else level_value
	return int(100.0 * pow(float(lvl), 1.35))

func add_experience(amount: int) -> void:
	if amount <= 0 or level >= MAX_LEVEL:
		return
	experience += amount
	while level < MAX_LEVEL and experience >= experience_to_next(level):
		experience -= experience_to_next(level)
		level += 1
		skill_points += 3
		level_up.emit(level, skill_points)
	experience_changed.emit(experience, experience_to_next(level))

func upgrade_stat(stat_name: StringName, amount: float = 1.0) -> bool:
	if skill_points <= 0 or not base_stats.has(stat_name):
		return false
	skill_points -= 1
	base_stats[stat_name] = float(base_stats[stat_name]) + amount
	stat_changed.emit(stat_name, get_stat(stat_name))
	return true

func get_stat(stat_name: StringName) -> float:
	var value: float = float(base_stats.get(stat_name, 0.0))
	for slot: StringName in equipment:
		var item_id: StringName = get_equipped_item_id(slot)
		if item_id == &"":
			continue
		var item: Dictionary = ITEMS.get(item_id, {})
		var bonuses: Dictionary = item.get("stat_bonuses", {})
		value += float(bonuses.get(stat_name, 0.0))
	return value

func get_max_health() -> int:
	return int(80.0 + get_stat(&"vitality") * 12.0)

func get_max_stamina() -> int:
	return int(60.0 + get_stat(&"endurance") * 8.0)

func get_damage_multiplier() -> float:
	return 1.0 + get_stat(&"strength") * 0.05

func get_move_speed_multiplier() -> float:
	return 1.0 + get_stat(&"agility") * 0.03

func get_crit_chance() -> float:
	return minf(0.05 + get_stat(&"luck") * 0.01, 0.5)

#endregion

#region Валюта

func add_currency(amount: int) -> void:
	if amount == 0:
		return
	currency = maxi(currency + amount, 0)
	currency_changed.emit(currency, amount)

func spend_currency(amount: int) -> bool:
	if amount < 0 or currency < amount:
		return false
	currency -= amount
	currency_changed.emit(currency, -amount)
	return true

func can_afford(amount: int) -> bool:
	return currency >= amount

#endregion

#region Инвентарь и экипировка

func get_item_count(item_id: StringName) -> int:
	var total: int = 0
	for entry: Dictionary in inventory:
		if StringName(str(entry.get("id", ""))) == item_id:
			total += int(entry.get("count", 0))
	return total

func has_item(item_id: StringName, count: int = 1) -> bool:
	return get_item_count(item_id) >= count

func add_item(item_id: StringName, count: int = 1) -> bool:
	if count <= 0 or not ITEMS.has(item_id):
		return false
	for entry: Dictionary in inventory:
		if StringName(str(entry.get("id", ""))) == item_id:
			entry["count"] = int(entry.get("count", 0)) + count
			inventory_changed.emit()
			return true
	if inventory.size() >= INVENTORY_CAPACITY:
		return false
	inventory.append({"id": str(item_id), "count": count})
	inventory_changed.emit()
	return true

func remove_item(item_id: StringName, count: int = 1) -> bool:
	if count <= 0 or not has_item(item_id, count):
		return false
	var left: int = count
	for i: int in range(inventory.size() - 1, -1, -1):
		var entry: Dictionary = inventory[i]
		if StringName(str(entry.get("id", ""))) != item_id:
			continue
		var have: int = int(entry.get("count", 0))
		var used: int = mini(have, left)
		entry["count"] = have - used
		left -= used
		if int(entry["count"]) <= 0:
			inventory.remove_at(i)
		if left <= 0:
			break
	inventory_changed.emit()
	return true

func equip_item(item_id: StringName) -> bool:
	if not has_item(item_id):
		return false
	var item: Dictionary = ITEMS.get(item_id, {})
	var slot: StringName = StringName(str(item.get("slot", "")))
	if slot not in [&"weapon", &"outfit", &"accessory"]:
		return false
	equipment[slot] = item_id
	equipment_changed.emit(slot, item_id)
	return true

func unequip_item(slot: StringName) -> bool:
	if not equipment.has(slot):
		return false
	equipment[slot] = &""
	equipment_changed.emit(slot, &"")
	return true

func get_equipped_item_id(slot: StringName) -> StringName:
	return StringName(str(equipment.get(slot, "")))

func get_item_name(item_id: StringName) -> String:
	var item: Dictionary = ITEMS.get(item_id, {})
	return str(item.get("name", str(item_id)))

func get_item_description(item_id: StringName) -> String:
	var item: Dictionary = ITEMS.get(item_id, {})
	return str(item.get("description", ""))

func get_item_price(item_id: StringName) -> int:
	var item: Dictionary = ITEMS.get(item_id, {})
	return int(item.get("price", 0))

func use_consumable(item_id: StringName) -> bool:
	var item: Dictionary = ITEMS.get(item_id, {})
	if str(item.get("slot", "")) != "consumable" or not has_item(item_id):
		return false
	var player: Node = get_tree().get_first_node_in_group("player")
	if player == null:
		return false
	var used: bool = false
	if int(item.get("heal", 0)) > 0 and player.has_method("heal"):
		used = bool(player.heal(int(item.get("heal", 0))))
	if int(item.get("stamina", 0)) > 0 and player.has_method("restore_stamina"):
		used = bool(player.restore_stamina(int(item.get("stamina", 0)))) or used
	if used:
		remove_item(item_id, 1)
	return used

#endregion

#region Сохранение

func serialize_state() -> Dictionary:
	var inv: Array = []
	for entry: Dictionary in inventory:
		inv.append({"id": str(entry.get("id", "")), "count": int(entry.get("count", 0))})
	var equip: Dictionary = {}
	for slot: StringName in equipment:
		equip[str(slot)] = str(get_equipped_item_id(slot))
	var stats_out: Dictionary = {}
	for stat_name: StringName in base_stats:
		stats_out[str(stat_name)] = float(base_stats[stat_name])
	return {
		"level": level,
		"experience": experience,
		"skill_points": skill_points,
		"currency": currency,
		"stats": stats_out,
		"inventory": inv,
		"equipment": equip
	}

func restore_state(data: Dictionary) -> void:
	level = clampi(int(data.get("level", 1)), 1, MAX_LEVEL)
	experience = maxi(int(data.get("experience", 0)), 0)
	skill_points = maxi(int(data.get("skill_points", 0)), 0)
	currency = maxi(int(data.get("currency", STARTING_CURRENCY)), 0)
	var stats_in: Variant = data.get("stats", {})
	if typeof(stats_in) == TYPE_DICTIONARY:
		for stat_name: StringName in base_stats:
			base_stats[stat_name] = float((stats_in as Dictionary).get(str(stat_name), base_stats[stat_name]))
	inventory.clear()
	var inv_in: Variant = data.get("inventory", [])
	if typeof(inv_in) == TYPE_ARRAY:
		for raw: Variant in (inv_in as Array):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = raw
			var item_id := StringName(str(entry.get("id", "")))
			if ITEMS.has(item_id):
				add_item(item_id, int(entry.get("count", 1)))
	var equip_in: Variant = data.get("equipment", {})
	if typeof(equip_in) == TYPE_DICTIONARY:
		for slot: StringName in equipment:
			equipment[slot] = StringName(str((equip_in as Dictionary).get(str(slot), "")))
	currency_changed.emit(currency, 0)
	experience_changed.emit(experience, experience_to_next(level))
	inventory_changed.emit()

#endregion
