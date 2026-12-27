extends Node3D
## What stands round the castle yard: the sky, the cathedral over the wall, the trees, and
## the real buildings. `buildings` lists model files in real metres on the same map as Steep
## Hill, and a file that isn't there is left out. `trees` are {"at", "tall", "wide",
## "kind"}, `flags` are [x, y, z, height, kind], and `birds` are places jackdaws circle,
## all in the game's metres. Nothing here can be hit.

const SCALE := 1.6
## How each kind of tree colours the leaves: a plain green, a copper beech, a dark yew.
const LEAVES := {"green": "vec3(0.60, 0.58, 0.55)", "copper": "vec3(0.52, 0.17, 0.24)", "yew": "vec3(0.26, 0.34, 0.27)", "chestnut": "vec3(0.62, 0.52, 0.40)"}

## The castle's own stone is honey-coloured and clean, unlike the sooty street: how strong
## its colours are, a tint, and how deep the joints.
const HONEY := [1.0, Color(0.93, 0.89, 0.83), 0.02]

var _course: Course


func _ready() -> void:
	# After lincoln_view.gd has set up the sky, which it also puts back at the end.
	_warm.call_deferred()


## The yard has walls and a gateway all round it, so far more of it is in the shade than on
## the street. Sunlit grass and stone throw warm light back into it.
func _warm() -> void:
	var air := get_world_3d().environment if is_inside_tree() else null
	if air == null:
		return
	air.ambient_light_color = Color(1.0, 0.95, 0.88)
	air.ambient_light_sky_contribution = 0.4
	air.ambient_light_energy = 1.7


func setup(piece: Piece) -> void:
	_course = piece.course
	var view: Node3D = _course.gadget("lincoln_view.gd").new()
	view._course = _course
	add_child(view)
	var street: Node3D = _course.gadget("lincoln_street.gd").new()
	street._course = _course
	street._scale = SCALE
	add_child(street)
	street.set_physics_process(false)
	for file: String in piece.data.get("buildings", []):
		var path := _course.gadget_folder.path_join("../models/" + file).simplify_path()
		if street._add_buildings(path, {}):
			_brighten(street._scenes[path])
	_cathedral(street)
	_trees(street, piece.data.get("trees", []))
	var life: Node3D = _course.gadget("lincoln_life.gd").new()
	life._course = _course
	life._scale = SCALE
	add_child(life)
	for each: Array in piece.data.get("flags", []):
		var up := Vector3(each[0], each[1], each[2])
		Build.mesh(self, Build.cylinder_mesh(0.09, 6.0), up + Vector3.DOWN * 2.8, Build.material(Color("d9d6cc")))
		life._hoist(self, up, float(each[3]), int(each[4]))
	for each: Array in piece.data.get("birds", []):
		life._circle(Vector3(each[0], each[1], each[2]), int(each[3]))
	life.dresses = true
	life._bells = life._player("lincoln-bells.ogg", -15.0, false)
	if not _course.data.get("pieces", []).any(func(each: Dictionary) -> bool: return each.get("file") == "music.gd"):
		life._player("lincoln-street.ogg", -20.0, true)


func _brighten(parts: Array) -> void:
	for part: Array in parts:
		for i in (part[0] as Mesh).get_surface_count():
			var look := (part[0] as Mesh).surface_get_material(i) as ShaderMaterial
			if look and float(look.get_shader_parameter("bumps")) > 0.0:
				look.set_shader_parameter("strong", HONEY[0])
				look.set_shader_parameter("tint", HONEY[1])
				look.set_shader_parameter("bumps", HONEY[2])


func _cathedral(street: Node3D) -> void:
	var path := _course.gadget_folder.path_join("../models/lincoln-cathedral.glb").simplify_path()
	if not street._read(path):
		return
	for part: Array in street._scenes[path]:
		var shown := MeshInstance3D.new()
		shown.mesh = part[0]
		shown.scale = Vector3.ONE * SCALE
		shown.position = Vector3(90.9 - 3.0, 64.74 - 60.0, 150.0 - 185.3) * SCALE
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shown)


## The street's trees are small ones, so a big one is several crowns round one trunk.
func _trees(street: Node3D, trees: Array) -> void:
	if trees.is_empty() or not street._read(_course.gadget_folder.path_join("../models/lincoln-things.glb").simplify_path()):
		return
	var shapes := {}
	for path: String in street._scenes:
		if path.ends_with("lincoln-things.glb"):
			for part: Array in street._scenes[path]:
				shapes[part[2]] = part[0]
	if not shapes.has("tree-leaves"):
		return
	var picture: Variant = (street._leaves(shapes["tree-leaves"]) as ShaderMaterial).get_shader_parameter("picture")
	for n in trees.size():
		var tree: Dictionary = trees[n]
		var at := Vector3(tree.at[0], tree.at[1], tree.at[2])
		var tall := float(tree.tall)
		var wide := float(tree.wide)
		var kind := str(tree.get("kind", "green"))
		var some := RandomNumberGenerator.new()
		some.seed = n + 11
		var leaves := []
		var wood := [Transform3D(Basis(Vector3.UP, n).scaled(Vector3(wide / 4.6, tall / 8.6, wide / 4.6)), at)]
		var count := int(tree.get("crowns", 9))
		for k in count:
			# Round and round from the bottom to the top, on the shape of an egg.
			var part := (k + 0.5) / count
			var out := wide * 0.58 * sqrt(maxf(0.0, 1.0 - pow(part * 1.7 - 0.7, 2.0)))
			var size := wide * some.randf_range(0.10, 0.125)
			var tuft := Vector3(size, size * 1.6, size)
			var high := lerpf(0.30, 0.86, part) * tall - 5.4 * tuft.y
			leaves.append(Transform3D(Basis(Vector3.UP, k * 2.4 + n).scaled(tuft),
				at + Vector3(cos(k * 2.4 + n) * out, high, sin(k * 2.4 + n) * out)))
		var paint := ShaderMaterial.new()
		var models: GDScript = _course.gadget("yard_models.gd")
		paint.shader = models.look(street.LEAVES.replace("vec3(0.66, 0.6, 0.62)", LEAVES.get(kind, LEAVES.green))).shader
		paint.set_shader_parameter("picture", picture)
		var fence: GDScript = _course.gadget("yard_fence.gd")
		if kind != "yew":
			fence.many(self, shapes["tree-wood"], wood, null)
		fence.many(self, shapes["tree-leaves"], leaves, paint)
