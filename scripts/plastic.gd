extends Area2D

enum Kind { CAPPED_BOTTLE, OPEN_BOTTLE, CAP, RINGS, CHIP_BAG, SHOPPING_BAG }

signal hit_player(kind: Kind)

const ART = preload("res://assets/Prototype2/plastic/marker_plastic.png")
const ART_REGIONS: Array[Rect2] = [
	Rect2(87, 103, 313, 297), Rect2(534, 124, 290, 272),
	Rect2(974, 107, 261, 283), Rect2(1387, 116, 299, 253),
	Rect2(93, 516, 285, 307), Rect2(564, 532, 225, 292),
]
const BUBBLE_REGIONS: Array[Rect2] = [Rect2(998, 560, 220, 208), Rect2(1438, 565, 213, 207)]
const DISPLAY_WIDTHS: Array[float] = [61.0, 58.0, 28.0, 49.0, 47.0, 44.0]
# Quarter turns in the shader's six-sector hue wheel.
const INK_HUE_OFFSETS: Array[float] = [0.0, 1.5, 3.0, 4.5]
const CAP_SPEED_MULTIPLIER := 2.5
const BUBBLE_COUNT := 6
const BUBBLE_LIFETIME := 0.18

@export var speed: float = 230.0
@export var kind: Kind = Kind.CAPPED_BOTTLE

var ink_variant: int = 0
var has_hit: bool = false
var elapsed: float = 0.0
var drift_y: float
var trail: Array[Sprite2D] = []

@onready var sprite: Sprite2D = $Sprite2D
@onready var collider: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("sea_plastic")
	drift_y = position.y
	var art_scale := DISPLAY_WIDTHS[kind] / ART_REGIONS[kind].size.x
	var warning_radius := 3.2 / art_scale
	sprite.texture = art_for_kind(kind, ceilf(warning_radius + 2.0))
	sprite.scale = Vector2.ONE * art_scale
	var outline := sprite.material as ShaderMaterial
	outline.set_shader_parameter("outline_radius", warning_radius)
	outline.set_shader_parameter("hide_red_edge", true)
	if kind != Kind.RINGS:
		var hue_offset := INK_HUE_OFFSETS[posmod(ink_variant, INK_HUE_OFFSETS.size())]
		outline.set_shader_parameter("ink_hue_offset", hue_offset)

	var shape := CapsuleShape2D.new()
	shape.radius = DISPLAY_WIDTHS[kind] * 0.32
	shape.height = ART_REGIONS[kind].size.length() * art_scale * 0.65
	collider.shape = shape
	collider.rotation = PI * 0.25 if kind <= Kind.CAP else 0.0
	if kind == Kind.CAP:
		speed *= CAP_SPEED_MULTIPLIER
		_make_bubble_trail()

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	elapsed += delta
	position.x -= speed * delta
	if kind == Kind.CAP:
		_update_bubble_trail()
	else:
		position.y = drift_y + sin(elapsed * 2.0) * 7.0
		sprite.rotation = sin(elapsed * 1.7) * 0.12

	if position.x < -150.0:
		queue_free()


static func art_for_kind(plastic_kind: Kind, padding: float = 0.0) -> AtlasTexture:
	return _atlas_region(ART_REGIONS[plastic_kind].grow(padding))


static func _atlas_region(region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = ART
	texture.region = region
	texture.filter_clip = true
	return texture


func _make_bubble_trail() -> void:
	var bubble_art: Array[AtlasTexture] = []
	for region in BUBBLE_REGIONS:
		bubble_art.append(_atlas_region(region))
	for index in range(BUBBLE_COUNT):
		var bubble := Sprite2D.new()
		bubble.texture = bubble_art[index % bubble_art.size()]
		bubble.z_index = -1
		add_child(bubble)
		trail.append(bubble)
	_update_bubble_trail()


func _update_bubble_trail() -> void:
	for index in range(trail.size()):
		var bubble := trail[index]
		var phase := fposmod(elapsed / BUBBLE_LIFETIME + float(index) / BUBBLE_COUNT, 1.0)
		var wobble := sin(float(index) * 2.4)
		bubble.position = Vector2(13.0 + phase * BUBBLE_LIFETIME * speed, wobble * (5.0 + 12.0 * phase))
		var width := lerpf(14.0, 2.0, phase)
		bubble.scale = Vector2.ONE * width / bubble.texture.get_width()
		bubble.modulate.a = 1.0 - phase


func _on_body_entered(body: Node2D) -> void:
	if has_hit:
		return

	if get_tree().paused:
		return

	if not body.is_in_group("player"):
		return

	if kind == Kind.CHIP_BAG or kind == Kind.SHOPPING_BAG:
		hit_player.emit(kind)
		return

	has_hit = true
	hide()
	hit_player.emit(kind)
	queue_free()


func hold_on_turtle() -> void:
	has_hit = true
	hide()
	set_deferred("monitoring", false)
	set_physics_process(false)


func drift_from_turtle(at: Vector2) -> void:
	global_position = at
	drift_y = position.y
	elapsed = 0.0
	reset_physics_interpolation()
	show()
	set_physics_process(true)


func remove_safely() -> void:
	has_hit = true
	hide()
	queue_free()
