extends RefCounted

# Positions for the ten outfield players: x = -1 (own goal) to 1, z = -1 to 1.
const FORMATIONS = {
	"4-3-3": [[-0.6,-0.7],[-0.65,-0.25],[-0.65,0.25],[-0.6,0.7],[-0.2,-0.4],[-0.3,0.0],[-0.2,0.4],[0.25,-0.7],[0.35,0.0],[0.25,0.7]],
	"4-4-2": [[-0.6,-0.7],[-0.65,-0.25],[-0.65,0.25],[-0.6,0.7],[-0.15,-0.7],[-0.22,-0.25],[-0.22,0.25],[-0.15,0.7],[0.3,-0.2],[0.3,0.2]],
	"4-2-3-1": [[-0.6,-0.7],[-0.65,-0.25],[-0.65,0.25],[-0.6,0.7],[-0.35,-0.25],[-0.35,0.25],[0.05,-0.65],[0.05,0.0],[0.05,0.65],[0.4,0.0]],
	"3-5-2": [[-0.65,-0.45],[-0.68,0.0],[-0.65,0.45],[-0.2,-0.8],[-0.3,-0.3],[-0.1,0.0],[-0.3,0.3],[-0.2,0.8],[0.3,-0.22],[0.3,0.22]],
	"5-3-2": [[-0.55,-0.8],[-0.68,-0.4],[-0.7,0.0],[-0.68,0.4],[-0.55,0.8],[-0.2,-0.4],[-0.28,0.0],[-0.2,0.4],[0.3,-0.22],[0.3,0.22]],
	"4-1-4-1": [[-0.6,-0.7],[-0.65,-0.25],[-0.65,0.25],[-0.6,0.7],[-0.42,0.0],[-0.08,-0.7],[-0.12,-0.25],[-0.12,0.25],[-0.08,0.7],[0.38,0.0]],
	"3-4-3": [[-0.65,-0.45],[-0.68,0.0],[-0.65,0.45],[-0.2,-0.75],[-0.25,-0.25],[-0.25,0.25],[-0.2,0.75],[0.28,-0.6],[0.36,0.0],[0.28,0.6]],
}
# push: how far the block moves up. press: players chasing the ball.
# width: spread in possession. patience: seconds on the ball before looking to pass.
# direct: taste for forward and through passes.
const TACTICS = {
	"Balanced": {"push": 0.0, "press": 1, "width": 1.0, "patience": 1.4, "direct": 0.5},
	"Possession": {"push": 3.0, "press": 1, "width": 1.05, "patience": 0.8, "direct": 0.15},
	"Counterattack": {"push": -8.0, "press": 1, "width": 0.95, "patience": 0.9, "direct": 1.0},
	"High pressing": {"push": 8.0, "press": 3, "width": 1.0, "patience": 1.2, "direct": 0.6},
	"Defensive": {"push": -11.0, "press": 1, "width": 0.85, "patience": 1.5, "direct": 0.4},
	"Attacking": {"push": 10.0, "press": 2, "width": 1.05, "patience": 1.2, "direct": 0.7},
	"Wide play": {"push": 2.0, "press": 1, "width": 1.3, "patience": 1.2, "direct": 0.5},
	"Quick build-up": {"push": 3.0, "press": 1, "width": 1.0, "patience": 0.45, "direct": 0.75},
}
# Difficulty changes thinking and execution, never running speed.
# react: seconds between decisions. error: multiplier on pass and shot scatter.
# tackle: tackle success. keeper: keeper reaction delay. press: extra chasers.
const DIFFICULTY = {
	"Beginner": {"react": 0.6, "error": 1.9, "tackle": 0.55, "keeper": 0.34, "press": -1},
	"Amateur": {"react": 0.45, "error": 1.55, "tackle": 0.7, "keeper": 0.29, "press": 0},
	"Semi-Pro": {"react": 0.32, "error": 1.25, "tackle": 0.85, "keeper": 0.23, "press": 0},
	"Professional": {"react": 0.22, "error": 1.0, "tackle": 1.0, "keeper": 0.19, "press": 0},
	"World Class": {"react": 0.14, "error": 0.75, "tackle": 1.12, "keeper": 0.15, "press": 0},
	"Legendary": {"react": 0.08, "error": 0.55, "tackle": 1.25, "keeper": 0.11, "press": 1},
}

