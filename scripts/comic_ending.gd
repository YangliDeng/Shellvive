extends CanvasLayer

signal results_covered
signal finished

enum Cause { OTHER, STARVATION, SHARK, PLASTIC, CARGO, NET }

const BubbleTransition = preload("res://scripts/bubble_transition.gd")
const BUBBLES = preload("res://scenes/bubble_transition.tscn")
const COMIC = preload("res://assets/Prototype2/hud/starvation_comic.png")
const SHARK_COMIC = preload("res://assets/Prototype2/hud/shark_comic.png")
const PLASTIC_COMIC = preload("res://assets/Prototype2/hud/plastic_comic.png")
const CARGO_COMIC = preload("res://assets/Prototype2/hud/cargo_comic.png")
const NET_COMIC = preload("res://assets/Prototype2/hud/net_comic.png")
const COMIC_MUSIC = preload("res://assets/Prototype2/music/starvation-lament.wav")
const PANEL_OUTLINES := [
	[Vector2(193, 41), Vector2(846, 37), Vector2(701, 506), Vector2(64, 511)],
	[Vector2(908, 40), Vector2(1500, 34), Vector2(1370, 497), Vector2(762, 506)],
	[Vector2(86, 563), Vector2(721, 553), Vector2(629, 981), Vector2(28, 989)],
	[Vector2(774, 557), Vector2(1356, 549), Vector2(1272, 976), Vector2(682, 984)],
]
const SHARK_OUTLINES := [
	[Vector2(230, 49), Vector2(868, 48), Vector2(687, 505), Vector2(80, 508)],
	[Vector2(909, 48), Vector2(1517, 47), Vector2(1337, 505), Vector2(723, 509)],
	[Vector2(99, 537), Vector2(731, 535), Vector2(595, 974), Vector2(15, 975)],
	[Vector2(767, 535), Vector2(1375, 535), Vector2(1234, 972), Vector2(630, 976)],
]
const PLASTIC_OUTLINES := [
	[Vector2(262, 73), Vector2(885, 72), Vector2(738, 508), Vector2(111, 509)],
	[Vector2(935, 72), Vector2(1510, 74), Vector2(1349, 509), Vector2(784, 508)],
	[Vector2(128, 543), Vector2(730, 542), Vector2(601, 948), Vector2(17, 956)],
	[Vector2(777, 544), Vector2(1352, 544), Vector2(1221, 952), Vector2(647, 952)],
]
const CARGO_OUTLINES := [
	[Vector2(230, 50), Vector2(870, 50), Vector2(730, 504), Vector2(90, 504)],
	[Vector2(905, 50), Vector2(1515, 50), Vector2(1375, 504), Vector2(765, 504)],
	[Vector2(80, 540), Vector2(720, 540), Vector2(580, 974), Vector2(12, 974)],
	[Vector2(755, 540), Vector2(1365, 540), Vector2(1225, 974), Vector2(615, 974)],
]
const NET_OUTLINES := [
	[Vector2(231, 51), Vector2(868, 50), Vector2(691, 505), Vector2(83, 508)],
	[Vector2(907, 50), Vector2(1511, 50), Vector2(1334, 506), Vector2(732, 507)],
	[Vector2(112, 537), Vector2(731, 537), Vector2(599, 971), Vector2(20, 972)],
	[Vector2(774, 537), Vector2(1377, 537), Vector2(1236, 972), Vector2(640, 972)],
]
const SLIDE_DIRECTIONS := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
const PANEL_ORDER: Array[int] = [1, 0, 3, 2]
const PANEL_SIZE := Vector2(640.0, 446.0)
const PANEL_GAP := 30.0
const PANEL_TILT := 0.245
# Expand the horizontal spacing so the diagonal gap also measures PANEL_GAP across.
const PANEL_SPACING := PANEL_SIZE + Vector2(PANEL_GAP * sqrt(1.0 + PANEL_TILT * PANEL_TILT), PANEL_GAP)
const SLIDE_TIME := 0.46
const PANEL_HOLD := 0.52
const FINAL_HOLD := 1.25

