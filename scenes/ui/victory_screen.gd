extends CanvasLayer

const SLOTS_MENU_SCENE: PackedScene = preload("res://scenes/ui/save_slots_menu.tscn")
const ENDING_CUTSCENE_SCRIPT: Script = preload("res://scenes/ui/ending_cutscene.gd")

var _title_label: Label
var _summary_label: Label
var _panel: PanelContainer
var _choice_box: VBoxContainer
var _ending_buttons_box: VBoxContainer
var _restart_btn: Button
var _load_btn: Button
var _menu_btn: Button
var _slots_menu: Node = null
var _cutscene: CanvasLayer = null
var _cutscene_active: bool = false

func _ready() -> void:
	layer = 105
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	hide()
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm and sm.has_signal("slot_loaded") and not sm.slot_loaded.is_connected(_on_save_slot_loaded):
		sm.slot_loaded.connect(_on_save_slot_loaded)

func _on_save_slot_loaded(_slot: int, _save_data: Dictionary) -> void:
	_cutscene_active = false
	if is_instance_valid(_cutscene) and _cutscene.has_method("_finish_cutscene"):
		_cutscene.hide()
	hide()
	get_tree().paused = false

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.04, 0.05, 0.88)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(700, 440)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.11, 0.12, 0.97)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = Color(0.95, 0.78, 0.25, 1.0)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "КЛЮЧ ОТ КОРПУСА ПОЛУЧЕН"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.add_theme_font_size_override("font_size", 26)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3))
	vbox.add_child(_title_label)

	_summary_label = Label.new()
	_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary_label.add_theme_font_size_override("font_size", 16)
	_summary_label.add_theme_color_override("font_color", Color(0.9, 0.94, 0.96))
	vbox.add_child(_summary_label)

	_choice_box = VBoxContainer.new()
	_choice_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_choice_box.add_theme_constant_override("separation", 10)
	vbox.add_child(_choice_box)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(spacer)

	_ending_buttons_box = VBoxContainer.new()
	_ending_buttons_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_ending_buttons_box.add_theme_constant_override("separation", 8)
	_ending_buttons_box.visible = false
	vbox.add_child(_ending_buttons_box)

	_restart_btn = Button.new()
	_restart_btn.text = "Начать заново"
	_restart_btn.custom_minimum_size = Vector2(0, 42)
	_restart_btn.focus_mode = Control.FOCUS_ALL
	_restart_btn.pressed.connect(_on_restart_pressed)
	_ending_buttons_box.add_child(_restart_btn)

	_load_btn = Button.new()
	_load_btn.text = "Загрузить сохранение"
	_load_btn.custom_minimum_size = Vector2(0, 42)
	_load_btn.focus_mode = Control.FOCUS_ALL
	_load_btn.pressed.connect(_on_load_pressed)
	_ending_buttons_box.add_child(_load_btn)

	_menu_btn = Button.new()
	_menu_btn.text = "В главное меню"
	_menu_btn.custom_minimum_size = Vector2(0, 42)
	_menu_btn.focus_mode = Control.FOCUS_ALL
	_menu_btn.pressed.connect(_on_menu_pressed)
	_ending_buttons_box.add_child(_menu_btn)

	_restart_btn.focus_neighbor_bottom = _restart_btn.get_path_to(_load_btn)
	_load_btn.focus_neighbor_top = _load_btn.get_path_to(_restart_btn)
	_load_btn.focus_neighbor_bottom = _load_btn.get_path_to(_menu_btn)
	_menu_btn.focus_neighbor_top = _menu_btn.get_path_to(_load_btn)

func show_victory_screen() -> void:
	if _cutscene_active or visible:
		return
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("block_player_attack"):
		gs.block_player_attack(0.6)

	for ui_name: String in ["DialogueUI", "ShopUI", "DeathScreen"]:
		var ui_node: Node = get_node_or_null("/root/" + ui_name)
		if ui_node and ui_node.visible:
			ui_node.hide()

	var scene_root: Node = get_tree().current_scene
	if scene_root:
		var phone: Node = scene_root.get_node_or_null("PhoneMenu")
		if phone and phone.has_method("close_phone"):
			phone.close_phone()

	var hud: Node = get_node_or_null("/root/PlayerHud")
	if hud and hud.has_method("hide_boss_bar"):
		hud.hide_boss_bar()

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_music"):
		audio.play_music("victory")

	_show_ending_choice_phase()
	show()
	get_tree().paused = true

func show_secret_ending() -> void:
	if _cutscene_active or visible:
		return
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("block_player_attack"):
		gs.block_player_attack(0.8)
	for ui_name: String in ["DialogueUI", "ShopUI", "DeathScreen"]:
		var ui_node: Node = get_node_or_null("/root/" + ui_name)
		if ui_node and ui_node.visible:
			ui_node.hide()
	var scene_root: Node = get_tree().current_scene
	if scene_root:
		var phone: Node = scene_root.get_node_or_null("PhoneMenu")
		if phone and phone.has_method("close_phone"):
			phone.close_phone()
	var hud: Node = get_node_or_null("/root/PlayerHud")
	if hud and hud.has_method("hide_boss_bar"):
		hud.hide_boss_bar()
	_play_ending_with_cutscene("secret")

