extends SceneTree
## Run with Godot --headless --path . --script res://tests/shellvive_audit.gd

const Game = preload("res://scripts/game.gd")
const Cards = preload("res://scripts/card_ui.gd")
const Plastic = preload("res://scripts/plastic.gd")
const Net = preload("res://scripts/net.gd")
const Cargo = preload("res://scripts/iron_cargo.gd")
const Shark = preload("res://scripts/shark.gd")
const Background = preload("res://scripts/background.gd")
const Bubble = preload("res://scripts/bubble_transition.gd")
const Ending = preload("res://scripts/comic_ending.gd")
const Tutorial = preload("res://scripts/run_tutorial.gd")
const Menu = preload("res://scenes/Start.tscn")
const GameScene = preload("res://scenes/Game.tscn")

var count := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(condition: bool, label: String) -> void:
	count += 1
	if not condition:
		failures += 1
	print("%03d %s %s" % [count, "PASS" if condition else "FAIL", label])


func _run() -> void:
	seed(126134)
	set_meta(Tutorial.TUTORIAL_SEEN, true)
	var game := GameScene.instantiate() as Game
	root.add_child(game)
	game.set_process(false)
	game.background.set_physics_process(false)
	game.turtle.set_physics_process(false)
	game.rng.seed = 714530
	_test_buttons(game)
	_test_health(game)
	_test_swimming(game)
	await _test_cards(game)
	_test_plastic(game)
	_test_wildlife(game)
	_test_net(game)
	_test_cargo(game)
	_test_progression(game)
	await _test_audio_and_endings(game)
	paused = false
	game.free()
	# Allow the audio driver to release removed streams before quitting the engine.
	await create_timer(0.18).timeout
	print("Shellvive audit: %d/%d checks passed." % [count - failures, count])
	quit(0 if count == 100 and failures == 0 else 1)


