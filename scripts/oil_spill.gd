extends Area2D

const BARREL_ART = preload("res://assets/Prototype2/environment/oil_barrel_marker.png")
const PLUME_ART = preload("res://assets/Prototype2/environment/oil_plume_marker.png")
const BARREL_SHADER = preload("res://scripts/box_art.gdshader")
const BARREL_WIDTH := 74.0
const BARREL_BURIAL_DEPTH := 34.0
const BARREL_ANGLES: Array[float] = [0.0, -36.0, 22.0]
const BARREL_HUE_OFFSETS: Array[float] = [0.0, 3.66, 0.64]
const BARREL_SPOUT_UV := Vector2(0.67, 0.04)
const BARREL_SPOUT := (BARREL_SPOUT_UV - Vector2(0.5, 1.0))
# Each pose stores the horizontal offset, burial depth, and tilt in degrees.
const BARREL_POSES := [
	[Vector3(-40.0, BARREL_BURIAL_DEPTH, 0.0)],
	[Vector3(-113.0, 32.0, -16.0), Vector3(-14.0, 34.0, 14.0)],
	[Vector3(-157.0, 34.0, -20.0), Vector3(-57.0, 28.0, 3.0), Vector3(43.0, 32.0, 18.0)],
]
const PLUME_WIDTH := 142.0
const PLUME_SCALES: Array[float] = [1.0, 1.55, 2.30]
const PLUME_ROOT_UV := Vector2(0.025, 0.95)
const SHARED_PLUME_OFFSET := Vector2(5.0, -55.0)
const SHARED_PLUME_TILT := 0.32
const STREAM_BODY_UV := Vector2(0.80, 0.41)
const STREAM_THICKNESS_SCALE := 0.034
const STREAM_RADIUS := 7.0
const DROPLET_COUNT := 3
const DROPLET_CYCLE := 2.5

var barrels: Array[Sprite2D] = []
var plume: Sprite2D
var plume_shape: CollisionShape2D
var plume_capsule := CapsuleShape2D.new()
var plume_size: Vector2
var streams: Array[Sprite2D] = []
var stream_shapes: Array[CollisionShape2D] = []
var spout_positions := PackedVector2Array()
var droplets: Array[Sprite2D] = []
var droplet_shapes: Array[CollisionShape2D] = []
var elapsed: float = 0.0
var plume_multiplier: float = 1.0
var barrel_variant: int = 0
var barrel_count: int = 1


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = false

	barrel_count = clampi(barrel_count, 1, BARREL_POSES.size())
	_make_barrels()
	spout_positions.resize(barrel_count)
	if barrel_count > 1:
		_make_streams()
	plume = _make_plume_sprite("OilPlume")
	plume_multiplier = PLUME_SCALES[barrel_count - 1]
	plume.scale = Vector2.ONE * (PLUME_WIDTH * plume_multiplier / PLUME_ART.get_width())
	plume_size = PLUME_ART.get_size() * plume.scale
	plume_capsule.radius = 24.0 * plume_multiplier
	plume_capsule.height = 126.0 * plume_multiplier
	plume_shape = _add_shape(plume_capsule)

	for index in range(DROPLET_COUNT + barrel_count - 1):
		var droplet := Sprite2D.new()
		droplet.name = "OilDrop%d" % (index + 1)
		droplet.texture = PLUME_ART
		droplet.flip_h = index % 2 == 1
		add_child(droplet)
		droplets.append(droplet)
		var circle := CircleShape2D.new()
		circle.radius = 5.0
		droplet_shapes.append(_add_shape(circle))
	_update_spouts()
	_update_oil()


func _make_barrels() -> void:
	for index in range(barrel_count):
		var barrel := Sprite2D.new()
		barrel.name = "Barrel" if index == 0 else "Barrel%d" % (index + 1)
		barrel.texture = BARREL_ART
		barrel.scale = Vector2.ONE * (BARREL_WIDTH / BARREL_ART.get_width())
		barrel.offset.y = -BARREL_ART.get_height() * 0.5
		barrel.z_as_relative = false
		barrel.z_index = -4
		var pose: Vector3 = BARREL_POSES[barrel_count - 1][index]
		barrel.position = Vector2(pose.x, pose.y)
		var variant := posmod(barrel_variant + index, BARREL_HUE_OFFSETS.size())
		barrel.rotation_degrees = BARREL_ANGLES[variant] if barrel_count == 1 else pose.z
		var ink := ShaderMaterial.new()
		ink.shader = BARREL_SHADER
		ink.set_shader_parameter("body_mask", BARREL_ART)
		ink.set_shader_parameter("show_outline", false)
		ink.set_shader_parameter("ink_hue_offset", BARREL_HUE_OFFSETS[variant])
		barrel.material = ink
		add_child(barrel)
		barrels.append(barrel)


