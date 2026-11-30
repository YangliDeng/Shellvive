extends Node2D

const Plastic = preload("res://scripts/plastic.gd")
const PLASTIC_SHADER = preload("res://scripts/plastic_outline.gdshader")
const SHADOW = preload("res://assets/Prototype2/environment/seabed_shadow.tres")
const BAG_ROCK_LAYOUT := 1
const BOTTLE_ROCK_LAYOUT := 4

const FLOOR_KINDS: Array[Plastic.Kind] = [
	Plastic.Kind.SHOPPING_BAG, Plastic.Kind.CHIP_BAG, Plastic.Kind.CAPPED_BOTTLE,
	Plastic.Kind.OPEN_BOTTLE, Plastic.Kind.SHOPPING_BAG, Plastic.Kind.CAP,
	Plastic.Kind.CHIP_BAG, Plastic.Kind.OPEN_BOTTLE, Plastic.Kind.RINGS,
]
const FLOOR_COUNTS: Array[int] = [0, 5, 7, 9]
# Later stages fill in shades between the first six colors.
const LITTER_HUE_OFFSETS: Array[float] = [
	0.0, 2.0, 4.0, 1.0, 3.0, 5.0,
	0.5, 2.5, 4.5,
	1.5, 3.5, 5.5,
]
const PALETTE_SIZE_BY_STAGE: Array[int] = [6, 6, 9, 12]
# Each placement gives its horizontal fraction, depth below the crest, tilt and size.
const FLOOR_LAYOUTS := [
	[
		Vector4(0.19, 38, -22, 0.86), Vector4(0.64, 67, 13, 0.82), Vector4(0.32, 96, -12, 0.83),
		Vector4(0.76, 38, 2, 0.79), Vector4(0.52, 36, 26, 0.67), Vector4(0.39, 104, -15, 0.62),
		Vector4(0.12, 113, 33, 0.64), Vector4(0.84, 95, -9, 0.76), Vector4(0.70, 120, 22, 0.60),
	],
	[
		Vector4(0.15, 69, 16, 0.84), Vector4(0.25, 52, -27, 0.77), Vector4(0.22, 102, 7, 0.79),
		Vector4(0.66, 74, -13, 0.85), Vector4(0.75, 39, 28, 0.73), Vector4(0.32, 83, 23, 0.67),
		Vector4(0.56, 114, 4, 0.68), Vector4(0.80, 106, 5, 0.75), Vector4(0.41, 43, 15, 0.60),
	],
	[
		Vector4(0.54, 100, -13, 0.87), Vector4(0.66, 32, -14, 0.79), Vector4(0.26, 45, 14, 0.83),
		Vector4(0.79, 91, -5, 0.79), Vector4(0.32, 108, 33, 0.68), Vector4(0.57, 63, 46, 0.66),
		Vector4(0.16, 100, -29, 0.70), Vector4(0.45, 35, -14, 0.74), Vector4(0.87, 49, 4, 0.61),
	],
	[
		Vector4(0.37, 40, 22, 0.81), Vector4(0.75, 99, 23, 0.83), Vector4(0.14, 95, 3, 0.79),
		Vector4(0.71, 46, 14, 0.81), Vector4(0.48, 104, -38, 0.65), Vector4(0.19, 51, 31, 0.68),
		Vector4(0.60, 67, -13, 0.62), Vector4(0.84, 80, -13, 0.77), Vector4(0.26, 113, -10, 0.66),
	],
	[
		Vector4(0.58, 49, -32, 0.88), Vector4(0.22, 111, 12, 0.79), Vector4(0.67, 76, -8, 0.83),
		Vector4(0.35, 53, 11, 0.76), Vector4(0.79, 116, 27, 0.71), Vector4(0.44, 105, -41, 0.68),
		Vector4(0.86, 52, 17, 0.69), Vector4(0.13, 65, 7, 0.72), Vector4(0.74, 33, -9, 0.67),
	],
	[
		Vector4(0.74, 42, 18, 0.83), Vector4(0.81, 76, -28, 0.79), Vector4(0.62, 84, 10, 0.78),
		Vector4(0.19, 49, -13, 0.83), Vector4(0.14, 115, -26, 0.68), Vector4(0.28, 75, 21, 0.67),
		Vector4(0.42, 105, 27, 0.65), Vector4(0.51, 39, -5, 0.76), Vector4(0.88, 125, 2, 0.64),
	],
]

