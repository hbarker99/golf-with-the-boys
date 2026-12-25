extends RefCounted
## Not a gadget: the finished looks of the holes under water use this for what is round them:
## the sand, the reef, the fish and the light from above. The models are those of the glass
## tube, from tools/models/reef.py, and a few of its shaders are in reef_look.gd.
##
## Everything keeps away from the course: `room` says how many metres a place is from it.

const SKY := """
shader_type sky;
uniform vec3 haze : source_color;
uniform vec3 above : source_color;
void sky() {
	float up = EYEDIR.y;
	vec3 color = mix(haze, mix(haze, above, 0.6), smoothstep(0.02, 0.4, up));
	color = mix(color, above, smoothstep(0.35, 0.95, up));
	color = mix(color, haze * vec3(0.35, 0.6, 0.75), smoothstep(-0.02, -0.5, up));
	COLOR = color + above * 0.35 * pow(max(0.0, dot(EYEDIR, LIGHT0_DIRECTION)), 10.0) * step(0.05, up);
}
"""

## Places on a sea bed are measured from here.
var middle := Vector3.ZERO
var dice := RandomNumberGenerator.new()
## How high the sand is at (x, z).
var ground: Callable
var room: Callable

var _under: Node3D
var _paint: RefCounted
var _reef: GDScript
var _air: Environment
var _sky_was: Sky
var _sun_was := {}


func start(under: Node3D, paint: RefCounted, reef: GDScript, seed_: int) -> void:
	_under = under
	_paint = paint
	_reef = reef
	dice.seed = seed_


## Shadows only as far as they can still be seen in the water, and in two steps instead of
## four, because everything in them is drawn once more for each step. Those are coarser, so
## they need more room, or flat ground gets stripes. Gives how it was, for unshade().
static func shade(under: Node, far: float) -> Dictionary:
	var was := {}
	for sun: DirectionalLight3D in under.get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		was = {"sun": sun}
		for key: String in ["directional_shadow_mode", "directional_shadow_max_distance", "directional_shadow_split_1", "shadow_bias", "shadow_normal_bias"]:
			was[key] = sun.get(key)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = far
		sun.directional_shadow_split_1 = 0.22
		sun.shadow_bias = 0.16
		sun.shadow_normal_bias = 5.0
	return was


static func unshade(was: Dictionary) -> void:
	var sun: Variant = was.get("sun")
	if is_instance_valid(sun):
		for key: String in was:
			if key not in ["sun", "directional_shadow_max_distance"]:
				sun.set(key, was[key])


func shadows(far: float) -> void:
	_sun_was = shade(_under, far)


## The sky as you see it from below, with the waves far above. Give it back with finish().
func light(haze: Color, above: Color, waves := 1.0) -> void:
	_air = _under.get_world_3d().environment
	if _air:
		_sky_was = _air.sky
		_air.sky = Sky.new()
		_air.sky.sky_material = _paint.special(SKY, {"haze": haze, "above": above})
	if waves <= 0.0:
		return
	var dome := SphereMesh.new()
	dome.is_hemisphere = true
	dome.height = 1.0
	dome.radius = 1.0
	dome.radial_segments = 32
	dome.rings = 12
	var shown := Build.mesh(_under, dome, Vector3.ZERO, _paint.special(_reef.WAVES.replace("* 0.9;", "* %.2f;" % (0.9 * waves))))
	# After the water in underwater.gd, which would paint over it.
	shown.material_override.render_priority = -20
	shown.custom_aabb = AABB(-Vector3.ONE * 2000, Vector3.ONE * 4000)
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func finish() -> void:
	unshade(_sun_was)
	if _air:
		_air.sky = _sky_was


func shafts(count: int, wide: float, high: float) -> void:
	var places: Array[Transform3D] = []
	for i in count:
		places.append(Transform3D(Basis.IDENTITY, middle + Vector3(dice.randf_range(-wide, wide), high, dice.randf_range(-wide, wide))))
	var quad := QuadMesh.new()
	quad.size = Vector2(7.0, 46.0)
	quad.center_offset = Vector3(0, 6, 0)
	var shown: MultiMeshInstance3D = _paint.many(_under, quad, places, _paint.special(_reef.SHAFT), false)
	if shown:
		shown.custom_aabb = AABB(middle - Vector3.ONE * (wide + 60), Vector3.ONE * (wide + 60) * 2.0)


## A sheet of sand over the places in these two lists, which may lie closer together
## where the ground is steep.
func bed(xs: PackedFloat32Array, zs: PackedFloat32Array, kind := "sand") -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in xs:
		for z in zs:
			tool.set_normal(Vector3(ground.call(x - 0.4, z) - ground.call(x + 0.4, z), 0.8, ground.call(x, z - 0.4) - ground.call(x, z + 0.4)).normalized())
			tool.add_vertex(Vector3(x, ground.call(x, z), z))
	var wide := zs.size()
	for a in xs.size() - 1:
		for b in wide - 1:
			var k := a * wide + b
			for corner: int in [k, k + wide, k + 1, k + 1, k + wide, k + wide + 1]:
				tool.add_index(corner)
	var shown := Build.mesh(_under, tool.commit(), Vector3.ZERO, _paint.look(kind))
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shown


