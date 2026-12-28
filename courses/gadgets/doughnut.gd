extends StaticBody3D
## A doughnut. `radius` is from its middle to the middle of the dough, `thick` is how fat
## the dough is, and `bite` how many degrees of it somebody has eaten, facing the piece's
## own negative z. `color` is the icing. With `jam` it has no hole for a ball to get stuck in.

const SIDES := 10
const DOUGH := Color("d79a52")
const PARTS := 26


func setup(piece: Piece) -> void:
	var radius := piece.number("radius", 2.7)
	var thick := piece.number("thick", 0.85)
	var bite := deg_to_rad(piece.number("bite", 0.0))
	var icing := piece.color("ef6fa0")
	if piece.data.get("jam", false):
		_jam(radius + thick, thick * 1.7, icing)
		return
	var lower := SurfaceTool.new()
	var upper := SurfaceTool.new()
	for tool: SurfaceTool in [lower, upper]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(i: int) -> PackedVector3Array:
		var turn := bite / 2.0 + (TAU - bite) * i / PARTS
		var out := Vector3.FORWARD.rotated(Vector3.UP, turn)
		var points := PackedVector3Array()
		for k in SIDES:
			var round := TAU * k / SIDES
			points.append(out * (radius + cos(round) * thick) + Vector3.UP * (thick * 0.8 + sin(round) * thick * 0.9))
		return points
	for i in PARTS:
		var near: PackedVector3Array = ring.call(i)
		var far: PackedVector3Array = ring.call(i + 1)
		var shape := ConvexPolygonShape3D.new()
		shape.points = near + far
		Build.collision(self, shape)
		for k in SIDES:
			var next := (k + 1) % SIDES
			var tool := upper if k < SIDES / 2 else lower
			for corner: Vector3 in [near[k], far[next], near[next], near[k], far[k], far[next]]:
				tool.add_vertex(corner)
		if bite > 0.0 and (i == 0 or i == PARTS - 1):
			var end := near if i == 0 else far
			for k in range(1, SIDES - 1):
				for corner: Vector3 in [end[0], end[k], end[k + 1]]:
					lower.add_vertex(corner)
	for each: Array in [[lower, DOUGH], [upper, icing]]:
		each[0].generate_normals()
		var look := Build.material(each[1]).duplicate() as StandardMaterial3D
		look.cull_mode = BaseMaterial3D.CULL_DISABLED
		Build.mesh(self, each[0].commit(), Vector3.ZERO, look)
	var paints := [Color("fafafa"), Color("f3c91c"), Color("2f62b5"), Color("3f8f4d")]
	for i in int(piece.number("sprinkles", 0)):
		var turn := bite / 2.0 + 0.1 + (TAU - bite - 0.2) * fposmod(i * 0.618, 1.0)
		var across := 0.7 * sin(i * 2.7) * thick
		var out := Vector3.FORWARD.rotated(Vector3.UP, turn)
		var high := thick * 0.8 + 0.9 * sqrt(thick * thick - across * across) + 0.02
		var bit := Build.mesh(self, Build.box_mesh(Vector3(0.09, 0.09, 0.36)), out * (radius + across) + Vector3.UP * high, Build.material(paints[i % 4]))
		bit.rotation.y = i * 1.9


func _jam(wide: float, high: float, icing: Color) -> void:
	var points := PackedVector3Array()
	for ring in 5:
		var lean := PI / 2.0 * ring / 4.5
		for i in 20:
			points.append(Vector3(cos(lean) * wide, high * (0.35 + 0.65 * sin(lean)), 0).rotated(Vector3.UP, TAU * i / 20.0))
	for i in 20:
		points.append(Vector3(wide * 0.86, 0, 0).rotated(Vector3.UP, TAU * i / 20.0))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	Build.collision(self, shape)
	Build.mesh(self, Build.cylinder_mesh(wide * 0.86, high * 0.35, wide), Vector3.UP * high * 0.175, Build.material(DOUGH))
	var dome := Build.mesh(self, Build.sphere_mesh(1.0, 28), Vector3.UP * high * 0.35, Build.material(icing))
	dome.scale = Vector3(wide, high * 0.65, wide)
	Build.mesh(self, Build.sphere_mesh(0.4, 10), Vector3(wide * 0.9, high * 0.45, 0), Build.material(Color("b3122e")))
