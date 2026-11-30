extends Node2D

const JELLY_SCENE = preload("res://scenes/jelly.tscn")
const Jelly = preload("res://scripts/jelly.gd")
const Plastic = preload("res://scripts/plastic.gd")
const PLASTIC_SCENE = preload("res://scenes/plastic.tscn")
const BOX_SCENE = preload("res://scenes/box.tscn")
const SHARK_SCENE = preload("res://scenes/shark.tscn")
const NET_SCENE = preload("res://scenes/net.tscn")
const IRON_CARGO_SCENE = preload("res://scenes/iron_cargo.tscn")
const CARD_UI_SCRIPT = preload("res://scripts/card_ui.gd")
const RunTutorial = preload("res://scripts/run_tutorial.gd")
const RunRankings = preload("res://scripts/run_rankings.gd")
const RunMusic = preload("res://scripts/run_music.gd")
const ComicEnding = preload("res://scripts/comic_ending.gd")
const BubbleTransition = preload("res://scripts/bubble_transition.gd")
const BUBBLE_TRANSITION_SCENE = preload("res://scenes/bubble_transition.tscn")
const PauseMenu = preload("res://scripts/pause_menu.gd")
const MAIN_MENU_PATH := "res://scenes/Start.tscn"
const TREASURE_CUE = preload("res://assets/Prototype2/sfx/treasure-open.wav")
const CARD_USE_CUE = preload("res://assets/Prototype2/sfx/card-use.wav")
const PLASTIC_CUE = preload("res://assets/Prototype2/sfx/plastic-hit.wav")
const SHARK_BITE_CUE = preload("res://assets/Prototype2/sfx/shark-bite.wav")

const INTRO_END: float = 45.0
const CARGO_PAIR_TIME := 60.0
const CARGO_TRIPLE_TIME := 90.0
const SHARK_SPAWN_LANES := 3
const FIRST_SHARK_JITTER := 0.9
const IMPACT_SHAKE_PEAKS: Array[float] = [1.0, -0.60, 0.33, -0.15, 0.0]
const TAILWIND_DURATION := 30.0
const TAILWIND_JELLY_INTERVAL := 0.82
const TAILWIND_PLASTIC_FRACTION := 0.25
const STRENGTH_ESCAPE_PRESSES := 5

const FOOD_TIMES: Array[float] = [
	0.0, 1.6, 3.2, 4.8, 6.4,
	8.3, 10.3, 12.3, 14.3, 16.3,
	18.3, 22.3, 25.0, 28.0,
	31.0, 34.0, 37.0, 40.0, 43.0
]

const CHOKE_TIMES: Array[float] = [31.0]

const INTRO_PLASTIC_TIMES: Array[float] = [20.0, 40.0]
const INTRO_PLASTIC_KINDS: Array[Plastic.Kind] = [Plastic.Kind.CAPPED_BOTTLE, Plastic.Kind.CHIP_BAG]
const NON_RING_PLASTICS: Array[Plastic.Kind] = [
	Plastic.Kind.CAPPED_BOTTLE, Plastic.Kind.OPEN_BOTTLE, Plastic.Kind.CAP,
	Plastic.Kind.SHOPPING_BAG, Plastic.Kind.CHIP_BAG,
]
const FULL_BAG_BLOCK_DURATION := 5.0
const BAG_SIDE_ENTRY_DURATION := 0.30
const BAG_CLOSE_DURATION := 0.26
const BAG_EXIT_DURATION := 0.36

const FOOD_OFFSETS: Array[float] = [
	0.0, -35.0, 20.0, 65.0, 25.0, -40.0, 0.0
]
const JELLY_WAVE_HEIGHTS: Array[float] = [34.0, 80.0, 130.0]

@export_group("Survival")
@export var max_survival: float = 100.0
@export var survival_drain: float = 4.0
@export var jelly_recovery: float = 12.0
@export_range(0.0, 100.0, 1.0) var max_bonus_survival: float = 25.0
@export_range(0.05, 1.0, 0.05) var bonus_drain_multiplier: float = 0.5
@export_range(0.0, 1.0, 0.05) var bonus_recovery_multiplier: float = 0.5

@export_group("Water")
@export_range(0.0, 1.0) var water_top_ratio: float = 0.23
@export var spawn_vertical_margin: float = 45.0
@export var spawn_horizontal_margin: float = 160.0

@export_group("Tailwind")
## Multiplies the current scenery scroll speed while the Tailwind card is active.
@export_range(1.0, 10.0, 0.05) var tailwind_scroll_multiplier: float = 3.25

@export_group("Placeholder Textures")
@export var big_jelly_texture: Texture2D
@export var rescue_card_texture: Texture2D
@export var cleanup_card_texture: Texture2D

@export_group("Endless Difficulty")
@export_range(0.0, 1.0) var choke_chance: float = 0.25
@export var minimum_plastic_interval: float = 0.45
@export var minimum_choke_gap: float = 7.0
@export var maximum_sea_plastics: int = 12

@export_group("Plastic Hits")
@export_range(0.0, 1.0, 0.05) var bottle_heal_multiplier: float = 0.5
@export_range(1.0, 30.0, 0.5) var bottle_effect_duration: float = 8.0
@export_range(0.0, 30.0, 1.0) var cap_damage: float = 5.0
@export_range(1.0, 3.0, 0.05) var cracked_shell_damage_multiplier: float = 1.5
@export_range(1.0, 30.0, 0.5) var cracked_shell_duration: float = 6.0
@export_range(1.0, 30.0, 0.5) var bag_effect_duration: float = 5.0

@export_group("Oil")
@export_range(1.0, 12.0, 0.5) var oil_effect_duration: float = 4.0

@export_group("Shark Encounters")
@export_range(0.0, 600.0, 1.0) var first_shark_time: float = 5.0
@export_range(1.0, 120.0, 1.0) var shark_interval: float = 8.0
@export_range(1.0, 120.0, 1.0) var late_shark_interval: float = 27.0
@export_range(0.0, 600.0, 1.0) var shark_stop_time: float = 0.0
@export_range(0.0, 120.0, 1.0) var shark_shake_pixels: float = 150.0
@export_range(0.1, 1.0, 0.01) var shark_shake_duration: float = 0.52

