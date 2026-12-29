extends SubViewportContainer

# A live 3D view of a footballer, used for menu artwork and player portraits.
const Visual = preload("res://scripts/animation/player_visual.gd")

var viewport: SubViewport
var model
var running = false
var spin = 0.0

static func make(box_size, portrait):
	var c = load("res://scripts/ui/model_view.gd").new()
	c.custom_minimum_size = box_size
	c.stretch = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.viewport = SubViewport.new()
	c.viewport.own_world_3d = true
	c.viewport.transparent_bg = true
	c.viewport.msaa_3d = Viewport.MSAA_2X
	c.add_child(c.viewport)
	var camera = Camera3D.new()
	camera.position = Vector3(0, 1.6, 1.5) if portrait else Vector3(0, 0.98, 3.9)
	camera.fov = 32.0
	c.viewport.add_child(camera)
	for settings in [[Vector3(-30, 35, 0), Color(1, 0.96, 0.9), 1.3], [Vector3(-15, -130, 0), Color(0.2, 0.9, 0.85), 1.4], [Vector3(-10, 140, 0), Color(0.75, 1.0, 0.2), 0.8]]:
		var light = DirectionalLight3D.new()
		light.rotation_degrees = settings[0]
		light.light_color = settings[1]
		light.light_energy = settings[2]
		c.viewport.add_child(light)
	return c

func show_player(info, kit, run):
	running = run
	if model != null:
		model.queue_free()
	model = Visual.new()
	viewport.add_child(model)
	model.build(kit.shirt, kit.shorts, kit.trim, int(info.number), info, info.position == "GK")

func _process(delta):
	if model == null or not is_visible_in_tree():
		return
	spin += delta
	model.rotation.y = sin(spin * 0.5) * 0.7
	model.animate(delta, 2.2 if running else 0.0, "", 0.0, false)
