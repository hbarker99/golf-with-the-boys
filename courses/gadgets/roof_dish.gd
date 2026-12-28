extends Node3D
## A satellite dish that a ball rolls down into. The piece is the middle of its lowest
## point, where a small `green` with the hole goes. `radius` is how wide the dish is,
## `middle` how wide the flat part is, `near` how high the rim is on its own +z side and
## `far` how high it is on the other side.
##
## It can be sunk into a roof: `floor` is how high the roof is above the piece, and `hole`
## is half the width of the square hole in it, which is filled up to the rim.

const ROUND := 48
const RINGS := 9


func setup(piece: Piece) -> void:
	var radius := piece.number("radius", 9.0)
	var middle := piece.number("middle", 1.7)
	var near := piece.number("near", 2.2)
	var far := piece.number("far", 4.2)
	var rings: Array[PackedVector3Array] = []
	for r in RINGS + 1:
		var part := float(r) / RINGS
		var row := PackedVector3Array()
		for i in ROUND + 1:
			var turn := TAU * i / ROUND
			var rim := lerpf(near, far, 0.5 - 0.5 * cos(turn))
			var wide := lerpf(middle, radius, part)
			row.append(Vector3(sin(turn) * wide, rim * pow(part, 1.7), cos(turn) * wide))
		rings.append(row)
	var floor_ := piece.number("floor", -0.1)
	var hole := piece.number("hole", 0.0)
	# Straight down on the outside.
	var skirt := PackedVector3Array()
	for at in rings[RINGS]:
		skirt.append(Vector3(at.x, floor_, at.z))
	rings.append(skirt)
	if hole > 0.0:
		var square := PackedVector3Array()
		for at in skirt:
			var out := hole / maxf(absf(at.x), absf(at.z))
			square.append(Vector3(at.x * out, floor_, at.z * out))
		rings.append(square)
	var faces := PackedVector3Array()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings.size() - 1:
		tool.set_color(Color("1c4a34") if r > RINGS else (Color("6a78c8") if r % 3 else Color("5dff6a")))
		for i in ROUND:
			for at: Vector3 in [rings[r][i], rings[r + 1][i + 1], rings[r + 1][i], rings[r][i], rings[r][i + 1], rings[r + 1][i + 1]]:
				faces.append(at)
				tool.add_vertex(at)
	tool.generate_normals()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.emission_enabled = true
	paint.emission = Color("2a3a7a")
	paint.emission_energy_multiplier = 0.5
	Build.mesh(self, tool.commit(), Vector3.ZERO, paint)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	add_child(body)
	Build.collision(body, shape)
	# The aerial on three legs, too high to be in the way.
	for i in 3:
		var turn := TAU * (i + 0.5) / 3.0
		var foot := Vector3(sin(turn) * radius, lerpf(near, far, 0.5 - 0.5 * cos(turn)), cos(turn) * radius)
		var top := Vector3(0, 11, 0)
		var leg := Build.mesh(self, Build.cylinder_mesh(0.1, foot.distance_to(top)), (foot + top) / 2.0, Build.material(Color("d8d0f0")))
		leg.look_at_from_position((foot + top) / 2.0, top, Vector3.RIGHT)
		leg.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	Build.mesh(self, Build.sphere_mesh(0.8, 14), Vector3(0, 11, 0), Build.material(Color("ff3b4a"), 1.4))
