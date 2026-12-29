extends CanvasLayer

const Style = preload("res://scripts/ui/style.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const Radar = preload("res://scripts/ui/radar.gd")

const RESTARTS = {"kickoff": "kick-off", "throwin": "throw-in", "corner": "corner", "goalkick": "goal kick", "freekick": "free kick", "penalty": "penalty"}

var score: Label
var clock: Label
var banner: Label
var banner_panel: PanelContainer
var prompt: Label
var subtitle: Label
var player_name: Label
var player_card: PanelContainer
var stamina: ProgressBar
var power: ProgressBar
var radar
var lineups: Control
var scorers: Label
var banner_time = 0.0
var caption_time = 0.0
var touch = false

# Places a control against an edge of the screen. anchor is 0..1 on each axis.
func _pin(control, anchor, offset):
	add_child(control)
	control.anchor_left = anchor.x
	control.anchor_right = anchor.x
	control.anchor_top = anchor.y
	control.anchor_bottom = anchor.y
	control.grow_horizontal = Control.GROW_DIRECTION_BOTH if anchor.x == 0.5 else (Control.GROW_DIRECTION_BEGIN if anchor.x == 1.0 else Control.GROW_DIRECTION_END)
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN if anchor.y == 1.0 else Control.GROW_DIRECTION_END
	control.offset_left = offset.x
	control.offset_right = offset.x
	control.offset_top = offset.y
	control.offset_bottom = offset.y

func _bar(parent, color):
	var b = ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.001
	b.custom_minimum_size = Vector2(230, 10)
	b.add_theme_stylebox_override("background", Style.box(Color(1, 1, 1, 0.12), 4, Color.TRANSPARENT, 0, 0))
	b.add_theme_stylebox_override("fill", Style.box(color, 4, Color.TRANSPARENT, 0, 0))
	parent.add_child(b)
	return b

func setup(game):
	# Scoreboard.
	var board = PanelContainer.new()
	board.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 8, Color.TRANSPARENT, 0, 10))
	_pin(board, Vector2(0, 0), Vector2(20, 16))
	var line = Style.row(board, 10)
	line.add_child(Crest.make(game.squad[0], 36))
	Style.label(line, game.squad[0].abbr, 24, Style.TEXT, 900)
	score = Style.label(line, "0 - 0", 30, Style.ACCENT, 900)
	Style.label(line, game.squad[1].abbr, 24, Style.TEXT, 900)
	line.add_child(Crest.make(game.squad[1], 36))
	clock = Style.label(line, "", 20, Style.MUTED, 800)

	banner_panel = PanelContainer.new()
	banner_panel.add_theme_stylebox_override("panel", Style.box(Color(0.03, 0.05, 0.1, 0.85), 6, Style.ACCENT, 2, 34))
	_pin(banner_panel, Vector2(0.5, 0), Vector2(0, 110))
	banner = Style.label(banner_panel, "", 40, Style.TEXT, 900)
	banner_panel.visible = false

	var holder = Control.new()
	prompt = Style.label(holder, "", 22, Style.ACCENT, 800)
	holder.remove_child(prompt)
	_pin(prompt, Vector2(0.5, 1), Vector2(0, -200))
	subtitle = Style.label(holder, "", 20, Style.TEXT, 500)
	holder.remove_child(subtitle)
	_pin(subtitle, Vector2(0.5, 0), Vector2(0, 74))
	holder.free()
	for l in [prompt, subtitle]:
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 7)

	radar = Radar.new()
	radar.game = game
	radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar.modulate.a = 0.92
	_pin(radar, Vector2(0.5, 1), Vector2.ZERO)
	radar.offset_left = -122.0
	radar.offset_right = 122.0
	radar.offset_top = -170.0
	radar.offset_bottom = -12.0

	player_card = PanelContainer.new()
	player_card.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 8, Color.TRANSPARENT, 0, 14))
	_pin(player_card, Vector2(0, 1), Vector2(20, -16))
	var card = Style.column(player_card, 5)
	player_name = Style.label(card, "", 22, Style.TEXT, 900)
	stamina = _bar(card, Style.ACCENT_2)
	power = _bar(card, Color(1.0, 0.65, 0.1))

	scorers = Style.label(self, "", 16, Style.TEXT, 700)
	scorers.position = Vector2(24, 80)
	scorers.add_theme_color_override("font_outline_color", Color.BLACK)
	scorers.add_theme_constant_override("outline_size", 6)

