extends Node3D

# A jointed footballer built from tapered parts. Meshes and materials are
# shared between players so that 22 of them stay cheap to draw.
static var meshes = {}
static var materials = {}

var hips = []
var knees = []
var shoulders = []
var elbows = []
var body: Node3D
var phase = 0.0
var kick_time = 0.0
var kick_length = 0.3

static func _mat(color, rough = 0.8):
	var key = str(color) + str(rough)
	if not materials.has(key):
		var m = StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		materials[key] = m
	return materials[key]

func _limb(parent, pos, top, bottom, height, mat):
	var key = "l%.3f/%.3f/%.3f" % [top, bottom, height]
	if not meshes.has(key):
		var m = CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = height
		m.radial_segments = 10
		m.rings = 1
		meshes[key] = m
	return _part(parent, pos, meshes[key], mat)

func _round(parent, pos, radius, mat, squash = Vector3.ONE):
	var key = "s%.3f" % radius
	if not meshes.has(key):
		var m = SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = 12
		m.rings = 6
		meshes[key] = m
	var part = _part(parent, pos, meshes[key], mat)
	part.scale = squash
	return part

func _box(parent, pos, size, mat):
	var key = "b" + str(size)
	if not meshes.has(key):
		var m = BoxMesh.new()
		m.size = size
		meshes[key] = m
	return _part(parent, pos, meshes[key], mat)

func _part(parent, pos, mesh, mat):
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _pivot(parent, pos):
	var n = Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

func build(shirt, shorts, trim, number, info, keeper):
	body = _pivot(self, Vector3.ZERO)
	var skins = ["f1c9a5", "dcab7d", "b97f55", "8d5a3b", "5a3825"]
	var skin = _mat(Color(skins[int(info.skin) % skins.size()]), 0.55)
	var hair = _mat(Color(["120e0b", "3b2416", "b98d4f"][int(info.hair) % 3]), 0.9)
	var kit = _mat(Color(shirt), 0.85)
	var accent = _mat(Color(trim), 0.85)
	var short_mat = _mat(Color(shorts), 0.85)
	var boot = _mat(Color(["101014", "f2f2f2", "ff5a1f", "16d6c8"][int(info.number) % 4]), 0.35)
	var dark = _mat(Color("101014"), 0.4)
	var glove = _mat(Color("f4f4f4"), 0.6)

	var chest = _limb(body, Vector3(0, 1.28, 0), 0.215, 0.155, 0.42, kit)
	chest.scale = Vector3(1.0, 1.0, 0.68)
	_round(body, Vector3(0, 1.47, 0), 0.215, kit, Vector3(1.0, 0.42, 0.68))
	var waist = _limb(body, Vector3(0, 1.03, 0), 0.157, 0.165, 0.12, kit)
	waist.scale = Vector3(1.0, 1.0, 0.72)
	var pelvis = _limb(body, Vector3(0, 0.91, 0), 0.168, 0.15, 0.16, short_mat)
	pelvis.scale = Vector3(1.0, 1.0, 0.74)
	_limb(body, Vector3(0, 1.57, 0), 0.052, 0.062, 0.1, skin)
	_limb(body, Vector3(0, 1.535, 0), 0.075, 0.08, 0.025, accent)

	_round(body, Vector3(0, 1.72, 0), 0.112, skin, Vector3(0.92, 1.12, 0.98))
	for x in [-0.038, 0.038]:
		_round(body, Vector3(x, 1.735, 0.101), 0.012, dark)
		_round(body, Vector3(x * 2.75, 1.72, 0), 0.025, skin)
	_round(body, Vector3(0, 1.705, 0.108), 0.018, skin)
	var style = int(info.hairstyle)
	if style == 0:
		_round(body, Vector3(0, 1.757, -0.018), 0.11, hair, Vector3(0.98, 0.78, 1.02))
	elif style == 1:
		_round(body, Vector3(0, 1.775, -0.022), 0.112, hair, Vector3(1.04, 0.86, 1.04))
	elif style == 2:
		_round(body, Vector3(0, 1.76, -0.022), 0.106, hair, Vector3(0.97, 0.66, 1.0))
		_round(body, Vector3(0, 1.83, 0.02), 0.06, hair, Vector3(1.3, 0.7, 1.4))

	for side in [-1.0, 1.0]:
		var hip = _pivot(body, Vector3(side * 0.1, 0.92, 0))
		_limb(hip, Vector3(0, -0.11, 0), 0.096, 0.083, 0.24, short_mat)
		_limb(hip, Vector3(0, -0.31, 0), 0.077, 0.055, 0.22, skin)
		var knee = _pivot(hip, Vector3(0, -0.43, 0))
		_round(knee, Vector3.ZERO, 0.056, skin)
		_limb(knee, Vector3(0, -0.07, 0), 0.053, 0.062, 0.1, skin)
		_limb(knee, Vector3(0, -0.24, 0), 0.065, 0.04, 0.26, short_mat)
		_limb(knee, Vector3(0, -0.11, 0), 0.066, 0.066, 0.035, accent)
		_box(knee, Vector3(0, -0.43, 0.055), Vector3(0.105, 0.08, 0.23), boot)
		_round(knee, Vector3(0, -0.43, 0.17), 0.052, boot, Vector3(1.0, 0.75, 1.2))
		hips.append(hip)
		knees.append(knee)

		var shoulder = _pivot(body, Vector3(side * 0.222, 1.43, 0))
		_round(shoulder, Vector3.ZERO, 0.062, kit)
		_limb(shoulder, Vector3(0, -0.11, 0), 0.068, 0.053, 0.22, kit)
		_limb(shoulder, Vector3(0, -0.225, 0), 0.055, 0.055, 0.025, accent)
		_limb(shoulder, Vector3(0, -0.26, 0), 0.046, 0.04, 0.07, skin)
		var elbow = _pivot(shoulder, Vector3(0, -0.29, 0))
		_limb(elbow, Vector3(0, -0.13, 0), 0.04, 0.029, 0.26, kit if keeper else skin)
		_round(elbow, Vector3(0, -0.29, 0), 0.062 if keeper else 0.038, glove if keeper else skin, Vector3(0.8, 1.15, 0.6))
		shoulders.append(shoulder)
		elbows.append(elbow)

	var label = Label3D.new()
	label.text = str(number)
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = 0.0028
	label.modulate = Color(trim)
	label.position = Vector3(0, 1.31, -0.155)
	label.rotation.y = PI
	body.add_child(label)

