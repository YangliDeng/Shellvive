@tool
extends Node2D

const ATLAS = preload("res://assets/Prototype2/environment/seaweed_marker.png")
const REGIONS: Array[Rect2] = [Rect2(381, 41, 147, 700), Rect2(837, 129, 259, 609), Rect2(1357, 207, 356, 531)]
const SWAY_ANGLES := [0.0, 5.0, 0.0, -5.0]
const SWAY_HOLD_SECONDS := 0.32

# Root offset, height, outward tilt, and atlas region for each bunch.
const REAR: Array[Vector4] = [
	Vector4(-31, 109, -28, 0), Vector4(-21, 127, -12, 1), Vector4(-4, 143, -5, 0),
	Vector4(14, 131, 11, 0), Vector4(30, 106, 27, 1),
]
const FRONT: Array[Vector4] = [
	Vector4(-30, 75, -35, 1), Vector4(-25, 92, -19, 0), Vector4(22, 101, 18, 1),
	Vector4(34, 76, 35, 0), Vector4(9, 29, 16, 2),
]

static var frond_textures: Array[AtlasTexture] = []

var rest_angles := PackedFloat32Array()
var sway_elapsed: float = 0.0
var sway_step: int = 0


func plant(variant: int, size_ratio: float) -> void:
	if frond_textures.is_empty():
		for region in REGIONS:
			var texture := AtlasTexture.new()
			texture.atlas = ATLAS
			texture.region = region
			texture.filter_clip = true
			frond_textures.append(texture)

	var variation := RandomNumberGenerator.new()
	variation.seed = 60589 + variant
	var facing: float = -1.0 if variant % 2 == 1 else 1.0
	for entry in REAR:
		_add_frond(entry, size_ratio, facing, variation, -1)
	for entry in FRONT:
		_add_frond(entry, size_ratio, facing, variation, 1)
	sway_step = variant % SWAY_ANGLES.size()
	sway_elapsed = sway_step * SWAY_HOLD_SECONDS
	_apply_sway()


func _add_frond(entry: Vector4, size_ratio: float, facing: float, variation: RandomNumberGenerator, layer: int) -> void:
	var frond := Sprite2D.new()
	frond.texture = frond_textures[int(entry.w)]
	frond.offset.y = -frond.texture.get_height() * 0.5
	frond.flip_h = facing < 0.0
	frond.position.x = (entry.x + variation.randf_range(-5.0, 5.0)) * size_ratio * facing
	frond.rotation_degrees = (entry.z + variation.randf_range(-5.0, 5.0)) * facing
	var height: float = entry.y * size_ratio * variation.randf_range(0.88, 1.12)
	frond.scale = Vector2(1.13, 1.0) * height / frond.texture.get_height()
	frond.z_index = layer
	frond.modulate = Color(0.69, 0.81, 0.78) if layer < 0 else Color.WHITE
	rest_angles.append(frond.rotation_degrees)
	add_child(frond)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	sway_elapsed = fposmod(sway_elapsed + delta, SWAY_ANGLES.size() * SWAY_HOLD_SECONDS)
	var step := floori(sway_elapsed / SWAY_HOLD_SECONDS)
	if step != sway_step:
		sway_step = step
		_apply_sway()


func _apply_sway() -> void:
	for index in range(rest_angles.size()):
		var frond: Sprite2D = get_child(index)
		var frame: int = (sway_step + int(index % 3 == 0)) % SWAY_ANGLES.size()
		frond.rotation_degrees = rest_angles[index] + SWAY_ANGLES[frame]


func seat_on_floor(height_at: Callable, base_x: float, base_y: float, root_depth: float) -> void:
	for frond: Sprite2D in get_children():
		var surface: float = height_at.call(base_x + frond.position.x)
		frond.position.y = surface - base_y + root_depth
