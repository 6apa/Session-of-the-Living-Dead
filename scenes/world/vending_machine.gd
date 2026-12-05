extends Interactable

@export var machine_name: String = "Торговый автомат"
@export_multiline var greeting: String = "Старый университетский автомат всё ещё работает. Можно быстро перекусить перед боем!"

func _ready() -> void:
	prompt_text = "Нажмите E — Торговый автомат"
	prompt_offset_y = -68.0
	super._ready()

func _on_interact(_player: Node2D) -> void:
	var shop: Node = get_node_or_null("/root/ShopUI")
	if shop and shop.has_method("open_shop"):
		var items: Array[Dictionary] = [
			{
				"name": "Шоколадный батончик",
				"desc": "Быстрый перекус. Восстанавливает +20 HP.",
				"price": 12,
				"type": "food_heal",
				"heal": 20
			},
			{
				"name": "Холодный энергетик",
				"desc": "Восстанавливает +15 HP и ускоряет бег на +25% на 12 сек.",
				"price": 20,
				"type": "food_boost",
				"heal": 15,
				"speed_mult": 1.25,
				"duration": 12.0
			}
		]
		shop.open_shop(machine_name, greeting, items)
