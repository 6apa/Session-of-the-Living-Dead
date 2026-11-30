extends CanvasLayer

enum Mode { SAVE, LOAD }

@export var current_mode: Mode = Mode.SAVE
@export var pause_while_open: bool = true

var _title_label: Label
var _status_label: Label
var _slots_list: VBoxContainer
var _close_button: Button
var _confirm_dialog: ConfirmationDialog
var _pending_delete_slot: int = -1
var _was_paused_before: bool = false

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()

func _build_ui() -> void:
	for child: Node in get_children():
		child.queue_free()

	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.65)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 320)
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_status_label)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_slots_list = VBoxContainer.new()
	_slots_list.name = "SlotsList"
	_slots_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_slots_list)

	_close_button = Button.new()
	_close_button.name = "CloseButton"
	_close_button.custom_minimum_size = Vector2(0, 36)
	_close_button.text = "Закрыть"
	_close_button.pressed.connect(close_menu)
	vbox.add_child(_close_button)

	_confirm_dialog = ConfirmationDialog.new()
	_confirm_dialog.title = "Подтверждение удаления"
	_confirm_dialog.ok_button_text = "Да, удалить"
	_confirm_dialog.cancel_button_text = "Отмена"
	_confirm_dialog.confirmed.connect(_on_delete_confirmed)
	add_child(_confirm_dialog)

func open_save_menu() -> void:
	current_mode = Mode.SAVE
	_open()

func open_load_menu() -> void:
	current_mode = Mode.LOAD
	_open()

func _open() -> void:
	_was_paused_before = get_tree().paused
	if pause_while_open:
		get_tree().paused = true
	visible = true
	_title_label.text = "СОХРАНЕНИЕ ИГРЫ" if current_mode == Mode.SAVE else "ЗАГРУЗКА ИГРЫ"
	_status_label.text = "Выберите слот для записи" if current_mode == Mode.SAVE else "Выберите слот для загрузки"
	_rebuild_slots()

func close_menu() -> void:
	visible = false
	if pause_while_open:
		get_tree().paused = _was_paused_before

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_menu()
		get_viewport().set_input_as_handled()

func _rebuild_slots() -> void:
	for child: Node in _slots_list.get_children():
		child.queue_free()

	for slot: int in range(1, SaveManager.SLOT_COUNT + 1):
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_slots_list.add_child(row)

		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0, 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT

		var info: Dictionary = SaveManager.get_slot_info(slot)
		if info.is_empty():
			btn.text = "  Слот %d — [ Пусто ]" % slot
			btn.disabled = (current_mode == Mode.LOAD)
		else:
			var ts: String = str(info.get("timestamp", ""))
			var scene_name: String = str(info.get("scene_name", "Медблок"))
			btn.text = "  Слот %d — %s (%s)" % [slot, scene_name, ts]
			btn.disabled = false

		btn.pressed.connect(_on_slot_pressed.bind(slot))
		row.add_child(btn)

		if not info.is_empty():
			var del_btn: Button = Button.new()
			del_btn.custom_minimum_size = Vector2(42, 38)
			del_btn.text = "✕"
			del_btn.tooltip_text = "Удалить сохранение"
			del_btn.pressed.connect(_on_delete_requested.bind(slot))
			row.add_child(del_btn)

func _on_slot_pressed(slot: int) -> void:
	if current_mode == Mode.SAVE:
		if SaveManager.save_to_slot(slot):
			_status_label.text = "✓ Сохранено в слот %d!" % slot
			_rebuild_slots()
		else:
			_status_label.text = "Ошибка сохранения!"
	else:
		if SaveManager.load_from_slot(slot):
			close_menu()
		else:
			_status_label.text = "Не удалось загрузить слот %d" % slot

func _on_delete_requested(slot: int) -> void:
	_pending_delete_slot = slot
	_confirm_dialog.dialog_text = "Вы точно хотите удалить сохранение из слота %d?\nЭто действие нельзя отменить." % slot
	_confirm_dialog.popup_centered()

func _on_delete_confirmed() -> void:
	if _pending_delete_slot <= 0:
		return
	if SaveManager.delete_slot(_pending_delete_slot):
		_status_label.text = "Слот %d удалён" % _pending_delete_slot
		_rebuild_slots()
	else:
		_status_label.text = "Не удалось удалить слот %d" % _pending_delete_slot
	_pending_delete_slot = -1
	
	
