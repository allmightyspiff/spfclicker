class_name PirateFrigate
extends Enemy
## Scrap-welded junkrat cargo raider with a subtle erratic engine wobble.


func _update_visual_orientation(velocity: Vector2, delta: float) -> void:
	if _sprite == null or velocity.length_squared() <= 0.0001:
		return
	var target_angle: float = velocity.angle() + PI * 0.5
	var wobble: float = sin(_elapsed * 5.5) * 0.07
	_sprite.rotation = lerp_angle(_sprite.rotation, target_angle + wobble, clampf(delta * 10.0, 0.0, 1.0))
