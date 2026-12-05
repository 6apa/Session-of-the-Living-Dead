extends CanvasLayer

@export var slide_duration: float = 0.26
@export var offscreen_offset_y: float = 650.0
@export var main_menu_scene_path: String = "res://scenes/ui/main_menu.tscn"
@export var hover_color: Color = Color(0.75, 0.90, 1.0, 1.0)
@export var slots_menu_scene: PackedScene

@onready var dimmer: Control = get_node_or_null("Dimmer") as Control
@onready var phone_root: Control = get_node_or_null("PhoneRoot")
@onready var icons_grid: GridContainer = get_node_or_null("PhoneRoot/GridContainer")

@onready var quest_button: BaseButton = get_node_or_null("PhoneRoot/GridContainer/Quest")
@onready var email_button: BaseButton = get_node_or_null("PhoneRoot/GridContainer/Email")
@onready var backpack_button: BaseButton = get_node_or_null("PhoneRoot/GridContainer/Backpack")
@onready var map_button: BaseButton = get_node_or_null("PhoneRoot/GridContainer/Map")
@onready var character_button: BaseButton = get_node_or_null("PhoneRoot/GridContainer/Main_Character")
@onready var internet_button: BaseButton = get_node_or_null("PhoneRoot/GridContainer/Internet")
@onready var settings_button: BaseButton = get_node_or_null("PhoneRoot/GridContainer/Settings")
@onready var load_button: BaseButton = get_node_or_null("PhoneRoot/GridContainer/Load")
@onready var exit_button: BaseButton = get_node_or_null("PhoneRoot/GridContainer/Exit")

var _slots_menu: Node = null
var _is_open: bool = false
var _open_pos: Vector2 = Vector2.ZERO
var _closed_pos: Vector2 = Vector2.ZERO
var _phone_scale: float = 1.0
var _tween: Tween

var _screen_bg: Panel
var _home_vbox: VBoxContainer
var _status_lbl: Label
var _home_hint_lbl: Label

var _app_panel: PanelContainer
var _app_title: Label
var _app_scroll: ScrollContainer
var _app_content: VBoxContainer
var _game_state: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40

	_build_beautified_screen()
	_build_app_overlay()
	_connect_buttons()
	_setup_hover_effects()
	_ensure_slots_menu.call_deferred()

	_game_state = get_node_or_null("/root/GameState")
	if is_instance_valid(_game_state) and _game_state.has_signal("stats_changed") and not _game_state.stats_changed.is_connected(_refresh_home_bar):
		_game_state.stats_changed.connect(_refresh_home_bar)
	_refresh_home_bar()

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var vp: Viewport = get_viewport()
	if vp and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
	if is_instance_valid(phone_root):
		_layout_phone()
		_is_open = false
		phone_root.position = _closed_pos
		phone_root.visible = false

	if is_instance_valid(dimmer):
		dimmer.modulate.a = 0.0
		dimmer.visible = false
		dimmer.gui_input.connect(_on_dimmer_gui_input)

func _exit_tree() -> void:
	if is_instance_valid(_game_state) and _game_state.has_signal("stats_changed") and _game_state.stats_changed.is_connected(_refresh_home_bar):
		_game_state.stats_changed.disconnect(_refresh_home_bar)

func _get_game_state() -> Node:
	if is_instance_valid(_game_state):
		return _game_state
	if not is_inside_tree():
		return null
	_game_state = get_node_or_null("/root/GameState")
	return _game_state

func _layout_phone() -> void:
	if not is_instance_valid(phone_root) or not is_inside_tree():
		return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var target_h: float = clampf(vp_size.y * 0.60, 410.0, 500.0)
	var target_w: float = roundf(target_h * 0.58)
	var target_size := Vector2(target_w, target_h)
	phone_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	phone_root.size = target_size
	phone_root.custom_minimum_size = target_size
	phone_root.pivot_offset = target_size * 0.5
	_phone_scale = 1.0
	phone_root.scale = Vector2.ONE
	_open_pos = ((vp_size - target_size) * 0.5).floor()
	_closed_pos = _open_pos + Vector2(0.0, maxf(offscreen_offset_y, vp_size.y * 0.85))

func _on_viewport_resized() -> void:
	_layout_phone()
	if is_instance_valid(phone_root):
		phone_root.position = _open_pos if _is_open else _closed_pos