@export_group("Seabed Boxes")
@export var first_box_time: float = 10.0
@export var endless_box_time: float = 65.0
@export var box_interval_min: float = 22.0
@export var box_interval_max: float = 32.0
@export var box_ground_offset := Vector2.ZERO
@export_range(60.0, 220.0, 1.0) var box_display_width: float = 104.0
@export_range(0.0, 0.75, 0.01) var box_burial_fraction: float = 0.35

@export_group("Fishing Nets")
@export_range(0.0, 300.0, 1.0) var first_net_time: float = 36.0
@export_range(1.0, 60.0, 0.5) var net_interval: float = 12.0
@export_range(1.0, 60.0, 0.5) var minimum_net_interval: float = 7.0
@export_range(0, 3, 1) var maximum_sea_nets: int = 2

@export_group("Iron Cargo")
@export_range(0.0, 300.0, 1.0) var first_cargo_time: float = 44.0
@export_range(8.0, 60.0, 0.5) var cargo_interval: float = 19.0
@export_range(6.0, 60.0, 0.5) var minimum_cargo_interval: float = 8.0
@export_range(0.5, 4.0, 0.1) var cargo_warning_duration: float = 1.4
@export_range(250.0, 850.0, 10.0) var cargo_fall_speed: float = 660.0
@export_range(5.0, 100.0, 1.0) var cargo_damage: float = 28.0
@export_range(0.0, 64.0, 1.0) var cargo_shake_pixels: float = 42.0
@export_range(0.1, 1.0, 0.01) var cargo_shake_duration: float = 0.46

@export_group("Debug")
@export var show_test_controls: bool = true

@onready var turtle = get_node_or_null("Turtle")
@onready var spawn_timer := get_node_or_null("SpawnTimer") as Timer
@onready var plastic_timer := get_node_or_null("PlasticTimer") as Timer
@onready var run_status = get_node_or_null("HUD/RunStatus")
@onready var bag_vision: ColorRect = $HUD/BagVision
@onready var bag_vision_material: ShaderMaterial = bag_vision.material
@onready var net_escape_prompt := get_node_or_null("HUD/NetEscapePrompt") as Label
@onready var game_over_panel := get_node_or_null("HUD/GameOverPanel") as Control
@onready var result_label := get_node_or_null("HUD/GameOverPanel/Center/Content/Board/ScoreValue") as Label
@onready var restart_button := get_node_or_null("HUD/GameOverPanel/Center/Content/Actions/RestartButton") as Button
@onready var quit_button := get_node_or_null("HUD/GameOverPanel/Center/Content/Actions/QuitButton") as Button
@onready var pause_menu: PauseMenu = $PauseUI/PauseMenu
@onready var spawn_shark_button := get_node_or_null("HUD/SpawnSharkButton") as Button
@onready var spawn_cargo_button := get_node_or_null("HUD/SpawnCargoButton") as Button
@onready var background = $Background
@onready var net_staging := get_node_or_null("NetStaging") as Node2D
@onready var tutorial: RunTutorial = $HUD/RunTutorial
@onready var run_music: RunMusic = $RunMusic
@onready var game_cues: AudioStreamPlayer = $GameCues
@onready var tailwind_lines: ColorRect = $HUD/TailwindLines
@onready var tailwind_lines_material := tailwind_lines.material as ShaderMaterial

var score: int = 0
var survival: float = 100.0
var bonus_survival: float = 0.0
var survival_time: float = 0.0
var level: int = 1

var is_game_over: bool = false
var is_selecting: bool = false
var leaving_run := false
var presentation_mode := false

var food_index: int = 0
var jelly_wave_index: int = 0
var choke_index: int = 0
var big_spawned: bool = false
var first_box_spawned: bool = false
var first_box_opened: bool = false
var endless_started: bool = false

var intro_center_y: float = 0.0
var next_box_time: float = 65.0
var next_box_variant: int = 0
var last_choke_time: float = -100.0
var next_shark_time: float = 0.0
var last_shark_spawn_lane := -1
var next_net_time: float = 0.0
var next_cargo_time: float = 0.0
var cargo_drops_remaining: int = 0
var next_cargo_variant: int = 0
var intro_plastic_index: int = 0
var reduced_healing_until: float = 0.0
var cracked_shell_until: float = 0.0
var obscured_vision_until: float = 0.0
var vision_bags: Array[Plastic] = []
var bag_sway_started_at: float = 0.0
var middle_bag_started_at: float = 0.0
var bag_exit_started_at: float = 0.0
var departing_bag_count: int = 0
var oiled_until: float = 0.0
var oil_vision_strength: float = 0.0
var tailwind_until: float = 0.0
var initial_scroll_speed: float

var cards
var eat_audio: AudioStreamPlayer
var impact_shake_tween: Tween
var impact_shake_offset: float = 0.0
var unshaken_canvas_transform := Transform2D.IDENTITY

var rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

	if not _check_setup():
		set_process(false)
		return

	rng.randomize()
	initial_scroll_speed = background.scroll_speed
	var from_menu := get_tree().has_meta(&"shellvive_from_menu")
	next_shark_time = first_shark_time + rng.randf_range(0.0, minf(first_shark_time, FIRST_SHARK_JITTER))
	next_box_time = endless_box_time
	next_net_time = first_net_time
	next_cargo_time = first_cargo_time

	survival = max_survival
	run_status.player_sprite = turtle.sprite

	game_over_panel.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	game_over_panel.hide()

	if not restart_button.pressed.is_connected(_restart_game):
		restart_button.pressed.connect(_restart_game)

	if not quit_button.pressed.is_connected(_return_to_menu):
		quit_button.pressed.connect(_return_to_menu)
	pause_menu.escape_pressed.connect(_toggle_pause_menu)
	pause_menu.resume_button.pressed.connect(_resume_run)
	pause_menu.main_menu_button.pressed.connect(_return_to_menu)

	if spawn_shark_button:
		spawn_shark_button.visible = show_test_controls and not from_menu
		spawn_shark_button.pressed.connect(_spawn_shark.bind(true))
	if spawn_cargo_button:
		spawn_cargo_button.visible = show_test_controls and not from_menu
		spawn_cargo_button.pressed.connect(_spawn_iron_cargo)

	spawn_timer.stop()
	plastic_timer.stop()

	spawn_timer.one_shot = true
	plastic_timer.one_shot = true

	if not spawn_timer.timeout.is_connected(_spawn_jellyfish):
		spawn_timer.timeout.connect(_spawn_jellyfish)

	if not plastic_timer.timeout.is_connected(_spawn_plastic):
		plastic_timer.timeout.connect(_spawn_plastic)

	cards = CARD_UI_SCRIPT.new()
	if rescue_card_texture:
		cards.card_textures[CARD_UI_SCRIPT.RESCUE] = rescue_card_texture
	if cleanup_card_texture:
		cards.card_textures[CARD_UI_SCRIPT.CLEANUP] = cleanup_card_texture
	cards.card_use_requested.connect(_on_card_use_requested)
	cards.selection_closed.connect(_on_selection_closed)
	add_child(cards)

	_create_eat_audio()
	_prepare_nets()

	var water := get_water_rect()
	var center_min: float = water.position.y + water.size.y * 0.4
	var center_max: float = water.position.y + water.size.y * 0.6

	intro_center_y = clampf(turtle.position.y, center_min, center_max)

	tutorial.teach(RunTutorial.Lesson.SWIM)
	_update_hud()
	_run_intro()


