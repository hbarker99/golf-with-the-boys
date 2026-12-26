extends Node3D
## Things that stand about in the castle yard. `bales` are stacks of straw, [x, z, turn],
## and solid. `people` are [model, x, z, turn] from lincoln-joust.glb: the archers and
## their targets, which a ball never gets to. `signs` are boards on two posts, [text, x, z,
## turn], read from both sides and too high up to hit. `gates` are shut wooden ones, [x, z,
## width, height, turn].

const STACK := Vector3(4.6, 1.6, 1.6)


func setup(piece: Piece) -> void:
	var course := piece.course
	var models: GDScript = course.gadget("yard_models.gd")
	var ground: GDScript = course.gadget("yard_ground.gd")
	var fence: GDScript = course.gadget("yard_fence.gd")
	var file := str(piece.data.get("lawn", ""))
	var straw := []
	for each: Array in piece.data.get("bales", []):
		var turn := Basis(Vector3.UP, deg_to_rad(float(each[2])))
		var at := Vector3(each[0], ground.height(course, file, each[0], each[1]), each[1])
		var body := StaticBody3D.new()
		body.transform = Transform3D(turn, at)
		add_child(body)
		Build.collision(body, Build.box_shape(STACK + Vector3.UP), Vector3.UP * (STACK.y - 1.0) / 2.0)
		for k in 4:
			var nudge := 0.03 * sin(k * 4.0 + at.x)
			straw.append(Transform3D(turn.rotated(Vector3.UP, nudge), at + turn * Vector3(1.16 if k % 2 else -1.16, 0.38 + 0.8 * (k / 2), nudge)))
	fence.many(self, Build.box_mesh(Vector3(2.26, 0.82, 1.58)), straw, models.look(models.STRAW))
	var parts: Dictionary = models.meshes(course, "lincoln-joust.glb")
	for each: Array in piece.data.get("people", []):
		var shown: Node3D = models.add(self, parts, str(each[0]), Vector3(each[1], ground.height(course, file, each[1], each[2]), each[2]))
		shown.rotation.y = deg_to_rad(float(each[3]))
		shown.scale = Vector3.ONE * models.SCALE
	for each: Array in piece.data.get("signs", []):
		_sign(str(each[0]), Vector3(each[1], ground.height(course, file, each[1], each[2]), each[2]), float(each[3]), models)
	for each: Array in piece.data.get("gates", []):
		var gate := Node3D.new()
		gate.position = Vector3(each[0], ground.height(course, file, each[0], each[1]), each[1])
		gate.rotation.y = deg_to_rad(float(each[4]))
		add_child(gate)
		var size := Vector3(each[2], each[3], 0.4)
		Build.mesh(gate, Build.box_mesh(size), Vector3(0, size.y / 2.0 - 0.2, 0), models.planks(size, Color("5b4128"), 0.45))
		for up: float in [0.18, 0.5, 0.82]:
			Build.mesh(gate, Build.box_mesh(Vector3(size.x, 0.22, 0.5)), Vector3(0, size.y * up, 0), Build.material(Color("1d1c1e")))


func _sign(text: String, at: Vector3, turn: float, models: GDScript) -> void:
	var whole := Node3D.new()
	whole.position = at
	whole.rotation.y = deg_to_rad(turn)
	add_child(whole)
	var wide := 0.42 * text.length() + 1.2
	for side: float in [-1.0, 1.0]:
		Build.mesh(whole, Build.cylinder_mesh(0.11, 5.6), Vector3(side * wide / 2.0, 2.8, 0), Build.material(Color("4a3a28")))
		var made := Build.label(whole, Vector3(0, 4.6, side * 0.1), text, 72)
		made.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		made.double_sided = false
		made.outline_size = 0
		made.modulate = Color("f3ead2")
		made.shaded = true
		made.rotation.y = 0.0 if side > 0.0 else PI
	Build.mesh(whole, Build.box_mesh(Vector3(wide, 1.3, 0.12)), Vector3(0, 4.6, 0), models.planks(Vector3(wide, 1.3, 0.12), Color("7a2224"), 9.0))
	Build.mesh(whole, Build.box_mesh(Vector3(wide + 0.2, 0.14, 0.2)), Vector3(0, 5.3, 0), Build.material(Color("c99a2e")))
	Build.mesh(whole, Build.box_mesh(Vector3(wide + 0.2, 0.14, 0.2)), Vector3(0, 3.9, 0), Build.material(Color("c99a2e")))
