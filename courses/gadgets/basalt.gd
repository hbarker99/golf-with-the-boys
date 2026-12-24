extends RefCounted
## Six-sided columns of rock, for the walls of the volcano and of the dragon's lair.
## Not a gadget itself. Others get at it with piece.course.gadget("basalt.gd").new()
## Call `column` for each of them, and `finish` once at the end.

var dice := RandomNumberGenerator.new()
var _stacks := {}


## Those that share a `lot` are drawn as one mesh, because the game can only let you see
## through whole meshes, and the camera often ends up among them.
func column(lot: Variant, from: Vector3, to: Vector3, thick: float) -> void:
	if not _stacks.has(lot):
		_stacks[lot] = SurfaceTool.new()
		_stacks[lot].begin(Mesh.PRIMITIVE_TRIANGLES)
	var tool: SurfaceTool = _stacks[lot]
	var y := (to - from).normalized()
	var x := y.cross(Vector3(0.13, 0.2, 1)).normalized()
	var z := x.cross(y)
	var tall := from.distance_to(to)
	var own := dice.randf()
	var ring: Array[Vector3] = []
	for k in 7:
		ring.append((x * cos(k * TAU / 6.0) + z * sin(k * TAU / 6.0)) * thick)
	for k in 6:
		tool.set_normal((ring[k] + ring[k + 1]).normalized())
		tool.set_color(Color(own, 0, 0))
		for corner: Array in [[k, 0], [k + 1, 0], [k, 1], [k, 1], [k + 1, 0], [k + 1, 1]]:
			tool.set_uv(Vector2(corner[0] * thick, corner[1] * tall))
			tool.add_vertex((to if corner[1] else from) + ring[corner[0]])
		tool.set_normal(y)
		tool.set_color(Color(own, 1, 0))
		for corner: Vector3 in [Vector3.ZERO, ring[k], ring[k + 1]]:
			tool.set_uv(Vector2(corner.x, corner.z))
			tool.add_vertex(to + corner)


func finish(parent: Node, bones: RefCounted, color: Color) -> void:
	for lot: Variant in _stacks:
		bones.mesh(parent, _stacks[lot].commit(), Transform3D(), color, "basalt")
	_stacks.clear()
