extends CanvasLayer

@onready var name_label: Label = $Panel/NameLabel
@onready var text_label: Label = $Panel/TextLabel

var can_close: bool = false

func _ready() -> void:
	hide() # Прячем окно при старте игры

func show_dialogue(npc_name: String, text: String) -> void:
	name_label.text = npc_name
	text_label.text = text
	show() # Показываем окно
	get_tree().paused = true # Ставим игру на паузу, чтобы зомби не кусали
	
	# Запрещаем закрывать окно первые 0.3 секунды, чтобы нажатие E не закрыло его сразу же
	can_close = false
	await get_tree().create_timer(0.3).timeout
	can_close = true

func hide_dialogue() -> void:
	hide()
	get_tree().paused = false # Снимаем паузу

func _input(event: InputEvent) -> void:
	# Если окно открыто, прошло время и нажата E (или Пробел) — закрываем
	if visible and can_close and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		hide_dialogue()
		get_viewport().set_input_as_handled() # Съедаем клик, чтобы он не сработал дважды
