extends Area2D

enum PickupType { CURRENCY, MEDKIT, BANDAGE, BOSS_KEY, QUEST_ITEM, AMMO_PISTOL, AMMO_SHOTGUN, ANTIDOTE, WEAPON, FLARE }

const MAX_DYNAMIC_PICKUPS: int = 24
const DYNAMIC_GROUP: String = "dynamic_pickups"

const TEX_COIN: Texture2D = preload("res://assets/sprites/props/coin.png")
const TEX_MEDKIT: Texture2D = preload("res://assets/sprites/props/medkit.png")
const TEX_BANDAGE: Texture2D = preload("res://assets/sprites/props/bandage.png")
const TEX_KEY: Texture2D = preload("res://assets/sprites/props/key.png")
const TEX_NOTES: Texture2D = preload("res://assets/sprites/quest/quest_notes.png")
const TEX_BADGE: Texture2D = preload("res://assets/sprites/quest/guard_badge.png")
const TEX_USB: Texture2D = preload("res://assets/sprites/quest/usb_drive.png")

@export var pickup_type: PickupType = PickupType.CURRENCY
@export var amount: int = 15
@export var quest_item_id: String = ""
@export var weapon_id: String = ""
@export var loot_id: String = ""
@export var magnet_radius: float = 100.0
@export var magnet_speed: float = 280.0

var is_dynamic_drop: bool = false
var _is_scene_placed: bool = false
var _bob_time: float = 0.0
var _base_y: float = -4.0
var _collected: bool = false
var _badge_lbl: Label = null

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	_is_scene_placed = (not is_dynamic_drop and owner != null)
	if _is_scene_placed:
		if loot_id.is_empty():
			var scene_root: Node = get_tree().current_scene if is_inside_tree() else null
			var scene_tag: String = scene_root.scene_file_path if (scene_root and not scene_root.scene_file_path.is_empty()) else "room"
			loot_id = "%s::pickup_%s" % [scene_tag, name]
		if gs and gs.has_method("is_looted") and gs.is_looted(loot_id):
			queue_free()
			return
		if pickup_type == PickupType.BOSS_KEY and gs and "has_boss_key" in gs and gs.has_boss_key:
			queue_free()
			return
	else:
		add_to_group(DYNAMIC_GROUP)
		_enforce_dynamic_pickup_limit()

	if pickup_type == PickupType.QUEST_ITEM and not quest_item_id.is_empty():
		if gs and gs.has_method("has_quest_item") and gs.has_quest_item(quest_item_id):
			queue_free()
			return
	elif pickup_type == PickupType.WEAPON and not weapon_id.is_empty():
		if gs and "unlocked_weapons" in gs and (gs.unlocked_weapons as Array).has(weapon_id):
			queue_free()
			return

	if sprite:
		_base_y = sprite.position.y
	_refresh_visual()
	body_entered.connect(_on_body_entered)

	scale = Vector2(0.4, 0.4)
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _enforce_dynamic_pickup_limit() -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var existing: Array[Node] = tree.get_nodes_in_group(DYNAMIC_GROUP)
	if existing.size() <= MAX_DYNAMIC_PICKUPS:
		return
	var to_remove: int = existing.size() - MAX_DYNAMIC_PICKUPS
	for node: Node in existing:
		if to_remove <= 0:
			break
		if node == self or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if "pickup_type" in node:
			var pt: int = int(node.get("pickup_type"))
			if pt in [PickupType.BOSS_KEY, PickupType.QUEST_ITEM, PickupType.WEAPON]:
				continue
		node.queue_free()
		to_remove -= 1

func setup(type_val: PickupType, amt: int, q_id: String = "", w_id: String = "") -> void:
	is_dynamic_drop = true
	pickup_type = type_val
	amount = amt
	quest_item_id = q_id
	weapon_id = w_id
	if is_inside_tree():
		_refresh_visual()