func _build_beautified_screen() -> void:
	if not phone_root:
		return

	# Скрываем растянутый низкоразрешённый спрайт корпуса и рисуем чёткий векторный корпус
	var old_body: Control = phone_root.get_node_or_null("PhoneBody") as Control
	if old_body:
		old_body.visible = false

	var chassis := Panel.new()
	chassis.name = "PhoneChassis"
	chassis.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chassis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ch_style := StyleBoxFlat.new()
	ch_style.bg_color = Color(0.06, 0.07, 0.10, 1.0)
	ch_style.border_width_left = 2
	ch_style.border_width_top = 2
	ch_style.border_width_right = 2
	ch_style.border_width_bottom = 2
	ch_style.border_color = Color(0.32, 0.38, 0.48, 0.95)
	ch_style.corner_radius_top_left = 18
	ch_style.corner_radius_top_right = 18
	ch_style.corner_radius_bottom_left = 18
	ch_style.corner_radius_bottom_right = 18
	ch_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	ch_style.shadow_size = 12
	ch_style.shadow_offset = Vector2(0, 6)
	chassis.add_theme_stylebox_override("panel", ch_style)
	phone_root.add_child(chassis)
	phone_root.move_child(chassis, 0)

	var top_notch := HBoxContainer.new()
	top_notch.name = "TopNotch"
	top_notch.anchor_left = 0.5
	top_notch.anchor_right = 0.5
	top_notch.anchor_top = 0.0
	top_notch.anchor_bottom = 0.0
	top_notch.offset_left = -22.0
	top_notch.offset_right = 22.0
	top_notch.offset_top = 8.0
	top_notch.offset_bottom = 16.0
	top_notch.alignment = BoxContainer.ALIGNMENT_CENTER
	top_notch.add_theme_constant_override("separation", 6)
	top_notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chassis.add_child(top_notch)

	var cam_dot := ColorRect.new()
	cam_dot.custom_minimum_size = Vector2(5, 5)
	cam_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cam_dot.color = Color(0.18, 0.28, 0.42, 1.0)
	cam_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_notch.add_child(cam_dot)

	var speaker_pill := Panel.new()
	speaker_pill.custom_minimum_size = Vector2(28, 4)
	speaker_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speaker_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp_style := StyleBoxFlat.new()
	sp_style.bg_color = Color(0.18, 0.20, 0.26, 1.0)
	sp_style.corner_radius_top_left = 2
	sp_style.corner_radius_top_right = 2
	sp_style.corner_radius_bottom_left = 2
	sp_style.corner_radius_bottom_right = 2
	speaker_pill.add_theme_stylebox_override("panel", sp_style)
	top_notch.add_child(speaker_pill)

	var home_bar := Panel.new()
	home_bar.name = "HomeIndicator"
	home_bar.anchor_left = 0.5
	home_bar.anchor_right = 0.5
	home_bar.anchor_top = 1.0
	home_bar.anchor_bottom = 1.0
	home_bar.offset_left = -24.0
	home_bar.offset_right = 24.0
	home_bar.offset_top = -10.0
	home_bar.offset_bottom = -7.0
	home_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb_style := StyleBoxFlat.new()
	hb_style.bg_color = Color(0.42, 0.48, 0.58, 0.7)
	hb_style.corner_radius_top_left = 2
	hb_style.corner_radius_top_right = 2
	hb_style.corner_radius_bottom_left = 2
	hb_style.corner_radius_bottom_right = 2
	home_bar.add_theme_stylebox_override("panel", hb_style)
	chassis.add_child(home_bar)

	# Чёткий экран внутри векторной рамки корпуса
	_screen_bg = Panel.new()
	_screen_bg.name = "ScreenWallpaper"
	_screen_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_bg.offset_left = 8.0
	_screen_bg.offset_top = 24.0
	_screen_bg.offset_right = -8.0
	_screen_bg.offset_bottom = -18.0
	_screen_bg.clip_contents = true
	_screen_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.07, 0.10, 0.16, 1.0)
	bg_style.border_width_left = 1
	bg_style.border_width_top = 1
	bg_style.border_width_right = 1
	bg_style.border_width_bottom = 1
	bg_style.border_color = Color(0.28, 0.48, 0.72, 0.85)
	bg_style.corner_radius_top_left = 10
	bg_style.corner_radius_top_right = 10
	bg_style.corner_radius_bottom_left = 10
	bg_style.corner_radius_bottom_right = 10
	_screen_bg.add_theme_stylebox_override("panel", bg_style)
	phone_root.add_child(_screen_bg)
	phone_root.move_child(_screen_bg, 1)

	var home_margin := MarginContainer.new()
	home_margin.name = "HomeMargin"
	home_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_margin.add_theme_constant_override("margin_left", 8)
	home_margin.add_theme_constant_override("margin_right", 8)
	home_margin.add_theme_constant_override("margin_top", 7)
	home_margin.add_theme_constant_override("margin_bottom", 7)
	home_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	_screen_bg.add_child(home_margin)

	_home_vbox = VBoxContainer.new()
	_home_vbox.name = "HomeVBox"
	_home_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_home_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_home_vbox.add_theme_constant_override("separation", 6)
	_home_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	home_margin.add_child(_home_vbox)

	# Верхний статус-бар во всю ширину экрана телефона
	var status_bar := HBoxContainer.new()
	status_bar.name = "StatusBar"
	status_bar.custom_minimum_size = Vector2(0, 22)
	status_bar.add_theme_constant_override("separation", 4)
	status_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	_home_vbox.add_child(status_bar)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_lbl.clip_text = true
	_status_lbl.text = "Ур.1 | 0/60 XP"
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	status_bar.add_child(_status_lbl)

	var status_icons: GridContainer = phone_root.get_node_or_null("GridContainer2") as GridContainer
	if status_icons:
		status_icons.reparent(status_bar)
		status_icons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		status_icons.add_theme_constant_override("h_separation", 4)
		for ch: Node in status_icons.get_children():
			if ch is Control:
				(ch as Control).custom_minimum_size = Vector2(16, 16)
				(ch as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var top_sep := HSeparator.new()
	_home_vbox.add_child(top_sep)

	# Центрированная 3x3 сетка иконок приложений с чёткими подписями
	var icons_center := CenterContainer.new()
	icons_center.name = "IconsCenter"
	icons_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icons_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	icons_center.mouse_filter = Control.MOUSE_FILTER_PASS
	_home_vbox.add_child(icons_center)

	if icons_grid:
		icons_grid.reparent(icons_center)
		icons_grid.columns = 3
		icons_grid.add_theme_constant_override("h_separation", 12)
		icons_grid.add_theme_constant_override("v_separation", 10)
		var icon_entries: Array = [
			[quest_button, "Задачи"],
			[email_button, "Почта"],
			[backpack_button, "Рюкзак"],
			[map_button, "Карта"],
			[character_button, "Навыки"],
			[internet_button, "Справка"],
			[settings_button, "Опции"],
			[load_button, "Загруз."],
			[exit_button, "Выход"]
		]
		for entry: Array in icon_entries:
			var btn: BaseButton = entry[0] as BaseButton
			var cap: String = str(entry[1])
			if btn == null:
				continue
			if btn.get_parent() == icons_grid:
				icons_grid.remove_child(btn)
			btn.custom_minimum_size = Vector2(44, 44)
			btn.pivot_offset = Vector2(22, 22)
			btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

			var cell := VBoxContainer.new()
			cell.add_theme_constant_override("separation", 2)
			cell.alignment = BoxContainer.ALIGNMENT_CENTER
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
			cell.add_child(btn)

			var lbl := Label.new()
			lbl.text = cap
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", 10)
			lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(lbl)

			icons_grid.add_child(cell)

	_home_hint_lbl = Label.new()
	_home_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_home_hint_lbl.text = "Навыки — прокачка | Esc — закрыть"
	_home_hint_lbl.add_theme_font_size_override("font_size", 10)
	_home_hint_lbl.add_theme_color_override("font_color", Color(0.62, 0.70, 0.82))
	_home_vbox.add_child(_home_hint_lbl)

func _build_app_overlay() -> void:
	if not phone_root or not _screen_bg:
		return
	_app_panel = PanelContainer.new()
	_app_panel.name = "AppOverlay"
	_app_panel.visible = false
	_app_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_app_panel.clip_contents = true
	_app_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.14, 0.99)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.32, 0.62, 0.92, 0.9)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	_app_panel.add_theme_stylebox_override("panel", style)
	_screen_bg.add_child(_app_panel)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 10)
	_app_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 6)
	vbox.add_child(top_bar)

	var back_btn := Button.new()
	back_btn.text = "← Назад"
	back_btn.custom_minimum_size = Vector2(72, 28)
	back_btn.add_theme_font_size_override("font_size", 12)
	back_btn.pressed.connect(_close_app_overlay)
	top_bar.add_child(back_btn)

	_app_title = Label.new()
	_app_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_app_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_app_title.clip_text = true
	_app_title.add_theme_font_size_override("font_size", 14)
	_app_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	top_bar.add_child(_app_title)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	_app_scroll = ScrollContainer.new()
	_app_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_app_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_app_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_app_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_app_scroll.follow_focus = true
	_app_scroll.scroll_deadzone = 4
	vbox.add_child(_app_scroll)

	_app_content = VBoxContainer.new()
	_app_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_app_content.add_theme_constant_override("separation", 7)
	_app_content.mouse_filter = Control.MOUSE_FILTER_PASS
	_app_scroll.add_child(_app_content)

	var scroll_row := HBoxContainer.new()
	scroll_row.name = "ScrollControls"
	scroll_row.add_theme_constant_override("separation", 6)
	vbox.add_child(scroll_row)

	var up_scroll_btn := Button.new()
	up_scroll_btn.text = "▲ Вверх"
	up_scroll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up_scroll_btn.custom_minimum_size = Vector2(0, 24)
	up_scroll_btn.add_theme_font_size_override("font_size", 11)
	up_scroll_btn.pressed.connect(func() -> void:
		if is_instance_valid(_app_scroll):
			_app_scroll.scroll_vertical = maxi(0, _app_scroll.scroll_vertical - 96)
	)
	scroll_row.add_child(up_scroll_btn)

	var down_scroll_btn := Button.new()
	down_scroll_btn.text = "▼ Вниз"
	down_scroll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	down_scroll_btn.custom_minimum_size = Vector2(0, 24)
	down_scroll_btn.add_theme_font_size_override("font_size", 11)
	down_scroll_btn.pressed.connect(func() -> void:
		if is_instance_valid(_app_scroll):
			_app_scroll.scroll_vertical += 96
	)
	scroll_row.add_child(down_scroll_btn)