const ROCK_KINDS: Array[Plastic.Kind] = [
	Plastic.Kind.SHOPPING_BAG, Plastic.Kind.CHIP_BAG, Plastic.Kind.CAPPED_BOTTLE, Plastic.Kind.RINGS,
]
const ROCK_SCRAP_COUNTS: Array[int] = [0, 2, 3, 4]
# Stone attachment (x, y), width, and resting tilt.
const ROCK_ATTACHMENTS: Array[Vector4] = [
	Vector4(0.773, 0.157, 57.0, -8.0),
	Vector4(0.377, 0.358, 47.0, 12.0),
	Vector4(0.696, 0.503, 54.0, -30.0),
	Vector4(0.272, 0.569, 42.0, 17.0),
]
const GRIPS: Array[Vector2] = [
	Vector2(0.24, 0.11), Vector2(0.34, 0.12), Vector2(0.82, 0.13), Vector2(0.46, 0.23),
]

static var ink_materials: Array[ShaderMaterial] = []

var placements: Array[Vector4] = []
var special_rock: Node2D
var rock_fraction: float = 0.51


func scatter(layout_index: int, stage: int, world_index: int) -> void:
	var layout: Array = FLOOR_LAYOUTS[posmod(layout_index, FLOOR_LAYOUTS.size())]
	var mirror := world_index % 2 == 1
	for index in range(FLOOR_COUNTS[stage]):
		var placement: Vector4 = layout[index]
		var kind := FLOOR_KINDS[index]
		var width := Plastic.DISPLAY_WIDTHS[kind] * placement.w
		var scrap := _make_scrap(kind, width, stage, world_index + index)
		var angle := placement.z
		if kind == Plastic.Kind.CAPPED_BOTTLE or kind == Plastic.Kind.OPEN_BOTTLE:
			angle += 43.0
		scrap.modulate = Color(0.92, 0.90, 0.83)
		scrap.flip_h = mirror
		scrap.rotation_degrees = -angle if mirror else angle
		add_child(scrap)
		if mirror:
			placement.x = 1.0 - placement.x
		placements.append(placement)

		_add_contact_shadow(scrap, scrap.texture.get_height() * 0.20)


func seat_on_sand(height_at: Callable, section_width: float) -> void:
	for index in range(placements.size()):
		var scrap := get_child(index) as Sprite2D
		var placement := placements[index]
		var screen_x := global_position.x + (placement.x - 0.5) * section_width
		var ground := float(height_at.call(screen_x))
		scrap.global_position = Vector2(screen_x, ground + placement.y * global_scale.y)
	if special_rock:
		var screen_x := global_position.x + (rock_fraction - 0.5) * section_width
		var ground := float(height_at.call(screen_x))
		special_rock.global_position = Vector2(screen_x, ground + 90.0 * global_scale.y)


func add_special_rock(layout_index: int, rocks: Array[AtlasTexture], world_index: int, stage: int) -> void:
	var bag_rock := layout_index in [BAG_ROCK_LAYOUT, BAG_ROCK_LAYOUT + 1]
	var bottle_rock := layout_index in [BOTTLE_ROCK_LAYOUT, BOTTLE_ROCK_LAYOUT + 1]
	if not bag_rock and not bottle_rock:
		return
	special_rock = Node2D.new()
	var mirrored := world_index % 2 == 1
	if mirrored:
		rock_fraction = 1.0 - rock_fraction
		special_rock.scale.x = -1.0
	add_child(special_rock)

	if bag_rock:
		special_rock.name = "BagDrapedRock"
		_add_stone(rocks[2], 107.0, Vector2(-8.0, 0.0))
		_place_rock_scrap(Plastic.Kind.SHOPPING_BAG, 40.0, Vector2(-22.0, -57.0), -24.0, stage, world_index + 2)
		_add_stone(rocks[0], 43.0, Vector2(43.0, 3.0))
	else:
		special_rock.name = "BottleWedgedRock"
		_add_stone(rocks[1], 107.0, Vector2(-20.0, 0.0))
		_place_rock_scrap(Plastic.Kind.RINGS, 29.0, Vector2(-31.0, -30.0), -14.0, stage, 0)
		_place_rock_scrap(Plastic.Kind.CAPPED_BOTTLE, 45.0, Vector2(25.0, -45.0), 18.0, stage, world_index + 1)
		_add_stone(rocks[0], 59.0, Vector2(36.0, 3.0))