func _ensure_badge_label(txt: String, col: Color) -> void:
	if _badge_lbl == null:
		_badge_lbl = Label.new()
		_badge_lbl.position = Vector2(-50, -34)
		_badge_lbl.size = Vector2(100, 20)
		_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_badge_lbl.add_theme_font_size_override("font_size", 11)
		_badge_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		_badge_lbl.add_theme_constant_override("outline_size", 3)
		add_child(_badge_lbl)
	_badge_lbl.text = txt
	_badge_lbl.add_theme_color_override("font_color", col)
	_badge_lbl.visible = not txt.is_empty()

func _refresh_visual() -> void:
	if not sprite:
		return
	sprite.modulate = Color.WHITE
	if _badge_lbl:
		_badge_lbl.visible = false
	match pickup_type:
		PickupType.CURRENCY:
			sprite.texture = TEX_COIN
			sprite.scale = Vector2(0.75, 0.75)
		PickupType.MEDKIT:
			sprite.texture = TEX_MEDKIT
			sprite.scale = Vector2(0.85, 0.85)
		PickupType.BANDAGE:
			sprite.texture = TEX_BANDAGE
			sprite.scale = Vector2(0.8, 0.8)
		PickupType.BOSS_KEY:
			sprite.texture = TEX_KEY
			sprite.scale = Vector2(0.95, 0.95)
		PickupType.AMMO_PISTOL:
			sprite.texture = _make_box_icon(Color(0.95, 0.76, 0.24), Color(0.28, 0.22, 0.08))
			sprite.scale = Vector2.ONE
			_ensure_badge_label("9мм x%d" % amount, Color(1.0, 0.9, 0.45))
		PickupType.AMMO_SHOTGUN:
			sprite.texture = _make_box_icon(Color(0.92, 0.26, 0.22), Color(0.35, 0.10, 0.08))
			sprite.scale = Vector2.ONE
			_ensure_badge_label("Дробь x%d" % amount, Color(1.0, 0.55, 0.35))
		PickupType.ANTIDOTE:
			var anti_path: String = "res://assets/sprites/weapons/item_antidote.png"
			if ResourceLoader.exists(anti_path):
				sprite.texture = load(anti_path) as Texture2D
				sprite.scale = Vector2(0.85, 0.85)
			else:
				sprite.texture = _make_box_icon(Color(0.32, 0.96, 0.45), Color(0.10, 0.35, 0.16))
				sprite.scale = Vector2.ONE
			_ensure_badge_label("Антидот", Color(0.45, 1.0, 0.58))
		PickupType.FLARE:
			var flare_path: String = "res://assets/sprites/weapons/item_flare.png"
			if ResourceLoader.exists(flare_path):
				sprite.texture = load(flare_path) as Texture2D
				sprite.scale = Vector2(0.85, 0.85)
			else:
				sprite.texture = _make_box_icon(Color(0.96, 0.35, 0.22), Color(0.35, 0.08, 0.05))
				sprite.scale = Vector2.ONE
			_ensure_badge_label("Шашка x%d" % maxi(1, amount), Color(1.0, 0.56, 0.32))
		PickupType.WEAPON:
			var w_tex_path: String = ""
			match weapon_id:
				"knife":
					w_tex_path = "res://assets/sprites/weapons/weapon_knife.png"
				"baton":
					w_tex_path = "res://assets/sprites/weapons/weapon_baton.png"
				"crowbar":
					w_tex_path = "res://assets/sprites/weapons/weapon_crowbar.png"
				"axe":
					w_tex_path = "res://assets/sprites/weapons/weapon_axe.png"
				"pistol":
					w_tex_path = "res://assets/sprites/weapons/weapon_pistol.png"
				"shotgun":
					w_tex_path = "res://assets/sprites/weapons/weapon_shotgun.png"
			if not w_tex_path.is_empty() and ResourceLoader.exists(w_tex_path):
				sprite.texture = load(w_tex_path) as Texture2D
				sprite.scale = Vector2(0.9, 0.9)
			else:
				sprite.texture = _make_gun_icon(weapon_id == "shotgun")
				sprite.scale = Vector2.ONE
			var gs: Node = get_node_or_null("/root/GameState")
			var w_title: String = weapon_id
			if gs and gs.has_method("get_weapon_data"):
				w_title = str(gs.get_weapon_data(weapon_id).get("name", weapon_id))
			_ensure_badge_label(w_title, Color(0.75, 0.94, 1.0))
		PickupType.QUEST_ITEM:
			match quest_item_id:
				"guard_badge":
					sprite.texture = TEX_BADGE
				"usb_tickets":
					sprite.texture = TEX_USB
				"evac_bus_key":
					sprite.texture = TEX_KEY
					sprite.modulate = Color(0.45, 1.0, 0.85)
					_ensure_badge_label("Ключ автобуса", Color(0.45, 1.0, 0.85))
				"bus_fuel":
					sprite.texture = _make_fuel_can_icon()
					sprite.scale = Vector2.ONE
					_ensure_badge_label("Топливо", Color(1.0, 0.48, 0.28))
				_:
					sprite.texture = TEX_NOTES
			if quest_item_id != "evac_bus_key" and quest_item_id != "bus_fuel":
				sprite.scale = Vector2(0.9, 0.9)