# Returns a tactical phase that follows the state of the ball, not only the
# configured club style. This lets the same formation expand or compress.
static func phase(game, team):
	var ball = game.ball.position
	var dir = game.attack_dir(team)
	if game.possession == team:
		if ball.x * dir > 18.0:
			return "Attacking"
		if ball.x * dir < -18.0:
			return "Balanced"
		return "Balanced"
	return "Defensive" if ball.x * dir > -8.0 else "Balanced"

static func phase_shape(game, team):
	match phase(game, team):
		"Attacking":
			return {"push": 10.0, "press": 2, "width": 1.12}
		"Defensive":
			return {"push": -10.0, "press": 1, "width": 0.84}
		_:
			return {"push": 0.0, "press": 1, "width": 1.0}

static func spot(p, game):
	var dir = game.attack_dir(p.team)
	var ball = game.ball.position
	var attacking = game.possession == p.team
	var tactic = game.tactic_for(p.team)
	var phase_data = phase_shape(game, p.team)
	var phase_push = phase_data.push if attacking else phase_data.push * 0.55
	var phase_width = phase_data.width
	var x = p.home.x * 40.0 * dir + ball.x * 0.6 + (tactic.push + phase_push) * dir
	var z = p.home.y * (30.0 * tactic.width * phase_width if attacking else 21.0 * phase_width) + ball.z * (0.25 if attacking else 0.4)
	if attacking:
		x += 10.0 * dir
		if p.home.x > 0.0:
			# Forwards alternate runs in behind with coming short, on a diagonal.
			x += sin(game.time * 0.7 + p.index) * (4.0 + p.positioning * 4.0) * dir
			z += cos(game.time * 0.45 + p.index * 2.0) * 5.0
		elif p.home.x < -0.5 and absf(p.home.y) > 0.6 and signf(ball.z) == signf(p.home.y):
			x += 15.0 * dir
	# Stay level with the offside line.
	var line = game.offside_line(p.team)
	if x * dir > line:
		x = line * dir
	return Vector3(clampf(x, -50.0, 50.0), 0, clampf(z, -32.0, 32.0))

static func level(p, game):
	return DIFFICULTY[game.difficulty] if p.team == 1 else DIFFICULTY["Professional"]

static func think(game, delta):
	for t in 2:
		var mates = game.teams[t].filter(func(p): return not p.sent_off and not p.is_keeper)
		var by_ball = mates.duplicate()
		by_ball.sort_custom(func(a, b): return a.position.distance_squared_to(game.ball.position) < b.position.distance_squared_to(game.ball.position))
		var count = game.tactic_for(t).press
		if t == 1:
			count += DIFFICULTY[game.difficulty].press
		var chasers = by_ball.slice(0, maxi(1, count))
		var marked = []
		for p in mates:
			p.jockey = false if p != game.controlled else p.jockey
			if p == game.controlled or p.busy():
				continue
			p.think_time -= delta
			if p == game.holder:
				_on_ball(p, game)
				continue
			var h = game.holder
			var chase = p in chasers and game.keeper_holding == null and (h == null or h.team != t)
			if p == game.receiver:
				chase = true
			# Tackling is checked every frame; movement only when the player next thinks.
			if chase and h != null and h.team != t and p.cooldown <= 0.0 and p.position.distance_to(game.ball.position) < 1.4:
				if randf() < delta * 3.0 * p.tackling * level(p, game).tackle:
					game.tackle(p, false)
			if p.think_time > 0.0:
				continue
			p.think_time = level(p, game).react * randf_range(0.7, 1.3) * (1.4 - p.reactions * 0.5)
			var target = spot(p, game)
			if chase:
				var lead = clampf(p.position.distance_to(game.ball.position) / 14.0, 0.1, 0.8)
				target = game.ball.predict(lead)
				# A receiver steps into the path of the pass instead of chasing its far end.
				if p == game.receiver and game.ball.velocity.length() > 4.0:
					target = Geometry3D.get_closest_point_to_segment(p.position, game.ball.position, game.ball.predict(1.5))
					target.y = 0.0
				# The second presser covers goal side instead of doubling up.
				if p != game.receiver and chasers.size() > 1 and p != chasers[0]:
					var own = Vector3(-52.5 * game.attack_dir(t), 0, 0)
					target += (own - target).normalized() * 4.0
			elif h != null and h.team != t and p.home.x < 0.1:
				target = _mark(p, game, target, marked)
			elif h == null and game.ball.velocity.length() > 6.0 and t != game.possession:
				# Step into the passing lane when the player reads it in time.
				var near = Geometry3D.get_closest_point_to_segment(p.position, game.ball.position, game.ball.predict(1.2))
				if near.distance_to(p.position) < 0.6 + p.interceptions * 1.8:
					target = near
					chase = true
			var to = target - p.position
			p.wish = to.normalized() * clampf(to.length() / 4.0, 0.0, 1.0) if to.length() > 0.6 else Vector3.ZERO
			p.sprinting = chase or to.length() > 13.0
			if not chase:
				for other in mates:
					var away = p.position - other.position
					if other != p and away.length() < 4.0 and away.length() > 0.01:
						p.wish += away.normalized() * (4.0 - away.length()) * 0.15

