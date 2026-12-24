extends Node3D
## A wall that follows `points`, each [x, z] or [x, z, height], on the floor of whatever it
## stands on. `wide` is how thick it is and `high` how tall, and `smooth` bends it into a
## curve through the points. `foot` lifts its underside off the floor. It glows a bit.
## With `pane` it has a sheet of see-through glass on top, that high, so nothing hops over.
## With `clear` it is glass: you can't see it, and nothing can stand on it.
## With `bumper` it kicks like one. With `gate` it sinks into the floor, for good, when
## something triggers it.

var _body: StaticBody3D
var _sink := 0.0
var _down := false
var _high := 1.6


func setup(piece: Piece) -> void:
	_high = piece.number("high", 1.6)
	var foot := piece.number("foot", -0.4)
	var points: Array[Vector3] = []
	for each: Array in piece.data.get("points", []):
		points.append(Vector3(each[0], float(each[2]) if each.size() > 2 else _high, each[1]))
	if piece.data.get("smooth", false):
		points = _curve(points)
	_body = Contraptions.Bumper.new() if piece.data.get("bumper", false) else StaticBody3D.new()
	add_child(_body)
	var look := Build.material(piece.color("d0509a"), piece.number("glow", 0.35))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var wide := piece.number("wide", 0.7) / 2.0
	for i in points.size() - 1:
		var near := _corners(points, i, wide, foot)
		var far := _corners(points, i + 1, wide, foot)
		var shape := ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array(near + far)
		Build.collision(_body, shape)
		for k in 4:
			var n := (k + 1) % 4
			for corner: Vector3 in [near[k], near[n], far[n], near[k], far[n], far[k]]:
				tool.add_vertex(corner)
		if i == 0:
			for corner: Vector3 in [near[0], near[2], near[1], near[0], near[3], near[2]]:
				tool.add_vertex(corner)
		if i == points.size() - 2:
			for corner: Vector3 in [far[0], far[1], far[2], far[0], far[2], far[3]]:
				tool.add_vertex(corner)
	_pane(points, wide, piece.number("pane", 0.0), piece.color("d0509a"))
	if piece.data.get("clear", false):
		_body.collision_layer = Build.LOOSE
		return
	tool.generate_normals()
	var skin := Build.mesh(_body, tool.commit(), Vector3.ZERO, look)
	if _body is Contraptions.Bumper:
		_body.add_to_group("bumpers")
		_body.visual = skin


## Not in setup: Godot switches it back on when the piece joins the course.
func _ready() -> void:
	set_physics_process(_down)


func _pane(points: Array[Vector3], wide: float, top: float, color: Color) -> void:
	if top <= 0.0:
		return
	_high = maxf(_high, top)
	var look := Build.material(color, 0.25)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color.a = 0.16
	# Plain glass: only the wall under it kicks.
	var glass := StaticBody3D.new()
	glass.collision_layer = Build.LOOSE
	_body.add_child(glass)
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var size := Vector3(wide * 1.2, top - a.y, Vector2(b.x - a.x, b.z - a.z).length())
		var middle := Vector3((a.x + b.x) / 2.0, (a.y + top) / 2.0, (a.z + b.z) / 2.0)
		var turn := Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z))
		Build.collision(glass, Build.box_shape(size), middle).basis = turn
		Build.mesh(glass, Build.box_mesh(size), middle, look).basis = turn


func trigger() -> void:
	_down = true
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_sink = move_toward(_sink, _high + 0.1, delta * 2.0)
	_body.position.y = -_sink


## Cut square across the way it runs, and mitred at the bends.
func _corners(points: Array[Vector3], i: int, wide: float, foot: float) -> Array:
	var before := points[maxi(0, i - 1)]
	var after := points[mini(points.size() - 1, i + 1)]
	var a := Vector3(points[i].x - before.x, 0, points[i].z - before.z).normalized()
	var b := Vector3(after.x - points[i].x, 0, after.z - points[i].z).normalized()
	var way := (a + b).normalized()
	var out := Vector3(-way.z, 0, way.x) * wide / maxf(0.5, way.dot(a if a != Vector3.ZERO else b))
	var at := Vector3(points[i].x, 0, points[i].z)
	return [at - out + Vector3.UP * foot, at - out + Vector3.UP * points[i].y,
		at + out + Vector3.UP * points[i].y, at + out + Vector3.UP * foot]


func _curve(points: Array[Vector3]) -> Array[Vector3]:
	var made: Array[Vector3] = []
	for i in points.size() - 1:
		var p := points[maxi(0, i - 1)]
		var q := points[mini(points.size() - 1, i + 2)]
		for k in 6:
			made.append(points[i].cubic_interpolate(points[i + 1], p, q, k / 6.0))
	made.append(points[-1])
	return made
