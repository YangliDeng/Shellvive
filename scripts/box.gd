@tool
extends Area2D

signal opened

const INK_VARIANTS: Array[Vector3] = [Vector3.ONE, Vector3(1.0, 0.70, 0.71), Vector3(0.72, 0.98, 0.90)]

@export var speed: float = 140.0
@export_range(60.0, 220.0, 1.0) var display_width: float = 104.0
@export var ground_offset := Vector2.ZERO
@export_range(0.0, 0.75, 0.01) var burial_fraction: float = 0.35
@export var body_rect := Rect2(64, 62, 456, 313)
@export_range(-360.0, 360.0, 0.5) var angle_degrees: float = 0.0:
	set(value):
		angle_degrees = value
		if is_node_ready():
			_fit_box()
@export_enum("Original", "Amber", "Moss") var art_variant: int = 0:
	set(value):
		art_variant = value
		if is_node_ready():
			_apply_ink_variant()

var has_opened: bool = false
var environment: Node2D
var viewport_width: float = 0.0
var body_bounds: Rect2
var seaweed_variant: int = 0


func _ready() -> void:
	$SeaweedCover.plant(seaweed_variant, clampf(display_width / 104.0, 0.85, 1.45))
	_apply_ink_variant()
	if Engine.is_editor_hint():
		_fit_box()
		return

	add_to_group("card_box")

	collision_layer = 0
	collision_mask = 1
	monitoring = true
	viewport_width = get_viewport_rect().size.x
	_fit_box()
	get_viewport().size_changed.connect(_resize_box)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var scroll_speed: float = environment.scroll_speed if is_instance_valid(environment) else speed
	position.x -= scroll_speed * delta

	if position.x < -160.0:
		queue_free()
		return
	if is_instance_valid(environment):
		_sit_on_seabed()


func _fit_box() -> void:
	rotation = 0.0
	var sprite: Sprite2D = $Sprite2D
	var factor: float = display_width / sprite.texture.get_width()
	var angle: float = deg_to_rad(angle_degrees)
	sprite.centered = false
	sprite.scale = Vector2.ONE * factor
	sprite.rotation = angle
	sprite.position = Vector2(-display_width * 0.5, -body_rect.end.y * factor).rotated(angle)
	var shape := RectangleShape2D.new()
	shape.size = body_rect.size * factor
	$CollisionShape2D.shape = shape
	$CollisionShape2D.position = sprite.transform * body_rect.get_center()
	$CollisionShape2D.rotation = angle
	body_bounds = _art_bounds(sprite.transform, body_rect)
	var surface_y := body_bounds.end.y - body_bounds.size.y * burial_fraction
	var center := body_bounds.get_center()
	$SeaweedCover.position = Vector2(center.x, surface_y)
	var rays: Sprite2D = $TreasureRays
	rays.position = center
	rays.scale = Vector2.ONE * display_width * 1.72 / rays.texture.get_width()
	if is_instance_valid(environment):
		_sit_on_seabed()


func _apply_ink_variant() -> void:
	var ink: ShaderMaterial = $Sprite2D.material
	ink.set_shader_parameter("ink_tint", INK_VARIANTS[art_variant])


func _sit_on_seabed() -> void:
	var ground_y: float = environment.get_seabed_y(position.x + body_bounds.get_center().x)
	var buried_height: float = body_bounds.size.y * burial_fraction
	position.y = ground_y + ground_offset.y + buried_height - body_bounds.end.y
	var cover = $SeaweedCover
	cover.position.y = ground_y - position.y
	cover.seat_on_floor(Callable(environment, &"get_seabed_y"), position.x + cover.position.x, ground_y, 8.0)


func _art_bounds(art_transform: Transform2D, rect: Rect2) -> Rect2:
	var bounds := Rect2(art_transform * rect.position, Vector2.ZERO)
	for corner in [Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		bounds = bounds.expand(art_transform * corner)
	return bounds


func _resize_box() -> void:
	var new_width: float = get_viewport_rect().size.x
	position.x *= new_width / viewport_width
	viewport_width = new_width
	_fit_box()
	reset_physics_interpolation()


func _on_body_entered(body: Node2D) -> void:
	if has_opened:
		return

	if get_tree().paused:
		return

	if not body.is_in_group("player"):
		return

	has_opened = true
	$Sprite2D.hide()
	$TreasureRays.hide()
	remove_from_group("card_box")
	set_deferred("monitoring", false)

	opened.emit()
