extends Node2D

enum SectionKind { SAND, SHARK, OIL, OIL_DOUBLE, OIL_TRIPLE, LITTER }

@export var scroll_speed: float = 150.0
@export_range(0.0, 1.0, 0.05) var ocean_scroll_ratio: float = 0.25
@export var mirror_ocean_tiles: bool = true
@export_range(0.55, 0.76, 0.01) var seabed_surface_ratio: float = 0.74
@export_range(1.0, 10.0, 0.5) var transition_duration: float = 4.0

const SOURCE_SURFACE_Y: float = 1120.0
const TAILWIND_OCEAN_SCROLL_RATIO := 0.88
const TAILWIND_BLEND_RATE := 4.5
const DEAD_SHARK_TEXTURE = preload("res://assets/Prototype2/environment/belly_up_shark_marker.png")
const OilSpill = preload("res://scripts/oil_spill.gd")
const SEABED_SHADOW = preload("res://assets/Prototype2/environment/seabed_shadow.tres")
const SECTION_POOL_SIZE := 3
const OIL_SECTION_ANCHOR := 0.39
const OIL_BARREL_COUNTS: Dictionary[SectionKind, int] = {
	SectionKind.OIL: 1,
	SectionKind.OIL_DOUBLE: 2,
	SectionKind.OIL_TRIPLE: 3,
}
const SHARK_SECTION_ANCHOR := 0.68
const SHARK_REST_DEPTH := 112.0
const SeabedLitter = preload("res://scripts/seabed_litter.gd")
const POLLUTION_STAGE_SECONDS := 120.0
const SEABED_BATCH_SIZE := 8
# The number of litter and resting-shark sections in each batch.
const POLLUTED_SECTIONS: Array[Vector2i] = [
	Vector2i.ZERO, Vector2i(3, 2), Vector2i(4, 2), Vector2i(4, 3),
]
const ROCK_ATLAS = preload("res://assets/Prototype2/environment/watercolor_rocks.png")
const BACKGROUND_ROCK_TEXTURE = preload("res://assets/Prototype2/environment/seabed_pillar.png")
const BACKGROUND_ROCK_Z: int = -7
const ROCK_REGIONS: Array[Rect2] = [Rect2(58, 302, 437, 281), Rect2(606, 221, 736, 373), Rect2(1508, 114, 605, 491)]
const DISTANT_ROCK_ATLAS = preload("res://assets/Prototype2/environment/distant_rocks.png")
const DISTANT_ROCK_REGIONS: Array[Rect2] = [
	Rect2(275, 290, 268, 282), Rect2(821, 175, 241, 393), Rect2(1351, 324, 563, 249),
]
# Each entry gives the horizontal fraction of a tile and height in seabed source pixels.
const DISTANT_ROCK_PLACEMENTS: Array[Vector2] = [
	Vector2(0.075, 128.0), Vector2(0.48, 155.0), Vector2(0.75, 110.0),
]
const ALTERNATE_DISTANT_ROCK_PLACEMENTS: Array[Vector2] = [
	Vector2(0.62, 120.0), Vector2(0.19, 135.0), Vector2(0.89, 95.0),
]
const DISTANT_ROCK_Z: int = -8
const SeaweedPatch = preload("res://scripts/seaweed_patch.gd")
const SEAWEED_PLACEMENTS: Array[Vector2] = [Vector2(207, 1.57), Vector2(766, 1.25), Vector2(1175, 1.78), Vector2(1712, 1.45)]
const ALTERNATE_SEAWEED_PLACEMENTS: Array[Vector2] = [Vector2(255, 1.43), Vector2(617, 1.81), Vector2(1132, 1.31), Vector2(1727, 1.63)]

@export_group("Seabed Decoration")
@export_range(0.5, 1.5, 0.05) var rock_size_scale: float = 1.0
@export_range(0.0, 1.0, 0.01) var rock_shadow_opacity: float = 0.54
@export_range(0.08, 0.30, 0.01) var background_rock_width_ratio: float = 0.24
@export_range(0.75, 1.6, 0.05) var background_rock_height_scale: float = 1.25
@export_range(0.5, 1.5, 0.05) var seaweed_size_scale: float = 1.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var seabed: Sprite2D = $Seabed
@onready var hard_seabed: Sprite2D = $HardSeabed

