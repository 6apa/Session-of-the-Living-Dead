extends Node2D

## Визуальная сборка Длинного коридора в стиле Медпункта:
## масштаб 0.62 выравнивает высоту стен и дверей под рост персонажей,
## убирает стыки крыльев и оформляет южные проходы и таблички.

const TEX_WEST: Texture2D = preload("res://assets/locations/corridor_med_west.png")
const TEX_CENTER: Texture2D = preload("res://assets/locations/corridor_med_center.png")
const TEX_EAST: Texture2D = preload("res://assets/locations/corridor_med_east.png")

const WING_SCALE: float = 0.62
const WING_W: float = 1152.0 * WING_SCALE  # 714.24 px на крыло, всего 2142.72 px
const WING_Y: float = -76.0
const HALF_W: float = WING_W * 1.5         # 1071.36 px

const SOUTH_DOORS := [
	{"x": -620.0, "label": "АУД. 202", "col": Color(0.38, 0.78, 0.72)},
	{"x": -200.0, "label": "ПОДВАЛ", "col": Color(0.88, 0.36, 0.28)},
	{"x": 220.0, "label": "УЛИЦА (ВЫХОД)", "col": Color(0.42, 0.88, 0.62)},
	{"x": 640.0, "label": "АУД. 204", "col": Color(0.45, 0.72, 0.92)}
]

func _ready() -> void:
	z_index = -10
	_build_wing_sprites()
	_build_sign_labels()
	queue_redraw()

func _build_wing_sprites() -> void:
	var wings: Array = [
		[-WING_W, TEX_WEST],
		[0.0, TEX_CENTER],
		[WING_W, TEX_EAST]
	]
	for entry: Array in wings:
		var spr := Sprite2D.new()
		spr.texture = entry[1] as Texture2D
		spr.position = Vector2(float(entry[0]), WING_Y)
		spr.scale = Vector2(WING_SCALE, WING_SCALE)
		spr.z_index = -10
		add_child(spr)

func _build_sign_labels() -> void:
	for info: Dictionary in SOUTH_DOORS:
		var lbl := Label.new()
		lbl.text = str(info["label"])
		lbl.position = Vector2(float(info["x"]) - 68.0, 221.0)
		lbl.size = Vector2(136, 22)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", (info["col"] as Color).lightened(0.32))
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 3)
		add_child(lbl)

func _draw() -> void:
	var total_w: float = WING_W * 3.0
	var seam_x: float = WING_W * 0.5  # 357.12 px

	# Бесшовное продолжение пола от нижней кромки текстур (Y=122) до южного борта (Y=218)
	draw_rect(Rect2(-HALF_W, 122.0, WING_W, 98.0), Color(0.285, 0.282, 0.224, 1.0), true)
	draw_rect(Rect2(-seam_x, 122.0, WING_W, 98.0), Color(0.257, 0.239, 0.196, 1.0), true)
	draw_rect(Rect2(seam_x, 122.0, WING_W, 98.0), Color(0.285, 0.282, 0.224, 1.0), true)
	# Мягкий градиент тени к южной стене
	draw_rect(Rect2(-HALF_W, 198.0, total_w, 22.0), Color(0.06, 0.06, 0.05, 0.28), true)
	# Южная стена-борт
	draw_rect(Rect2(-HALF_W, 218.0, total_w, 34.0), Color(0.11, 0.12, 0.14, 1.0), true)
	draw_line(Vector2(-HALF_W, 218.0), Vector2(HALF_W, 218.0), Color(0.05, 0.06, 0.07, 1.0), 3.0)

	# Вертикальные медицинские колонны на стыках крыльев (x = -357.12, +357.12)
	for px: float in [-seam_x, seam_x]:
		draw_rect(Rect2(px - 11.0, -277.0, 22.0, 240.0), Color(0.16, 0.22, 0.25, 1.0), true)
		draw_rect(Rect2(px - 11.0, -277.0, 22.0, 240.0), Color(0.07, 0.08, 0.10, 1.0), false, 2.0)
		draw_rect(Rect2(px - 8.0, -46.0, 16.0, 10.0), Color(0.11, 0.13, 0.15, 1.0), true)
		# Тонкая напольная направляющая на стыке для чистого перехода оттенков пола
		draw_line(Vector2(px, -37.0), Vector2(px, 218.0), Color(0.12, 0.13, 0.12, 0.35), 2.0)

	# Торцевые кромки запад / восток
	draw_rect(Rect2(-HALF_W - 18.0, -280.0, 20.0, 532.0), Color(0.07, 0.08, 0.10, 1.0), true)
	draw_rect(Rect2(HALF_W - 2.0, -280.0, 20.0, 532.0), Color(0.07, 0.08, 0.10, 1.0), true)

	# Южные дверные проёмы и коврики
	for info: Dictionary in SOUTH_DOORS:
		var dx: float = float(info["x"])
		draw_rect(Rect2(dx - 34.0, 208.0, 68.0, 32.0), Color(0.16, 0.14, 0.12, 1.0), true)
		draw_rect(Rect2(dx - 26.0, 215.0, 52.0, 22.0), Color(0.04, 0.05, 0.07, 1.0), true)
		draw_rect(Rect2(dx - 32.0, 190.0, 64.0, 16.0), Color(0.10, 0.11, 0.13, 0.85), true)
