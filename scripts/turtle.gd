extends CharacterBody2D

const BODY_TEXTURE = preload("res://assets/Prototype2/turtle/body_frames.png")
const OUTLINED_TEXTURE = preload("res://assets/Prototype2/turtle/outlined_frames.png")
const MARKER_SWIM_FRAMES = preload("res://assets/Prototype2/turtle/turtle_marker_swim.tres")
const IN_BETWEEN_SWIM_FRAMES = preload("res://assets/Prototype2/turtle/turtle_swim_with_inbetween.tres")
const CHOKING_FRAMES = preload("res://assets/Prototype2/turtle/turtle_choking_frames.tres")
const Plastic = preload("res://scripts/plastic.gd")
const PLASTIC_SHADER = preload("res://scripts/plastic_outline.gdshader")
const OIL_ART = preload("res://assets/Prototype2/environment/oil_plume_marker.png")

@export var speed: float = 430.0
@export var swim_acceleration: float = 10800.0
@export var swim_braking: float = 15000.0
@export var body_margin: Vector2 = Vector2(55.0, 35.0)

@export_group("Appearance")
@export_enum("None", "Static", "Moving") var outline_style: int = 2:
	set(value):
		outline_style = value
		if is_node_ready():
			_update_frames()
@export var use_in_between_frame: bool = true:
	set(value):
		use_in_between_frame = value
		if is_node_ready() and outline_style == 2:
			_update_frames()
## Extends the outline when Outline Style is set to Static.
@export_range(0.0, 24.0, 1.0) var outline_growth_pixels: float = 16.0:
	set(value):
		outline_growth_pixels = value
		if is_node_ready():
			_update_outline_growth()
@export_range(60.0, 240.0, 1.0) var display_width: float = 180.0:
	set(value):
		display_width = value
		if is_node_ready():
			_fit_body()
@export_range(0.1, 1.0, 0.05) var eat_animation_duration: float = 0.10

@export_group("Seabed Shadow")
@export_range(0.0, 80.0, 1.0) var shadow_ground_offset: float = 28.0
@export_range(0.0, 1.0, 0.05) var shadow_opacity: float = 0.4
@export_range(0.1, 0.8, 0.05) var distant_shadow_scale: float = 0.3

@export_group("Pollution")
@export_range(0.0, 1.0, 0.05) var slow_per_stack: float = 0.25
@export_range(0.1, 1.0, 0.05) var minimum_speed_ratio: float = 0.4
@export_range(0.25, 1.0, 0.05) var oil_speed_multiplier: float = 0.65

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var outline_material := sprite.material as ShaderMaterial
@onready var mouth_sensor: Area2D = $MouthSensor
@onready var ground_shadow: Sprite2D = $GroundShadow

var choking_stacks: int = 0
var swim_speed_multiplier: float = 1.0
var snare_source: Node
var collision_layer_before_snare: int
var eating_time_left: float = 0.0
var oiled: bool = false
var bag_cover: Sprite2D


func _ready() -> void:
	add_to_group("player")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	choking_stacks = 0
	_make_bag_cover()
	outline_material.set_shader_parameter("oil_art", OIL_ART)
	sprite.frame_changed.connect(_sync_pollution_art)
	sprite.animation_changed.connect(_sync_pollution_art)

	_update_frames()
	_fit_body()
	_update_appearance()
	_keep_inside_water()
	_update_ground_shadow()


func _update_ground_shadow() -> void:
	var game := get_parent()
	var water: Rect2 = game.get_water_rect()
	var ground: float = game.get_water_bottom_at(global_position.x)
	var margin := get_body_margin()
	var proximity: float = clampf(inverse_lerp(water.position.y + margin.y, ground - margin.y, global_position.y), 0.0, 1.0)
	var width: float = display_width * 0.95 * lerpf(distant_shadow_scale, 1.0, proximity)
	ground_shadow.global_position = Vector2(global_position.x, ground + shadow_ground_offset)
	ground_shadow.scale = Vector2(width, width * 0.22) / ground_shadow.texture.get_size()
	ground_shadow.modulate.a = shadow_opacity * lerpf(0.25, 1.0, proximity)


