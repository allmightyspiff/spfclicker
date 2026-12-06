class_name SiegeCorvette
extends Enemy
## Tier-2 heavy crimson warship capable of targeting friendly Infrastructure units.


func _process(delta: float) -> void:
	super._process(delta)
	if state != State.DESTROYED:
		queue_redraw()


func _draw() -> void:
	if _sprite == null or not _sprite.visible:
		var center: Vector2 = size * 0.5
		var fwd: Vector2 = Vector2.from_angle(_heading_angle - PI * 0.5)
		var right: Vector2 = Vector2(-fwd.y, fwd.x)

		var outline: PackedVector2Array = PackedVector2Array([
			center + fwd * 44.0,
			center + fwd * 6.0 + right * 34.0,
			center - fwd * 36.0 + right * 24.0,
			center - fwd * 26.0,
			center - fwd * 36.0 - right * 24.0,
			center + fwd * 6.0 - right * 34.0,
		])
		var hull: PackedVector2Array = PackedVector2Array([
			center + fwd * 39.0,
			center + fwd * 5.0 + right * 30.0,
			center - fwd * 32.0 + right * 20.0,
			center - fwd * 22.0,
			center - fwd * 32.0 - right * 20.0,
			center + fwd * 5.0 - right * 30.0,
		])
		var armor_core: PackedVector2Array = PackedVector2Array([
			center + fwd * 24.0,
			center - fwd * 8.0 + right * 14.0,
			center - fwd * 18.0,
			center - fwd * 8.0 - right * 14.0,
		])

		draw_colored_polygon(outline, Color(0.05, 0.06, 0.10, 0.96))
		var base_hull: Color = Color(0.24, 0.12, 0.20, 1.0)
		var accent_hull: Color = enemy_data.accent_color
		if _hit_flash > 0.0:
			base_hull = base_hull.lerp(Color(1.0, 0.95, 0.88, 1.0), _hit_flash)
			accent_hull = accent_hull.lerp(Color(1.0, 0.95, 0.88, 1.0), _hit_flash)
		draw_colored_polygon(hull, base_hull)
		draw_colored_polygon(armor_core, accent_hull)
		draw_circle(center - fwd * 28.0 + right * 12.0, 5.0, Color(0.98, 0.75, 0.14, 0.9))
		draw_circle(center - fwd * 28.0 - right * 12.0, 5.0, Color(0.98, 0.75, 0.14, 0.9))

	super._draw()