func _refresh_home_bar() -> void:
	if not is_instance_valid(self) or is_queued_for_deletion() or not is_inside_tree():
		return
	var gs: Node = _get_game_state()
	if not is_instance_valid(gs):
		return
	if is_instance_valid(_status_lbl):
		var sp_suffix: String = "  | Очк: %d" % gs.skill_points if gs.skill_points > 0 else ""
		_status_lbl.text = "Ур.%d | %d/%d XP%s" % [gs.level, gs.xp, gs.xp_to_next, sp_suffix]
	if is_instance_valid(character_button):
		character_button.modulate = Color(0.65, 1.0, 0.78, 1.0) if gs.skill_points > 0 else Color.WHITE

func _ensure_slots_menu() -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if _slots_menu and is_instance_valid(_slots_menu):
		return

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var scene_root: Node = tree.current_scene
	if is_instance_valid(scene_root):
		_slots_menu = scene_root.get_node_or_null("SaveSlotsMenus")
		if _slots_menu == null:
			_slots_menu = scene_root.get_node_or_null("SaveSlotsMenu")
	var root: Node = tree.root
	if not is_instance_valid(root):
		return
	if _slots_menu == null:
		_slots_menu = root.get_node_or_null("SaveSlotsMenus")
	if _slots_menu == null:
		_slots_menu = root.get_node_or_null("SaveSlotsMenu")

	if _slots_menu == null:
		var packed: PackedScene = slots_menu_scene
		if packed == null and ResourceLoader.exists("res://scenes/ui/save_slots_menu.tscn"):
			packed = load("res://scenes/ui/save_slots_menu.tscn") as PackedScene
		if packed:
			_slots_menu = packed.instantiate()
			_slots_menu.name = "SaveSlotsMenus"
			root.add_child.call_deferred(_slots_menu)

	if _slots_menu and "pause_while_open" in _slots_menu:
		_slots_menu.pause_while_open = false

