extends Control

func _draw():
	var s = minf(size.x, size.y)
	var c = size / 2.0
	var gold = Color("f4c430")
	var shade = Color("b8860b")
	for x in [-0.27, 0.27]:
		draw_arc(c + Vector2(x, -0.2) * s, 0.13 * s, 0, TAU, 32, shade, 0.04 * s, true)
	var bowl = PackedVector2Array()
	for p in [Vector2(-0.28, -0.4), Vector2(0.28, -0.4), Vector2(0.22, -0.08), Vector2(0.07, 0.06), Vector2(-0.07, 0.06), Vector2(-0.22, -0.08)]:
		bowl.append(c + p * s)
	draw_colored_polygon(bowl, gold)
	draw_rect(Rect2(c + Vector2(-0.04, 0.05) * s, Vector2(0.08, 0.22) * s), shade)
	draw_rect(Rect2(c + Vector2(-0.17, 0.26) * s, Vector2(0.34, 0.07) * s), gold)
	draw_rect(Rect2(c + Vector2(-0.23, 0.33) * s, Vector2(0.46, 0.1) * s), shade)