var page: ColorRect
var panels: Array[Polygon2D] = []
var panel_progress := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var comic_origin := Vector2.ZERO
var slide_distance := Vector2.ZERO
var skip_layer: CanvasLayer
var opening_wipe: BubbleTransition
var sequence: Tween
var comic_music: AudioStreamPlayer
var ended := false
var cause: Cause = Cause.STARVATION
var art := COMIC
var panel_outlines := PANEL_OUTLINES


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	match cause:
		Cause.SHARK:
			art = SHARK_COMIC
			panel_outlines = SHARK_OUTLINES
		Cause.PLASTIC:
			art = PLASTIC_COMIC
			panel_outlines = PLASTIC_OUTLINES
		Cause.CARGO:
			art = CARGO_COMIC
			panel_outlines = CARGO_OUTLINES
		Cause.NET:
			art = NET_COMIC
			panel_outlines = NET_OUTLINES
	page = ColorRect.new()
	page.color = Color.BLACK
	page.clip_contents = true
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.hide()
	for index in range(panel_outlines.size()):
		_add_panel(index)
	_add_skip_button()
	comic_music = AudioStreamPlayer.new()
	comic_music.stream = COMIC_MUSIC
	comic_music.volume_db = -9.0
	add_child(comic_music)
	get_viewport().size_changed.connect(_layout_panels)
	_layout_panels()


func play() -> void:
	opening_wipe = BUBBLES.instantiate() as BubbleTransition
	add_child(opening_wipe)
	opening_wipe.play_rising(_show_comic, _start_panels)


func _show_comic() -> void:
	if not ended:
		page.show()


func _add_panel(index: int) -> void:
	var corner: Vector2 = (SLIDE_DIRECTIONS[index] * PANEL_SPACING - PANEL_SIZE) * 0.5
	var frame := PackedVector2Array([
		corner,
		corner + Vector2(PANEL_SIZE.x, 0.0),
		corner + PANEL_SIZE,
		corner + Vector2(0.0, PANEL_SIZE.y),
	])
	for vertex in range(frame.size()):
		frame[vertex] -= Vector2(frame[vertex].y * PANEL_TILT, 0.0)
	var panel := Polygon2D.new()
	panel.polygon = frame
	panel.texture = art
	panel.uv = PackedVector2Array(panel_outlines[index])
	panel.antialiased = true
	panel.hide()
	page.add_child(panel)
	panels.append(panel)


func _add_skip_button() -> void:
	skip_layer = CanvasLayer.new()
	skip_layer.layer = 101
	add_child(skip_layer)
	var skip := Button.new()
	skip.text = "Skip"
	skip.tooltip_text = "Skip (Esc)"
	skip.add_theme_font_size_override("font_size", 18)
	skip_layer.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -105.0
	skip.offset_right = -16.0
	skip.offset_top = 14.0
	skip.offset_bottom = 51.0
	skip.pressed.connect(_finish)
	skip.grab_focus()


func _layout_panels() -> void:
	var screen := get_viewport().get_visible_rect().size
	var page_size := PANEL_SIZE + PANEL_SPACING
	page_size.x += page_size.y * PANEL_TILT
	var fit := (screen - Vector2(40.0, 32.0)).max(Vector2.ONE) / page_size
	var comic_scale := minf(fit.x, fit.y)
	comic_origin = screen * 0.5
	slide_distance = screen * 0.54
	for index in range(panels.size()):
		panels[index].scale = Vector2.ONE * comic_scale
		_position_panel(index)


func _position_panel(index: int) -> void:
	panels[index].position = comic_origin + slide_distance * SLIDE_DIRECTIONS[index] * (1.0 - panel_progress[index])


func _set_panel_progress(value: float, index: int) -> void:
	panel_progress[index] = value
	_position_panel(index)


func _start_panels() -> void:
	if ended:
		return
	comic_music.play()
	sequence = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for index in PANEL_ORDER:
		sequence.tween_callback(panels[index].show)
		sequence.tween_method(_set_panel_progress.bind(index), 0.0, 1.0, SLIDE_TIME)
		sequence.tween_interval(FINAL_HOLD if index == PANEL_ORDER.back() else PANEL_HOLD)
	sequence.finished.connect(_finish)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if ended:
		return
	ended = true
	if sequence and sequence.is_running():
		sequence.kill()
	if comic_music.playing:
		var fade := create_tween()
		fade.tween_property(comic_music, "volume_db", -48.0, 0.43)
		fade.tween_callback(comic_music.stop)
	skip_layer.hide()
	if is_instance_valid(opening_wipe):
		opening_wipe.hide()
		opening_wipe.queue_free()
	var bubbles := BUBBLES.instantiate() as BubbleTransition
	add_child(bubbles)
	bubbles.play_rising(_show_results_under_bubbles, _results_revealed)


func _show_results_under_bubbles() -> void:
	page.hide()
	results_covered.emit()


func _results_revealed() -> void:
	queue_free()
	finished.emit()