func _connect_buttons() -> void:
	var mappings: Array = [
		[quest_button, _on_quest_pressed, "Задания"],
		[email_button, _on_email_pressed, "Почта"],
		[backpack_button, _on_backpack_pressed, "Рюкзак и Оружие"],
		[map_button, _on_map_pressed, "Карта корпуса"],
		[character_button, _on_character_pressed, "Прокачка"],
		[internet_button, _on_internet_pressed, "Справка"],
		[settings_button, _on_settings_pressed, "Настройки"],
		[load_button, _on_load_pressed, "Загрузка"],
		[exit_button, _on_exit_pressed, "В главное меню"]
	]
	for entry: Array in mappings:
		var btn: BaseButton = entry[0] as BaseButton
		var cb: Callable = entry[1] as Callable
		var tip: String = str(entry[2])
		if btn:
			btn.mouse_filter = Control.MOUSE_FILTER_STOP
			btn.focus_mode = Control.FOCUS_ALL
			btn.tooltip_text = tip
			if not btn.pressed.is_connected(cb):
				btn.pressed.connect(cb)

func _setup_hover_effects() -> void:
	if icons_grid:
		icons_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	var btns: Array[BaseButton] = [
		quest_button, email_button, backpack_button,
		map_button, character_button, internet_button,
		settings_button, load_button, exit_button
	]
	for btn: BaseButton in btns:
		if is_instance_valid(btn):
			if not btn.mouse_entered.is_connected(_on_button_hover_enter):
				btn.mouse_entered.connect(_on_button_hover_enter.bind(btn))
			if not btn.mouse_exited.is_connected(_on_button_hover_exit):
				btn.mouse_exited.connect(_on_button_hover_exit.bind(btn))

func _on_button_hover_enter(btn: BaseButton) -> void:
	btn.modulate = hover_color
	var tw: Tween = btn.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(btn, "scale", Vector2(1.08, 1.08), 0.1)

func _on_button_hover_exit(btn: BaseButton) -> void:
	btn.modulate = Color.WHITE
	var tw: Tween = btn.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(btn, "scale", Vector2.ONE, 0.1)

func _on_dimmer_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_phone()

func _unhandled_input(event: InputEvent) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_slots_menu) and _slots_menu.visible:
		return
	var settings: Node = get_node_or_null("/root/SettingsMenu")
	if is_instance_valid(settings) and settings.visible:
		return
	var shop: Node = get_node_or_null("/root/ShopUI")
	if is_instance_valid(shop) and shop.visible:
		return
	var dlg: Node = get_node_or_null("/root/DialogueUI")
	if is_instance_valid(dlg) and dlg.visible:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		if _app_panel and _app_panel.visible:
			_close_app_overlay()
		else:
			toggle_phone()
		get_viewport().set_input_as_handled()
		return
	if _is_open and _app_panel and _app_panel.visible and is_instance_valid(_app_scroll) and event is InputEventKey and (event as InputEventKey).pressed:
		var kev := event as InputEventKey
		if kev.keycode in [KEY_DOWN, KEY_S, KEY_PAGEDOWN]:
			_app_scroll.scroll_vertical += 72 if kev.keycode != KEY_PAGEDOWN else 180
			get_viewport().set_input_as_handled()
		elif kev.keycode in [KEY_UP, KEY_W, KEY_PAGEUP]:
			var step_up: int = 72 if kev.keycode != KEY_PAGEUP else 180
			_app_scroll.scroll_vertical = maxi(0, _app_scroll.scroll_vertical - step_up)
			get_viewport().set_input_as_handled()

func toggle_phone() -> void:
	if _is_open:
		close_phone()
	else:
		open_phone()

func open_phone() -> void:
	if _is_open or not is_instance_valid(phone_root) or not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	_is_open = true
	_close_app_overlay()
	_refresh_home_bar()
	tree.paused = true

	_layout_phone()
	phone_root.visible = true
	phone_root.position = _closed_pos
	if dimmer:
		dimmer.visible = true

	if _tween and _tween.is_valid():
		_tween.kill()

	_tween = create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(phone_root, "position", _open_pos, slide_duration)\
		.set_trans(Tween.TRANS_CUBIC)\
		.set_ease(Tween.EASE_OUT)
	if dimmer:
		_tween.tween_property(dimmer, "modulate:a", 0.55, slide_duration)\
			.set_trans(Tween.TRANS_LINEAR)

