extends CharacterBody2D

@export var speed: float = 135.0
@export var acceleration: float = 1500.0
@export var friction: float = 1200.0
@export var attack_damage: int = 15
@export var max_health: int = 100

var current_health: int
var can_attack: bool = true

@onready var hitbox: Area2D = $Hitbox
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	add_to_group("player")
	current_health = max_health
	hitbox.monitoring = false
	if Engine.has_singleton("SaveManager") or has_node("/root/SaveManager"):
		SaveManager.apply_pending_data(self)
	update_ui_health()

func _physics_process(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if input_dir != Vector2.ZERO:
		velocity = velocity.move_toward(input_dir * speed, acceleration * delta)

		var current_anim = "walk"

		if abs(input_dir.x) > abs(input_dir.y):
			current_anim = "walk_lr"
			if input_dir.x < 0:
				animated_sprite.flip_h = true
			else:
				animated_sprite.flip_h = false
		else:
			if input_dir.y < 0:
				current_anim = "walk_up"
			else:
				current_anim = "walk"

		if animated_sprite.animation != current_anim or not animated_sprite.is_playing():
			animated_sprite.play(current_anim)

	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
		if animated_sprite.is_playing():
			animated_sprite.stop()

	move_and_slide()

	if Input.is_action_just_pressed("attack_light") and can_attack:
		attack()

func attack() -> void:
	can_attack = false
	print("Удар!")

	hitbox.monitoring = true
	await get_tree().create_timer(0.1).timeout

	var bodies = hitbox.get_overlapping_bodies()
	for body in bodies:
		if body != self and body.has_method("take_damage"):
			body.take_damage(attack_damage)

	hitbox.monitoring = false
	await get_tree().create_timer(0.3).timeout
	can_attack = true

func take_damage(amount: int) -> void:
	current_health -= amount
	print("Игрок ранен! Здоровье: ", current_health)
	update_ui_health()

	if current_health <= 0:
		die()

func die() -> void:
	print("Игрок погиб!")
	# Вызываем экран смерти вместо перезапуска
	DeathScreen.show_death_screen()

func update_ui_health() -> void:
	# Находим интерфейс по группе "player_ui"
	var ui = get_tree().get_first_node_in_group("player_ui")
	
	# Если интерфейс найден — показываем его и передаем данные
	if ui != null and ui.has_method("update_health"):
		ui.show() # <--- ВОТ ЭТА СТРОКА покажет HUD, когда игрок появится
		ui.update_health(current_health, max_health)