func _exit_tree() -> void:
	if impact_shake_tween and impact_shake_tween.is_valid():
		impact_shake_tween.kill()
		get_viewport().canvas_transform = unshaken_canvas_transform


func _check_setup() -> bool:
	var required: Array[String] = [
		"Turtle",
		"SpawnTimer",
		"PlasticTimer",
		"NetStaging",
		"HUD/RunStatus",
		"HUD/NetEscapePrompt",
		"HUD/GameOverPanel",
		"HUD/GameOverPanel/Center/Content/Board/ScoreValue",
		"HUD/GameOverPanel/Center/Content/Actions/RestartButton",
		"HUD/GameOverPanel/Center/Content/Actions/QuitButton"
	]

	for path in required:
		if get_node_or_null(path) == null:
			push_error("Missing node: Game/" + path)
			return false

	if not turtle.has_method("add_choking_plastic"):
		push_error("Turtle needs add_choking_plastic().")
		return false

	if not turtle.has_method("clear_choking_plastic"):
		push_error("Turtle needs clear_choking_plastic().")
		return false

	return true


func _process(delta: float) -> void:
	if is_game_over or is_selecting:
		return

	survival_time += delta
	tutorial.advance(delta, net_escape_prompt.visible)
	var speed_ramp := _speed_ramp()
	run_music.set_pace(speed_ramp)
	turtle.swim_speed_multiplier = lerpf(1.0, 1.60, speed_ramp)
	background.scroll_speed = initial_scroll_speed * lerpf(1.0, 1.65, speed_ramp)
	var tailwind := _tailwind_active()
	background.tailwind_active = tailwind
	if tailwind:
		background.scroll_speed *= tailwind_scroll_multiplier
	var line_opacity := move_toward(tailwind_lines.self_modulate.a, float(tailwind), delta * 4.5)
	tailwind_lines.self_modulate.a = line_opacity
	tailwind_lines.visible = line_opacity > 0.0
	if tailwind_lines.visible:
		tailwind_lines_material.set_shader_parameter("flow_time", survival_time * tailwind_scroll_multiplier)
	if not presentation_mode:
		background.update_pollution(survival_time)
	_update_oil_exposure()
	_update_bag_vision(delta)
	if not turtle.is_net_snared():
		_drain_survival(delta)
	level = int(survival_time / 30.0) + 1

	_update_hud()

	if survival <= 0.0:
		var affected_by_plastic: bool = turtle.choking_stacks > 0 or not vision_bags.is_empty() or survival_time < reduced_healing_until
		_end_game(ComicEnding.Cause.PLASTIC if affected_by_plastic else ComicEnding.Cause.STARVATION)
		return

	_run_intro()

	var pressure := _hazard_pressure()
	if survival_time >= next_net_time:
		var interval := lerpf(net_interval, minf(net_interval, minimum_net_interval), pressure)
		next_net_time = survival_time + (interval if _spawn_net() else 1.0)

	if survival_time >= next_shark_time and (shark_stop_time <= 0.0 or survival_time < shark_stop_time):
		var interval := late_shark_interval if survival_time >= INTRO_END else shark_interval
		next_shark_time = survival_time + (interval if _spawn_shark() else 1.0)

	if survival_time >= INTRO_END and not endless_started and not presentation_mode:
		endless_started = true
		_schedule_next_jelly()
		_schedule_next_plastic()

	if survival_time >= next_cargo_time:
		_advance_cargo_wave(pressure)

	if endless_started and survival_time >= next_box_time:
		if get_tree().get_nodes_in_group("card_box").is_empty():
			_spawn_box(false)

		next_box_time = survival_time + rng.randf_range(box_interval_min, maxf(box_interval_min, box_interval_max))


func _speed_ramp() -> float:
	return 1.0 - exp(-survival_time / 108.0)


func _tailwind_active() -> bool:
	return survival_time < tailwind_until


func _hazard_pressure() -> float:
	return 1.0 - exp(-maxf(0.0, survival_time - INTRO_END) / 42.0)


func _advance_cargo_wave(pressure: float) -> void:
	if not _spawn_iron_cargo():
		next_cargo_time = survival_time + 1.0
		return
	if cargo_drops_remaining == 0:
		cargo_drops_remaining = 1 + int(survival_time >= CARGO_PAIR_TIME) + int(survival_time >= CARGO_TRIPLE_TIME)
	cargo_drops_remaining -= 1
	var recovery := lerpf(cargo_interval, minf(cargo_interval, minimum_cargo_interval), pressure)
	var gap := maxf(2.25, cargo_warning_duration + 0.8)
	next_cargo_time = survival_time + (gap if cargo_drops_remaining > 0 else recovery)


func _drain_survival(delta: float) -> void:
	var bonus_drain := survival_drain * bonus_drain_multiplier
	if bonus_survival > 0.0 and bonus_drain > 0.0:
		var bonus_time := minf(delta, bonus_survival / bonus_drain)
		bonus_survival = maxf(0.0, bonus_survival - bonus_drain * bonus_time)
		delta -= bonus_time
	survival = maxf(0.0, survival - survival_drain * delta)


