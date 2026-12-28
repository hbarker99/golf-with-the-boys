extends Node3D
## People standing in a line along `path`, [x, z] each, `gap` metres apart. With `audience`
## they are two rows, back to back: the row on the right of the path watches the jousting
## and the other one the archery. They cheer the knights past and jump when a volley lands.
## They are solid, so a ball has to go round them, unless it bounces clean over. They have
## something to say about either. Without it they are a crowd to look at, facing `faces`
## degrees.

const CLOTHES := ["c22f2f", "2c56a5", "e8b93a", "f4efe2", "4c6b34", "5a4632", "7f6a9c", "3f7f86"]
const SAYS := {
	"joust": [
		"Down in front.",
		"We're watching that.",
		"Is this part of it?",
		"Excuse me.",
		"I've been saving this spot since 1215.",
		"Was that yours?",
		"The other knight's better.",
		"Tut.",
	],
	"archery": [
		"They've not hit one yet.",
		"That last one was close. To us.",
		"Which one's the target?",
		"It's the taking part.",
		"I'd stand further back.",
		"Excuse me.",
	],
	"over": [
		"Good for them.",
		"Fair play.",
		"Well, that's one way.",
		"Did that count?",
	],
}
const TALL := 2.7
## Half the depth of the two rows together, and how far each row is from the middle.
const DEEP := 1.05
## Real people, joined into blocks by hole-ideas/lincoln-castle/models/make_crowd.py from
## this course file, so run that again after moving anyone. The shader does the jumping. UV
## is each person's own number, and 0 for watching the joust or 1 for the archery.
const CROWD := """
shader_type spatial;
uniform float clock = 0.0;
uniform vec2 knights = vec2(-999.0);
uniform float thrill = 0.0;
void vertex() {
	float cheer = UV.y < 0.5 ? max(1.0 - smoothstep(4.0, 14.0, abs(knights.x - VERTEX.z * 1.6)), 1.0 - smoothstep(4.0, 14.0, abs(knights.y - VERTEX.z * 1.6))) : thrill * step(0.6, UV.x);
	VERTEX.y += 0.32 * cheer * abs(sin(clock * 9.0 + UV.x * 50.0));
	VERTEX.x += 0.012 * sin(clock * 0.9 + UV.x * 40.0) * smoothstep(0.0, 1.0, UV.x);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
"""
## From this far off a block of people is drawn with fewer triangles.
const SIMPLER := 27.0
const ROW := 0.58

var _course: Course
var _places: Array[Vector3] = []
var _ways: Array[Vector3] = []
var _sizes: Array[float] = []
var _groups := {}
var _audience := false
var _hops := PackedFloat32Array()
var _sides := {}
var _gap := 1.5
var _speech: Label3D
var _quiet := 0.0
var _said := -1
var _line := PackedVector2Array()
var _coats: ShaderMaterial


func setup(piece: Piece) -> void:
	_course = piece.course
	_audience = piece.data.get("audience", false)
	_gap = piece.number("gap", 1.5)
	var ground: GDScript = _course.gadget("yard_ground.gd")
	var file := str(piece.data.get("lawn", ""))
	var some := RandomNumberGenerator.new()
	some.seed = hash(piece.id)
	var path: Array = piece.data.path
	var body := StaticBody3D.new()
	if _audience:
		add_child(body)
	for corner: Array in path:
		_line.append(Vector2(corner[0], corner[1]))
	for row: float in ([ROW, -ROW] if _audience else [0.0]):
		var left := 0.0 if row >= 0.0 else _gap / 2.0
		for i in _line.size() - 1:
			var from := _line[i]
			var to := _line[i + 1]
			var long := from.distance_to(to)
			var way := (to - from) / long
			# To the right of the path, seen from above.
			var right := Vector2(-way.y, way.x)
			while left < long:
				var at := from + way * left + right * row
				if _audience:
					at += Vector2(some.randf_range(-0.12, 0.12), some.randf_range(-0.12, 0.12))
				else:
					at += Vector2(some.randf_range(-0.4, 0.4), some.randf_range(-0.9, 0.9))
				_places.append(Vector3(at.x, ground.height(_course, file, at.x, at.y), at.y))
				var faces := Vector3(right.x, 0, right.y) * signf(row)
				_ways.append(faces.rotated(Vector3.UP, some.randf_range(-0.35, 0.35)))
				_sizes.append(some.randf_range(0.88, 1.08))
				left += _gap * (1.0 if _audience else some.randf_range(0.7, 1.3))
			left -= long
	if _audience:
		for i in _line.size() - 1:
			_wall(body, ground, file, _line[i], _line[i + 1])
	if not _audience:
		for i in _ways.size():
			_ways[i] = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(piece.number("faces", 0.0) + some.randf_range(-20, 20)))
	if _show_models(piece.id):
		_speech = Build.label(self, Vector3.ZERO, "", 72)
		_speech.visible = false
		set_physics_process(_audience)
		return
	_hops.resize(_places.size())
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
	set_physics_process(_audience)


func _show_models(id: String) -> bool:
	var models: GDScript = _course.gadget("yard_models.gd")
	var parts: Dictionary = models.meshes(_course, "lincoln-audience.glb")
	var any := false
	for part: String in parts:
		if not part.begins_with(id + "_"):
			continue
		any = true
		if _coats == null:
			_coats = models.look(CROWD)
		var shown := MeshInstance3D.new()
		shown.mesh = parts[part]
		shown.material_override = _coats
		shown.scale = Vector3.ONE * models.SCALE
		if part.ends_with("near"):
			shown.visibility_range_end = SIMPLER
			# A shadow doesn't show how many corners a coat has.
			shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			var shade := shown.duplicate() as MeshInstance3D
			shade.visibility_range_end = SIMPLER
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			add_child(shade)
			shown.visibility_range_begin = SIMPLER
		add_child(shown)
	return any


