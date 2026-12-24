extends RefCounted
## Things the castle dungeon's gadgets are put together from: bones, bars and chains.
## Not a gadget itself. Others get at it with piece.course.gadget("bones.gd").new()
## All of it is only to look at.

const BONE := Color("eadfc6")
const BLACK := Color("140d1c")
const IRON := Color("5a566c")
const RUST := Color("9a5a3c")
const WOOD := Color("8f6a48")
const FIRE := Color("ffb040")


## `kind` is the texture it gets from ps1_look.gd.
func mesh(parent: Node, shape: Mesh, place: Transform3D, color: Color, kind := "plain") -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = shape
	made.transform = place
	made.material_override = Build.material(color, 1.0 if kind == "glow" else 0.0)
	made.set_meta("ps1", kind)
	parent.add_child(made)
	return made


func box(parent: Node, at: Vector3, size: Vector3, color: Color, kind := "plain") -> MeshInstance3D:
	return mesh(parent, Build.box_mesh(size), Transform3D(Basis(), at), color, kind)


func ball(parent: Node, at: Vector3, radius: float, color := BONE, kind := "bone", stretch := Vector3.ONE) -> MeshInstance3D:
	return mesh(parent, Build.sphere_mesh(radius, 9), Transform3D(Basis.from_scale(stretch), at), color, kind)


static func between(a: Vector3, b: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var x := y.cross(Vector3(0.13, 0.2, 1)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2.0)


func rod(parent: Node, a: Vector3, b: Vector3, radius: float, color := BONE, kind := "bone", tip := -1.0) -> MeshInstance3D:
	var shape := Build.cylinder_mesh(radius, a.distance_to(b), tip)
	shape.radial_segments = 7
	return mesh(parent, shape, between(a, b), color, kind)


func limb(parent: Node, a: Vector3, b: Vector3, radius := 0.13) -> void:
	rod(parent, a, b, radius)
	ball(parent, a, radius * 1.6)
	ball(parent, b, radius * 1.6)


## A skull that looks along `face`.
func skull(parent: Node, at: Vector3, face: Vector3, radius := 0.62) -> Node3D:
	var made := Node3D.new()
	made.transform = Transform3D(Basis.looking_at(face, Vector3.UP), at)
	parent.add_child(made)
	ball(made, Vector3(0, 0.1, 0.08), radius, BONE, "bone", Vector3(0.92, 1, 1.08))
	box(made, Vector3(0, -0.72, -0.3) * radius, Vector3(0.82, 0.42, 0.7) * radius * 1.35, BONE, "bone")
	for side: float in [-1.0, 1.0]:
		ball(made, Vector3(0.38 * side, 0.1, -0.86) * radius, 0.27 * radius, BLACK, "plain")
	for i in 5:
		box(made, Vector3(-0.36 + 0.18 * i, -0.78, -0.79) * radius, Vector3(0.05, 0.28, 0.06) * radius, BLACK)
	box(made, Vector3(0, -0.24, -0.96) * radius, Vector3(0.12, 0.16, 0.06) * radius, BLACK)
	return made


## Spine, ribs, hips and shoulders.
func torso(parent: Node, hip: Vector3, neck: Vector3, side: Vector3, wide := 0.62) -> void:
	rod(parent, hip, neck, 0.13)
	var up := (neck - hip).normalized()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.88
	ring.outer_radius = 1.08
	ring.rings = 9
	ring.ring_segments = 4
	for i in 5:
		var span := wide * (0.72 + 0.09 * i)
		var shape := Basis(side * span, up * span, side.cross(up) * span * 0.7)
		mesh(parent, ring, Transform3D(shape, hip.lerp(neck, 0.42 + 0.125 * i)), BONE, "bone")
	rod(parent, hip - side * 0.42, hip + side * 0.42, 0.2)
	rod(parent, neck - side * wide * 1.25, neck + side * wide * 1.25, 0.11)


## Upright bars in a row from `a` to `b`, with two rails across.
func bars(parent: Node, a: Vector3, b: Vector3, tall: float, gap := 1.0, color := RUST) -> void:
	var count := maxi(1, int(a.distance_to(b) / gap))
	var places := []
	for i in count + 1:
		places.append(Transform3D(Basis(), a.lerp(b, float(i) / count) + Vector3.UP * tall / 2.0))
	var bar := Build.cylinder_mesh(0.13, tall)
	bar.radial_segments = 6
	many(parent, bar, places, color, "metal")
	for high: float in [0.35, 0.8]:
		rod(parent, a + Vector3.UP * tall * high, b + Vector3.UP * tall * high, 0.11, color, "metal")


func chain(parent: Node, a: Vector3, b: Vector3, sag := 0.0, thick := 0.18) -> void:
	var count := int(a.distance_to(b) / 0.7) + 1
	var places := []
	var hang := func(t: float) -> Vector3: return a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
	for i in count:
		var from: Vector3 = hang.call(float(i) / count)
		var to: Vector3 = hang.call(float(i + 1) / count)
		var place := between(from, to)
		place.basis = place.basis.rotated(place.basis.y.normalized(), PI / 2.0 * (i % 2))
		for side: float in [-1.0, 1.0]:
			places.append(place.translated_local(Vector3(side * thick, 0, 0)))
	many(parent, Build.box_mesh(Vector3(thick * 0.6, 0.82, thick * 0.6)), places, IRON, "metal")


func many(parent: Node, shape: Mesh, places: Array, color: Color, kind: String) -> void:
	var lots := MultiMesh.new()
	lots.transform_format = MultiMesh.TRANSFORM_3D
	lots.mesh = shape
	lots.instance_count = places.size()
	for i in places.size():
		lots.set_instance_transform(i, places[i])
	var made := MultiMeshInstance3D.new()
	made.multimesh = lots
	made.material_override = Build.material(color)
	made.set_meta("ps1", kind)
	parent.add_child(made)


## Few enough corners to have a thousand of them.
static func coin(radius: float, thick: float) -> CylinderMesh:
	var shape := Build.cylinder_mesh(radius, thick)
	shape.radial_segments = 8
	shape.rings = 0
	return shape
