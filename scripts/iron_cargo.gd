extends Area2D

signal hit_player
signal landed

enum State { WARNING, FALLING, LANDED }

const BODY_SIZE := Vector2(160.0, 120.0)
# Hue offsets for red, marine blue, olive green, ochre, and teal paint.
const INK_HUE_OFFSETS: Array[float] = [0.0, 3.68, 1.28, 0.76, 2.90]
# Cloud widths exclude the transparent padding in each atlas frame.
const IMPACT_FRAME_WIDTHS: Array[float] = [373.0, 524.0, 579.0, 571.0]
const IMPACT_FRAME_BASES: Array[Vector2] = [Vector2(330, 544), Vector2(312, 544), Vector2(319, 540), Vector2(311, 542)]
const IMPACT_SAND_OVERLAP_RATIO := 0.055
const WARNING_SHADOW_COLOR := Color(0.63, 0.14, 0.07)
const FALLING_SHADOW_COLOR := Color(0.12, 0.08, 0.05)
const FALL_SOUND_LEAD := 1.0
const FALL_SOUND_TAIL := 0.10
const FALL_SOUND_DB := -12.0
const IMPACT_SOUND_DB := -8.0
const DUST_DIRECTIONS: Array[Vector2] = [
	Vector2(-1.0, -0.2), Vector2(-0.45, -1.0), Vector2(0.0, -1.0),
	Vector2(0.65, -0.75), Vector2(1.0, -0.1)
]
const DUST_OFFSETS: Array[Vector2] = [
	Vector2(-1.25, -0.25), Vector2(-0.55, -0.8), Vector2(0.1, -1.4),
	Vector2(1.05, -1.25), Vector2(1.4, -0.2)
]

@export_range(120.0, 420.0, 1.0) var display_width: float = 300.0
@export_range(0.0, 0.8, 0.05) var burial_fraction: float = 0.65
@export_range(1.5, 3.0, 0.1) var impact_width_ratio: float = 2.3
@export_range(0.0, 60.0, 1.0) var impact_ground_offset: float = 0.0
@export_range(0.0, 80.0, 1.0) var shadow_ground_offset: float = 28.0
@export_range(0.0, 1.0, 0.05) var shadow_opacity: float = 0.95

@export_group("Sound")
@export var fall_sound: AudioStream
@export var impact_sound: AudioStream

@export_group("Settling Dust")
@export_range(0.5, 6.0, 0.1) var dust_duration: float = 3.0
@export_range(20.0, 240.0, 5.0) var dust_spread: float = 120.0
@export_range(20.0, 100.0, 1.0) var dust_display_width: float = 36.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var cargo_material: ShaderMaterial = sprite.material
@onready var collider: CollisionPolygon2D = $CollisionPolygon2D
@onready var falling_effect: AnimatedSprite2D = $FallingEffect
@onready var impact_effect: AnimatedSprite2D = $ImpactEffect
@onready var settling_dust: Node2D = $SettlingDust
@onready var ground_shadow: Sprite2D = $GroundShadow
@onready var cargo_audio: AudioStreamPlayer = $CargoAudio
@onready var falling_effects: Array[AnimatedSprite2D] = [
	$FallingEffectLeft, $FallingEffect, $FallingEffectRight
]

var game: Node2D
var color_variant: int = 0
var warning_duration: float = 1.4
var fall_speed: float = 490.0
var state: State = State.WARNING
var elapsed: float = 0.0
var fall_sound_started: bool = false
var has_hit: bool = false
var half_size: Vector2
var landed_world_fraction: float = 0.0
var crushed_sharks: Array[Area2D] = []


