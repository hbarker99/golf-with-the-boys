extends Node3D
## People standing in a line along `path`, [x, z] each, `gap` metres apart. With `queue`
## they are a queue: solid all the way along, so that no ball gets through, over or under,
## and they shuffle up every so often without ever letting anyone in. They have things to
## say to a ball that tries. Without it they are a crowd to look at, facing `faces` degrees.

const CLOTHES := ["c22f2f", "2c56a5", "e8b93a", "f4efe2", "4c6b34", "5a4632", "7f6a9c", "3f7f86"]
const SAYS := [
	"There is a queue.",
	"Excuse me.",
	"The back is that way.",
	"We've been here since 1215.",
	"Tut.",
	"Was that yours?",
	"No pushing in.",
	"I'm sure they meant to go round.",
	"Unbelievable.",
	"I'm not angry. I'm just next.",
]
const TALL := 2.7
## However high a ball comes over, somebody in the queue is taller. Henry's rule: nobody
## gets through.
const REACH := 16.0

var _course: Course
var _places: Array[Vector3] = []
var _ways: Array[Vector3] = []
var _sizes: Array[float] = []
var _groups := {}
var _queue := false
var _gap := 1.5
var _speech: Label3D
var _quiet := 0.0
var _said := -1


func setup(piece: Piece) -> void:
	_course = piece.course
	_queue = piece.data.get("queue", false)
	_gap = piece.number("gap", 1.5)
	var ground: GDScript = _course.gadget("yard_ground.gd")
	var file := str(piece.data.get("lawn", ""))
	var some := RandomNumberGenerator.new()
	some.seed = hash(piece.id)
	var path: Array = piece.data.path
	var body := StaticBody3D.new()
	if _queue:
		add_child(body)
	var left := 0.0
	for i in path.size() - 1:
		var from := Vector2(path[i][0], path[i][1])
		var to := Vector2(path[i + 1][0], path[i + 1][1])
		var long := from.distance_to(to)
		var way := (to - from) / long
		while left < long:
			var at := from + way * left
			if not _queue:
				at += Vector2(some.randf_range(-0.4, 0.4), some.randf_range(-0.9, 0.9))
			_places.append(Vector3(at.x, ground.height(_course, file, at.x, at.y), at.y))
			_ways.append(Vector3(-way.x, 0, -way.y))
			_sizes.append(some.randf_range(0.88, 1.08))
			left += _gap * (1.0 if _queue else some.randf_range(0.7, 1.3))
		left -= long
		if _queue:
			_wall(body, ground, file, from, to)
	if not _queue:
		for i in _ways.size():
			_ways[i] = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(piece.number("faces", 0.0) + some.randf_range(-20, 20)))
	var fence: GDScript = _course.gadget("yard_fence.gd")
	var stands := []
	for i in _places.size():
		stands.append(_stand(i, 0.0))
	_groups.legs = fence.many(self, _part(0.3, 1.25, 0.62), stands, Build.material(Color("3a3230")))
	_groups.heads = fence.many(self, _part(0.24, 0.5, 2.42, true), stands, Build.material(Color("e0b08c")))
	var coats := Build.material(Color.WHITE).duplicate() as StandardMaterial3D
	coats.vertex_color_use_as_albedo = true
	coats.vertex_color_is_srgb = true
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.mesh = _part(0.42, 1.15, 1.7)
	crowd.instance_count = stands.size()
	for i in stands.size():
		crowd.set_instance_transform(i, stands[i])
		crowd.set_instance_color(i, Color(CLOTHES[some.randi() % CLOTHES.size()]))
	var bodies := MultiMeshInstance3D.new()
	bodies.multimesh = crowd
	bodies.material_override = coats
	add_child(bodies)
	_groups.bodies = bodies
	_speech = Build.label(self, Vector3.ZERO, "", 72)
	_speech.visible = false
	set_physics_process(_queue)


## One end of the wall is round, so a ball that clips the last person goes on past.
func _wall(body: StaticBody3D, ground: GDScript, file: String, from: Vector2, to: Vector2) -> void:
	var count := maxi(1, roundi(from.distance_to(to) / 6.0))
	for k in count:
		var a := from.lerp(to, float(k) / count)
		var b := from.lerp(to, float(k + 1) / count)
		var floor_at := minf(ground.height(_course, file, a.x, a.y), ground.height(_course, file, b.x, b.y))
		var way := b - a
		var shape := Build.collision(body, Build.box_shape(Vector3(0.9, REACH + 2.0, way.length())), Vector3((a.x + b.x) / 2.0, floor_at + REACH / 2.0 - 1.0, (a.y + b.y) / 2.0))
		shape.rotation.y = atan2(way.x, way.y)
	for end: Vector2 in [from, to]:
		Build.collision(body, Build.cone_shape(0.45, REACH + 2.0, 0.45), Vector3(end.x, ground.height(_course, file, end.x, end.y) + REACH / 2.0 - 1.0, end.y))


static func _part(radius: float, height: float, up: float, ball := false) -> ArrayMesh:
	var from: PrimitiveMesh = Build.sphere_mesh(radius, 10) if ball else Build.cylinder_mesh(radius, height, radius * 0.8)
	if from is CylinderMesh:
		from.radial_segments = 8
		from.rings = 0
	var tool := SurfaceTool.new()
	tool.append_from(from, 0, Transform3D(Basis(), Vector3.UP * up))
	return tool.commit()


## Where someone stands. A shuffle runs along the queue from the front, and by the time it
## gets to the back everybody is where they were, which is how queues work.
func _stand(i: int, clock: float) -> Transform3D:
	var step := 0.0
	var sway := 0.0
	if _queue:
		var wave := fposmod(clock * 9.0 - i, 130.0)
		step = 0.5 * smoothstep(0.0, 4.0, wave) * (1.0 - smoothstep(20.0, 60.0, wave))
		sway = 0.06 * sin(wave * 1.6) * (1.0 - smoothstep(0.0, 6.0, wave))
	var turn := Basis.looking_at(_ways[i]) * Basis(Vector3.BACK, sway)
	return Transform3D(turn.scaled(Vector3.ONE * _sizes[i]), _places[i] + _ways[i] * step)


func _process(_delta: float) -> void:
	if not _queue:
		set_process(false)
		return
	# A third of them at a time is plenty for a shuffle.
	for i in range(Engine.get_process_frames() % 3, _places.size(), 3):
		var stand := _stand(i, _course.clock)
		for group: MultiMeshInstance3D in _groups.values():
			group.multimesh.set_instance_transform(i, stand)


func _physics_process(delta: float) -> void:
	_quiet -= delta
	if _speech.visible and _quiet < 1.5:
		_speech.visible = false
	if _quiet > 0.0:
		return
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or ball.linear_velocity.length() < 2.0:
			continue
		var at := to_local(ball.global_position)
		for i in _places.size():
			if Vector2(at.x - _places[i].x, at.z - _places[i].z).length() < 0.95:
				_said = (_said + 1 + _course.dice.randi() % (SAYS.size() - 1)) % SAYS.size()
				_course.announce(self, &"say", [i, _said])
				return


func say(who: int, line: int) -> void:
	_speech.text = SAYS[line]
	_speech.position = _places[who] + Vector3.UP * 3.9
	_speech.visible = true
	_quiet = 4.0
