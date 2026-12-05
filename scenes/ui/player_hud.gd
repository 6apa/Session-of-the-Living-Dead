extends CanvasLayer

const WeaponDataClass = preload("res://scenes/weapons/weapon_data.gd")
const CrosshairCursorClass = preload("res://scenes/ui/crosshair_cursor.gd")

var _hp_progress: ProgressBar
var _hp_value_label: Label
var _stamina_progress: ProgressBar
var _stamina_label: Label
var _xp_progress: ProgressBar
var _level_label: Label
var _weapon_label: Label
var _ammo_label: Label
var _currency_label: Label
var _medkit_label: Label
var _bandage_label: Label
var _antidote_label: Label
var _flare_label: Label
var _buff_label: Label
var _infection_label: Label
var _infection_vignette: ColorRect
var _location_label: Label
var _wave_label: Label
var _controls_hint_label: Label

var _boss_container: PanelContainer
var _boss_name_label: Label
var _boss_phase_label: Label
var _boss_hp_bar: ProgressBar
var _boss_hp_value_label: Label

var _game_state: Node = null
var _wave_check_accum: float = 0.25
var _last_wave_text: String = ""

func _ready() -> void:
	add_to_group("player_ui")
	layer = 5
	_build_modern_hud()
	hide()

	_game_state = get_node_or_null("/root/GameState")
	if is_instance_valid(_game_state):
		if _game_state.has_signal("stats_changed") and not _game_state.stats_changed.is_connected(sync_from_state):
			_game_state.stats_changed.connect(sync_from_state)
		if _game_state.has_signal("speed_boost_updated") and not _game_state.speed_boost_updated.is_connected(_on_speed_boost_updated):
			_game_state.speed_boost_updated.connect(_on_speed_boost_updated)
		if _game_state.has_signal("location_changed") and not _game_state.location_changed.is_connected(_on_location_changed):
			_game_state.location_changed.connect(_on_location_changed)
		if _game_state.has_signal("infection_changed") and not _game_state.infection_changed.is_connected(_on_infection_changed):
			_game_state.infection_changed.connect(_on_infection_changed)
	sync_from_state()

func _exit_tree() -> void:
	if is_instance_valid(_game_state):
		if _game_state.has_signal("stats_changed") and _game_state.stats_changed.is_connected(sync_from_state):
			_game_state.stats_changed.disconnect(sync_from_state)
		if _game_state.has_signal("speed_boost_updated") and _game_state.speed_boost_updated.is_connected(_on_speed_boost_updated):
			_game_state.speed_boost_updated.disconnect(_on_speed_boost_updated)
		if _game_state.has_signal("location_changed") and _game_state.location_changed.is_connected(_on_location_changed):
			_game_state.location_changed.disconnect(_on_location_changed)
		if _game_state.has_signal("infection_changed") and _game_state.infection_changed.is_connected(_on_infection_changed):
			_game_state.infection_changed.disconnect(_on_infection_changed)

func _get_game_state() -> Node:
	if is_instance_valid(_game_state):
		return _game_state
	if not is_inside_tree():
		return null
	_game_state = get_node_or_null("/root/GameState")
	return _game_state

func _process(delta: float) -> void:
	if not visible:
		return
	_wave_check_accum += delta
	if _wave_check_accum >= 0.25:
		_wave_check_accum = 0.0
		_update_wave_indicator()
	_refresh_infection_visual()

