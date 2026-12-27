extends Node3D
## A cog lying flat, that carries round whatever is on it. `at` is the middle of its top.
## `radius` is the floor of it, with the teeth outside that, and `period` how many seconds a
## turn takes, negative to go the other way.
##
## `fences` are the parts of the edge with a rail that stands still: [from, to] in degrees,
## where 0 is +x and 90 is +z. With `gap` instead, the rail goes round with the cog and has
## one way out, that many degrees wide.
##
## When the clock strikes, every STRIKE seconds, all the cogs whirl round once. The small
## bells warn everyone first: see clock_works.gd.

const STRIKE := 40.0
const WARNING := 4.0
const WHIRL := 3.0
const THICK := 0.6
const RAIL := 0.5
const RAIL_WIDE := 0.25

var _course: Course
var _radius := 5.0
var _period := 12.0
var _wheel: AnimatableBody3D
var _look: GDScript


func setup(piece: Piece) -> void:
	_course = piece.course
	_radius = piece.number("radius", 5.0)
	_period = piece.number("period", 12.0)
	_wheel = AnimatableBody3D.new()
	add_child(_wheel)
	var floor_shape := CylinderShape3D.new()
	floor_shape.radius = _radius
	floor_shape.height = THICK
	Build.collision(_wheel, floor_shape, Vector3.DOWN * THICK / 2.0)
	_look = _course.gadget("clock_look.gd")
	_top()
	Build.mesh(_wheel, _look.turned([[0.0, 0.5], [0.5, 0.5], [0.56, 0.44], [0.9, 0.0]], 24), Vector3.ZERO, _look.surface("iron"))
	Build.collision(_wheel, Build.cone_shape(0.9, 0.5, 0.5), Vector3.UP * 0.25)
	# The teeth and the spokes hang below the floor of it.
	var works := Build.mesh(_wheel, _look.cog_mesh(_radius + 0.35, 0.5, 8), Vector3.DOWN * 0.42, _look.surface("brass"))
	works.rotation.x = -PI / 2.0
	var still := StaticBody3D.new()
	add_child(still)
	for fence: Array in piece.data.get("fences", []):
		_fence(still, deg_to_rad(float(fence[0])), deg_to_rad(float(fence[1])))
	var gap := deg_to_rad(piece.number("gap", 0.0))
	if gap > 0.0:
		_fence(_wheel, gap / 2.0, TAU - gap / 2.0)
	_turn()


## The floor of it, with enough corners for the lanterns to light it well.
func _top() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 64
	const RINGS := 6
	for ring in RINGS:
		for i in SIDES:
			var corners: Array[Vector2] = []
			for at: Vector2i in [Vector2i(i, ring), Vector2i(i + 1, ring), Vector2i(i, ring + 1), Vector2i(i + 1, ring + 1)]:
				corners.append(Vector2.from_angle(TAU * at.x / SIDES) * _radius * at.y / RINGS)
			for k: int in [0, 2, 1, 1, 2, 3]:
				tool.set_normal(Vector3.UP)
				tool.set_uv(corners[k])
				tool.add_vertex(Vector3(corners[k].x, 0, corners[k].y))
	Build.mesh(_wheel, tool.commit(), Vector3.ZERO, _look.cog_top(_radius))
	Build.mesh(_wheel, _look.turned([[_radius, 0.0], [_radius, -THICK], [0.0, -THICK]], 64), Vector3.ZERO, _look.surface("brass"))


func _fence(on: Node3D, from: float, to: float) -> void:
	var steps := maxi(1, ceili((to - from) / deg_to_rad(8.0)))
	for i in steps:
		var a := lerpf(from, to, float(i) / steps)
		var b := lerpf(from, to, float(i + 1) / steps)
		var turn := (a + b) / 2.0
		var out := _radius - RAIL_WIDE / 2.0 if on == _wheel else _radius + RAIL_WIDE / 2.0 + 0.04
		var size := Vector3(RAIL_WIDE, RAIL, 2.0 * (out + 0.13) * sin((b - a) / 2.0) + 0.02)
		var at := Vector3(cos(turn), 0, sin(turn)) * out + Vector3.UP * RAIL / 2.0
		Build.mesh(on, Build.box_mesh(size), at, _look.surface("brass")).rotation.y = -turn
		Build.collision(on, Build.box_shape(size), at).rotation.y = -turn


## How many turns the cogs have been given by the clock striking.
static func whirls(clock: float) -> float:
	var into := fposmod(clock, STRIKE)
	return floorf(clock / STRIKE) + smoothstep(STRIKE - WHIRL, STRIKE, into)


func _physics_process(_delta: float) -> void:
	_turn()


func _turn() -> void:
	var turns := _course.clock / absf(_period) + whirls(_course.clock)
	_wheel.rotation.y = -TAU * fposmod(turns, 1.0) * signf(_period)
