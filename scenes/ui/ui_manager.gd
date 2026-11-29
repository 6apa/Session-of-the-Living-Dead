extends CanvasLayer

@onready var health_bar: AnimatedSprite2D = $HealthBar
@onready var health_text: Label = $HealthText

func _ready() -> void:
	# Эта проверка поможет нам понять, видит ли скрипт ноды
	if health_bar == null:
		print("ОШИБКА: Скрипт не нашел ноду HealthBar! Проверьте имя.")
	else:
		print("УСПЕХ: Нода HealthBar найдена!")
		
	if health_text == null:
		print("ОШИБКА: Скрипт не нашел ноду HealthText! Проверьте имя.")
	else:
		print("УСПЕХ: Нода HealthText найдена!")

# Эта функция вызывается из скрипта игрока
func update_health(current_hp: int, max_hp: int) -> void:
	if health_bar == null:
		return # Если ноды нет, ничего не делаем, чтобы игра не вылетала
		
	# Вычисляем кадр (от 0 до 7) в зависимости от процента здоровья
	var frame_index = int((1.0 - (float(current_hp) / float(max_hp))) * 7)
	frame_index = clamp(frame_index, 0, 7)
	
	# Меняем кадр
	health_bar.frame = frame_index
	health_bar.set_frame_and_progress(frame_index, 0.0)
	
	# Меняем текст
	if health_text != null:
		health_text.text = str(current_hp) + " / " + str(max_hp)
