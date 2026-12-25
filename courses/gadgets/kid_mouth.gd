extends Node3D
## The kid who is playing the game, leaning in with a mouth to putt into. The piece is the top
## of the hole at the bottom of the mouth, where a small `green` goes, and the kid faces its -x.
##
## The mouth chews: every `period` seconds it is shut for `shut` of them. Whatever gets in is
## swallowed, so it always ends up in the hole. Whatever hits the face falls off it.

const ROUND := 48
## The opening: how far out it is, how high its middle is, and half its width and height.
const FRONT := -5.5
const HIGH := 4.5
const HALF := Vector2(3.1, 2.8)
## The middle of the head, and its half sizes.
const HEAD := Vector3(3.4, 7.6, 0)
const SKULL := Vector3(10.0, 11.5, 8.8)
const SKIN := Color("f2b48c")
const CHEW := 0.35

var _course: Course
var _period := 4.2
var _shut := 1.4
var _upper: AnimatableBody3D
var _lower: AnimatableBody3D
var _folds: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _eaten := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_period = piece.number("period", _period)
	_shut = piece.number("shut", _shut)
	_build_head()
	_build_inside()
	_build_face()
	_upper = _jaw(true)
	_lower = _jaw(false)
	_chew()


## The edge of the opening. `out` makes it bigger, in metres.
func _lip(i: int, x: float, out := 0.0, drop := 0.0) -> Vector3:
	var turn := TAU * i / ROUND
	return Vector3(x, HIGH - drop + cos(turn) * (HALF.y + out), sin(turn) * (HALF.x + out))


## From the lips out over the cheeks and round to the back of the head.
func _build_head() -> void:
	var rings: Array[PackedVector3Array] = []
	var start := PackedVector3Array()
	for i in ROUND + 1:
		start.append(_lip(i, FRONT, 0.3))
	rings.append(start)
	for r in range(1, 17):
		var row := PackedVector3Array()
		for i in ROUND + 1:
			# Each line runs over the skull, from the lips to the very back.
			var from := (start[i] - HEAD) / SKULL
			var way := from.normalized().slerp(Vector3(0.9998, 0.02, 0), r / 16.0)
			row.append(HEAD + way * SKULL)
		rings.append(row)
	_skin(rings, SKIN, true)


## A bowl round the hole with walls up to the roof of the mouth, open at the front, and a
## short way in that slopes down.
func _build_inside() -> void:
	var rings: Array[PackedVector3Array] = []
	for level: Array in [[1.7, 0.0], [2.6, 0.45], [3.7, 1.05], [4.7, 1.55], [4.7, 7.2], [3.4, 8.8], [0.1, 9.4]]:
		var row := PackedVector3Array()
		for i in ROUND + 1:
			var turn := TAU * i / ROUND
			row.append(Vector3(-cos(turn) * level[0], level[1], sin(turn) * level[0]))
		rings.append(row)
	var throat: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for i in ROUND + 1:
		throat[0].append(_lip(i, FRONT))
		# In as far as the round wall of the mouth.
		var end := _lip(i, 0.0, 0.0, 0.15)
		end.x = -sqrt(4.7 * 4.7 - end.z * end.z) + 0.1
		throat[1].append(end)
	_skin(throat, Color("c23a50"), true)
	_skin(rings, Color("a82840"), true, func(at: Vector3) -> bool:
		return at.x < 0.0 and at.y > 1.55 and Vector2(at.z / HALF.x, (at.y - HIGH + 0.15) / HALF.y).length() < 1.0)
	# The tongue is only paint, so nothing catches on it.
	var tongue := Build.mesh(self, Build.sphere_mesh(1.0, 20), Vector3(-3.1, 1.12, 0), Build.material(Color("ff7a96"), 0.15))
	tongue.scale = Vector3(2.0, 0.22, 1.7)
	tongue.rotation.z = -0.42


func _skin(rings: Array[PackedVector3Array], color: Color, solid: bool, hole := Callable()) -> void:
	var faces := PackedVector3Array()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Fine enough for the hole in it to have a tidy edge.
	var steps := 24 if hole.is_valid() else 1
	for r in rings.size() - 1:
		for s in steps:
			var a := float(s) / steps
			var b := float(s + 1) / steps
			for i in ROUND:
				var p := rings[r][i].lerp(rings[r + 1][i], a)
				var q := rings[r][i + 1].lerp(rings[r + 1][i + 1], a)
				var u := rings[r][i].lerp(rings[r + 1][i], b)
				var v := rings[r][i + 1].lerp(rings[r + 1][i + 1], b)
				if hole.is_valid() and hole.call((p + q + u + v) / 4.0):
					continue
				for at: Vector3 in [p, v, u, p, q, v]:
					faces.append(at)
					tool.add_vertex(at)
	tool.index()
	tool.generate_normals()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = 0.18
	Build.mesh(self, tool.commit(), Vector3.ZERO, paint)
	if solid:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		var body := StaticBody3D.new()
		body.collision_layer = Build.SOLID
		add_child(body)
		Build.collision(body, shape)


