class_name EnemyHealthBar
extends Node2D

## Стильный индикатор здоровья врага с плавным бело-красным шлейфом урона (damage trail).
## Появляется только при получении урона или при наведении курсора.

@export var bar_width: float = 48.0
@export var bar_height: float = 6.0
@export var auto_hide_delay: float = 4.2

var _ratio: float = 1.0
var _trail_ratio: float = 1.0
var _trail_wait: float = 0.0
var _visible_timer: float = 0.0
var _is_hovered: bool = false
var _was_damaged: bool = false

func _ready() -> void:
	z_index = 22
	z_as_relative = false
	modulate.a = 0.0
	visible = false

func set_health(current_hp: float, max_hp: float, show_on_damage: bool = true) -> void:
	var new_ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	if new_ratio < _ratio - 0.001:
		_was_damaged = true
		_trail_wait = 0.22
		if show_on_damage:
			_visible_timer = auto_hide_delay
	elif new_ratio > _ratio:
		_trail_ratio = new_ratio
	_ratio = new_ratio
	if current_hp <= 0.0:
		_visible_timer = 0.35
	queue_redraw()

func set_hovered(hovered: bool) -> void:
	if _is_hovered != hovered:
		_is_hovered = hovered
		queue_redraw()

func _process(delta: float) -> void:
	var dirty: bool = false
	if _trail_ratio > _ratio:
		if _trail_wait > 0.0:
			_trail_wait -= delta
		else:
			_trail_ratio = move_toward(_trail_ratio, _ratio, delta * 0.95)
			dirty = true

	if _visible_timer > 0.0:
		_visible_timer -= delta

	var should_show: bool = _is_hovered or _visible_timer > 0.0 or (_was_damaged and _trail_ratio > _ratio + 0.01)
	var target_alpha: float = 1.0 if should_show else 0.0
	if not is_equal_approx(modulate.a, target_alpha):
		modulate.a = move_toward(modulate.a, target_alpha, delta * (9.0 if should_show else 4.0))
		visible = modulate.a > 0.02
		dirty = true
	else:
		visible = modulate.a > 0.02

	if dirty and visible:
		queue_redraw()

func _draw() -> void:
	var half_w: float = bar_width * 0.5
	var bg_rect := Rect2(-half_w - 1.5, -bar_height * 0.5 - 1.5, bar_width + 3.0, bar_height + 3.0)
	var inner_rect := Rect2(-half_w, -bar_height * 0.5, bar_width, bar_height)

	# Тёмная подложка и аккуратная рамка
	draw_rect(bg_rect, Color(0.04, 0.04, 0.06, 0.92), true)
	draw_rect(inner_rect, Color(0.16, 0.06, 0.07, 0.95), true)

	# Шлейф потерянного урона (бело-оранжевый/красный)
	if _trail_ratio > _ratio:
		var trail_w: float = bar_width * _trail_ratio
		draw_rect(Rect2(-half_w, -bar_height * 0.5, trail_w, bar_height), Color(1.0, 0.88, 0.82, 0.95), true)

	# Основное заполнение HP
	if _ratio > 0.0:
		var fill_w: float = bar_width * _ratio
		var col: Color = Color(0.92, 0.16, 0.18, 1.0)
		if _ratio > 0.6:
			col = Color(0.88, 0.22, 0.22, 1.0)
		elif _ratio < 0.28:
			col = Color(1.0, 0.34, 0.14, 1.0)
		draw_rect(Rect2(-half_w, -bar_height * 0.5, fill_w, bar_height), col, true)

	draw_rect(bg_rect, Color(0.75, 0.78, 0.85, 0.55), false, 1.0)
