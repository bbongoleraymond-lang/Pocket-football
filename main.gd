extends Node

const MatchScript = preload("res://scripts/match_system/match.gd")
const InputSetup = preload("res://scripts/gameplay/input_setup.gd")
const TeamAI = preload("res://scripts/ai/team_ai.gd")
const Settings = preload("res://scripts/core/settings.gd")
const Database = preload("res://scripts/core/database.gd")
const Menu = preload("res://scripts/ui/menu.gd")
const Cup = preload("res://scripts/core/cup.gd")
const Style = preload("res://scripts/ui/style.gd")
const SettingsScreen = preload("res://scripts/ui/settings_screen.gd")

const STAT_NAMES = [["Possession", "possession"], ["Shots", "shots"], ["Shots on target", "on_target"], ["Passes completed", "completed"], ["Pass accuracy", "accuracy"], ["Tackles", "tackles"], ["Interceptions", "interceptions"], ["Fouls", "fouls"], ["Yellow cards", "yellows"], ["Red cards", "reds"], ["Corners", "corners"], ["Offsides", "offsides"], ["Saves", "saves"]]

var game = null
var menu
var overlay: CanvasLayer
var last_config = {}
var sub_off = -1

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.load_all()
	Database.load_all()
	InputSetup.register(Settings.data.bound_keys, Settings.data.bound_pad)
	Settings.apply(get_tree().root)
	menu = Menu.new()
	menu.start_match.connect(_start)
	add_child(menu)

func _start(config):
	last_config = config.duplicate(true)
	menu.set_active(false)
	game = MatchScript.new()
	game.config = config
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	game.pause_pressed.connect(_toggle_pause)
	game.break_reached.connect(_on_break)
	add_child(game)

func _unhandled_input(event):
	if game != null and event.is_action_pressed("pause") and game.state != "halftime" and game.state != "fulltime":
		_toggle_pause()
		get_viewport().set_input_as_handled()

func _close_overlay():
	if is_instance_valid(overlay):
		overlay.queue_free()
	overlay = null

# A dimmed full-screen layer with a titled column in the middle.
func _open_overlay(title):
	_close_overlay()
	overlay = CanvasLayer.new()
	overlay.layer = 8
	add_child(overlay)
	var shade = ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.05, 0.72)
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = Style.panel(center, Style.PANEL, 24)
	var column = Style.column(panel, 10)
	column.custom_minimum_size = Vector2(520, 0)
	Style.label(column, title, 36, Style.TEXT, 900).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return column

func _toggle_pause():
	if game == null:
		return
	if get_tree().paused:
		get_tree().paused = false
		_close_overlay()
	else:
		get_tree().paused = true
		_pause_menu()

func _pause_menu():
	var column = _open_overlay("PAUSED")
	var resume = Style.button(column, "RESUME", _toggle_pause, true)
	if not game.practice:
		Style.button(column, "SUBSTITUTIONS", _subs_menu)
		Style.button(column, "TEAM TACTICS", _tactics_menu)
		Style.button(column, "MATCH STATISTICS", _stats_menu)
	Style.button(column, "SETTINGS", _settings_menu)
	Style.button(column, "RESTART", _restart)
	Style.button(column, "QUIT TO MENU", _quit_match)
	resume.grab_focus()

func _settings_menu():
	var column = _open_overlay("SETTINGS")
	column.add_child(SettingsScreen.new())
	Style.button(column, "BACK", _pause_menu, true).grab_focus()

func _tactics_menu():
	var column = _open_overlay("TEAM TACTICS")
	var formations = TeamAI.FORMATIONS.keys()
	var tactics = TeamAI.TACTICS.keys()
	Style.selector(column, "Formation", formations, formations.find(game.squad[0].formation), func(i): game.set_formation(0, formations[i]))
	Style.selector(column, "Tactic", tactics, tactics.find(game.squad[0].tactic), func(i): game.squad[0].tactic = tactics[i])
	Style.button(column, "BACK", _pause_menu, true).grab_focus()

func _subs_menu():
	sub_off = -1
	_subs_page()

