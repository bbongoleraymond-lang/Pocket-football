extends Node3D

const Visual = preload("res://scripts/animation/player_visual.gd")

var team = 0
var index = 0
var is_keeper = false
var info = {}
var role = "CM"
var home = Vector2.ZERO
var velocity = Vector3.ZERO
var facing = Vector3(1, 0, 0)
var wish = Vector3.ZERO
var sprinting = false
var jockey = false
var stamina = 1.0
var state = ""
var state_time = 0.0
var cooldown = 0.0
var think_time = 0.0
var dive_side = 0.0
var yellows = 0
var sent_off = false
var tackle_done = true
var visual
var kit = {}

# Attributes, 0 to 1.
var pace = 0.7
var acceleration = 0.7
var shooting = 0.7
var finishing = 0.7
var passing = 0.7
var vision = 0.7
var dribbling = 0.7
var ball_control = 0.7
var agility = 0.7
var balance = 0.7
var strength = 0.7
var endurance = 0.7
var jumping = 0.7
var heading = 0.7
var tackling = 0.7
var interceptions = 0.7
var positioning = 0.7
var reactions = 0.7
var keeping = 0.2

func setup(t, i, data, colors):
	team = t
	index = i
	is_keeper = i == 0
	kit = colors
	apply(data)

# Used at kick-off and again when a substitute takes this place on the pitch.
func apply(data):
	info = data
	var a = data.attributes
	pace = a.pace / 100.0
	acceleration = a.acceleration / 100.0
	shooting = a.shooting / 100.0
	finishing = a.finishing / 100.0
	passing = a.passing / 100.0
	vision = a.vision / 100.0
	dribbling = a.dribbling / 100.0
	ball_control = a.ball_control / 100.0
	agility = a.agility / 100.0
	balance = a.balance / 100.0
	strength = a.strength / 100.0
	endurance = a.stamina / 100.0
	jumping = a.jumping / 100.0
	heading = a.heading / 100.0
	tackling = a.tackling / 100.0
	interceptions = a.interceptions / 100.0
	positioning = a.positioning / 100.0
	reactions = a.reactions / 100.0
	keeping = a.keeping / 100.0
	stamina = 1.0
	yellows = 0
	if visual != null:
		visual.queue_free()
	visual = Visual.new()
	add_child(visual)
	var shirt = kit.keeper if is_keeper else kit.shirt
	visual.build(shirt, kit.shorts, kit.trim, int(data.number), data, is_keeper)
	scale = Vector3.ONE * clampf(float(data.height) / 182.0, 0.93, 1.07)

func short_name():
	var parts = String(info.name).split(" ")
	return parts[parts.size() - 1]

func top_speed():
	return (5.9 + pace * 3.0) * (0.74 + 0.26 * stamina)

func busy():
	return state != ""

func set_state(s, time):
	state = s
	state_time = time

func face(dir):
	dir.y = 0.0
	if dir.length() > 0.01:
		facing = dir.normalized()

func step(delta, has_ball):
	cooldown = maxf(0.0, cooldown - delta)
	if state != "":
		state_time -= delta
		if state_time <= 0.0:
			if state == "slide" or state == "dive":
				set_state("down", 0.55 - balance * 0.25)
			else:
				state = ""
	var want = wish.limit_length(1.0)
	if state == "slide" or state == "dive":
		velocity = velocity.move_toward(Vector3.ZERO, 6.0 * delta)
	elif state == "down":
		velocity = Vector3.ZERO
	else:
		_run(delta, want, has_ball)
	position += velocity * delta
	position.x = clampf(position.x, -55.0, 55.0)
	position.z = clampf(position.z, -36.0, 36.0)
	position.y = 0.0
	var drain = 0.011 * (1.7 - endurance) if sprinting and velocity.length() > 4.0 else -0.007
	stamina = clampf(stamina - drain * delta, 0.0, 1.0)
	visual.rotation.y = lerp_angle(visual.rotation.y, atan2(facing.x, facing.z), minf(delta * 12.0, 1.0))
	visual.animate(delta, velocity.length(), state, dive_side, velocity.dot(facing) < -0.5)

# Momentum: a runner turns in an arc, and has to brake before reversing.
func _run(delta, want, has_ball):
	var top = top_speed()
	var speed = top
	if not sprinting:
		speed *= 0.72
	if jockey:
		speed *= 0.6
	if has_ball:
		speed *= 0.86 + dribbling * 0.1
	var target = want * speed
	var rate = 7.0 + acceleration * 10.0
	var now = velocity.length()
	if now > 2.5 and target.length() > 0.5:
		var heading_now = velocity / now
		var angle = heading_now.signed_angle_to(target.normalized(), Vector3.UP)
		if absf(angle) > 2.3:
			velocity = velocity.move_toward(Vector3.ZERO, rate * 1.6 * delta)
		else:
			var turn = lerpf(4.0, 10.0, agility) * (1.7 - clampf(now / top, 0.0, 1.0)) * delta
			var dir = heading_now.rotated(Vector3.UP, clampf(angle, -turn, turn))
			velocity = dir * move_toward(now, target.length(), rate * delta)
	else:
		velocity = velocity.move_toward(target, rate * delta)
	if not jockey and velocity.length() > 0.4:
		face(velocity)