func _build_modern_hud() -> void:
	_infection_vignette = ColorRect.new()
	_infection_vignette.name = "InfectionVignette"
	_infection_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_infection_vignette.color = Color(0.12, 0.72, 0.22, 0.0)
	_infection_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_infection_vignette)

	var stats_panel := PanelContainer.new()
	stats_panel.name = "StatsPanel"
	stats_panel.position = Vector2(16, 16)
	stats_panel.custom_minimum_size = Vector2(365, 224)
	stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.09, 0.12, 0.78)
	panel_style.border_width_left = 2
	panel_style.border_width_top = 2
	panel_style.border_width_right = 2
	panel_style.border_width_bottom = 2
	panel_style.border_color = Color(0.35, 0.38, 0.45, 0.9)
	panel_style.corner_radius_top_left = 8
	panel_style.corner_radius_top_right = 8
	panel_style.corner_radius_bottom_left = 8
	panel_style.corner_radius_bottom_right = 8
	stats_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(stats_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	stats_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	# Полоска HP
	_hp_progress = ProgressBar.new()
	_hp_progress.custom_minimum_size = Vector2(280, 20)
	_hp_progress.max_value = 100.0
	_hp_progress.value = 100.0
	_hp_progress.show_percentage = false
	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color(0.18, 0.06, 0.06, 0.95)
	hp_bg.corner_radius_top_left = 4
	hp_bg.corner_radius_top_right = 4
	hp_bg.corner_radius_bottom_left = 4
	hp_bg.corner_radius_bottom_right = 4
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.86, 0.16, 0.18, 1.0)
	hp_fill.corner_radius_top_left = 4
	hp_fill.corner_radius_top_right = 4
	hp_fill.corner_radius_bottom_left = 4
	hp_fill.corner_radius_bottom_right = 4
	_hp_progress.add_theme_stylebox_override("background", hp_bg)
	_hp_progress.add_theme_stylebox_override("fill", hp_fill)
	vbox.add_child(_hp_progress)

	_hp_value_label = Label.new()
	_hp_value_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_value_label.add_theme_font_size_override("font_size", 13)
	_hp_value_label.add_theme_color_override("font_color", Color.WHITE)
	_hp_value_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_hp_value_label.add_theme_constant_override("outline_size", 3)
	_hp_value_label.text = "100 / 100 HP"
	_hp_progress.add_child(_hp_value_label)

	# Полоска выносливости
	var stam_row := HBoxContainer.new()
	stam_row.add_theme_constant_override("separation", 8)
	vbox.add_child(stam_row)

	_stamina_progress = ProgressBar.new()
	_stamina_progress.custom_minimum_size = Vector2(195, 14)
	_stamina_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stamina_progress.max_value = 100.0
	_stamina_progress.value = 100.0
	_stamina_progress.show_percentage = false
	var st_bg := StyleBoxFlat.new()
	st_bg.bg_color = Color(0.08, 0.14, 0.18, 0.95)
	st_bg.corner_radius_top_left = 4
	st_bg.corner_radius_top_right = 4
	st_bg.corner_radius_bottom_left = 4
	st_bg.corner_radius_bottom_right = 4
	var st_fill := StyleBoxFlat.new()
	st_fill.bg_color = Color(0.22, 0.78, 0.95, 1.0)
	st_fill.corner_radius_top_left = 4
	st_fill.corner_radius_top_right = 4
	st_fill.corner_radius_bottom_left = 4
	st_fill.corner_radius_bottom_right = 4
	_stamina_progress.add_theme_stylebox_override("background", st_bg)
	_stamina_progress.add_theme_stylebox_override("fill", st_fill)
	stam_row.add_child(_stamina_progress)

	_stamina_label = Label.new()
	_stamina_label.text = "100/100"
	_stamina_label.add_theme_font_size_override("font_size", 13)
	_stamina_label.add_theme_color_override("font_color", Color(0.75, 0.93, 1.0))
	stam_row.add_child(_stamina_label)

	# Опыт и уровень
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 8)
	vbox.add_child(xp_row)

	_xp_progress = ProgressBar.new()
	_xp_progress.custom_minimum_size = Vector2(160, 12)
	_xp_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_progress.max_value = 60.0
	_xp_progress.value = 0.0
	_xp_progress.show_percentage = false
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Color(0.12, 0.10, 0.18, 0.95)
	xp_bg.corner_radius_top_left = 4
	xp_bg.corner_radius_top_right = 4
	xp_bg.corner_radius_bottom_left = 4
	xp_bg.corner_radius_bottom_right = 4
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color(0.68, 0.42, 0.96, 1.0)
	xp_fill.corner_radius_top_left = 4
	xp_fill.corner_radius_top_right = 4
	xp_fill.corner_radius_bottom_left = 4
	xp_fill.corner_radius_bottom_right = 4
	_xp_progress.add_theme_stylebox_override("background", xp_bg)
	_xp_progress.add_theme_stylebox_override("fill", xp_fill)
	xp_row.add_child(_xp_progress)

	_level_label = Label.new()
	_level_label.text = "Ур.1 (0/60 XP)"
	_level_label.add_theme_font_size_override("font_size", 13)
	_level_label.add_theme_color_override("font_color", Color(0.84, 0.68, 1.0))
	xp_row.add_child(_level_label)

	_weapon_label = Label.new()
	_weapon_label.text = "[1-7] Оружие: Кулаки (16)"
	_weapon_label.add_theme_font_size_override("font_size", 14)
	_weapon_label.add_theme_color_override("font_color", Color(0.95, 0.84, 0.68))
	vbox.add_child(_weapon_label)

	_ammo_label = Label.new()
	_ammo_label.visible = false
	_ammo_label.add_theme_font_size_override("font_size", 13)
	_ammo_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45))
	vbox.add_child(_ammo_label)

	# Валюта и слоты
	var items_row := HBoxContainer.new()
	items_row.add_theme_constant_override("separation", 12)
	vbox.add_child(items_row)

	_currency_label = Label.new()
	_currency_label.text = "Талоны: 15 ₽"
	_currency_label.add_theme_font_size_override("font_size", 16)
	_currency_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
	items_row.add_child(_currency_label)

	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 10)
	vbox.add_child(slots_row)

	_medkit_label = Label.new()
	_medkit_label.text = "[Q] Аптечка: 1"
	_medkit_label.add_theme_font_size_override("font_size", 13)
	_medkit_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.62))
	slots_row.add_child(_medkit_label)

	_bandage_label = Label.new()
	_bandage_label.text = "[B/R] Бинт: 1"
	_bandage_label.add_theme_font_size_override("font_size", 13)
	_bandage_label.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	slots_row.add_child(_bandage_label)

	_antidote_label = Label.new()
	_antidote_label.text = "[T] Антидот: 1"
	_antidote_label.add_theme_font_size_override("font_size", 13)
	_antidote_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.68))
	slots_row.add_child(_antidote_label)

	_flare_label = Label.new()
	_flare_label.text = "[X] Шашка: 2"
	_flare_label.add_theme_font_size_override("font_size", 13)
	_flare_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.34))
	slots_row.add_child(_flare_label)

	_buff_label = Label.new()
	_buff_label.visible = false
	_buff_label.add_theme_font_size_override("font_size", 13)
	_buff_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.9))
	vbox.add_child(_buff_label)

	_infection_label = Label.new()
	_infection_label.visible = false
	_infection_label.add_theme_font_size_override("font_size", 14)
	_infection_label.add_theme_color_override("font_color", Color(0.42, 1.0, 0.38))
	vbox.add_child(_infection_label)

	_controls_hint_label = Label.new()
	_controls_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_controls_hint_label.anchor_top = 1.0
	_controls_hint_label.anchor_bottom = 1.0
	_controls_hint_label.offset_left = 16.0
	_controls_hint_label.offset_right = 1280.0
	_controls_hint_label.offset_top = -34.0
	_controls_hint_label.offset_bottom = -10.0
	_controls_hint_label.text = "WASD: Ходьба | Shift: Бег | Space: Рывок | ЛКМ/ПКМ: Бой | R: Перезар. | F: Фонарик | T: Антидот | X: Шашка | 1-7: Оружие | E: Действие | Esc: Телефон"
	_controls_hint_label.add_theme_font_size_override("font_size", 12)
	_controls_hint_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9, 0.72))
	_controls_hint_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_controls_hint_label.add_theme_constant_override("outline_size", 3)
	add_child(_controls_hint_label)

	# Мини-индикатор локации / волны / угроз (правый верхний угол)
	var wave_panel := PanelContainer.new()
	wave_panel.name = "WavePanel"
	wave_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	wave_panel.anchor_left = 1.0
	wave_panel.anchor_right = 1.0
	wave_panel.offset_left = -310.0
	wave_panel.offset_top = 16.0
	wave_panel.offset_right = -16.0
	wave_panel.offset_bottom = 86.0
	wave_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave_panel.add_theme_stylebox_override("panel", panel_style.duplicate())
	add_child(wave_panel)

	var wave_margin := MarginContainer.new()
	wave_margin.add_theme_constant_override("margin_left", 12)
	wave_margin.add_theme_constant_override("margin_right", 12)
	wave_margin.add_theme_constant_override("margin_top", 8)
	wave_margin.add_theme_constant_override("margin_bottom", 8)
	wave_panel.add_child(wave_margin)

	var wave_vbox := VBoxContainer.new()
	wave_vbox.add_theme_constant_override("separation", 4)
	wave_margin.add_child(wave_vbox)

	_location_label = Label.new()
	_location_label.text = "Локация: Общежитие"
	_location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_location_label.add_theme_font_size_override("font_size", 16)
	_location_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	wave_vbox.add_child(_location_label)

	_wave_label = Label.new()
	_wave_label.text = "Угрозы: Зона чиста"
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_wave_label.add_theme_font_size_override("font_size", 14)
	_wave_label.add_theme_color_override("font_color", Color(0.65, 0.95, 0.72))
	wave_vbox.add_child(_wave_label)

	# Полоска HP Босса на весь экран внизу
	_boss_container = PanelContainer.new()
	_boss_container.name = "BossBarContainer"
	_boss_container.visible = false
	_boss_container.anchor_left = 0.08
	_boss_container.anchor_right = 0.92
	_boss_container.anchor_top = 1.0
	_boss_container.anchor_bottom = 1.0
	_boss_container.offset_top = -96.0
	_boss_container.offset_bottom = -18.0
	_boss_container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var boss_panel_style := StyleBoxFlat.new()
	boss_panel_style.bg_color = Color(0.11, 0.03, 0.05, 0.88)
	boss_panel_style.border_width_left = 2
	boss_panel_style.border_width_top = 2
	boss_panel_style.border_width_right = 2
	boss_panel_style.border_width_bottom = 2
	boss_panel_style.border_color = Color(0.82, 0.14, 0.18, 0.95)
	boss_panel_style.corner_radius_top_left = 8
	boss_panel_style.corner_radius_top_right = 8
	boss_panel_style.corner_radius_bottom_left = 8
	boss_panel_style.corner_radius_bottom_right = 8
	_boss_container.add_theme_stylebox_override("panel", boss_panel_style)
	add_child(_boss_container)

	var boss_margin := MarginContainer.new()
	boss_margin.add_theme_constant_override("margin_left", 16)
	boss_margin.add_theme_constant_override("margin_right", 16)
	boss_margin.add_theme_constant_override("margin_top", 8)
	boss_margin.add_theme_constant_override("margin_bottom", 10)
	_boss_container.add_child(boss_margin)

	var boss_vbox := VBoxContainer.new()
	boss_vbox.add_theme_constant_override("separation", 6)
	boss_margin.add_child(boss_vbox)

	var boss_header := HBoxContainer.new()
	boss_vbox.add_child(boss_header)

	_boss_name_label = Label.new()
	_boss_name_label.text = "ЗАРАЖЁННЫЙ ДЕКАН"
	_boss_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_name_label.add_theme_font_size_override("font_size", 18)
	_boss_name_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.82))
	boss_header.add_child(_boss_name_label)

	_boss_phase_label = Label.new()
	_boss_phase_label.text = "ФАЗА 1"
	_boss_phase_label.add_theme_font_size_override("font_size", 15)
	_boss_phase_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.25))
	boss_header.add_child(_boss_phase_label)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.custom_minimum_size = Vector2(0, 22)
	_boss_hp_bar.max_value = 500.0
	_boss_hp_bar.value = 500.0
	_boss_hp_bar.show_percentage = false
	var boss_bg := StyleBoxFlat.new()
	boss_bg.bg_color = Color(0.18, 0.05, 0.07, 0.95)
	boss_bg.corner_radius_top_left = 4
	boss_bg.corner_radius_top_right = 4
	boss_bg.corner_radius_bottom_left = 4
	boss_bg.corner_radius_bottom_right = 4
	var boss_fill := StyleBoxFlat.new()
	boss_fill.bg_color = Color(0.92, 0.12, 0.16, 1.0)
	boss_fill.corner_radius_top_left = 4
	boss_fill.corner_radius_top_right = 4
	boss_fill.corner_radius_bottom_left = 4
	boss_fill.corner_radius_bottom_right = 4
	_boss_hp_bar.add_theme_stylebox_override("background", boss_bg)
	_boss_hp_bar.add_theme_stylebox_override("fill", boss_fill)
	boss_vbox.add_child(_boss_hp_bar)

	_boss_hp_value_label = Label.new()
	_boss_hp_value_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_hp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_hp_value_label.add_theme_font_size_override("font_size", 13)
	_boss_hp_value_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_boss_hp_value_label.add_theme_constant_override("outline_size", 3)
	_boss_hp_bar.add_child(_boss_hp_value_label)

	_ignore_mouse_recursive(stats_panel)
	_ignore_mouse_recursive(wave_panel)
	_ignore_mouse_recursive(_boss_container)
	_controls_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var crosshair := CrosshairCursorClass.new()
	crosshair.name = "CrosshairCursor"
	add_child(crosshair)

