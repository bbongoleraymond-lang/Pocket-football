extends RefCounted

# Shared look for menus, overlays and the HUD.
const ACCENT = Color("c8ff2e")
const ACCENT_2 = Color("19e3d1")
const INK = Color("070b16")
const PANEL = Color(0.055, 0.085, 0.15, 0.9)
const TEXT = Color("eef3ff")
const MUTED = Color("8fa0c0")

static var fonts = {}
static var click_player: AudioStreamPlayer

static func font(weight = 500):
	if not fonts.has(weight):
		var f = SystemFont.new()
		f.font_names = PackedStringArray(["Montserrat", "Roboto", "Segoe UI", "Helvetica", "Arial", "sans-serif"])
		f.font_weight = weight
		fonts[weight] = f
	return fonts[weight]

static func box(color, radius = 8, border = Color.TRANSPARENT, width = 0, margin = 14.0):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(width)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.5
	s.content_margin_bottom = margin * 0.5
	return s

static func label(parent, text, size = 20, color = TEXT, weight = 500):
	var l = Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func button(parent, text, action, primary = false, size = 22):
	var b = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(56, 56)
	b.add_theme_font_override("font", font(800))
	b.add_theme_font_size_override("font_size", size)
	var base = ACCENT if primary else Color(0.1, 0.14, 0.24, 0.92)
	b.add_theme_stylebox_override("normal", box(base, 6))
	b.add_theme_stylebox_override("hover", box(base.lightened(0.14), 6, ACCENT_2, 2))
	b.add_theme_stylebox_override("pressed", box(base.darkened(0.2), 6, ACCENT_2, 2))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 6, Color.WHITE, 3))
	b.add_theme_stylebox_override("disabled", box(Color(0.1, 0.12, 0.18, 0.6), 6))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, INK if primary else TEXT)
	b.pressed.connect(func(): click())
	b.pressed.connect(action)
	b.mouse_entered.connect(func(): _pop(b, 1.03))
	b.focus_entered.connect(func(): _pop(b, 1.03))
	b.mouse_exited.connect(func(): _pop(b, 1.0))
	b.focus_exited.connect(func(): _pop(b, 1.0))
	parent.add_child(b)
	return b

static func _pop(b, amount):
	if not b.is_inside_tree():
		return
	b.pivot_offset = b.size / 2.0
	b.create_tween().tween_property(b, "scale", Vector2.ONE * amount, 0.1)

static func use_click(player):
	click_player = player

static func click():
	if is_instance_valid(click_player):
		click_player.play()

static func row(parent, separation = 12):
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	parent.add_child(h)
	return h

static func column(parent, separation = 10):
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	parent.add_child(v)
	return v

static func panel(parent, color = PANEL, margin = 18.0):
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, 10, Color(1, 1, 1, 0.08), 1, margin))
	parent.add_child(p)
	return p

# A "title  < value >" selector that works with mouse, touch and gamepad.
static func selector(parent, title, items, selected, changed, width = 200):
	var line = row(parent, 8)
	var name_label = label(line, title, 18, MUTED)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var state = {"i": selected}
	var views = []
	var move = func(step):
		state.i = posmod(state.i + step, items.size())
		views[0].text = str(items[state.i])
		changed.call(state.i)
	button(line, "<", move.bind(-1))
	var value = label(line, str(items[selected]), 19, TEXT, 800)
	value.custom_minimum_size = Vector2(width, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	value.clip_text = true
	views.append(value)
	button(line, ">", move.bind(1))
	return line

static func slider(parent, title, low, high, step, value, changed):
	var line = row(parent, 12)
	var name_label = label(line, title, 18, MUTED)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s = HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(320, 44)
	s.value_changed.connect(changed)
	line.add_child(s)
	return s