## Places from the middle outwards, `fine` metres apart at first and further and further
## apart on the way to `far`.
static func steps(from: float, fine: float, close: float, far: float) -> PackedFloat32Array:
	var found := PackedFloat32Array([0.0])
	var gap := fine
	while found[-1] < far:
		if found[-1] > close:
			gap *= 1.16
		found.append(found[-1] + gap)
	var both := PackedFloat32Array()
	for i in range(found.size() - 1, 0, -1):
		both.append(from - found[i])
	for each in found:
		both.append(from + each)
	return both


## Lumps of rock covered in coral. `most` is how big they get, and `paint` is instead of
## their own.
func heads(count: int, wide: Vector2, most := 1.15, clear := 3.0, paint: Material = null) -> void:
	var sizes := [2.7, 3.6, 4.8, 5.1, 6.9, 4.2]
	var there := []
	for i in count:
		var kind := dice.randi_range(0, 5)
		var size := dice.randf_range(0.65, 1.0) * most
		var x := middle.x + dice.randf_range(-wide.x, wide.x)
		var z := middle.z + dice.randf_range(-wide.y, wide.y)
		var needs: float = sizes[kind] * size
		if room.call(x, z) < needs + clear or there.any(func(other: Vector3) -> bool: return Vector2(other.x - x, other.z - z).length() < needs + other.y):
			continue
		there.append(Vector3(x, needs * 0.7, z))
		var place: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * size), Vector3(x, ground.call(x, z), z))]
		var near: MultiMeshInstance3D = _paint.many(_under, _paint.model("head-%d" % kind, Color.WHITE, "reef"), place, paint)
		var far: MultiMeshInstance3D = _paint.many(_under, _paint.model("head-%d-far" % kind, Color.WHITE, "reef"), place, paint, false)
		if near and far:
			near.visibility_range_end = 28.0
			far.visibility_range_begin = 28.0


## Scatters a model over the sand.
func sprinkle(file: String, count: int, wide: Vector2, clear: float, least: float, most: float, paint: Material = null) -> void:
	var places: Array[Transform3D] = []
	for i in count:
		var x := middle.x + dice.randf_range(-wide.x, wide.x)
		var z := middle.z + dice.randf_range(-wide.y, wide.y)
		if room.call(x, z) > clear:
			places.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * dice.randf_range(least, most)), Vector3(x, ground.call(x, z) - 0.05, z)))
	_paint.many(_under, _paint.model(file, Color.WHITE, "reef"), places, _paint.look("kelp", Color.WHITE, true) if file.begins_with("kelp") else paint, false)


## A school of fish that swims round and round `at`. There are five kinds.
func school(kind: int, count: int, at: Vector3, ring: Vector2, pace := 0.18, size := 1.0) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.use_colors = true
	many.mesh = _paint.model("fish-%d" % kind, Color.WHITE, "reef")
	if many.mesh == null:
		return
	many.instance_count = count
	var from := dice.randf() * TAU
	for i in count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_color(i, Color.WHITE)
		many.set_instance_custom_data(i, Color(from + dice.randfn(0.0, 0.38), dice.randf_range(0.75, 1.25), dice.randfn(0.0, 0.7), pace))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = _paint.special(_reef.FISH, {"ring": ring, "size": size})
	var reach := maxf(ring.x, ring.y) * 1.3 + 1.0
	shown.custom_aabb = AABB(Vector3(-reach, -4, -reach), Vector3(reach * 2.0, 8, reach * 2.0))
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.position = at
	_under.add_child(shown)


## A stream of bubbles going up.
func bubbles(parent: Node3D, at: Vector3, count: int, size := 0.18, life := 8.0, wide := 0.3) -> CPUParticles3D:
	var made := CPUParticles3D.new()
	made.mesh = Build.sphere_mesh(1.0, 10)
	made.material_override = _paint.special(_reef.BUBBLE)
	made.amount = count
	made.lifetime = life
	made.preprocess = life
	made.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	made.emission_sphere_radius = wide
	made.direction = Vector3.UP
	made.spread = 9.0
	made.gravity = Vector3.UP * 0.4
	made.initial_velocity_min = 0.9
	made.initial_velocity_max = 1.7
	made.scale_amount_min = size * 0.3
	made.scale_amount_max = size
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.position = at
	parent.add_child(made)
	return made


## An animal made of a body and a pair of flippers, or a body and a tail: turtle or shark.
## Move the body, and wave what comes after it.
func animal(kind: String) -> Array[Node3D]:
	var made: Array[Node3D] = [Node3D.new()]
	_under.add_child(made[0])
	_paint.put(made[0], kind, Vector3.ZERO, 0.0, Color.WHITE, "reef")
	if kind == "shark":
		made.append(_paint.put(made[0], "shark-tail", Vector3(0, 0.2, 0), 0.0, Color.WHITE, "reef"))
		return made
	for side: float in [1.0, -1.0]:
		var joint := Node3D.new()
		joint.position = Vector3(side * 0.62, 0, -0.5)
		made[0].add_child(joint)
		var flipper: MeshInstance3D = _paint.put(joint, "turtle-flipper", Vector3.ZERO, 0.0, Color.WHITE, "reef")
		if flipper:
			flipper.scale.x = side
		made.append(joint)
	return made