func close_phone() -> void:
	if not _is_open or not is_instance_valid(phone_root) or not is_inside_tree():
		return
	_is_open = false
	_close_app_overlay()

	var tree: SceneTree = get_tree()
	var gs: Node = _get_game_state()
	if is_instance_valid(gs):
		if gs.has_method("block_player_attack"):
			gs.block_player_attack(0.24)
		var player: Node = tree.get_first_node_in_group("player") if tree != null else null
		if is_instance_valid(player):
			if player.has_method("sync_stats_from_game_state"):
				player.sync_stats_from_game_state()
			if player.has_method("update_ui_health"):
				player.update_ui_health()
		if gs.has_signal("stats_changed"):
			gs.stats_changed.emit()

	if _tween and _tween.is_valid():
		_tween.kill()

	_tween = create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(phone_root, "position", _closed_pos, slide_duration * 0.8)\
		.set_trans(Tween.TRANS_CUBIC)\
		.set_ease(Tween.EASE_IN)
	if is_instance_valid(dimmer):
		_tween.tween_property(dimmer, "modulate:a", 0.0, slide_duration * 0.8)\
			.set_trans(Tween.TRANS_LINEAR)

	_tween.finished.connect(func() -> void:
		if not is_instance_valid(self) or not is_inside_tree():
			return
		if not _is_open:
			if is_instance_valid(phone_root):
				phone_root.visible = false
			if is_instance_valid(dimmer):
				dimmer.visible = false
			var done_tree: SceneTree = get_tree()
			if done_tree != null:
				done_tree.paused = false
	, CONNECT_ONE_SHOT)

func _open_app(title_txt: String) -> void:
	if not _app_panel:
		return
	_app_title.text = title_txt
	for c: Node in _app_content.get_children():
		_app_content.remove_child(c)
		c.queue_free()
	if is_instance_valid(_app_scroll):
		_app_scroll.scroll_vertical = 0
	if is_instance_valid(_home_vbox):
		_home_vbox.visible = false
	_app_panel.visible = true

func _close_app_overlay() -> void:
	if _app_panel:
		_app_panel.visible = false
	if is_instance_valid(_home_vbox):
		_home_vbox.visible = true
	_refresh_home_bar()

func _add_rich_block(bbcode_txt: String) -> void:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.add_theme_font_size_override("normal_font_size", 12)
	rtl.text = bbcode_txt
	_app_content.add_child(rtl)

func _add_card(title_str: String, body_str: String, border_col: Color = Color(0.28, 0.36, 0.5)) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.12, 0.15, 0.22, 0.95)
	st.border_width_left = 2
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = border_col
	st.corner_radius_top_left = 6
	st.corner_radius_top_right = 6
	st.corner_radius_bottom_left = 6
	st.corner_radius_bottom_right = 6
	card.add_theme_stylebox_override("panel", st)
	_app_content.add_child(card)

	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_theme_constant_override("margin_left", 7)
	m.add_theme_constant_override("margin_right", 7)
	m.add_theme_constant_override("margin_top", 5)
	m.add_theme_constant_override("margin_bottom", 5)
	card.add_child(m)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_theme_constant_override("separation", 3)
	m.add_child(vb)

	var lbl_t := Label.new()
	lbl_t.text = title_str
	lbl_t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_t.add_theme_font_size_override("font_size", 13)
	lbl_t.add_theme_color_override("font_color", Color(1.0, 0.9, 0.52))
	vb.add_child(lbl_t)

	var lbl_b := Label.new()
	lbl_b.text = body_str
	lbl_b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_b.add_theme_font_size_override("font_size", 11)
	lbl_b.add_theme_color_override("font_color", Color(0.84, 0.88, 0.95))
	vb.add_child(lbl_b)
	return card