func _run_intro() -> void:
	while food_index < FOOD_TIMES.size():
		if survival_time < FOOD_TIMES[food_index]:
			break

		var offset: float = FOOD_OFFSETS[food_index % FOOD_OFFSETS.size()]

		if food_index == 7:
			offset = -95.0

		var food_position := Vector2(
			_get_spawn_x(),
			_clamp_y(intro_center_y + offset)
		)

		_create_jelly(food_position, false)
		food_index += 1

	while choke_index < CHOKE_TIMES.size():
		if survival_time < CHOKE_TIMES[choke_index]:
			break

		var water := get_water_rect()
		var spawn_y: float = water.end.y - 55.0

		var candidate := Vector2(
			_get_spawn_x(),
			_clamp_y(spawn_y)
		)

		var outside_food_lane: bool = absf(candidate.y - intro_center_y) >= 90.0

		if outside_food_lane and _position_clear(candidate, 130.0):
			_create_plastic(candidate, Plastic.Kind.RINGS)

		choke_index += 1

	if survival_time >= 20.0 and not big_spawned:
		big_spawned = true

		var big_position := Vector2(
			_get_spawn_x(),
			_clamp_y(intro_center_y + 85.0)
		)

		_create_jelly(big_position, true)

	while intro_plastic_index < INTRO_PLASTIC_TIMES.size() and survival_time >= INTRO_PLASTIC_TIMES[intro_plastic_index]:
		for attempt in range(8):
			var at := _get_spawn_position()
			if absf(at.y - intro_center_y) < 90.0 or not _position_clear(at, 110.0):
				continue
			_create_plastic(at, INTRO_PLASTIC_KINDS[intro_plastic_index])
			break
		intro_plastic_index += 1

	if survival_time >= first_box_time and not first_box_spawned:
		first_box_spawned = true
		_spawn_box(true)


func get_water_rect() -> Rect2:
	var screen := get_viewport_rect()
	var top: float = clampf(water_top_ratio, 0.0, 0.9)
	var bottom: float = get_node("Background").get_water_bottom()

	return Rect2(
		screen.position.x,
		screen.size.y * top,
		screen.size.x,
		maxf(1.0, bottom - screen.size.y * top)
	)


func get_water_bottom_at(x: float) -> float:
	return get_node("Background").get_seabed_y(x)


func _clamp_y(y: float) -> float:
	var water := get_water_rect()
	var margin: float = minf(spawn_vertical_margin, water.size.y * 0.45)

	return clampf(
		y,
		water.position.y + margin,
		water.end.y - margin
	)


func _get_spawn_x() -> float:
	return get_viewport_rect().end.x + spawn_horizontal_margin


func _get_spawn_position() -> Vector2:
	var water := get_water_rect()

	var spawn_y: float = rng.randf_range(
		_clamp_y(water.position.y),
		_clamp_y(water.end.y)
	)

	return Vector2(_get_spawn_x(), spawn_y)


func _position_clear(candidate: Vector2, clearance: float) -> bool:
	if candidate.distance_to(turtle.position) < 200.0:
		return false

	for group in ["sea_food", "sea_plastic", "card_box", "sea_shark", "sea_net"]:
		for object in get_tree().get_nodes_in_group(group):
			if object.is_queued_for_deletion():
				continue

			if candidate.distance_to(object.position) < clearance:
				return false

	return true


func _roll_jelly_appearance() -> Jelly.Appearance:
	var roll := rng.randi_range(0, 199)
	if roll < 2:
		return Jelly.Appearance.CLASSIC_SMALL
	if roll == 2:
		return Jelly.Appearance.CLASSIC_PURPLE
	return Jelly.Appearance.FILLED_CENTER if (roll % 2 == 1) else Jelly.Appearance.OPEN_CENTER


func _create_jelly(at: Vector2, big: bool) -> Jelly:
	var jelly := JELLY_SCENE.instantiate() as Jelly
	jelly.appearance = _roll_jelly_appearance()
	jelly.mark_variant = rng.randi_range(0, Jelly.BODY_INKS.size() - 1)
	var original_purple := jelly.appearance == Jelly.Appearance.CLASSIC_PURPLE
	var large_jelly := original_purple or (big and jelly.appearance != Jelly.Appearance.CLASSIC_SMALL)

	jelly.position = at
	jelly.is_big = large_jelly
	jelly.points = 30 if large_jelly else 10
	jelly.recovery = jelly_recovery * 2.0 if large_jelly else jelly_recovery
	var drift_speed := 305.0 if large_jelly else 235.0
	jelly.speed = drift_speed * lerpf(1.0, 1.32, _speed_ramp())
	jelly.wave_height = JELLY_WAVE_HEIGHTS[jelly_wave_index]
	jelly_wave_index = (jelly_wave_index + 1) % JELLY_WAVE_HEIGHTS.size()
	jelly.big_texture = big_jelly_texture
	jelly.eaten.connect(_on_jellyfish_eaten)
	var water := get_water_rect()
	var size_multiplier: float = jelly.big_size_multiplier if large_jelly else 1.0
	var margin: float = minf(jelly.display_height * size_multiplier * 0.5, water.size.y * 0.5)
	jelly.position.y = clampf(at.y, water.position.y + margin, water.end.y - margin)

	add_child(jelly)
	tutorial.teach(RunTutorial.Lesson.JELLYFISH)
	return jelly


func _create_plastic(at: Vector2, kind: Plastic.Kind) -> void:
	var plastic := PLASTIC_SCENE.instantiate() as Plastic

	plastic.position = at
	plastic.kind = kind
	plastic.speed *= lerpf(1.0, 1.62, _speed_ramp())
	if kind != Plastic.Kind.RINGS:
		plastic.ink_variant = rng.randi_range(0, Plastic.INK_HUE_OFFSETS.size() - 1)
	plastic.hit_player.connect(_on_plastic_hit.bind(plastic.ink_variant, plastic))

	add_child(plastic)
	tutorial.teach(RunTutorial.Lesson.PLASTIC)

	if kind == Plastic.Kind.RINGS:
		last_choke_time = survival_time