func kick(strength = 1.0):
	kick_length = 0.25 + strength * 0.15
	kick_time = kick_length

# state: "", "slide", "down", "dive", "celebrate", "tackle", "header", "throw"
func animate(delta, speed, state, dive_side, backwards):
	phase += delta * (2.0 + speed * 1.45) * (-1.0 if backwards else 1.0)
	var amp = clampf(speed / 7.5, 0.0, 1.0)
	var blend = minf(delta * 14.0, 1.0)
	var idle = sin(phase * 0.8) * 0.03 * (1.0 - amp)
	for i in 2:
		var swing = sin(phase + i * PI)
		var hip_angle = -swing * amp * 1.15
		var knee_angle = 0.08 + maxf(0.0, cos(phase + i * PI)) * amp * 1.8
		var arm_x = swing * amp * 0.95 + idle
		var arm_z = -0.14 if i == 0 else 0.14
		var elbow_angle = -0.25 - amp * 1.1
		if state == "celebrate":
			arm_x = -2.7
			arm_z *= 4.0
			elbow_angle = -0.2
		elif state == "dive":
			arm_x = -2.95
			elbow_angle = 0.0
		elif state == "throw":
			arm_x = -2.8
			elbow_angle = -0.9
		elif state == "header":
			arm_x = -0.9
			arm_z *= 6.0
			knee_angle = 0.9
		elif state == "tackle" and i == 1:
			hip_angle = -1.0
			knee_angle = 0.15
		elif state == "slide":
			hip_angle = -1.35 if i == 1 else -0.4
			knee_angle = 0.1 if i == 1 else 1.4
		if i == 1 and kick_time > 0.0 and state != "throw":
			# Back swing first, then the strike through the ball.
			var back = kick_time > kick_length * 0.55
			hip_angle = 0.9 if back else -1.45
			knee_angle = 1.5 if back else 0.1
			blend = minf(delta * 28.0, 1.0)
		hips[i].rotation.x = lerpf(hips[i].rotation.x, hip_angle, blend)
		knees[i].rotation.x = lerpf(knees[i].rotation.x, knee_angle, blend)
		shoulders[i].rotation.x = lerpf(shoulders[i].rotation.x, arm_x, blend)
		shoulders[i].rotation.z = lerpf(shoulders[i].rotation.z, arm_z, blend)
		elbows[i].rotation.x = lerpf(elbows[i].rotation.x, elbow_angle, blend)
	var tilt_x = amp * 0.2 * (-0.4 if backwards else 1.0)
	var tilt_z = 0.0
	var height = absf(sin(phase)) * amp * 0.05
	if state == "slide":
		tilt_x = -1.2
		height = 0.1
	elif state == "down":
		tilt_x = 1.45
		height = 0.15
	elif state == "dive":
		tilt_x = 0.0
		tilt_z = -dive_side * 1.35
		height = 0.5
	elif state == "header":
		tilt_x = 0.25
		height = 0.5
	elif state == "tackle":
		tilt_x = 0.35
	elif state == "celebrate":
		height = absf(sin(phase * 1.5)) * 0.25
	body.rotation.x = lerp_angle(body.rotation.x, tilt_x, blend)
	body.rotation.z = lerp_angle(body.rotation.z, tilt_z, blend)
	body.position.y = lerpf(body.position.y, height, blend)
	kick_time = maxf(0.0, kick_time - delta)
