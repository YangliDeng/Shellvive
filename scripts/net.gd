extends Area2D

signal escape_progress_changed(presses: int, required: int)
signal turtle_released
signal turtle_dragged_out

enum State { STAGED, WAITING, HAULING, TORN }

const TURTLE_ANCHOR := Vector2(0.63, 0.64)
const SHARK_ANCHOR := Vector2(0.36, 0.51)
const TOP_CLIP_RATIO: float = 0.34
const CAPTURE_SETTLE_TIME: float = 0.22
const TURTLE_HAUL_LIMIT := 165.0
const MIN_ESCAPE_TIME := 2.5
const WILDLIFE_SETTLE_SPEED: float = 1400.0
const TORN_NET_ART = preload("res://assets/Prototype2/environment/fishing_net_torn.png")
const Jelly = preload("res://scripts/jelly.gd")
const NET_CATCH_CUE = preload("res://assets/Prototype2/sfx/net-catch.wav")
const ROPE_SNAP_CUE = preload("res://assets/Prototype2/sfx/rope-snap.wav")
const NET_SCRAP_ATLAS = preload("res://assets/Prototype2/environment/fishing_net_scraps.png")
const SCRAP_DRIFT_PERIOD := 3.84
const SCRAP_DRIFT_RADIUS := Vector2(0.044, 0.029)
const WARNING_DIAGONAL := Vector2(0.6, -0.8)
# The painted rim curves inward sooner than the collision polygon on the right.
const RIGHT_WARNING_RIM: Array[Vector2] = [
	Vector2(1199, 450), Vector2(1189, 550), Vector2(1166, 650),
	Vector2(1132, 742), Vector2(1090, 835), Vector2(1045, 920),
	Vector2(981, 994), Vector2(923, 1042), Vector2(841, 1079), Vector2(766, 1101),
]
# Positions and widths are fractions of the net artwork, so the scraps follow its scale.
const SCRAP_LAYOUT := [
	{"region": Rect2(120, 72, 342, 384), "anchor": Vector2(0.390, 0.617), "width": 0.122, "angle": -0.14},
	{"region": Rect2(613, 80, 290, 407), "anchor": Vector2(0.526, 0.477), "width": 0.117, "angle": 0.10},
	{"region": Rect2(1079, 81, 335, 378), "anchor": Vector2(0.701, 0.535), "width": 0.131, "angle": -0.18},
	{"region": Rect2(51, 596, 380, 327), "anchor": Vector2(0.695, 0.752), "width": 0.141, "angle": 0.20},
	{"region": Rect2(603, 550, 355, 426), "anchor": Vector2(0.490, 0.787), "width": 0.125, "angle": -0.11},
]

@export_range(0.2, 0.9, 0.01) var screen_width_ratio: float = 0.7
@export_range(0.25, 0.5, 0.01) var swim_under_ratio: float = 0.3
@export_range(40.0, 400.0, 1.0) var drift_speed: float = 215.0
@export_range(1, 25, 1) var escape_presses_required: int = 10
@export_range(1.0, 12.0, 0.5) var wildlife_hold_duration: float = 5.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var rope_audio: AudioStreamPlayer = $RopeAudio
@onready var intact_net_art: Texture2D = sprite.texture
@onready var warning_hatch: MultiMeshInstance2D = $Sprite2D/WarningHatch
@onready var torn_scraps: Node2D = $Sprite2D/TornScraps
@onready var collider: CollisionPolygon2D = $CollisionPolygon2D
@onready var mesh_outline: PackedVector2Array = collider.polygon

var game: Node2D
var state: State = State.STAGED
var hang_y: float = 0.0
var drifted_screen_widths: float = 0.0
var drift_multiplier: float = 1.0
var capture_elapsed: float = 0.0
var escape_presses: int = 0
var capture_presses_required: int = 0
var capture_position: Vector2
var capture_anchor: Vector2
var turtle_haul_speed: float
var snared_body: Node2D
var caught_creatures: Dictionary[Area2D, Vector2] = {}
var wildlife_hold_remaining: float = 0.0
var torn_elapsed: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_make_warning_hatch()
	_make_torn_scraps()
	if is_instance_valid(game):
		get_viewport().size_changed.connect(_fit_net)
		_fit_net()
	_stage()