func _ensure_cutscene() -> void:
	if _cutscene == null or not is_instance_valid(_cutscene):
		_cutscene = ENDING_CUTSCENE_SCRIPT.new() as CanvasLayer
		_cutscene.name = "EndingCutscene"
		add_child(_cutscene)
		if _cutscene.has_signal("cutscene_finished"):
			_cutscene.connect("cutscene_finished", _on_cutscene_finished)

func _play_ending_with_cutscene(ending_id: String) -> void:
	if _cutscene_active:
		return
	_cutscene_active = true
	var gs: Node = get_node_or_null("/root/GameState")
	if gs:
		if gs.has_method("block_player_attack"):
			gs.block_player_attack(0.8)
		if gs.has_method("register_ending"):
			gs.register_ending(ending_id)

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("coin_buy", 0.02)

	hide()
	_ensure_cutscene()
	if is_instance_valid(_cutscene) and _cutscene.has_method("play_ending"):
		_cutscene.call("play_ending", ending_id)
	else:
		_on_cutscene_finished(ending_id)

func _on_cutscene_finished(ending_id: String) -> void:
	_cutscene_active = false
	_show_final_summary(ending_id)
	show()
	get_tree().paused = true

# Важно: используем _unhandled_input вместо _input, чтобы НЕ перехватывать клики (attack_light=ЛКМ)
# и Space (dash=Space) до того, как их обработают кнопки интерфейса!
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _slots_menu and is_instance_valid(_slots_menu) and _slots_menu.visible:
		return
	if event.is_action_pressed("attack_light") or event.is_action_pressed("attack_heavy") or event.is_action_pressed("interact") or event.is_action_pressed("dash"):
		get_viewport().set_input_as_handled()

func _show_ending_choice_phase() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var can_secret: bool = gs != null and ("secret_ending_unlocked" in gs and bool(gs.secret_ending_unlocked))
	var can_true: bool = gs.can_unlock_true_ending() if (gs and gs.has_method("can_unlock_true_ending")) else false
	var done_q: int = gs.get_completed_side_quests_count() if (gs and gs.has_method("get_completed_side_quests_count")) else 0
	var doc_ok: bool = gs != null and gs.get_quest_status("anton_delivery") == 2
	var lore_cnt: int = gs.inspected_lore_ids.size() if gs else 0

	_title_label.text = "ПРОФЕССОРСКАЯ ЗАЧИЩЕНА — ВЫБОР ФИНАЛА"
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3))
	_set_panel_border(Color(0.95, 0.78, 0.25, 1.0))

	_summary_label.text = "Заражённый Декан повержен! На столе перед вами — Ключ выхода и сейф с ведомостями кафедры.\nВыберите вариант развязки (мышью или клавишами):"

	for child: Node in _choice_box.get_children():
		child.queue_free()
	_choice_box.visible = true
	_ending_buttons_box.visible = false

	if can_secret:
		var btn_secret := Button.new()
		btn_secret.custom_minimum_size = Vector2(0, 52)
		btn_secret.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn_secret.focus_mode = Control.FOCUS_ALL
		btn_secret.mouse_filter = Control.MOUSE_FILTER_STOP
		btn_secret.text = "★★ Эвакуировать всех на уличном автобусе спасателей (СЕКРЕТНАЯ КОНЦОВКА)"
		btn_secret.pressed.connect(_apply_ending.bind("secret"))
		_choice_box.add_child(btn_secret)

	var btn_true := Button.new()
	btn_true.custom_minimum_size = Vector2(0, 54)
	btn_true.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn_true.focus_mode = Control.FOCUS_ALL
	btn_true.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_true.disabled = not can_true
	if can_true:
		btn_true.text = "★ Эвакуировать весь корпус с допуском Врача (Истинная концовка)"
	else:
		btn_true.text = "🔒 Спасти весь корпус (нужно: квесты [%d/4], отчёт Антона [%s], лор [%d/3])" % [
			mini(4, done_q), "✓" if doc_ok else "нет", mini(3, lore_cnt)
		]
	btn_true.pressed.connect(_apply_ending.bind("true"))
	_choice_box.add_child(btn_true)

	var btn_std := Button.new()
	btn_std.custom_minimum_size = Vector2(0, 50)
	btn_std.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn_std.focus_mode = Control.FOCUS_ALL
	btn_std.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_std.text = "→ Прорваться к выходу одному (Стандартная концовка)"
	btn_std.pressed.connect(_apply_ending.bind("standard"))
	_choice_box.add_child(btn_std)

	var btn_dark := Button.new()
	btn_dark.custom_minimum_size = Vector2(0, 50)
	btn_dark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn_dark.focus_mode = Control.FOCUS_ALL
	btn_dark.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_dark.text = "☠ Уничтожить архив и забрать печать «зачтено» (Тёмная концовка)"
	btn_dark.pressed.connect(_apply_ending.bind("dark"))
	_choice_box.add_child(btn_dark)

	if can_true:
		btn_true.focus_neighbor_bottom = btn_true.get_path_to(btn_std)
		btn_std.focus_neighbor_top = btn_std.get_path_to(btn_true)
	btn_std.focus_neighbor_bottom = btn_std.get_path_to(btn_dark)
	btn_dark.focus_neighbor_top = btn_dark.get_path_to(btn_std)

	var initial_focus: Button = btn_true if can_true else btn_std
	initial_focus.grab_focus.call_deferred()

