extends CanvasLayer

var _reason_label: Label = null

func _ready() -> void:
	hide() # Прячем экран при старте игры

func show_death_screen(reason_text: String = "") -> void:
	var hud: Node = get_node_or_null("/root/PlayerHud")
	if hud and hud.has_method("hide_boss_bar"):
		hud.hide_boss_bar()
	if not reason_text.is_empty():
		_ensure_reason_label()
		_reason_label.text = reason_text
		_reason_label.visible = true
	elif is_instance_valid(_reason_label):
		_reason_label.visible = false
	show()
	get_tree().paused = true # Ставим игру на паузу

func _ensure_reason_label() -> void:
	if is_instance_valid(_reason_label):
		return
	_reason_label = Label.new()
	_reason_label.name = "DeathReasonLabel"
	_reason_label.anchor_left = 0.1
	_reason_label.anchor_right = 0.9
	_reason_label.anchor_top = 0.12
	_reason_label.anchor_bottom = 0.24
	_reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reason_label.add_theme_font_size_override("font_size", 28)
	_reason_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.45))
	_reason_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_reason_label.add_theme_constant_override("outline_size", 5)
	add_child(_reason_label)

func _on_restart_button_pressed() -> void:
	hide() # Обязательно прячем экран смерти
	get_tree().paused = false # Снимаем паузу
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("reset_new_game"):
		gs.reset_new_game()
	if ResourceLoader.exists("res://scenes/levels/dormitory.tscn"):
		get_tree().change_scene_to_file("res://scenes/levels/dormitory.tscn")
	else:
		get_tree().reload_current_scene()

func _on_quit_button_pressed() -> void:
	hide() # Обязательно прячем экран смерти
	get_tree().paused = false # Снимаем паузу
	var hud: Node = get_node_or_null("/root/PlayerHud")
	if hud:
		hud.hide()
		if hud.has_method("hide_boss_bar"):
			hud.hide_boss_bar()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
