class_name WeaponData
extends Resource

## Типизированная конфигурация оружия (ближнего и огнестрельного).
@export var id: String = "fist"
@export var display_name: String = "Кулаки"
@export var is_firearm: bool = false
@export var damage: int = 16
@export var attack_range: float = 36.0
@export var hitbox_width: float = 32.0
@export var attack_arc_deg: float = 65.0
@export var windup_time: float = 0.05
@export var active_time: float = 0.08
@export var recovery_time: float = 0.09
@export var cooldown: float = 0.18
@export var knockback: float = 150.0
@export var stamina_cost: float = 10.0
@export var crit_chance: float = 0.1
@export var crit_multiplier: float = 1.65
@export var dismember_chance: float = 0.0
@export var stagger_power: float = 1.0
@export var color: Color = Color(0.65, 0.88, 1.0, 0.85)
@export var icon_path: String = ""

## Параметры огнестрельного оружия
@export var ammo_type: String = ""
@export var mag_size: int = 0
@export var reload_time: float = 1.2
@export var pellet_count: int = 1
@export var spread_deg: float = 2.0
@export var noise_radius: float = 450.0
@export var shake_intensity: float = 4.0

## Создаёт экземпляр WeaponData из словаря GameState.WEAPONS.
static func from_dict(w_id: String, d: Dictionary) -> Resource:
	var res := new()
	res.id = w_id
	res.display_name = str(d.get("name", w_id))
	res.is_firearm = bool(d.get("is_firearm", false))
	res.damage = int(d.get("damage", 16))
	res.attack_range = float(d.get("attack_range", d.get("range", 38.0)))
	res.hitbox_width = float(d.get("hitbox_width", 36.0))
	res.attack_arc_deg = float(d.get("attack_arc_deg", 80.0))
	res.windup_time = float(d.get("windup_time", 0.06))
	res.active_time = float(d.get("active_time", 0.085))
	res.recovery_time = float(d.get("recovery_time", 0.10))
	res.cooldown = float(d.get("cooldown", 0.22))
	res.knockback = float(d.get("knockback", 180.0))
	res.stamina_cost = float(d.get("stamina_cost", 12.0))
	res.crit_chance = float(d.get("crit_chance", 0.12))
	res.crit_multiplier = float(d.get("crit_multiplier", 1.75))
	res.dismember_chance = float(d.get("dismember_chance", 0.1))
	res.stagger_power = float(d.get("stagger_power", 1.0))
	var col_val: Variant = d.get("color", Color(0.65, 0.88, 1.0, 0.85))
	res.color = col_val as Color if col_val is Color else Color(0.65, 0.88, 1.0, 0.85)
	res.icon_path = str(d.get("icon", ""))
	res.ammo_type = str(d.get("ammo_type", ""))
	res.mag_size = int(d.get("mag_size", 0))
	res.reload_time = float(d.get("reload_time", 1.3))
	res.pellet_count = maxi(1, int(d.get("pellet_count", 1)))
	res.spread_deg = float(d.get("spread_deg", 2.0))
	res.noise_radius = float(d.get("noise_radius", 480.0))
	res.shake_intensity = float(d.get("shake_intensity", 4.0))
	return res