func _make_plume_sprite(sprite_name: String) -> Sprite2D:
	var oil := Sprite2D.new()
	oil.name = sprite_name
	oil.texture = PLUME_ART
	oil.centered = false
	oil.offset = -PLUME_ART.get_size() * PLUME_ROOT_UV
	add_child(oil)
	return oil


func _make_streams() -> void:
	for index in range(barrel_count):
		streams.append(_make_plume_sprite("SpoutStream%d" % (index + 1)))
		var capsule := CapsuleShape2D.new()
		capsule.radius = STREAM_RADIUS
		stream_shapes.append(_add_shape(capsule))


func seat_barrels_on_sand(height_at: Callable) -> void:
	var moved := false
	for index in range(barrels.size()):
		var barrel := barrels[index]
		var pose: Vector3 = BARREL_POSES[barrel_count - 1][index]
		var ground := float(height_at.call(barrel.global_position.x))
		var base_y := ground + pose.y * global_scale.y
		if not is_equal_approx(barrel.global_position.y, base_y):
			barrel.global_position.y = base_y
			moved = true
	if moved:
		_update_spouts()
		_update_oil()


func _add_shape(shape: Shape2D) -> CollisionShape2D:
	var collider := CollisionShape2D.new()
	collider.shape = shape
	add_child(collider)
	return collider


func _physics_process(delta: float) -> void:
	elapsed += delta
	_update_oil()


func _update_spouts() -> void:
	var spout_offset := BARREL_SPOUT * BARREL_ART.get_size()
	for index in range(barrels.size()):
		spout_positions[index] = barrels[index].transform * spout_offset
	plume.position = spout_positions[0]
	if barrel_count > 1:
		plume.position += SHARED_PLUME_OFFSET


func _update_oil() -> void:
	plume.rotation = sin(elapsed * 3.2) * 0.11
	if barrel_count > 1:
		plume.rotation += SHARED_PLUME_TILT
	plume_shape.rotation = deg_to_rad(57.0) + plume.rotation
	plume_shape.position = plume.position + (plume_size * Vector2(0.52, -0.48)).rotated(plume.rotation)
	_update_streams()

	var tip := plume.position + (plume_size * Vector2(0.84, -0.7)).rotated(plume.rotation)
	for index in range(droplets.size()):
		var drop := droplets[index]
		var progress := fposmod(elapsed / DROPLET_CYCLE + float(index) / droplets.size(), 1.0)
		var drift := Vector2(28.0 + index * 11.0, -55.0 - index * 10.0)
		drop.position = tip + drift * progress + Vector2(sin(progress * TAU + index) * 8.0, 0)
		drop.rotation = progress * 0.72 + index * 1.36
		var width := lerpf(27.0 - index * 2.0, 10.0, progress) * sqrt(plume_multiplier)
		drop.scale = Vector2(width, width * 0.68) / PLUME_ART.get_size()
		drop.modulate.a = 1.0 - smoothstep(0.57, 1.0, progress)
		var collider := droplet_shapes[index]
		collider.position = drop.position
		collider.disabled = drop.modulate.a < 0.5


func _update_streams() -> void:
	var ink_run := (STREAM_BODY_UV - PLUME_ROOT_UV) * PLUME_ART.get_size()
	var ink_axis := ink_run.normalized()
	for index in range(streams.size()):
		var across_plume := float(index) / (streams.size() - 1)
		var join_uv := Vector2(0.17, 0.78).lerp(Vector2(0.76, 0.49), across_plume)
		var join := plume.position + (plume_size * (join_uv - PLUME_ROOT_UV)).rotated(plume.rotation)
		var spout := spout_positions[index]
		var run := join - spout
		var along := run / ink_run.length()
		var across := Vector2(-run.y, run.x).normalized() * STREAM_THICKNESS_SCALE
		# Stretch the original marker cutout from the spout into the shared oil.
		streams[index].transform = Transform2D(
			along * ink_axis.x - across * ink_axis.y,
			along * ink_axis.y + across * ink_axis.x,
			spout
		)
		var collider := stream_shapes[index]
		var capsule := collider.shape as CapsuleShape2D
		capsule.height = run.length() + STREAM_RADIUS * 2.0
		collider.position = (spout + join) * 0.5
		collider.rotation = run.angle() - PI * 0.5