func use_touch_layout():
	# The joystick owns the bottom left corner, so the player card moves up.
	touch = true
	player_card.anchor_top = 0.0
	player_card.anchor_bottom = 0.0
	player_card.grow_vertical = Control.GROW_DIRECTION_END
	player_card.offset_top = 80.0
	player_card.offset_bottom = 80.0
	scorers.position = Vector2(24, 190)

func announce(text, seconds = 2.5):
	banner.text = text
	banner_time = seconds
	banner_panel.visible = text != "" and seconds > 0.0

func caption(text):
	subtitle.text = text
	caption_time = 3.5

func show_lineups(game):
	hide_lineups()
	lineups = Control.new()
	lineups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lineups)
	lineups.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for t in 2:
		var team = game.squad[t]
		var panel = PanelContainer.new()
		panel.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 10, Color.TRANSPARENT, 0, 16))
		lineups.add_child(panel)
		panel.anchor_left = float(t)
		panel.anchor_right = float(t)
		panel.grow_horizontal = Control.GROW_DIRECTION_END if t == 0 else Control.GROW_DIRECTION_BEGIN
		panel.offset_left = 24.0 if t == 0 else -24.0
		panel.offset_right = panel.offset_left
		panel.offset_top = 130.0
		var column = Style.column(panel, 3)
		Style.label(column, team.name.to_upper(), 24, Style.ACCENT, 900)
		Style.label(column, team.formation, 15, Style.MUTED)
		for i in 11:
			var p = team.players[i]
			Style.label(column, "%2d  %s%s" % [int(p.number), p.name, "  (C)" if i == 6 else ""], 17)
	var hint = Style.label(lineups, "Referee ready.  Tap or press PASS to kick off.", 20, Style.TEXT, 700)
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -230.0

func hide_lineups():
	if is_instance_valid(lineups):
		lineups.queue_free()

func refresh(delta, game):
	if banner_time > 0.0:
		banner_time -= delta
		if banner_time <= 0.0:
			banner_panel.visible = false
	caption_time -= delta
	subtitle.visible = caption_time > 0.0
	var minutes = game.clock / game.half_seconds * 45.0
	var base = 0 if game.half == 1 else 45
	if game.practice:
		clock.text = game.drill.to_upper()
	elif game.shootout:
		clock.text = "PENS  %d - %d" % [game.pens[0], game.pens[1]]
	else:
		var shown = "%02d:%02d" % [int(base + minf(minutes, 45.0)), int(fmod(minf(minutes, 44.999), 1.0) * 60.0)]
		if minutes > 45.0:
			shown += "  +%d" % int(ceil(minutes - 45.0))
		clock.text = shown + ("  1H" if game.half == 1 else "  2H")
	score.text = "%d - %d" % [game.goals[0], game.goals[1]]
	game.stadium.show_score("%s  %d - %d  %s" % [game.squad[0].abbr, game.goals[0], game.goals[1], game.squad[1].abbr])
	var list = ""
	for s in game.scorers:
		list += "%s  %s %d'\n" % [game.squad[s.team].abbr, s.name, s.minute]
	scorers.text = list
	var p = game.controlled
	player_name.text = "%d  %s   %s" % [int(p.info.number), p.short_name(), p.info.position]
	stamina.value = p.stamina
	power.value = game.charge
	var waiting = game.state == "setpiece" and game.restart_taker.team == 0
	prompt.visible = waiting
	if waiting:
		var how = "hold SHOOT to shoot, PASS to pass" if game.restart_kind == "penalty" or game.restart_kind == "freekick" else ("tap PASS" if touch else "press E to pass")
		if game.shootout:
			how = "hold SHOOT"
		prompt.text = "Your %s: aim, then %s" % [RESTARTS[game.restart_kind], how]
	var playing = game.state != "intro" and game.state != "halftime" and game.state != "fulltime" and game.state != "replay"
	radar.visible = playing
	player_card.visible = playing
	radar.queue_redraw()
