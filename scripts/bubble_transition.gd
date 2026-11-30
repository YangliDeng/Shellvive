extends CanvasLayer

signal scene_change_failed(error: Error)

const COVER_TIME := 0.62
const REVEAL_TIME := 0.68
const COVER_GRID := Vector2i(4, 3)
# Each outline follows one whole bubble in the original marker artwork.
const BUBBLE_OUTLINES: Array[Array] = [
	[
		Vector2(752, 350), Vector2(745, 387), Vector2(732, 423), Vector2(714, 455),
		Vector2(692, 484), Vector2(667, 509), Vector2(636, 527), Vector2(607, 544),
		Vector2(576, 559), Vector2(543, 572), Vector2(508, 576), Vector2(472, 577),
		Vector2(436, 573), Vector2(401, 561), Vector2(368, 543), Vector2(338, 520),
		Vector2(313, 492), Vector2(292, 460), Vector2(276, 425), Vector2(267, 388),
		Vector2(268, 350), Vector2(274, 313), Vector2(288, 279), Vector2(306, 247),
		Vector2(327, 219), Vector2(352, 194), Vector2(380, 173), Vector2(408, 154),
		Vector2(440, 140), Vector2(473, 129), Vector2(508, 124), Vector2(544, 122),
		Vector2(580, 127), Vector2(616, 138), Vector2(650, 155), Vector2(681, 177),
		Vector2(708, 205), Vector2(727, 239), Vector2(740, 275), Vector2(749, 312),
	],
	[
		Vector2(1284, 430), Vector2(1278, 463), Vector2(1267, 495), Vector2(1255, 525),
		Vector2(1240, 555), Vector2(1221, 583), Vector2(1196, 606), Vector2(1167, 624),
		Vector2(1136, 639), Vector2(1102, 647), Vector2(1068, 652), Vector2(1033, 649),
		Vector2(1000, 641), Vector2(968, 626), Vector2(939, 608), Vector2(912, 586),
		Vector2(888, 561), Vector2(869, 531), Vector2(857, 498), Vector2(850, 464),
		Vector2(850, 430), Vector2(856, 396), Vector2(866, 364), Vector2(879, 334),
		Vector2(896, 305), Vector2(916, 278), Vector2(940, 254), Vector2(967, 232),
		Vector2(998, 215), Vector2(1033, 206), Vector2(1068, 204), Vector2(1103, 206),
		Vector2(1138, 216), Vector2(1171, 228), Vector2(1202, 246), Vector2(1229, 269),
		Vector2(1251, 297), Vector2(1269, 328), Vector2(1281, 361), Vector2(1286, 396),
	],
	[
		Vector2(336, 609), Vector2(334, 630), Vector2(329, 650), Vector2(322, 669),
		Vector2(312, 687), Vector2(299, 704), Vector2(284, 719), Vector2(267, 733),
		Vector2(247, 741), Vector2(226, 746), Vector2(204, 750), Vector2(182, 749),
		Vector2(160, 745), Vector2(139, 737), Vector2(119, 726), Vector2(102, 711),
		Vector2(87, 694), Vector2(75, 675), Vector2(68, 653), Vector2(64, 631),
		Vector2(64, 609), Vector2(69, 588), Vector2(75, 567), Vector2(86, 549),
		Vector2(98, 532), Vector2(110, 515), Vector2(126, 502), Vector2(144, 491),
		Vector2(162, 481), Vector2(183, 474), Vector2(204, 472), Vector2(226, 471),
		Vector2(247, 476), Vector2(268, 482), Vector2(285, 497), Vector2(300, 513),
		Vector2(313, 530), Vector2(323, 548), Vector2(330, 568), Vector2(335, 588),
	],
	[
		Vector2(1106, 897), Vector2(1103, 917), Vector2(1095, 936), Vector2(1086, 953),
		Vector2(1074, 968), Vector2(1060, 981), Vector2(1046, 993), Vector2(1029, 1002),
		Vector2(1012, 1009), Vector2(994, 1014), Vector2(976, 1016), Vector2(958, 1014),
		Vector2(939, 1011), Vector2(921, 1005), Vector2(904, 996), Vector2(888, 985),
		Vector2(874, 971), Vector2(862, 955), Vector2(854, 937), Vector2(850, 917),
		Vector2(850, 897), Vector2(852, 877), Vector2(858, 859), Vector2(866, 841),
		Vector2(875, 824), Vector2(886, 807), Vector2(901, 794), Vector2(917, 781),
		Vector2(936, 773), Vector2(956, 768), Vector2(976, 766), Vector2(996, 768),
		Vector2(1016, 773), Vector2(1035, 780), Vector2(1054, 789), Vector2(1070, 803),
		Vector2(1084, 819), Vector2(1095, 836), Vector2(1103, 856), Vector2(1107, 876),
	],
]
const BUBBLE_SHAPES: Array[int] = [1, 0, 3, 0, 0, 2, 0, 1, 3, 0, 1, 0]
const PERIWINKLE_BUBBLES: Array[int] = [3, 4, 9]
const FLOATING_REGIONS: Array[Rect2] = [
	Rect2(407, 14, 102, 107),
	Rect2(50, 917, 79, 86),
	Rect2(1093, 5, 77, 73),
	Rect2(1087, 935, 75, 75),
]
# Each path gives the vertical lane, diameter, and start and end progress.
const FLOATING_PATHS: Array[Vector4] = [
	Vector4(0.27, 0.114, 0.002, 0.322),
	Vector4(0.70, 0.081, 0.023, 0.365),
	Vector4(0.46, 0.061, 0.625, 0.969),
	Vector4(0.86, 0.092, 0.708, 0.997),
]

