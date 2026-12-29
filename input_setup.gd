extends RefCounted

# action: [keys, joypad buttons]
const MAP = {
	"left": [[KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT]],
	"right": [[KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT]],
	"up": [[KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP]],
	"down": [[KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN]],
	"sprint": [[KEY_SHIFT], [JOY_BUTTON_RIGHT_SHOULDER]],
	"shoot": [[KEY_SPACE], [JOY_BUTTON_B]],
	"pass": [[KEY_E], [JOY_BUTTON_A]],
	"through": [[KEY_Q], [JOY_BUTTON_Y]],
	"lob": [[KEY_F], [JOY_BUTTON_X]],
	"skill": [[KEY_C], [JOY_BUTTON_RIGHT_STICK]],
	"tackle": [[KEY_X], [JOY_BUTTON_A]],
	"slide": [[KEY_V], [JOY_BUTTON_X]],
	"switch": [[KEY_TAB], [JOY_BUTTON_LEFT_SHOULDER]],
	"camera": [[KEY_R], [JOY_BUTTON_BACK]],
	"pause": [[KEY_ESCAPE], [JOY_BUTTON_START]],
}
const STICK = {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0]}

# The first key and first pad button of these can be changed in Settings.
const REMAPPABLE = ["sprint", "shoot", "pass", "through", "lob", "skill", "switch", "camera"]
# Actions that share a button with the one being remapped follow it.
const FOLLOW = {"pass": "tackle", "lob": "slide"}

static func register(keys = {}, pad = {}):
	_menu_button("ui_accept", JOY_BUTTON_A)
	_menu_button("ui_cancel", JOY_BUTTON_B)
	for action in MAP:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.25)
		for key in MAP[action][0]:
			var e = InputEventKey.new()
			e.physical_keycode = key
			InputMap.action_add_event(action, e)
		for button in MAP[action][1]:
			var j = InputEventJoypadButton.new()
			j.button_index = button
			InputMap.action_add_event(action, j)
	for action in STICK:
		var m = InputEventJoypadMotion.new()
		m.axis = STICK[action][0]
		m.axis_value = STICK[action][1]
		if not InputMap.action_get_events(action).any(func(e): return e is InputEventJoypadMotion):
			InputMap.action_add_event(action, m)
	for action in REMAPPABLE:
		if keys.has(action) or pad.has(action):
			rebind(action, keys.get(action, -1), pad.get(action, -1))

static func rebind(action, key, button):
	for event in InputMap.action_get_events(action):
		if (event is InputEventKey and key >= 0) or (event is InputEventJoypadButton and button >= 0):
			InputMap.action_erase_event(action, event)
	if key >= 0:
		var e = InputEventKey.new()
		e.physical_keycode = key
		InputMap.action_add_event(action, e)
	if button >= 0:
		var j = InputEventJoypadButton.new()
		j.button_index = button
		InputMap.action_add_event(action, j)
	if FOLLOW.has(action):
		rebind(FOLLOW[action], -1, button)

static func binding(action):
	var key = "-"
	var button = "-"
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and key == "-":
			key = OS.get_keycode_string(event.physical_keycode)
		elif event is InputEventJoypadButton and button == "-":
			button = "Pad %d" % event.button_index
	return [key, button]

static func _menu_button(action, button):
	var j = InputEventJoypadButton.new()
	j.button_index = button
	if not InputMap.action_has_event(action, j):
		InputMap.action_add_event(action, j)