var ocean_tiles: Array[Sprite2D] = []
var seabed_tiles: Array[Sprite2D] = []
var hard_tiles: Array[Sprite2D] = []
var background_pillars: Array[Sprite2D] = []
var rock_litter_first_index: int = -1
var section_tiles: Array[Node2D] = []
var section_indices: Array[int] = []
var section_kinds: Array[SectionKind] = []
var pollution_starts: Array[int] = []
var upcoming_oil_sections: Array[SectionKind] = []
var barrel_variant_offset := randi_range(0, OilSpill.BARREL_ANGLES.size() - 1)
var litter_layout_offset: int = [SeabedLitter.BAG_ROCK_LAYOUT, SeabedLitter.BOTTLE_ROCK_LAYOUT].pick_random()
var environment_scale := Vector2.ONE
var image_origin := Vector2.ZERO
var world_distance: float = 0.0
var ocean_distance: float = 0.0
var tailwind_active := false
var tailwind_ocean_blend := 0.0
var hard_amount: float = 0.0
var viewport_size := Vector2.ZERO
var seabed_image: Image:
	get:
		if seabed_image == null:
			seabed_image = seabed.texture.get_image()
		return seabed_image
var seabed_profile: Curve
var seabed_relief: float
var rock_shadow_texture: GradientTexture2D
var seabed_rock_textures: Array[AtlasTexture] = []


func _ready() -> void:
	position = Vector2.ZERO
	scale = Vector2.ONE
	rotation = 0.0
	z_index = -10
	var sand_material := seabed.material as ShaderMaterial
	var profile_texture: CurveTexture = sand_material.get_shader_parameter("surface_profile")
	seabed_profile = profile_texture.curve
	seabed_relief = sand_material.get_shader_parameter("surface_relief")
	ocean_tiles = _make_tiles(sprite, mirror_ocean_tiles)
	seabed_tiles = _make_tiles(seabed)
	hard_tiles = _make_tiles(hard_seabed)
	_add_distant_rocks()
	_add_seabed_rocks()
	_add_seaweed()
	_prepare_sections()
	_fit_background()
	get_viewport().size_changed.connect(_fit_background)


func _make_tiles(first: Sprite2D, mirror: bool = true) -> Array[Sprite2D]:
	var tiles: Array[Sprite2D] = [first]
	first.centered = false
	for index in range(1, 3):
		var tile := first.duplicate() as Sprite2D
		tile.name = first.name + str(index)
		tile.flip_h = mirror and index % 2 == 1
		add_child(tile)
		tiles.append(tile)
	return tiles


func _add_distant_rocks() -> void:
	var textures := _rock_cutouts(DISTANT_ROCK_ATLAS, DISTANT_ROCK_REGIONS)
	var ocean_size := sprite.texture.get_size()
	var source_to_ocean := ocean_size / seabed.texture.get_size()
	var baseline_y := (SOURCE_SURFACE_Y + 38.0) * source_to_ocean.y
	for tile_index in range(ocean_tiles.size()):
		var tile := ocean_tiles[tile_index]
		var alternate := tile_index % 2 == 1
		var placements := ALTERNATE_DISTANT_ROCK_PLACEMENTS if alternate else DISTANT_ROCK_PLACEMENTS
		for index in range(textures.size()):
			var placement := placements[index]
			var texture := textures[index]
			var rock := Sprite2D.new()
			rock.name = "DistantRock%d" % (index + 1)
			rock.texture = texture
			rock.z_as_relative = false
			rock.z_index = DISTANT_ROCK_Z
			rock.position = Vector2(placement.x * ocean_size.x, baseline_y)
			rock.offset.y = -texture.get_height() * 0.5
			rock.scale = source_to_ocean * placement.y / texture.get_height()
			rock.flip_h = alternate
			rock.modulate = Color(0.56, 0.75, 1.0, 0.50)
			tile.add_child(rock)


