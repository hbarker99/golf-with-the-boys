extends Node3D
## A wall that follows `points`, each [x, z] or [x, z, height], on the floor of whatever it
## stands on. `wide` is how thick it is and `high` how tall, and `smooth` bends it into a
## curve through the points. `foot` lifts its underside off the floor. It glows a bit.
## With `pane` it has a sheet of see-through glass on top, that high, so nothing hops over.
## With `ramp` it has a slope up its far side (the -z one), that many metres long, so that a
## ball coming down the table rolls over it. `taper` is how far from its first and last point
## the slope takes to reach full height, so that it doesn't end in a step.
## With `clear` it is glass: you can't see it, and nothing can stand on it.
## With `bumper` it kicks like one. With `gate` it sinks into the floor, for good, when
## something triggers it.

## A wall that kicks. It only jumps up: it is too long to swell like a round bumper does.
class Kicker extends Contraptions.Bumper:
	func bump() -> void:
		var tween := create_tween()
		visual.scale = Vector3(1.0, 1.25, 1.0)
		tween.tween_property(visual, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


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
	_body = Kicker.new() if piece.data.get("bumper", false) else StaticBody3D.new()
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
	_ramp(points, piece.number("ramp", 0.0), piece.data.get("taper", [0.0, 0.0]), look)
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
	glass.add_to_group("steel_goes_through")
	_body.add_child(glass)
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var size := Vector3(wide * 1.2, top - a.y, Vector2(b.x - a.x, b.z - a.z).length())
		var middle := Vector3((a.x + b.x) / 2.0, (a.y + top) / 2.0, (a.z + b.z) / 2.0)
		var turn := Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z))
		Build.collision(glass, Build.box_shape(size), middle).basis = turn
		Build.mesh(glass, Build.box_mesh(size), middle, look).basis = turn


func _ramp(points: Array[Vector3], long: float, taper: Array, look: Material) -> void:
	if long <= 0.0:
		return
	var a := points[0]
	var b := points[-1]
	var length := Vector2(b.x - a.x, b.z - a.z).length()
	# Straight back even from a slanting wall, so there's no gap where it meets the side.
	var back := Vector3.FORWARD * long
	# Its own body, so that it doesn't kick like the wall might.
	var slope := StaticBody3D.new()
	_body.add_child(slope)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var cuts: Array[float] = [0.0]
	if taper[0] > 0.0:
		cuts.append(taper[0] / length)
	if taper[1] > 0.0:
		cuts.append(1.0 - taper[1] / length)
	cuts.append(1.0)
	var tops: Array[Vector3] = []
	var feet: Array[Vector3] = []
	for cut in cuts:
		var top := a.lerp(b, cut)
		if (cut == 0.0 and taper[0] > 0.0) or (cut == 1.0 and taper[1] > 0.0):
			top.y = 0.0
		tops.append(top)
		feet.append(Vector3(top.x, -0.02, top.z) + back)
	for i in cuts.size() - 1:
		var under := Vector3.DOWN * 0.4
		var shape := ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array([tops[i], tops[i + 1], feet[i], feet[i + 1],
			Vector3(tops[i].x, 0, tops[i].z) + under, Vector3(tops[i + 1].x, 0, tops[i + 1].z) + under, feet[i] + under, feet[i + 1] + under])
		Build.collision(slope, shape)
		for corners: Array in [[tops[i], feet[i], feet[i + 1]], [tops[i], feet[i + 1], tops[i + 1]]]:
			if (corners[1] - corners[0]).cross(corners[2] - corners[0]).y > 0.0:
				corners.reverse()
			for corner: Vector3 in corners:
				tool.add_vertex(corner)
	for i: int in [0, cuts.size() - 1]:
		var low := Vector3(tops[i].x, 0, tops[i].z)
		for corner: Vector3 in [tops[i], feet[i], low, low, feet[i], tops[i]]:
			tool.add_vertex(corner)
	tool.generate_normals()
	Build.mesh(slope, tool.commit(), Vector3.ZERO, look)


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
