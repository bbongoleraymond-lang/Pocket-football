extends Camera3D

const Settings = preload("res://scripts/core/settings.gd")

const MODES = ["Broadcast", "Tele Broadcast", "Classic", "Dynamic", "Co-op", "Player"]
var mode = 0
var time = 0.0
var aim = Vector3.ZERO
var shake = 0.0
var previous_ball = Vector3.ZERO

func _ready():
	mode = int(Settings.data.camera)

func cycle():
	mode = (mode + 1) % MODES.size()
	Settings.data.camera = mode
	Settings.save_all()

func follow(delta, ball_pos, player_pos, state, attack):
	time += delta
	var look_ahead = (ball_pos - previous_ball).limit_length(6.0)
	previous_ball = ball_pos
	var focus = Vector3(clampf(ball_pos.x + look_ahead.x * 0.35, -41.0, 41.0), 0, ball_pos.z * 0.6 + look_ahead.z * 0.25)
	var offset = Vector3(0, 14, 23)
	var lens = 36.0
	var speed = 3.0
	if mode == 1:
		offset = Vector3(0, 23, 37)
		lens = 30.0
	elif mode == 2:
		offset = Vector3(0, 17, 21)
		lens = 40.0
	elif mode == 3:
		focus.z = ball_pos.z * 0.85
		offset = Vector3(-attack * 7.0, 10, 18)
		lens = lerpf(38.0, 30.0, clampf((absf(ball_pos.x) - 20.0) / 25.0, 0.0, 1.0))
	elif mode == 4:
		offset = Vector3(0, 30, 36)
		lens = 38.0
	elif mode == 5:
		focus = player_pos.lerp(ball_pos, 0.3)
		focus.y = 0.0
		offset = Vector3(-attack * 13.0, 7, 7)
		lens = 48.0
	elif absf(ball_pos.x) > 30.0:
		lens = 32.0
	elif absf(ball_pos.x) > 20.0:
		lens = lerpf(lens, 32.0, clampf((absf(ball_pos.x) - 20.0) / 15.0, 0.0, 1.0))
	offset *= Vector3(Settings.data.zoom, Settings.data.zoom * Settings.data.height, Settings.data.zoom)
	if state == "intro":
		focus = Vector3(sin(time * 0.25) * 5.0, 1.0, 0)
		offset = Vector3(sin(time * 0.3) * 6.0, 3.5 + maxf(0.0, 4.0 - time) * 6.0, 17.0 + maxf(0.0, 4.0 - time) * 8.0)
		lens = 45.0
		speed = 5.0
	elif state == "goal":
		# Orbit the scorer.
		focus = ball_pos + Vector3(0, 1.0, 0)
		offset = Vector3(sin(time * 0.8) * 7.0, 3.0, cos(time * 0.8) * 7.0)
		lens = 45.0
	elif state == "replay":
		focus = Vector3(clampf(ball_pos.x, -50.0, 50.0), 0.8, ball_pos.z)
		offset = Vector3(-signf(ball_pos.x) * 9.0, 4.0, 13.0)
		lens = 34.0
		speed = 5.0
	elif state == "halftime" or state == "fulltime":
		focus = Vector3.ZERO
		offset = Vector3(sin(time * 0.15) * 55.0, 22.0, cos(time * 0.15) * 55.0)
		lens = 45.0
		speed = 1.0
	var k = minf(delta * speed, 1.0)
	fov = lerpf(fov, lens, k)
	position = position.lerp(focus + offset, k)
	aim = aim.lerp(focus, k)
	if shake > 0.01:
		position += Vector3(randf_range(-shake, shake), randf_range(-shake, shake) * 0.35, 0)
		shake = move_toward(shake, 0.0, delta * 1.8)
	if position.distance_to(aim) > 0.5:
		look_at(aim, Vector3.UP)

func impact(amount = 0.32):
	shake = maxf(shake, amount)