func _apply_ending(ending_id: String) -> void:
	_play_ending_with_cutscene(ending_id)

func _show_final_summary(ending_id: String) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_music"):
		audio.play_music("victory")

	_choice_box.visible = false
	_ending_buttons_box.visible = true

	var money: int = gs.currency if gs else 0
	var lvl: int = gs.level if gs else 1
	var kills: int = gs.zombies_killed if gs else 0
	var done_q: int = gs.get_completed_side_quests_count() if (gs and gs.has_method("get_completed_side_quests_count")) else 0
	var endings_cnt: int = gs.unlocked_endings.size() if gs else 1

	match ending_id:
		"secret":
			_title_label.text = "СЕКРЕТНАЯ ЛУЧШАЯ КОНЦОВКА: ПОЛНАЯ ЭВАКУАЦИЯ"
			_title_label.add_theme_color_override("font_color", Color(0.42, 1.0, 0.88))
			_set_panel_border(Color(0.32, 0.95, 0.82, 1.0))
			_summary_label.text = "Запустив уличный эвакуационный автобус и выйдя на связь со спасателями по рации, вы вывезли из кампуса всех выживших — Антона, Лену, Михалыча, Вову, Люду, Максима, Сергея, Соколова и Врача! Штамм локализован, а ваш подвиг вошёл в историю университета!"
		"true":
			_title_label.text = "ИСТИННАЯ КОНЦОВКА: СПАСЕНИЕ КОРПУСА"
			_title_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.68))
			_set_panel_border(Color(0.35, 0.92, 0.55, 1.0))
			_summary_label.text = "С заверенным бланком Врача, собранными архивами и прикрытием друзей вы открыли главный шлюз! Антон, Лена, Михалыч, Вова, Люда и Врач благополучно эвакуированы, а всему курсу поставлен зачёт автоматом!"
		"dark":
			_title_label.text = "КОМПРОМИССНАЯ КОНЦОВКА: ЦЕНА ДИПЛОМА"
			_title_label.add_theme_color_override("font_color", Color(0.95, 0.35, 0.55))
			_set_panel_border(Color(0.88, 0.22, 0.45, 1.0))
			_summary_label.text = "Вы сожгли журналы заражения и поставили себе печать «Сессия сдана» печатью деканата, тихо выбравшись через служебный ход. Корпус намертво запечатан снаружи вместе со всеми, кто остался в коридоре."
		_:
			_title_label.text = "СТАНДАРТНАЯ КОНЦОВКА: ОДИНОЧНЫЙ ПРОРЫВ"
			_title_label.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
			_set_panel_border(Color(0.35, 0.72, 0.95, 1.0))
			_summary_label.text = "Вы вырвались из охваченного зомби корпуса с Ключом выхода и пережили ночную пересдачу! Выжившие внутри всё ещё ждут спасателей, а вам предстоит закрыть оставшиеся хвосты позже."

	_summary_label.text += "\n\nУровень: %d  |  Зомби: %d  |  Квесты: %d  |  Талоны: %d ₽\nОткрыто концовок: %d / 4" % [
		lvl, kills, done_q, money, endings_cnt
	]
	if _restart_btn:
		_restart_btn.grab_focus.call_deferred()

func _set_panel_border(col: Color) -> void:
	if not _panel:
		return
	var st: StyleBoxFlat = _panel.get_theme_stylebox("panel") as StyleBoxFlat
	if st:
		st.border_color = col

func _on_restart_pressed() -> void:
	_cutscene_active = false
	hide()
	get_tree().paused = false
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("reset_new_game"):
		gs.reset_new_game()
	if ResourceLoader.exists("res://scenes/levels/dormitory.tscn"):
		get_tree().change_scene_to_file("res://scenes/levels/dormitory.tscn")

func _on_load_pressed() -> void:
	if _slots_menu == null or not is_instance_valid(_slots_menu):
		_slots_menu = SLOTS_MENU_SCENE.instantiate()
		add_child(_slots_menu)
	if _slots_menu and "pause_while_open" in _slots_menu:
		_slots_menu.pause_while_open = false
	if _slots_menu and _slots_menu.has_method("open_load_menu"):
		_slots_menu.open_load_menu()

func _on_menu_pressed() -> void:
	_cutscene_active = false
	hide()
	get_tree().paused = false
	var hud: Node = get_node_or_null("/root/PlayerHud")
	if hud:
		hud.hide()
	if ResourceLoader.exists("res://scenes/ui/main_menu.tscn"):
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
