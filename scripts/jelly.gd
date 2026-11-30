extends Area2D

enum Appearance { FILLED_CENTER, OPEN_CENTER, CLASSIC_SMALL, CLASSIC_PURPLE }

signal eaten(
	points: int,
	recovery: float,
	eaten_position: Vector2
)

const FILLED_ART = preload("res://assets/Prototype2/jelly/marker_jelly_filled.png")
const OPEN_ART = preload("res://assets/Prototype2/jelly/marker_jelly_open.png")
const MARK_ART = preload("res://assets/Prototype2/jelly/marker_jelly_marks.png")
const JELLY_SHADER = preload("res://scripts/jelly_art.gdshader")

const POSE_REGIONS: Array[Rect2] = [Rect2(155, 22, 526, 702), Rect2(740, 64, 680, 660), Rect2(1534, 0, 434, 724)]
const RIM_ANCHORS: Array[Vector2] = [Vector2(420, 325), Vector2(1078, 335), Vector2(1745, 335)]
const MARK_REGIONS: Array[Rect2] = [Rect2(125, 210, 316, 284), Rect2(789, 263, 537, 194), Rect2(1593, 177, 462, 373)]
const CORNER_MARK_BOXES: Array[Rect2] = [Rect2(452, 162, 91, 65), Rect2(1103, 180, 87, 59), Rect2(1745, 142, 65, 78)]
const STRIPE_MARK_BOXES: Array[Rect2] = [Rect2(219, 176, 405, 78), Rect2(817, 193, 520, 78), Rect2(1623, 166, 245, 104)]
const BODY_INKS: Array[Color] = [Color("#efb2c8"), Color("#f5dfa0"), Color("#abdfd5"), Color("#b18dfb"), Color("#ff3298")]
const MARK_INKS: Array[Color] = [Color("#a75c7e"), Color("#9c772b"), Color("#448779"), Color("#7041a3"), Color("#38222d")]
const LOWER_BODY_INKS: Array[Color] = [Color("#f3d5a2"), Color("#e8a2b1"), Color("#b6c3ee"), Color("#d0b4fa"), Color("#f38fae")]
const COMIC_PINK_PALETTE := 4
const LOWER_BODY_REGIONS: Array[Rect2] = [Rect2(358, 327, 124, 217), Rect2(1025, 338, 132, 181), Rect2(1702, 342, 99, 178)]
const SWIM_POSES: Array[int] = [0, 1, 0, 2]
const MARKER_HEIGHT := 660.0
const RIM_OFFSET := Vector2(0.0, -28.0)
const STRIPES := 1
const SWIM_TILT := PI * 0.25
const TURN_SPEED := 12.0
const CRUISE_BANK := 0.36
const DESPAWN_MARGIN := 150.0

static var marker_frames: SpriteFrames

@export var speed: float = 180.0

@export_group("Cruising")
@export_range(0.0, 140.0, 1.0) var wave_height: float = 80.0
@export_range(120.0, 1280.0, 10.0) var wave_length: float = 660.0

@export_group("Appearance")
@export_range(24.0, 120.0, 1.0) var display_height: float = 64.0
@export_range(1.0, 2.0, 0.05) var big_size_multiplier: float = 1.4

@export_group("Collision")
## Extra distance on each side of the pickup hitbox.
@export var mouth_range_padding := Vector2(56.0, 18.0)

@onready var mouth_range: Area2D = $MouthRange
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var points: int = 10
var recovery: float = 12.0
var is_big: bool = false
var big_texture: Texture2D
var appearance: Appearance = Appearance.FILLED_CENTER
var mark_variant: int = 0
var is_eaten: bool = false
var caught_in_net: bool = false
var wave_center_y: float
var wave_phase: float
var wave_amplitude: float