func _on_quest_pressed() -> void:
	_open_app("ЗАДАНИЯ")
	var gs: Node = _get_game_state()
	if not is_instance_valid(gs):
		return

	var lore_cnt: int = (1 if gs.is_lore_inspected("corridor_notice_board") else 0) + (1 if gs.is_lore_inspected("corridor_evacuation_plan") else 0)
	var anton_s1: String = "Этап 1/2: Отнести Мед-отчёт Врачу в Медпункте."
	var anton_s2: String = "Этап 2/2: Вернуть заверенный пропуск Антону в Общежитие."
	var guard1_s1: String = "Этап 1/2: Убить 3 зомби в коридоре (%d/3)." % mini(3, gs.corridor_zombies_killed)
	var guard1_s2: String = "Этап 2/2: Верхняя стена коридора (%d/2) — Доска до Ауд. 201 (%s) и План у Столовой (%s)." % [
		lore_cnt,
		"✓" if gs.is_lore_inspected("corridor_notice_board") else "нет",
		"✓" if gs.is_lore_inspected("corridor_evacuation_plan") else "нет"
	]
	var guard2_s1: String = "Ауд. 201: зомби %d/3, пропуск: %s." % [mini(3, gs.aud201_zombies_killed), "✓" if gs.has_quest_item("guard_badge") else "нет"]
	var lena1_s1: String = "Ауд. 201: Конспект (%s), Ведомость (%s)." % ["✓" if gs.has_quest_item("lena_notes") else "нет", "✓" if gs.is_lore_inspected("aud201_schedule") else "нет"]
	var lena2_s1: String = "Этап 1/2: Войти в Столовую и выжить 15с обороны."
	var lena2_s2: String = "Этап 2/2: Столовая защищена — доложить Лене в Медпункте!"
	var luda_s1: String = "Этап 1/2: Отнести горячий термос Вове у Профессорской."
	var luda_s2: String = "Этап 2/2: Вернуть пустой термос Люде в Столовую."
	var vova2_s1: String = "Этап 1/2 (Ауд. 205): Флешка (%s), Терминал (%s), зомби %d/2." % ["✓" if gs.has_quest_item("usb_tickets") else "нет", "✓" if gs.is_lore_inspected("aud205_terminal") else "нет", mini(2, gs.aud205_zombies_killed)]
	var vova2_s2: String = "Этап 2/2: Прочесть Дневник декана у Профессорской (%s) и зайти к Вове." % ("✓" if gs.is_lore_inspected("prof_dean_diary") else "нет")

	var quest_defs: Array = [
		["anton_main", "Главное: Побег из корпуса", "Одолеть Заражённого Декана в Профессорской.", ""],
		["anton_delivery", "Антон ↔ Врач: Мед-бланк", anton_s1, anton_s2],
		["guard_q1", "Михалыч 1: Разведка коридора", guard1_s1, guard1_s2],
		["guard_q2", "Михалыч 2: Пропуск Ауд. 201", guard2_s1, ""],
		["lena_q1", "Лена 1: Конспект и ведомость", lena1_s1, ""],
		["lena_q2", "Лена 2: Оборона Столовой", lena2_s1, lena2_s2],
		["luda_delivery", "Люда ↔ Вова: Термос", luda_s1, luda_s2],
		["vova_q1", "Вова 1: Закалка (6 зомби)", "Убить 6 зомби (%d/6)." % mini(6, gs.zombies_killed), ""],
		["vova_q2", "Вова 2: Архив и Декан", vova2_s1, vova2_s2],
		["basement_power", "Подвал: Резервный генератор", "Найти и запустить аварийный генератор в Подвале (юг коридора).", ""],
		["street_evac", "Улица: Секретная эвакуация", "Соберите 5 условий эвакуации (см. карточку ниже) и запустите рацию на Улице [E].", "Выдержите 25с волн и нажмите [E] у рации автобуса!"]
	]

	var req: Dictionary = gs.get_secret_ending_requirements()
	var req_text: String = "1. Подвал (генератор): %s\n2. Ауд. 202 (канистра): %s\n3. Профессорская (Декан): %s\n4. Побочные квесты (%d/3): %s\n5. Улица (ключ автобуса): %s" % [
		"✓" if bool(req.get("power_ok", false)) else "✗",
		"✓" if bool(req.get("fuel_ok", false)) else "✗",
		"✓" if bool(req.get("boss_ok", false)) else "✗",
		int(req.get("quests_count", 0)),
		"✓" if bool(req.get("quests_ok", false)) else "✗",
		"✓" if bool(req.get("key_ok", false)) else "✗"
	]
	_add_card("Секретная эвакуация (5 условий)", req_text, Color(0.42, 1.0, 0.88))

	var true_ready: String = "ГОТОВО" if gs.can_unlock_true_ending() else ("%d/4 квестов, лор %d/3" % [gs.get_completed_side_quests_count(), gs.inspected_lore_ids.size()])
	_add_card("Финал: Условие Истинной концовки", "Выполнено: %s (+ отчёт Врача Антону)." % true_ready, Color(0.45, 0.78, 1.0))

	var shown_any: bool = false
	for q: Array in quest_defs:
		var st: int = gs.get_quest_status(str(q[0]))
		if st == 1:
			shown_any = true
			_add_card("• " + str(q[1]), str(q[2]), Color(1.0, 0.8, 0.25))
		elif st == 11:
			shown_any = true
			_add_card("▶ " + str(q[1]), str(q[3]), Color(0.42, 0.92, 1.0))
		elif st == 2:
			shown_any = true
			_add_card("✓ " + str(q[1]), "Выполнено!", Color(0.35, 0.9, 0.45))

	if not shown_any:
		_add_card("Нет активных заданий", "Поговорите со Старостой Антоном в Общежитии и с NPC в Коридоре (кнопка E).", Color(0.6, 0.68, 0.8))

func _on_email_pressed() -> void:
	_open_app("ПОЧТА")
	_add_card("Деканат: Карантин!", "Все выходы закрыты. Заражённый Декан засел в Профессорской в конце коридора.")
	_add_card("Староста Антон", "Загляни ко мне в комнату №404 — дам стартовый квест и талоны!")
	_add_card("Вахтёр Михалыч", "В длинном коридоре полно зомби. Помоги зачистить крыло — выдам дубинку!")

