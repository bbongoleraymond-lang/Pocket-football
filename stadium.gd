extends Node3D

const NAMES = ["Nile Arena (African international)", "Crown Park (modern European)", "Metro Colossus (metropolitan)", "Harbour Road (local ground)"]
# rows of seats, roof, seat colours, structure colour
const STYLES = [
	{"rows": 15, "roof": true, "seats": ["c8102e", "ffd100", "0b7a3b", "111111", "d8d8d8"], "stone": "8a5a3c"},
	{"rows": 14, "roof": true, "seats": ["1b3fa0", "d8d8d8", "222222", "1f3a7a", "8a8f99"], "stone": "3a3f4a"},
	{"rows": 22, "roof": false, "seats": ["6a1b9a", "00a3e0", "222222", "d8d8d8", "ff7a1a"], "stone": "23262e"},
	{"rows": 5, "roof": false, "seats": ["33513a", "7a1f26", "b08a3a", "222222", "d8d8d8"], "stone": "6b6b64"},
]
const SPONSORS = ["KAMPALA COLA", "NILE AIR", "SUMMIT BANK", "PEARL MOBILE", "LAKE ENERGY"]

var white: StandardMaterial3D
var crowd_material: ShaderMaterial
var scoreboards = []
var boxes = {}

func _mat(color, rough = 0.8):
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _glow(color, energy):
	var m = _mat(color)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

func _box(pos, size, mat):
	if not boxes.has(size):
		var mesh = BoxMesh.new()
		mesh.size = size
		boxes[size] = mesh
	var mi = MeshInstance3D.new()
	mi.mesh = boxes[size]
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi

func _text(text, pos, pixel, color = Color.WHITE):
	var l = Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = pixel
	l.modulate = color
	l.position = pos
	add_child(l)
	return l

func _line(x1, z1, x2, z2):
	var a = Vector3(x1, 0.012, z1)
	var b = Vector3(x2, 0.012, z2)
	var mi = _box((a + b) / 2.0, Vector3(snappedf(a.distance_to(b) + 0.12, 0.001), 0.004, 0.12), white)
	mi.rotation.y = -atan2(b.z - a.z, b.x - a.x)

func _arc(cx, cz, r, from, to):
	var n = 32
	for i in n:
		var a = lerpf(from, to, float(i) / n)
		var b = lerpf(from, to, float(i + 1) / n)
		_line(cx + cos(a) * r, cz + sin(a) * r, cx + cos(b) * r, cz + sin(b) * r)

func build(config, data):
	var style = STYLES[int(config.stadium)]
	var quality = int(data.quality)
	var match_time = config.time
	var match_weather = config.weather
	match data.get("match_lighting", ""):
		"Night Floodlights":
			match_time = "Night"
		"Golden Hour Sunset":
			match_time = "Evening"
		"Overcast Rain":
			match_time = "Evening"
			match_weather = "Rain"
	white = _mat(Color(0.9, 0.92, 0.9))
	_environment(quality, data, match_time, match_weather)
	_pitch(match_weather)
	for side in [-1.0, 1.0]:
		_goal(side)
	_stands(style, data)
	_details(style, config)
	if match_weather == "Rain" and data.effects:
		_rain(quality)

func _environment(quality, data, time_of_day, weather):
	var night = time_of_day == "Night"
	var evening = time_of_day == "Evening"
	var sky = Color(0.012, 0.018, 0.042)
	var ambient = Color(0.55, 0.6, 0.75)
	var sun = Color(0.95, 0.97, 1.0)
	var energy = 1.2
	if evening:
		sky = Color(0.35, 0.16, 0.16)
		ambient = Color(0.75, 0.55, 0.55)
		sun = Color(1.0, 0.68, 0.42)
		energy = 1.3
	elif not night:
		sky = Color(0.42, 0.62, 0.88)
		ambient = Color(0.7, 0.75, 0.85)
		sun = Color(1.0, 0.95, 0.85)
		energy = 1.5
	if weather == "Rain":
		sky = sky.lerp(Color(0.2, 0.22, 0.26), 0.7)
		energy *= 0.75
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = 0.45 if night else 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = quality >= 2 and data.effects
	env.ssr_enabled = quality >= 3 and data.effects
	env.glow_enabled = quality >= 1 and data.effects
	env.glow_intensity = 0.35
	env.fog_enabled = night or weather == "Rain"
	env.fog_light_color = sky
	env.fog_density = 0.0022 if weather == "Rain" else 0.0012
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# Night matches get floodlights from several corners, day matches one sun.
	var lights = (2 if quality == 0 else 4) if night else 1
	for i in lights:
		var light = DirectionalLight3D.new()
		var pitch_angle = -52.0 if night else (-22.0 if evening else -55.0)
		light.rotation_degrees = Vector3(pitch_angle, 45 + i * (360.0 / lights), 0)
		light.light_color = sun
		light.light_energy = energy / lights
		light.shadow_enabled = data.shadows and (i == 0 or (i == 2 and quality >= 2))
		light.directional_shadow_max_distance = 80.0 if quality < 2 else 120.0
		add_child(light)

