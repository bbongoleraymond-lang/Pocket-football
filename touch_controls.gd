extends Control

const Settings = preload("res://scripts/core/settings.gd")
const Style = preload("res://scripts/ui/style.gd")

signal pause_pressed

const STICK_RADIUS = 120.0
# attacking label, defending label, actions, offset from the bottom-right corner, radius
const BUTTONS = [
	["SHOOT", "SHOOT", ["shoot"], Vector2(-150, -160), 90.0],
	["PASS", "TACKLE", ["pass", "tackle"], Vector2(-350, -110), 80.0],
	["LOB\nCROSS", "SLIDE", ["lob", "slide"], Vector2(-320, -300), 70.0],
	["THROUGH", "THROUGH", ["through"], Vector2(-130, -370), 70.0],
	["SPRINT", "SPRINT", ["sprint"], Vector2(-530, -105), 68.0],
	["SKILL", "JOCKEY", ["skill"], Vector2(-490, -260), 55.0],
	["SWITCH", "SWITCH", ["switch"], Vector2(-110, -530), 55.0],
]

var fingers = {}  # finger index -> button number, or -1 for the joystick
var stick_origin = Vector2.ZERO
var stick = Vector2.ZERO
var defending = false
var attacking = false
var charge = 0.0

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(_delta):
	var game = get_parent().radar.game
	var show = game.state != "halftime" and game.state != "fulltime"
	if not show and visible:
		release_all()
	visible = show
	defending = game.holder != null and game.holder.team == 1
	attacking = game.holder != null and game.holder.team == 0
	charge = game.charge
	queue_redraw()

func _scale():
	return Settings.data.touch_scale

func _center(i):
	var at = size + BUTTONS[i][3] * _scale()
	if Settings.data.left_handed:
		at.x = size.x - at.x
	return at

func _stick_home():
	var x = 220.0 if not Settings.data.left_handed else size.x - 220.0
	return Vector2(x, size.y - 220.0)

func _pause_center():
	return Vector2(size.x - 70, 70)

func _input(event):
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag and fingers.get(event.index) == -1:
		_move_stick(event.position)

func _press(finger, at):
	if at.distance_to(_pause_center()) < 60.0:
		release_all()
		pause_pressed.emit()
		return
	for i in BUTTONS.size():
		if at.distance_to(_center(i)) < BUTTONS[i][4] * _scale() * 1.1:
			fingers[finger] = i
			for action in BUTTONS[i][2]:
				Input.action_press(action)
			Settings.vibrate(12)
			return
	# The joystick appears wherever the movement thumb lands.
	var side = at.x < size.x * 0.45
	if Settings.data.left_handed:
		side = at.x > size.x * 0.55
	if side and at.y > size.y * 0.25 and not fingers.values().has(-1):
		fingers[finger] = -1
		stick_origin = at
		_move_stick(at)

func _move_stick(at):
	stick = ((at - stick_origin) / (STICK_RADIUS * Settings.data.stick_size)).limit_length(1.0)
	_axis("left", -stick.x)
	_axis("right", stick.x)
	_axis("up", -stick.y)
	_axis("down", stick.y)

func _axis(action, amount):
	if amount > 0.15:
		Input.action_press(action, amount)
	else:
		Input.action_release(action)

func _release(finger):
	if not fingers.has(finger):
		return
	var i = fingers[finger]
	fingers.erase(finger)
	if i == -1:
		_move_stick(stick_origin)
	else:
		for action in BUTTONS[i][2]:
			Input.action_release(action)

func release_all():
	for finger in fingers.keys():
		_release(finger)
	queue_redraw()

func _notification(what):
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		release_all()

func _text(center, text, font_size, color):
	var font = Style.font(800)
	var lines = text.split("\n")
	for n in lines.size():
		var y = center.y + (n - (lines.size() - 1) / 2.0) * font_size * 1.1 + font_size * 0.35
		draw_string(font, Vector2(center.x - 100, y), lines[n], HORIZONTAL_ALIGNMENT_CENTER, 200, font_size, color)

func _draw():
	var alpha = Settings.data.touch_opacity
	var base = stick_origin if fingers.values().has(-1) else _stick_home()
	var radius = STICK_RADIUS * Settings.data.stick_size
	draw_circle(base, radius, Color(0, 0, 0, 0.3 * alpha))
	draw_arc(base, radius, 0, TAU, 48, Color(1, 1, 1, 0.5 * alpha), 3.0, true)
	draw_circle(base + stick * radius, 55.0, Color(1, 1, 1, 0.55 * alpha))
	for i in BUTTONS.size():
		var held = fingers.values().has(i)
		var r = BUTTONS[i][4] * _scale() * (0.93 if held else 1.0)
		# Switching player is not possible while your side has the ball.
		var disabled = i == 6 and attacking
		var dim = alpha * (0.35 if disabled else 1.0)
		var fill = Color(0.78, 1.0, 0.18, 0.75 * dim) if held else Color(0.03, 0.06, 0.12, 0.55 * dim)
		draw_circle(_center(i), r, fill)
		draw_arc(_center(i), r, 0, TAU, 48, Color(1, 1, 1, 0.55 * dim), 3.0, true)
		if i == 4:
			draw_arc(_center(i), r + 11.0, 0, TAU, 48, Color(0.78, 1.0, 0.18, 0.65 * dim), 4.0, true)
		if i == 0 and charge > 0.0:
			draw_arc(_center(i), r + 8.0, -PI / 2.0, -PI / 2.0 + TAU * charge, 48, Color(1.0, 0.65, 0.1), 10.0, true)
		var ink = Color(0.03, 0.05, 0.1, dim) if held else Color(1, 1, 1, dim)
		_text(_center(i), BUTTONS[i][1 if defending else 0], int(23 * _scale()), ink)
	draw_circle(_pause_center(), 45.0, Color(0, 0, 0, 0.35))
	_text(_pause_center(), "II", 34, Color.WHITE)