func _physics_process(delta: float) -> void:
	eating_time_left = maxf(0.0, eating_time_left - delta)
	_update_mouth_animation()

	if is_net_snared():
		_update_ground_shadow()
		return

	var direction := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	var swim_speed := get_current_speed()
	var response := swim_braking if direction.is_zero_approx() else swim_acceleration
	velocity = velocity.limit_length(swim_speed).move_toward(direction * swim_speed, response * delta)
	move_and_slide()

	_keep_inside_water()
	var vertical_ratio := velocity.y / maxf(swim_speed, 1.0)
	sprite.rotation = move_toward(sprite.rotation, deg_to_rad(9.0) * vertical_ratio, delta * 3.6)
	_update_ground_shadow()


func _keep_inside_water() -> void:
	var water: Rect2 = get_parent().get_water_rect()

	var margin: Vector2 = get_body_margin()
	var margin_x: float = minf(margin.x, water.size.x * 0.5)
	var margin_y: float = minf(margin.y, water.size.y * 0.5)
	var unclamped := position

	position.x = clampf(
		position.x,
		water.position.x + margin_x,
		water.end.x - margin_x
	)

	var bottom: float = get_parent().get_water_bottom_at(position.x)
	position.y = clampf(
		position.y,
		water.position.y + margin_y,
		bottom - margin_y
	)
	if position.x != unclamped.x:
		velocity.x = 0.0
	if position.y != unclamped.y:
		velocity.y = 0.0


func get_current_speed() -> float:
	if is_net_snared():
		return 0.0
	var ratio := maxf(1.0 - choking_stacks * slow_per_stack, minimum_speed_ratio)
	if oiled:
		ratio = maxf(ratio * oil_speed_multiplier, minimum_speed_ratio)
	return speed * swim_speed_multiplier * ratio


func get_body_margin() -> Vector2:
	return body_margin * display_width / 140.0


func get_visual_half_width() -> float:
	var frame := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	return frame.get_width() * sprite.scale.x * 0.5


func is_net_snared() -> bool:
	return is_instance_valid(snare_source)


func apply_net_snare(source: Node) -> bool:
	if is_net_snared():
		return false

	snare_source = source
	velocity = Vector2.ZERO
	collision_layer_before_snare = collision_layer
	set_deferred("collision_layer", 0)
	_update_appearance()
	return true


func release_net_snare(source: Node) -> void:
	if snare_source != source:
		return

	snare_source = null
	_keep_inside_water()
	reset_physics_interpolation()
	set_deferred("collision_layer", collision_layer_before_snare)
	_update_appearance()


func add_choking_plastic() -> void:
	choking_stacks += 1
	if choking_stacks == 1:
		_update_frames()

	print(
		"Plastic stacks: ", choking_stacks,
		" | Speed: ", get_current_speed()
	)


func clear_choking_plastic() -> void:
	if choking_stacks == 0:
		return
	choking_stacks = 0
	_update_frames()


func set_oiled(value: bool) -> void:
	if oiled == value:
		return
	oiled = value
	outline_material.set_shader_parameter("oiled", oiled)
	_sync_pollution_art()


func _make_bag_cover() -> void:
	bag_cover = Sprite2D.new()
	bag_cover.name = "BagCover"
	var ink := ShaderMaterial.new()
	ink.shader = PLASTIC_SHADER
	ink.set_shader_parameter("outline_radius", 0.0)
	bag_cover.material = ink
	bag_cover.hide()
	sprite.add_child(bag_cover)