func _test_buttons(game: Game) -> void:
	var menu := Menu.instantiate()
	root.add_child(menu)
	var buttons := [menu.play_button, menu.tutorial_button, game.restart_button, game.quit_button]
	var labels := ["Start", "Tutorial", "Restart", "Main Menu"]
	for i in range(buttons.size()):
		var button = buttons[i]
		var ink: ShaderMaterial = button.caption.material
		var shadow: Color = ink.get_shader_parameter("deep_ink")
		var highlight: Color = ink.get_shader_parameter("light_ink")
		_expect(button.caption.text == labels[i], "%s caption uses its button label" % labels[i])
		_expect(highlight == Color.WHITE and shadow.get_luminance() > 0.75, "%s lettering uses white ink" % labels[i])
	_expect(Geometry2D.triangulate_polygon(menu.play_button.outline).size() > 0, "Lily-pad outline can be filled")
	_expect(menu.play_button.caption.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Caption lets clicks reach its button")
	menu.menu_music.stop()
	menu.free()


func _test_health(game: Game) -> void:
	var status = game.run_status
	for amount in [0.0, 25.0, 50.0, 75.0, 100.0, 125.0]:
		status.set_health(amount, 100.0, 0.0, 25.0)
		_expect(is_equal_approx(status.health_fill, minf(1.0, amount / 100.0))
			and status.health_bar.visible == (amount > 0.0), "HUD health at %.0f%%" % amount)
	status.set_health(100.0, 100.0, 5.0, 25.0)
	_expect(status.bonus_bar.visible and is_equal_approx(status.bonus_fill, 0.2), "Bonus HUD uses its own capacity")
	game.survival = 80.0
	game.bonus_survival = 4.0
	game._damage_player(9.0)
	_expect(game.bonus_survival == 0.0 and game.survival == 75.0, "Bonus survival absorbs damage before base survival")
	game.bonus_survival = 2.0
	game._drain_survival(2.0)
	_expect(game.bonus_survival == 0.0 and game.survival == 71.0, "Drain spends remaining time against base health when bonus runs out")
	game.survival = 97.0
	var score := game.score
	game._on_jellyfish_eaten(10, 12.0, game.turtle.position)
	_expect(game.score == score + 10 and game.survival == 100.0 and game.bonus_survival == 4.5, "Jellyfish award points, heal to capacity, and convert overflow to bonus")


func _test_swimming(game: Game) -> void:
	var turtle = game.turtle
	var base: float = turtle.speed
	for i in range(4):
		turtle.choking_stacks = i
		var ratio: float = [1.0, 0.75, 0.5, 0.4][i]
		_expect(is_equal_approx(turtle.get_current_speed(), base * ratio), "Swim speed with %d ring stacks" % i)
		turtle.set_oiled(true)
		_expect(is_equal_approx(turtle.get_current_speed(), base * maxf(0.4, 0.65 * ratio)), "Swim speed with oil and %d ring stacks" % i)
		turtle.set_oiled(false)
	turtle.clear_choking_plastic()
	var area := game.get_water_rect()
	turtle.position = area.position - Vector2(200.0, 200.0)
	turtle.velocity = Vector2(-200.0, -200.0)
	turtle._keep_inside_water()
	_expect(turtle.position == area.position + turtle.get_body_margin() and turtle.velocity == Vector2.ZERO,
		"Surface and left boundary stop outward movement")
	turtle.position = area.end + Vector2(200.0, 200.0)
	turtle._keep_inside_water()
	_expect(is_equal_approx(turtle.position.x, area.end.x - turtle.get_body_margin().x)
		and is_equal_approx(turtle.position.y, game.get_water_bottom_at(turtle.position.x) - turtle.get_body_margin().y),
		"Right boundary and moving seabed contain the turtle")
	turtle.position = area.get_center()


func _test_cards(game: Game) -> void:
	var cards = game.cards
	for card in Cards.CARD_NAMES:
		cards.open_offer(card)
		var offers: Array[int] = cards.offered_cards
		_expect(offers.size() == 2 and offers[0] != offers[1] and card in offers, "%s can appear among two distinct offers" % Cards.CARD_NAMES[card])
		cards._close_offer()
	game._on_box_opened()
	_expect(paused and game.is_selecting and cards.overlay.visible and not cards.hotbar.visible
		and cards.slot_buttons.size() == 2 and cards.replace_buttons.size() == 2
		and cards.title.text == "Pick a card"
		and cards.offer_buttons[0].icon == Cards.CARD_BACK and cards.offer_buttons[1].icon == Cards.CARD_BACK
		and cards.offer_buttons[0].tooltip_text.is_empty() and cards.offer_buttons[1].tooltip_text.is_empty(),
		"Opening treasure pauses gameplay and shows two anonymous card backs")
	var tailwind: int = cards.offered_cards.find(Cards.TAILWIND)
	_expect(tailwind >= 0, "First treasure guarantees Tailwind")
	var chosen_index := maxi(tailwind, 0)
	cards.offer_buttons[chosen_index].pressed.emit()
	cards.offer_buttons[1 - chosen_index].pressed.emit()
	await create_timer(2.0 * Cards.FLIP_HALF_TIME + 0.10).timeout
	var revealed: bool = paused and cards.inventory[0] == Cards.EMPTY \
		and cards.offer_buttons[chosen_index].icon == cards.card_textures[Cards.TAILWIND] \
		and cards.offer_buttons[1 - chosen_index].icon == Cards.CARD_BACK
	await create_timer(Cards.REVEAL_HOLD_TIME).timeout
	_expect(revealed and not paused and not game.is_selecting and cards.inventory[0] == Cards.TAILWIND,
		"Only the chosen card flips before it fills the first available slot and resumes play")
	cards.slot_buttons[0].pressed.emit()
	var duration := game.tailwind_until - game.survival_time
	game._process(0.01)
	var pace := game._speed_ramp()
	var normal_scroll := game.initial_scroll_speed * lerpf(1.0, 1.65, pace)
	_expect(cards.inventory[0] == Cards.EMPTY and is_equal_approx(duration, 30.0)
		and is_equal_approx(game.background.scroll_speed / normal_scroll, 3.25)
		and is_equal_approx(game.turtle.swim_speed_multiplier, lerpf(1.0, 1.60, pace)),
		"Tailwind uses the card and scrolls the scenery at 3.25 times normal speed for 30 seconds")
	cards.inventory.assign([Cards.RESCUE, Cards.CLEANUP])
	game._on_box_opened()
	var replacement_index := int(cards.offered_cards[0] == Cards.CLEANUP)
	var chosen: int = cards.offered_cards[replacement_index]
	cards.offer_buttons[replacement_index].pressed.emit()
	await create_timer(2.0 * Cards.FLIP_HALF_TIME + 0.10).timeout
	_expect(paused and cards.pending_card == chosen and cards.replacement_row.visible, "A full inventory requires a replacement choice")
	cards.replace_buttons[1].pressed.emit()
	_expect(not paused and cards.inventory == [Cards.RESCUE, chosen], "Replacing a card updates only the selected slot")


func _plastic(game: Game, kind: Plastic.Kind) -> Plastic:
	game._create_plastic(game.turtle.position + Vector2(90.0, 0.0), kind)
	var item := get_nodes_in_group("sea_plastic").back() as Plastic
	item.set_physics_process(false)
	return item


func _test_plastic(game: Game) -> void:
	game.survival_time = 10.0
	game.survival = 65.0
	game.bonus_survival = 0.0
	game._on_plastic_hit(Plastic.Kind.OPEN_BOTTLE)
	game._on_jellyfish_eaten(10, 12.0, game.turtle.position)
	_expect(game.survival == 71.0, "A bottle reduces jellyfish healing")
	game.survival_time = game.reduced_healing_until
	game._on_jellyfish_eaten(10, 12.0, game.turtle.position)
	_expect(game.survival == 83.0, "The bottle penalty expires at its deadline")
	game._on_plastic_hit(Plastic.Kind.CAP)
	_expect(game.survival == 83.0 - game.cap_damage, "A cap does immediate damage")
	game._on_shark_hit(10.0)
	_expect(game.survival == 83.0 - game.cap_damage - 10.0 * game.cracked_shell_damage_multiplier,
		"A cracked shell amplifies a shark hit")
	var left := _plastic(game, Plastic.Kind.CHIP_BAG)
	var right := _plastic(game, Plastic.Kind.SHOPPING_BAG)
	var third := _plastic(game, Plastic.Kind.CHIP_BAG)
	left._on_body_entered(game.turtle)
	_expect(game.vision_bags.size() == 1 and not left.visible and game.bag_vision.visible, "First bag attaches and starts partial vision block")
	right._on_body_entered(game.turtle)
	var expiry := game.obscured_vision_until
	_expect(game.vision_bags.size() == 2 and is_equal_approx(expiry - game.survival_time, 5.0), "Second bag starts five seconds of full block")
	third._on_body_entered(game.turtle)
	_expect(game.vision_bags.size() == 2 and game.obscured_vision_until == expiry and third.visible, "Third bag leaves the existing block and timer alone")
	game.survival_time = expiry
	game._update_bag_vision(0.0)
	_expect(game.vision_bags.is_empty() and left.visible and right.visible and game.departing_bag_count == 2,
		"Released bags remain in the world while the screen pieces slide away")
	game._on_plastic_hit(Plastic.Kind.RINGS)
	game.cards.inventory[0] = Cards.RESCUE
	game._on_card_use_requested(0, Cards.RESCUE)
	_expect(game.turtle.choking_stacks == 0 and game.cards.inventory[0] == Cards.EMPTY, "Rescue removes ring stacks and uses the card")
	game.cards.inventory[0] = Cards.RESCUE
	game._on_card_use_requested(0, Cards.RESCUE)
	_expect(game.cards.inventory[0] == Cards.RESCUE, "Rescue remains available when no plastic is attached")
	for item in [left, right, third]:
		item.remove_safely()


func _test_wildlife(game: Game) -> void:
	game.jelly_wave_index = 0
	var water := game.get_water_rect()
	for i in range(3):
		game._create_jelly(water.get_center(), false)
		var jelly = get_nodes_in_group("sea_food").back()
		jelly.set_physics_process(false)
		_expect(jelly.wave_height == [34.0, 80.0, 130.0][i], "Jellyfish %d has its own wave height" % (i + 1))
		var start: Vector2 = jelly.position
		jelly._physics_process(0.08)
		_expect(jelly.position.x < start.x and not is_equal_approx(jelly.position.y, start.y), "Jellyfish %d drifts and changes depth" % (i + 1))
		jelly.queue_free()
	var shark := Game.SHARK_SCENE.instantiate() as Shark
	shark.target = game.turtle
	game.add_child(shark)
	shark.set_physics_process(false)
	shark.position = Vector2(1090.0, 335.0)
	game.turtle.position = Vector2(520.0, 335.0)
	_expect(shark._can_see_player(), "Shark sees the turtle from far ahead")
	game.turtle.position = Vector2(1160.0, 335.0)
	_expect(not shark._can_see_player(), "Shark cannot see behind itself")
	game.turtle.position = Vector2(520.0, 335.0)
	shark._physics_process(0.01)
	_expect(shark.state == Shark.State.WARNING and shark.alert_mark.visible, "Shark displays a warning before charging")
	shark._physics_process(shark.warning_duration)
	_expect(shark.state == Shark.State.SPRINTING and not shark.alert_mark.visible, "Warning ends in a directed charge")
	shark.swim_audio.stop()
	shark.queue_free()


func _test_net(game: Game) -> void:
	var deployed := game._spawn_net()
	var net := get_first_node_in_group("sea_net") as Net
	_expect(deployed and net.state == Net.State.WAITING, "A staged net deploys in the waiting state")
	net.set_physics_process(false)
	game._create_jelly(Vector2(760, 350), false)
	var food = get_nodes_in_group("sea_food").back()
	food.set_physics_process(false)
	net._on_area_entered(food)
	_expect(food.caught_in_net, "A net holds the jellyfish it catches")
	net._on_body_entered(game.turtle)
	_expect(game.turtle.is_net_snared() and game.turtle.get_current_speed() == 0.0, "A caught turtle cannot swim")
	_expect(game.net_escape_prompt.visible and game.net_escape_prompt.text.ends_with("0/10"), "Net escape prompt displays tap progress")
	var tap := InputEventKey.new()
	tap.physical_keycode = KEY_SPACE
	tap.pressed = true
	tap.echo = true
	net._input(tap)
	_expect(net.escape_presses == 0, "Holding Space does not count as repeated taps")
	game.cards.inventory[0] = Cards.STRENGTH
	game._on_card_use_requested(0, Cards.STRENGTH)
	_expect(net.capture_presses_required == 5 and game.cards.inventory[0] == Cards.EMPTY, "Strength reduces the escape requirement to five taps")
	tap.echo = false
	for i in range(4):
		net._input(tap)
	var score := game.score
	_expect(game.turtle.is_net_snared() and not food.is_eaten, "Four taps leave the turtle and jellyfish caught")
	net._input(tap)
	_expect(net.state == Net.State.TORN and not game.turtle.is_net_snared() and not game.net_escape_prompt.visible, "Fifth tap tears the net, frees the turtle, and clears the prompt")
	_expect(food.is_eaten and game.score == score + food.points, "Escaping automatically collects the trapped jellyfish")
	food.collect_from_net()
	_expect(game.score == score + food.points, "The same jellyfish cannot be collected twice")
	net.remove_safely()


func _test_cargo(game: Game) -> void:
	var width := game.get_viewport_rect().size.x
	_expect(is_equal_approx(game._safe_cargo_x(-100.0, 150.0, 1.5), width * 0.15), "Cargo stays inside the left warning margin")
	_expect(is_equal_approx(game._safe_cargo_x(width + 100.0, 150.0, 1.5), width * 0.85), "Cargo stays inside the right warning margin")
	game._spawn_net()
	var net := get_first_node_in_group("sea_net") as Net
	net.set_physics_process(false)
	net.global_position.x = width * 0.72
	_expect(is_inf(game._safe_cargo_x(width * 0.5, 150.0, 1.5)), "Cargo waits when a net blocks every safe lane")
	net.remove_safely()
	var spawned := game._spawn_iron_cargo()
	var cargo := get_first_node_in_group("airborne_cargo") as Cargo
	cargo.set_physics_process(false)
	_expect(spawned and cargo.state == Cargo.State.WARNING and not cargo.sprite.visible, "Cargo begins with a warning before its body is visible")
	cargo._physics_process(cargo.warning_duration - 0.95)
	_expect(cargo.fall_sound_started and cargo.state == Cargo.State.WARNING, "Cargo starts its sound before entering the screen")
	_expect(not game._spawn_net(), "A net waits while cargo is airborne")
	cargo._physics_process(1.0)
	_expect(cargo.state == Cargo.State.FALLING and cargo.sprite.visible, "Cargo becomes visible and falls after the warning")
	game.cracked_shell_until = 0.0
	var health := game.survival
	cargo._on_body_entered(game.turtle)
	cargo._on_body_entered(game.turtle)
	_expect(is_equal_approx(game.survival, health - game.cargo_damage), "One cargo can only damage the turtle once")
	cargo._physics_process(5.0)
	_expect(cargo.state == Cargo.State.LANDED and not cargo.is_in_group("airborne_cargo"), "Landing clears the airborne hazard")
	_expect(cargo.impact_effect.visible and not cargo.ground_shadow.visible, "Landing shows its impact effect and clears the warning shadow")
	cargo.cargo_audio.stop()
	cargo.queue_free()


func _test_progression(game: Game) -> void:
	game.survival_time = 0.0
	_expect(game._speed_ramp() == 0.0 and game._hazard_pressure() == 0.0, "A new run starts at base speed and pressure")
	game.survival_time = 90.0
	var mid_pace := game._speed_ramp()
	var mid_pressure := game._hazard_pressure()
	game.survival_time = 360.0
	_expect(game._speed_ramp() > mid_pace and game._speed_ramp() < 1.0, "Speed increases smoothly over a long run")
	_expect(game._hazard_pressure() > mid_pressure and game._hazard_pressure() < 1.0, "Hazard pressure rises through the run")
	var background: Background = game.background
	background.update_pollution(119.99)
	_expect(background.pollution_starts.is_empty(), "The first two minutes use clean seabed")
	background.update_pollution(120.0)
	var start: int = background.pollution_starts[0]
	_expect(background._section_kind(start - 1) == Background.SectionKind.SAND, "Visible sand remains clean when pollution advances")
	_expect(background._section_kind(start) == Background.SectionKind.LITTER
		and Background.OIL_BARREL_COUNTS.has(background._section_kind(start + 1))
		and background._section_kind(start + 2) == Background.SectionKind.SHARK, "First polluted stretches introduce litter, oil and then dead sharks")
	background.world_distance += background.viewport_size.x * 10.0
	background.update_pollution(240.0)
	_expect(background.pollution_starts.size() == 2, "Four minutes introduces the second pollution stage")
	background.world_distance += background.viewport_size.x * 10.0
	background.update_pollution(360.0)
	_expect(background.pollution_starts.size() == 3, "Six minutes introduces the highest pollution stage")
	game.survival_time = 20.0
	game.tailwind_until = 50.0
	game._schedule_next_jelly()
	_expect(is_equal_approx(game.spawn_timer.wait_time, Game.TAILWIND_JELLY_INTERVAL), "Tailwind schedules jellyfish more frequently")
	game.survival_time = game.tailwind_until
	game._schedule_next_jelly()
	_expect(not game._tailwind_active() and game.spawn_timer.wait_time > Game.TAILWIND_JELLY_INTERVAL, "Jellyfish return to their regular cadence when Tailwind expires")


func _test_audio_and_endings(game: Game) -> void:
	var music := game.run_music
	for i in range(3):
		var wave := music.layers.get_sync_stream(i) as AudioStreamWAV
		_expect(wave.loop_mode == AudioStreamWAV.LOOP_FORWARD and wave.loop_end > wave.loop_begin, "Music stem %d has a forward loop" % (i + 1))
	music.set_pace(0.0)
	var early_drums := music.layers.get_sync_stream_volume(1)
	var early_bass := music.layers.get_sync_stream_volume(2)
	music.set_pace(1.0)
	_expect(is_equal_approx(music.pitch_scale, 1.48) and music.layers.get_sync_stream_volume(1) > early_drums
		and music.layers.get_sync_stream_volume(2) > early_bass, "Fast play raises the tempo and brings up percussion and bass")
	game._end_game(Ending.Cause.STARVATION)
	var comic: Ending
	for child in game.get_children():
		if child is Ending:
			comic = child
	_expect(is_instance_valid(comic) and paused and not game.game_over_panel.visible, "Starvation enters its comic with the game paused")
	_expect(comic.opening_wipe.rising and not music.playing, "Starvation begins with rising bubbles and stops run music")
	_expect(Ending.PANEL_ORDER == [1, 0, 3, 2], "Comic reveals top right, top left, bottom right, then bottom left")
	comic._finish()
	_expect(comic.ended and not comic.skip_layer.visible and not game.game_over_panel.visible, "Skipping the comic starts a transition before the score appears")
	await create_timer(Bubble.COVER_TIME + Bubble.REVEAL_TIME + 0.2).timeout
	_expect(game.game_over_panel.visible and game.result_label.text == str(game.score), "The ending shows the final score after the bubble wipe")
	_expect(not game.restart_button.disabled and not game.quit_button.disabled, "Restart and Main Menu become available after the wipe")