func _subs_page():
	var left = game.MAX_SUBS - game.subs_used[0] - game.sub_queue.filter(func(s): return s.team == 0).size()
	var column = _open_overlay("SUBSTITUTIONS")
	Style.label(column, "%d left. Changes happen at the next stoppage." % left, 16, Style.MUTED)
	Style.label(column, "Choose who comes ON" if sub_off >= 0 else "Choose who goes OFF", 20, Style.ACCENT, 800)
	var grid = GridContainer.new()
	grid.columns = 3
	column.add_child(grid)
	var players = game.squad[0].players
	var first = null
	var from = 11 if sub_off >= 0 else 0
	var to = players.size() if sub_off >= 0 else 11
	for i in range(from, to):
		var p = players[i]
		var energy = "" if i >= 11 else "  %d%%" % int(game.teams[0][i].stamina * 100.0)
		var b = Style.button(grid, "%d  %s  %s%s" % [int(p.number), p.name, p.position, energy], _sub_pick.bind(i), false, 16)
		b.custom_minimum_size = Vector2(300, 52)
		b.disabled = p.get("used", false) or left <= 0 or (i < 11 and game.teams[0][i].sent_off)
		# Goalkeepers are only swapped for goalkeepers.
		if sub_off >= 0 and (p.position == "GK") != (sub_off == 0):
			b.disabled = true
		if first == null and not b.disabled:
			first = b
	var back = Style.button(column, "BACK", _pause_menu, true)
	if first == null:
		back.grab_focus()
	else:
		first.grab_focus()

func _sub_pick(i):
	if sub_off < 0:
		sub_off = i
	else:
		game.queue_sub(0, sub_off, i)
		sub_off = -1
	_subs_page()

func _stats_table(column):
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 40)
	column.add_child(grid)
	var rows = [["", ""]] + STAT_NAMES
	var held = maxf(game.stats[0].possession + game.stats[1].possession, 0.001)
	for r in rows:
		var values = []
		for t in 2:
			var s = game.stats[t]
			if r[1] == "":
				values.append(game.squad[t].abbr)
			elif r[1] == "possession":
				values.append("%d%%" % roundi(s.possession / held * 100.0))
			elif r[1] == "accuracy":
				values.append("%d%%" % roundi(100.0 * s.completed / maxi(1, s.passes)))
			else:
				values.append(str(s[r[1]]))
		var color = Style.ACCENT if r[1] == "" else Style.TEXT
		for cell in [[values[0], color], [r[0], Style.MUTED], [values[1], color]]:
			var l = Style.label(grid, cell[0], 17, cell[1], 800)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.custom_minimum_size = Vector2(150, 0)

func _stats_menu():
	var column = _open_overlay("MATCH STATISTICS")
	_stats_table(column)
	Style.button(column, "BACK", _pause_menu, true).grab_focus()

func _on_break(kind):
	var title = "%s   %d - %d   %s" % [game.squad[0].abbr, game.goals[0], game.goals[1], game.squad[1].abbr]
	var column = _open_overlay(("HALF-TIME    " if kind == "halftime" else "FULL-TIME    ") + title)
	if kind == "fulltime" and game.shootout:
		Style.label(column, "Penalties  %d - %d" % [game.pens[0], game.pens[1]], 24, Style.ACCENT, 900).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_table(column)
	var first
	if kind == "halftime":
		first = Style.button(column, "START SECOND HALF", _second_half, true)
	elif game.config.get("knockout", false):
		_record_result()
		Cup.advance(game.goals[0], game.goals[1], game.pens)
		first = Style.button(column, "CONTINUE", _to_cup, true)
	else:
		_record_result()
		var line = Style.row(column)
		first = Style.button(line, "MAIN MENU", _quit_match, true)
		first.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Style.button(line, "REMATCH", _restart).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A delay stops a shot button held at the whistle from skipping the screen.
	first.disabled = true
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(first):
		first.disabled = false
		first.grab_focus()

func _second_half():
	_close_overlay()
	game.start_second_half()

func _record_result():
	var r = Settings.data.record
	var mine = game.goals[0]
	var theirs = game.goals[1]
	var result = "won" if mine > theirs else ("lost" if mine < theirs else "drawn")
	for item in [["played", 1], [result, 1], ["for", mine], ["against", theirs]]:
		r[item[0]] = int(r.get(item[0], 0)) + item[1]
	Settings.save_all()

func _leave_match():
	get_tree().paused = false
	_close_overlay()
	game.queue_free()
	game = null

func _restart():
	_leave_match()
	_start(last_config.duplicate(true))

func _to_cup():
	_leave_match()
	menu.set_active(true)
	menu.show_screen("cup")

func _quit_match():
	_leave_match()
	menu.set_active(true)
	menu.show_screen("main")
