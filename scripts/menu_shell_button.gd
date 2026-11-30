extends Button

const GRAIN = preload("res://assets/Prototype2/hud/health_turtle.png")
const LETTERING = preload("res://assets/Prototype2/hud/marker_lettering.tres")
const LEAF_START := Vector2(14, -73)
# Each segment lists two Bézier handles in local space, then its endpoint.
const LEAF_CURVES := [
	[Vector2(64, -81), Vector2(119, -59), Vector2(138, -26)],
	[Vector2(143, -18), Vector2(136, -16), Vector2(116, -5)],
	[Vector2(129, -8), Vector2(141, -16), Vector2(143, -5)],
	[Vector2(152, 22), Vector2(111, 61), Vector2(65, 73)],
	[Vector2(45, 78), Vector2(37, 81), Vector2(34, 57)],
	[Vector2(29, 65), Vector2(36, 77), Vector2(27, 78)],
	[Vector2(-18, 88), Vector2(-71, 74), Vector2(-101, 59)],
	[Vector2(-122, 46), Vector2(-88, 33), Vector2(-47, 14)],
	[Vector2(-73, 20), Vector2(-104, 38), Vector2(-125, 36)],
	[Vector2(-151, 37), Vector2(-147, 3), Vector2(-132, -23)],
	[Vector2(-128, -31), Vector2(-116, -25), Vector2(-104, -20)],
	[Vector2(-111, -26), Vector2(-133, -31), Vector2(-128, -40)],
	[Vector2(-103, -70), Vector2(-53, -81), Vector2(3, -75)],
	[Vector2(10, -74), Vector2(7, -62), Vector2(8, -56)],
	[Vector2(12, -61), Vector2(10, -72), Vector2(14, -73)],
]
const VEIN_ORIGIN := Vector2(-6, 15)
const VEIN_TIPS: Array[Vector2] = [
	Vector2(-111, -9), Vector2(-72, -45), Vector2(-24, -62),
	Vector2(29, -61), Vector2(73, -53), Vector2(112, -28),
	Vector2(119, 15), Vector2(96, 46), Vector2(58, 60),
	Vector2(5, 70), Vector2(-49, 55),
]
const EDGE_GLEAM: Array[Vector2] = [
	Vector2(-112, -40), Vector2(-94, -52), Vector2(-71, -62),
	Vector2(-48, -68), Vector2(-24, -71), Vector2(-1, -71),
]

@export var leaf_color := Color("#29834b")

var leaf_base := Node2D.new()
var leaf_face := Node2D.new()
var caption := Label.new()
var outline := PackedVector2Array()
var texture_points := PackedVector2Array()
var motion: Tween
var pointer_over := false
var holding := false
var was_disabled := false


func _ready() -> void:
	var curve := Curve2D.new()
	curve.bake_interval = 3.0
	curve.add_point(LEAF_START)
	var previous := LEAF_START
	for segment in LEAF_CURVES:
		var end: Vector2 = segment[2]
		curve.set_point_out(curve.point_count - 1, segment[0] - previous)
		curve.add_point(end, segment[1] - end)
		previous = end
	outline = curve.get_baked_points()
	outline.remove_at(outline.size() - 1)
	for point in outline:
		texture_points.append(Vector2(0.49, 0.45) + point / Vector2(1120.0, 568.0))

	leaf_base.draw.connect(_draw_base)
	leaf_face.draw.connect(_draw_face)
	add_child(leaf_base)
	leaf_base.add_child(leaf_face)
	leaf_face.add_child(caption)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var white_ink := LETTERING.duplicate() as ShaderMaterial
	white_ink.set_shader_parameter("deep_ink", Color("#dadce0"))
	white_ink.set_shader_parameter("teal_ink", Color("#f6f7f8"))
	white_ink.set_shader_parameter("light_ink", Color.WHITE)
	caption.material = white_ink
	caption.add_theme_font_override("font", get_theme_font("font"))

	resized.connect(_center_leaf)
	draw.connect(_sync_caption)
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	button_down.connect(_set_holding.bind(true))
	button_up.connect(_set_holding.bind(false))
	focus_entered.connect(leaf_face.queue_redraw)
	focus_exited.connect(leaf_face.queue_redraw)
	_center_leaf()
	_sync_caption()


