extends Node3D

const Player = preload("res://scripts/gameplay/player.gd")
const Ball = preload("res://scripts/physics/ball.gd")
const TeamAI = preload("res://scripts/ai/team_ai.gd")
const Stadium = preload("res://scripts/stadiums/stadium.gd")
const Cam = preload("res://scripts/camera/match_camera.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const Audio = preload("res://scripts/audio/match_audio.gd")
const Commentary = preload("res://scripts/audio/commentary.gd")
const Human = preload("res://scripts/gameplay/human_controller.gd")
const Touch = preload("res://scripts/ui/touch_controls.gd")
const Visual = preload("res://scripts/animation/player_visual.gd")
const Settings = preload("res://scripts/core/settings.gd")

signal pause_pressed
signal break_reached(kind)

const WINDUP = 0.13
const MAX_SUBS = 5
const REPLAY_FRAMES = 270

# Set by the menu before the match is added to the tree.
var config = {}

var difficulty = "Semi-Pro"
var practice = false
var drill = ""
var half_seconds = 240.0
var squad = []
var ball
var stadium
var camera
var hud
var audio
var commentary
var human
var pad
var referee
var teams = [[], []]
var goals = [0, 0]
var stats = []
var scorers = []
var half = 1
var clock = 0.0
var added = 1.0
var time = 0.0
var charge = 0.0
var state = "intro"  # intro, setpiece, play, goal, replay, halftime, fulltime
var timer = 7.0
var holder = null
var held_since = 0.0
var keeper_holding = null
var controlled = null
var receiver = null
var last_touch = null
var scorer = null
var possession = 0
var restart_taker = null
var restart_kind = "kickoff"
var offside_list = []
var keeper_react = [0.0, 0.0]
var touch = false
var waiting = 0.0
var windup = {}
var pending_pass = null
var pending_shot = -1
var shot_age = 0.0
var subs_used = [0, 0]
var sub_queue = []
var replay_frames = []
var replay_at = 0.0
var skip = false
var resetting = false
var shootout = false
var pens = [0, 0]
var pens_taken = [0, 0]
var pen_turn = 0
var pen_done = false
var pen_timer = 0.0
var pen_clock = 0.0
var open_stats = []
# False when the keeper has guessed the wrong way at a penalty.
var pen_read = true
var ring: MeshInstance3D
var pointer: MeshInstance3D
var target_ring: MeshInstance3D
var aim_line: MeshInstance3D

func _ready():
	var data = Settings.data
	difficulty = data.difficulty
	practice = config.get("mode", "match") == "practice"
	drill = config.get("drill", "Free play")
	half_seconds = data.half_minutes * 60.0
	Engine.time_scale = data.game_speed
	squad = [config.home, config.away]
	for t in 2:
		stats.append({"possession": 0.0, "shots": 0, "on_target": 0, "passes": 0, "completed": 0, "tackles": 0, "interceptions": 0, "fouls": 0, "corners": 0, "offsides": 0, "saves": 0, "yellows": 0, "reds": 0})
	stadium = Stadium.new()
	add_child(stadium)
	stadium.build(config, data)
	ball = Ball.new()
	add_child(ball)
	if config.weather == "Rain":
		ball.set_wet_surface(true)
	for t in 2:
		var colors = config.home_colors if t == 0 else config.away_colors
		for i in 11:
			var p = Player.new()
			add_child(p)
			p.setup(t, i, squad[t].players[i], colors)
			teams[t].append(p)
		set_formation(t, squad[t].formation)
	_build_referee()
	_build_markers()
	camera = Cam.new()
	add_child(camera)
	camera.position = Vector3(0, 30, 60)
	camera.current = true
	audio = Audio.new()
	add_child(audio)
	commentary = Commentary.new()
	add_child(commentary)
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	commentary.spoke.connect(hud.caption)
	touch = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if touch:
		pad = Touch.new()
		hud.add_child(pad)
		pad.pause_pressed.connect(func(): pause_pressed.emit())
		hud.use_touch_layout()
	human = Human.new()
	controlled = teams[0][9]
	if practice:
		_setup_practice()
	else:
		_line_up()

func _exit_tree():
	Engine.time_scale = 1.0

func set_formation(t, formation_name):
	squad[t].formation = formation_name
	var shape = TeamAI.FORMATIONS[formation_name]
	for i in 11:
		var p = teams[t][i]
		p.home = Vector2(-1.0, 0.0) if i == 0 else Vector2(shape[i - 1][0], shape[i - 1][1])

func _build_referee():
	referee = Visual.new()
	add_child(referee)
	referee.build("101014", "101014", "ffe14d", 0, {"skin": 2, "hair": 0, "hairstyle": 0, "number": 0}, false)
	referee.position = Vector3(-6, 0, 9)

func _marker(mesh, color):
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi

func _build_markers():
	var torus = TorusMesh.new()
	torus.inner_radius = 0.5
	torus.outer_radius = 0.62
	ring = _marker(torus, Color(1.0, 0.85, 0.1, 0.95))
	var small = TorusMesh.new()
	small.inner_radius = 0.42
	small.outer_radius = 0.5
	target_ring = _marker(small, Color(0.2, 0.95, 1.0, 0.8))
	var cone = CylinderMesh.new()
	cone.top_radius = 0.24
	cone.bottom_radius = 0.0
	cone.height = 0.34
	cone.radial_segments = 4
	pointer = _marker(cone, Color(1.0, 0.85, 0.1, 0.95))
	var bar = BoxMesh.new()
	bar.size = Vector3(0.14, 0.02, 1.0)
	aim_line = _marker(bar, Color(1, 1, 1, 0.55))

func _update_markers():
	var live = state == "play" or state == "setpiece"
	ring.visible = live
	pointer.visible = live
	target_ring.visible = live and receiver != null and receiver.team == 0
	aim_line.visible = live and charge > 0.0
	if not live:
		return
	var p = controlled
	ring.position = p.position + Vector3(0, 0.05, 0)
	pointer.position = p.position + Vector3(0, 2.4 + sin(time * 5.0) * 0.08, 0)
	if target_ring.visible:
		target_ring.position = receiver.position + Vector3(0, 0.05, 0)
	if aim_line.visible:
		var length = 3.0 + charge * 7.0
		var stick = Input.get_vector("left", "right", "up", "down")
		var goal = Vector3(attack_dir(0) * 52.5, 0, stick.y * 3.0)
		var dir = (goal - ball.position) * Vector3(1, 0, 1)
		dir = dir.normalized()
		aim_line.position = ball.position + dir * (length / 2.0 + 0.5)
		aim_line.position.y = 0.06
		aim_line.scale = Vector3(1, 1, length)
		aim_line.rotation.y = atan2(dir.x, dir.z)

func attack_dir(t):
	return (1.0 if t == 0 else -1.0) * (1.0 if half == 1 else -1.0)

func tactic_for(t):
	return TeamAI.TACTICS[squad[t].tactic]

func match_minute():
	return (0 if half == 1 else 45) + clock / half_seconds * 45.0

# Furthest a team's players may stand, measured along its attack direction.
func offside_line(t):
	if practice:
		return 52.5
	var dir = attack_dir(t)
	var xs = []
	for o in teams[1 - t]:
		if not o.sent_off:
			xs.append(o.position.x * dir)
	xs.sort()
	var second_last = xs[maxi(0, xs.size() - 2)]
	return maxf(maxf(second_last, ball.position.x * dir), 0.0)

func _active(t):
	return teams[t].filter(func(p): return not p.sent_off)

func _nearest(t, at, include_keeper = false):
	var best = null
	var best_d = INF
	for p in _active(t):
		if p.is_keeper and not include_keeper:
			continue
		var d = p.position.distance_to(at)
		if d < best_d:
			best_d = d
			best = p
	return best

func _say(event, p = null, t = 0):
	var who = p.short_name() if p != null else ""
	commentary.say(event, who, squad[p.team if p != null else t].name)

func _reset_play():
	holder = null
	keeper_holding = null
	receiver = null
	offside_list = []
	charge = 0.0
	windup = {}
	pending_pass = null
	pending_shot = -1
	pen_read = true

func _line_up():
	state = "intro"
	timer = 7.0
	for t in 2:
		for i in 11:
			var p = teams[t][i]
			p.position = Vector3((-13.0 + i * 1.1) if t == 0 else (2.0 + i * 1.1), 0, -2.0)
			p.face(Vector3(0, 0, 1))
			p.visual.rotation.y = 0.0
	ball.place(Vector3.ZERO)
	referee.position = Vector3(0, 0, -2.0)
	referee.rotation.y = 0.0
	hud.show_lineups(self)

func _kickoff(t):
	_reset_play()
	_apply_subs()
	for side in 2:
		var dir = attack_dir(side)
		for p in _active(side):
			p.position = Vector3(minf(-2.0, p.home.x * 45.0) * dir, 0, p.home.y * 28.0)
			if p.is_keeper:
				p.position.x = -50.0 * dir
			elif side != t and Vector2(p.position.x, p.position.z).length() < 9.3:
				p.position.x = -9.5 * dir
			p.velocity = Vector3.ZERO
			p.state = ""
			p.face(Vector3(dir, 0, 0))
	_set_piece("kickoff", t, Vector3.ZERO)

func _set_piece(kind, t, at, taker = null):
	if practice and not resetting:
		_practice_reset()
		return
	_reset_play()
	if kind != "kickoff":
		_apply_subs()
	state = "setpiece"
	restart_kind = kind
	human.buffered = ""
	ball.place(at)
	restart_taker = teams[t][0] if kind == "goalkick" and not teams[t][0].sent_off else _nearest(t, at)
	if kind == "penalty" or (kind == "freekick" and at.x * attack_dir(t) > 25.0):
		var best = -1.0
		for p in _active(t):
			if not p.is_keeper and p.finishing + p.shooting > best:
				best = p.finishing + p.shooting
				restart_taker = p
	if taker != null:
		restart_taker = taker
	var aim = Vector3(attack_dir(t) * 52.5, 0, 0) - at
	if kind == "kickoff":
		aim = Vector3(-attack_dir(t), 0, 0)
	restart_taker.face(aim)
	restart_taker.position = ball.position - restart_taker.facing * 0.6
	restart_taker.position.y = 0.0
	restart_taker.velocity = Vector3.ZERO
	restart_taker.state = ""
	for o in _active(1 - t):
		var away = o.position - at
		away.y = 0.0
		if away.length() < 9.15 and not o.is_keeper:
			o.position = at + (away.normalized() if away.length() > 0.1 else Vector3(-attack_dir(1 - t), 0, 0)) * 9.15
	var goal = Vector3(attack_dir(t) * 52.5, 0, 0)
	if kind == "freekick" and at.distance_to(goal) < 30.0:
		var line = (goal - at).normalized()
		var across = line.cross(Vector3.UP)
		var placed = 0
		for p in _active(1 - t):
			if not p.is_keeper and placed < 3:
				p.position = at + line * 9.15 + across * (placed - 1) * 0.65
				p.position.y = 0.0
				p.face(-line)
				placed += 1
	if kind == "penalty":
		for side in 2:
			for p in _active(side):
				if p != restart_taker and not p.is_keeper and absf(p.position.x - goal.x) < 20.0:
					p.position.x = goal.x - attack_dir(t) * 21.0
		teams[1 - t][0].position = goal
	holder = restart_taker
	held_since = time
	possession = t
	if t == 0:
		controlled = restart_taker
	timer = 1.5
	waiting = 0.0
	audio.play("whistle")

func _restart_taken():
	if state == "setpiece":
		state = "play"

func _physics_process(delta):
	time += delta
	if state == "intro":
		_intro(delta)
	elif state == "replay":
		_replay(delta)
	elif state == "halftime" or state == "fulltime":
		_idle(delta)
	else:
		if state == "play":
			if not practice and not shootout:
				clock += delta
				stats[possession].possession += delta
			_play(delta)
		elif state == "setpiece":
			_setpiece(delta)
		else:
			_dead_ball(delta)
		if state != "intro" and state != "replay":
			for t in 2:
				for p in _active(t):
					p.step(delta, p == holder)
			_separate()
			_move_referee(delta)
			_record()
	_update_markers()
	skip = false
	var focus = ball.position
	if state == "goal" and scorer != null:
		focus = scorer.position
	camera.follow(delta, focus, controlled.position, state, attack_dir(possession))
	var excitement = clampf((absf(ball.position.x) - 20.0) / 32.0, 0.08, 0.6)
	if state == "goal" or state == "replay":
		excitement = 1.0
	stadium.excite(excitement)
	audio.excite(excitement)
	audio.rolling(ball.velocity.length() if state == "play" and ball.position.y < 0.2 else 0.0)
	hud.refresh(delta, self)

func _idle(delta):
	for t in 2:
		for p in _active(t):
			p.wish = Vector3.ZERO
			p.step(delta, false)

func _unhandled_input(event):
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		skip = true

func _skip_pressed():
	return skip or Input.is_action_just_pressed("shoot") or Input.is_action_just_pressed("pass") or Input.is_action_just_pressed("ui_accept")

func _intro(delta):
	timer -= delta
	_idle(delta)
	for t in 2:
		for p in _active(t):
			p.visual.rotation.y = 0.0
	referee.animate(delta, 0.0, "", 0.0, false)
	if timer <= 0.0 or (timer < 6.0 and _skip_pressed()):
		hud.hide_lineups()
		_kickoff(0)
		_say("kickoff")

func _move_referee(delta):
	var goal_side = 1.0 if ball.position.x < 0.0 else -1.0
	var target = ball.position + Vector3(goal_side * 7.0, 0, 8.0 if ball.position.z < 0.0 else -8.0)
	target.y = 0.0
	var to = target - referee.position
	var speed = minf(to.length(), 5.5) if to.length() > 1.5 else 0.0
	if speed > 0.0:
		referee.position += to.normalized() * speed * delta
	var look = ball.position - referee.position
	referee.rotation.y = lerp_angle(referee.rotation.y, atan2(look.x, look.z), minf(delta * 6.0, 1.0))
	referee.animate(delta, speed, "", 0.0, false)

func _setpiece(delta):
	timer -= delta
	for t in 2:
		for p in _active(t):
			p.wish = Vector3.ZERO
	var t = restart_taker.team
	waiting += delta
	if t == 0:
		human.restart_input(self, restart_taker)
	# A restart is never left waiting for more than 8 seconds (practice waits).
	if state == "setpiece" and timer <= 0.0 and (t == 1 or (waiting > 8.0 and not practice)):
		var dir = Vector3(attack_dir(t), 0, randf_range(-0.6, 0.6)).normalized()
		var to_goal = Vector3(attack_dir(t) * 52.5, 0, 0) - ball.position
		if restart_kind == "penalty":
			shoot(restart_taker, 0.55, signf(randf() - 0.5), "normal")
		elif restart_kind == "freekick" and to_goal.length() < 27.0:
			shoot(restart_taker, 0.7, signf(randf() - 0.5), "finesse")
		elif restart_kind == "corner" or restart_kind == "goalkick":
			var target = Vector3(attack_dir(t) * (42.0 if restart_kind == "corner" else 0.0), 0, randf_range(-8, 8))
			pass_ball(restart_taker, (target - ball.position).normalized(), "lob")
		else:
			if restart_kind == "kickoff":
				dir.x = -dir.x
			pass_ball(restart_taker, dir, "pass")

func _play(delta):
	if not shootout:
		TeamAI.think(self, delta)
	if shootout:
		_shootout_play(delta)
		return
	human.update(self, delta)
	if state != "play":
		return
	for t in 2:
		_keeper(teams[t][0], delta)
	if keeper_holding != null:
		var k = keeper_holding
		ball.place(k.position)
		ball.position = k.position + k.facing * 0.4 + Vector3(0, 1.1, 0)
		timer -= delta
		if timer <= 0.0:
			pass_ball(k, Vector3(attack_dir(k.team), 0, randf_range(-0.7, 0.7)).normalized(), "lob")
	else:
		ball.step(delta)
		if ball.hit_post:
			camera.impact(0.38)
			audio.play("post")
			_say("post", null, possession)
		if ball.hit_net:
			audio.play("net")
		if not windup.is_empty():
			_release(delta)
		_contacts()
		_dribble()
		if state == "play":
			_tackles()
		_check_lines()
	if practice:
		_watch_drill(delta)
	elif state == "play" and clock >= half_seconds * (45.0 + added) / 45.0:
		if absf(ball.position.x) < 30.0 or clock >= half_seconds * (48.0 + added) / 45.0:
			_end_half()

# The strike lands a moment after the leg starts to swing.
func _release(delta):
	windup.time -= delta
	if windup.time > 0.0:
		return
	var p = windup.player
	if not p.busy() and p.position.distance_to(ball.position) < 3.0:
		ball.position.y = maxf(ball.position.y, windup.lift)
		ball.kick(windup.velocity, windup.curl)
		audio.play("kick")
	windup = {}

func _claim(p):
	if p in offside_list:
		var at = p.position
		stats[p.team].offsides += 1
		hud.announce("OFFSIDE")
		_say("offside", p)
		_set_piece("freekick", 1 - p.team, at)
		return
	offside_list = []
	windup = {}
	if pending_pass != null and pending_pass != p:
		if pending_pass.team == p.team:
			stats[p.team].completed += 1
		else:
			stats[p.team].interceptions += 1
	pending_pass = null
	pending_shot = -1
	if holder != p:
		held_since = time
		p.think_time = TeamAI.level(p, self).react * (1.6 - p.reactions)
	holder = p
	receiver = null
	last_touch = p
	possession = p.team
	if p.team == 0 and not p.is_keeper:
		controlled = p

func _contacts():
	if holder != null and (holder.sent_off or holder.state == "down" or holder.position.distance_to(ball.position) > 2.6):
		holder = null
	for t in 2:
		for p in _active(t):
			if p == holder or p.cooldown > 0.0 or p.busy():
				continue
			var flat = Vector2(ball.position.x - p.position.x, ball.position.z - p.position.z)
			var top = 2.0 + p.jumping * 0.6
			if flat.length() > 0.75 or ball.position.y > top:
				continue
			if holder != null and holder.team != t:
				continue
			var relative = (ball.velocity - p.velocity).length()
			if ball.position.y > 1.25 and _try_header(p):
				pass
			elif ball.position.y < 0.7 and relative < 13.0 + p.ball_control * 8.0:
				# A heavier first touch for players with poor control.
				ball.velocity = ball.velocity * (0.45 - p.ball_control * 0.35) + p.velocity * 0.85
				_claim(p)
			else:
				# Too high or too fast to control: it rebounds off the body.
				var n = (ball.position - p.position - Vector3(0, minf(ball.position.y, 1.5), 0)).normalized()
				if ball.velocity.dot(n) < 0.0:
					ball.velocity = ball.velocity.bounce(n) * 0.4
					last_touch = p
					pending_pass = null
					p.cooldown = 0.3
			return

# Computer players head for goal when close and clear their lines when defending.
func _try_header(p):
	if p == controlled or p.is_keeper:
		return false
	var dir = attack_dir(p.team)
	if ball.position.x * dir > 38.0 and absf(ball.position.z) < 14.0:
		shoot(p, 0.6, signf(randf() - 0.5), "normal")
		return true
	if ball.position.x * dir < -34.0:
		p.set_state("header", 0.45)
		ball.velocity = Vector3(dir * (8.0 + p.heading * 6.0), 5.0, randf_range(-7.0, 7.0))
		offside_list = []
		last_touch = p
		pending_pass = null
		p.cooldown = 0.5
		audio.play("kick")
		return true
	return false

# The ball is pushed ahead in separate touches; it is never attached to a foot.
func _dribble():
	var p = holder
	if p == null or p.cooldown > 0.0 or ball.position.y > 0.5 or state != "play":
		return
	ball.set_tether(p, true)
	var gap = Vector2(ball.position.x - p.position.x, ball.position.z - p.position.z).length()
	var speed = p.velocity.length()
	if speed < 1.0:
		if gap < 1.2:
			var foot = p.position + p.facing * 0.5
			ball.velocity.x = (foot.x - ball.position.x) * 5.0
			ball.velocity.z = (foot.z - ball.position.z) * 5.0
	elif gap < 0.85:
		var dir = p.velocity.normalized()
		var loose = 1.0 - p.dribbling
		var push = speed * ((1.14 + loose * 0.3) if p.sprinting else (1.04 + loose * 0.2)) + 0.6
		ball.velocity = dir * push
		last_touch = p

func _kick_done(p, v, curl, lift = 0.11):
	ball.release_tether()
	p.face(v)
	p.cooldown = 0.5
	holder = null
	last_touch = p
	possession = p.team
	if keeper_holding == p or p.state == "throw" or p.state == "header":
		keeper_holding = null
		ball.position.y = maxf(ball.position.y, lift)
		ball.kick(v, curl)
		audio.play("kick")
	else:
		keeper_holding = null
		p.visual.kick(clampf(v.length() / 30.0, 0.0, 1.0))
		windup = {"player": p, "velocity": v, "curl": curl, "lift": lift, "time": WINDUP}

func _find_receiver(p, dir, kind, direct):
	var best = null
	var best_score = -INF
	var forward = attack_dir(p.team)
	var long_ball = kind == "lob" or kind == "cross"
	for m in _active(p.team):
		if m == p:
			continue
		var to = m.position - p.position
		var d = to.length()
		if d < 3.0 or d > 55.0:
			continue
		var s = dir.dot(to.normalized()) * 30.0 - absf(d - (30.0 if long_ball else 15.0)) * 0.4
		s += to.x * forward * direct * 0.3
		if m.position.x * forward > offside_line(p.team) + 0.3:
			s -= 12.0 * p.vision
		for o in _active(1 - p.team):
			if o.position.distance_to(m.position) < 2.5:
				s -= 4.0 * p.vision
			if not long_ball:
				var c = Geometry3D.get_closest_point_to_segment(o.position, p.position, m.position)
				if c.distance_to(o.position) < 1.8:
					s -= 8.0 + 14.0 * p.vision
		if m.is_keeper:
			s -= 18.0
		if s > best_score:
			best_score = s
			best = m
	return best

# kind: pass, through, lob, cross
func pass_ball(p, dir, kind, direct = 0.4):
	var from_restart = restart_kind if state == "setpiece" else ""
	_restart_taken()
	if kind == "lob" and p.position.x * attack_dir(p.team) > 28.0 and absf(p.position.z) > 16.0:
		kind = "cross"
	var best = _find_receiver(p, dir, kind, direct)
	var target = p.position + dir * 15.0
	if best != null:
		target = best.position + best.velocity * 0.6
		if kind == "through":
			target += Vector3(attack_dir(p.team) * 8.0, 0, 0)
		elif kind == "cross" and absf(best.position.x) < 36.0:
			target = Vector3(attack_dir(p.team) * 43.0, 0, best.position.z * 0.4)
		if p.team == 0 and not Settings.data.assist:
			target = p.position + dir * p.position.distance_to(target)
	var to_target = target - ball.position
	to_target.y = 0.0
	var dist = to_target.length()
	var error = (1.0 - p.passing) * 0.22 + (0.05 if TeamAI.pressure(p, self) < 2.0 else 0.0)
	if p.facing.dot(to_target.normalized()) < -0.3:
		error += 0.07
	error *= TeamAI.level(p, self).error
	var aim = to_target.normalized().rotated(Vector3.UP, randf_range(-error, error))
	var v = aim * clampf(dist * 0.75 + 6.0, 8.0, 27.0)
	var curl = 0.0
	var lift = 0.11
	if kind == "lob" or kind == "cross":
		var flight = clampf(dist / (21.0 if kind == "cross" else 18.0), 0.75, 2.3)
		v = aim * (dist / flight) * 1.15
		v.y = 4.9 * flight
		lift = 0.16
		if kind == "cross":
			curl = -4.0 * signf(p.position.z) * attack_dir(p.team)
	if from_restart == "throwin":
		p.set_state("throw", 0.4)
		v = v.limit_length(18.0)
		v.y = 2.5
		lift = 1.9
	# Offside is judged at the moment of the pass.
	offside_list = []
	if not practice and not from_restart in ["throwin", "corner", "goalkick"]:
		var line = offside_line(p.team)
		for m in _active(p.team):
			if m != p and m.position.x * attack_dir(p.team) > line + 0.3:
				offside_list.append(m)
	receiver = best
	if best != null and p.team == 0 and not best.is_keeper:
		controlled = best
	stats[p.team].passes += 1
	pending_pass = p
	pending_shot = -1
	_kick_done(p, v, curl, lift)

# style: normal, finesse, chip, driven. A high ball becomes a header or volley.
func shoot(p, power, side, style):
	var from_penalty = state == "setpiece" and restart_kind == "penalty"
	_restart_taken()
	# A penalty is too fast to react to: the keeper has to pick a side.
	pen_read = not from_penalty or randf() < 0.25 + teams[1 - p.team][0].keeping * 0.45
	offside_list = []
	receiver = null
	pending_pass = null
	var header = ball.position.y > 1.25
	var volley = not header and ball.position.y > 0.45
	var dir = attack_dir(p.team)
	if side == 0.0:
		# Pick the corner furthest from the keeper.
		side = -signf(teams[1 - p.team][0].position.z + 0.01)
	var goal = Vector3(dir * 52.8, 0, side * (3.1 if style == "finesse" else 2.7))
	var to = goal - ball.position
	to.y = 0.0
	var skill = p.heading if header else (p.shooting + p.finishing) * 0.5
	var error = (1.0 - skill) * (0.11 + power * 0.1)
	error += clampf(3.0 - TeamAI.pressure(p, self), 0.0, 2.0) * 0.015
	error += clampf(p.facing.angle_to(to.normalized()) - 0.8, 0.0, 2.3) * 0.03
	error += clampf(to.length() - 20.0, 0.0, 30.0) * 0.0015
	error += (1.0 - p.stamina) * 0.03 + p.velocity.length() * 0.002 * (1.0 - p.balance)
	if volley:
		error *= 1.35
	if style == "finesse":
		error *= 0.65
	error *= TeamAI.level(p, self).error
	var aim = to.normalized().rotated(Vector3.UP, randf_range(-error, error))
	var speed = lerpf(16.0, 25.0 + p.shooting * 10.0, power)
	var v = aim * speed
	v.y = 1.0 + power * power * 6.5 + randf_range(0.0, error * 25.0)
	var curl = 0.0
	if header:
		v = aim * (11.0 + p.heading * 7.0)
		v.y = -1.2
		p.set_state("header", 0.45)
	elif style == "finesse":
		curl = 9.0 * signf(aim.cross(Vector3(dir, 0, 0)).y + 0.001)
		v = (v * 0.86).rotated(Vector3.UP, -curl * 0.012)
	elif style == "driven":
		v.y = 0.4
	elif style == "chip":
		var flight = clampf(to.length() / 13.0, 0.9, 1.9)
		v = aim * (to.length() / flight) * 1.12
		v.y = (1.0 + 4.9 * flight * flight) / flight
	stats[p.team].shots += 1
	pending_shot = p.team
	shot_age = 0.0
	scorer = p
	_kick_done(p, v, curl, 0.14)
	_say("shot", p)

func tackle(p, sliding):
	if p.busy() or p.cooldown > 0.0 or state != "play":
		return
	p.cooldown = 1.0
	var to = ball.position - p.position
	to.y = 0.0
	if sliding:
		p.face(to)
		p.velocity = p.facing * 9.0
		p.set_state("slide", 0.6)
		p.tackle_done = false
		audio.play("tackle")
		return
	var h = holder
	p.set_state("tackle", 0.25)
	if h == null or h.team == p.team or to.length() > 1.5:
		return
	var chance = 0.45 + (p.tackling - h.dribbling) * 0.7 + (p.strength - h.strength) * 0.25
	# A carrier with the body between defender and ball is shielding it.
	if p.position.distance_to(h.position) < p.position.distance_to(ball.position):
		chance *= 0.45
	chance *= TeamAI.level(p, self).tackle
	if randf() < chance:
		ball.release_tether()
		h.cooldown = 0.7
		ball.velocity = to.normalized().rotated(Vector3.UP, randf_range(-1.0, 1.0)) * 5.0
		holder = null
		windup = {}
		pending_pass = null
		last_touch = p
		stats[p.team].tackles += 1
		audio.play("tackle")
	elif randf() < 0.16 * (1.3 - p.tackling):
		_foul(p, h, false)

func _tackles():
	for t in 2:
		for p in _active(t):
			if p.state != "slide" or p.tackle_done:
				continue
			var foot = p.position + p.facing * 0.8
			if ball.position.y < 0.6 and foot.distance_to(ball.position) < 0.8:
				p.tackle_done = true
				ball.release_tether()
				ball.velocity = p.facing * 9.0
				holder = null
				windup = {}
				pending_pass = null
				last_touch = p
				stats[t].tackles += 1
				continue
			for o in _active(1 - t):
				if foot.distance_to(o.position) < 0.7 and not o.busy():
					p.tackle_done = true
					o.set_state("down", 1.2)
					_foul(p, o, p.facing.dot(o.facing) > 0.5)
					return

func _foul(offender, victim, from_behind):
	if practice:
		return
	var at = victim.position
	var text = "FOUL"
	var event = "foul"
	stats[offender.team].fouls += 1
	added += 0.3
	if from_behind or randf() < 0.18:
		offender.yellows += 1
		stats[offender.team].yellows += 1
		text = "YELLOW CARD  " + offender.short_name()
		event = "yellow"
		if offender.yellows >= 2 and not offender.is_keeper:
			offender.sent_off = true
			offender.visible = false
			offender.position = Vector3(0, 0, 36)
			stats[offender.team].reds += 1
			text = "RED CARD  " + offender.short_name()
			event = "red"
			if offender == controlled:
				controlled = _nearest(0, ball.position)
	var dir = attack_dir(victim.team)
	var kind = "freekick"
	if at.x * dir > 36.0 and absf(at.z) < 20.16:
		kind = "penalty"
		at = Vector3(dir * 41.5, 0, 0)
		text = "PENALTY!"
		event = "penalty"
	hud.announce(text)
	_say(event, offender)
	_set_piece(kind, victim.team, at)

func _keeper(k, delta):
	if keeper_holding == k:
		k.wish = Vector3.ZERO
		return
	if k.sent_off:
		return
	# A diving keeper cannot change course but can still reach the ball.
	if k.state == "dive":
		_save_ball(k)
		return
	if k.busy():
		return
	var t = k.team
	var dir = attack_dir(t)
	var own = -52.5 * dir
	var b = ball.position
	var toward = ball.velocity.x * -dir
	var target = Vector3(own + dir * 1.6, 0, clampf(b.z * 0.2, -2.8, 2.8))
	# Goalkeeper angle bisector: reduce the angle between the two posts.
	var to_ball = b - Vector3(own, 0, 0)
	var angle_z = clampf(to_ball.z / maxf(to_ball.length() + 1.0, 2.0), -1.0, 1.0)
	target.z = clampf(angle_z * 3.15, -3.2, 3.2)
	var danger = toward > 8.0 and absf(b.x - own) < 32.0
	var rushing = false
	if danger:
		keeper_react[t] += delta
		var eta = maxf(0.0, (k.position.x - b.x) / ball.velocity.x)
		var z = b.z + ball.velocity.z * eta
		var delay = TeamAI.level(k, self).keeper * (1.6 - k.reactions)
		if not pen_read:
			z = -z
		if absf(z) < 5.0 and keeper_react[t] > delay:
			target.z = z
			var reach = absf(z - k.position.z)
			if eta < 0.42 and reach > 0.8 and reach < 1.6 + k.keeping * 1.8 and k.cooldown <= 0.0:
				k.face(Vector3(dir, 0, 0))
				k.dive_side = signf((z - k.position.z) * dir)
				k.velocity = Vector3(0, 0, signf(z - k.position.z) * minf(reach / maxf(eta, 0.15), 3.5 + k.keeping * 3.5))
				k.set_state("dive", 0.55)
				k.cooldown = 0.9
				return
	else:
		keeper_react[t] = 0.0
		if holder == null and absf(b.x - own) < 15.0 and absf(b.z) < 17.0 and ball.velocity.length() < 9.0:
			target = b
			rushing = true
		elif holder != null and holder.team != t and absf(holder.position.x - own) < 17.0 and absf(holder.position.z) < 12.0:
			# One-on-one: close down the angle when no defender is covering.
			var cover = false
			for m in _active(t):
				if m != k and absf(m.position.x - own) < absf(holder.position.x - own) and m.position.distance_to(holder.position) < 5.0:
					cover = true
			if not cover:
				target = holder.position
				rushing = true
				if k.position.distance_to(b) < 1.3 and k.cooldown <= 0.0:
					k.cooldown = 1.2
					if randf() < 0.3 + k.keeping * 0.45:
						holder = null
						ball.velocity = Vector3.ZERO
						_catch(k)
						return
	var to = target - k.position
	to.y = 0.0
	k.wish = to.normalized() if to.length() > 0.3 else Vector3.ZERO
	k.sprinting = danger or rushing or to.length() > 4.0
	if to.length() < 0.6:
		k.face(b - k.position)
	_save_ball(k)

func _save_ball(k):
	var dir = attack_dir(k.team)
	var own = -52.5 * dir
	var b = ball.position
	var diving = k.state == "dive"
	var in_box = absf(b.x - own) < 16.5 and absf(b.z) < 20.16
	var flat = Vector2(b.x - k.position.x, b.z - k.position.z).length()
	if not in_box or (holder != null and holder != k):
		return
	if last_touch == k and ball.velocity.x * dir > 0.0:
		return
	# The outstretched arms reach further during a dive.
	var arms = 0.7 + (0.05 + k.keeping * 0.3 if diving else 0.0)
	if not diving and flat < 1.6 and b.y > 1.9 and b.y < 3.2 and k.cooldown <= 0.0 and ball.velocity.length() > 3.0:
		ball.velocity = Vector3(dir * 11.0, 5.0, randf_range(-6.0, 6.0))
		k.set_state("header", 0.45)
		k.cooldown = 0.9
		last_touch = k
		pending_pass = null
		offside_list = []
		audio.play("save")
	elif flat < arms and b.y < 2.4 and ball.velocity.length() > 0.1:
		if ball.velocity.length() < 14.0 + k.keeping * 9.0:
			_count_save(k)
			_catch(k)
		elif diving or k.cooldown <= 0.3:
			_count_save(k)
			ball.velocity = Vector3(dir * 7.0, 3.0, signf(b.z - k.position.z + 0.01) * 9.0)
			last_touch = k
			holder = null
			windup = {}
			k.cooldown = 0.6
			audio.play("save")

func _count_save(k):
	if pending_shot != 1 - k.team:
		return
	stats[1 - k.team].on_target += 1
	stats[k.team].saves += 1
	pending_shot = -1
	audio.play("save")
	_say("save", k)
	if shootout:
		_pen_result(false)

func _catch(k):
	keeper_holding = k
	offside_list = []
	windup = {}
	pending_pass = null
	holder = k
	last_touch = k
	possession = k.team
	timer = 4.0 if k.team == 0 else 1.5
	if k.team == 0:
		controlled = k

func _separate():
	var all = _active(0) + _active(1)
	for i in all.size():
		for j in range(i + 1, all.size()):
			var d = all[j].position - all[i].position
			var gap = d.length()
			if gap < 0.7 and gap > 0.001:
				# The stronger player gives less ground in a shoulder challenge.
				var push = d / gap * (0.7 - gap)
				var share = clampf(0.5 + (all[j].strength - all[i].strength) * 0.6, 0.2, 0.8)
				all[i].position -= push * share
				all[j].position += push * (1.0 - share)

func _check_lines():
	if state != "play":
		return
	if shootout:
		return
	var b = ball.position
	var other = 1 - (last_touch.team if last_touch != null else 0)
	if absf(b.x) > 52.5 + ball.RADIUS:
		var side = signf(b.x)
		var attackers = 0 if attack_dir(0) == side else 1
		if absf(b.z) < 3.66 and b.y < 2.44:
			_goal(attackers)
		elif other == attackers:
			_set_piece("goalkick", other, Vector3(side * 47.0, 0, 5.0 * signf(b.z)))
		else:
			if not practice:
				stats[other].corners += 1
				_say("corner", null, other)
			_set_piece("corner", other, Vector3(side * 52.3, 0, 33.8 * signf(b.z)))
	elif absf(b.z) > 34.0 + ball.RADIUS:
		_set_piece("throwin", other, Vector3(b.x, 0, 33.9 * signf(b.z)))

func _goal(t):
	goals[t] += 1
	if pending_shot == t:
		stats[t].on_target += 1
	pending_shot = -1
	added += 0.5
	var credit = ""
	if last_touch != null and last_touch.team == t:
		scorer = last_touch
		credit = scorer.short_name()
	elif scorer != null and scorer.team == t:
		# A shot that went in off a defender or the keeper still counts to the shooter.
		credit = scorer.short_name()
	else:
		credit = (last_touch.short_name() if last_touch != null else "?") + " (OG)"
		scorer = _nearest(t, ball.position)
	if not practice:
		scorers.append({"team": t, "name": credit, "minute": int(match_minute()) + 1})
	state = "goal"
	timer = 1.8 if practice else 3.2
	holder = null
	windup = {}
	restart_taker = teams[1 - t][0]
	hud.announce("GOAL!" if practice else "GOAL!  %s" % credit, 3.0)
	audio.play("whistle")
	audio.play("cheer")
	Settings.vibrate(200)
	_say("goal", scorer)
	for p in _active(t):
		if not p.is_keeper:
			p.set_state("celebrate", 4.0)

func _dead_ball(delta):
	timer -= delta
	ball.step(delta)
	if ball.hit_net:
		audio.play("net")
	for t in 2:
		for p in _active(t):
			p.wish = Vector3.ZERO
	if state == "goal" and scorer != null and not scorer.sent_off:
		# The scorer runs towards the corner flag, then celebrates there.
		if timer > 1.2:
			var corner = Vector3(signf(ball.position.x) * 48.0, 0, 28.0)
			scorer.state = ""
			scorer.wish = (corner - scorer.position).normalized()
			scorer.sprinting = true
		elif scorer.state == "":
			scorer.set_state("celebrate", 1.2)
	if timer > 0.0:
		return
	if practice:
		_practice_reset()
	elif Settings.data.effects and replay_frames.size() > 60:
		state = "replay"
		replay_at = maxf(0.0, replay_frames.size() - 230.0)
		hud.announce("REPLAY  -  tap or press SHOOT to skip", 30.0)
	else:
		_after_goal()

func _after_goal():
	replay_frames.clear()
	scorer = null
	_kickoff(restart_taker.team)

func _record():
	if practice or shootout or not Settings.data.effects or (state != "play" and state != "setpiece" and (state != "goal" or timer < 2.4)):
		return
	var frame = [ball.position]
	for t in 2:
		for p in teams[t]:
			frame.append([p.position, p.visual.rotation.y, p.velocity.length(), p.state, p.dive_side, p.visual.kick_time])
	replay_frames.append(frame)
	if replay_frames.size() > REPLAY_FRAMES:
		replay_frames.pop_front()

# Plays the last few seconds again at half speed.
func _replay(delta):
	replay_at += delta * 30.0
	var i = int(replay_at)
	if i >= replay_frames.size() - 1 or _skip_pressed():
		hud.announce("", 0.0)
		_after_goal()
		return
	var a = replay_frames[i]
	var b = replay_frames[i + 1]
	var f = replay_at - i
	ball.position = a[0].lerp(b[0], f)
	var n = 1
	for t in 2:
		for p in teams[t]:
			var now = a[n]
			p.position = now[0].lerp(b[n][0], f)
			p.visual.rotation.y = lerp_angle(now[1], b[n][1], f)
			p.visual.kick_time = now[5]
			p.visual.animate(delta * 0.5, now[2], now[3], now[4], false)
			n += 1

func _end_half():
	_reset_play()
	audio.play("whistle")
	replay_frames.clear()
	if half == 2 and goals[0] == goals[1] and config.get("knockout", false):
		_start_shootout()
		return
	if half == 1:
		state = "halftime"
		_say("halftime")
	else:
		state = "fulltime"
		_say("fulltime")
	break_reached.emit(state)

func start_second_half():
	half = 2
	clock = 0.0
	added = 1.0
	for t in 2:
		for p in _active(t):
			p.stamina = minf(1.0, p.stamina + 0.3)
	_kickoff(1)

# ---- Penalty shootout ----

func _start_shootout():
	# Match statistics stop at the final whistle.
	open_stats = stats.duplicate(true)
	shootout = true
	pen_turn = 0
	hud.announce("PENALTY SHOOTOUT", 3.0)
	_next_penalty()

func _next_penalty():
	pen_done = false
	pen_clock = 0.0
	keeper_react = [0.0, 0.0]
	for side in 2:
		var n = 0
		for p in _active(side):
			p.velocity = Vector3.ZERO
			p.state = ""
			if not p.is_keeper:
				p.position = Vector3(-6.0 + n * 1.2, 0, -4.0 if side == 0 else 4.0)
				n += 1
	var order = _active(pen_turn).filter(func(p): return not p.is_keeper)
	order.sort_custom(func(a, b): return a.finishing + a.shooting > b.finishing + b.shooting)
	var taker = order[pens_taken[pen_turn] % order.size()]
	_set_piece("penalty", pen_turn, Vector3(attack_dir(pen_turn) * 41.5, 0, 0), taker)

func _shootout_play(delta):
	var k = teams[1 - pen_turn][0]
	if not pen_done:
		_keeper(k, delta)
	if keeper_holding != null:
		ball.place(k.position)
		ball.position = k.position + k.facing * 0.4 + Vector3(0, 1.1, 0)
		_pen_result(false)
	else:
		ball.step(delta)
		if ball.hit_post:
			audio.play("post")
		if ball.hit_net:
			audio.play("net")
		if not windup.is_empty():
			_release(delta)
	var dir = attack_dir(pen_turn)
	pen_clock += delta
	if not pen_done and ball.position.x * dir > 52.5 + ball.RADIUS:
		_pen_result(absf(ball.position.z) < 3.66 and ball.position.y < 2.44)
	elif not pen_done and pen_clock > 4.0:
		_pen_result(false)
	if pen_done:
		pen_timer -= delta
		if pen_timer <= 0.0:
			if _shootout_decided():
				stats = open_stats
				_reset_play()
				state = "fulltime"
				_say("fulltime")
				break_reached.emit("fulltime")
			else:
				pen_turn = 1 - pen_turn
				_next_penalty()

func _pen_result(scored):
	if pen_done:
		return
	pen_done = true
	pen_timer = 2.0
	pens_taken[pen_turn] += 1
	if scored:
		pens[pen_turn] += 1
		audio.play("cheer")
	hud.announce(("SCORED!" if scored else "NO GOAL!") + "   %d - %d" % [pens[0], pens[1]], 1.8)

# Best of five, then sudden death in pairs.
func _shootout_decided():
	if maxi(pens_taken[0], pens_taken[1]) > 5:
		return pens_taken[0] == pens_taken[1] and pens[0] != pens[1]
	return pens[0] > pens[1] + 5 - pens_taken[1] or pens[1] > pens[0] + 5 - pens_taken[0]

# Substitutions are made at the next stoppage.
func queue_sub(t, pitch, bench):
	var queued = sub_queue.filter(func(s): return s.team == t).size()
	if subs_used[t] + queued >= MAX_SUBS or teams[t][pitch].sent_off:
		return false
	for s in sub_queue:
		if s.team == t and (s.pitch == pitch or s.bench == bench):
			return false
	sub_queue.append({"team": t, "pitch": pitch, "bench": bench})
	return true

func _apply_subs():
	_ai_subs()
	for s in sub_queue:
		var t = s.team
		var p = teams[t][s.pitch]
		if p.sent_off:
			continue
		var list = squad[t].players
		var off = list[s.pitch]
		var on = list[s.bench]
		list[s.pitch] = on
		# A replaced player cannot return.
		off.used = true
		list[s.bench] = off
		p.apply(on)
		subs_used[t] += 1
		added += 0.3
		hud.announce("SUBSTITUTION  %s ON" % p.short_name())
		_say("sub", p)
	sub_queue.clear()

func _ai_subs():
	if practice or shootout or half != 2 or clock < half_seconds * 0.35 or subs_used[1] >= 3 or not sub_queue.is_empty():
		return
	var tired = null
	for p in _active(1):
		if not p.is_keeper and p.stamina < 0.45 and (tired == null or p.stamina < tired.stamina):
			tired = p
	if tired == null:
		return
	for i in range(12, squad[1].players.size()):
		if not squad[1].players[i].get("used", false):
			queue_sub(1, tired.index, i)
			return

# ---- Practice arena ----

func _setup_practice():
	for t in 2:
		for p in teams[t]:
			var keep = false
			if t == 0:
				keep = p.index == 9 or (drill == "Free play" and (p.index == 8 or p.index == 10))
			else:
				keep = p.index == 0 or (drill == "Free kicks" and p.index < 4)
			p.sent_off = not keep
			p.visible = keep
			if not keep:
				p.position = Vector3(0, 0, 36)
	referee.visible = false
	_practice_reset()

func _practice_reset():
	resetting = true
	_reset_play()
	replay_frames.clear()
	scorer = null
	var p = teams[0][9]
	controlled = p
	var keeper = teams[1][0]
	keeper.position = Vector3(50.8, 0, 0)
	keeper.velocity = Vector3.ZERO
	keeper.state = ""
	p.state = ""
	p.velocity = Vector3.ZERO
	p.stamina = 1.0
	if drill == "Penalties":
		_set_piece("penalty", 0, Vector3(41.5, 0, 0))
	elif drill == "Free kicks":
		_set_piece("freekick", 0, Vector3(randf_range(27.0, 32.0), 0, randf_range(-12.0, 12.0)))
	else:
		state = "play"
		var at = Vector3(randf_range(24.0, 33.0), 0, randf_range(-12.0, 12.0))
		p.position = at
		p.face(Vector3(1, 0, 0))
		ball.place(at + Vector3(0.6, 0, 0))
		for i in [8, 10]:
			var m = teams[0][i]
			if not m.sent_off:
				m.position = Vector3(30.0, 0, 14.0 if i == 10 else -14.0)
	resetting = false

# Starts the next attempt once the current one is clearly over.
func _watch_drill(delta):
	var lost = drill != "Free play" and (keeper_holding != null or (holder != null and holder.team == 1))
	if pending_shot == 0 or lost:
		shot_age += delta
		if shot_age > 3.5:
			_practice_reset()
	if keeper_holding != null and drill == "Free play" and timer < 0.3:
		_practice_reset()