func _spawn_jellyfish() -> void:
	if is_game_over or is_selecting or (not endless_started and not _tailwind_active()):
		return

	var at := _get_spawn_position()
	var big: bool = rng.randf() < 0.12
	var clearance := lerpf(110.0, 86.0, _speed_ramp())

	for attempt in range(8):
		if _position_clear(at, clearance):
			_create_jelly(at, big)
			break

		at = _get_spawn_position()

	_schedule_next_jelly()


func _schedule_next_jelly() -> void:
	var interval := TAILWIND_JELLY_INTERVAL if _tailwind_active() else lerpf(1.7, 1.17, _speed_ramp())
	spawn_timer.start(interval)


func _spawn_plastic() -> void:
	if is_game_over or is_selecting or not endless_started:
		return

	if _tailwind_active() and rng.randf() >= TAILWIND_PLASTIC_FRACTION:
		_schedule_next_plastic()
		return

	var plastic_count: int = get_tree().get_nodes_in_group("sea_plastic").size()
	var pressure := _hazard_pressure()
	var water := get_water_rect()
	var corridor_y: float = water.get_center().y
	var corridor_half_width := lerpf(85.0, 24.0, pressure)
	var clearance := lerpf(120.0, 85.0, pressure)

	if plastic_count < maximum_sea_plastics:
		for attempt in range(8):
			var at := _get_spawn_position()
			if absf(at.y - corridor_y) < corridor_half_width:
				continue

			if not _position_clear(at, clearance):
				continue

			var kind: Plastic.Kind = NON_RING_PLASTICS[rng.randi_range(0, NON_RING_PLASTICS.size() - 1)]
			if survival_time - last_choke_time >= minimum_choke_gap and rng.randf() < choke_chance:
				kind = Plastic.Kind.RINGS

			_create_plastic(at, kind)
			break

	_schedule_next_plastic()


func _schedule_next_plastic() -> void:
	var average_interval := lerpf(2.25, minimum_plastic_interval, _hazard_pressure())
	var randomized_interval := average_interval * rng.randf_range(0.8, 1.2)

	plastic_timer.start(
		maxf(minimum_plastic_interval, randomized_interval)
	)


func _spawn_shark(for_test: bool = false) -> bool:
	if is_game_over or is_selecting:
		return false

	if not get_tree().get_nodes_in_group("sea_shark").is_empty():
		return false

	var water := get_water_rect()
	var shallowest := _clamp_y(water.position.y)
	var deepest := _clamp_y(water.end.y)
	var lane_count := SHARK_SPAWN_LANES - int(last_shark_spawn_lane >= 0)
	for attempt in range(8):
		var at := Vector2(_get_spawn_x(), clampf(turtle.position.y, shallowest, deepest))
		var lane := -1
		if not for_test:
			lane = rng.randi_range(0, lane_count - 1)
			if last_shark_spawn_lane >= 0 and lane >= last_shark_spawn_lane:
				lane += 1
			var depth := (lane + rng.randf_range(0.15, 0.85)) / SHARK_SPAWN_LANES
			at.y = lerpf(shallowest, deepest, depth)
		if not for_test and attempt < 7 and not _position_clear(at, 180.0):
			continue

		var shark = SHARK_SCENE.instantiate()
		shark.position = at
		shark.target = turtle
		var pace := _speed_ramp()
		shark.swim_speed *= lerpf(1.0, 1.45, pace)
		shark.sprint_speed *= lerpf(1.0, 1.34, pace)
		shark.turn_speed_degrees *= lerpf(1.0, 1.24, pace)
		shark.hit_player.connect(_on_shark_hit)
		add_child(shark)
		if lane >= 0:
			last_shark_spawn_lane = lane
		tutorial.teach(RunTutorial.Lesson.SHARK)
		return true
	return false


func _prepare_nets() -> void:
	for index in range(maximum_sea_nets):
		var net = NET_SCENE.instantiate()
		net.game = self
		net.escape_progress_changed.connect(_on_net_escape_progress)
		net.turtle_released.connect(net_escape_prompt.hide)
		net.turtle_dragged_out.connect(_on_turtle_dragged_out)
		net_staging.add_child(net)


func _spawn_net() -> bool:
	if turtle.is_net_snared() or get_tree().get_first_node_in_group("airborne_cargo"):
		return false
	var net_limit := maximum_sea_nets if _hazard_pressure() >= 0.45 else mini(maximum_sea_nets, 1)
	if get_tree().get_nodes_in_group("sea_net").size() >= net_limit:
		return false
	for net in net_staging.get_children():
		if net.is_staged():
			net.deploy(lerpf(1.0, 1.40, _speed_ramp()))
			tutorial.teach(RunTutorial.Lesson.NET)
			return true
	return false


func _spawn_iron_cargo() -> bool:
	if is_game_over or is_selecting or turtle.is_net_snared():
		return false

	var screen := get_viewport_rect()
	var cargo = IRON_CARGO_SCENE.instantiate()
	var offset: float = rng.randf_range(-0.12, 0.12) * screen.size.x
	cargo.fall_speed = cargo_fall_speed * lerpf(1.0, 1.26, _speed_ramp())
	var fall_time: float = (screen.size.y + cargo.display_width) / cargo.fall_speed
	var drop_x := _safe_cargo_x(turtle.position.x + offset, cargo.display_width * 0.5, fall_time)
	if is_inf(drop_x):
		cargo.free()
		return false

	cargo.position.x = drop_x
	cargo.game = self
	cargo.warning_duration = cargo_warning_duration
	cargo.color_variant = next_cargo_variant
	next_cargo_variant = (next_cargo_variant + 1) % cargo.INK_HUE_OFFSETS.size()
	cargo.hit_player.connect(_on_cargo_hit)
	cargo.landed.connect(_on_cargo_landed)
	add_child(cargo)
	tutorial.teach(RunTutorial.Lesson.CARGO)
	return true


