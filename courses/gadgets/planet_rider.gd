extends AnimatableBody3D
## Something that goes to and fro over a planet, in the way of the ball. `on` is the planet's
## id and `through` a list of directions from its middle, `seconds` there and back, `late`
## how many seconds it is behind. With `round` it goes on from the last one to the first
## instead of turning back. `model` is `buggy`, `snowman` or `mower`, a man who never
## gets to the end of his lawn.

var _course: Course
var _on := ""
var _ways: Array[Vector3] = []
var _seconds := 10.0
var _late := 0.0
var _round := false
var _model := ""
var _lean: Node3D


func setup(piece: Piece) -> void:
	_course = piece.course
	sync_to_physics = false
	_on = str(piece.data.get("on", ""))
	_seconds = maxf(0.5, piece.number("seconds", 10.0))
	_late = piece.number("late", 0.0)
	_round = bool(piece.data.get("round", false))
	_model = str(piece.data.get("model", "buggy"))
	for way: Variant in piece.data.get("through", []):
		_ways.append(Piece.to_vector(way, Vector3.UP).normalized())
	_lean = Node3D.new()
	add_child(_lean)
	if _model == "snowman":
		_snowman()
	elif _model == "mower":
		_mower()
	else:
		_buggy()


func _ready() -> void:
	_go()


func _physics_process(_delta: float) -> void:
	_go()


func _go() -> void:
	var piece: Piece = _course.pieces.get(_on)
	if piece == null or _ways.size() < 2:
		return
	var time := _course.clock - _late
	var part := fposmod(time / _seconds, 1.0)
	if not _round:
		part = 0.5 - 0.5 * cos(TAU * part)
	var out := _place(part)
	var ahead := (_place(minf(part + 0.01, 1.0)) - _place(maxf(part - 0.01, 0.0))).slide(out)
	if ahead.length() < 0.0001:
		ahead = Planet.facing(out).x
	# The snowman always slides sideways, so that you see its face.
	var up := out.normalized()
	global_transform = Transform3D(Basis.looking_at(ahead, up), piece.global_position + up * piece.number("radius", 8.0))
	if _model == "snowman":
		_lean.rotation.x = -0.28 * sin(TAU * time / _seconds) if not _round else 0.0


## `part` goes from 0 to 1 along the whole way.
func _place(part: float) -> Vector3:
	var legs := _ways.size() if _round else _ways.size() - 1
	var along := clampf(part, 0.0, 1.0) * legs
	var leg := mini(floori(along), legs - 1)
	return _ways[leg].slerp(_ways[(leg + 1) % _ways.size()], along - leg)


func _buggy() -> void:
	var paint := Build.material(Color("e9813a"))
	var dark := Build.material(Color("343a48"))
	var pale := Build.material(Color("e9e4d6"))
	Build.collision(self, Build.box_shape(Vector3(2.0, 1.5, 3.2)), Vector3.UP * 0.75)
	Build.mesh(_lean, Build.box_mesh(Vector3(1.7, 0.6, 3.2)), Vector3.UP * 0.75, paint)
	Build.mesh(_lean, Build.box_mesh(Vector3(1.6, 0.7, 0.3)), Vector3(0, 1.35, 0.5), dark)
	Build.mesh(_lean, Build.box_mesh(Vector3(1.9, 0.14, 2.4)), Vector3(0, 2.5, 0.2), pale)
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			Build.mesh(_lean, Build.cylinder_mesh(0.05, 1.5), Vector3(side * 0.8, 1.75, 0.2 + end), pale)
			var wheel := Build.mesh(_lean, Build.cylinder_mesh(0.5, 0.35), Vector3(side * 0.95, 0.5, end * 1.1), dark)
			wheel.rotation.z = PI / 2.0


func _snowman() -> void:
	var snow := Build.material(Color("eef2f6"))
	var coal := Build.material(Color("2b2f36"))
	var body := CapsuleShape3D.new()
	body.radius = 1.0
	body.height = 3.4
	Build.collision(self, body, Vector3.UP * 1.5)
	Build.mesh(_lean, Build.sphere_mesh(1.1, 24), Vector3.UP * 0.85, snow)
	Build.mesh(_lean, Build.sphere_mesh(0.8, 24), Vector3.UP * 2.2, snow)
	Build.mesh(_lean, Build.sphere_mesh(0.58, 24), Vector3.UP * 3.2, snow)
	Build.mesh(_lean, Build.cylinder_mesh(0.62, 0.1), Vector3.UP * 3.65, coal)
	Build.mesh(_lean, Build.cylinder_mesh(0.42, 0.7), Vector3.UP * 4.0, coal)
	# A face on both sides, as you may come from either.
	for side: float in [-1.0, 1.0]:
		var nose := CylinderMesh.new()
		nose.bottom_radius = 0.13
		nose.top_radius = 0.0
		nose.height = 0.8
		var carrot := Build.mesh(_lean, nose, Vector3(side * 0.9, 3.2, 0), Build.material(Color("ef7f2e")))
		carrot.rotation.z = -side * PI / 2.0
		for eye: float in [-1.0, 1.0]:
			Build.mesh(_lean, Build.sphere_mesh(0.09, 8), Vector3(side * 0.5, 3.4, eye * 0.2), coal)
		for button in 3:
			Build.mesh(_lean, Build.sphere_mesh(0.1, 8), Vector3(side * 0.8, 1.9 + button * 0.28, 0), coal)


func _mower() -> void:
	var red := Build.material(Color("d8503f"))
	var dark := Build.material(Color("343a48"))
	var shirt := Build.material(Color("f0e2c0"))
	var skin := Build.material(Color("e8b48c"))
	var straw := Build.material(Color("e8b04a"))
	Build.collision(self, Build.box_shape(Vector3(2.2, 1.8, 3.2)), Vector3.UP * 0.9)
	Build.mesh(_lean, Build.box_mesh(Vector3(2.2, 0.35, 1.5)), Vector3(0, 0.35, 0.1), dark)
	Build.mesh(_lean, Build.box_mesh(Vector3(1.0, 0.8, 1.3)), Vector3(0, 0.95, -0.95), red)
	Build.mesh(_lean, Build.box_mesh(Vector3(1.0, 0.3, 1.5)), Vector3(0, 0.75, 0.5), red)
	Build.mesh(_lean, Build.box_mesh(Vector3(0.9, 0.8, 0.2)), Vector3(0, 1.3, 1.1), dark)
	Build.mesh(_lean, Build.cylinder_mesh(0.42, 1.0, 0.34), Vector3(0, 1.5, 0.6), shirt)
	Build.mesh(_lean, Build.sphere_mesh(0.36, 18), Vector3(0, 2.3, 0.55), skin)
	Build.mesh(_lean, Build.cylinder_mesh(0.75, 0.08), Vector3(0, 2.48, 0.55), straw)
	Build.mesh(_lean, Build.cylinder_mesh(0.38, 0.35), Vector3(0, 2.62, 0.55), straw)
	for side: float in [-1.0, 1.0]:
		for end: Vector2 in [Vector2(0.4, -1.2), Vector2(0.62, 1.0)]:
			var wheel := Build.mesh(_lean, Build.cylinder_mesh(end.x, 0.35), Vector3(side * 0.85, end.x, end.y), dark)
			wheel.rotation.z = PI / 2.0