func _make_fuel_can_icon() -> ImageTexture:
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for y: int in range(24):
		for x: int in range(24):
			if x >= 5 and x <= 18 and y >= 6 and y <= 21:
				var border: bool = (x == 5 or x == 18 or y == 6 or y == 21)
				var is_cross: bool = (abs(x - 11) + abs(y - 14) <= 4) and (abs(x - 11) == abs(y - 14) or x == 11 or y == 14)
				if border:
					img.set_pixel(x, y, Color(0.28, 0.05, 0.04))
				elif is_cross:
					img.set_pixel(x, y, Color(0.65, 0.14, 0.09))
				else:
					img.set_pixel(x, y, Color(0.92, 0.24, 0.16))
			elif x >= 11 and x <= 16 and y >= 3 and y <= 5:
				img.set_pixel(x, y, Color(0.75, 0.18, 0.12))
			elif x >= 6 and x <= 9 and y >= 3 and y <= 5:
				img.set_pixel(x, y, Color(0.95, 0.72, 0.22))
	return ImageTexture.create_from_image(img)

func _make_box_icon(fill_col: Color, border_col: Color) -> ImageTexture:
	var img := Image.create(24, 18, false, Image.FORMAT_RGBA8)
	for y: int in range(18):
		for x: int in range(24):
			var is_border: bool = (x <= 1 or x >= 22 or y <= 1 or y >= 16)
			img.set_pixel(x, y, border_col if is_border else fill_col)
	return ImageTexture.create_from_image(img)

func _make_gun_icon(is_shotgun: bool) -> ImageTexture:
	var w: int = 34 if is_shotgun else 24
	var h: int = 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var metal := Color(0.24, 0.27, 0.34, 1.0)
	var grip := Color(0.42, 0.24, 0.14, 1.0)
	for y: int in range(3, 8):
		for x: int in range(2, w - 2):
			img.set_pixel(x, y, metal)
	for y: int in range(7, 14):
		for x: int in range(3, 9):
			img.set_pixel(x, y, grip)
	return ImageTexture.create_from_image(img)

func _physics_process(delta: float) -> void:
	if _collected:
		return
	_bob_time += delta * 4.5
	if sprite:
		sprite.position.y = _base_y + sin(_bob_time) * 3.5

	var active_magnet: float = 180.0 if pickup_type == PickupType.BOSS_KEY else magnet_radius
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player and global_position.distance_to(player.global_position) <= active_magnet:
		var dir: Vector2 = global_position.direction_to(player.global_position)
		global_position += dir * magnet_speed * delta

