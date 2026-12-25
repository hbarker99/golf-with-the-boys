extends Area3D
## A hatch in the floor of a space station that opens and shuts. A ball that is on it while
## it is open gets blown out into space, goes round the outside, and comes back in through
## the hatch at `to`, `[x, y, z]`, rolling at `out`, `[x, y, z]` metres a second. It is open
## for `open` of every `seconds`, `late` seconds behind the clock. `round` is the middle of
## the station, which the ball goes round.

const WIDE := 1.5
const DEEP := 1.9
## Paints a shaft going down under the floor, with space at the bottom, on a flat sheet.
const SHAFT := """
shader_type spatial;
render_mode unshaded;
varying vec3 at;
varying vec3 eye;
void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
void fragment() {
	vec3 half_size = vec3(1.5, 1.7, 1.9);
	vec3 way = normalize(at - eye);
	vec3 from = vec3(at.x, 0.0, at.z);
	vec3 far = (sign(way) * half_size - from) / way;
	float side = min(far.x, far.z);
	float down = way.y < 0.0 ? -half_size.y / way.y : 1000.0;
	vec3 color;
	if (down < side) {
		vec3 hit = from + way * (down + 9.0);
		vec2 cell = floor(hit.xz * 1.6);
		vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
		float star = 1.0 - smoothstep(0.05, 0.11, distance(fract(hit.xz * 1.6), 0.2 + 0.6 * h));
		color = mix(vec3(0.09, 0.13, 0.36), vec3(1.0, 0.92, 0.7), star * step(0.45, h.x));
	} else {
		vec3 hit = from + way * side;
		float deep = -hit.y / half_size.y;
		color = vec3(0.42, 0.46, 0.56) * (1.0 - 0.6 * deep) * (far.x < far.z ? 0.8 : 1.0);
		color *= 1.0 - 0.35 * step(0.5, fract(deep * 3.0)) * step(0.06, fract(deep * 3.0));
		color = mix(color, vec3(0.95, 0.55, 0.2), step(0.9, deep));
	}
	ALBEDO = color;
}
"""

static var _shaft: ShaderMaterial

var _course: Course
var _to := Vector3.ZERO
var _out := Vector3.ZERO
var _round := Vector3.ZERO
var _open := 1.8
var _seconds := 5.0
var _late := 0.0
var _doors: Array[Node3D] = []
var _lamp: StandardMaterial3D
var _outside := {}


## Paint that the ride to this hole needs ready before it sets off.
static func looks_ahead(_from: Course) -> Array:
	if _shaft == null:
		_shaft = ShaderMaterial.new()
		_shaft.shader = Shader.new()
		_shaft.shader.code = SHAFT
	return [_shaft]


func setup(piece: Piece) -> void:
	_course = piece.course
	_to = Piece.to_vector(piece.data.get("to"), piece.global_position)
	_out = Piece.to_vector(piece.data.get("out"), Vector3.ZERO)
	_round = Piece.to_vector(piece.data.get("round"), Vector3.ZERO)
	_open = piece.number("open", _open)
	_seconds = piece.number("seconds", _seconds)
	_late = piece.number("late", 0.0)
	collision_mask = Build.LOOSE
	Build.collision(self, Build.box_shape(Vector3(WIDE * 2.0, 0.5, DEEP * 2.0)), Vector3.UP * 0.25)
	Build.mesh(self, Build.box_mesh(Vector3(WIDE * 2.0, 0.02, DEEP * 2.0)), Vector3.UP * 0.012, looks_ahead(_course)[0]).set_meta("clay_done", true)
	_lamp = Build.material(Color("63d06a"), 1.0)
	var looks := _course.gadget("clay_look.gd")
	var frame: Mesh = looks.model(_course, "hatch")
	var leaf: Mesh = looks.model(_course, "hatch-door")
	if frame:
		Build.mesh(self, frame, Vector3.ZERO, Build.material(Color.WHITE))
	for side: float in [-1.0, 1.0]:
		if frame == null:
			Build.mesh(self, Build.box_mesh(Vector3(0.22, 0.05, DEEP * 2.0 + 0.4)), Vector3(side * (WIDE + 0.1), 0.02, 0), Build.material(Color("e8b04a")))
			Build.mesh(self, Build.box_mesh(Vector3(WIDE * 2.0, 0.05, 0.22)), Vector3(0, 0.02, side * (DEEP + 0.1)), Build.material(Color("e8b04a")))
		Build.mesh(self, Build.sphere_mesh(0.2, 12), Vector3(side * (WIDE + 0.1), 0.08, DEEP + 0.1), _lamp).set_meta("clay_done", true)
		var door := Build.mesh(self, Build.box_mesh(Vector3(WIDE, 0.03, DEEP * 2.0)), Vector3.ZERO, Build.material(Color("9aa6b4")))
		if leaf:
			door.mesh = leaf
			door.material_override = Build.material(Color.WHITE)
			# The stripes go where the two halves meet.
			door.rotation.y = 0.0 if side > 0.0 else PI
		door.set_meta("side", side)
		_doors.append(door)


func _how_open() -> float:
	var part := fposmod(_course.clock - _late, _seconds)
	return smoothstep(0.0, 0.25, part) * (1.0 - smoothstep(_open - 0.25, _open, part))


func _physics_process(delta: float) -> void:
	var open := _how_open()
	for door in _doors:
		var side: float = door.get_meta("side")
		door.scale.x = maxf(0.02, 1.0 - open)
		door.position = Vector3(side * WIDE * (1.0 - door.scale.x * 0.5), 0.03, 0)
	var color := Color("63d06a") if open > 0.5 else Color("e0503f")
	_lamp.albedo_color = color
	_lamp.emission = color
	if open > 0.5:
		for body in get_overlapping_bodies():
			if body is Ball and not body.held and not _outside.has(body):
				body.hold()
				_outside[body] = {"time": 0.0, "from": body.global_position}
				_course.announce(self, &"gust", [body.global_position])
	for ball: Variant in _outside.keys():
		if is_instance_valid(ball):
			_carry(ball, delta)
		else:
			_outside.erase(ball)


func gust(at: Vector3) -> void:
	_course.whoosh.emit(at)


## Round the outside, further out in the middle of the way.
func _carry(ball: Ball, delta: float) -> void:
	var trip: Dictionary = _outside[ball]
	trip.time += delta
	var from: Vector3 = trip.from
	var part := clampf(trip.time / 2.6, 0.0, 1.0)
	var one := from - _round
	var two := _to - _round
	var middle := Vector3(lerpf(one.x, two.x, part), 0, 0)
	one.x = 0.0
	two.x = 0.0
	var way := one.normalized().slerp(two.normalized(), part)
	ball.global_position = _round + middle + way * (lerpf(one.length(), two.length(), part) + 9.0 * sin(PI * part))
	if part >= 1.0:
		_outside.erase(ball)
		ball.global_position = _to
		ball.release(_out)
		gust(_to)