func show_bag_cover(kind: Plastic.Kind, ink_variant: int) -> void:
	var is_chip_bag := kind == Plastic.Kind.CHIP_BAG
	bag_cover.texture = Plastic.art_for_kind(kind)
	var width := 184.0 if is_chip_bag else 163.0
	bag_cover.scale = Vector2.ONE * width / bag_cover.texture.get_width()
	bag_cover.position = Vector2(242.0, -109.0 if is_chip_bag else -126.0)
	bag_cover.modulate.a = 1.0 if is_chip_bag else 0.90
	var ink := bag_cover.material as ShaderMaterial
	ink.set_shader_parameter("ink_hue_offset", Plastic.INK_HUE_OFFSETS[posmod(ink_variant, Plastic.INK_HUE_OFFSETS.size())])
	bag_cover.show()
	_sync_pollution_art()


func clear_bag_cover() -> void:
	bag_cover.hide()


func _sync_pollution_art() -> void:
	if not oiled and not bag_cover.visible:
		return
	var frames := sprite.sprite_frames
	if not frames.has_animation(sprite.animation):
		return
	var frame_count := frames.get_frame_count(sprite.animation)
	if frame_count == 0:
		return
	if oiled:
		var frame := frames.get_frame_texture(sprite.animation, mini(sprite.frame, frame_count - 1)) as AtlasTexture
		if frame:
			var atlas_size := frame.atlas.get_size()
			var local_rect := Rect2(frame.region.position / atlas_size, frame.region.size / atlas_size)
			outline_material.set_shader_parameter("frame_uv", Vector4(
				local_rect.position.x, local_rect.position.y, local_rect.size.x, local_rect.size.y
			))
	if bag_cover.visible:
		var phase := float(sprite.frame) / frame_count
		bag_cover.rotation = sin(phase * TAU) * 0.08


func play_eating_animation() -> void:
	eating_time_left = eat_animation_duration
	_update_mouth_animation()


func _update_mouth_animation() -> void:
	var animation := _get_swim_animation()
	if sprite.animation != animation:
		_switch_swim_animation(animation)


func _get_swim_animation() -> StringName:
	var mouth_open: bool = eating_time_left > 0.0 or mouth_sensor.has_overlapping_areas()
	return &"eat" if mouth_open and sprite.sprite_frames.has_animation(&"eat") else &"swim"


func _switch_swim_animation(animation: StringName) -> void:
	var frame: int = sprite.frame
	var progress: float = sprite.frame_progress
	sprite.play(animation)
	sprite.set_frame_and_progress(frame, progress)


func _update_appearance() -> void:
	sprite.modulate = Color.WHITE
	if is_net_snared():
		sprite.modulate = Color(0.72, 0.83, 1.0)


func _update_frames() -> void:
	var frames: SpriteFrames = IN_BETWEEN_SWIM_FRAMES if use_in_between_frame else MARKER_SWIM_FRAMES
	if choking_stacks > 0:
		frames = CHOKING_FRAMES
	elif outline_style != 2:
		var texture: Texture2D = OUTLINED_TEXTURE if outline_style == 1 else BODY_TEXTURE
		frames = SpriteFrames.new()
		frames.add_animation(&"swim")
		frames.set_animation_loop(&"swim", true)
		frames.set_animation_speed(&"swim", 2.5)
		for index in range(2):
			var frame := AtlasTexture.new()
			frame.atlas = texture
			frame.region = Rect2(index * 720, 0, 720, 540)
			frames.add_frame(&"swim", frame)
	var frame: int = sprite.frame
	var progress: float = sprite.frame_progress
	sprite.sprite_frames = frames
	var animation := _get_swim_animation()
	sprite.play(animation)
	sprite.set_frame_and_progress(mini(frame, frames.get_frame_count(animation) - 1), progress)
	_update_outline_growth()
	_sync_pollution_art()


func _update_outline_growth() -> void:
	var growth: float = outline_growth_pixels if outline_style == 1 and choking_stacks == 0 else 0.0
	outline_material.set_shader_parameter("outline_growth_pixels", growth)


func _fit_body() -> void:
	sprite.scale = Vector2.ONE * display_width / 720.0
	var shape := CapsuleShape2D.new()
	shape.radius = display_width * 0.14
	shape.height = display_width * 0.6
	$CollisionShape2D.shape = shape
	$MouthSensor/CollisionShape2D.shape = shape
