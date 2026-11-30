extends Control

signal game_prepared

enum RunMode { STANDARD, TUTORIAL, DEMO }

const RunTutorial = preload("res://scripts/run_tutorial.gd")
const BubbleTransition = preload("res://scripts/bubble_transition.gd")
const BUBBLE_TRANSITION_SCENE = preload("res://scenes/bubble_transition.tscn")
const GAME_SCENE_PATH := "res://scenes/Game.tscn"
const DEMO_SCENE_PATH := "res://scenes/demo.tscn"

@onready var play_button: Button = $Content/Actions/Play
@onready var tutorial_button: Button = $Content/Actions/Tutorial
@onready var demo_button: Button = $Content/Actions/Demo
@onready var menu_music: AudioStreamPlayer = $MenuMusic
@onready var menu_music_level := menu_music.volume_db
@onready var turtle: AnimatedSprite2D = $Turtle/Swim
@onready var front_shark: Sprite2D = $Sharks/FrontShark
@onready var back_shark: Sprite2D = $Sharks/BackShark
@onready var front_shark_start := front_shark.position
@onready var back_shark_start := back_shark.position

var game_scene: PackedScene
var preparing_game := false
var preparation_error := OK
var swim_time := 0.0


func _ready() -> void:
	play_button.pressed.connect(_start_run.bind(play_button, RunMode.STANDARD))
	tutorial_button.pressed.connect(_start_run.bind(tutorial_button, RunMode.TUTORIAL))
	demo_button.pressed.connect(_start_run.bind(demo_button, RunMode.DEMO))
	play_button.grab_focus()
	_prepare_game()


func _process(delta: float) -> void:
	swim_time += delta
	var turtle_stroke := swim_time * 1.36
	turtle.position = Vector2(-27.0 + sin(turtle_stroke) * 36.0, sin(turtle_stroke - 0.35) * 26.0)
	turtle.rotation = -0.12 + sin(turtle_stroke + 0.75) * 0.10
	var front_stroke := swim_time * 1.18
	front_shark.position = front_shark_start + Vector2(sin(front_stroke) * 47.0, sin(front_stroke + 0.55) * 21.0)
	front_shark.rotation = -0.10 + sin(front_stroke + 1.0) * 0.10
	var back_stroke := swim_time * 0.93 + 1.7
	back_shark.position = back_shark_start + Vector2(sin(back_stroke) * 32.0, sin(back_stroke + 0.60) * 16.0)
	back_shark.rotation = -0.17 + sin(back_stroke + 0.90) * 0.09


func _prepare_game() -> void:
	preparing_game = true
	preparation_error = ResourceLoader.load_threaded_request(GAME_SCENE_PATH, "PackedScene")
	if preparation_error == OK:
		var status := ResourceLoader.load_threaded_get_status(GAME_SCENE_PATH)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			status = ResourceLoader.load_threaded_get_status(GAME_SCENE_PATH)
		if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_FAILED:
			game_scene = ResourceLoader.load_threaded_get(GAME_SCENE_PATH) as PackedScene
		if game_scene == null:
			preparation_error = ERR_CANT_OPEN
		elif DisplayServer.get_name() != "headless":
			await _warm_transition()
	preparing_game = false
	game_prepared.emit()


func _warm_transition() -> void:
	# Draw the game and bubbles once without advancing the run or drawing over the menu.
	var preview := SubViewport.new()
	preview.size = Vector2i(480, 270)
	preview.size_2d_override = Vector2i(get_viewport_rect().size)
	preview.size_2d_override_stretch = true
	preview.world_2d = World2D.new()
	preview.disable_3d = true
	preview.gui_disable_input = true
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	var game := game_scene.instantiate()
	# The hidden warm-up scene should not play over the menu soundtrack.
	game.get_node("RunMusic").process_mode = Node.PROCESS_MODE_DISABLED
	var wipe := BUBBLE_TRANSITION_SCENE.instantiate() as BubbleTransition
	preview.add_child(game)
	preview.add_child(wipe)
	add_child(preview)
	game.process_mode = Node.PROCESS_MODE_DISABLED
	wipe._set_progress(0.24)
	await RenderingServer.frame_post_draw
	preview.queue_free()


func _start_run(button: Button, mode: RunMode) -> void:
	if play_button.disabled:
		return
	_set_menu_buttons_disabled(true)
	if game_scene == null and not preparing_game:
		_prepare_game()
	if preparing_game:
		var previous_text := button.text
		button.text = "Loading"
		await game_prepared
		button.text = previous_text
	if game_scene == null:
		_on_start_failed(preparation_error)
		return

	var destination := game_scene
	if mode == RunMode.DEMO:
		destination = load(DEMO_SCENE_PATH) as PackedScene
		if destination == null:
			_on_start_failed(ERR_CANT_OPEN)
			return
	if mode == RunMode.TUTORIAL:
		get_tree().set_meta(RunTutorial.REPLAY_TUTORIAL, true)
	get_tree().set_meta(&"shellvive_from_menu", true)
	create_tween().tween_property(menu_music, "volume_db", -48.0, BubbleTransition.COVER_TIME)
	var transition := BUBBLE_TRANSITION_SCENE.instantiate() as BubbleTransition
	transition.scene_change_failed.connect(_on_start_failed)
	get_tree().root.add_child(transition)
	transition.play(destination)


func _set_menu_buttons_disabled(disabled: bool) -> void:
	for button in [play_button, tutorial_button, demo_button]:
		button.disabled = disabled


func _on_start_failed(error: Error) -> void:
	menu_music.volume_db = menu_music_level
	for key in [RunTutorial.REPLAY_TUTORIAL, &"shellvive_from_menu"]:
		if get_tree().has_meta(key):
			get_tree().remove_meta(key)
	_set_menu_buttons_disabled(false)
	play_button.grab_focus()
	push_error("Could not start the game (%s)." % error_string(error))