func _ignore_mouse_recursive(ctrl: Control) -> void:
	if not ctrl:
		return
	ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch: Node in ctrl.get_children():
		if ch is Control:
			_ignore_mouse_recursive(ch as Control)

func update_health(current_hp: int, max_hp: int) -> void:
	if _hp_progress:
		_hp_progress.max_value = maxf(float(max_hp), 1.0)
		_hp_progress.value = float(current_hp)
	if _hp_value_label:
		_hp_value_label.text = "%d / %d HP" % [current_hp, max_hp]

func update_stamina(current_stamina: float, max_stamina: float) -> void:
	if _stamina_progress:
		_stamina_progress.max_value = maxf(max_stamina, 1.0)
		_stamina_progress.value = current_stamina
	if _stamina_label:
		_stamina_label.text = "%d/%d" % [int(round(current_stamina)), int(round(max_stamina))]

func flash_stamina_low() -> void:
	if not _stamina_progress:
		return
	var tw: Tween = _stamina_progress.create_tween()
	_stamina_progress.modulate = Color(1.0, 0.35, 0.25, 1.0)
	tw.tween_property(_stamina_progress, "modulate", Color.WHITE, 0.32)

func sync_from_state() -> void:
	if not is_instance_valid(self) or is_queued_for_deletion() or not is_inside_tree():
		return
	var gs: Node = _get_game_state()
	if not is_instance_valid(gs):
		return
	update_health(gs.current_health, gs.max_health)
	update_stamina(gs.current_stamina, gs.max_stamina)
	if _currency_label:
		var key_suffix: String = "  |  Ключ выхода" if gs.has_boss_key else ""
		_currency_label.text = "Талоны: %d ₽%s" % [gs.currency, key_suffix]
	if _xp_progress:
		_xp_progress.max_value = maxf(float(gs.xp_to_next), 1.0)
		_xp_progress.value = float(gs.xp)
	if _level_label:
		_level_label.text = "Ур.%d (%d/%d XP)" % [gs.level, gs.xp, gs.xp_to_next]
		_level_label.add_theme_color_override("font_color", Color(0.84, 0.68, 1.0))
	if _weapon_label:
		var w_res: WeaponDataClass = gs.get_weapon_resource() if gs.has_method("get_weapon_resource") else null
		var w_data: Dictionary = gs.get_weapon_data()
		var total_dmg: int = int(w_data.get("damage", 16)) + (int(round(float(gs.get_bonus_damage()) * 0.40)) if (w_res and w_res.is_firearm) else gs.get_bonus_damage())
		var dmg_txt: String = ("%d×%d" % [total_dmg, w_res.pellet_count]) if (w_res and w_res.pellet_count > 1) else ("%d" % total_dmg)
		_weapon_label.text = "[1-7] %s (Урон %s)" % [str(w_data.get("name", "Кулаки")), dmg_txt]
		if _ammo_label:
			if w_res and w_res.is_firearm:
				var mag: int = gs.get_mag_ammo(w_res.id)
				var res: int = gs.get_ammo_reserve(w_res.ammo_type)
				_ammo_label.visible = true
				_ammo_label.text = "Патроны: %d / %d  (Запас: %d)  [R] Перезарядка" % [mag, w_res.mag_size, res]
				_ammo_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.28) if mag == 0 else Color(1.0, 0.90, 0.45))
			else:
				_ammo_label.visible = false
	if _medkit_label:
		_medkit_label.text = "[Q] Аптечка: %d" % gs.medkits
		_medkit_label.modulate = Color.WHITE if gs.medkits > 0 else Color(0.6, 0.6, 0.6, 0.7)
	if _bandage_label:
		_bandage_label.text = "[B/R] Бинт: %d" % gs.bandages
		_bandage_label.modulate = Color.WHITE if gs.bandages > 0 else Color(0.6, 0.6, 0.6, 0.7)
	if _antidote_label:
		_antidote_label.text = "[T] Антидот: %d" % gs.antidotes
		_antidote_label.modulate = Color.WHITE if gs.antidotes > 0 else Color(0.6, 0.6, 0.6, 0.7)
	if _flare_label:
		var fl_cnt: int = int(gs.flares) if "flares" in gs else 0
		_flare_label.text = "[X] Шашка: %d" % fl_cnt
		_flare_label.modulate = Color.WHITE if fl_cnt > 0 else Color(0.6, 0.6, 0.6, 0.7)
	if _buff_label:
		_on_speed_boost_updated(gs.speed_boost_multiplier, gs.speed_boost_remaining)
	if _location_label:
		_location_label.text = "Локация: %s" % gs.current_location_name
	_refresh_infection_visual()