func _exit_tree() -> void:
	if is_instance_valid(snared_body) and snared_body.is_inside_tree():
		_release_turtle()
	_release_creatures()


func is_staged() -> bool:
	return state == State.STAGED


func capture_span_during(first_second: float, last_second: float) -> Vector2:
	var speed := drift_speed * drift_multiplier
	var half_width := -sprite.position.x
	return Vector2(global_position.x - half_width - speed * last_second,
		global_position.x + half_width - speed * first_second)


func deploy(pace: float = 1.0) -> void:
	drift_multiplier = pace
	state = State.WAITING
	reset_physics_interpolation()
	add_to_group("sea_net")
	show()
	set_physics_process(true)
	set_deferred("monitoring", true)


func _stage() -> void:
	hide()
	sprite.texture = intact_net_art
	torn_scraps.hide()
	if is_in_group("sea_net"):
		remove_from_group("sea_net")
	state = State.STAGED
	drifted_screen_widths = 0.0
	if is_instance_valid(game):
		_place_net()
		reset_physics_interpolation()
	set_deferred("monitoring", false)
	set_physics_process(false)
	set_process_input(false)
	capture_elapsed = 0.0
	escape_presses = 0
	wildlife_hold_remaining = 0.0


func _fit_net() -> void:
	var water: Rect2 = game.get_water_rect()
	var texture_size := sprite.texture.get_size()
	var width: float = get_viewport_rect().size.x * screen_width_ratio
	var half_width: float = width * 0.5
	var net_bottom: float = water.end.y - water.size.y * swim_under_ratio
	var art_height: float = net_bottom / (1.0 - TOP_CLIP_RATIO)
	sprite.scale = Vector2(width, art_height) / texture_size
	sprite.position.x = -half_width
	collider.position = sprite.position
	var fitted_outline := PackedVector2Array()
	for point in mesh_outline:
		fitted_outline.append(point * sprite.scale)
	collider.polygon = fitted_outline

	hang_y = -art_height * TOP_CLIP_RATIO
	_place_net()
	reset_physics_interpolation()


func _place_net() -> void:
	var screen := get_viewport_rect()
	position.x = screen.end.x - sprite.position.x + 1.0 - drifted_screen_widths * screen.size.x
	position.y = hang_y


func _physics_process(delta: float) -> void:
	var view := get_viewport_rect()
	var speed := turtle_haul_speed if is_instance_valid(snared_body) else drift_speed * drift_multiplier
	var drift := speed * delta
	drifted_screen_widths += drift / view.size.x
	position.x -= drift
	var net_right: float = position.x - sprite.position.x

	if state == State.WAITING and not caught_creatures.is_empty() and net_right <= view.end.x:
		wildlife_hold_remaining -= delta
		if wildlife_hold_remaining <= 0.0:
			_start_haul()

	if is_instance_valid(snared_body):
		_carry_turtle(delta, view.position.x)
	elif net_right <= view.position.x:
		for creature in caught_creatures:
			if is_instance_valid(creature):
				creature.queue_free()
		caught_creatures.clear()
		_stage()
		return

	if state == State.TORN:
		_update_torn_scraps(delta)

	for creature in caught_creatures:
		if is_instance_valid(creature):
			var at: Vector2 = sprite.to_global(caught_creatures[creature])
			creature.global_position = creature.global_position.move_toward(at, WILDLIFE_SETTLE_SPEED * delta)


func _start_haul() -> void:
	state = State.HAULING
	set_deferred("monitoring", false)


func _carry_turtle(delta: float, view_left: float) -> void:
	capture_elapsed += delta
	var settle: float = minf(capture_elapsed / CAPTURE_SETTLE_TIME, 1.0)
	snared_body.global_position = sprite.to_global(capture_position.lerp(capture_anchor, settle))
	if capture_elapsed >= MIN_ESCAPE_TIME and snared_body.global_position.x + snared_body.get_visual_half_width() <= view_left:
		set_physics_process(false)
		turtle_dragged_out.emit()


