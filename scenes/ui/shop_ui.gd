extends CanvasLayer

var _root_panel: PanelContainer
var _npc_name_label: Label
var _dialogue_label: Label
var _balance_label: Label
var _status_label: Label
var _items_box: VBoxContainer
var _close_btn: Button

var _current_npc: String = ""
var _current_items: Array[Dictionary] = []
var _can_close: bool = false
var _open_epoch: int = 0

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	hide()

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.58)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_root_panel = PanelContainer.new()
	_root_panel.custom_minimum_size = Vector2(620, 440)
	_root_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.1, 0.14, 0.96)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.82, 0.65, 0.25, 0.95)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	_root_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_root_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	_root_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)

	_npc_name_label = Label.new()
	_npc_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_npc_name_label.add_theme_font_size_override("font_size", 24)
	_npc_name_label.add_theme_color_override("font_color", Color(1.0, 0.87, 0.35))
	header.add_child(_npc_name_label)

	_balance_label = Label.new()
	_balance_label.add_theme_font_size_override("font_size", 18)
	_balance_label.add_theme_color_override("font_color", Color(0.65, 1.0, 0.7))
	header.add_child(_balance_label)

	_dialogue_label = Label.new()
	_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_label.add_theme_font_size_override("font_size", 16)
	_dialogue_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
	vbox.add_child(_dialogue_label)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_items_box = VBoxContainer.new()
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_items_box)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 15)
	_status_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	vbox.add_child(_status_label)

	_close_btn = Button.new()
	_close_btn.text = "Закрыть (Esc)"
	_close_btn.custom_minimum_size = Vector2(0, 40)
	_close_btn.pressed.connect(close_shop)
	vbox.add_child(_close_btn)

func open_shop(npc_name: String, greeting: String, items: Array[Dictionary]) -> void:
	_open_epoch += 1
	var epoch: int = _open_epoch
	_current_npc = npc_name
	_current_items = items
	_npc_name_label.text = npc_name
	_dialogue_label.text = greeting
	_status_label.text = "Выберите нужный товар или лечение"
	_refresh_shop_ui()
	show()
	get_tree().paused = true

	_can_close = false
	await get_tree().create_timer(0.2, true, false, true).timeout
	if is_inside_tree() and epoch == _open_epoch:
		_can_close = true

func close_shop() -> void:
	if not visible:
		return
	_open_epoch += 1
	_can_close = false
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("block_player_attack"):
		gs.block_player_attack(0.26)
	hide()
	get_tree().paused = false

func _on_backdrop_gui_input(event: InputEvent) -> void:
	if not visible or not _can_close:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		close_shop()
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _can_close:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		close_shop()
		get_viewport().set_input_as_handled()

func _refresh_shop_ui() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var money: int = gs.currency if gs else 0
	var hp: int = gs.current_health if gs else 100
	var max_hp: int = gs.max_health if gs else 100
	_balance_label.text = "HP: %d/%d  |  %d ₽" % [hp, max_hp, money]

	for child: Node in _items_box.get_children():
		child.queue_free()

	for idx: int in range(_current_items.size()):
		var item: Dictionary = _current_items[idx]
		var row_panel := PanelContainer.new()
		var row_style := StyleBoxFlat.new()
		row_style.bg_color = Color(0.14, 0.16, 0.22, 0.95)
		row_style.corner_radius_top_left = 6
		row_style.corner_radius_top_right = 6
		row_style.corner_radius_bottom_left = 6
		row_style.corner_radius_bottom_right = 6
		row_panel.add_theme_stylebox_override("panel", row_style)
		_items_box.add_child(row_panel)

		var row_margin := MarginContainer.new()
		row_margin.add_theme_constant_override("margin_left", 10)
		row_margin.add_theme_constant_override("margin_right", 10)
		row_margin.add_theme_constant_override("margin_top", 8)
		row_margin.add_theme_constant_override("margin_bottom", 8)
		row_panel.add_child(row_margin)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		row_margin.add_child(hbox)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info_vbox)

		var title := Label.new()
		title.text = str(item.get("name", "Товар"))
		title.add_theme_font_size_override("font_size", 17)
		title.add_theme_color_override("font_color", Color.WHITE)
		info_vbox.add_child(title)

		var desc := Label.new()
		desc.text = str(item.get("desc", ""))
		desc.add_theme_font_size_override("font_size", 13)
		desc.add_theme_color_override("font_color", Color(0.76, 0.8, 0.88))
		info_vbox.add_child(desc)

		var price: int = int(item.get("price", 0))
		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(125, 40)
		buy_btn.text = "%d ₽" % price
		buy_btn.disabled = (money < price)
		buy_btn.pressed.connect(_on_buy_item.bind(idx))
		hbox.add_child(buy_btn)

