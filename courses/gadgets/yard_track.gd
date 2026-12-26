extends Node3D
## The dirt the knights ride on: a bumpy strip lying on the lawn over `over`, [x, z, width,
## depth]. `high` is how far the bumps go up. A gentle putt rolls over them and a hard one
## takes off. The shape itself is `dirt` in yard_ground.gd, so the horses can use it too.

const FINE := 0.5


func setup(piece: Piece) -> void:
	var course := piece.course
	var ground: GDScript = course.gadget("yard_ground.gd")
	var file := str(piece.data.get("lawn", ""))
	var over: Array = piece.data.over
	var track := {"over": Rect2(over[0], over[1], over[2], over[3]), "high": piece.number("high", 0.35)}
	course.set_meta(&"yard_track", track)
	var across := ceili(float(over[2]) / FINE)
	var down := ceili(float(over[3]) / FINE)
	var dry := piece.color("8a6442")
	var damp := dry.darkened(0.38)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in down + 1:
		for i in across + 1:
			var x := float(over[0]) + float(over[2]) * i / across
			var z := float(over[1]) + float(over[3]) * j / down
			var up: float = ground.dirt(track, x, z)
			tool.set_color(damp.lerp(dry, clampf(up / float(track.high), 0.0, 1.0)).srgb_to_linear())
			tool.add_vertex(Vector3(x, ground.lawn_height(course, file, x, z) + up, z))
	for j in down:
		for i in across:
			var a := j * (across + 1) + i
			for c: int in [a, a + 1, a + across + 1, a + 1, a + across + 2, a + across + 1]:
				tool.add_index(c)
	tool.generate_normals()
	var made := tool.commit()
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.roughness = 1.0
	Build.mesh(self, made, Vector3.ZERO, look)
	var body := StaticBody3D.new()
	add_child(body)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(made.get_faces())
	Build.collision(body, shape)
