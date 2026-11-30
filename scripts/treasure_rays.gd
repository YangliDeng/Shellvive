@tool
extends Sprite2D

const OPEN_CENTER := Vector2(0.475, 0.50)
const TURN_SPEED := TAU / 9.0


func _ready() -> void:
	offset = texture.get_size() * (Vector2(0.5, 0.5) - OPEN_CENTER)


func _process(delta: float) -> void:
	if not Engine.is_editor_hint() and visible:
		rotation = fposmod(rotation + TURN_SPEED * delta, TAU)