func _ready() -> void:
	add_to_group("airborne_cargo")
	cargo_material.set_shader_parameter("ink_hue_offset", INK_HUE_OFFSETS[posmod(color_variant, INK_HUE_OFFSETS.size())])
	cargo_material.set_shader_parameter("show_outline", false)
	var size_ratio: float = display_width / BODY_SIZE.x
	sprite.scale *= size_ratio
	collider.scale = Vector2.ONE * size_ratio
	half_size = BODY_SIZE * size_ratio * 0.5
	for index in range(falling_effects.size()):
		var effect := falling_effects[index]
		effect.position.x = (index - 1) * display_width * 0.3
		effect.position.y = -half_size.y * 0.55 - effect.position.x * 0.5 - 55.0
	position.y = -half_size.y
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	impact_effect.animation_finished.connect(_finish_impact)
	impact_effect.frame_changed.connect(_fit_impact_frame)
	_fit_impact_frame()
	_update_ground_shadow()


func _physics_process(delta: float) -> void:
	if state == State.LANDED:
		_follow_seabed(delta)
		return
	elapsed += delta
	var screen := get_viewport_rect()
	position.x = clampf(position.x, screen.position.x + half_size.x, screen.end.x - half_size.x)

	match state:
		State.WARNING:
			if not fall_sound_started and elapsed >= warning_duration - FALL_SOUND_LEAD:
				fall_sound_started = true
				_play_fall_sound()
			if elapsed >= warning_duration:
				state = State.FALLING
				cargo_material.set_shader_parameter("show_outline", true)
				sprite.show()
				for index in range(falling_effects.size()):
					var effect := falling_effects[index]
					effect.show()
					effect.play(&"falling")
					effect.frame = index
				monitoring = true
		State.FALLING:
			var seabed_y: float = game.get_water_bottom_at(position.x)
			var landing_y := _landing_height(seabed_y)
			position.y = move_toward(position.y, landing_y, fall_speed * delta)
			if is_equal_approx(position.y, landing_y):
				state = State.LANDED
				remove_from_group("airborne_cargo")
				cargo_material.set_shader_parameter("show_outline", false)
				sprite.hide()
				for shark in crushed_sharks:
					shark.hide()
				landed_world_fraction = (position.x + game.background.world_distance) / screen.size.x
				elapsed = 0.0
				monitoring = false
				for effect in falling_effects:
					effect.stop()
					effect.hide()
				impact_effect.position.y = seabed_y - position.y + impact_ground_offset
				impact_effect.show()
				impact_effect.play(&"impact")
				_play_sound(impact_sound, IMPACT_SOUND_DB, 1.0)
				landed.emit()
	_update_ground_shadow()


func _play_fall_sound() -> void:
	if fall_sound == null:
		return
	var ground: float = game.get_water_bottom_at(position.x)
	var fall_time := maxf(0.05, (_landing_height(ground) - position.y) / fall_speed)
	var warning_left := maxf(0.0, warning_duration - elapsed)
	# Leave a short tail so the swell lasts until the moving seabed is reached.
	var cue_duration := warning_left + fall_time + FALL_SOUND_TAIL
	var pitch := clampf(fall_sound.get_length() / cue_duration, 0.4, 1.65)
	_play_sound(fall_sound, FALL_SOUND_DB, pitch)


func _play_sound(sound: AudioStream, volume_db: float, pitch: float) -> void:
	if sound == null:
		cargo_audio.stop()
		return
	cargo_audio.stream = sound
	cargo_audio.volume_db = volume_db
	cargo_audio.pitch_scale = pitch
	cargo_audio.play()


func _follow_seabed(delta: float) -> void:
	position.x = landed_world_fraction * get_viewport_rect().size.x - game.background.world_distance
	var ground: float = game.get_water_bottom_at(position.x)
	position.y = _landing_height(ground)
	for shark in crushed_sharks:
		shark.position.y += fall_speed * delta
	impact_effect.position.y = ground - position.y + impact_ground_offset
	settling_dust.position.y = ground - position.y
	if position.x + half_size.x < get_viewport_rect().position.x and not impact_effect.visible and not settling_dust.visible:
		queue_free()