func _on_body_entered(body: Node) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true

	var gs: Node = get_node_or_null("/root/GameState")
	var audio: Node = get_node_or_null("/root/AudioManager")
	if _is_scene_placed and not loot_id.is_empty() and gs and gs.has_method("register_looted"):
		gs.register_looted(loot_id)

	match pickup_type:
		PickupType.CURRENCY:
			if gs:
				gs.add_currency(amount)
				if gs.has_method("spawn_floating_text"):
					gs.spawn_floating_text(global_position, "+%d ₽" % amount, Color(1.0, 0.88, 0.28))
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("coin_buy", 0.08)
		PickupType.MEDKIT:
			if gs:
				gs.add_medkit(amount)
				if gs.has_method("spawn_floating_text"):
					gs.spawn_floating_text(global_position, "Аптечка +%d" % amount, Color(0.4, 1.0, 0.5))
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("heal", 0.05)
		PickupType.BANDAGE:
			if gs:
				gs.add_bandage(amount)
				if gs.has_method("spawn_floating_text"):
					gs.spawn_floating_text(global_position, "Бинт +%d" % amount, Color(0.8, 0.95, 1.0))
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("heal", 0.05)
		PickupType.BOSS_KEY:
			if gs:
				gs.has_boss_key = true
				gs.stats_changed.emit()
				if gs.has_method("spawn_floating_text"):
					gs.spawn_floating_text(global_position, "Ключ выхода получен!", Color(1.0, 0.85, 0.25))
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("coin_buy", 0.02)
			var victory: Node = get_node_or_null("/root/VictoryScreen")
			if victory and victory.has_method("show_victory_screen"):
				victory.show_victory_screen()
		PickupType.AMMO_PISTOL:
			if gs and gs.has_method("add_ammo"):
				gs.add_ammo("9mm", amount)
				if gs.has_method("spawn_floating_text"):
					gs.spawn_floating_text(global_position, "Патроны 9мм +%d" % amount, Color(1.0, 0.88, 0.42))
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("gun_reload", 0.05)
		PickupType.AMMO_SHOTGUN:
			if gs and gs.has_method("add_ammo"):
				gs.add_ammo("12gauge", amount)
				if gs.has_method("spawn_floating_text"):
					gs.spawn_floating_text(global_position, "Картечь +%d" % amount, Color(1.0, 0.56, 0.25))
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("gun_reload", 0.05)
		PickupType.ANTIDOTE:
			if gs and gs.has_method("add_antidote"):
				gs.add_antidote(amount)
				if gs.has_method("spawn_floating_text"):
					gs.spawn_floating_text(global_position, "Антидот +%d [T]" % amount, Color(0.42, 1.0, 0.56))
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("antidote_use", 0.04)
		PickupType.FLARE:
			var f_add: int = maxi(1, amount)
			if gs and gs.has_method("add_flare"):
				gs.add_flare(f_add)
				if gs.has_method("spawn_floating_text"):
					gs.spawn_floating_text(global_position, "Сигнальная шашка +%d [X]" % f_add, Color(1.0, 0.55, 0.28))
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("flare_throw", 0.06)
		PickupType.WEAPON:
			if gs and gs.has_method("unlock_weapon") and not weapon_id.is_empty():
				gs.unlock_weapon(weapon_id)
				var w_name: String = str(gs.get_weapon_data(weapon_id).get("name", weapon_id))
				if gs.has_method("spawn_floating_text"):
					gs.spawn_floating_text(global_position, "Оружие получено: %s!" % w_name, Color(0.55, 0.95, 1.0))
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("coin_buy", 0.03)
		PickupType.QUEST_ITEM:
			if gs and gs.has_method("add_quest_item"):
				gs.add_quest_item(quest_item_id)
				var title: String = "Предмет найден!"
				match quest_item_id:
					"lena_notes":
						title = "Конспект по матану!"
					"guard_badge":
						title = "Пропуск вахтёра!"
					"usb_tickets":
						title = "Флешка с билетами!"
					"evac_bus_key":
						title = "Ключ от эвакуационного автобуса!"
					"bus_fuel":
						title = "Канистра топлива для автобуса!"
				if gs.has_method("spawn_floating_text"):
					gs.spawn_floating_text(global_position, title, Color(0.55, 0.95, 1.0))
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("coin_buy", 0.03)

	queue_free()