func _add_stone(texture: AtlasTexture, width: float, at: Vector2) -> void:
	var stone := Sprite2D.new()
	stone.texture = texture
	stone.scale = Vector2.ONE * width / texture.get_width()
	stone.offset.y = -texture.get_height() * 0.5
	stone.position = at
	special_rock.add_child(stone)
	_add_contact_shadow(stone, 1.0)


func _place_rock_scrap(kind: Plastic.Kind, width: float, at: Vector2, angle: float, stage: int, ink_variant: int) -> void:
	var scrap := _make_scrap(kind, width, stage, ink_variant)
	scrap.position = at
	scrap.rotation_degrees = angle
	scrap.modulate = Color(0.93, 0.91, 0.87)
	special_rock.add_child(scrap)


static func _add_contact_shadow(under: Sprite2D, offset_y: float) -> void:
	var shadow := Sprite2D.new()
	shadow.texture = SHADOW
	shadow.show_behind_parent = true
	shadow.rotation = -under.rotation
	shadow.position = Vector2(0.0, offset_y).rotated(-under.rotation)
	var width := under.texture.get_width()
	shadow.scale = Vector2(width * 1.16, width * 0.28) / SHADOW.get_size()
	shadow.modulate = Color(0.25, 0.20, 0.15, 0.41)
	under.add_child(shadow)


static func hang_on_rock(rock: Sprite2D, stage: int, world_index: int) -> void:
	var caught := Node2D.new()
	caught.name = "CaughtWaste"
	rock.add_child(caught)
	var rock_size := rock.texture.get_size()
	var facing := -1.0 if rock.flip_h else 1.0
	for index in range(ROCK_SCRAP_COUNTS[stage]):
		var slot := index
		if index >= 2 and world_index % 2 == 1:
			# Swap the two lower placements on alternating pillars.
			slot = ROCK_ATTACHMENTS.size() - 1 - (index - 2)
		var attachment := ROCK_ATTACHMENTS[slot]
		var scrap := _make_scrap(ROCK_KINDS[slot], attachment.z, stage, world_index + index + 3)
		var pivot := Node2D.new()
		pivot.position = Vector2((attachment.x - 0.5) * facing, attachment.y - 1.0) * rock_size
		pivot.scale = Vector2.ONE / rock.scale
		pivot.rotation_degrees = attachment.w * facing
		scrap.centered = false
		scrap.scale.x *= facing
		scrap.offset = -GRIPS[slot] * scrap.texture.get_size()
		scrap.modulate = Color(0.75, 0.83, 0.88, 0.94)
		caught.add_child(pivot)
		pivot.add_child(scrap)


static func _make_scrap(kind: Plastic.Kind, width: float, stage: int, ink_variant: int) -> Sprite2D:
	if ink_materials.is_empty():
		for hue in LITTER_HUE_OFFSETS:
			var ink := ShaderMaterial.new()
			ink.shader = PLASTIC_SHADER
			ink.set_shader_parameter("ink_hue_offset", hue)
			ink.set_shader_parameter("outline_radius", 0.0)
			ink.set_shader_parameter("outline_ink", Color.TRANSPARENT)
			ink.set_shader_parameter("hide_red_edge", true)
			ink_materials.append(ink)
	var scrap := Sprite2D.new()
	scrap.texture = Plastic.art_for_kind(kind)
	scrap.scale = Vector2.ONE * width / scrap.texture.get_width()
	var variant := 0 if kind == Plastic.Kind.RINGS else posmod(ink_variant, PALETTE_SIZE_BY_STAGE[stage])
	scrap.material = ink_materials[variant]
	return scrap