func _on_speed_boost_updated(multiplier: float, remaining: float) -> void:
	if not is_instance_valid(self) or is_queued_for_deletion() or not is_inside_tree():
		return
	if not is_instance_valid(_buff_label):
		return
	if remaining > 0.1:
		_buff_label.visible = true
		_buff_label.text = "Ускорение (x%.2f): %.0f с" % [multiplier, remaining]
	else:
		_buff_label.visible = false

func _on_location_changed(loc_name: String) -> void:
	if not is_instance_valid(self) or is_queued_for_deletion() or not is_inside_tree():
		return
	if _location_label:
		_location_label.text = "Локация: %s" % loc_name

func _on_infection_changed(_infected: bool, _time_left: float, _buildup: float) -> void:
	_refresh_infection_visual()

func _refresh_infection_visual() -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var gs: Node = _get_game_state()
	if not is_instance_valid(gs):
		return
	if gs.is_infected:
		if is_instance_valid(_infection_label):
			_infection_label.visible = true
			_infection_label.text = "☣ ЗАРАЖЕНИЕ: %d с  ([T] Антидот!)" % int(ceil(gs.infection_time_left))
			_infection_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.35))
		if is_instance_valid(_infection_vignette):
			var pulse: float = 0.08 + 0.08 * absf(sin(float(Time.get_ticks_msec()) * 0.006))
			_infection_vignette.color = Color(0.12, 0.78, 0.22, pulse)
	elif gs.infection_buildup > 0.5:
		if is_instance_valid(_infection_label):
			_infection_label.visible = true
			_infection_label.text = "Инфекция: %d%%" % int(round(gs.infection_buildup))
			_infection_label.add_theme_color_override("font_color", Color(0.75, 0.95, 0.45))
		if is_instance_valid(_infection_vignette):
			_infection_vignette.color = Color(0.12, 0.72, 0.22, (gs.infection_buildup / 100.0) * 0.05)
	else:
		if is_instance_valid(_infection_label) and _infection_label.visible:
			_infection_label.visible = false
		if is_instance_valid(_infection_vignette) and _infection_vignette.color.a > 0.001:
			_infection_vignette.color = Color(0.12, 0.72, 0.22, 0.0)

