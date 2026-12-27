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
const BRASS := Color("c39a4a")
const IRON := Color("5a5148")

var _course: Course
var _radius := 5.0
var _period := 12.0
var _wheel: AnimatableBody3D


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
	var disc := Build.cylinder_mesh(_radius, THICK)
	disc.radial_segments = 64
	Build.mesh(_wheel, disc, Vector3.DOWN * THICK / 2.0, Build.material(BRASS))
	# Dark spokes, so that you can see how fast it turns.
	for i in 6:
		var turn := TAU * i / 6.0
		var spoke := Build.mesh(_wheel, Build.box_mesh(Vector3(_radius - 1.6, 0.02, 0.5)), Vector3(cos(turn), 0, sin(turn)) * (_radius + 0.4) / 2.0 + Vector3.UP * 0.012, Build.material(IRON))
		spoke.rotation.y = -turn
	Build.mesh(_wheel, Build.cylinder_mesh(0.9, 0.5, 0.5), Vector3.UP * 0.25, Build.material(IRON))
	Build.collision(_wheel, Build.cone_shape(0.9, 0.5, 0.5), Vector3.UP * 0.25)
	var teeth := roundi(_radius * TAU / 1.5)
	for i in teeth:
		var turn := TAU * i / teeth
		var tooth := Build.mesh(_wheel, Build.box_mesh(Vector3(0.7, THICK * 0.7, 0.6)), Vector3(cos(turn), 0, sin(turn)) * (_radius + 0.25) + Vector3.DOWN * THICK * 0.55, Build.material(BRASS.darkened(0.2)))
		tooth.rotation.y = -turn
	var still := StaticBody3D.new()
	add_child(still)
	for fence: Array in piece.data.get("fences", []):
		_fence(still, deg_to_rad(float(fence[0])), deg_to_rad(float(fence[1])))
	var gap := deg_to_rad(piece.number("gap", 0.0))
	if gap > 0.0:
		_fence(_wheel, gap / 2.0, TAU - gap / 2.0)
	_turn()


func _fence(on: Node3D, from: float, to: float) -> void:
	var steps := maxi(1, ceili((to - from) / deg_to_rad(8.0)))
	for i in steps:
		var a := lerpf(from, to, float(i) / steps)
		var b := lerpf(from, to, float(i + 1) / steps)
		var turn := (a + b) / 2.0
		var out := _radius - RAIL_WIDE / 2.0 if on == _wheel else _radius + RAIL_WIDE / 2.0 + 0.04
		var size := Vector3(RAIL_WIDE, RAIL, 2.0 * (out + 0.13) * sin((b - a) / 2.0) + 0.02)
		var at := Vector3(cos(turn), 0, sin(turn)) * out + Vector3.UP * RAIL / 2.0
		Build.mesh(on, Build.box_mesh(size), at, Build.material(BRASS.lightened(0.2))).rotation.y = -turn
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
