extends CanvasLayer

const Style = preload("res://scripts/ui/style.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const ModelView = preload("res://scripts/ui/model_view.gd")
const SettingsScreen = preload("res://scripts/ui/settings_screen.gd")
const Music = preload("res://scripts/audio/menu_music.gd")
const MatchAudio = preload("res://scripts/audio/match_audio.gd")
const Settings = preload("res://scripts/core/settings.gd")
const Database = preload("res://scripts/core/database.gd")
const Cup = preload("res://scripts/core/cup.gd")
const Trophy = preload("res://scripts/ui/trophy.gd")
const TeamAI = preload("res://scripts/ai/team_ai.gd")
const Stadium = preload("res://scripts/stadiums/stadium.gd")
const Cam = preload("res://scripts/camera/match_camera.gd")

signal start_match(config)

const TIPS = [
	"Hold SHOOT to build power. Hold SKILL at the same time for a finesse shot.",
	"Hold THROUGH while releasing SHOOT to chip the goalkeeper.",
	"Defending? Hold SKILL to jockey and stay goal side.",
	"A lob from wide in the final third becomes a cross.",
	"Press SHOOT as a high ball arrives to head or volley it.",
	"Sprinting drains stamina. Tired players are slower and less accurate.",
]
const DRILLS = [["Free play", "Three attackers against the goalkeeper."], ["Finishing", "One on one from around the box."], ["Free kicks", "Beat the wall and the keeper."], ["Penalties", "You against the keeper from the spot."]]

var music
var root: Control
var page: Control
var screen = "main"
var back_to = "main"
var choice = {"home": 0, "away": 1, "home_kit": 0, "away_kit": 1, "stadium": 0, "time": 2, "weather": 0}
var picked = -1

func _ready():
	layer = 5
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop()
	music = Music.new()
	add_child(music)
	show_screen("main")

func set_active(on):
	visible = on
	music.playing(on)

func _backdrop():
	var shader = Shader.new()
	shader.code = """shader_type canvas_item;
float beam(vec2 uv, vec2 from, float angle, float width) {
	vec2 d = uv - from;
	float a = atan(d.x, d.y) - angle;
	return exp(-a * a / width) * exp(-length(d) * 1.1);
}
void fragment() {
	vec2 uv = UV * vec2(1.78, 1.0);
	vec3 c = mix(vec3(0.015, 0.025, 0.065), vec3(0.03, 0.07, 0.13), UV.y);
	c += vec3(0.1, 0.55, 0.5) * beam(uv, vec2(0.1, -0.1), 0.45 + sin(TIME * 0.35) * 0.18, 0.012);
	c += vec3(0.45, 0.6, 0.1) * beam(uv, vec2(1.68, -0.1), -0.5 + sin(TIME * 0.27 + 2.0) * 0.2, 0.015);
	float horizon = smoothstep(0.7, 0.72, UV.y);
	float depth = 1.0 / max(UV.y - 0.66, 0.02);
	float stripe = step(0.5, fract((UV.x - 0.5) * depth * 1.4));
	c = mix(c, mix(vec3(0.012, 0.07, 0.035), vec3(0.018, 0.1, 0.045), stripe) * (0.5 + UV.y * 0.6), horizon);
	vec2 cell = floor(UV * vec2(170.0, 60.0));
	float spark = fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5);
	float stand = step(0.54, UV.y) * (1.0 - horizon);
	c += vec3(0.5, 0.6, 0.8) * step(0.985, spark) * stand * (0.3 + 0.3 * sin(TIME * 3.0 + spark * 500.0));
	c *= 1.0 - 0.5 * length(UV - vec2(0.5));
	COLOR = vec4(c, 1.0);
}"""
	var material = ShaderMaterial.new()
	material.shader = shader
	var rect = ColorRect.new()
	rect.material = material
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func show_screen(which):
	screen = which
	back_to = "main"
	picked = -1
	if page != null:
		page.queue_free()
	page = MarginContainer.new()
	for side in ["left", "right"]:
		page.add_theme_constant_override("margin_" + side, 56)
	for side in ["top", "bottom"]:
		page.add_theme_constant_override("margin_" + side, 30)
	root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.modulate.a = 0.0
	page.create_tween().tween_property(page, "modulate:a", 1.0, 0.22)
	call("_screen_" + which)

func _unhandled_input(event):
	if visible and screen != "main" and screen != "loading" and event.is_action_pressed("ui_cancel"):
		show_screen(back_to)
		get_viewport().set_input_as_handled()

func _header(column, title, subtitle = ""):
	var line = Style.row(column, 20)
	Style.button(line, "<  BACK", func(): show_screen(back_to)).custom_minimum_size = Vector2(140, 56)
	var text = Style.column(line, 0)
	Style.label(text, title, 34, Style.TEXT, 900)
	if subtitle != "":
		Style.label(text, subtitle, 16, Style.MUTED)

func _screen_main():
	var line = Style.row(page, 30)
	var left = Style.column(line, 8)
	left.custom_minimum_size = Vector2(520, 0)
	Style.label(left, "NIGHT LEAGUE", 66, Style.TEXT, 900)
	Style.label(left, "F O O T B A L L", 30, Style.ACCENT, 700)
	var gap = Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	left.add_child(gap)
	var first = null
	for item in [["KICK OFF", "setup"], ["TOURNAMENT", "cup"], ["TRAINING & PRACTICE", "training"], ["TEAM MANAGEMENT", "squad"], ["SETTINGS", "settings"], ["PROFILE", "profile"], ["HOW TO PLAY", "help"]]:
		var b = Style.button(left, item[0], show_screen.bind(item[1]), first == null, 26 if first == null else 21)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(440, 76 if first == null else 56)
		if first == null:
			first = b
	var quit = Style.button(left, "EXIT GAME", func(): get_tree().quit())
	quit.alignment = HORIZONTAL_ALIGNMENT_LEFT
	first.grab_focus()
	# Cover art: the team's own players, rendered live.
	var team = Database.teams[choice.home]
	var art = Style.row(line, -90)
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in [8, 9, 10]:
		var view = ModelView.make(Vector2(340, 700 if i == 9 else 590), false)
		view.size_flags_vertical = Control.SIZE_SHRINK_END
		art.add_child(view)
		view.show_player(team.players[i], _kit(team, choice.home_kit), i != 9)

func _kit(team, which):
	var colors = team.kits["home" if which == 0 else "away"]
	return {"shirt": colors[0], "shorts": colors[1], "trim": colors[2], "keeper": "e3b80c"}

func _fix_clash():
	var home = _kit(Database.teams[choice.home], choice.home_kit)
	var away = Database.teams[choice.away]
	if Database.clash(home.shirt, _kit(away, choice.away_kit).shirt):
		choice.away_kit = 1 - choice.away_kit

func _team_card(parent, side):
	var panel = Style.panel(parent)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column = Style.column(panel, 6)
	var team = Database.teams[choice[side]]
	Style.label(column, "HOME  (YOU)" if side == "home" else "AWAY  (CPU)", 15, Style.ACCENT, 800)
	var pick = Style.row(column, 8)
	Style.button(pick, "<", _change_team.bind(side, -1))
	var middle = Style.row(pick, 14)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_child(Crest.make(team, 88))
	var names = Style.column(middle, 0)
	Style.label(names, team.name.to_upper(), 24, Style.TEXT, 900)
	Style.label(names, "%s  |  %s" % [team.formation, team.tactic], 14, Style.MUTED)
	Style.button(pick, ">", _change_team.bind(side, 1))
	var ratings = Style.row(column, 6)
	ratings.alignment = BoxContainer.ALIGNMENT_CENTER
	for r in [["OVR", "overall"], ["ATT", "attack"], ["MID", "midfield"], ["DEF", "defence"], ["GK", "goalkeeper"]]:
		var cell = Style.column(ratings, 0)
		cell.custom_minimum_size = Vector2(80, 0)
		var number = Style.label(cell, str(int(team.ratings[r[1]])), 30, Style.ACCENT if r[0] == "OVR" else Style.TEXT, 900)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var caption = Style.label(cell, r[0], 13, Style.MUTED)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var kit = _kit(team, choice[side + "_kit"])
	var kit_line = Style.row(column, 10)
	kit_line.alignment = BoxContainer.ALIGNMENT_CENTER
	for color in [kit.shirt, kit.shorts, kit.trim]:
		var swatch = ColorRect.new()
		swatch.color = Color(color)
		swatch.custom_minimum_size = Vector2(36, 36)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		kit_line.add_child(swatch)
	Style.button(kit_line, "HOME KIT" if choice[side + "_kit"] == 0 else "AWAY KIT", _change_kit.bind(side), false, 17)

func _change_team(side, step):
	var other = "away" if side == "home" else "home"
	choice[side] = posmod(choice[side] + step, Database.teams.size())
	if choice[side] == choice[other]:
		choice[side] = posmod(choice[side] + step, Database.teams.size())
	choice.home_kit = 0
	_fix_clash()
	show_screen("setup")

func _change_kit(side):
	choice[side + "_kit"] = 1 - choice[side + "_kit"]
	show_screen("setup")

func _screen_setup():
	_fix_clash()
	var column = Style.column(page, 12)
	_header(column, "KICK OFF", "Choose the sides and the conditions")
	var cards = Style.row(column, 18)
	_team_card(cards, "home")
	var versus = Style.label(cards, "VS", 44, Style.ACCENT, 900)
	versus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_team_card(cards, "away")
	var panel = Style.panel(column)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 50)
	grid.add_theme_constant_override("v_separation", 6)
	panel.add_child(grid)
	var levels = TeamAI.DIFFICULTY.keys()
	var halves = [2, 4, 6, 10]
	var stadiums = []
	for n in Stadium.NAMES:
		stadiums.append(n.split(" (")[0])
	var cells = []
	for i in 6:
		var cell = VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cell)
		cells.append(cell)
	Style.selector(cells[0], "Difficulty", levels, maxi(0, levels.find(Settings.data.difficulty)), func(i): _save("difficulty", levels[i]))
	Style.selector(cells[1], "Stadium", stadiums, choice.stadium, func(i): choice.stadium = i)
	Style.selector(cells[2], "Half length", ["2 min", "4 min", "6 min", "10 min"], maxi(0, halves.find(int(Settings.data.half_minutes))), func(i): _save("half_minutes", halves[i]))
	Style.selector(cells[3], "Time of day", ["Day", "Evening", "Night"], choice.time, func(i): choice.time = i)
	Style.selector(cells[4], "Camera", Cam.MODES, int(Settings.data.camera), func(i): _save("camera", i))
	Style.selector(cells[5], "Weather", ["Clear", "Rain"], choice.weather, func(i): choice.weather = i)
	var bottom = Style.row(column, 16)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	Style.button(bottom, "MY SQUAD", _open_squad.bind("setup")).custom_minimum_size = Vector2(220, 64)
	Style.button(bottom, "MATCH SETTINGS", _open_settings.bind("setup")).custom_minimum_size = Vector2(260, 64)
	var play = Style.button(bottom, "PLAY MATCH  >", _load_match.bind("match", ""), true, 26)
	play.custom_minimum_size = Vector2(340, 64)
	play.grab_focus()

