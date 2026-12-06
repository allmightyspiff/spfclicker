class_name CorporateFrigate
extends Enemy
## Disciplined corporate cargo ship with crisp stabilized heading alignment.


func _update_visual_orientation(velocity: Vector2, delta: float) -> void:
	if _sprite == null or velocity.length_squared() <= 0.0001:
		return
	var target_angle: float = velocity.angle() + PI * 0.5
	_sprite.rotation = lerp_angle(_sprite.rotation, target_angle, clampf(delta * 14.0, 0.0, 1.0))
