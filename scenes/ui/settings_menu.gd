extends CanvasLayer

var _music_slider: HSlider
var _sfx_slider: HSlider
var _music_val_label: Label
var _sfx_val_label: Label
var _was_paused: bool = false

func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	hide()

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.65)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 290)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.1, 0.14, 0.96)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.75, 0.18, 0.2, 0.95)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "НАСТРОЙКИ ЗВУКА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	vbox.add_child(title)

	var music_row := HBoxContainer.new()
	vbox.add_child(music_row)
	var music_lbl := Label.new()
	music_lbl.text = "Громкость музыки"
	music_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_lbl.add_theme_font_size_override("font_size", 16)
	music_row.add_child(music_lbl)
	_music_val_label = Label.new()
	_music_val_label.text = "75%"
	_music_val_label.add_theme_font_size_override("font_size", 16)
	music_row.add_child(_music_val_label)

	_music_slider = HSlider.new()
	_music_slider.min_value = 0.0
	_music_slider.max_value = 1.0
	_music_slider.step = 0.01
	_music_slider.value_changed.connect(_on_music_changed)
	vbox.add_child(_music_slider)

	var sfx_row := HBoxContainer.new()
	vbox.add_child(sfx_row)
	var sfx_lbl := Label.new()
	sfx_lbl.text = "Громкость эффектов (SFX)"
	sfx_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_lbl.add_theme_font_size_override("font_size", 16)
	sfx_row.add_child(sfx_lbl)
	_sfx_val_label = Label.new()
	_sfx_val_label.text = "85%"
	_sfx_val_label.add_theme_font_size_override("font_size", 16)
	sfx_row.add_child(_sfx_val_label)

	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 1.0
	_sfx_slider.step = 0.01
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	vbox.add_child(_sfx_slider)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	var close_btn := Button.new()
	close_btn.text = "Готово"
	close_btn.custom_minimum_size = Vector2(0, 42)
	close_btn.pressed.connect(close_settings)
	vbox.add_child(close_btn)

func open_settings() -> void:
	_was_paused = get_tree().paused
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio:
		_music_slider.set_value_no_signal(audio.get_music_volume())
		_sfx_slider.set_value_no_signal(audio.get_sfx_volume())
		_music_val_label.text = "%d%%" % int(round(audio.get_music_volume() * 100.0))
		_sfx_val_label.text = "%d%%" % int(round(audio.get_sfx_volume() * 100.0))
	show()

func close_settings() -> void:
	hide()
	get_tree().paused = _was_paused

func _on_music_changed(val: float) -> void:
	_music_val_label.text = "%d%%" % int(round(val * 100.0))
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("set_music_volume"):
		audio.set_music_volume(val)

func _on_sfx_changed(val: float) -> void:
	_sfx_val_label.text = "%d%%" % int(round(val * 100.0))
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("set_sfx_volume"):
		audio.set_sfx_volume(val)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_settings()
		get_viewport().set_input_as_handled()
