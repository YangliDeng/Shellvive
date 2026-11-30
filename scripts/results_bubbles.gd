extends Node2D

const BubbleTransition = preload("res://scripts/bubble_transition.gd")
const BUBBLE_ART = preload("res://assets/Prototype2/hud/bubble_transition.png")
const BUBBLE_INK = preload("res://assets/Prototype2/hud/bubble_ink.tres")
# Horizontal lane, starting progress, travel time, and diameter as a fraction of screen height.
const DRIFTS: Array[Vector4] = [
	Vector4(0.07, 0.25, 9.8, 0.086), Vector4(0.18, 0.46, 13.4, 0.048),
	Vector4(0.22, 0.80, 8.6, 0.110), Vector4(0.11, 0.74, 16.0, 0.034),
	Vector4(0.28, 0.21, 11.8, 0.053), Vector4(0.04, 0.56, 10.1, 0.052),
	Vector4(0.17, 0.08, 7.5, 0.038), Vector4(0.31, 0.67, 14.7, 0.065),
	Vector4(0.95, 0.23, 11.3, 0.112), Vector4(0.84, 0.85, 8.4, 0.076),
	Vector4(0.90, 0.56, 15.7, 0.047), Vector4(0.76, 0.39, 10.9, 0.092),
	Vector4(0.82, 0.12, 12.2, 0.037), Vector4(0.97, 0.80, 8.0, 0.038),
	Vector4(0.70, 0.71, 13.7, 0.057), Vector4(0.53, 0.09, 11.1, 0.044),
	Vector4(0.47, 0.93, 9.6, 0.066),
]

var bubbles: Array[Polygon2D] = []
var elapsed := 0.0


func _ready() -> void:
	var periwinkle_ink := BUBBLE_INK.duplicate() as ShaderMaterial
	periwinkle_ink.set_shader_parameter(&"periwinkle", 1.0)
	for index in range(DRIFTS.size()):
		var art_index := index % BubbleTransition.BUBBLE_SHAPES.size()
		var shape_index := BubbleTransition.BUBBLE_SHAPES[art_index]
		var outline := PackedVector2Array(BubbleTransition.BUBBLE_OUTLINES[shape_index])
		var bounds := Rect2(outline[0], Vector2.ZERO)
		for point in outline:
			bounds = bounds.expand(point)
		var shape := PackedVector2Array()
		for point in outline:
			shape.append((point - bounds.get_center()) / bounds.size.y)
		var bubble := Polygon2D.new()
		bubble.texture = BUBBLE_ART
		bubble.uv = outline
		bubble.polygon = shape
		bubble.antialiased = true
		bubble.material = periwinkle_ink if art_index in BubbleTransition.PERIWINKLE_BUBBLES else BUBBLE_INK
		add_child(bubble)
		bubbles.append(bubble)
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()


func _sync_visibility() -> void:
	set_process(is_visible_in_tree())
	if is_processing():
		_process(0.0)


func _process(delta: float) -> void:
	elapsed += delta
	var screen := get_viewport_rect().size
	for index in range(bubbles.size()):
		var path := DRIFTS[index]
		var phase := fposmod(path.y + elapsed / path.z, 1.0)
		var diameter := screen.y * path.w
		var margin := diameter * 0.7
		var sway := sin(phase * TAU * 2.0 + index * 1.75)
		var stretch := cos(phase * TAU * 3.0 + index) * 0.065
		var bubble := bubbles[index]
		bubble.position = Vector2(screen.x * path.x + sway * diameter * 0.62, lerpf(screen.y + margin, -margin, phase))
		bubble.scale = Vector2(1.0 + stretch, 1.0 - stretch) * diameter
		bubble.rotation = sway * 0.13
