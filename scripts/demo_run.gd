extends "res://scripts/game.gd"

enum Scenario { JELLYFISH, PLASTIC, SUPPLY_BOX, FISHING_NET, SHARK, CARGO, OIL_SPILL }

const Shark = preload("res://scripts/shark.gd")
const Net = preload("res://scripts/net.gd")
const Cargo = preload("res://scripts/iron_cargo.gd")
const Crate = preload("res://scripts/box.gd")
const OilSpill = preload("res://scripts/oil_spill.gd")
const LABELS := ["Jellyfish", "Plastic", "Supply box", "Fishing net", "Shark", "Cargo", "Oil spill"]
const PLASTIC_NAMES: Dictionary[Plastic.Kind, String] = {
	Plastic.Kind.CAPPED_BOTTLE: "Capped bottle",
	Plastic.Kind.OPEN_BOTTLE: "Open bottle",
	Plastic.Kind.CAP: "Bottle cap",
	Plastic.Kind.RINGS: "Plastic rings",
	Plastic.Kind.CHIP_BAG: "Chip bag",
	Plastic.Kind.SHOPPING_BAG: "Shopping bag",
}
const CUES := [
	"Swim with WASD and eat a jellyfish to refill the survival bar.",
	"Choose a plastic item on the right to spawn it ahead of the turtle.",
	"Choose a card on the right to equip it, then click its slot to use it.",
	"Tap Space to tear the net and collect the jellyfish caught inside it.",
	"Watch for the shark’s warning and swim out of its path.",
	"Watch the red shadow and swim sideways before the cargo lands.",
	"Swim above the leaking barrel to avoid the oil plume and slowdown.",
]

@onready var demo_hud: CanvasLayer = $DemoHUD
@onready var cue: Label = $DemoHUD/Dock/Presenter/Content/Cue
@onready var scenarios: HBoxContainer = $DemoHUD/Dock/Presenter/Content/Scenarios
@onready var options: PanelContainer = $DemoHUD/Options
@onready var options_heading: Label = $DemoHUD/Options/Content/Heading
@onready var plastic_options: VBoxContainer = $DemoHUD/Options/Content/Plastic
@onready var card_options: GridContainer = $DemoHUD/Options/Content/Cards

var oil_spill: OilSpill
var oil_world_x := 0.0


func _ready() -> void:
	presentation_mode = true
	tutorial.active = false
	show_test_controls = false
	survival_drain = 0.0
	super._ready()
	next_shark_time = INF
	next_net_time = INF
	next_cargo_time = INF
	next_box_time = INF
	for i in range(LABELS.size()):
		var button := Button.new()
		button.text = "%d  %s" % [i + 1, LABELS[i]]
		button.custom_minimum_size = Vector2(112, 36)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.toggle_mode = true
		button.pressed.connect(_show_scenario.bind(i))
		scenarios.add_child(button)
	_build_option_buttons()
	_show_scenario(Scenario.JELLYFISH)


func _run_intro() -> void:
	# The presenter chooses which encounters appear and when.
	pass


func _physics_process(_delta: float) -> void:
	if is_instance_valid(oil_spill):
		_place_demo_oil()


func _speed_ramp() -> float:
	return 0.0


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = event.keycode - KEY_1
		if index >= 0 and index < LABELS.size():
			get_viewport().set_input_as_handled()
			_show_scenario(index)


func _show_scenario(index: int) -> void:
	if is_game_over or leaving_run or get_tree().paused:
		return
	_clear_scenario()
	for button: Button in scenarios.get_children():
		button.set_pressed_no_signal(button.get_index() == index)
	cue.text = "Demo   ·   " + CUES[index]
	plastic_options.visible = index == Scenario.PLASTIC
	card_options.visible = index == Scenario.SUPPLY_BOX
	options.visible = plastic_options.visible or card_options.visible
	if options.visible:
		options_heading.text = "Spawn plastic" if plastic_options.visible else "Equip a card"
		options.reset_size()
	var water := get_water_rect()
	var at := Vector2(water.position.x + water.size.x * 0.33, water.get_center().y)
	turtle.position = at
	turtle.reset_physics_interpolation()
	match index:
		Scenario.JELLYFISH:
			var jelly := _create_jelly(at + Vector2(300, 0), false)
			jelly.wave_height = 10.0
			jelly._fit_cruise_wave()
			_create_jelly(at + Vector2(535, -57), true)
		Scenario.SUPPLY_BOX:
			_spawn_box(true)
			var crate := get_tree().get_first_node_in_group("card_box") as Crate
			crate.position.x = at.x + water.size.x * 0.28
			crate._sit_on_seabed()
			crate.reset_physics_interpolation()
		Scenario.FISHING_NET:
			_prepare_net_demo()
		Scenario.SHARK:
			_spawn_shark(true)
			var shark := get_tree().get_first_node_in_group("sea_shark") as Shark
			shark.position.x = water.end.x + 30.0
			shark.warning_duration = 1.65
			shark.reset_physics_interpolation()
		Scenario.CARGO:
			_spawn_iron_cargo()
		Scenario.OIL_SPILL:
			_place_leaking_barrel(water)
	_update_hud()


