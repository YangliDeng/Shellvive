extends Area2D

signal hit_player(damage: float)

enum State { SWIMMING, WARNING, SPRINTING, LEAVING, CRUSHED }

@export_group("Movement")
@export_range(1.0, 500.0, 1.0) var swim_speed: float = 185.0
@export_range(1.0, 2000.0, 1.0) var sprint_speed: float = 790.0
@export_range(0.1, 5.0, 0.1) var sprint_duration: float = 1.1
@export_range(0.0, 90.0, 1.0) var turn_speed_degrees: float = 44.0

@export_group("Detection")
@export_range(50.0, 2000.0, 10.0) var sight_distance: float = 900.0
@export_range(1.0, 180.0, 1.0) var sight_angle: float = 140.0
@export_range(0.1, 5.0, 0.1) var warning_duration: float = 1.0

@export_group("Attack")
@export_range(0.0, 100.0, 1.0) var damage: float = 25.0

@export_group("Swim Animation")
@export_range(0.0, 36.0, 1.0) var tail_swing_pixels: float = 20.0
@export_range(0.0, 12.0, 0.5) var body_sway_pixels: float = 6.0

@export_group("Sound")
@export var swim_sound: AudioStream
@export var chase_sound: AudioStream

@onready var alert_mark: AnimatedSprite2D = $AlertMark
@onready var body_sprite: AnimatedSprite2D = $Body
@onready var swim_material: ShaderMaterial = body_sprite.material
@onready var swim_audio: AudioStreamPlayer2D = $SwimAudio

var target: Node2D
var state: State = State.SWIMMING
var state_time: float = 0.0
var charge_direction := Vector2.LEFT
var caught_in_net: bool = false


func _ready() -> void:
	add_to_group("sea_shark")
	alert_mark.hide()

	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node2D

	body_entered.connect(_on_body_entered)
	body_sprite.frame_changed.connect(_update_swim_frame)
	body_sprite.animation_changed.connect(_update_swim_frame)
	_update_swim_frame()
	_play_swim_sound(swim_sound)


func _play_swim_sound(sound: AudioStream) -> void:
	if sound == null:
		return
	swim_audio.stream = sound
	swim_audio.play()


func _update_swim_frame() -> void:
	var frames := body_sprite.sprite_frames
	var animation := body_sprite.animation
	var frame := frames.get_frame_texture(animation, body_sprite.frame) as AtlasTexture
	var atlas_size: Vector2 = frame.atlas.get_size()
	var region: Rect2 = frame.region
	swim_material.set_shader_parameter("frame_uv", Vector4(
		region.position.x / atlas_size.x, region.position.y / atlas_size.y,
		region.size.x / atlas_size.x, region.size.y / atlas_size.y
	))
	var pose_phase: float = TAU * body_sprite.frame / frames.get_frame_count(animation)
	swim_material.set_shader_parameter("swim_phase", pose_phase)
	swim_material.set_shader_parameter("tail_swing_pixels", tail_swing_pixels)
	swim_material.set_shader_parameter("body_sway_pixels", body_sway_pixels)
	swim_material.set_shader_parameter("motion_strength", 0.0 if animation == &"spotted" else 1.0)


func _physics_process(delta: float) -> void:
	if caught_in_net or state == State.CRUSHED:
		return
	state_time += delta

	match state:
		State.SWIMMING:
			global_position.x -= swim_speed * delta

			if _can_see_player():
				state = State.WARNING
				state_time = 0.0
				swim_audio.stop()
				body_sprite.play(&"spotted")
				alert_mark.show()
				alert_mark.play(&"alert")

		State.WARNING:
			if state_time >= warning_duration:
				if not is_instance_valid(target) or target.global_position.x >= global_position.x:
					_finish_sprint()
					return
				charge_direction = global_position.direction_to(target.global_position)
				state = State.SPRINTING
				state_time = 0.0
				alert_mark.hide()
				alert_mark.stop()
				global_rotation = Vector2.LEFT.angle_to(charge_direction)
				body_sprite.play(&"charge")
				_play_swim_sound(chase_sound)
				set_deferred("monitoring", true)

		State.SPRINTING:
			if state_time >= sprint_duration or not is_instance_valid(target):
				_finish_sprint()
			else:
				var to_player: Vector2 = target.global_position - global_position
				if to_player.x >= 0.0:
					_finish_sprint()
				else:
					var turn_limit: float = deg_to_rad(turn_speed_degrees) * delta
					var turn: float = clampf(charge_direction.angle_to(to_player), -turn_limit, turn_limit)
					charge_direction = charge_direction.rotated(turn)
					global_rotation = Vector2.LEFT.angle_to(charge_direction)
			global_position += charge_direction * sprint_speed * delta

		State.LEAVING:
			global_position += charge_direction * sprint_speed * delta

	var bounds: Rect2 = get_viewport_rect().grow(240.0)

	if global_position.x < bounds.position.x:
		queue_free()
	elif state != State.SWIMMING and not bounds.has_point(global_position):
		queue_free()


func _can_see_player() -> bool:
	if not is_instance_valid(target):
		return false

	if not get_viewport_rect().has_point(global_position):
		return false

	var to_player: Vector2 = target.global_position - global_position
	var minimum_dot: float = cos(deg_to_rad(sight_angle * 0.5))

	return (
		to_player.length_squared() <= sight_distance * sight_distance
		and Vector2.LEFT.dot(to_player.normalized()) >= minimum_dot
	)


func _finish_sprint() -> void:
	if state == State.WARNING:
		charge_direction = Vector2.LEFT
		body_sprite.play(&"swim")
	state = State.LEAVING
	swim_audio.stop()
	alert_mark.hide()
	alert_mark.stop()
	set_deferred("monitoring", false)


func retire() -> void:
	if caught_in_net or state == State.CRUSHED:
		return
	_finish_sprint()


func try_crush() -> bool:
	if caught_in_net or state == State.CRUSHED or is_queued_for_deletion():
		return false
	state = State.CRUSHED
	set_physics_process(false)
	swim_audio.stop()
	alert_mark.hide()
	alert_mark.stop()
	body_sprite.pause()
	body_sprite.modulate = Color(0.77, 0.83, 0.89)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	return true


func try_catch_in_net() -> bool:
	if caught_in_net or state == State.CRUSHED or is_queued_for_deletion():
		return false
	caught_in_net = true
	swim_audio.stop()
	alert_mark.hide()
	alert_mark.stop()
	body_sprite.pause()
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	return true


func release_from_net() -> void:
	caught_in_net = false
	set_deferred("monitorable", true)
	charge_direction = Vector2.LEFT
	body_sprite.play(&"swim")
	retire()


func _on_body_entered(body: Node2D) -> void:
	if caught_in_net or state != State.SPRINTING or get_tree().paused:
		return

	if not body.is_in_group("player"):
		return

	_finish_sprint()
	hit_player.emit(damage)
