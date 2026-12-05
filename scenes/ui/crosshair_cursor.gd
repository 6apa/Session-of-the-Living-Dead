class_name CrosshairCursor
extends Control

const WeaponDataClass = preload("res://scenes/weapons/weapon_data.gd")

## Динамический курсор прицела при экипированном оружии.
## Для огнестрела показывает текущий разброс/отдачу и анимацию перезарядки,
## для холодного оружия — компактную метку клинка; без оружия возвращает системный курсор.

var _cursor_pos: Vector2 = Vector2.ZERO
var _cursor_hidden: bool = false
var _is_firearm: bool = false
var _is_reloading: bool = false
var _is_attacking: bool = false
var _mag_empty: bool = false
var _spread_deg: float = 0.0
var _bloom_deg: float = 0.0
var _accent_color: Color = Color(0.55, 0.95, 1.0, 0.95)
var _reload_phase: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 100
	visible = false

func _exit_tree() -> void:
	_restore_mouse_cursor()

func _restore_mouse_cursor() -> void:
	if _cursor_hidden:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_cursor_hidden = false

func _has_blocking_modal(tree: SceneTree) -> bool:
	var root: Node = tree.root
	if not is_instance_valid(root):
		return false
	for modal_name: String in ["DialogueUI", "ShopUI", "SettingsMenu", "VictoryScreen", "DeathScreen"]:
		var node: Node = root.get_node_or_null(modal_name)
		if is_instance_valid(node) and node is CanvasItem and (node as CanvasItem).visible:
			return true
		if is_instance_valid(node) and "visible" in node and bool(node.get("visible")):
			return true
	var phone: Node = tree.current_scene.get_node_or_null("PhoneMenu") if is_instance_valid(tree.current_scene) else null
	if is_instance_valid(phone) and "_is_open" in phone and bool(phone.get("_is_open")):
		return true
	return false

func _process(delta: float) -> void:
	var tree: SceneTree = get_tree() if is_inside_tree() else null
	var hud: CanvasLayer = get_parent() as CanvasLayer
	if tree == null or hud == null or not hud.visible or tree.paused or _has_blocking_modal(tree):
		_restore_mouse_cursor()
		if visible:
			visible = false
		return

	var gs: Node = get_node_or_null("/root/GameState")
	var player: Node = tree.get_first_node_in_group("player")
	if not is_instance_valid(gs) or not is_instance_valid(player):
		_restore_mouse_cursor()
		visible = false
		return

	if ("is_dead" in player and bool(player.get("is_dead"))) or gs.equipped_weapon == "fist":
		_restore_mouse_cursor()
		visible = false
		return

	if not _cursor_hidden:
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		_cursor_hidden = true

	var vp: Viewport = get_viewport()
	if vp:
		_cursor_pos = vp.get_mouse_position()

	var w_res: WeaponDataClass = gs.get_weapon_resource() if gs.has_method("get_weapon_resource") else null
	var w_data: Dictionary = gs.get_weapon_data() if gs.has_method("get_weapon_data") else {}
	_is_firearm = w_res.is_firearm if w_res else bool(w_data.get("is_firearm", false))
	_spread_deg = w_res.spread_deg if w_res else float(w_data.get("spread_deg", 0.0))
	_accent_color = w_res.color if w_res else Color(0.55, 0.95, 1.0, 0.95)
	_bloom_deg = float(player.get("_gun_bloom_deg")) if "_gun_bloom_deg" in player else 0.0
	_is_reloading = bool(player.get("is_reloading")) if "is_reloading" in player else false
	_is_attacking = bool(player.get("is_attacking")) if "is_attacking" in player else false
	_mag_empty = _is_firearm and gs.has_method("get_mag_ammo") and gs.get_mag_ammo(gs.equipped_weapon) <= 0

	if _is_reloading:
		_reload_phase = fmod(_reload_phase + delta * 6.5, TAU)

	visible = true
	queue_redraw()

func _draw() -> void:
	var c: Vector2 = _cursor_pos
	var outline := Color(0.04, 0.05, 0.08, 0.9)

	if _is_firearm:
		var gap: float = clampf(6.0 + (_spread_deg + _bloom_deg) * 0.42, 6.0, 32.0)
		var tick_len: float = 8.0
		var main_col: Color = Color(1.0, 0.36, 0.28, 0.96) if (_mag_empty or _is_reloading) else Color(0.62, 0.96, 1.0, 0.96)
		if _bloom_deg > 1.5 and not _mag_empty and not _is_reloading:
			main_col = Color(1.0, 0.88, 0.42, 0.96)

		var dirs: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]
		for d: Vector2 in dirs:
			var p1: Vector2 = c + d * gap
			var p2: Vector2 = c + d * (gap + tick_len)
			draw_line(p1, p2, outline, 4.0, true)
			draw_line(p1, p2, main_col, 2.0, true)

		draw_circle(c, 3.0, outline)
		draw_circle(c, 1.8, main_col)

		if _is_reloading:
			draw_arc(c, gap + 4.0, _reload_phase, _reload_phase + PI * 1.35, 16, Color(1.0, 0.82, 0.32, 0.92), 2.2, true)
	else:
		var r: float = 11.0 if _is_attacking else 8.0
		var col: Color = _accent_color.lightened(0.28)
		col.a = 0.94
		var pts := PackedVector2Array([
			c + Vector2(0, -r),
			c + Vector2(r, 0),
			c + Vector2(0, r),
			c + Vector2(-r, 0),
			c + Vector2(0, -r)
		])
		draw_polyline(pts, outline, 3.6, true)
		draw_polyline(pts, col, 1.7, true)
		draw_circle(c, 2.6, outline)
		draw_circle(c, 1.5, col)