func _rock_cutouts(atlas: Texture2D, regions: Array[Rect2]) -> Array[AtlasTexture]:
	var textures: Array[AtlasTexture] = []
	for region in regions:
		var rock := AtlasTexture.new()
		rock.atlas = atlas
		rock.region = region
		rock.filter_clip = true
		textures.append(rock)
	return textures


func _add_seabed_rocks() -> void:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.4, 0.76, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
	rock_shadow_texture = GradientTexture2D.new()
	rock_shadow_texture.gradient = fade
	rock_shadow_texture.fill = GradientTexture2D.FILL_RADIAL
	rock_shadow_texture.fill_from = Vector2(0.5, 0.5)
	rock_shadow_texture.fill_to = Vector2(1.0, 0.5)

	seabed_rock_textures = _rock_cutouts(ROCK_ATLAS, ROCK_REGIONS)
	var slate := seabed_rock_textures[0]
	var ochre := seabed_rock_textures[1]
	var green := seabed_rock_textures[2]
	for tile in seabed_tiles:
		var background_rock_width: float = tile.texture.get_width() * background_rock_width_ratio
		var pillar_base := Vector2(560.0, _seabed_source_y(560.0) + 38.0)
		var pillar := _add_rock(tile, BACKGROUND_ROCK_TEXTURE, pillar_base, background_rock_width, BACKGROUND_ROCK_Z)
		pillar.scale.y *= background_rock_height_scale
		background_pillars.append(pillar)
		if tile.flip_h:
			_add_rock(tile, green, Vector2(361, 1295), 65.0)
			_add_rock(tile, ochre, Vector2(784, 1342), 84.0)
			_add_rock(tile, slate, Vector2(858, 1354), 50.0)
			_add_rock(tile, slate, Vector2(1870, 1410), 42.0)
		else:
			_add_rock(tile, slate, Vector2(302, 1305), 72.0)
			_add_rock(tile, ochre, Vector2(1020, 1380), 100.0)
			_add_rock(tile, green, Vector2(1104, 1388), 78.0)


func _add_rock(tile: Sprite2D, texture: Texture2D, at: Vector2, width: float, layer: int = -1) -> Sprite2D:
	var rock := Sprite2D.new()
	rock.texture = texture
	rock.z_as_relative = false
	rock.z_index = layer
	rock.position = at
	rock.flip_h = tile.flip_h
	if tile.flip_h:
		rock.position.x = tile.texture.get_width() - at.x
	rock.offset.y = -texture.get_height() * 0.5
	rock.scale = Vector2.ONE * width * rock_size_scale / texture.get_width()

	var shadow := Sprite2D.new()
	shadow.name = "ContactShadow"
	shadow.texture = rock_shadow_texture
	shadow.show_behind_parent = true
	var size: Vector2 = texture.get_size()
	shadow.position = Vector2(size.x * 0.09, -size.y * 0.016)
	shadow.scale = Vector2(size.x * 1.35, size.x * 0.25) / rock_shadow_texture.get_size()
	shadow.modulate = Color(0.25, 0.19, 0.14, rock_shadow_opacity)
	rock.add_child(shadow)
	tile.add_child(rock)
	return rock


func _add_seaweed() -> void:
	var tile_width: float = seabed.texture.get_width()
	for tile in seabed_tiles:
		var mirrored := tile.flip_h
		var placements := ALTERNATE_SEAWEED_PLACEMENTS if mirrored else SEAWEED_PLACEMENTS
		var height_at := func(x: float) -> float: return _seabed_source_y(tile_width - x if mirrored else x)
		for index in range(placements.size()):
			var placement: Vector2 = placements[index]
			var patch := SeaweedPatch.new()
			patch.name = "SeaweedPatch%d" % (index + 1)
			patch.z_as_relative = false
			patch.z_index = -5
			patch.position = Vector2(placement.x, height_at.call(placement.x))
			patch.plant(index + (placements.size() if mirrored else 0), placement.y * seaweed_size_scale)
			patch.seat_on_floor(height_at, patch.position.x, patch.position.y, 15.0)
			tile.add_child(patch)