@export var bubble_art: Texture2D
@export var bubble_ink: ShaderMaterial
@onready var sweep_audio: AudioStreamPlayer = $SweepAudio

var progress := 0.0
var rising := false
var cover_bubbles: Array[Polygon2D] = []
var cover_radii: Array[Vector2] = []
var floating_bubbles: Array[Sprite2D] = []


func _ready() -> void:
	var periwinkle_ink := bubble_ink.duplicate() as ShaderMaterial
	periwinkle_ink.set_shader_parameter(&"periwinkle", 1.0)
	for index in range(BUBBLE_SHAPES.size()):
		var ink := periwinkle_ink if index in PERIWINKLE_BUBBLES else bubble_ink
		_add_cover_bubble(PackedVector2Array(BUBBLE_OUTLINES[BUBBLE_SHAPES[index]]), ink)

	for region in FLOATING_REGIONS:
		var bubble := Sprite2D.new()
		bubble.texture = bubble_art
		bubble.region_enabled = true
		bubble.region_rect = region
		bubble.region_filter_clip_enabled = true
		var ink := bubble_ink.duplicate() as ShaderMaterial
		ink.set_shader_parameter(&"bubble_region", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
		bubble.material = ink
		bubble.self_modulate.a = 0.94
		add_child(bubble)
		floating_bubbles.append(bubble)
	get_viewport().size_changed.connect(_layout_bubbles)
	_layout_bubbles()


func _add_cover_bubble(outline: PackedVector2Array, ink: ShaderMaterial) -> void:
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		bounds = bounds.expand(point)
	var center := bounds.get_center()
	var local_outline := PackedVector2Array()
	var inner_radius := INF
	var outer_radius := 0.0
	for index in range(outline.size()):
		var point := outline[index] - center
		var next := outline[(index + 1) % outline.size()] - center
		var edge := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, point, next)
		inner_radius = minf(inner_radius, edge.length())
		outer_radius = maxf(outer_radius, point.length())
		local_outline.append(point)

	var bubble := Polygon2D.new()
	bubble.texture = bubble_art
	bubble.uv = outline
	bubble.polygon = local_outline
	bubble.antialiased = true
	bubble.material = ink
	add_child(bubble)
	cover_bubbles.append(bubble)
	cover_radii.append(Vector2(inner_radius, outer_radius))