func _center_leaf() -> void:
	leaf_base.position = size * 0.5
	caption.position = -size * 0.5 + Vector2(9.0, -3.0)
	caption.size = size


func _sync_caption() -> void:
	caption.text = text
	caption.modulate.a = 0.68 if disabled else 1.0
	var font_size := get_theme_font_size("font_size")
	if caption.get_theme_font_size("font_size") != font_size:
		caption.add_theme_font_size_override("font_size", font_size)
	if was_disabled != disabled:
		was_disabled = disabled
		_animate_face()


func _set_hovered(hovered: bool) -> void:
	pointer_over = hovered
	_animate_face()


func _set_holding(held: bool) -> void:
	holding = held
	_animate_face()


func _animate_face() -> void:
	if motion and motion.is_valid():
		motion.kill()
	var raised := pointer_over and not holding and not disabled
	var pressed := holding and not disabled
	var target_scale := Vector2.ONE * 1.13 if raised else Vector2.ONE
	var target_height := -10.0 if raised else (4.0 if pressed else 0.0)
	var duration := 0.10 if pressed else 0.24
	var curve := Tween.TRANS_BACK if raised else Tween.TRANS_QUAD
	motion = create_tween().set_parallel()
	motion.tween_property(leaf_face, "scale", target_scale, duration).set_trans(curve).set_ease(Tween.EASE_OUT)
	motion.tween_property(leaf_face, "position:y", target_height, duration).set_trans(curve).set_ease(Tween.EASE_OUT)
	leaf_face.queue_redraw()


func _draw_base() -> void:
	leaf_base.draw_set_transform(Vector2(1.0, 13.0), 0.0, Vector2(1.015, 1.0))
	leaf_base.draw_colored_polygon(outline, Color(0.01, 0.16, 0.15, 0.40))
	leaf_base.draw_set_transform(Vector2(0.0, 7.0))
	leaf_base.draw_colored_polygon(outline, Color("#114532"))


func _draw_face() -> void:
	var fill := leaf_color.lightened(0.13) if pointer_over and not holding and not disabled else leaf_color
	if has_focus():
		leaf_face.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.035, 1.06))
		leaf_face.draw_colored_polygon(outline, Color("#c7f2a9"))
	leaf_face.draw_set_transform(Vector2.ZERO)
	leaf_face.draw_colored_polygon(outline, fill.darkened(0.48))
	leaf_face.draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.975, 0.953))
	leaf_face.draw_colored_polygon(outline, fill.darkened(0.24))
	leaf_face.draw_set_transform(Vector2(0.0, -1.0), 0.0, Vector2(0.937, 0.891))
	leaf_face.draw_colored_polygon(outline, fill)
	leaf_face.draw_polygon(outline, PackedColorArray([Color(0.86, 1.0, 0.80, 0.27)]), texture_points, GRAIN)
	for tip in VEIN_TIPS:
		var vein := tip - VEIN_ORIGIN
		var cross := vein.normalized().orthogonal()
		var shoulder := VEIN_ORIGIN + vein * 0.45
		leaf_face.draw_colored_polygon(PackedVector2Array([
			VEIN_ORIGIN - cross * 3.0,
			shoulder - cross * 3.4,
			tip,
			shoulder + cross * 1.35,
			VEIN_ORIGIN + cross * 1.3,
		]), fill.lightened(0.24))
	leaf_face.draw_circle(VEIN_ORIGIN, 6.0, fill.lightened(0.24), true, -1.0, true)
	leaf_face.draw_set_transform(Vector2.ZERO)
	leaf_face.draw_polyline(PackedVector2Array(EDGE_GLEAM), fill.lightened(0.25), 2.2, true)