## Everything here is only to look at.
func _build_face() -> void:
	var lips := Build.material(Color("ff3f5e"), 0.35)
	for i in ROUND:
		var a := _lip(i, FRONT, 0.3)
		var b := _lip(i + 1, FRONT, 0.3)
		var bit := Build.mesh(self, Build.cylinder_mesh(0.42, a.distance_to(b) + 0.2), (a + b) / 2.0, lips)
		bit.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	for side: float in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.position = Vector3(-4.0, 11.6, side * 3.3)
		add_child(eye)
		Build.mesh(eye, Build.sphere_mesh(2.1, 24), Vector3.ZERO, Build.material(Color.WHITE, 0.25))
		var look := Node3D.new()
		eye.add_child(look)
		Build.mesh(look, Build.sphere_mesh(1.0, 18), Vector3(0, 0, -1.3), Build.material(Color("4a9a5a"), 0.2))
		Build.mesh(look, Build.sphere_mesh(0.55, 14), Vector3(0, 0, -1.95), Build.material(Color("101018")))
		_pupils.append(look)
		var brow := Build.mesh(self, Build.box_mesh(Vector3(0.9, 0.8, 3.6)), Vector3(-5.3, 14.6, side * 3.4), Build.material(Color("6a3a1c")))
		brow.rotation.x = side * -0.16
		Build.mesh(self, Build.sphere_mesh(1.7, 16), Vector3(3.4, 8.0, side * 9.0), Build.material(SKIN, 0.1))
		for k in 5:
			Build.mesh(self, Build.sphere_mesh(1.5, 12), Vector3(0.5 + k * 1.7, 13.0 - k * 0.7, side * (7.3 + 0.5 * sin(k * 2.0))), Build.material(Color("6a3a1c")))
	Build.mesh(self, Build.sphere_mesh(1.2, 18), Vector3(-6.6, 9.0, 0), Build.material(Color("f09a78"), 0.12))
	var cap := Build.mesh(self, Build.sphere_mesh(1.0, 28), Vector3(4.2, 14.4, 0), Build.material(Color("ff2d8a"), 0.2))
	cap.scale = Vector3(9.8, 6.2, 8.7)
	var shirt := Build.mesh(self, Build.sphere_mesh(1.0, 28), Vector3(9.0, -10.5, 0), Build.material(Color("2a6ad8"), 0.12))
	shirt.scale = Vector3(10, 8.5, 19)


## Half of the mouth, which slides out of the face to meet the other half in the middle.
func _jaw(upper: bool) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = Build.SOLID
	add_child(body)
	var side := 1.0 if upper else -1.0
	Build.collision(body, Build.box_shape(Vector3(0.7, HALF.y, HALF.x * 2.0)), Vector3(0, side * HALF.y / 2.0, 0))
	# It folds up as it opens, or it would stick out under the chin.
	var fold := Node3D.new()
	body.add_child(fold)
	_folds.append(fold)
	Build.mesh(fold, Build.box_mesh(Vector3(0.7, HALF.y, HALF.x * 2.0)), Vector3(0, side * HALF.y / 2.0, 0), Build.material(Color("ff3f5e"), 0.25))
	if upper:
		for k: float in [-1.0, 1.0]:
			Build.mesh(body, Build.box_mesh(Vector3(0.5, 1.5, 1.25)), Vector3(-0.35, 0.1, k * 0.68), Build.material(Color("fffbe8"), 0.45))
	return body


## How far shut it is, from 0 to 1.
func closed(when: float) -> float:
	var now := fposmod(when, _period)
	var open := _period - _shut
	return smoothstep(open - CHEW, open, now) * (1.0 - smoothstep(_period - CHEW, _period, now))


func _chew() -> void:
	var gap := HALF.y * (1.0 - closed(_course.clock))
	_upper.position = Vector3(FRONT + 0.4, HIGH + gap, 0)
	_lower.position = Vector3(FRONT + 0.4, HIGH - gap, 0)
	for fold in _folds:
		fold.scale.y = maxf(0.05, 1.0 - gap / HALF.y)


func _physics_process(delta: float) -> void:
	_chew()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			_eaten.erase(ball.get_instance_id())
			continue
		var at := to_local(ball.global_position)
		var flat := Vector2(at.x, at.z)
		if at.x > FRONT + 0.8 and flat.length() < 5.0 and at.y > -0.6 and at.y < 9.4:
			if not _eaten.has(ball.get_instance_id()):
				_eaten[ball.get_instance_id()] = true
				_course.announce(self, &"gulp", [ball.global_position])
			# Swallowing: down towards the hole, and slower the longer it rattles round.
			var down := Vector3(-at.x, 0, -at.z).normalized() * 9.0
			ball.linear_velocity += global_basis * (down - (global_basis.inverse() * ball.linear_velocity) * 1.4) * delta
			ball.unsettle()
		elif at.x > FRONT - 1.5 and at.y > -6.0 and absf(at.z) < 10.0:
			# Nobody gets to stop on a lip, a nose or a cap.
			if ball.linear_velocity.length() < 4.0:
				ball.linear_velocity += global_basis * Vector3(-10.0 if at.x < 3.4 else 10.0, 0, 6.0 * signf(at.z)) * delta
			ball.unsettle()


func gulp(at: Vector3) -> void:
	_course.whoosh.emit(at)


## The eyes follow whichever ball is moving.
func _process(_delta: float) -> void:
	var target := to_global(Vector3(-30, 0, 0))
	var fastest := 0.5
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if not ball.held and ball.linear_velocity.length() > fastest:
			fastest = ball.linear_velocity.length()
			target = ball.global_position
	for eye in _pupils:
		var way := target - eye.global_position
		way.x = minf(way.x, -absf(way.y) * 0.6 - 0.5)
		var turned := Basis.looking_at(way.normalized(), Vector3.UP)
		eye.global_basis = eye.global_basis.orthonormalized().slerp(turned, 0.12)