func _safe_cargo_x(preferred_x: float, half_width: float, fall_time: float) -> float:
	var screen := get_viewport_rect()
	var edge_margin := maxf(screen.size.x * 0.15, half_width)
	var left := screen.position.x + edge_margin
	var right := screen.end.x - edge_margin
	var target := clampf(preferred_x, left, right)
	var candidates: Array[float] = [target, left, right]
	var blocked_spans: Array[Vector2] = []
	var padding: float = half_width + turtle.get_body_margin().x

	for net in get_tree().get_nodes_in_group("sea_net"):
		if net.state != net.State.WAITING:
			continue
		# Reserve room under the net for the whole time the cargo can hit.
		var span: Vector2 = net.capture_span_during(cargo_warning_duration, cargo_warning_duration + fall_time)
		span += Vector2(-padding, padding)
		blocked_spans.append(span)
		candidates.append(span.x)
		candidates.append(span.y)

	var closest := INF
	for x in candidates:
		if x < left or x > right or absf(x - target) >= absf(closest - target):
			continue
		if not blocked_spans.any(func(span: Vector2) -> bool: return x > span.x and x < span.y):
			closest = x
	return closest


func _on_net_escape_progress(presses: int, required: int) -> void:
	net_escape_prompt.text = "Tap SPACE to escape  %d/%d" % [presses, required]
	tutorial.hide()
	net_escape_prompt.show()


func _on_turtle_dragged_out() -> void:
	survival = 0.0
	bonus_survival = 0.0
	_update_hud()
	_end_game(ComicEnding.Cause.NET)


func _spawn_box(_first: bool) -> void:
	if is_game_over or is_selecting:
		return

	if not get_tree().get_nodes_in_group("card_box").is_empty():
		return

	var box = BOX_SCENE.instantiate()
	box.position.x = _get_spawn_x() + box_ground_offset.x
	box.environment = background
	box.speed = background.scroll_speed
	box.ground_offset = box_ground_offset
	box.display_width = box_display_width
	box.burial_fraction = box_burial_fraction
	box.seaweed_variant = rng.randi_range(0, 7)
	box.art_variant = next_box_variant
	next_box_variant = (next_box_variant + 1) % box.INK_VARIANTS.size()

	box.opened.connect(_on_box_opened)
	add_child(box)


func _on_box_opened() -> void:
	if is_game_over or is_selecting:
		return

	_play_cue(TREASURE_CUE, -9.0)
	is_selecting = true
	cards.open_offer(CARD_UI_SCRIPT.EMPTY if first_box_opened else CARD_UI_SCRIPT.TAILWIND)
	first_box_opened = true


func _on_selection_closed() -> void:
	is_selecting = false


func _on_card_use_requested(slot: int, kind: int) -> void:
	if is_game_over or is_selecting:
		return

	var applied := false
	var message := ""
	match kind:
		CARD_UI_SCRIPT.RESCUE:
			applied = turtle.choking_stacks > 0 or not vision_bags.is_empty()
			if applied:
				turtle.clear_choking_plastic()
				obscured_vision_until = survival_time
				_update_bag_vision(0.0)
			message = "Rescued" if applied else "No attached plastic"
		CARD_UI_SCRIPT.CLEANUP:
			applied = _clear_floating_hazards()
			message = "Sea cleaned" if applied else "Sea is clear"
		CARD_UI_SCRIPT.TAILWIND:
			if turtle.is_net_snared():
				message = "Caught in net"
			elif _tailwind_active():
				message = "Tailwind active"
			else:
				tailwind_until = survival_time + TAILWIND_DURATION
				if spawn_timer.is_stopped() or spawn_timer.time_left > 0.18:
					spawn_timer.start(0.18)
				applied = true
				message = "Tailwind"
		CARD_UI_SCRIPT.STRENGTH:
			if turtle.is_net_snared():
				applied = turtle.snare_source.lower_escape_requirement(STRENGTH_ESCAPE_PRESSES)
			else:
				message = "No net"

	if applied:
		cards.consume_slot(slot)
		_play_cue(CARD_USE_CUE, -10.0)
	if not message.is_empty():
		_floating_text(message, turtle.global_position, Color.AQUAMARINE if applied else Color.WHITE)


func _clear_floating_hazards() -> bool:
	var cleared := false
	for group in [&"sea_plastic", &"sea_net"]:
		for target in get_tree().get_nodes_in_group(group):
			if target.is_queued_for_deletion() or (target is Plastic and target in vision_bags):
				continue
			target.remove_safely()
			cleared = true
	return cleared


func _on_jellyfish_eaten(
	points: int,
	recovery: float,
	eaten_position: Vector2
) -> void:
	if is_game_over or is_selecting:
		return

	score += points
	if survival_time < reduced_healing_until:
		recovery *= bottle_heal_multiplier
	var base_recovery := minf(recovery, maxf(0.0, max_survival - survival))
	var bonus_recovery := minf((recovery - base_recovery) * bonus_recovery_multiplier, maxf(0.0, max_bonus_survival - bonus_survival))
	survival += base_recovery
	bonus_survival += bonus_recovery
	turtle.play_eating_animation()

	_update_hud()

	_floating_text(
		"+%d" % points,
		eaten_position,
		Color("9cffcf")
	)

	eat_audio.pitch_scale = rng.randf_range(0.95, 1.08)
	eat_audio.play()

func _on_plastic_hit(kind: Plastic.Kind, ink_variant: int = 0, plastic: Plastic = null) -> void:
	if is_game_over or is_selecting or turtle.is_net_snared():
		return

	if kind == Plastic.Kind.CHIP_BAG or kind == Plastic.Kind.SHOPPING_BAG:
		if survival_time >= obscured_vision_until and not vision_bags.is_empty():
			_release_vision_bags()
		if vision_bags.size() >= 2:
			return

	_play_cue(PLASTIC_CUE, -10.0)
	var status: String
	match kind:
		Plastic.Kind.CAPPED_BOTTLE, Plastic.Kind.OPEN_BOTTLE:
			reduced_healing_until = survival_time + bottle_effect_duration
			status = "LESS HEALING"
		Plastic.Kind.CAP:
			cracked_shell_until = survival_time + cracked_shell_duration
			_damage_player(cap_damage, ComicEnding.Cause.PLASTIC)
			status = "WEAK SHELL"
		Plastic.Kind.RINGS:
			turtle.add_choking_plastic()
			status = "SLOWED"
		Plastic.Kind.CHIP_BAG, Plastic.Kind.SHOPPING_BAG:
			vision_bags.append(plastic)
			if is_instance_valid(plastic):
				plastic.hold_on_turtle()
			if vision_bags.size() == 1:
				obscured_vision_until = survival_time + bag_effect_duration
				bag_sway_started_at = survival_time
				departing_bag_count = 0
				var left_phase := rng.randf_range(-0.48, 0.48) + PI * rng.randi_range(0, 1)
				var right_phase := left_phase + PI + rng.randf_range(-0.30, 0.30)
				bag_vision_material.set_shader_parameter("bag_phase", Vector3(left_phase, right_phase, rng.randf_range(0.0, TAU)))
				turtle.show_bag_cover(kind, ink_variant)
			else:
				middle_bag_started_at = survival_time
				obscured_vision_until = survival_time + FULL_BAG_BLOCK_DURATION
			_update_bag_vision(0.0)
			return

	if not is_game_over:
		_floating_text(status, turtle.global_position + Vector2(0.0, -26.0), Color("ffc28b"))