func _on_backpack_pressed() -> void:
	_open_app("РЮКЗАК И ОРУЖИЕ")
	var gs: Node = _get_game_state()
	if not is_instance_valid(gs):
		return

	var fl_val: Variant = gs.get("flares")
	var flares_count: int = int(fl_val) if fl_val != null else 0
	_add_rich_block("Талоны: [color=#ffd966]%d ₽[/color] | Аптечки: [color=#77ff88]%d[/color] | Бинты: [color=#88ddff]%d[/color]\nАнтидоты: [color=#66ffaa]%d[/color] | Шашки [X]: [color=#ff7755]%d[/color]\n9мм: [color=#ffd966]%d[/color] | Картечь: [color=#ff9966]%d[/color]" % [
		gs.currency, gs.medkits, gs.bandages, gs.antidotes, flares_count, gs.get_ammo_reserve("9mm"), gs.get_ammo_reserve("12gauge")
	])

	var heal_btn := Button.new()
	heal_btn.text = "Исп. аптечку (+55 HP)"
	heal_btn.disabled = (gs.medkits <= 0)
	heal_btn.pressed.connect(func() -> void:
		if not is_inside_tree():
			return
		var tree: SceneTree = get_tree()
		var p: Node = tree.get_first_node_in_group("player") if tree != null else null
		if is_instance_valid(p) and p.has_method("use_quick_heal"):
			p.use_quick_heal()
			_on_backpack_pressed()
	)
	_app_content.add_child(heal_btn)

	var ant_btn := Button.new()
	ant_btn.text = "Исп. антидот [T] (от заражения)"
	ant_btn.disabled = (gs.antidotes <= 0)
	ant_btn.pressed.connect(func() -> void:
		if not is_inside_tree():
			return
		var tree: SceneTree = get_tree()
		var p: Node = tree.get_first_node_in_group("player") if tree != null else null
		if is_instance_valid(p) and p.has_method("use_antidote"):
			p.use_antidote()
			_on_backpack_pressed()
	)
	_app_content.add_child(ant_btn)

	var w_lbl := Label.new()
	w_lbl.text = "Оружие (клавиши 1-7 / колёсико):"
	w_lbl.add_theme_font_size_override("font_size", 12)
	w_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	_app_content.add_child(w_lbl)

	for w_id: String in gs.WEAPON_ORDER:
		var w_data: Dictionary = gs.get_weapon_data(w_id)
		var unlocked: bool = gs.unlocked_weapons.has(w_id)
		var equipped: bool = (gs.equipped_weapon == w_id)
		var btn := Button.new()
		btn.add_theme_font_size_override("font_size", 11)
		var is_gun: bool = bool(w_data.get("is_firearm", false))
		var total_dmg: int = int(w_data.get("damage", 16)) + (int(round(float(gs.get_bonus_damage()) * 0.40)) if is_gun else gs.get_bonus_damage())
		var rng: int = int(round(float(w_data.get("attack_range", w_data.get("range", 38.0)))))
		var extra: String = "Патроны %d/%d" % [gs.get_mag_ammo(w_id), int(w_data.get("mag_size", 0))] if is_gun else ("Дальн.%d" % rng)
		if equipped:
			btn.text = "✓ %s (Ур.%d, %s)" % [str(w_data.get("name", w_id)), total_dmg, extra]
			btn.disabled = true
		elif unlocked:
			btn.text = "Взять: %s (Ур.%d, %s)" % [str(w_data.get("name", w_id)), total_dmg, extra]
			btn.pressed.connect(func() -> void:
				gs.equip_weapon(w_id)
				_on_backpack_pressed()
			)
		else:
			btn.text = "🔒 %s (Найти/Квест)" % str(w_data.get("name", w_id))
			btn.disabled = true
		_app_content.add_child(btn)

func _on_map_pressed() -> void:
	_open_app("КАРТА КОРПУСА")
	var gs: Node = _get_game_state()
	var loc: String = gs.current_location_name if is_instance_valid(gs) else "Общежитие"
	_add_card("Вы сейчас здесь:", loc, Color(0.35, 0.88, 1.0))
	_add_rich_block("[b]Схема корпуса (север / юг):[/b]\n• [color=#ffd966]Общежитие №404[/color] (Старт, Ноутбук)\n• [color=#aaddff]Север:[/color] Ауд. 201, Медпункт, Столовая, Ауд. 205\n• [color=#88ffcc]Юг:[/color] Ауд. 202 (Химия), Подвал (Генератор), Улица (Автобус), Ауд. 204\n• [color=#ff5566]Восток:[/color] Профессорская (БОСС Декан)")

