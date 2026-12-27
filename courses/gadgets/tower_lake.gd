extends Node3D
## The flooded dungeon of the finished Cobb Hall. The water is only ankle-deep: a ball in it
## slows down but never gets lost. The dry stone stands `deep` above the bed, low enough for
## a ball to roll straight on and off. `dry` is a list of paths, [x, z, x, z], and `slabs` of
## stepping stones, [x, z, wide, long, turn]. The piece's own place is the bed of the lake.
##
## Little boats with candles in them float about. A ball that comes close pushes them away,
## and a fast one puts the candle out for the rest of the hole.
##
## models/lincoln-dungeon.glb draws the stone, from these same numbers, so make it again after
## changing them: see hole-ideas/lincoln-castle/dungeon/look/ in the project folder.
## tower_look.gd draws the water's reflections. The vault is solid here, just as it's drawn.

## How much of its speed a ball loses to the water in a second.
const DRAG := 0.4
const ROOM := 22.0
const SPRING := 6.5
const CROWN := 14.15
const CEILING := 14.5
const BOATS := 16
const PUSHED := 0.75
const BLOWN := 9.0
const RINGS := 10

const WATER := """
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
uniform vec4 rings[10];
varying vec3 place;
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
float smoothly(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(some(p), some(p + vec2(1, 0)), f.x), mix(some(p + vec2(0, 1)), some(p + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - place);
	vec2 at = place.xz;
	float wave = smoothly(at * 0.9 + TIME * vec2(0.13, 0.09)) + 0.5 * smoothly(at * 2.3 - TIME * vec2(0.17, 0.21)) - 0.75;
	float ripple = 0.0;
	for (int i = 0; i < 10; i++) {
		float age = rings[i].z;
		float far = distance(at, rings[i].xy) - age * 2.4;
		ripple += rings[i].w * exp(-far * far * 26.0) * max(0.0, 1.0 - age / 1.7);
	}
	float across = 1.0 - clamp(to_eye.y, 0.0, 1.0);
	float mirror = 0.16 + 0.70 * pow(across, 2.2) + 0.10 * wave;
	ALBEDO = vec3(0.012, 0.022, 0.026) + vec3(0.42, 0.36, 0.26) * clamp(ripple, 0.0, 1.0) * 0.55;
	ALPHA = clamp(1.0 - mirror + ripple * 0.25, 0.08, 1.0);
}
"""

var _course: Course
var _deep := 0.05
var _dry: Array = []
var _slabs: Array = []
var _look: GDScript
var _water: ShaderMaterial
var _boats: Array[Dictionary] = []
var _rings: Array[Vector4] = []
var _next := 0
## When each ball last made a ring, and which are in the water.
var _rung := {}
var _wet := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_look = _course.gadget("tower_look.gd")
	_deep = piece.number("deep", 0.05)
	_dry = piece.data.get("dry", [])
	_slabs = piece.data.get("slabs", [])
	for i in RINGS:
		_rings.append(Vector4(0, 0, 99, 0))
	var body := StaticBody3D.new()
	add_child(body)
	for path: Array in _dry:
		_stone(body, Vector2(path[0] + path[2], path[1] + path[3]) / 2.0, Vector2(path[2] - path[0], path[3] - path[1]), 0.0)
	for slab: Array in _slabs:
		_stone(body, Vector2(slab[0], slab[1]), Vector2(slab[2], slab[3]), deg_to_rad(slab[4]))
	_vault(body)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(ROOM, ROOM) * 2.0
	_water = _look.paint(WATER)
	_water.render_priority = -1
	Build.mesh(self, sheet, Vector3.UP * _deep * 0.6, _water)
	_launch()


func _stone(body: StaticBody3D, at: Vector2, size: Vector2, turn: float) -> void:
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			points.append(Vector3(x * size.x, -0.3, z * size.y))
			points.append(Vector3(x * size.x, _deep - 0.04, z * size.y))
			points.append(Vector3(x * (size.x - 0.08), _deep, z * (size.y - 0.08)))
	shape.points = points
	Build.collision(body, shape, Vector3(at.x, 0, at.y)).rotation.y = turn


static func _arch(part: float) -> float:
	const OUT := 0.45
	const R := 1.45
	return sqrt(maxf(0.0, R * R - pow(absf(part) + OUT, 2.0))) / sqrt(R * R - OUT * OUT)


## How high the vault is over a place.
static func roof(x: float, z: float) -> float:
	return SPRING + (CROWN - SPRING) * maxf(_arch(x / ROOM), _arch(z / ROOM))


func _vault(body: StaticBody3D) -> void:
	var parts := 22
	var step := ROOM * 2.0 / parts
	for i in parts:
		for k in parts:
			var points := PackedVector3Array()
			var nearest := INF
			for a in 2:
				for b in 2:
					var x := -ROOM + (i + a) * step
					var z := -ROOM + (k + b) * step
					nearest = minf(nearest, Vector2(x, z).length())
					points.append(Vector3(x, minf(roof(x, z), CEILING - 0.1), z))
					points.append(Vector3(x, CEILING + 0.4, z))
			# The way in has to stay open.
			if nearest < 4.2:
				continue
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			Build.collision(body, shape)