func _on_body_entered(body: Node2D) -> void:
	if state != State.WAITING or get_tree().paused or not body.is_in_group("player"):
		return
	if not body.apply_net_snare(self):
		return

	snared_body = body
	capture_position = sprite.to_local(body.global_position)
	capture_anchor = sprite.texture.get_size() * TURTLE_ANCHOR
	var edge := get_viewport_rect().position.x
	var padding: float = body.get_visual_half_width() * 0.5
	if sprite.to_global(capture_anchor).x < edge + padding:
		capture_anchor.x = capture_position.x
	var space_left := minf(body.global_position.x, sprite.to_global(capture_anchor).x) - edge
	turtle_haul_speed = clampf(space_left / MIN_ESCAPE_TIME, 1.0, minf(drift_speed * drift_multiplier, TURTLE_HAUL_LIMIT))
	_start_haul()
	set_process_input(true)
	rope_audio.stream = NET_CATCH_CUE
	rope_audio.play()
	capture_presses_required = escape_presses_required
	_update_escape_progress()


func _on_area_entered(area: Area2D) -> void:
	if state != State.WAITING or get_tree().paused:
		return
	var is_shark := area.is_in_group("sea_shark")
	if not is_shark and not area.is_in_group("sea_food"):
		return
	if not area.try_catch_in_net():
		return

	if caught_creatures.is_empty():
		wildlife_hold_remaining = wildlife_hold_duration
	var size := sprite.texture.get_size()
	var anchor := sprite.to_local(area.global_position) / size
	if is_shark:
		anchor = SHARK_ANCHOR
	else:
		anchor = anchor.clamp(Vector2(0.27, 0.44), Vector2(0.73, 0.73))
	caught_creatures[area] = anchor * size


func _input(event: InputEvent) -> void:
	if not is_instance_valid(snared_body) or not event.is_action(&"net_escape"):
		return
	get_viewport().set_input_as_handled()
	if not event.is_action_pressed(&"net_escape"):
		return

	escape_presses += 1
	_update_escape_progress()


func lower_escape_requirement(required: int) -> bool:
	if not is_instance_valid(snared_body) or required >= capture_presses_required:
		return false
	capture_presses_required = required
	_update_escape_progress()
	return true


func _update_escape_progress() -> void:
	if escape_presses >= capture_presses_required:
		_tear_net()
		_release_turtle()
		_collect_caught_jellyfish()
	else:
		escape_progress_changed.emit(escape_presses, capture_presses_required)


func _make_warning_hatch() -> void:
	var rim := _warning_rim()
	var rim_length := rim.get_baked_length()
	var stroke_count := ceili(rim_length / 25.0)
	var spacing := rim_length / stroke_count

	# Each quad starts at its attachment point and extends along positive local X.
	var stroke := QuadMesh.new()
	stroke.size = Vector2.ONE
	stroke.center_offset = Vector3(0.5, 0.0, 0.0)
	var strokes := MultiMesh.new()
	strokes.transform_format = MultiMesh.TRANSFORM_2D
	strokes.use_custom_data = true
	strokes.mesh = stroke
	strokes.instance_count = stroke_count
	for index in range(stroke_count):
		var distance := (float(index) + 0.5) * spacing
		var center := rim.sample_baked(distance)
		var tangent := rim.sample_baked(distance + 9.0) - rim.sample_baked(distance - 9.0)
		var outward := Vector2(tangent.y, -tangent.x).normalized()
		var facing := WARNING_DIAGONAL.dot(outward)
		var direction := WARNING_DIAGONAL if facing >= 0.0 else -WARNING_DIAGONAL
		var along_rim := 1.0 - smoothstep(0.12, 0.52, absf(facing))
		var anchor := center + outward * lerpf(-5.0, 24.0, along_rim)
		var base_length := lerpf(73.0, 100.0, fposmod(float(index) * 0.618, 1.0))
		var length := base_length * lerpf(1.0, 0.53, along_rim)
		var width := lerpf(3.8, 5.3, fposmod(float(index) * 0.317, 1.0))
		var pivot := 0.0
		if outward.x > 0.0:
			var left_normal := Vector2(-outward.x, outward.y)
			var left_along_rim := 1.0 - smoothstep(0.12, 0.52, absf(WARNING_DIAGONAL.dot(left_normal)))
			# When the diagonal runs along the rim, shorten the marks to keep them separate.
			var across_spacing := spacing * absf(facing)
			var length_limit := lerpf(spacing * 0.90, base_length, smoothstep(width, width + 1.5, across_spacing))
			length = minf(base_length * lerpf(1.0, 0.53, left_along_rim), length_limit)
			var side_weight := smoothstep(0.0, 0.46, outward.x)
			pivot = side_weight * 0.5
			anchor = center + outward * lerpf(-5.0, 12.0, side_weight) - direction * length * pivot
		strokes.set_instance_transform_2d(index, Transform2D(direction * length, direction.orthogonal() * width, anchor))
		strokes.set_instance_custom_data(index, Color(float(index % 4) / 4.0, pivot, 0.0, 1.0))
	warning_hatch.multimesh = strokes