func _on_character_pressed() -> void:
	var saved_scroll: int = _app_scroll.scroll_vertical if is_instance_valid(_app_scroll) else 0
	_open_app("ПРОКАЧКА")
	var gs: Node = _get_game_state()
	if not is_instance_valid(gs):
		return

	var eff_hp: int = gs.get_effective_max_health()
	var eff_stam: int = int(round(gs.get_effective_max_stamina()))
	var eff_spd: int = int(round(142.0 + gs.get_bonus_speed()))
	var armor_pct: int = int(round((1.0 - gs.get_damage_taken_multiplier()) * 100.0))
	var inf_res_pct: int = int(round((1.0 - gs.get_infection_resistance_multiplier()) * 100.0))
	var crit_pct: int = int(round(gs.get_bonus_crit_chance() * 100.0))
	var reload_pct: int = int(round((1.0 - gs.get_reload_time_multiplier()) * 100.0))
	var recoil_pct: int = int(round((1.0 - gs.get_recoil_multiplier()) * 100.0))
	var dash_pct: int = int(round((1.0 - gs.get_dash_cooldown_multiplier()) * 100.0))

	_add_rich_block("Уровень: [color=#ffd966]%d[/color] | XP: %d/%d\nHP: %d/%d | Стам.: %d\nБлиж.+: %d | Скор.: %d | Крит+: +%d%%\nБроня: -%d%% урон | Имм.: -%d%% зар.\nПерезар.: -%d%% | Отдача: -%d%% | Рывок: -%d%%\n[b]Очки навыков: [color=#70ff99]%d[/color][/b]" % [
		gs.level, gs.xp, gs.xp_to_next, gs.current_health, eff_hp, eff_stam,
		gs.get_bonus_damage(), eff_spd, crit_pct, armor_pct, inf_res_pct, reload_pct, recoil_pct, dash_pct, gs.skill_points
	])

	var skills: Array = [
		["strength", "Сила", "+9 урон, +3% крит, +12% отбрас.", gs.skill_strength],
		["vitality", "Живучесть", "+30 HP, -8% урон, -12% зараж.", gs.skill_vitality],
		["endurance", "Выносливость", "+25 стам., -14% перезар.", gs.skill_endurance],
		["agility", "Ловкость", "+15 скор., -14% отд., +4% крит", gs.skill_agility]
	]

	for s: Array in skills:
		var sid: String = str(s[0])
		var stitle: String = str(s[1])
		var sdesc: String = str(s[2])
		var rank: int = int(s[3])

		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var cst := StyleBoxFlat.new()
		cst.bg_color = Color(0.11, 0.14, 0.21, 0.95)
		cst.border_width_left = 2
		cst.border_width_top = 1
		cst.border_width_right = 1
		cst.border_width_bottom = 1
		cst.border_color = Color(0.45, 0.92, 0.68, 0.8) if (gs.skill_points > 0 and rank < gs.MAX_SKILL_RANK) else Color(0.28, 0.36, 0.48, 0.8)
		cst.corner_radius_top_left = 5
		cst.corner_radius_top_right = 5
		cst.corner_radius_bottom_left = 5
		cst.corner_radius_bottom_right = 5
		card.add_theme_stylebox_override("panel", cst)
		_app_content.add_child(card)

		var margin := MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_PASS
		margin.add_theme_constant_override("margin_left", 7)
		margin.add_theme_constant_override("margin_right", 7)
		margin.add_theme_constant_override("margin_top", 5)
		margin.add_theme_constant_override("margin_bottom", 5)
		card.add_child(margin)

		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_PASS
		vb.add_theme_constant_override("separation", 3)
		margin.add_child(vb)

		var top_row := HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_PASS
		top_row.add_theme_constant_override("separation", 6)
		vb.add_child(top_row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text = "%s [%d/%d]" % [stitle, rank, gs.MAX_SKILL_RANK]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.52))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(lbl)

		var up_btn := Button.new()
		up_btn.text = "+1" if rank < gs.MAX_SKILL_RANK else "MAX"
		up_btn.custom_minimum_size = Vector2(44, 24)
		up_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		up_btn.disabled = (gs.skill_points <= 0 or rank >= gs.MAX_SKILL_RANK)
		up_btn.pressed.connect(func() -> void:
			if gs.upgrade_skill(sid):
				_refresh_home_bar()
				_on_character_pressed()
		)
		top_row.add_child(up_btn)

		var desc_lbl := Label.new()
		desc_lbl.text = sdesc
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 10)
		desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.95))
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(desc_lbl)

	if is_instance_valid(_app_scroll) and saved_scroll > 0:
		_app_scroll.set_deferred("scroll_vertical", saved_scroll)

func _on_internet_pressed() -> void:
	_open_app("СПРАВКА")
	_add_card("Управление", "WASD — ходьба | Shift — бег\nSpace — рывок | ЛКМ/ПКМ — атака/стрельба\nR — перезарядка | F — фонарик\nX — сигнальная шашка | 1-7 — оружие\nE — квесты/магазины/двери/рация\nQ — аптечка | B — бинт | T — антидот")
	_add_card("Секретная эвакуация", "Для лучшего финала: 1) генератор в Подвале, 2) канистра в Ауд. 202, 3) победа над Деканом, 4) 3+ побочных квеста, 5) ключ на Улице + 25с обороны у рации.")

func _on_settings_pressed() -> void:
	if not is_inside_tree():
		return
	var settings: Node = get_node_or_null("/root/SettingsMenu")
	if is_instance_valid(settings) and settings.has_method("open_settings"):
		settings.open_settings()

func _on_load_pressed() -> void:
	_ensure_slots_menu()
	if is_instance_valid(_slots_menu) and _slots_menu.has_method("open_load_menu"):
		if "pause_while_open" in _slots_menu:
			_slots_menu.pause_while_open = false
		_slots_menu.open_load_menu()
	close_phone()

func _on_exit_pressed() -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	tree.paused = false
	var hud: Node = get_node_or_null("/root/PlayerHud")
	if is_instance_valid(hud):
		hud.hide()
		if hud.has_method("hide_boss_bar"):
			hud.hide_boss_bar()
	if ResourceLoader.exists(main_menu_scene_path):
		tree.change_scene_to_file(main_menu_scene_path)
