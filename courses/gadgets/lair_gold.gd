extends Node3D
## A stack of the dragon's biggest coins. You can bank off it, the loose ones round it slow a
## ball down, and he can't breathe through it, so it is a safe place to stop behind.
##
## `radius` and `tall` are how big the stack is, and `loose` how far the coins
## lie around it. With `places`, a list of points [x, y, z], it slides on to the next one
## whenever the dragon rolls over.

const GOLD := Color("f2ae30")
const SLIDE := 1.6
## How wide the top is, next to the bottom. Any less and hard putts fly off it like a ramp.
const SLIM := 0.86
const THICK := 0.42

var _course: Course
var _id := ""
var _home := Vector3.ZERO
var _loose := 1.2
var _radius := 2.0
var _places: Array[Vector3] = []
var _now := 0
var _sliding := -1.0
var _body: AnimatableBody3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_id = piece.id
	_home = piece.position
	_radius = piece.number("radius", 2.0)
	_loose = piece.number("loose", 1.2)
	var tall := piece.number("tall", 3.0)
	for each: Array in piece.data.get("places", []):
		_places.append(Vector3(each[0], each[1], each[2]) - piece.position)
	_body = AnimatableBody3D.new()
	add_child(_body)
	Build.collision(_body, Build.cone_shape(_radius, tall + 0.4, _radius * SLIM), Vector3.UP * (tall / 2.0 - 0.2))
	# A round top, so that nothing comes to rest up there.
	var top := ConvexPolygonShape3D.new()
	var dome := PackedVector3Array([Vector3(0, tall + _radius * 0.55, 0)])
	for i in 12:
		dome.append(Vector3(_radius * SLIM, tall, 0).rotated(Vector3.UP, TAU * i / 12.0))
	top.points = dome
	Build.collision(_body, top)
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	var chance := RandomNumberGenerator.new()
	chance.seed = _id.hash()
	# The big coins, not quite straight on top of each other.
	var up := 0.0
	while up < tall:
		var wide := lerpf(_radius, _radius * SLIM, up / tall) * chance.randf_range(0.95, 1.02)
		var slip := Vector3(chance.randfn(0.0, 0.05), 0, chance.randfn(0.0, 0.05))
		bones.mesh(_body, _coin(wide, THICK), Transform3D(Basis(Vector3.UP, chance.randf() * TAU), slip + Vector3.UP * (up + THICK / 2.0)),
			GOLD.darkened(chance.randf_range(0.0, 0.3)), "metal")
		up += THICK
	var coins := []
	var dark := []
	for i in 26:
		var turn := chance.randf() * TAU
		var out := sqrt(chance.randf()) * _radius * SLIM * 0.8
		var high := tall + _radius * 0.45 * (1.0 - out / (_radius * SLIM))
		var tilt := Basis.from_euler(Vector3(chance.randfn(0.0, 0.5), 0, chance.randfn(0.0, 0.5)))
		(dark if i % 3 == 0 else coins).append(Transform3D(tilt, Vector3(cos(turn) * out, high, sin(turn) * out)))
	bones.ball(_body, Vector3.UP * tall, _radius * (SLIM - 0.08), GOLD.darkened(0.3), "metal", Vector3(1, 0.62, 1))
	for i in int(_radius * _loose * 16.0) + 8:
		var turn := chance.randf() * TAU
		var out := _radius + chance.randf() * _loose
		var tilt := Basis.from_euler(Vector3(chance.randfn(0.0, 0.12), 0, chance.randfn(0.0, 0.12)))
		(dark if i % 3 == 0 else coins).append(Transform3D(tilt, Vector3(cos(turn) * out, 0.05, sin(turn) * out)))
	bones.many(_body, bones.coin(0.34, 0.09), coins, Color("ffcf50"), "metal")
	bones.many(_body, bones.coin(0.34, 0.09), dark, Color("d8842a"), "metal")
	_spread()


static func _coin(wide: float, thick: float) -> CylinderMesh:
	var shape := Build.cylinder_mesh(wide, thick * 0.98)
	shape.radial_segments = 14
	shape.rings = 0
	return shape


## Where the loose coins are, which is what the ball feels.
func _spread() -> void:
	var wide := (_radius + _loose) * 1.5
	Surfaces.add_zone(_id, "sand", Transform3D(Basis(), _home + _body.position), Vector3(wide, 1.0, wide))


## The dragon has rolled over. Returns whether this moved.
func shift() -> bool:
	if _places.size() < 2:
		return false
	_now = (_now + 1) % _places.size()
	_sliding = 0.0
	return true


func _physics_process(delta: float) -> void:
	if _sliding < 0.0:
		return
	var from := _places[posmod(_now - 1, _places.size())]
	_sliding = minf(_sliding + delta / SLIDE, 1.0)
	_body.position = from.lerp(_places[_now], smoothstep(0.0, 1.0, _sliding))
	if _sliding >= 1.0:
		_sliding = -1.0
		_spread()