static func _mark(p, game, zone, marked):
	var best = null
	var best_d = 11.0
	for o in game.teams[1 - p.team]:
		if o.sent_off or o.is_keeper or o == game.holder or o in marked:
			continue
		var d = o.position.distance_to(zone)
		if d < best_d:
			best_d = d
			best = o
	if best == null:
		return zone
	marked.append(best)
	var own = Vector3(-52.5 * game.attack_dir(p.team), 0, 0)
	var goal_side = best.position + (own - best.position).normalized() * (2.8 - p.positioning * 1.6)
	return zone.lerp(goal_side, 0.45 + p.positioning * 0.45)

static func pressure(p, game):
	var nearest = 99.0
	for o in game.teams[1 - p.team]:
		if not o.sent_off:
			nearest = minf(nearest, o.position.distance_to(p.position))
	return nearest

static func _lane_open(game, team, from, to, width):
	for o in game.teams[1 - team]:
		if o.sent_off or o.is_keeper:
			continue
		var c = Geometry3D.get_closest_point_to_segment(o.position, from, to)
		if c.distance_to(o.position) < width:
			return false
	return true

static func _on_ball(p, game):
	var dir = game.attack_dir(p.team)
	var goal = Vector3(52.5 * dir, 0, 0)
	var to_goal = goal - p.position
	var near = pressure(p, game)
	var tactic = game.tactic_for(p.team)
	p.wish = to_goal.normalized()
	for o in game.teams[1 - p.team]:
		var away = p.position - o.position
		if not o.sent_off and away.length() < 6.0 and away.length() > 0.01:
			p.wish += away.normalized() * (6.0 - away.length()) * 0.18
	if absf(p.position.z) > 29.0:
		p.wish.z = -signf(p.position.z)
	p.wish = p.wish.normalized()
	p.sprinting = near > 5.0
	p.jockey = false
	if p.cooldown > 0.0 or p.position.distance_to(game.ball.position) > 1.4 or p.think_time > 0.0:
		return
	p.think_time = level(p, game).react * randf_range(0.8, 1.6) * (1.3 - p.vision * 0.4)
	var distance = to_goal.length()
	var sight = _lane_open(game, p.team, p.position, goal, 1.2)
	if distance < 12.0 or (distance < 18.0 + p.shooting * 8.0 and (sight or near < 2.0)):
		game.shoot(p, clampf(distance / 30.0 + randf_range(0.2, 0.4), 0.35, 0.95), signf(randf() - 0.5), "finesse" if p.finishing > 0.82 and randf() < 0.3 else "normal")
		return
	var held = game.time - game.held_since
	if near < 3.0 or held > tactic.patience + randf_range(0.0, 1.0):
		if absf(p.position.z) > 19.0 and p.position.x * dir > 28.0:
			game.pass_ball(p, (Vector3(42.0 * dir, 0, 0) - p.position).normalized(), "cross")
		else:
			var kind = "through" if randf() < tactic.direct * 0.4 else "pass"
			game.pass_ball(p, to_goal.normalized(), kind, tactic.direct)
