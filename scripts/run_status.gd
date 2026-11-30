extends Control

const SCORE_FONT_SIZE := 30
const COVERED_OPACITY := 0.18
const FADE_RATE := 8.0
const SCORE_INK_BOUNDS := Rect2(0.07, 0.11, 0.86, 0.79)
const HEALTH_INK_BOUNDS := Rect2(0.0, 0.04, 1.0, 0.95)
const BONUS_INK_BOUNDS := Rect2(0.0, 0.05, 1.0, 0.82)

@export_group("Score Animation")
@export_range(0.5, 1.0, 0.01) var score_shrink_scale: float = 0.84
@export_range(0.03, 0.5, 0.01) var score_animation_duration: float = 0.24

@onready var score_turtle: ColorRect = $ScoreTurtle
@onready var score_digits: Label = $ScoreTurtle/ScoreDigits
@onready var turtle_ink: ShaderMaterial = score_turtle.material
@onready var health_bar: ColorRect = $HealthBar
@onready var health_ink: ShaderMaterial = health_bar.material
@onready var bonus_bar: ColorRect = $BonusBar
@onready var bonus_ink: ShaderMaterial = bonus_bar.material

var displayed_score: int = 0
var elapsed: float = 0.0
var health_fill := 1.0
var bonus_fill := 0.0
var shown_health_fill := 1.0
var shown_bonus_fill := 0.0
var score_animation: Tween
var player_sprite: AnimatedSprite2D


func _ready() -> void:
	score_digits.resized.connect(_fit_score_digits)
	_fit_score_digits()


func set_score(score: int) -> void:
	if score == displayed_score:
		return
	if score > displayed_score:
		_animate_score()
	displayed_score = score
	score_digits.text = str(score)
	_fit_score_digits()


func _animate_score() -> void:
	if score_animation and score_animation.is_valid():
		score_animation.kill()
	score_animation = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	score_animation.tween_property(score_turtle, "scale", Vector2.ONE * score_shrink_scale, score_animation_duration / 3.0)
	score_animation.tween_property(score_turtle, "scale", Vector2.ONE, score_animation_duration * 2.0 / 3.0)


func set_health(health: float, capacity: float, bonus: float, bonus_capacity: float) -> void:
	health_fill = clampf(health / capacity, 0.0, 1.0) if capacity > 0.0 else 0.0
	bonus_fill = clampf(bonus / bonus_capacity, 0.0, 1.0) if bonus_capacity > 0.0 else 0.0
	health_bar.visible = health_fill > 0.0
	bonus_bar.visible = bonus_fill > 0.0
	if not bonus_bar.visible:
		shown_bonus_fill = 0.0
	if health_fill == 0.0:
		shown_health_fill = 0.0
		health_ink.set_shader_parameter("filled", 0.0)


func _process(delta: float) -> void:
	elapsed += delta
	turtle_ink.set_shader_parameter("elapsed", elapsed)
	var weight := 1.0 - exp(-15.0 * delta)
	shown_health_fill = lerpf(shown_health_fill, health_fill, weight)
	shown_bonus_fill = lerpf(shown_bonus_fill, bonus_fill, weight)
	health_ink.set_shader_parameter("elapsed", elapsed)
	health_ink.set_shader_parameter("filled", shown_health_fill)
	bonus_ink.set_shader_parameter("elapsed", elapsed)
	bonus_ink.set_shader_parameter("filled", shown_bonus_fill)
	_update_overlap_opacity(delta)


func _update_overlap_opacity(delta: float) -> void:
	var player_bounds := _player_bounds_in_canvas()
	var score_covered := player_bounds.intersects(_ink_bounds_in_canvas(score_turtle, SCORE_INK_BOUNDS))
	var health_bounds := HEALTH_INK_BOUNDS
	health_bounds.size.x *= shown_health_fill
	var health_covered := health_bar.visible and player_bounds.intersects(_ink_bounds_in_canvas(health_bar, health_bounds))
	if bonus_bar.visible:
		health_covered = health_covered or player_bounds.intersects(_ink_bounds_in_canvas(bonus_bar, BONUS_INK_BOUNDS))
	var score_opacity := COVERED_OPACITY if score_covered else 1.0
	var health_opacity := COVERED_OPACITY if health_covered else 1.0
	score_turtle.modulate.a = move_toward(score_turtle.modulate.a, score_opacity, FADE_RATE * delta)
	health_bar.modulate.a = move_toward(health_bar.modulate.a, health_opacity, FADE_RATE * delta)
	bonus_bar.modulate.a = health_bar.modulate.a


func _player_bounds_in_canvas() -> Rect2:
	if not is_instance_valid(player_sprite) or not player_sprite.is_visible_in_tree():
		return Rect2()
	var frames := player_sprite.sprite_frames
	var frame := frames.get_frame_texture(player_sprite.animation, player_sprite.frame)
	var frame_size := frame.get_size()
	var origin := player_sprite.offset
	if player_sprite.centered:
		origin -= frame_size * 0.5
	return player_sprite.get_global_transform_with_canvas() * Rect2(origin, frame_size)


func _ink_bounds_in_canvas(panel: Control, ink_bounds: Rect2) -> Rect2:
	var bounds := Rect2(ink_bounds.position * panel.size, ink_bounds.size * panel.size)
	return panel.get_global_transform_with_canvas() * bounds


func _fit_score_digits() -> void:
	var font := score_digits.get_theme_font("font")
	var width := font.get_string_size(score_digits.text, HORIZONTAL_ALIGNMENT_LEFT, -1, SCORE_FONT_SIZE).x
	var fit := minf(1.0, (score_digits.size.x - 4.0) / maxf(1.0, width))
	score_digits.add_theme_font_size_override("font_size", maxi(1, floori(SCORE_FONT_SIZE * fit)))