func dry_at(x: float, z: float, more := 0.0) -> bool:
	for path: Array in _dry:
		if x > path[0] - more and x < path[2] + more and z > path[1] - more and z < path[3] + more:
			return true
	for slab: Array in _slabs:
		var by := (Vector2(x, z) - Vector2(slab[0], slab[1])).rotated(deg_to_rad(slab[4])).abs()
		if by.x < slab[2] / 2.0 + more and by.y < slab[3] / 2.0 + more:
			return true
	# The green, the heap and the walls between the cells.
	return x > 6.0 - more and z < -6.0 + more or Vector2(x, z).length() < 5.4 + more \
		or minf(absf(x), absf(z)) < 1.1 + more and maxf(absf(x), absf(z)) > 8.4 - more


func _launch() -> void:
	var some := RandomNumberGenerator.new()
	some.seed = 12
	var tries := 0
	while _boats.size() < BOATS and tries < 2000:
		tries += 1
		var at := Vector2(some.randf_range(-16, 16), some.randf_range(-16, 16))
		if dry_at(at.x, at.y, 0.5) or _boats.any(func(other: Dictionary) -> bool: return other.home.distance_to(at) < 2.6):
			continue
		var node := Node3D.new()
		add_child(node)
		Build.mesh(node, Build.cylinder_mesh(0.2, 0.07, 0.27), Vector3.UP * 0.035, Build.material(Color("6b4a2c")))
		var tall := some.randf_range(0.16, 0.34)
		Build.mesh(node, Build.cylinder_mesh(0.085, tall), Vector3.UP * (0.07 + tall / 2.0), Build.material(Color("e8cf9c"), 0.35))
		var flame: MeshInstance3D = _look.flame(node, Vector3.UP * (0.07 + tall), 0.62)
		var below: MeshInstance3D = _look.flame(node, Vector3.DOWN * (0.07 + tall), 0.62, true)
		_boats.append({"node": node, "home": at, "at": at, "going": Vector2.ZERO, "phase": some.randf() * TAU, "lit": true, "flames": [flame, below]})


func _physics_process(delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var at := to_local(ball.global_position)
		var pace := Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
		if at.y < 1.4 and absf(at.x) < ROOM and absf(at.z) < ROOM:
			_near(ball, at, pace, delta)
		var wet := at.y < Ball.RADIUS + _deep - 0.02 and at.y > -0.2 and absf(at.x) < ROOM and absf(at.z) < ROOM
		if wet:
			ball.apply_central_force(-Vector3(ball.linear_velocity.x, 0, ball.linear_velocity.z) * DRAG * ball.mass)
			var since: float = _course.clock - _rung.get(ball, -9.0)
			if not _wet.has(ball) and since > 0.3:
				_ring(at, 1.0)
				_rung[ball] = _course.clock
			elif pace > 0.8 and since > 0.16 or since < 0.0:
				_ring(at, clampf(pace / 14.0, 0.25, 0.9))
				_rung[ball] = _course.clock
			_wet[ball] = true
		else:
			_wet.erase(ball)
	for boat in _boats:
		boat.going = boat.going.lerp((boat.home - boat.at) * 0.12, minf(1.0, delta * 0.9))
		var to: Vector2 = boat.at + boat.going * delta
		if dry_at(to.x, to.y, 0.27):
			boat.going = -boat.going * 0.4
		else:
			boat.at = to


## What a ball does to the boats.
func _near(_ball: Ball, at: Vector3, pace: float, delta: float) -> void:
	for boat in _boats:
		var away: Vector2 = boat.at - Vector2(at.x, at.z)
		if away.length() > PUSHED:
			continue
		boat.going += away.normalized() * (3.0 + pace * 5.0) * delta
		boat.going = boat.going.limit_length(3.0)
		if boat.lit and pace > BLOWN and at.y < 0.9:
			boat.lit = false
			_course.announce(self, &"blow_out", [_boats.find(boat)])


func blow_out(which: int) -> void:
	_boats[which].lit = false
	for flame: MeshInstance3D in _boats[which].flames:
		flame.visible = false


func _ring(at: Vector3, strong: float) -> void:
	_rings[_next] = Vector4(at.x + global_position.x, at.z + global_position.z, 0.0, strong)
	_next = (_next + 1) % RINGS


func _process(delta: float) -> void:
	for i in RINGS:
		_rings[i].z += delta
	_water.set_shader_parameter("rings", _rings)
	for boat in _boats:
		var t: float = _course.clock * 0.8 + boat.phase
		boat.node.position = Vector3(boat.at.x + 0.06 * sin(t * 0.7), _deep * 0.6 + 0.012 * sin(t * 1.9), boat.at.y + 0.06 * cos(t * 0.6))
		boat.node.rotation = Vector3(0.05 * sin(t * 1.3), t * 0.1, 0.05 * cos(t * 1.1))
