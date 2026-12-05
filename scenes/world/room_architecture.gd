extends Node2D

## Отображение сгенерированных и стилизованных фоновых текстур для новых локаций
## (Ауд. 202, Ауд. 204, Подвал / Электрощитовая, Улица).

const TEX_CHEM_202: Texture2D = preload("res://assets/locations/lecture_room_202_bg.png")
const TEX_STUDY_204: Texture2D = preload("res://assets/locations/lecture_room_204_bg.png")
const TEX_BASEMENT: Texture2D = preload("res://assets/locations/basement_power_bg.png")
const TEX_STREET: Texture2D = preload("res://assets/locations/street_bg.png")

@export_enum("classroom_chem", "classroom_study", "basement", "street") var room_style: String = "classroom_chem"

func _ready() -> void:
	z_index = -10
	_build_room_bg()

func _build_room_bg() -> void:
	var spr := Sprite2D.new()
	spr.name = "GeneratedRoomBg"
	spr.z_index = -10
	match room_style:
		"classroom_chem":
			spr.texture = TEX_CHEM_202
			spr.position = Vector2(0, 62)
			spr.scale = Vector2(0.88, 0.88)
		"classroom_study":
			spr.texture = TEX_STUDY_204
			spr.position = Vector2(0, 62)
			spr.scale = Vector2(0.88, 0.88)
		"basement":
			spr.texture = TEX_BASEMENT
			spr.position = Vector2(0, 62)
			spr.scale = Vector2(1.0, 0.96)
		"street":
			spr.texture = TEX_STREET
			spr.position = Vector2(0, 64)
			spr.scale = Vector2(1.0, 1.0)
	add_child(spr)
