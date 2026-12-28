extends Node3D
## Puts clay models on the planets holes that are roads: The Mine and The Wheel. It changes
## nothing that a ball can hit. Put it after everything it dresses, and before the clay look.
##
## `swap` gives plain pieces a model instead, by their ids: `[model, size]`, where the model is
## the name after "clay-" in courses/models. `add` puts one on top and keeps the piece's own look.
## `road` is the id of a gravity_road.gd piece, and `along` a list of things standing by it:
## `[model, along, across, up, yaw, size]`, or with a 1 after that, upside down under it.
## `carts` go to and fro beside it: `{"from", "to", "across", "up", "count", "speed"}`.

const GAP := 3.4
const REST := 3.0

var _course: Course
var _data := {}
var _looks: GDScript
var _road: Node3D
var _carts: Array[Node3D] = []
var _run := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_data = piece.data
	_looks = _course.gadget("clay_look.gd")


func _ready() -> void:
	for id: String in _course.pieces:
		_dress(id)
	# Moving a piece in the editor builds it again.
	_course.child_entered_tree.connect(func(node: Node) -> void:
		if node is Piece:
			_dress.call_deferred(node.id))
	var on: Piece = _course.pieces.get(str(_data.get("road", "")))
	if on:
		for each in on.get_children():
			if each.has_method("place_at"):
				_road = each
	if _road == null:
		return
	for thing: Array in _data.get("along", []):
		_stand(thing)
	if _data.has("carts"):
		_lay_rail(_data.carts)


func _dress(id: String) -> void:
	var piece: Piece = _course.pieces.get(id)
	if piece == null:
		return
	var wanted: Array = _data.get("swap", {}).get(id, [])
	if not wanted.is_empty():
		var model := _model(wanted)
		for each: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			if model:
				each.mesh = model
				each.material_override = Build.material(Color.WHITE)
				break
	wanted = _data.get("add", {}).get(id, [])
	if not wanted.is_empty() and _model(wanted):
		Build.mesh(piece, _model(wanted), Vector3.ZERO, Build.material(Color.WHITE))


## `[name, size]`. Bumpers change their own scale, so the size has to be in the mesh.
func _model(wanted: Array) -> Mesh:
	var mesh: Mesh = _looks.model(_course, str(wanted[0]))
	if mesh == null or wanted.size() < 2 or is_equal_approx(float(wanted[1]), 1.0):
		return mesh
	var tool := SurfaceTool.new()
	tool.append_from(mesh, 0, Transform3D(Basis.from_scale(Vector3.ONE * float(wanted[1])), Vector3.ZERO))
	return tool.commit()


func _stand(thing: Array) -> void:
	var mesh: Mesh = _looks.model(_course, str(thing[0]))
	if mesh == null:
		return
	var turn := Basis(Vector3.UP, deg_to_rad(float(thing[4]))).scaled(Vector3.ONE * float(thing[5]))
	if thing.size() > 6:
		turn = Basis(Vector3.BACK, PI) * turn
	var foot := Node3D.new()
	add_child(foot)
	foot.global_transform = _road.global_transform * (_road.place_at(float(thing[1]), float(thing[2])) as Transform3D) * Transform3D(turn, Vector3.UP * float(thing[3]))
	Build.mesh(foot, mesh, Vector3.ZERO, Build.material(Color.WHITE))
	if thing[0] == "lantern":
		var flame := Build.mesh(foot, Build.sphere_mesh(0.15, 12), Vector3(0, 1.13, -0.5), Build.material(Color("ffc860"), 1.6))
		flame.set_meta("clay_done", true)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- The ore carts ---------------------------------------------------------------

func _lay_rail(run: Dictionary) -> void:
	_run = run
	var steel := Build.material(Color("5a6074"))
	var from := float(run.from)
	var to := float(run.to)
	var steps := roundi(to - from)
	for side: float in [-0.5, 0.5]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		for i in steps:
			var one := _rail_at(from + i)
			var two := _rail_at(from + i + 1.0)
			var corners := [Vector2(-0.08, 0), Vector2(0.08, 0), Vector2(0.08, -0.22), Vector2(-0.08, -0.22)]
			for c in 4:
				var a := Vector3(corners[c].x + side, corners[c].y, 0)
				var b := Vector3(corners[(c + 1) % 4].x + side, corners[(c + 1) % 4].y, 0)
				for corner: Vector3 in [one * a, two * a, two * b, one * a, two * b, one * b]:
					tool.add_vertex(corner)
		tool.generate_normals()
		var rail := Build.mesh(self, tool.commit(), Vector3.ZERO, steel)
		rail.top_level = true
	var wood := Build.material(Color("a9835f"))
	var across := float(run.across)
	for i in floori((to - from) / 4.0) + 1:
		var post := Node3D.new()
		add_child(post)
		post.global_transform = _rail_at(from + 4.0 * i)
		var reach := absf(across) - 3.6
		var way := -signf(across)
		Build.mesh(post, Build.box_mesh(Vector3(1.5, 0.2, 0.34)), Vector3.DOWN * 0.32, wood)
		var strut := Build.mesh(post, Build.box_mesh(Vector3(0.24, 2.6, 0.24)), Vector3(way * reach * 0.42, -1.25, 0), wood)
		strut.rotation.z = -way * 0.62
	for i in int(run.get("count", 4)):
		var cart := Node3D.new()
		add_child(cart)
		var model: Mesh = _looks.model(_course, "cart")
		if model:
			Build.mesh(cart, model, Vector3.ZERO, Build.material(Color.WHITE))
		_carts.append(cart)
	_roll()


func _rail_at(along: float) -> Transform3D:
	return _road.global_transform * (_road.place_at(along, float(_run.across)) as Transform3D).translated_local(Vector3.UP * float(_run.up))


func _process(_delta: float) -> void:
	if not _carts.is_empty():
		_roll()


## The whole train goes to one end, has a rest, and comes back.
func _roll() -> void:
	var first := float(_run.from) + 1.6
	var last := float(_run.to) - 1.6 - GAP * (_carts.size() - 1)
	var trip := (last - first) / float(_run.get("speed", 6.0))
	var now := fposmod(_course.clock, 2.0 * (trip + REST))
	var part := clampf(now / trip, 0.0, 1.0) if now < trip + REST else 1.0 - clampf((now - trip - REST) / trip, 0.0, 1.0)
	part = lerpf(part, smoothstep(0.0, 1.0, part), 0.6)
	for i in _carts.size():
		_carts[i].global_transform = _rail_at(lerpf(first, last, part) + GAP * i)