func _ready() -> void:
	add_to_group("sea_food")
	if is_big:
		scale *= big_size_multiplier

	var uses_marker_art := appearance == Appearance.FILLED_CENTER or appearance == Appearance.OPEN_CENTER
	var legacy_animation := &"large" if is_big else &"default"
	var size_reference := sprite.sprite_frames.get_frame_texture(legacy_animation, 0)
	if uses_marker_art:
		_prepare_marker_art()
	elif appearance == Appearance.CLASSIC_PURPLE and big_texture:
		var frames := SpriteFrames.new()
		frames.add_frame("default", big_texture)
		sprite.sprite_frames = frames
		size_reference = big_texture
		sprite.play("default")
	else:
		sprite.play(legacy_animation)
	if not uses_marker_art:
		var paint := ShaderMaterial.new()
		paint.shader = JELLY_SHADER
		paint.set_shader_parameter("marker_art", false)
		paint.set_shader_parameter("body_atlas", size_reference)
		paint.set_shader_parameter("art_density", size_reference.get_height() / MARKER_HEIGHT)
		sprite.material = paint
	_fit_jelly(size_reference.get_size(), uses_marker_art)
	sprite.rotation = SWIM_TILT if speed < 0.0 else -SWIM_TILT
	_fit_cruise_wave()
	get_viewport().size_changed.connect(_fit_cruise_wave)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _prepare_marker_art() -> void:
	if not marker_frames:
		marker_frames = SpriteFrames.new()
		marker_frames.set_animation_speed(&"default", 2.5)
		var poses: Array[AtlasTexture] = []
		for region in POSE_REGIONS:
			poses.append(_cutout(OPEN_ART, region))
		for pose in SWIM_POSES:
			marker_frames.add_frame(&"default", poses[pose])
	sprite.sprite_frames = marker_frames

	var palette := posmod(mark_variant, BODY_INKS.size())
	var motif := _marker_motif()
	var mark_source := MARK_REGIONS[motif]
	var mark_atlas_size := MARK_ART.get_size()
	var paint := ShaderMaterial.new()
	paint.shader = JELLY_SHADER
	paint.set_shader_parameter("body_atlas", OPEN_ART)
	if appearance == Appearance.FILLED_CENTER:
		paint.set_shader_parameter("lower_body_atlas", FILLED_ART)
	paint.set_shader_parameter("body_ink", BODY_INKS[palette])
	paint.set_shader_parameter("lower_body_ink", LOWER_BODY_INKS[palette])
	paint.set_shader_parameter("mark_ink", MARK_INKS[palette])
	if palette == COMIC_PINK_PALETTE:
		paint.set_shader_parameter("ring_fill", Color("#ffddd9"))
	paint.set_shader_parameter("mark_atlas", MARK_ART)
	paint.set_shader_parameter("mark_region", Vector4(
		mark_source.position.x / mark_atlas_size.x, mark_source.position.y / mark_atlas_size.y,
		mark_source.size.x / mark_atlas_size.x, mark_source.size.y / mark_atlas_size.y
	))
	sprite.material = paint
	sprite.frame_changed.connect(_align_pose)
	sprite.play(&"default")
	_align_pose()