func _prepare_sections() -> void:
	for index in range(SECTION_POOL_SIZE):
		var tile := Node2D.new()
		tile.name = "SeabedSection%d" % (index + 1)
		tile.z_as_relative = false
		tile.z_index = -1
		add_child(tile)
		section_tiles.append(tile)
		section_indices.append(-1)


func update_pollution(elapsed: float) -> void:
	var stage := mini(POLLUTED_SECTIONS.size() - 1, floori(elapsed / POLLUTION_STAGE_SECONDS))
	if stage <= pollution_starts.size():
		return

	# Keep every section already within the screen exactly as it was.
	var first_offscreen := ceili(world_distance / viewport_size.x) + 1
	while pollution_starts.size() < stage:
		pollution_starts.append(first_offscreen)
	if section_kinds.size() > first_offscreen:
		section_kinds.resize(first_offscreen)
	for slot in range(section_indices.size()):
		if section_indices[slot] >= first_offscreen:
			section_indices[slot] = -1
	rock_litter_first_index = -1


func _section_kind(world_index: int) -> SectionKind:
	while world_index >= section_kinds.size():
		var batch_start := section_kinds.size()
		var stage := _litter_stage(batch_start)
		if stage == 0:
			section_kinds.append(SectionKind.SAND)
			continue
		# A stage change can replace an offscreen shark while its oil spill is already visible.
		if not section_kinds.is_empty() and OIL_BARREL_COUNTS.has(section_kinds.back()):
			section_kinds.append(SectionKind.SHARK)
			continue
		if upcoming_oil_sections.is_empty():
			upcoming_oil_sections.assign(OIL_BARREL_COUNTS.keys())
			upcoming_oil_sections.shuffle()
		var counts := POLLUTED_SECTIONS[stage]
		var oil_kind: SectionKind = upcoming_oil_sections.pop_back()
		var choices: Array[SectionKind] = [oil_kind]
		for index in range(counts.x):
			choices.append(SectionKind.LITTER)
		for index in range(counts.y - 1):
			choices.append(SectionKind.SHARK)
		while choices.size() < SEABED_BATCH_SIZE - 1:
			choices.append(SectionKind.SAND)
		choices.shuffle()
		if batch_start == pollution_starts[stage - 1]:
			choices.erase(SectionKind.LITTER)
			choices.erase(oil_kind)
			choices.push_front(oil_kind)
			choices.push_front(SectionKind.LITTER)
		choices.insert(choices.find(oil_kind) + 1, SectionKind.SHARK)
		if stage < pollution_starts.size():
			choices.resize(mini(choices.size(), pollution_starts[stage] - batch_start))
		section_kinds.append_array(choices)
	return section_kinds[world_index]


func _litter_stage(world_index: int) -> int:
	var stage := 0
	for first_index in pollution_starts:
		if world_index < first_index:
			break
		stage += 1
	return stage


func _update_rock_litter(first_index: int) -> void:
	if first_index == rock_litter_first_index:
		return
	rock_litter_first_index = first_index
	for slot in range(background_pillars.size()):
		var pillar := background_pillars[slot]
		var old := pillar.get_node_or_null("CaughtWaste")
		if old:
			pillar.remove_child(old)
			old.queue_free()
		var world_index := first_index + slot
		var stage := _litter_stage(world_index)
		if stage > 0:
			SeabedLitter.hang_on_rock(pillar, stage, world_index)