func _update_oil_exposure() -> void:
	if not turtle.is_net_snared() and _is_turtle_in_oil():
		if not turtle.oiled:
			_floating_text("OILED", turtle.global_position + Vector2(0.0, -36.0), Color("d3dcfb"))
		oiled_until = survival_time + oil_effect_duration
	turtle.set_oiled(survival_time < oiled_until)


func _is_turtle_in_oil() -> bool:
	return background.is_turtle_in_oil(turtle)


func _update_bag_vision(delta: float) -> void:
	if survival_time >= obscured_vision_until and not vision_bags.is_empty():
		_release_vision_bags()
	oil_vision_strength = move_toward(oil_vision_strength, 1.0 if turtle.oiled else 0.0, delta * 3.8)
	var bag_count := vision_bags.size()
	var entry_time := survival_time
	var exit_progress := 0.0
	if departing_bag_count > 0:
		exit_progress = clampf((survival_time - bag_exit_started_at) / BAG_EXIT_DURATION, 0.0, 1.0)
		if exit_progress >= 1.0:
			departing_bag_count = 0
		bag_count = departing_bag_count
		entry_time = bag_exit_started_at
	bag_vision.visible = bag_count > 0 or oil_vision_strength > 0.0
	if not bag_vision.visible:
		return

	bag_vision_material.set_shader_parameter("bag_count", bag_count)
	bag_vision_material.set_shader_parameter("bag_enter_progress", clampf((entry_time - bag_sway_started_at) / BAG_SIDE_ENTRY_DURATION, 0.0, 1.0))
	bag_vision_material.set_shader_parameter("bag_exit_progress", exit_progress)
	if bag_count == 2:
		var close_progress := clampf((entry_time - middle_bag_started_at) / BAG_CLOSE_DURATION, 0.0, 1.0)
		bag_vision_material.set_shader_parameter("bag_close_progress", close_progress)
	var screen_size := get_viewport_rect().size.max(Vector2.ONE)
	var player_uv: Vector2 = turtle.get_global_transform_with_canvas().origin / screen_size
	bag_vision_material.set_shader_parameter("viewport_size", screen_size)
	bag_vision_material.set_shader_parameter("turtle_uv", player_uv)
	bag_vision_material.set_shader_parameter("oil_strength", oil_vision_strength)
	bag_vision_material.set_shader_parameter("bag_time", survival_time - bag_sway_started_at)


func _release_vision_bags() -> void:
	departing_bag_count = vision_bags.size()
	bag_exit_started_at = obscured_vision_until
	var release_at: Vector2 = turtle.bag_cover.global_position
	for index in range(vision_bags.size()):
		var bag := vision_bags[index]
		if is_instance_valid(bag):
			bag.drift_from_turtle(release_at + Vector2(24.0, -32.0) * index)
	vision_bags.clear()
	turtle.clear_bag_cover()


func _on_shark_hit(damage: float) -> void:
	_apply_heavy_hit(damage, -shark_shake_pixels, shark_shake_duration, ComicEnding.Cause.SHARK, SHARK_BITE_CUE)


func _on_cargo_hit() -> void:
	_apply_heavy_hit(cargo_damage, cargo_shake_pixels * 0.72, cargo_shake_duration * 0.72, ComicEnding.Cause.CARGO)


func _on_cargo_landed() -> void:
	_start_impact_shake(cargo_shake_pixels, cargo_shake_duration)


func _apply_heavy_hit(
	damage: float, shake_pixels: float, shake_duration: float,
	cause: ComicEnding.Cause = ComicEnding.Cause.OTHER, sound: AudioStream = null
) -> void:
	if is_game_over or is_selecting or turtle.is_net_snared():
		return

	_start_impact_shake(shake_pixels, shake_duration)
	if sound:
		_play_cue(sound, -8.0)
	if survival_time < cracked_shell_until:
		damage *= cracked_shell_damage_multiplier
	_damage_player(damage, cause)


func _start_impact_shake(pixels: float, duration: float) -> void:
	if is_zero_approx(pixels):
		return

	if impact_shake_tween and impact_shake_tween.is_valid():
		impact_shake_tween.kill()
	else:
		unshaken_canvas_transform = get_viewport().canvas_transform

	impact_shake_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	impact_shake_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var strike_duration := duration * 0.12
	var rebound_duration := (duration - strike_duration) / (IMPACT_SHAKE_PEAKS.size() - 1)
	var previous_offset := impact_shake_offset
	for index in range(IMPACT_SHAKE_PEAKS.size()):
		var offset_y := IMPACT_SHAKE_PEAKS[index] * pixels
		var step_duration := strike_duration if index == 0 else rebound_duration
		impact_shake_tween.tween_method(_set_impact_shake, previous_offset, offset_y, step_duration)
		previous_offset = offset_y


func _set_impact_shake(offset_y: float) -> void:
	impact_shake_offset = offset_y
	# Stretch the world just enough to keep the top and bottom edges covered.
	var padding: float = absf(offset_y)
	var height: float = maxf(1.0, get_viewport_rect().size.y)
	var shake := Transform2D(
		Vector2.RIGHT,
		Vector2(0.0, 1.0 + 2.0 * padding / height),
		Vector2(0.0, offset_y - padding)
	)
	get_viewport().canvas_transform = shake * unshaken_canvas_transform


