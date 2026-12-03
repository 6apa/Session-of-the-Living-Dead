extends CanvasLayer

func _ready() -> void:
	hide() # Прячем экран при старте игры

func show_death_screen() -> void:
	show()
	get_tree().paused = true # Ставим игру на паузу

func _on_restart_button_pressed() -> void:
	hide() # Обязательно прячем экран смерти
	get_tree().paused = false # Снимаем паузу
	get_tree().reload_current_scene() # Перезапускаем текущую комнату

func _on_quit_button_pressed() -> void:
	hide() # Обязательно прячем экран смерти
	get_tree().paused = false # Снимаем паузу
	
	# Переходим в главное меню (замени путь, если у тебя меню называется иначе)
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