func _set_wave_text(txt: String, col: Color) -> void:
	if txt != _last_wave_text:
		_last_wave_text = txt
		_wave_label.text = txt
		_wave_label.add_theme_color_override("font_color", col)

func _update_wave_indicator() -> void:
	if not is_inside_tree() or not _wave_label:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var boss_nodes: Array[Node] = tree.get_nodes_in_group("boss")
	var active_boss: Node = null
	for b: Node in boss_nodes:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			if "is_dead" in b and not bool(b.is_dead):
				active_boss = b
				break

	if active_boss:
		_set_wave_text("БОСС-ФАЙТ АКТИВЕН!", Color(1.0, 0.3, 0.3))
		return

	var gs: Node = _get_game_state()
	if is_instance_valid(gs) and "street_evac_holdout_active" in gs and gs.street_evac_holdout_active:
		_set_wave_text("Сигнал эвакуации: %d с" % int(ceil(gs.street_evac_time_left)), Color(0.45, 1.0, 0.85))
		return
	if is_instance_valid(gs) and "canteen_survival_active" in gs and gs.canteen_survival_active:
		if gs.canteen_survival_time_left > 0.0:
			_set_wave_text("Оборона Столовой: %d с" % int(ceil(gs.canteen_survival_time_left)), Color(1.0, 0.78, 0.25))
		else:
			_set_wave_text("Добейте оставшихся зомби!", Color(1.0, 0.78, 0.25))
		return

	var alive_enemies: int = 0
	var counted: Dictionary = {}
	for grp: String in ["enemy", "enemies"]:
		for e: Node in tree.get_nodes_in_group(grp):
			if is_instance_valid(e) and not e.is_queued_for_deletion() and not counted.has(e.get_instance_id()):
				if "is_dead" in e and bool(e.is_dead):
					continue
				counted[e.get_instance_id()] = true
				alive_enemies += 1

	if alive_enemies > 0:
		_set_wave_text("Врагов рядом: %d" % alive_enemies, Color(1.0, 0.72, 0.35))
	else:
		_set_wave_text("Зона зачищена", Color(0.55, 0.95, 0.65))

