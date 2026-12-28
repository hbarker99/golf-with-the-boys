extends Node3D
## A giant head to putt into. The piece stands on the bottom lip, in the middle, and the head
## faces +z. `big` is half the head's height in metres.
##
## The moustache hangs in the way in like a big soft brush. It bends round a ball and slows it
## down: a ball that comes in faster than about 10 gets through, and a slower one is pushed back
## out. Every ROUND seconds the head breathes in, which pulls rolling balls towards the
## mouth, and then sneezes, which blows them back down the tongue. While it breathes in the brush is easier
## to get through. Balls lying still are left alone. A giant vacuum cleaner goes to and fro across the lawn.
##
## The model is kept out of the repository, in models/private-big-head.glb. Without it there is
## a plain block with a hole in it, which plays the same.

const ROUND := 15.0
const IN_FROM := 8.0
const SNEEZE := 11.6
const SNEEZE_ENDS := 12.3
## The brush: half its width, where it is from front to back, and how it holds a ball up.
const BRUSH_WIDE := 3.5
const BRUSH_FRONT := 1.15
const BRUSH_BACK := -0.35
const BRUSH_HOLDS := 42.0
const BRUSH_DRAGS := 0.35
const DENTS := 4
const BRUSH := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Where balls are in the brush, or just were: across, height, how far the hairs are pushed.
uniform vec3 dents[4];
uniform float lean;
uniform float sway;
varying vec3 paint;
void vertex() {
	// UV.y is how far down the hair this is.
	float down = UV.y;
	float loose = down * down;
	paint = COLOR.rgb * mix(0.65, 1.15, down);
	VERTEX.z -= lean * loose;
	VERTEX.x += 0.16 * loose * sin(sway + UV.x * 1.7);
	for (int i = 0; i < 4; i++) {
		float off = VERTEX.x - dents[i].x;
		float near = exp(-off * off * 1.6);
		VERTEX.z += dents[i].z * near * loose;
		VERTEX.x += sign(off) * 0.55 * near * loose * min(abs(dents[i].z), 1.0);
		VERTEX.y += 0.35 * abs(dents[i].z) * near * loose;
	}
}
void fragment() {
	// Lit as one soft bush rather than hair by hair.
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 0.45, 0.9, 0.0)).xyz, 0.65));
	ALBEDO = paint;
	ROUGHNESS = 0.8;
}
"""
const HAIR := Color(0.49, 0.345, 0.25)
const SKIN := Color("e0a88e")
## Where the way in is in the head: how far below the middle, and how far forward.
const LIP_DOWN := 0.90
const LIP_FORWARD := 0.70

var _course: Course
var _big := 11.0
var _brush: ShaderMaterial
## Each is [across, height, push, speed of the push].
var _dents := []
var _next_dent := 0
## Which dent each ball in the brush is making.
var _inside := {}
var _eyes: Array[Node3D] = []
var _brows: Node3D
var _tache: Node3D
var _cleaner: AnimatableBody3D
var _cleaner_home := Vector3.ZERO
var _puff: CPUParticles3D
var _said := -1


func setup(piece: Piece) -> void:
	_course = piece.course
	_big = piece.number("big", _big)
	var parts := _load()
	var middle := Vector3(0, LIP_DOWN * _big, -LIP_FORWARD * _big)
	if parts.has("face"):
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.roughness = 0.75
		var face := Build.mesh(self, parts.face, middle, paint)
		face.scale = Vector3.ONE * _big
		var body := StaticBody3D.new()
		body.position = middle
		body.collision_layer = Build.SOLID
		add_child(body)
		var faces: PackedVector3Array = parts.face.get_faces()
		for i in faces.size():
			faces[i] *= _big
		var solid := ConcavePolygonShape3D.new()
		solid.backface_collision = true
		solid.set_faces(faces)
		Build.collision(body, solid)
		for name: String in ["eye_a", "eye_b", "brows", "tache"]:
			var at: Vector3 = parts[name].get_aabb().get_center()
			var hinge := Node3D.new()
			hinge.position = middle + at * _big
			hinge.scale = Vector3.ONE * _big
			add_child(hinge)
			Build.mesh(hinge, parts[name], -at, paint)
			match name:
				"brows":
					_brows = hinge
				"tache":
					_tache = hinge
				_:
					_eyes.append(hinge)
	else:
		for block: Array in [[-9.2, 6, 9, 14], [9.2, 6, 9, 14], [0, 13.5, 27.4, 17]]:
			Build.box(self, Vector3(block[0], block[1], -7), Vector3(block[2], block[3], 14), SKIN)
		Build.box(self, Vector3(0, 3, -13), Vector3(9.4, 6, 1), SKIN.darkened(0.5))
	_hang_brush()
	_build_cleaner(piece, parts.get("cleaner"))
	_build_puff()
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.72, 0.6)
	glow.light_energy = 2.2
	glow.omni_range = 9.0
	glow.position = Vector3(0, 4.0, -5.5)
	add_child(glow)


func _load() -> Dictionary:
	var found := {}
	var path := _course.gadget_folder.path_join("../models/private-big-head.glb").simplify_path()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return found
	var made := document.generate_scene(state)
	for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		found[str(each.name)] = each.mesh
	made.queue_free()
	return found


## Several hundred hairs from the top lip down to the tongue, parted in the middle.
func _hang_brush() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	var top := 0.50 * _big + 0.75
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ACROSS := 30
	const DEEP := 6
	for row in DEEP:
		for i in ACROSS:
			var share := (i + dice.randf_range(0.1, 0.9)) / ACROSS * 2.0 - 1.0
			var side := absf(share)
			var z := lerpf(BRUSH_FRONT, BRUSH_BACK, float(row) / (DEEP - 1)) - 0.9 * share * share + dice.randf_range(-0.08, 0.08)
			# Long in the middle, where the balls go, and sweeping out and up at the sides.
			var ends := 0.20 + 0.45 * share * share + 2.6 * pow(side, 4.0) + dice.randf_range(0.0, 0.4)
			var from := Vector3(share * 2.9, top + 0.1 * share * share, minf(z, 0.55) - 0.35)
			var to := Vector3(share * (BRUSH_WIDE + 0.9 * side) + dice.randf_range(-0.10, 0.10), ends, z)
			_hair(tool, from, to, 0.19, HAIR.srgb_to_linear() * dice.randf_range(0.80, 1.25), i)
	tool.generate_normals()
	_brush = ShaderMaterial.new()
	_brush.shader = Shader.new()
	_brush.shader.code = BRUSH
	Build.mesh(self, tool.commit(), Vector3.ZERO, _brush)
	for i in DENTS:
		_dents.append([0.0, 0.0, 0.0, 0.0])


## A long thin spike in four parts, so that it can bend, bulging out a little on the way down.
static func _hair(tool: SurfaceTool, from: Vector3, to: Vector3, thick: float, color: Color, number: int) -> void:
	color.a = 1.0
	const PARTS := 4
	var corners := []
	for k in PARTS + 1:
		var down := float(k) / PARTS
		# Out sideways first, then down.
		var at := Vector3(lerpf(from.x, to.x, sin(down * PI / 2.0)), lerpf(from.y, to.y, down), lerpf(from.z, to.z, down) + 0.45 * sin(down * PI))
		var wide := thick * (1.0 - 0.72 * pow(down, 3.0))
		var ring := []
		for s in 3:
			var a := TAU * s / 3.0 + PI / 2.0
			ring.append(at + Vector3(cos(a), 0, sin(a)) * wide)
		corners.append(ring)
	for k in PARTS:
		for s in 3:
			var t := (s + 1) % 3
			for each: Array in [[k, s], [k, t], [k + 1, t], [k, s], [k + 1, t], [k + 1, s]]:
				tool.set_color(color)
				tool.set_uv(Vector2(number, float(each[0]) / PARTS))
				tool.set_smooth_group(0)
				tool.add_vertex(corners[each[0]][each[1]])


func _build_cleaner(piece: Piece, shape: Mesh) -> void:
	_cleaner = AnimatableBody3D.new()
	_cleaner.sync_to_physics = false
	_cleaner.collision_layer = Build.SOLID
	_cleaner_home = Vector3(0, -float(piece.data.at[1]) + 0.05, 45.0)
	add_child(_cleaner)
	const TALL := 6.2
	if shape:
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.roughness = 0.45
		Build.mesh(_cleaner, shape, Vector3.ZERO, paint).scale = Vector3.ONE * TALL
	else:
		Build.mesh(_cleaner, Build.sphere_mesh(0.135 * TALL), Vector3.UP * 0.135 * TALL, Build.material(Color("55555c")))
	Build.collision(_cleaner, Build.box_shape(Vector3(0.34, 0.12, 0.15) * TALL), Vector3(0, 0.06, 0.2) * TALL)
	var ball := SphereShape3D.new()
	ball.radius = 0.137 * TALL
	Build.collision(_cleaner, ball, Vector3.UP * 0.137 * TALL)


func _build_puff() -> void:
	_puff = CPUParticles3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.16
	dot.height = 0.32
	dot.radial_segments = 6
	dot.rings = 3
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.93, 0.97, 1.0, 0.6)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot.material = paint
	_puff.mesh = dot
	_puff.emitting = false
	_puff.one_shot = true
	_puff.amount = 60
	_puff.lifetime = 1.3
	_puff.explosiveness = 0.75
	_puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_puff.emission_box_extents = Vector3(3.0, 1.4, 0.5)
	_puff.direction = Vector3(0, -0.12, 1)
	_puff.spread = 13.0
	_puff.gravity = Vector3(0, -3, 0)
	_puff.initial_velocity_min = 16.0
	_puff.initial_velocity_max = 30.0
	_puff.position = Vector3(0, 2.4, 0.5)
	add_child(_puff)


## How hard it is breathing: up to 1 while it draws in, -1 in the sneeze.
func breath(at: float) -> float:
	var now := fposmod(at, ROUND)
	if now >= SNEEZE and now < SNEEZE_ENDS:
		return -1.0
	if now >= IN_FROM and now < SNEEZE - 0.4:
		return smoothstep(IN_FROM, IN_FROM + 1.0, now)
	return 0.0


func _physics_process(delta: float) -> void:
	var clock := _course.clock
	var now := fposmod(clock, ROUND)
	var air := breath(clock)
	_brush_acts(delta, clock, now, air)
	var push := 5.6 * sin(clock * 0.62)
	# Up the sides of the lawn a little.
	_cleaner.position = _cleaner_home + Vector3(push, 0, 0)
	_cleaner.rotation.y = PI / 2.0 * clampf(cos(clock * 0.62) * 4.0, -1.0, 1.0)
	_face_acts(now, air)
	_speak(now)
	if air == 0.0:
		return
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or ball.settled or not ball.visible or ball.linear_velocity.length() < 0.15:
			continue
		var at := to_local(ball.global_position)
		if absf(at.x) > 7.0 or at.z > 30.0 or at.y > 6.0:
			continue
		if air > 0.0 and at.z > -3.0:
			var way := (Vector3(0, at.y, -3.0) - at).normalized()
			ball.linear_velocity += global_basis * way * 7.0 * air * delta
		elif air < 0.0 and at.z > -0.8:
			ball.linear_velocity += global_basis.z * 26.0 * delta * (1.0 - at.z / 40.0)


## The brush holds balls back, and its hairs swing back once they are through.
func _brush_acts(delta: float, clock: float, now: float, air: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		var middle := -0.9 * pow(at.x / BRUSH_WIDE, 2.0)
		var deep := at.z - middle
		if ball.held or not ball.visible or absf(at.x) > BRUSH_WIDE or at.y > 0.5 * _big or at.y < -1.0 or deep > BRUSH_FRONT or deep < BRUSH_BACK:
			_inside.erase(ball)
			continue
		if not _inside.has(ball):
			_inside[ball] = _next_dent
			_next_dent = (_next_dent + 1) % DENTS
		var speed := ball.linear_velocity.length()
		var holds := (BRUSH_HOLDS * (1.0 - 0.55 * maxf(air, 0.0)) + BRUSH_DRAGS * speed * speed) * delta
		var way := -signf(deep + 0.05)
		if speed > 1.5 + holds:
			ball.linear_velocity -= ball.linear_velocity / speed * holds
		else:
			# Too slow: the hairs spring back and push it out the way it came, unless it is nearly through.
			ball.unsettle()
			ball.linear_velocity += global_basis.z * -way * 16.0 * delta
		var dent: Array = _dents[_inside[ball]]
		dent[0] = at.x
		dent[1] = at.y
		var pushed := clampf(ball.linear_velocity.dot(global_basis.z) * 0.12, -1.6, 1.6)
		dent[2] = move_toward(dent[2], pushed, 14.0 * delta)
		dent[3] = 0.0
	var shown := PackedVector3Array()
	for i in DENTS:
		var dent: Array = _dents[i]
		if not _inside.values().has(i):
			dent[3] += (-90.0 * dent[2] - 5.0 * dent[3]) * delta
			dent[2] += dent[3] * delta
		shown.append(Vector3(dent[0], dent[1], dent[2]))
	_brush.set_shader_parameter("dents", shown)
	_brush.set_shader_parameter("sway", fposmod(clock * 1.3, TAU))
	var sneeze := sin(clampf((now - SNEEZE) / 0.7, 0.0, 1.0) * PI)
	_brush.set_shader_parameter("lean", 0.55 * maxf(air, 0.0) + 0.04 * sin(now * 38.0) * maxf(air, 0.0) - 1.7 * sneeze)


## The eyes follow the ball in play, and the brows go up before a sneeze.
func _face_acts(now: float, air: float) -> void:
	if _eyes.is_empty():
		return
	var watched := global_position + Vector3(0, 0, 40)
	var nearest := INF
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.visible and not ball.held and ball.global_position.distance_to(global_position) < nearest:
			nearest = ball.global_position.distance_to(global_position)
			watched = ball.global_position
	for eye in _eyes:
		var way := (to_local(watched) - eye.position).normalized()
		var turn := Vector3(clampf(-asin(way.y), -0.45, 0.45), clampf(atan2(way.x, way.z), -0.6, 0.6), 0)
		eye.rotation = eye.rotation.lerp(turn, 0.08)
	var lift := maxf(air, 0.0) * 0.07 - 0.05 * float(air < 0.0)
	var home: Vector3 = _brows.get_meta("home", _brows.position)
	_brows.set_meta("home", home)
	_brows.position = _brows.position.lerp(home + Vector3.UP * lift * _big, 0.2)
	_tache.rotation.z = 0.02 * sin(now * 38.0) * maxf(air, 0.0) + 0.012 * sin(now * 1.15)


func _speak(now: float) -> void:
	var part := -1
	for i in 3:
		if now >= [IN_FROM, IN_FROM + 1.8, SNEEZE][i]:
			part = i
	if part == _said:
		return
	_said = part
	if part >= 0:
		_course.announce(self, &"shout", [part])


func shout(part: int) -> void:
	var words := Label3D.new()
	words.text = ["Ah...", "Aaah...", "CHOO!"][part]
	words.font_size = 96
	words.outline_size = 26
	words.pixel_size = 0.022 if part < 2 else 0.04
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.position = Vector3(8.5, 9.0 + part * 1.2, 5.0)
	add_child(words)
	var gone := words.create_tween()
	gone.tween_interval(1.1)
	gone.tween_property(words, "modulate:a", 0.0, 0.4)
	gone.parallel().tween_property(words, "outline_modulate:a", 0.0, 0.4)
	gone.tween_callback(words.queue_free)
	if part == 2:
		_puff.restart()
		_course.whoosh.emit(global_position)
