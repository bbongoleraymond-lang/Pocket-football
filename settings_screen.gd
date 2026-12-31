extends VBoxContainer

const Style = preload("res://scripts/ui/style.gd")
const Settings = preload("res://scripts/core/settings.gd")
const InputSetup = preload("res://scripts/gameplay/input_setup.gd")
const TeamAI = preload("res://scripts/ai/team_ai.gd")
const Cam = preload("res://scripts/camera/match_camera.gd")

const PAGES = ["Gameplay", "Graphics", "Audio", "Controls"]

var page = "Gameplay"
var content: VBoxContainer
var waiting_for = ""
var waiting_button: Button

func _ready():
	add_theme_constant_override("separation", 14)
	var tabs = Style.row(self)
	for name_of_page in PAGES:
		Style.button(tabs, name_of_page.to_upper(), _show.bind(name_of_page)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(860, 500)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	content = Style.column(scroll)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_show(page)

func _store_value(key, value):
	Settings.data[key] = value
	Settings.save_all()
	Settings.apply(get_tree().root)

func _choice(title, key, values, names):
	var at = maxi(0, values.find(Settings.data[key]))
	Style.selector(content, title, names, at, func(i): _store_value(key, values[i]), 260)

func _toggle(title, key):
	_choice(title, key, [false, true], ["Off", "On"])

func _slide(title, key, low, high):
	Style.slider(content, title, low, high, 0.05, Settings.data[key], func(v): _store_value(key, v))

func _show(which):
	page = which
	waiting_for = ""
	for child in content.get_children():
		child.queue_free()
	if page == "Gameplay":
		var levels = TeamAI.DIFFICULTY.keys()
		_choice("Difficulty", "difficulty", levels, levels)
		_choice("Half length (real minutes)", "half_minutes", [2, 4, 6, 10], ["2", "4", "6", "10"])
		_choice("Game speed (next match)", "game_speed", [0.9, 1.0, 1.1], ["Slow", "Normal", "Fast"])
		_choice("Passing assistance", "assist", [true, false], ["Assisted", "Manual"])
		_choice("Camera (R in a match)", "camera", range(Cam.MODES.size()), Cam.MODES)
		_slide("Camera zoom (further right is further away)", "zoom", 0.7, 1.35)
		_slide("Camera height", "height", 0.7, 1.4)
	elif page == "Graphics":
		_choice("Quality preset (next match)", "quality", [0, 1, 2, 3], ["Low", "Medium", "High", "Ultra"])
		_choice("Match lighting", "match_lighting", ["Night Floodlights", "Golden Hour Sunset", "Overcast Rain"], ["Night Floodlights", "Golden Hour Sunset", "Overcast Rain"])
		_toggle("Dynamic match lighting", "dynamic_lighting")
		_toggle("Shadows (next match)", "shadows")
		_toggle("Anti-aliasing", "msaa")
		_slide("Render scale", "render_scale", 0.5, 1.0)
		_toggle("Full crowd (next match)", "crowd")
		_toggle("Effects, replays and rain", "effects")
		if not OS.has_feature("mobile"):
			_toggle("Fullscreen", "fullscreen")
	elif page == "Audio":
		_slide("Master", "vol_master", 0.0, 1.0)
		_slide("Music", "vol_music", 0.0, 1.0)
		_slide("Crowd", "vol_crowd", 0.0, 1.0)
		_slide("Commentary voice", "vol_voice", 0.0, 1.0)
		_slide("Effects", "vol_sfx", 0.0, 1.0)
	else:
		_slide("Touch button size", "touch_scale", 0.7, 1.3)
		_slide("Touch button opacity", "touch_opacity", 0.3, 1.0)
		_slide("Joystick travel (less is more sensitive)", "stick_size", 0.6, 1.5)
		_toggle("Left-handed touch layout", "left_handed")
		_toggle("Vibration", "vibration")
		Style.label(content, "Press a row, then a key or gamepad button to remap it.", 16, Style.MUTED)
		for action in InputSetup.REMAPPABLE:
			var line = Style.row(content)
			var title = Style.label(line, action.capitalize(), 18, Style.MUTED)
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var bound = InputSetup.binding(action)
			var b = Style.button(line, "%s   |   %s" % [bound[0], bound[1]], func(): pass, false, 18)
			b.custom_minimum_size = Vector2(320, 48)
			b.pressed.connect(_listen.bind(action, b))

func _listen(action, b):
	waiting_for = action
	waiting_button = b
	b.text = "Press a key or button..."
	b.release_focus()

func _input(event):
	if waiting_for == "" or not event.is_pressed() or event.is_echo():
		return
	var key = -1
	var button = -1
	if event is InputEventKey:
		key = event.physical_keycode
	elif event is InputEventJoypadButton:
		button = event.button_index
	else:
		return
	get_viewport().set_input_as_handled()
	if key != KEY_ESCAPE:
		InputSetup.rebind(waiting_for, key, button)
		if key >= 0:
			Settings.data.bound_keys[waiting_for] = key
		else:
			Settings.data.bound_pad[waiting_for] = button
		Settings.save_all()
	var bound = InputSetup.binding(waiting_for)
	waiting_button.text = "%s   |   %s" % [bound[0], bound[1]]
	waiting_button.grab_focus()
	waiting_for = ""
