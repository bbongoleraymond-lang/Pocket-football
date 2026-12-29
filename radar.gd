extends Control

var game

func _draw():
	if game == null:
		return
	var s = size
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.05, 0.1, 0.55))
	var line = Color(1, 1, 1, 0.3)
	draw_rect(Rect2(Vector2(4, 4), s - Vector2(8, 8)), line, false, 1.0)
	draw_line(Vector2(s.x / 2.0, 4), Vector2(s.x / 2.0, s.y - 4), line, 1.0)
	draw_arc(s / 2.0, s.y * 0.13, 0, TAU, 24, line, 1.0)
	for t in 2:
		var colors = game.config.home_colors if t == 0 else game.config.away_colors
		var color = Color(colors.shirt)
		for p in game.teams[t]:
			if p.sent_off:
				continue
			var at = _spot(p.position)
			draw_circle(at, 4.5, color)
			draw_arc(at, 4.5, 0, TAU, 10, Color(colors.trim), 1.0)
			if p == game.controlled:
				draw_arc(at, 7.5, 0, TAU, 16, Color(1.0, 0.85, 0.1), 2.0)
	draw_circle(_spot(game.ball.position), 3.0, Color.WHITE)

func _spot(world):
	return Vector2(4, 4) + Vector2((world.x + 52.5) / 105.0, (world.z + 34.0) / 68.0).clamp(Vector2.ZERO, Vector2.ONE) * (size - Vector2(8, 8))