func _pitch(weather = "Clear"):
	var shader = Shader.new()
	shader.code = """shader_type spatial;
varying vec3 w;
uniform float wet = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float stripe = step(0.5, fract(w.x / 11.0));
	vec3 c = mix(vec3(0.019, 0.092, 0.015), vec3(0.03, 0.13, 0.022), stripe);
	float patches = noise(w.xz * 0.22);
	float blades = noise(w.xz * vec2(14.0, 22.0));
	float fade = clamp(1.0 - length(fwidth(w.xz)) * 9.0, 0.0, 1.0);
	ALBEDO = c * (0.82 + 0.3 * patches) * mix(1.0, 0.7 + 0.6 * blades, fade);
	ROUGHNESS = mix(0.95, 0.28, wet);
	SPECULAR = mix(0.5, 0.9, wet);
}"""
	var grass = ShaderMaterial.new()
	grass.shader = shader
	grass.set_shader_parameter("wet", 1.0 if weather == "Rain" else 0.0)
	var plane = PlaneMesh.new()
	plane.size = Vector2(118, 80)
	var ground = MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = grass
	add_child(ground)
	for z in [-34.0, 34.0]:
		_line(-52.5, z, 52.5, z)
	for x in [-52.5, 0.0, 52.5]:
		_line(x, -34, x, 34)
	_arc(0, 0, 9.15, 0, TAU)
	_arc(0, 0, 0.15, 0, TAU)
	for s in [-1.0, 1.0]:
		for area in [[16.5, 20.16], [5.5, 9.16]]:
			var x = s * (52.5 - area[0])
			var z = area[1]
			_line(s * 52.5, -z, x, -z)
			_line(s * 52.5, z, x, z)
			_line(x, -z, x, z)
		_arc(s * 41.5, 0, 0.15, 0, TAU)
		var mid = PI if s > 0 else 0.0
		_arc(s * 41.5, 0, 9.15, mid - 0.925, mid + 0.925)
		for c in [-1.0, 1.0]:
			var start = atan2(0.0, -s)
			var end = start + wrapf(atan2(-c, 0.0) - start, -PI, PI)
			_arc(s * 52.5, c * 34.0, 1.0, start, end)

func _goal(side):
	var x = side * 52.5
	var back = x + side * 2.2
	for z in [-3.66, 3.66]:
		_box(Vector3(x, 1.22, z), Vector3(0.12, 2.44, 0.12), white)
		_box(Vector3(back, 1.22, z), Vector3(0.05, 2.44, 0.05), white)
	_box(Vector3(x, 2.44, 0), Vector3(0.12, 0.12, 7.44), white)
	var net = _mat(Color(0.95, 0.95, 0.95, 0.45))
	net.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 25:
		var z = -3.66 + i * 0.305
		_box(Vector3(back, 1.22, z), Vector3(0.012, 2.44, 0.012), net)
		_box(Vector3(x + side * 1.1, 2.44, z), Vector3(2.2, 0.012, 0.012), net)
	for i in 9:
		var y = i * 0.305
		_box(Vector3(back, y, 0), Vector3(0.012, 0.012, 7.32), net)
		for z in [-3.66, 3.66]:
			_box(Vector3(x + side * 1.1, y, z), Vector3(2.2, 0.012, 0.012), net)

# Stands on the far side and both ends; the camera side stays open.
func _stands(style, data):
	var concrete = _mat(Color(style.stone))
	var dark = concrete.duplicate()
	dark.albedo_color = Color(style.stone).darkened(0.45)
	var spots = []
	for r in int(style.rows):
		var up = 0.8 + r * 0.75
		var out = r * 1.2
		var mat = concrete if r % 7 == 6 else dark
		_box(Vector3(0, up / 2.0, -43.0 - out), Vector3(122, up, 1.2), mat)
		var x = -59.0
		while x < 59.0:
			# Gaps make stairways.
			if fposmod(x, 17.0) > 1.4:
				spots.append(Vector3(x, up + 0.3, -43.0 - out))
			x += 0.85
		for s in [-1.0, 1.0]:
			_box(Vector3(s * (62.0 + out), up / 2.0, 0), Vector3(1.2, up, 76), mat)
			var z = -36.0
			while z < 36.0:
				if fposmod(z, 17.0) > 1.4:
					spots.append(Vector3(s * (62.0 + out), up + 0.3, z))
				z += 0.85
	_crowd(spots, style, data)
	var back = -43.0 - style.rows * 1.2
	var top = 0.8 + style.rows * 0.75
	var lamp = _glow(Color(1, 0.97, 0.9), 3.0)
	if style.roof:
		_box(Vector3(0, top + 6.0, back + 6.0), Vector3(128, 0.5, 15), concrete)
		for x in range(-60, 61, 20):
			_box(Vector3(x, (top + 6.0) / 2.0, back - 1.0), Vector3(0.6, top + 6.0, 0.6), dark)
		for x in range(-55, 56, 10):
			_box(Vector3(x, top + 5.6, back + 13.3), Vector3(3.0, 0.35, 0.3), lamp)
	for x in [-66.0, 66.0]:
		for z in [back - 2.0, 40.0]:
			_box(Vector3(x, 16.0, z), Vector3(0.7, 32.0, 0.7), dark)
			_box(Vector3(x, 32.0, z), Vector3(5.0, 3.0, 0.4), lamp)
	for x in [-34.0, 34.0]:
		_box(Vector3(x, top + 3.0, back), Vector3(14, 4, 0.4), _mat(Color(0.02, 0.02, 0.03)))
		scoreboards.append(_text("0 - 0", Vector3(x, top + 3.0, back + 0.25), 0.022, Color(1.0, 0.85, 0.2)))

