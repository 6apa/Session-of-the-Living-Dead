extends CharacterBody2D

@export var npc_name: String = "Врач"
@export_multiline var dialogue_text: String = "Слава богу, ты живой! Вирус распространяется. Найди аптечку в шкафу и принеси её мне. Только осторожно, тут полно ходячих..."

var player_in_range: bool = false

func _ready() -> void:
	# Соединяем сигналы зоны взаимодействия
	$InteractArea.body_entered.connect(_on_body_entered)
	$InteractArea.body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		print("[Подсказка] Нажмите E, чтобы поговорить с ", npc_name)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false

func _unhandled_input(event: InputEvent) -> void:
	# Если игрок рядом и нажал E
	if player_in_range and event.is_action_pressed("interact"):
		start_dialogue()

func start_dialogue() -> void:
	# Проверяем, что окно еще не открыто, чтобы не запускать его дважды
	if not DialogueUI.visible:
		DialogueUI.show_dialogue(npc_name, dialogue_text)
		get_viewport().set_input_as_handled()