func _align_pose() -> void:
	var pose := SWIM_POSES[sprite.frame]
	var rim := RIM_ANCHORS[pose]
	sprite.offset = RIM_OFFSET - rim + POSE_REGIONS[pose].get_center()
	var boxes := STRIPE_MARK_BOXES if _marker_motif() == STRIPES else CORNER_MARK_BOXES
	var bounds: Rect2 = boxes[pose]
	var paint := sprite.material as ShaderMaterial
	paint.set_shader_parameter("mark_box", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
	paint.set_shader_parameter("rim_anchor", rim)
	if appearance == Appearance.FILLED_CENTER:
		var lower_body := LOWER_BODY_REGIONS[pose]
		paint.set_shader_parameter("lower_body_region", Vector4(
			lower_body.position.x, lower_body.position.y, lower_body.size.x, lower_body.size.y
		))


func _marker_motif() -> int:
	return 0 if posmod(mark_variant, BODY_INKS.size()) == COMIC_PINK_PALETTE else posmod(mark_variant, MARK_REGIONS.size())


func _cutout(atlas: Texture2D, region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = region
	texture.filter_clip = true
	return texture


func _fit_jelly(reference_size: Vector2, uses_marker_art: bool) -> void:
	sprite.position = Vector2.ZERO
	var art_height := MARKER_HEIGHT if uses_marker_art else reference_size.y
	sprite.scale = Vector2.ONE * display_height / art_height
	var shape := RectangleShape2D.new()
	shape.size = reference_size * (display_height / reference_size.y) * Vector2(0.7, 0.85)
	$CollisionShape2D.shape = shape
	$CollisionShape2D.position = Vector2.ZERO
	var mouth_shape := RectangleShape2D.new()
	mouth_shape.size = shape.size + mouth_range_padding.max(Vector2.ZERO) * 2.0
	$MouthRange/CollisionShape2D.shape = mouth_shape


func _physics_process(delta: float) -> void:
	if caught_in_net or is_eaten:
		return
	var horizontal_step := -speed * delta
	global_position.x += horizontal_step
	var tilt := SWIM_TILT if speed < 0.0 else -SWIM_TILT
	var previous_y := global_position.y
	_advance_cruise_wave(horizontal_step, delta)
	if not is_zero_approx(horizontal_step):
		tilt += atan((global_position.y - previous_y) / horizontal_step) * CRUISE_BANK
	sprite.rotation = move_toward(sprite.rotation, tilt, TURN_SPEED * delta)

	var screen := get_viewport_rect()
	if position.x < screen.position.x - DESPAWN_MARGIN or (speed < 0.0 and position.x > screen.end.x + DESPAWN_MARGIN):
		queue_free()


func _fit_cruise_wave() -> void:
	var water := get_viewport_rect()
	var environment := get_parent()
	if environment.has_method("get_water_rect"):
		water = environment.get_water_rect()
	var margin := minf(_body_clearance(), water.size.y * 0.5)
	var shallowest := water.position.y + margin
	var deepest := water.end.y - margin
	wave_amplitude = minf(wave_height, (deepest - shallowest) * 0.5)
	var current_depth := clampf(global_position.y, shallowest, deepest)
	wave_center_y = clampf(current_depth, shallowest + wave_amplitude, deepest - wave_amplitude)
	wave_phase = asin(clampf((wave_center_y - current_depth) / maxf(wave_amplitude, 0.001), -1.0, 1.0))


func _advance_cruise_wave(horizontal_step: float, delta: float) -> void:
	var phase_step := -horizontal_step * TAU / wave_length
	wave_phase = fposmod(wave_phase + phase_step, TAU)
	var desired_y := wave_center_y - wave_amplitude * sin(wave_phase)
	var environment := get_parent()
	if environment.has_method("get_water_bottom_at"):
		var floor_y: float = environment.get_water_bottom_at(global_position.x)
		desired_y = minf(desired_y, floor_y - _body_clearance())
	var vertical_step := maxf(wave_amplitude * absf(phase_step), absf(speed) * delta)
	global_position.y = move_toward(global_position.y, desired_y, vertical_step)


func _body_clearance() -> float:
	return display_height * absf(global_scale.y) * 0.75


func try_catch_in_net() -> bool:
	if caught_in_net or is_eaten or is_queued_for_deletion():
		return false
	caught_in_net = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	mouth_range.set_deferred("monitorable", false)
	return true


func release_from_net() -> void:
	caught_in_net = false
	_fit_cruise_wave()
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	mouth_range.set_deferred("monitorable", true)


func _on_body_entered(body: Node2D) -> void:
	if not caught_in_net and body.is_in_group("player"):
		_collect()


func collect_from_net() -> void:
	if caught_in_net:
		_collect()


func _collect() -> void:
	if is_eaten or is_queued_for_deletion() or get_tree().paused:
		return

	is_eaten = true
	hide()
	eaten.emit(points, recovery, global_position)
	queue_free()
