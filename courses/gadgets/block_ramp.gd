extends Node3D
## A ramp out of an old game: smooth to roll on, stepped to look at. The piece is the middle
## of its foot, and it rises along its own +x for `long` metres, curving up to `angle` degrees
## at the end. `wide` is how wide the road is, between two rails.

const STEPS := 24
const COLORS := ["ff3b4a", "ff8a2a", "ffd21f", "5dff6a", "2fd8ff", "9a5cff"]
const DEEP := 1.4
const RAIL := 0.8


func setup(piece: Piece) -> void:
	var long := piece.number("long", 12.0)
	var wide := piece.number("wide", 6.0)
	var bend := long / sin(deg_to_rad(piece.number("angle", 25.0)))
	var high := func(x: float) -> float: return bend - sqrt(bend * bend - x * x)
	var road := PackedVector2Array()
	var rail := PackedVector2Array()
	for i in STEPS + 1:
		var x := long * i / STEPS
		road.append(Vector2(x, high.call(x)))
		rail.append(Vector2(x, high.call(x) + 1.3))
	var body := StaticBody3D.new()
	body.collision_layer = Build.SOLID
	add_child(body)
	# Closed underneath, or a ball coming down hard could slip through.
	for i in STEPS:
		for part: Array in [[road, 0.0, wide], [rail, (wide + RAIL) / 2.0, RAIL], [rail, -(wide + RAIL) / 2.0, RAIL]]:
			var a: Vector2 = part[0][i]
			var b: Vector2 = part[0][i + 1]
			var points := PackedVector3Array()
			for side: float in [-0.5, 0.5]:
				var z: float = part[1] + side * part[2]
				for at: Vector2 in [a, b]:
					points.append(Vector3(at.x, at.y, z))
					points.append(Vector3(at.x, minf(at.y, 0.0) - DEEP, z))
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			Build.collision(body, shape)
	# What it looks like: a stripe a block, right under the road.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS:
		tool.set_color(Color(COLORS[(i / 2) % COLORS.size()]).darkened(0.25))
		var a := road[i]
		var b := road[i + 1]
		var w := wide / 2.0
		for at: Vector3 in [Vector3(a.x, a.y, -w), Vector3(b.x, b.y, -w), Vector3(b.x, b.y, w), Vector3(a.x, a.y, -w), Vector3(b.x, b.y, w), Vector3(a.x, a.y, w)]:
			tool.set_normal(Vector3(-(b - a).y, (b - a).x, 0).normalized())
			tool.add_vertex(at)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	Build.mesh(self, tool.commit(), Vector3.ZERO, paint)
	var blocks := int(long)
	for i in blocks:
		var top: float = high.call(long * i / blocks)
		var color := Color(COLORS[i % COLORS.size()])
		for side: float in [-1.0, 1.0]:
			var tall: float = top + 1.3 + DEEP
			Build.mesh(self, Build.box_mesh(Vector3(long / blocks - 0.06, tall, RAIL)), Vector3(long * (i + 0.5) / blocks, tall / 2.0 - DEEP, side * (wide + RAIL) / 2.0), Build.material(color, 0.35))
	for i in 3:
		var x := long * (0.25 + 0.27 * i)
		for side: float in [-1.0, 1.0]:
			var bar := Build.mesh(self, Build.box_mesh(Vector3(0.4, 0.03, 2.0)), Vector3(x, high.call(x) + 0.03, side * 0.65), Build.material(Color.WHITE, 0.7))
			bar.rotation = Vector3(0, side * 0.75, atan2(x, sqrt(bend * bend - x * x)))
