extends Node3D

const RADIUS = 0.11
const GRAVITY = 9.81
const DRAG = 0.011
const MAGNUS = 0.0065
const BOUNCE = 0.62
const ROLL_DECEL = 1.6
const TETHER_DISTANCE = 1.05
const TETHER_PULL = 5.5
const HALF_L = 52.5
const GOAL_HALF = 3.66
const GOAL_H = 2.44
const DEPTH = 2.2
const POST_R = 0.06

var velocity = Vector3.ZERO
var spin = Vector3.ZERO
var previous = Vector3(0, RADIUS, 0)
var roll_decel = ROLL_DECEL
var bounce_factor = BOUNCE
# Set by the last step, so the match can play sounds.
var hit_post = false
var hit_net = false
var tether_holder = null
var wet_surface = false

func set_wet_surface(enabled):
	wet_surface = enabled
	roll_decel = ROLL_DECEL * (0.42 if enabled else 1.0)
	bounce_factor = BOUNCE * (0.88 if enabled else 1.0)

func set_tether(player, enabled):
	tether_holder = player if enabled else null

func release_tether():
	tether_holder = null

func _ready():
	var mesh = MeshInstance3D.new()
	var s = SphereMesh.new()
	s.radius = RADIUS
	s.height = RADIUS * 2.0
	var shader = Shader.new()
	shader.code = """shader_type spatial;
varying vec3 p;
void vertex() { p = normalize(VERTEX); }
void fragment() {
	float d = sin(p.x * 7.0) * sin(p.y * 7.0) * sin(p.z * 7.0);
	ALBEDO = mix(vec3(0.92), vec3(0.05), step(0.25, d));
	ROUGHNESS = 0.35;
}"""
	var mat = ShaderMaterial.new()
	mat.shader = shader
	s.material = mat
	mesh.mesh = s
	add_child(mesh)
	position = previous

func place(at):
	position = Vector3(at.x, RADIUS, at.z)
	previous = position
	velocity = Vector3.ZERO
	spin = Vector3.ZERO

func kick(v, curl = 0.0):
	velocity = v
	spin = Vector3(0, curl, 0)

func step(delta):
	previous = position
	hit_post = false
	hit_net = false
	for i in 4:
		_substep(delta / 4.0)
	var flat = Vector3(velocity.x, 0, velocity.z)
	if flat.length() > 0.05:
		rotate(flat.normalized().cross(Vector3.DOWN).normalized(), flat.length() * delta / RADIUS)

func _substep(dt):
	var airborne = position.y > RADIUS + 0.02
	var accel = -velocity * velocity.length() * DRAG
	if airborne:
		accel += Vector3(0, -GRAVITY, 0) + spin.cross(velocity) * MAGNUS
	elif tether_holder != null and is_instance_valid(tether_holder):
		var foot = tether_holder.position + tether_holder.facing * 0.42
		var flat = Vector2(position.x - foot.x, position.z - foot.z)
		if flat.length() > TETHER_DISTANCE:
			var correction = flat.normalized() * (flat.length() - TETHER_DISTANCE) * TETHER_PULL
			accel += Vector3(correction.x, 0, correction.y)
	velocity += accel * dt
	var before = position
	position += velocity * dt
	spin *= 1.0 - 0.4 * dt
	if position.y <= RADIUS:
		position.y = RADIUS
		if velocity.y < -1.0:
			velocity.y = -velocity.y * bounce_factor
			velocity.x *= 0.88
			velocity.z *= 0.88
		else:
			velocity.y = 0.0
			var flat = Vector3(velocity.x, 0, velocity.z)
			flat = flat.move_toward(Vector3.ZERO, roll_decel * dt)
			velocity.x = flat.x
			velocity.z = flat.z
	for side in [-1.0, 1.0]:
		var gx = side * HALF_L
		for z in [-GOAL_HALF, GOAL_HALF]:
			_hit_bar(Vector3(gx, 0, z), Vector3(gx, GOAL_H, z))
		_hit_bar(Vector3(gx, GOAL_H, -GOAL_HALF), Vector3(gx, GOAL_H, GOAL_HALF))
		_hit_net(side, before)

func _hit_bar(a, b):
	var p = Geometry3D.get_closest_point_to_segment(position, a, b)
	var d = position - p
	var reach = RADIUS + POST_R
	if d.length() < reach and d.length() > 0.001:
		var n = d.normalized()
		position = p + n * reach
		if velocity.dot(n) < 0.0:
			velocity = velocity.bounce(n) * 0.7
			hit_post = true

func _inside_goal(p, side):
	var depth = p.x * side - HALF_L
	return depth > 0.0 and depth < DEPTH and absf(p.z) < GOAL_HALF and p.y < GOAL_H

# The net catches a ball from inside and blocks it from outside.
func _hit_net(side, before):
	var was = _inside_goal(before, side)
	var now = _inside_goal(position, side)
	if was == now:
		return
	var entered_front = now and before.x * side <= HALF_L
	var left_front = was and position.x * side <= HALF_L
	if entered_front or left_front:
		return
	position = before
	hit_net = velocity.length() > 3.0
	velocity *= -0.12

func predict(seconds):
	return position + Vector3(velocity.x, 0, velocity.z) * seconds