func _build_option_buttons() -> void:
	for kind in PLASTIC_NAMES:
		var button := cards._make_icon_button(Vector2(268, 52)) as Button
		button.focus_mode = Control.FOCUS_NONE
		button.text = PLASTIC_NAMES[kind]
		button.icon = Plastic.art_for_kind(kind)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("h_separation", 12)
		button.pressed.connect(_spawn_demo_plastic.bind(kind))
		plastic_options.add_child(button)
	for kind in CARD_UI_SCRIPT.CARD_NAMES:
		var button := cards._make_icon_button(Vector2(130, 190)) as Button
		button.focus_mode = Control.FOCUS_NONE
		button.icon = cards.card_textures[kind]
		button.tooltip_text = CARD_UI_SCRIPT.CARD_NAMES[kind]
		button.pressed.connect(_equip_demo_card.bind(kind))
		card_options.add_child(button)


func _spawn_demo_plastic(kind: Plastic.Kind) -> void:
	var water := get_water_rect()
	var x := minf(turtle.position.x + water.size.x * 0.23, water.end.x + 48.0)
	_create_plastic(Vector2(x, _clamp_y(turtle.position.y)), kind)


func _equip_demo_card(kind: int) -> void:
	var slot := 0 if kind == CARD_UI_SCRIPT.TAILWIND else 1
	cards.inventory[slot] = kind
	cards._refresh_slots()
	cue.text = "Demo   ·   %s equipped. Click slot %d at the top right to use it." % [CARD_UI_SCRIPT.CARD_NAMES[kind], slot + 1]


func _prepare_net_demo() -> void:
	if not _spawn_net():
		return
	var net := get_tree().get_first_node_in_group("sea_net") as Net
	var screen := get_viewport_rect()
	net.drifted_screen_widths = (net.position.x - screen.get_center().x) / screen.size.x
	net._place_net()
	net.reset_physics_interpolation()
	var anchor := net.sprite.to_global(net.sprite.texture.get_size() * Net.TURTLE_ANCHOR)
	turtle.position = anchor
	turtle.reset_physics_interpolation()
	var jelly := _create_jelly(anchor + Vector2(-120, 22), false)
	net._on_area_entered(jelly)
	net._on_body_entered(turtle)
	# Give the presenter time to explain the net before demonstrating the escape.
	net.turtle_haul_speed = 0.0


func _place_leaking_barrel(water: Rect2) -> void:
	oil_world_x = water.position.x + water.size.x * 0.73 + background.world_distance
	oil_spill = OilSpill.new()
	oil_spill.z_index = -1
	add_child(oil_spill)
	_place_demo_oil()
	oil_spill.reset_physics_interpolation()
	turtle.position.y = lerpf(water.position.y, water.end.y, 0.75)
	turtle.reset_physics_interpolation()


func _place_demo_oil() -> void:
	var x: float = oil_world_x - background.world_distance
	oil_spill.position = Vector2(x, get_water_bottom_at(x))
	oil_spill.seat_barrels_on_sand(get_water_bottom_at)


func _is_turtle_in_oil() -> bool:
	return is_instance_valid(oil_spill) and oil_spill.overlaps_body(turtle)


func _clear_scenario() -> void:
	for net: Net in net_staging.get_children():
		if not net.is_staged():
			net.remove_safely()
	for item in get_children():
		if item is Jelly or item is Plastic or item is Shark or item is Cargo or item is Crate or item is OilSpill:
			item.queue_free()
			remove_child(item)
	oil_spill = null
	spawn_timer.stop()
	tailwind_until = 0.0
	first_box_opened = false
	cards.inventory.fill(CARD_UI_SCRIPT.EMPTY)
	cards.inventory[0] = CARD_UI_SCRIPT.TAILWIND
	cards._refresh_slots()
	vision_bags.clear()
	departing_bag_count = 0
	reduced_healing_until = 0.0
	cracked_shell_until = 0.0
	oiled_until = 0.0
	oil_vision_strength = 0.0
	turtle.set_oiled(false)
	turtle.clear_bag_cover()
	turtle.clear_choking_plastic()
	_update_bag_vision(0.0)
	turtle.velocity = Vector2.ZERO
	survival = max_survival * 0.65
	bonus_survival = 0.0
	if impact_shake_tween and impact_shake_tween.is_valid():
		impact_shake_tween.kill()
		_set_impact_shake(0.0)


func _end_game(cause: ComicEnding.Cause = ComicEnding.Cause.OTHER) -> void:
	demo_hud.hide()
	super._end_game(cause)