func _save(key, value):
	Settings.data[key] = value
	Settings.save_all()

func _open_squad(from):
	show_screen("squad")
	back_to = from

func _open_settings(from):
	show_screen("settings")
	back_to = from

# The chosen team with the player's saved line-up applied.
func _lineup(index):
	var team = Database.team(index)
	var saved = Settings.data.lineups.get(team.id, {})
	if saved.is_empty():
		return team
	var by_id = {}
	for p in team.players:
		by_id[p.id] = p
	var ordered = []
	for id in saved.order:
		if by_id.has(id):
			ordered.append(by_id[id])
			by_id.erase(id)
	ordered.append_array(by_id.values())
	team.players = ordered
	team.formation = saved.formation
	team.tactic = saved.tactic
	return team

func _store_lineup(team):
	var order = []
	for p in team.players:
		order.append(p.id)
	Settings.data.lineups[team.id] = {"order": order, "formation": team.formation, "tactic": team.tactic}
	Settings.save_all()

func _screen_squad():
	_build_squad(_lineup(choice.home))

func _build_squad(team):
	for child in page.get_children():
		child.queue_free()
	var column = Style.column(page, 10)
	_header(column, "TEAM MANAGEMENT", "Select two players to swap them")
	var line = Style.row(column, 18)
	var field = Panel.new()
	field.custom_minimum_size = Vector2(700, 690)
	field.add_theme_stylebox_override("panel", Style.box(Color(0.03, 0.2, 0.09, 0.95), 12, Color(1, 1, 1, 0.3), 2))
	line.add_child(field)
	var halfway = ColorRect.new()
	halfway.color = Color(1, 1, 1, 0.25)
	halfway.position = Vector2(0, 120)
	halfway.size = Vector2(700, 2)
	field.add_child(halfway)
	var shape = TeamAI.FORMATIONS[team.formation]
	for i in 11:
		var spot = Vector2(-1.0, 0.0) if i == 0 else Vector2(shape[i - 1][0], shape[i - 1][1])
		var b = _player_button(field, team, i)
		b.custom_minimum_size = Vector2(128, 58)
		b.size = Vector2(128, 58)
		b.position = Vector2(350 + spot.y * 340 - 64, 690 - 80 - (spot.x + 1.0) * 410)
	var right = Style.column(line, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var names = []
	for t in Database.teams:
		names.append(t.name)
	Style.selector(right, "Club", names, choice.home, _change_club, 260)
	var formations = TeamAI.FORMATIONS.keys()
	Style.selector(right, "Formation", formations, formations.find(team.formation), _change_plan.bind(team, "formation", formations), 260)
	var tactics = TeamAI.TACTICS.keys()
	Style.selector(right, "Tactic", tactics, tactics.find(team.tactic), _change_plan.bind(team, "tactic", tactics), 260)
	Style.label(right, "SUBSTITUTES", 16, Style.ACCENT, 800)
	var bench = GridContainer.new()
	bench.columns = 4
	right.add_child(bench)
	for i in range(11, team.players.size()):
		_player_button(bench, team, i).custom_minimum_size = Vector2(170, 54)
	var shown = team.players[picked if picked >= 0 else 9]
	var info = Style.panel(right)
	var split = Style.row(info, 12)
	var portrait = ModelView.make(Vector2(190, 230), true)
	split.add_child(portrait)
	portrait.show_player(shown, _kit(team, 0), false)
	var details = Style.column(split, 3)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Style.label(details, "%s  %d" % [shown.name, int(shown.overall)], 24, Style.TEXT, 900)
	Style.label(details, "%s  |  Age %d  |  %d cm  %d kg  |  %s foot  |  Form: %s" % [shown.position, int(shown.age), int(shown.height), int(shown.weight), shown.foot, shown.form], 14, Style.MUTED)
	var grid = GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	details.add_child(grid)
	for key in shown.attributes:
		if key == "keeping" and shown.position != "GK":
			continue
		var attribute_name = Style.label(grid, key.capitalize(), 13, Style.MUTED)
		attribute_name.custom_minimum_size = Vector2(90, 0)
		var value = int(shown.attributes[key])
		Style.label(grid, str(value), 15, Style.ACCENT if value >= 85 else Style.TEXT, 800)

func _player_button(parent, team, i):
	var p = team.players[i]
	var parts = String(p.name).split(" ")
	var b = Style.button(parent, "%d  %s\n%s %d" % [int(p.number), parts[parts.size() - 1], p.position, int(p.overall)], _pick.bind(team, i), picked == i, 15)
	if i == maxi(picked, 0):
		b.grab_focus.call_deferred()
	return b

func _pick(team, i):
	if picked < 0 or picked == i:
		picked = i
	else:
		var a = team.players[picked]
		# The goalkeeper's shirt only goes to another goalkeeper.
		var b = team.players[i]
		if (picked == 0 and b.position != "GK") or (i == 0 and a.position != "GK"):
			picked = i
		else:
			team.players[picked] = b
			team.players[i] = a
			picked = -1
			_store_lineup(team)
	_build_squad(team)

func _change_club(i):
	choice.home = i
	if choice.away == i:
		choice.away = posmod(i + 1, Database.teams.size())
	choice.home_kit = 0
	picked = -1
	_build_squad(_lineup(i))

func _change_plan(i, team, key, options):
	team[key] = options[i]
	_store_lineup(team)
	_build_squad(team)

func _screen_training():
	var column = Style.column(page, 16)
	_header(column, "TRAINING & PRACTICE", "Uses your selected club and the real match engine")
	var first = null
	for drill in DRILLS:
		var b = Style.button(column, "%s\n%s" % [drill[0].to_upper(), drill[1]], _load_match.bind("practice", drill[0]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(700, 92)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if first == null:
			first = b
	first.grab_focus()

func _screen_settings():
	var column = Style.column(page, 16)
	_header(column, "SETTINGS", "Saved automatically")
	var panel = Style.panel(column)
	panel.add_child(SettingsScreen.new())

func _screen_profile():
	var column = Style.column(page, 16)
	_header(column, "PROFILE", "Your Kick Off record on this device")
	var record = Settings.data.record
	var line = Style.row(column, 16)
	for item in [["PLAYED", "played"], ["WON", "won"], ["DRAWN", "drawn"], ["LOST", "lost"], ["GOALS FOR", "for"], ["GOALS AGAINST", "against"]]:
		var panel = Style.panel(line)
		panel.custom_minimum_size = Vector2(210, 150)
		var cell = Style.column(panel)
		Style.label(cell, str(int(record.get(item[1], 0))), 56, Style.ACCENT, 900)
		Style.label(cell, item[0], 16, Style.MUTED)

func _screen_help():
	var column = Style.column(page, 14)
	_header(column, "HOW TO PLAY")
	var panel = Style.panel(column)
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 70)
	grid.add_theme_constant_override("v_separation", 7)
	panel.add_child(grid)
	for r in [["ACTION", "KEYBOARD", "GAMEPAD"], ["Move", "WASD / arrows", "Left stick"], ["Sprint", "Shift", "RB"], ["Shoot, header, volley (hold for power)", "Space", "B"], ["Finesse / chip / low shot", "hold C / Q / F while shooting", "R3 / Y / X"], ["Pass  |  standing tackle", "E  |  X", "A"], ["Through ball", "Q", "Y"], ["Lob or cross  |  slide tackle", "F  |  V", "X"], ["Skill move  |  jockey", "C", "R3"], ["Switch player", "Tab", "LB"], ["Camera", "R", "Back"], ["Pause", "Esc", "Start"]]:
		for text in r:
			Style.label(grid, text, 19, Style.ACCENT if r[0] == "ACTION" else Style.TEXT)
	for tip in TIPS:
		Style.label(column, "-  " + tip, 17, Style.MUTED)

func _screen_cup():
	var column = Style.column(page, 14)
	_header(column, "NIGHT LEAGUE CUP", "Eight clubs, straight knockout. A draw goes to penalties.")
	var cup = Settings.data.cup
	if cup.is_empty():
		var names = []
		for t in Database.teams:
			names.append(t.name)
		var panel = Style.panel(column)
		Style.selector(panel, "Your club", names, choice.home, func(i): choice.home = i, 300)
		var begin = Style.button(column, "START CUP", _new_cup, true, 26)
		begin.grab_focus()
		return
	var line = Style.row(column, 20)
	var results = Style.panel(line)
	results.custom_minimum_size = Vector2(900, 430)
	var list = Style.column(results, 6)
	Style.label(list, "Your club:  " + Database.teams[cup.club].name, 24, Style.ACCENT, 900)
	for text in cup.log:
		Style.label(list, text, 17)
	var status = Style.column(line, 14)
	status.custom_minimum_size = Vector2(420, 0)
	var next
	if not Cup.finished():
		var rival = Database.teams[Cup.opponent()]
		Style.label(status, Cup.ROUNDS[cup.round].to_upper(), 32, Style.TEXT, 900)
		status.add_child(Crest.make(rival, 150))
		Style.label(status, "v  " + rival.name, 26, Style.TEXT, 800)
		next = Style.button(status, "PLAY MATCH  >", _play_cup, true, 26)
	elif not cup.out:
		var trophy = Trophy.new()
		trophy.custom_minimum_size = Vector2(300, 300)
		status.add_child(trophy)
		Style.label(status, "CHAMPIONS!", 40, Style.ACCENT, 900)
	else:
		Style.label(status, "KNOCKED OUT", 36, Style.TEXT, 900)
	var again = Style.button(status, "NEW CUP", _clear_cup)
	if next == null:
		next = again
	next.grab_focus()

func _new_cup():
	Cup.start(choice.home)
	show_screen("cup")

func _clear_cup():
	Settings.data.cup = {}
	Settings.save_all()
	show_screen("cup")

func _play_cup():
	choice.home = Settings.data.cup.club
	choice.away = Cup.opponent()
	choice.home_kit = 0
	_load_match("match", "", true)

func _load_match(mode, drill, knockout = false):
	var home = _lineup(choice.home)
	var away = Database.team(choice.away)
	_fix_clash()
	var config = {
		"mode": mode, "knockout": knockout, "drill": "Free play" if drill == "Free play" else ("Shooting" if drill == "Finishing" else drill),
		"home": home, "away": away,
		"home_colors": _kit(home, choice.home_kit), "away_colors": _kit(away, choice.away_kit),
		"stadium": choice.stadium, "time": ["Day", "Evening", "Night"][choice.time], "weather": ["Clear", "Rain"][choice.weather],
	}
	config.away_colors.keeper = "19a974"
	show_screen("loading")
	var column = Style.column(page, 26)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var versus = Style.row(column, 60)
	versus.alignment = BoxContainer.ALIGNMENT_CENTER
	versus.add_child(Crest.make(home, 200))
	Style.label(versus, "VS", 64, Style.ACCENT, 900).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	versus.add_child(Crest.make(away, 200))
	for text in [["%s  v  %s" % [home.name, away.name] if mode == "match" else "PRACTICE  -  " + drill.to_upper(), 40], ["%s  |  %s  |  %s" % [Stadium.NAMES[choice.stadium], config.time, config.weather], 20], ["TIP:  " + TIPS[randi() % TIPS.size()], 18]]:
		Style.label(column, text[0], text[1], Style.TEXT if text[1] > 18 else Style.MUTED, 700).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(700, 16)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", Style.box(Style.ACCENT, 8))
	column.add_child(bar)
	# The match sounds are synthesised here, one per frame, so the bar is real.
	var audio = MatchAudio.new()
	var jobs = [["crowd", 4.0, true], ["roll", 1.0, true]]
	for kind in MatchAudio.SOUNDS:
		jobs.append([kind, MatchAudio.SOUNDS[kind][0], false])
	bar.max_value = jobs.size()
	await get_tree().create_timer(0.4).timeout
	for job in jobs:
		audio._stream(job[0], job[1], job[2])
		bar.value += 1
		await get_tree().process_frame
	audio.free()
	await get_tree().create_timer(0.8).timeout
	start_match.emit(config)

func _screen_loading():
	pass
