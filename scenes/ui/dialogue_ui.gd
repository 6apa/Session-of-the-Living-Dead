extends CanvasLayer

@onready var name_label: Label = get_node_or_null("Panel/NameLabel")
@onready var text_label: Label = get_node_or_null("Panel/TextLabel")
@onready var panel: Control = get_node_or_null("Panel")

var can_close: bool = false
var _show_epoch: int = 0
var _backdrop: Control
var _close_btn: Button
var _hint_label: Label

func _ready() -> void:
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_convenience_controls()
	hide()

func _build_convenience_controls() -> void:
	_backdrop = get_node_or_null("ClickBackdrop") as Control
	if _backdrop == null:
		_backdrop = ColorRect.new()
		_backdrop.name = "ClickBackdrop"
		(_backdrop as ColorRect).color = Color(0.0, 0.0, 0.0, 0.28)
		_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(_backdrop)
		move_child(_backdrop, 0)
		_backdrop.gui_input.connect(_on_backdrop_gui_input)

	if panel:
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		_close_btn = panel.get_node_or_null("CloseButton") as Button
		if _close_btn == null:
			_close_btn = Button.new()
			_close_btn.name = "CloseButton"
			_close_btn.text = "✕ Закрыть"
			_close_btn.anchor_left = 1.0
			_close_btn.anchor_right = 1.0
			_close_btn.offset_left = -138.0
			_close_btn.offset_top = 10.0
			_close_btn.offset_right = -16.0
			_close_btn.offset_bottom = 42.0
			_close_btn.pressed.connect(_on_close_button_pressed)
			panel.add_child(_close_btn)

		_hint_label = panel.get_node_or_null("HintLabel") as Label
		if _hint_label == null:
			_hint_label = Label.new()
			_hint_label.name = "HintLabel"
			_hint_label.text = "[E / Esc / Клик вне окна — продолжить]"
			_hint_label.anchor_left = 1.0
			_hint_label.anchor_right = 1.0
			_hint_label.anchor_top = 1.0
			_hint_label.anchor_bottom = 1.0
			_hint_label.offset_left = -360.0
			_hint_label.offset_top = -28.0
			_hint_label.offset_right = -16.0
			_hint_label.offset_bottom = -6.0
			_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_hint_label.add_theme_font_size_override("font_size", 13)
			_hint_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92, 0.85))
			panel.add_child(_hint_label)

func show_dialogue(npc_name: String, text: String) -> void:
	_show_epoch += 1
	var epoch: int = _show_epoch
	if name_label:
		name_label.text = npc_name
	if text_label:
		text_label.text = text
	show()
	get_tree().paused = true

	can_close = false
	await get_tree().create_timer(0.22, true, false, true).timeout
	if is_inside_tree() and epoch == _show_epoch:
		can_close = true

func hide_dialogue() -> void:
	if not visible:
		return
	_show_epoch += 1
	can_close = false
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("block_player_attack"):
		gs.block_player_attack(0.26)
	hide()
	get_tree().paused = false

func _on_close_button_pressed() -> void:
	if can_close:
		hide_dialogue()
		get_viewport().set_input_as_handled()

func _on_backdrop_gui_input(event: InputEvent) -> void:
	if not visible or not can_close:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		hide_dialogue()
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if not visible or not can_close:
		return
	var is_esc: bool = event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or is_esc:
		hide_dialogue()
		get_viewport().set_input_as_handled()