func _damage_player(damage: float, cause: ComicEnding.Cause = ComicEnding.Cause.OTHER) -> void:
	if is_game_over or is_selecting or turtle.is_net_snared():
		return

	var absorbed := minf(damage, bonus_survival)
	bonus_survival -= absorbed
	survival = maxf(0.0, survival - (damage - absorbed))

	_floating_text(
		"-%d" % int(damage),
		turtle.global_position,
		Color("ff8c8c")
	)

	_update_hud()

	if survival <= 0.0:
		_end_game(cause)


func _floating_text(
	message: String,
	at: Vector2,
	color: Color
) -> void:
	var label := Label.new()

	label.text = message
	label.modulate = color
	label.add_theme_font_size_override("font_size", 24)
	label.z_index = 10

	add_child(label)
	label.global_position = at + Vector2(-20, -45)

	var tween := create_tween().set_parallel(true)

	tween.tween_property(
		label,
		"position:y",
		label.position.y - 45.0,
		0.8
	)

	tween.tween_property(
		label,
		"modulate:a",
		0.0,
		0.8
	)

	tween.chain().tween_callback(label.queue_free)


func _play_cue(sound: AudioStream, volume_db: float) -> void:
	if not game_cues.playing:
		game_cues.play()
	var playback := game_cues.get_stream_playback() as AudioStreamPlaybackPolyphonic
	playback.play_stream(sound, 0.0, volume_db)


func _create_eat_audio() -> void:
	var sample_rate: int = 22050
	var duration: float = 0.14
	var sample_count: int = int(sample_rate * duration)

	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var time: float = float(i) / float(sample_rate)
		var envelope: float = pow(sin(PI * float(i) / float(sample_count)), 2.0)
		var phase: float = TAU * (600.0 * time + 1800.0 * time * time)
		var wave_value: float = sin(phase)
		var sample: int = int(7000.0 * wave_value * envelope)

		data.encode_s16(i * 2, sample)

	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = sample_rate
	sound.stereo = false
	sound.data = data

	eat_audio = AudioStreamPlayer.new()
	eat_audio.stream = sound
	eat_audio.volume_db = -8.0
	eat_audio.max_polyphony = 4

	add_child(eat_audio)


func _update_hud() -> void:
	run_status.set_score(score)
	run_status.set_health(survival, max_survival, bonus_survival, max_bonus_survival)

	if spawn_shark_button:
		spawn_shark_button.disabled = not get_tree().get_nodes_in_group("sea_shark").is_empty()
	if spawn_cargo_button:
		spawn_cargo_button.disabled = is_game_over or is_selecting or turtle.is_net_snared()


func _end_game(cause: ComicEnding.Cause = ComicEnding.Cause.OTHER) -> void:
	if is_game_over:
		return

	is_game_over = true
	if not presentation_mode and get_tree().has_meta(&"shellvive_from_menu"):
		RunRankings.record(get_tree(), score, survival_time)

	eat_audio.stop()
	run_music.stop()
	spawn_timer.stop()
	plastic_timer.stop()

	cards.disable_for_game_over()
	tailwind_lines.hide()
	net_escape_prompt.hide()
	tutorial.hide()
	restart_button.disabled = true
	quit_button.disabled = true
	get_tree().paused = true
	if cause != ComicEnding.Cause.OTHER:
		var ending := ComicEnding.new()
		ending.cause = cause
		add_child(ending)
		ending.results_covered.connect(_show_run_results, CONNECT_ONE_SHOT)
		ending.finished.connect(_enable_results_buttons, CONNECT_ONE_SHOT)
		ending.play()
	else:
		var wipe := BUBBLE_TRANSITION_SCENE.instantiate() as BubbleTransition
		add_child(wipe)
		wipe.play_rising(_show_run_results, _enable_results_buttons)


func _show_run_results() -> void:
	result_label.text = str(score)
	result_label.add_theme_font_size_override("font_size", mini(108, floori(720.0 / result_label.text.length())))
	game_over_panel.show()


func _enable_results_buttons() -> void:
	restart_button.disabled = false
	quit_button.disabled = false
	restart_button.grab_focus()


func _toggle_pause_menu() -> void:
	if leaving_run or is_game_over or is_selecting or (get_tree().paused and not pause_menu.visible):
		return
	get_viewport().set_input_as_handled()
	if pause_menu.visible:
		_resume_run()
		return
	get_tree().paused = true
	run_music.stream_paused = true
	pause_menu.show()
	pause_menu.resume_button.grab_focus()


func _resume_run() -> void:
	if leaving_run or not pause_menu.visible:
		return
	pause_menu.hide()
	run_music.stream_paused = false
	get_tree().paused = false


func _restart_game() -> void:
	_leave_run(scene_file_path, tutorial.active)


func _return_to_menu() -> void:
	_leave_run(MAIN_MENU_PATH)


func _leave_run(scene_path: String, replay_tutorial: bool = false) -> void:
	if leaving_run:
		return
	var destination := load(scene_path) as PackedScene
	if destination == null:
		push_error("Could not load the next scene: " + scene_path)
		return
	leaving_run = true
	_set_navigation_disabled(true)
	if replay_tutorial:
		get_tree().set_meta(RunTutorial.REPLAY_TUTORIAL, true)
	var wipe := BUBBLE_TRANSITION_SCENE.instantiate() as BubbleTransition
	wipe.scene_change_failed.connect(_on_leave_failed.bind(replay_tutorial))
	get_tree().root.add_child(wipe)
	wipe.play(destination, true)


func _set_navigation_disabled(disabled: bool) -> void:
	for button in [restart_button, quit_button, pause_menu.resume_button, pause_menu.main_menu_button]:
		button.disabled = disabled


func _on_leave_failed(error: Error, replay_tutorial: bool) -> void:
	if replay_tutorial:
		get_tree().remove_meta(RunTutorial.REPLAY_TUTORIAL)
	leaving_run = false
	_set_navigation_disabled(false)
	if pause_menu.visible:
		pause_menu.resume_button.grab_focus()
	else:
		restart_button.grab_focus()
	push_error("Could not change scenes (%s)." % error_string(error))
