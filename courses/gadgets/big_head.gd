extends Node3D
## A giant head to putt into. The piece stands on the bottom lip, in the middle, and the head
## faces +z. `big` is half the head's height in metres.
##
## A row of moustache bristles hangs in the way in, and sways: a ball that meets one bounces
## off. Every ROUND seconds the head breathes in, which pulls rolling balls towards the
## mouth, and then sneezes, which blows them back down the tongue. Balls lying still are left
## alone. A giant vacuum cleaner goes to and fro across the lawn.
##
## The model is kept out of the repository, in models/private-big-head.glb. Without it there is
## a plain block with a hole in it, which plays the same.

const ROUND := 15.0
const IN_FROM := 8.0
const SNEEZE := 11.6
const SNEEZE_ENDS := 12.3
const BRISTLES := 5
const HAIR := Color(0.52, 0.31, 0.17)
const SKIN := Color("e0a88e")
## Where the way in is in the head: how far below the middle, and how far forward.
const LIP_DOWN := 0.90
const LIP_FORWARD := 0.70

var _course: Course
var _big := 11.0
var _tufts: Array[AnimatableBody3D] = []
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
	_hang_bristles()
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


## Each is a tuft of thick hairs, hung from the top lip.
func _hang_bristles() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.8
	var across := 0.36 * _big * 2.0
	for i in BRISTLES:
		var share := float(i) / (BRISTLES - 1) - 0.5
		var tuft := AnimatableBody3D.new()
		tuft.sync_to_physics = false
		tuft.collision_layer = Build.SOLID
		var top := 0.50 * _big
		tuft.position = Vector3(share * across, top + 0.4, 0.55 - 2.6 * share * share * 4.0 * 0.45)
		add_child(tuft)
		# The gutter of the tongue is higher at the sides.
		var long := top + 0.4 - 0.28 - 0.62 * pow(absf(share) * 2.0, 2.0) - 1.1 * pow(absf(share) * 2.0, 6.0)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 9:
			var turn := TAU * k / 8.0
			var out := 0.0 if k == 8 else 0.24
			var from := Vector3(cos(turn) * out * 1.3, 0, sin(turn) * out)
			var to := Vector3(cos(turn) * out * 1.1 + dice.randf_range(-0.06, 0.06), -long + dice.randf_range(0.0, 0.45) * float(k < 8), sin(turn) * out * 0.8)
			_hair(tool, from, to, 0.17, 0.05, HAIR.srgb_to_linear() * dice.randf_range(0.75, 1.25))
		tool.generate_normals()
		Build.mesh(tuft, tool.commit(), Vector3.ZERO, paint)
		var shape := CapsuleShape3D.new()
		shape.radius = 0.36
		shape.height = long
		Build.collision(tuft, shape, Vector3(0, -long / 2.0, 0))
		tuft.set_meta("home", tuft.position)
		_tufts.append(tuft)


static func _hair(tool: SurfaceTool, from: Vector3, to: Vector3, thick: float, thin: float, color: Color) -> void:
	color.a = 1.0
	for s in 6:
		var a := TAU * s / 6.0
		var b := TAU * (s + 1) / 6.0
		var p := from + Vector3(cos(a), 0, sin(a)) * thick
		var q := from + Vector3(cos(b), 0, sin(b)) * thick
		var u := to + Vector3(cos(a), 0, sin(a)) * thin
		var v := to + Vector3(cos(b), 0, sin(b)) * thin
		for at: Vector3 in [p, q, v, p, v, u, u, v, to + Vector3.DOWN * 0.12]:
			tool.set_color(color)
			tool.add_vertex(at)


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
	for i in _tufts.size():
		var tuft := _tufts[i]
		var home: Vector3 = tuft.get_meta("home")
		# They lean the way the air goes, and wander side to side between breaths.
		tuft.position = home + Vector3(0.50 * sin(clock * 1.15 + i * 0.75), 0, 0)
		tuft.rotation = Vector3(0.10 * maxf(air, 0.0) - 0.5 * float(air < 0.0) * sin((now - SNEEZE) / (SNEEZE_ENDS - SNEEZE) * PI), 0, 0.05 * sin(clock * 1.15 + i * 0.75 + 0.6))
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