func _crowd(spots, style, data):
	var person = CapsuleMesh.new()
	person.radius = 0.24
	person.height = 0.8
	person.radial_segments = 6
	person.rings = 1
	var shader = Shader.new()
	shader.code = """shader_type spatial;
uniform float excitement = 0.1;
varying float head;
void vertex() {
	head = step(0.17, VERTEX.y);
	float p = float(INSTANCE_ID) * 1.7;
	VERTEX.y += max(0.0, sin(TIME * (2.0 + excitement * 7.0) + p)) * excitement * 0.45;
}
void fragment() {
	ALBEDO = mix(COLOR.rgb, vec3(0.22, 0.11, 0.06), head);
	ROUGHNESS = 0.9;
}"""
	var mat = ShaderMaterial.new()
	mat.shader = shader
	person.material = mat
	crowd_material = mat
	var stride = 1
	if not data.crowd:
		stride = 6
	elif int(data.quality) == 0:
		stride = 3
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = person
	mm.instance_count = spots.size() / stride
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i * stride]))
		mm.set_instance_color(i, Color(style.seats[randi() % style.seats.size()]).darkened(randf() * 0.3))
	var crowd = MultiMeshInstance3D.new()
	crowd.multimesh = mm
	crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crowd)

func _details(style, config):
	var boards = [_glow(Color(0.02, 0.1, 0.3), 0.6), _glow(Color(0.3, 0.02, 0.05), 0.6)]
	for i in 10:
		var bx = -45.0 + i * 10.0
		_box(Vector3(bx, 0.45, -38.5), Vector3(9.6, 0.9, 0.15), boards[i % 2])
		_text(SPONSORS[i % SPONSORS.size()], Vector3(bx, 0.45, -38.4), 0.007)
	_text(NAMES[int(config.stadium)].split(" (")[0].to_upper(), Vector3(0, 1.7, -41.8), 0.018)
	# Corner flags.
	var flag = _glow(Color(1.0, 0.75, 0.05), 0.4)
	for x in [-52.5, 52.5]:
		for z in [-34.0, 34.0]:
			_box(Vector3(x, 0.75, z), Vector3(0.04, 1.5, 0.04), white)
			_box(Vector3(x + 0.18, 1.37, z), Vector3(0.34, 0.24, 0.02), flag)
	# Dugouts and the players' tunnel.
	var frame = _mat(Color(0.08, 0.09, 0.12), 0.4)
	for x in [-14.0, 14.0]:
		_box(Vector3(x, 1.5, -37.3), Vector3(8.0, 0.1, 1.4), frame)
		_box(Vector3(x, 0.75, -37.95), Vector3(8.0, 1.5, 0.1), frame)
		for i in 6:
			_box(Vector3(x - 3.0 + i * 1.2, 0.45, -37.5), Vector3(0.7, 0.9, 0.6), boards[0 if x < 0 else 1])
	_box(Vector3(0, 1.3, -41.9), Vector3(5.0, 2.6, 0.2), _mat(Color(0.005, 0.005, 0.008)))

func _rain(quality):
	var drop = BoxMesh.new()
	drop.size = Vector3(0.015, 0.55, 0.015)
	var mat = _mat(Color(0.75, 0.82, 0.95, 0.35))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = mat
	var rain = CPUParticles3D.new()
	rain.mesh = drop
	rain.amount = 500 if quality == 0 else 1600
	rain.lifetime = 1.0
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(60, 1, 42)
	rain.direction = Vector3(0.1, -1, 0)
	rain.spread = 2.0
	rain.gravity = Vector3.ZERO
	rain.initial_velocity_min = 22.0
	rain.initial_velocity_max = 28.0
	rain.position = Vector3(0, 24, 0)
	add_child(rain)

func show_score(text):
	for board in scoreboards:
		board.text = text

func excite(amount):
	crowd_material.set_shader_parameter("excitement", amount)