func _assign_section(tile: Node2D, kind: SectionKind, world_index: int) -> void:
	if tile.get_child_count() > 0:
		var old_feature := tile.get_child(0)
		tile.remove_child(old_feature)
		old_feature.queue_free()
	match kind:
		SectionKind.SHARK:
			var pair := Node2D.new()
			pair.name = "BellyUpSharks"
			pair.add_child(_make_resting_shark(-89.0, 166.0, false))
			pair.add_child(_make_resting_shark(89.0, 152.0, true))
			tile.add_child(pair)
		SectionKind.OIL, SectionKind.OIL_DOUBLE, SectionKind.OIL_TRIPLE:
			var oil := OilSpill.new()
			oil.name = "OilSpill"
			var earlier_sections := section_kinds.slice(0, world_index)
			var earlier_spills := 0
			for oil_kind in OIL_BARREL_COUNTS:
				earlier_spills += earlier_sections.count(oil_kind)
			oil.barrel_variant = (earlier_spills + barrel_variant_offset) % OilSpill.BARREL_ANGLES.size()
			oil.barrel_count = OIL_BARREL_COUNTS[kind]
			tile.add_child(oil)
		SectionKind.LITTER:
			var litter := SeabedLitter.new()
			litter.name = "SeabedLitter"
			var earlier_litter := section_kinds.slice(0, world_index).count(SectionKind.LITTER)
			var layout_index := (litter_layout_offset + earlier_litter) % SeabedLitter.FLOOR_LAYOUTS.size()
			var stage := _litter_stage(world_index)
			litter.scatter(layout_index, stage, world_index)
			litter.add_special_rock(layout_index, seabed_rock_textures, world_index, stage)
			tile.add_child(litter)


func _make_resting_shark(local_x: float, width: float, mirrored: bool) -> Sprite2D:
	var shark := Sprite2D.new()
	shark.texture = DEAD_SHARK_TEXTURE
	shark.flip_h = mirrored
	shark.scale = Vector2.ONE * width / DEAD_SHARK_TEXTURE.get_width()
	shark.offset.y = -DEAD_SHARK_TEXTURE.get_height() * 0.5
	shark.position.x = local_x
	var shadow := Sprite2D.new()
	shadow.texture = SEABED_SHADOW
	shadow.show_behind_parent = true
	shadow.position = Vector2(48.0 if mirrored else -48.0, -235.0)
	shadow.scale = Vector2(830.0, 138.0) / SEABED_SHADOW.get_size()
	shadow.modulate = Color(0.18, 0.15, 0.12, 0.44)
	shark.add_child(shadow)
	return shark


func _layout_sections() -> void:
	var width := viewport_size.x
	var first_index := maxi(0, floori(world_distance / width))
	var feature_scale := minf(width / 1280.0, viewport_size.y / 720.0)
	for world_index in range(first_index, first_index + section_tiles.size()):
		var slot := world_index % section_tiles.size()
		var tile := section_tiles[slot]
		var kind := _section_kind(world_index)
		var recycled := section_indices[slot] != world_index
		if recycled:
			section_indices[slot] = world_index
			_assign_section(tile, kind, world_index)
		var is_oil_section := OIL_BARREL_COUNTS.has(kind)
		var anchor := OIL_SECTION_ANCHOR if is_oil_section else SHARK_SECTION_ANCHOR
		if kind == SectionKind.LITTER:
			anchor = 0.5
		var x := (world_index + anchor) * width - world_distance
		tile.position = Vector2(x, get_seabed_y(x))
		tile.scale = Vector2.ONE * feature_scale
		if kind == SectionKind.SHARK:
			for shark: Sprite2D in tile.get_child(0).get_children():
				var ground := get_seabed_y(shark.global_position.x)
				shark.global_position.y = ground + SHARK_REST_DEPTH * feature_scale
		elif is_oil_section:
			var oil := tile.get_child(0) as OilSpill
			oil.seat_barrels_on_sand(get_seabed_y)
		elif kind == SectionKind.LITTER:
			var litter := tile.get_child(0) as SeabedLitter
			litter.seat_on_sand(get_seabed_y, width)
		if recycled:
			tile.reset_physics_interpolation()


func is_turtle_in_oil(turtle: Node2D) -> bool:
	for tile in section_tiles:
		if tile.get_child_count() == 0:
			continue
		var spill := tile.get_child(0) as OilSpill
		if spill and spill.overlaps_body(turtle):
			return true
	return false