func play(scene: PackedScene, resume_tree: bool = false) -> void:
	sweep_audio.play()
	var sweep := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sweep.tween_method(_set_progress, 0.0, 0.5, COVER_TIME)
	await sweep.finished

	var tree := get_tree()
	var result := tree.change_scene_to_packed(scene)
	if result == OK:
		if resume_tree:
			tree.paused = false
		await tree.scene_changed

	# The new scene can process while the bubbles sweep off it.
	var reveal := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reveal.tween_method(_set_progress, 0.5, 1.0, REVEAL_TIME)
	await reveal.finished

	if result != OK:
		scene_change_failed.emit(result)
	queue_free()


func play_rising(on_covered: Callable, on_revealed: Callable) -> void:
	sweep_audio.play()
	rising = true
	_set_progress(0.0)
	var sweep := create_tween().set_trans(Tween.TRANS_QUAD)
	sweep.tween_method(_set_progress, 0.0, 0.5, COVER_TIME).set_ease(Tween.EASE_IN)
	sweep.tween_callback(on_covered)
	sweep.tween_method(_set_progress, 0.5, 1.0, REVEAL_TIME).set_ease(Tween.EASE_OUT)
	sweep.tween_callback(on_revealed)
	sweep.tween_callback(queue_free)


func _set_progress(value: float) -> void:
	progress = value
	_layout_bubbles()


func _layout_bubbles() -> void:
	var screen := get_viewport().get_visible_rect()
	_layout_cover_bubbles(screen)

	for index in range(floating_bubbles.size()):
		var bubble := floating_bubbles[index]
		var path := FLOATING_PATHS[index]
		var drift := clampf(inverse_lerp(path.z, path.w, progress), 0.0, 1.0)
		var diameter := screen.size.y * path.y
		var radius := diameter * 0.68
		var sway := sin(drift * TAU * 1.1 + index) * 0.025
		var stretch := sin(drift * TAU * 1.5 + index) * 0.08
		bubble.scale = Vector2(1.0 + stretch, 1.0 - stretch) * diameter / bubble.region_rect.size.y
		bubble.rotation = sway * 4.0
		if rising:
			bubble.position = Vector2(
				screen.position.x + screen.size.x * (path.x + sway),
				lerpf(screen.end.y + radius, screen.position.y - radius, drift)
			)
		else:
			bubble.position = Vector2(
				lerpf(screen.end.x + radius, screen.position.x - radius, drift),
				screen.position.y + screen.size.y * (path.x + sway)
			)


func _layout_cover_bubbles(screen: Rect2) -> void:
	var cell_size := screen.size / Vector2(COVER_GRID)
	var cover_radius := cell_size.length() * 0.5
	for index in range(cover_bubbles.size()):
		var bubble := cover_bubbles[index]
		@warning_ignore("integer_division")
		var cell := Vector2(index % COVER_GRID.x, index / COVER_GRID.x)
		var anchor := screen.position + (cell + Vector2(0.5, 0.5)) * cell_size
		var size := (1.20 + float(index % 4) * 0.065) * cover_radius / cover_radii[index].x
		var phase := index * 1.73
		var stretch := sin(progress * TAU * 1.6 + phase) * 0.13
		bubble.scale = Vector2(1.0 + stretch, 1.0 - stretch) * size
		bubble.rotation = sin(progress * TAU * 1.2 + phase) * 0.11
		# At the scene swap each bubble covers its cell, with extra overlap during its stretch.
		var sway := sin(TAU * progress) * sin(phase + progress * TAU) * cell_size.y * 0.23
		var sweep_length := screen.size.y if rising else screen.size.x
		var stagger := float((index * 3) % 7) * sweep_length * 0.038
		var travel := sweep_length + cover_radii[index].y * size * 1.13 + stagger + 6.0
		var offset := (1.0 - 2.0 * progress) * travel
		bubble.position = anchor + (Vector2(sway, offset) if rising else Vector2(offset, sway))
