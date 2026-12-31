extends RefCounted

const Settings = preload("res://scripts/core/settings.gd")

var buffered = ""
var buffered_power = 0.0
var buffered_style = "normal"
var buffer_time = 0.0
var last_style = "normal"
var sprint_tap_time = 0.0
var sprint_taps = 0
var knock_on = 0.0

func _stick():
	var v = Input.get_vector("left", "right", "up", "down")
	return Vector3(v.x, 0, v.y)

func _aim(p):
	var s = _stick()
	return s.normalized() if s.length() > 0.2 else p.facing

# Returns [kind, power] on the frame an action is triggered. While SHOOT is held,
# SKILL, THROUGH and LOB pick the type of shot instead of acting on their own.
func _read(game, delta):
	if Input.is_action_pressed("shoot"):
		if game.charge <= 0.0:
			last_style = "normal"
		game.charge = minf(1.0, game.charge + delta * 1.3)
		if Input.is_action_pressed("skill"):
			last_style = "finesse"
		elif Input.is_action_pressed("through"):
			last_style = "chip"
		elif Input.is_action_pressed("lob"):
			last_style = "driven"
		return ["", 0.0]
	if game.charge > 0.0:
		var power = game.charge
		game.charge = 0.0
		return ["shoot", power]
	for kind in ["pass", "through", "lob"]:
		if Input.is_action_just_pressed(kind):
			return [kind, 0.0]
	return ["", 0.0]

func _do(game, p, kind, power, style):
	if kind == "shoot":
		var s = _stick()
		game.shoot(p, power, signf(s.z) if absf(s.z) > 0.25 else 0.0, style)
		Settings.vibrate(40)
	else:
		var direction = _aim(p)
		# Assist the passing direction by selecting a teammate inside the
		# forward input cone. Without assist, preserve the raw directional pass.
		if kind != "lob" and Settings.data.assist:
			var receiver = null
			var best = -1.0
			for mate in game.teams[p.team]:
				if mate == p or mate.sent_off or mate.is_keeper:
					continue
				var to = mate.position - p.position
				if to.length() < 3.0 or to.length() > 42.0:
					continue
				var alignment = direction.dot(to.normalized())
				if alignment > 0.15:
					var score = alignment * 20.0 - absf(to.cross(direction).length()) * 0.25
					if score > best:
						best = score
						receiver = mate
			if receiver != null:
				direction = (receiver.position + receiver.velocity * (0.55 if kind == "through" else 0.35) - p.position).normalized()
		game.pass_ball(p, direction, kind)
		Settings.vibrate(15)

func restart_input(game, p):
	var s = _stick()
	if s.length() > 0.2:
		p.face(s)
	var action = _read(game, game.get_physics_process_delta_time())
	if action[0] != "":
		buffered = ""
		_do(game, p, action[0], action[1], last_style)

func _switch(game, p):
	var list = game.teams[0].filter(func(m): return not m.sent_off and not m.is_keeper and m != p)
	if list.is_empty():
		return p
	var at = game.ball.predict(0.4)
	list.sort_custom(func(a, b): return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	game.controlled = list[0]
	return list[0]

func update(game, delta):
	if Input.is_action_just_pressed("camera"):
		game.camera.cycle()
	var p = game.controlled
	var mine = game.holder != null and game.holder.team == 0
	if Input.is_action_just_pressed("switch") and not mine:
		p = _switch(game, p)
	var opponent_has = game.holder != null and game.holder.team == 1
	var stick = _stick()
	p.wish = stick
	p.sprinting = Input.is_action_pressed("sprint")
	sprint_tap_time = maxf(0.0, sprint_tap_time - delta)
	if Input.is_action_just_pressed("sprint"):
		sprint_taps = sprint_taps + 1 if sprint_tap_time > 0.0 else 1
		sprint_tap_time = 0.28
	if sprint_taps >= 2:
		knock_on = 0.22
		sprint_taps = 0
	if knock_on > 0.0:
		knock_on -= delta
		p.sprinting = true
	# Holding SKILL without the ball jockeys: slower, always facing the ball.
	p.jockey = Input.is_action_pressed("skill") and opponent_has
	if p.jockey:
		p.face(game.ball.position - p.position)
	if stick.length() < 0.2 and game.receiver == p:
		p.wish = (game.ball.predict(0.3) - p.position).limit_length(1.0)
	if game.keeper_holding == p:
		p.wish = Vector3.ZERO
		if stick.length() > 0.2:
			p.face(stick)
	var has_ball = game.holder == p
	if has_ball and game.charge <= 0.0 and game.keeper_holding == null and Input.is_action_just_pressed("skill") and p.cooldown <= 0.0 and p.position.distance_to(game.ball.position) < 1.2:
		_skill(game, p, stick)
	if opponent_has:
		# Gamepad buttons double as pass and tackle, so attacking input is ignored.
		game.charge = 0.0
		buffered = ""
		if game.keeper_holding == null:
			if Input.is_action_just_pressed("slide"):
				game.tackle(p, true)
			elif Input.is_action_just_pressed("tackle"):
				game.tackle(p, false)
		return
	var action = _read(game, delta)
	if action[0] != "":
		buffered = action[0]
		buffered_power = action[1]
		buffered_style = last_style
		buffer_time = 0.6
	buffer_time -= delta
	var height = 2.5 if buffered == "shoot" else 1.8
	var in_reach = game.keeper_holding == p or (p.position.distance_to(game.ball.position) < 1.5 and game.ball.position.y < height)
	if buffered != "" and buffer_time > 0.0 and in_reach and not p.busy():
		var kind = buffered
		buffered = ""
		_do(game, p, kind, buffered_power, buffered_style)

# A sharp cut to one side with a burst away. Good dribblers keep it closer.
func _skill(game, p, stick):
	var turn = 1.2 if randf() < 0.5 else -1.2
	if stick.length() > 0.3:
		var angle = p.facing.signed_angle_to(stick.normalized(), Vector3.UP)
		if absf(angle) > 0.3:
			turn = signf(angle) * minf(absf(angle), 2.2)
	var side = p.facing.rotated(Vector3.UP, turn)
	game.ball.velocity = side * (7.5 - p.dribbling * 2.5)
	p.velocity = side * (4.0 + p.agility * 2.5)
	p.face(side)
	p.cooldown = 0.2