func _fit_background() -> void:
	var screen: Vector2 = get_viewport_rect().size
	if viewport_size.x > 0.0:
		world_distance *= screen.x / viewport_size.x
		ocean_distance *= screen.x / viewport_size.x
	viewport_size = screen
	var image_size: Vector2 = seabed.texture.get_size()
	environment_scale = Vector2(
		screen.x / image_size.x,
		screen.y * (1.0 - seabed_surface_ratio) / (image_size.y - SOURCE_SURFACE_Y)
	)
	image_origin = Vector2(0.0, screen.y - image_size.y * environment_scale.y)
	var ocean_scale: Vector2 = image_size * environment_scale / sprite.texture.get_size()
	for tile in ocean_tiles:
		tile.scale = ocean_scale
	for tiles in [seabed_tiles, hard_tiles]:
		for tile in tiles:
			tile.scale = environment_scale
	_layout_tiles()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	world_distance += scroll_speed * delta
	tailwind_ocean_blend = move_toward(tailwind_ocean_blend, float(tailwind_active), TAILWIND_BLEND_RATE * delta)
	# Bring the distant water and rocks forward during the boost without jumping tile positions.
	var fast_ocean_ratio := maxf(ocean_scroll_ratio, TAILWIND_OCEAN_SCROLL_RATIO)
	var ocean_ratio := lerpf(ocean_scroll_ratio, fast_ocean_ratio, tailwind_ocean_blend)
	ocean_distance += scroll_speed * ocean_ratio * delta
	var stages := float(POLLUTED_SECTIONS.size() - 1)
	var sand_shade := pollution_starts.size() / stages
	hard_amount = move_toward(hard_amount, sand_shade, delta / (transition_duration * stages))
	_layout_tiles()


func _layout_tiles() -> void:
	var repeat_width: float = viewport_size.x * 2.0
	var ocean_left: float = -fposmod(ocean_distance, repeat_width)
	var seabed_left: float = -fposmod(world_distance, repeat_width)
	for index in range(3):
		var base_x: float = index * viewport_size.x
		var ocean_at := image_origin + Vector2(base_x + ocean_left, 0.0)
		var sand_at := image_origin + Vector2(base_x + seabed_left, 0.0)
		_place_repeating_tile(ocean_tiles[index], ocean_at)
		_place_repeating_tile(seabed_tiles[index], sand_at)
		_place_repeating_tile(hard_tiles[index], sand_at)
		hard_tiles[index].modulate.a = hard_amount
	_update_rock_litter(floori(world_distance / repeat_width) * 2)
	_layout_sections()


func _place_repeating_tile(tile: Sprite2D, at: Vector2) -> void:
	var wrapped := absf(tile.position.x - at.x) > viewport_size.x
	tile.position = at
	if wrapped:
		tile.reset_physics_interpolation()


func get_water_bottom() -> float:
	return get_viewport_rect().size.y * seabed_surface_ratio


func _source_x(screen_x: float) -> float:
	var x: float = fposmod(screen_x + world_distance, viewport_size.x * 2.0)
	if x > viewport_size.x:
		x = viewport_size.x * 2.0 - x
	return clampf(x / environment_scale.x, 0.0, seabed.texture.get_width() - 1.0)


func _surface_pixel(screen_x: float) -> int:
	var image := seabed_image
	var x: int = int(_source_x(screen_x))
	for y in range(int(SOURCE_SURFACE_Y) - 180, image.get_height()):
		if image.get_pixel(x, y).a >= 0.9:
			return y
	return int(SOURCE_SURFACE_Y)


func _seabed_source_y(source_x: float) -> float:
	var profile_y: float = seabed_profile.sample_baked(source_x / seabed.texture.get_width())
	return SOURCE_SURFACE_Y + (profile_y - 0.5) * seabed_relief


func get_seabed_y(screen_x: float) -> float:
	return image_origin.y + _seabed_source_y(_source_x(screen_x)) * environment_scale.y


func get_sand_patch(screen_x: float, size: Vector2, top_y: float = NAN) -> AtlasTexture:
	var patch := AtlasTexture.new()
	patch.atlas = seabed.texture
	var source_size: Vector2 = size / environment_scale
	var x: float = clampf(_source_x(screen_x) - source_size.x * 0.5, 0, seabed.texture.get_width() - source_size.x)
	var y := _surface_pixel(screen_x) + 12.0 if is_nan(top_y) else (top_y - image_origin.y) / environment_scale.y
	y = clampf(y, 0.0, seabed.texture.get_height() - source_size.y)
	patch.region = Rect2(Vector2(x, y), source_size)
	return patch
