extends RefCounted

# Eight-club knockout. The state lives in the saved settings.
const Settings = preload("res://scripts/core/settings.gd")
const Database = preload("res://scripts/core/database.gd")
const ROUNDS = ["Quarter-final", "Semi-final", "Final"]

static func start(club):
	var others = range(Database.teams.size())
	others.erase(club)
	others.shuffle()
	var alive = [club] + others.slice(0, 7)
	alive.shuffle()
	Settings.data.cup = {"club": club, "round": 0, "alive": alive, "log": [], "out": false}
	Settings.save_all()

static func opponent():
	var cup = Settings.data.cup
	var at = cup.alive.find(cup.club)
	return cup.alive[at + 1 if at % 2 == 0 else at - 1]

static func finished():
	var cup = Settings.data.cup
	return cup.out or cup.round >= ROUNDS.size()

# Records the player's tie and simulates the others from the team ratings.
static func advance(mine, theirs, pens):
	var cup = Settings.data.cup
	var won = mine > theirs or (mine == theirs and pens[0] > pens[1])
	var next = []
	for i in range(0, cup.alive.size(), 2):
		var a = cup.alive[i]
		var b = cup.alive[i + 1]
		var winner
		var line
		if a == cup.club or b == cup.club:
			var rival = b if a == cup.club else a
			winner = cup.club if won else rival
			line = "%s %d - %d %s" % [_name(cup.club), mine, theirs, _name(rival)]
			if mine == theirs:
				line += "  (%d - %d pens)" % [pens[0], pens[1]]
		else:
			var edge = (Database.teams[a].ratings.overall - Database.teams[b].ratings.overall) * 0.04
			winner = a if randf() < clampf(0.5 + edge, 0.15, 0.85) else b
			line = "%s beat %s  (simulated)" % [_name(winner), _name(b if winner == a else a)]
		cup.log.append("%s:  %s" % [ROUNDS[cup.round], line])
		next.append(winner)
	cup.alive = next
	cup.round += 1
	cup.out = not won
	Settings.save_all()

static func _name(i):
	return Database.teams[i].name