func show_boss_bar(boss_name: String, current_hp: int, max_hp: int, phase: int = 1) -> void:
	if not _boss_container:
		return
	_boss_container.visible = true
	update_boss_bar(boss_name, current_hp, max_hp, phase)

func update_boss_bar(boss_name: String, current_hp: int, max_hp: int, phase: int = 1) -> void:
	if not _boss_container:
		return
	if _boss_name_label:
		_boss_name_label.text = boss_name
	if _boss_hp_bar:
		_boss_hp_bar.max_value = maxf(float(max_hp), 1.0)
		_boss_hp_bar.value = clampf(float(current_hp), 0.0, float(max_hp))
	if _boss_hp_value_label:
		_boss_hp_value_label.text = "%d / %d HP" % [maxi(0, current_hp), max_hp]
	if _boss_phase_label:
		match phase:
			1:
				_boss_phase_label.text = "ФАЗА 1"
				_boss_phase_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.35))
			2:
				_boss_phase_label.text = "ФАЗА 2: ЯРОСТЬ"
				_boss_phase_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
			_:
				_boss_phase_label.text = "ФАЗА 3: БЕЗУМИЕ"
				_boss_phase_label.add_theme_color_override("font_color", Color(1.0, 0.12, 0.45))

func hide_boss_bar() -> void:
	if _boss_container:
		_boss_container.visible = false