func _fit_impact_frame() -> void:
	var frame: int = impact_effect.frame
	impact_effect.scale = _impact_frame_scale(frame)
	var texture := impact_effect.sprite_frames.get_frame_texture(&"impact", frame)
	var base := IMPACT_FRAME_BASES[frame]
	var sand_overlap: float = display_width * IMPACT_SAND_OVERLAP_RATIO / impact_effect.scale.y
	impact_effect.offset = texture.get_size() * 0.5 - base + Vector2(0.0, sand_overlap)


func _impact_frame_scale(frame: int) -> Vector2:
	var expansion: float = maxf(0.82, lerpf(0.74, 1.0, float(frame) / (IMPACT_FRAME_WIDTHS.size() - 1)))
	return Vector2.ONE * display_width * impact_width_ratio * expansion / IMPACT_FRAME_WIDTHS[frame]


func _finish_impact() -> void:
	for shark in crushed_sharks:
		shark.queue_free()
	crushed_sharks.clear()
	impact_effect.hide()
	sprite.show()
	settling_dust.position.y = game.get_water_bottom_at(position.x) - position.y
	settling_dust.show()
	var tween := create_tween().set_parallel(true)
	for index in range(DUST_DIRECTIONS.size()):
		var puff := settling_dust.get_child(index) as Sprite2D
		var direction := DUST_DIRECTIONS[index].normalized()
		puff.position = DUST_OFFSETS[index] * half_size
		puff.scale = Vector2.ONE * dust_display_width / puff.texture.get_width()
		puff.position.y = minf(puff.position.y, -puff.get_rect().end.y * puff.scale.y - 4.0)
		tween.tween_property(puff, "position", puff.position + direction * dust_spread, dust_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(puff, "modulate:a", 0.0, dust_duration)
	tween.chain().tween_callback(settling_dust.hide)


func _update_ground_shadow() -> void:
	if state == State.LANDED:
		ground_shadow.hide()
		return
	var ground: float = game.get_water_bottom_at(position.x)
	var landing_y := _landing_height(ground)
	var proximity: float = 0.15 * clampf(elapsed / warning_duration, 0.0, 1.0)
	if state != State.WARNING:
		proximity = lerpf(0.15, 1.0, clampf((position.y + half_size.y) / (landing_y + half_size.y), 0.0, 1.0))
	var width: float = display_width * lerpf(0.28, 1.25, proximity)
	ground_shadow.global_position = Vector2(global_position.x, ground + shadow_ground_offset)
	ground_shadow.scale = Vector2(width * 1.2, width * 0.22 * 1.35) / ground_shadow.texture.get_size()
	var shadow_color := WARNING_SHADOW_COLOR if state == State.WARNING else FALLING_SHADOW_COLOR
	shadow_color.a = minf(shadow_opacity, shadow_opacity * lerpf(0.64, 1.6, proximity))
	ground_shadow.modulate = shadow_color


func _landing_height(ground: float) -> float:
	return ground + half_size.y * (burial_fraction * 2.0 - 1.0)


func _on_area_entered(area: Area2D) -> void:
	if state != State.FALLING or not area.is_in_group("sea_shark"):
		return
	if area.try_crush():
		_attach_crushed_shark.call_deferred(area)


func _attach_crushed_shark(shark: Area2D) -> void:
	if not is_instance_valid(shark) or shark.is_queued_for_deletion():
		return
	shark.reparent(self)
	shark.z_index = -1
	crushed_sharks.append(shark)
	if state == State.LANDED:
		shark.hide()
		return
	var ground: float = game.get_water_bottom_at(position.x)
	var descent_left := maxf(0.01, (_landing_height(ground) - position.y) / fall_speed)
	var offset := clampf(shark.position.x, -display_width * 0.12, display_width * 0.12)
	create_tween().tween_property(shark, "position:x", offset, descent_left)


func _on_body_entered(body: Node2D) -> void:
	if state != State.FALLING or has_hit or not body.is_in_group("player"):
		return
	has_hit = true
	hit_player.emit()
