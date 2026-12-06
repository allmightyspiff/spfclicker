class_name AlienSaucer
extends Enemy
## Classic flying saucer that continuously spins while hovering along its route.

const SPIN_RAD_PER_SEC: float = 2.6


func _update_visual_orientation(_velocity: Vector2, delta: float) -> void:
	if _sprite == null:
		return
	_sprite.rotation += SPIN_RAD_PER_SEC * delta
	if _bounce_tween == null or not _bounce_tween.is_valid():
		var hover_scale: float = 1.0 + sin(_elapsed * 4.2) * 0.035
		_sprite.scale = Vector2(hover_scale, hover_scale)