func _on_buy_item(idx: int) -> void:
	if idx < 0 or idx >= _current_items.size():
		return
	var item: Dictionary = _current_items[idx]
	var price: int = int(item.get("price", 0))
	var item_type: String = str(item.get("type", ""))
	var gs: Node = get_node_or_null("/root/GameState")
	var player: Node = get_tree().get_first_node_in_group("player")

	if not gs:
		return

	if item_type in ["medkit_use", "full_heal", "food_heal"] and player and "current_health" in player and "max_health" in player:
		if int(player.current_health) >= int(player.max_health):
			_status_label.text = "Здоровье уже на максимуме!"
			return

	if not gs.spend_currency(price):
		_status_label.text = "Недостаточно талонов (%d ₽)!" % price
		return

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("coin_buy", 0.04)

	match item_type:
		"medkit_inv":
			gs.add_medkit(1)
			_status_label.text = "Аптечка добавлена в быстрый слот [Q/H]!"
		"bandage_inv":
			gs.add_bandage(1)
			_status_label.text = "Бинты добавлены в быстрый слот [B / R]!"
		"antidote_inv":
			if gs.has_method("add_antidote"):
				gs.add_antidote(1)
			_status_label.text = "Антидот добавлен в быстрый слот [T]!"
		"flare_inv":
			if gs.has_method("add_flare"):
				gs.add_flare(1)
			_status_label.text = "Сигнальная шашка добавлена в слот [X]!"
		"cure_infection":
			if gs.has_method("cure_infection"):
				gs.cure_infection()
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("antidote_use", 0.03)
			_status_label.text = "Заражение полностью остановлено!"
		"ammo_pistol":
			if gs.has_method("add_ammo"):
				gs.add_ammo("9mm", int(item.get("amount", 10)))
			_status_label.text = "Куплено патронов 9мм: +%d шт." % int(item.get("amount", 10))
		"medkit_use":
			var heal_amt: int = int(item.get("heal", 50))
			if player and player.has_method("heal"):
				player.heal(heal_amt, "Аптечка")
			_status_label.text = "Вы использовали аптечку (+%d HP)!" % heal_amt
		"full_heal":
			if player and player.has_method("heal"):
				player.heal(int(player.max_health), "Полное лечение")
			_status_label.text = "Врач полностью восстановил ваше здоровье!"
		"food_heal":
			var food_hp: int = int(item.get("heal", 25))
			if player and player.has_method("heal"):
				player.heal(food_hp, str(item.get("name", "Еда")))
			_status_label.text = "Вкусно! Восстановлено +%d HP." % food_hp
		"food_boost":
			var boost_hp: int = int(item.get("heal", 20))
			var mult: float = float(item.get("speed_mult", 1.35))
			var dur: float = float(item.get("duration", 15.0))
			if player and player.has_method("heal"):
				player.heal(boost_hp, str(item.get("name", "Бонус")))
			gs.apply_speed_boost(mult, dur)
			_status_label.text = "Заряд бодрости! +%d HP и ускорение на %.0f с." % [boost_hp, dur]

	_refresh_shop_ui()
