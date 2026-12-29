extends Control

# Original club badges, drawn from the team's colours.
var team = {}

static func make(data, side):
	var c = load("res://scripts/ui/crest.gd").new()
	c.team = data
	c.custom_minimum_size = Vector2(side, side)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func set_team(data):
	team = data
	queue_redraw()

func _poly(points, color):
	var out = PackedVector2Array()
	var s = minf(size.x, size.y)
	for p in points:
		out.append(size / 2.0 + p * s)
	draw_colored_polygon(out, color)

func _draw():
	if team.is_empty():
		return
	var main = Color(team.kits.home[0])
	var trim = Color(team.kits.home[2])
	if Vector3(main.r - trim.r, main.g - trim.g, main.b - trim.b).length() < 0.4:
		trim = Color(team.kits.home[1])
	var shield = [Vector2(-0.46, -0.46), Vector2(0.46, -0.46), Vector2(0.46, 0.08), Vector2(0, 0.49), Vector2(-0.46, 0.08)]
	_poly(shield, trim)
	var inner = []
	for p in shield:
		inner.append(p * 0.86)
	_poly(inner, main)
	match String(team.crest):
		"star":
			var points = []
			for i in 10:
				var r = 0.26 if i % 2 == 0 else 0.11
				points.append(Vector2(0, -0.05) + Vector2(sin(i * PI / 5.0), -cos(i * PI / 5.0)) * r)
			_poly(points, trim)
		"crown":
			_poly([Vector2(-0.25, 0.1), Vector2(-0.28, -0.22), Vector2(-0.12, -0.07), Vector2(0, -0.28), Vector2(0.12, -0.07), Vector2(0.28, -0.22), Vector2(0.25, 0.1)], trim)
		"wave":
			for y in [-0.2, -0.02, 0.16]:
				var points = PackedVector2Array()
				for i in 13:
					var x = -0.3 + i * 0.05
					points.append(size / 2.0 + Vector2(x, y + sin(i * 1.05) * 0.04) * minf(size.x, size.y))
				draw_polyline(points, trim, size.x * 0.055, true)
		"lion":
			for i in 12:
				var a = i * TAU / 12.0
				_poly([Vector2(cos(a - 0.22), sin(a - 0.22)) * 0.19 + Vector2(0, -0.04), Vector2(cos(a), sin(a)) * 0.31 + Vector2(0, -0.04), Vector2(cos(a + 0.22), sin(a + 0.22)) * 0.19 + Vector2(0, -0.04)], trim)
			draw_circle(size / 2.0 + Vector2(0, -0.04) * size.x, size.x * 0.17, trim)
			for x in [-0.065, 0.065]:
				draw_circle(size / 2.0 + Vector2(x, -0.08) * size.x, size.x * 0.025, main)
			_poly([Vector2(-0.05, 0.0), Vector2(0.05, 0.0), Vector2(0, 0.06)], main)
		_:
			_poly([Vector2(-0.08, -0.3), Vector2(0.08, -0.3), Vector2(0.08, 0.3), Vector2(-0.08, 0.3)], trim)
			_poly([Vector2(-0.3, -0.12), Vector2(0.3, -0.12), Vector2(0.3, 0.04), Vector2(-0.3, 0.04)], trim)