## As high as their heads, with a ridge along the top so that a ball which lands on them
## rolls off one side or the other. The ends are round, so a ball that clips one goes past.
func _wall(body: StaticBody3D, ground: GDScript, file: String, from: Vector2, to: Vector2) -> void:
	var count := maxi(1, roundi(from.distance_to(to) / 6.0))
	for k in count:
		var a := from.lerp(to, float(k) / count)
		var b := from.lerp(to, float(k + 1) / count)
		var out := (b - a).normalized().orthogonal() * DEEP
		var corners := PackedVector3Array()
		for end: Vector2 in [a, b]:
			var up: float = ground.height(_course, file, end.x, end.y)
			for side: float in [-1.0, 1.0]:
				for high: float in [-1.0, TALL - 0.5]:
					corners.append(Vector3(end.x + out.x * side, up + high, end.y + out.y * side))
			corners.append(Vector3(end.x, up + TALL + 0.3, end.y))
		var shape := ConvexPolygonShape3D.new()
		shape.points = corners
		Build.collision(body, shape)
	for end: Vector2 in [from, to]:
		var up: float = ground.height(_course, file, end.x, end.y)
		Build.collision(body, Build.cone_shape(DEEP, TALL + 0.5, DEEP), Vector3(end.x, up + TALL / 2.0 - 0.75, end.y))
		Build.collision(body, Build.cone_shape(DEEP, 0.8, 0.02), Vector3(end.x, up + TALL - 0.1, end.y))


static func _part(radius: float, height: float, up: float, ball := false) -> ArrayMesh:
	var from: PrimitiveMesh = Build.sphere_mesh(radius, 10) if ball else Build.cylinder_mesh(radius, height, radius * 0.8)
	if from is CylinderMesh:
		from.radial_segments = 8
		from.rings = 0
	var tool := SurfaceTool.new()
	tool.append_from(from, 0, Transform3D(Basis(), Vector3.UP * up))
	return tool.commit()


## Where someone stands. When there is something to cheer they jump up and down.
func _stand(i: int, clock: float) -> Transform3D:
	var hop := _hops[i] * absf(sin(clock * 9.0 + i * 2.4))
	var turn := Basis.looking_at(_ways[i])
	return Transform3D(turn.scaled(Vector3.ONE * _sizes[i]), _places[i] + Vector3.UP * hop * 0.55)


func _process(_delta: float) -> void:
	if not _audience:
		set_process(false)
		return
	var knights: Array[float] = []
	for joust in get_tree().get_nodes_in_group("yard_joust"):
		knights.append_array(joust.charging())
	var volley := -99.0
	for archery in get_tree().get_nodes_in_group("yard_arrows"):
		volley = maxf(volley, archery.landed_at())
	var since := _course.clock - volley
	var thrill := 1.0 - smoothstep(0.8, 1.8, since) if since > 0.0 else 0.0
	if _coats:
		_coats.set_shader_parameter("clock", fposmod(_course.clock, 1000.0))
		_coats.set_shader_parameter("knights", Vector2(knights[0] if knights else -999.0, knights[1] if knights.size() > 1 else -999.0))
		_coats.set_shader_parameter("thrill", thrill)
		return
	# Half of them at a time is plenty.
	for i in range(Engine.get_process_frames() % 2, _places.size(), 2):
		var cheer := 0.0
		if i < _places.size() / 2:
			for along in knights:
				cheer = maxf(cheer, 1.0 - smoothstep(4.0, 14.0, absf(along - _places[i].z)))
		elif i % 3 == 0:
			cheer = thrill
		if cheer <= 0.0 and _hops[i] <= 0.0:
			continue
		_hops[i] = cheer
		var stand := _stand(i, _course.clock)
		for group: MultiMeshInstance3D in _groups.values():
			group.multimesh.set_instance_transform(i, stand)


func _physics_process(delta: float) -> void:
	_quiet -= delta
	if _speech.visible and _quiet < 1.5:
		_speech.visible = false
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			_sides.erase(ball)
			continue
		var at := to_local(ball.global_position)
		var over := _went_over(ball, at)
		if not over and (_quiet > 0.0 or ball.linear_velocity.length() < 2.0):
			continue
		var who := _nearest(at)
		var away := Vector2(at.x - _places[who].x, at.z - _places[who].z).length()
		if over or away < 0.95:
			var about: String = "over" if over else "joust" if who < _places.size() / 2 else "archery"
			var lines: Array = SAYS[about]
			_said = (_said + 1 + _course.dice.randi() % (lines.size() - 1)) % lines.size()
			_course.announce(self, &"say", [who, about, _said])
			return


func _nearest(at: Vector3) -> int:
	var best := 0
	var near := INF
	for i in _places.size():
		var away := Vector2(at.x - _places[i].x, at.z - _places[i].z).length_squared()
		if away < near:
			near = away
			best = i
	return best


## Whether a ball has just crossed the line through the middle of them, up in the air.
func _went_over(ball: Ball, at: Vector3) -> bool:
	var here := Vector2(at.x, at.z)
	var before: Vector2 = _sides.get(ball, here)
	_sides[ball] = here
	if before.distance_to(here) > 3.0:
		return false
	for i in _line.size() - 1:
		if Geometry2D.segment_intersects_segment(before, here, _line[i], _line[i + 1]) != null:
			return true
	return false


func say(who: int, about: String, line: int) -> void:
	_speech.text = SAYS[about][line]
	_speech.position = _places[who] + Vector3.UP * 3.9
	_speech.visible = true
	_quiet = 4.0