func _warning_rim() -> Curve2D:
	var rim := Curve2D.new()
	var right_index := 0
	var bottom_index := 0
	for index in range(mesh_outline.size()):
		if mesh_outline[index].x > mesh_outline[right_index].x:
			right_index = index
		if mesh_outline[index].y > mesh_outline[bottom_index].y:
			bottom_index = index
	for index in range(right_index):
		rim.add_point(mesh_outline[index])

	var right_curve := PackedVector2Array([mesh_outline[right_index]])
	right_curve.append_array(PackedVector2Array(RIGHT_WARNING_RIM))
	right_curve.append(mesh_outline[bottom_index])
	for index in range(right_curve.size()):
		var before := right_curve[index - 1] if index > 0 else mesh_outline[right_index - 1]
		var after := right_curve[index + 1] if index + 1 < right_curve.size() else mesh_outline[bottom_index + 1]
		var tangent := (after - before) / 6.0
		rim.add_point(right_curve[index], -tangent, tangent)

	for index in range(bottom_index + 1, mesh_outline.size()):
		rim.add_point(mesh_outline[index])
	rim.add_point(mesh_outline[0])
	return rim


func _make_torn_scraps() -> void:
	for layout: Dictionary in SCRAP_LAYOUT:
		var art := AtlasTexture.new()
		art.atlas = NET_SCRAP_ATLAS
		art.region = layout["region"]
		art.filter_clip = true
		var scrap := Sprite2D.new()
		scrap.texture = art
		var display_width: float = intact_net_art.get_width() * layout["width"]
		scrap.scale = Vector2.ONE * display_width / art.get_width()
		torn_scraps.add_child(scrap)


func _tear_net() -> void:
	state = State.TORN
	rope_audio.stream = ROPE_SNAP_CUE
	rope_audio.play()
	sprite.texture = TORN_NET_ART
	torn_elapsed = 0.0
	_update_torn_scraps(0.0)
	torn_scraps.show()


func _update_torn_scraps(delta: float) -> void:
	torn_elapsed += delta
	var motion := TAU * torn_elapsed / SCRAP_DRIFT_PERIOD
	var art_size := sprite.texture.get_size()
	for index in range(SCRAP_LAYOUT.size()):
		var layout: Dictionary = SCRAP_LAYOUT[index]
		var scrap := torn_scraps.get_child(index) as Sprite2D
		var phase := motion + index * 1.21
		var offset := Vector2(sin(phase), cos(phase)) * SCRAP_DRIFT_RADIUS
		var anchor: Vector2 = layout["anchor"]
		scrap.position = art_size * (anchor + offset)
		scrap.rotation = layout["angle"] + sin(phase + 0.5) * 0.24


func _release_turtle() -> void:
	if not is_instance_valid(snared_body):
		return
	snared_body.release_net_snare(self)
	snared_body = null
	set_process_input(false)
	turtle_released.emit()


func _release_creatures() -> void:
	for creature in caught_creatures:
		if is_instance_valid(creature) and creature.is_inside_tree():
			creature.release_from_net()
	caught_creatures.clear()


func _collect_caught_jellyfish() -> void:
	for creature in caught_creatures.keys():
		if is_instance_valid(creature) and creature is Jelly:
			caught_creatures.erase(creature)
			creature.collect_from_net()


func remove_safely() -> void:
	_release_turtle()
	_release_creatures()
	_stage()
