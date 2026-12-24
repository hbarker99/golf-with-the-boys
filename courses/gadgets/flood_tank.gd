extends Node3D
## A round glass tank with a float in it. Come to rest on the float and the tank fills up,
## lifts you to the floor above and slops you off through the way out. The float can be
## rolled up onto from any side, and rolled off again. The hatch above only opens once the
## water is up there, so there is no flying out. `at` is the middle of its floor.
##
## `radius` and `height` of the glass; `rises` is how far up the way out is. `in` and
## `out` are the directions of the two openings, in degrees, turning left from -z, and
## `gap` how wide they are. `lands` is how far from the middle it puts you.

const FLOAT := 2.7
const SKIRT := 3.2
const LIP := 0.12
## The float has a soggy mat on it that slows a ball down, in metres a second squared.
const MAT := 4.0
const FILLS := 3.2
const WAITS := 1.0
const PANELS := 40

var _course: Course
var _id := ""
var _lob: GDScript
var _radius := 7.0
var _rises := 6.0
var _out := 0.0
var _lands := 6.0
var _float: AnimatableBody3D
var _water: Node3D
var _hatch: AnimatableBody3D
var _level := 0.0
## Seconds into a fill, or below 0 when nobody is on it.
var _time := -1.0
## How long the water stays up once everyone is off, so that the hatch doesn't hit them.
var _stays := 0.0
var _aboard: Array[Ball] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_id = piece.id
	_lob = _course.gadget("lob.gd")
	_radius = piece.number("radius", 7.0)
	_rises = piece.number("rises", 6.0)
	_out = deg_to_rad(piece.number("out", 0.0))
	_lands = piece.number("lands", 6.0)
	var height := piece.number("height", 10.0)
	var gap := piece.number("gap", 5.0)
	var way_in := deg_to_rad(piece.number("in", 180.0))
	var walls := StaticBody3D.new()
	add_child(walls)
	var steel := Build.material(Color("c9d3da"))
	var brass := Build.material(Color("c8812c"))
	var glass := Build.material(Color(0.62, 0.9, 1.0, 0.14))
	var tile := Build.cylinder_mesh(_radius + 0.3, 0.5)
	Build.collision(walls, Build.cone_shape(_radius + 0.3, 0.5, _radius + 0.3), Vector3.DOWN * 0.25)
	Build.mesh(walls, tile, Vector3.DOWN * 0.25, Build.grid_material(Color("6d8fa3")))
	var wide := TAU * (_radius + 0.15) / PANELS + 0.06
	for i in PANELS:
		var angle := TAU * i / PANELS
		var spans := [[0.0, height]]
		if absf(angle_difference(angle, way_in)) * _radius < gap / 2.0:
			spans = [[4.0, height]]
		elif absf(angle_difference(angle, _out)) * _radius < gap / 2.0:
			spans = [[0.0, _rises - 0.4], [_rises + 3.6, height]]
		for span: Array in spans:
			var size := Vector3(wide, span[1] - span[0], 0.3)
			var place := Transform3D(Basis(Vector3.UP, angle), Vector3.FORWARD.rotated(Vector3.UP, angle) * (_radius + 0.15) + Vector3.UP * (span[0] + span[1]) / 2.0)
			Build.collision(walls, Build.box_shape(size)).transform = place
			Build.mesh(walls, Build.box_mesh(size), Vector3.ZERO, glass).transform = place
			if i % 5 == 0:
				Build.mesh(walls, Build.box_mesh(Vector3(0.22, size.y, 0.5)), Vector3.ZERO, steel).transform = place
	Build.collision(walls, Build.cone_shape(_radius + 0.3, 0.3, _radius + 0.3), Vector3.UP * (height + 0.15))
	Build.mesh(walls, Build.cylinder_mesh(_radius + 0.3, 0.3), Vector3.UP * (height + 0.15), glass)
	for up: float in [0.0, height]:
		var ring := TorusMesh.new()
		ring.inner_radius = _radius
		ring.outer_radius = _radius + 0.7
		Build.mesh(self, ring, Vector3.UP * (up - 0.45), brass)
	for i in 4:
		var angle := way_in + deg_to_rad(45 + 90 * i)
		var pipe := Build.mesh(self, Build.cylinder_mesh(0.4, 1.2), Vector3.FORWARD.rotated(Vector3.UP, angle) * _radius + Vector3.UP * 1.4, brass)
		pipe.rotation = Vector3(PI / 2.0, angle, 0)
	_hatch = AnimatableBody3D.new()
	_hatch.sync_to_physics = false
	_hatch.rotation.y = _out
	add_child(_hatch)
	var cover := Vector3(gap + 0.5, 4.1, 0.25)
	Build.collision(_hatch, Build.box_shape(cover), Vector3.FORWARD * (_radius - 0.2))
	Build.mesh(_hatch, Build.box_mesh(cover), Vector3.FORWARD * (_radius - 0.2), Build.material(Color(0.95, 0.55, 0.3, 0.45)))
	Build.mesh(_hatch, Build.box_mesh(Vector3(cover.x, 0.3, 0.35)), Vector3.FORWARD * (_radius - 0.2) + Vector3.DOWN * 1.9, brass)
	_water = Node3D.new()
	add_child(_water)
	Build.mesh(_water, Build.cylinder_mesh(_radius - 0.02, 1.0), Vector3.UP * 0.5, Build.material(Color(0.25, 0.7, 0.95, 0.4)))
	_float = AnimatableBody3D.new()
	_float.sync_to_physics = false
	add_child(_float)
	Build.collision(_float, Build.cone_shape(SKIRT, LIP, FLOAT), Vector3.UP * LIP / 2.0)
	Build.mesh(_float, Build.cylinder_mesh(SKIRT, LIP, FLOAT), Vector3.UP * LIP / 2.0, Build.material(Color("f2f0e6")))
	Build.mesh(_float, Build.cylinder_mesh(FLOAT - 0.3, 0.01), Vector3.UP * (LIP + 0.004), Build.material(Color("8fd06f")))
	for i in 8:
		var angle := TAU * i / 8.0
		var stripe := Build.mesh(_float, Build.box_mesh(Vector3(0.9, 0.02, 0.5)), Vector3.FORWARD.rotated(Vector3.UP, angle) * (FLOAT + SKIRT) / 2.0 + Vector3.UP * (LIP / 2.0 + 0.012), Build.material(Color("e2432f")))
		stripe.rotation = Vector3(atan(LIP / (SKIRT - FLOAT)), angle + PI, 0)


func _enter_tree() -> void:
	Water.add(_id, holds_water)


func _exit_tree() -> void:
	Water.remove(_id)


func holds_water(point: Vector3) -> bool:
	var at := to_local(point)
	return _level > 0.3 and at.y < _level - 0.2 and at.y > -0.5 and Vector2(at.x, at.z).length() < _radius


func _physics_process(delta: float) -> void:
	if _time < 0.0:
		for ball: Ball in get_tree().get_nodes_in_group("balls"):
			var at := to_local(ball.global_position)
			if ball.settled and not ball.held and Vector2(at.x, at.z).length() < FLOAT and at.y > 0.0 and at.y < LIP + 0.6 and _level < 0.01:
				_course.announce(self, &"fill")
				break
		_stays -= delta
		if _stays < 0.0:
			_level = move_toward(_level, 0.0, delta * _rises / 2.5)
	else:
		_time += delta
		_level = _rises * smoothstep(WAITS, WAITS + FILLS, _time)
		if _time > WAITS + FILLS + 0.4:
			_let_go()
	_hatch.position.y = _rises + 1.65 + 4.0 * smoothstep(_rises * 0.7, _rises, _level)
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if not ball.held and Vector2(at.x, at.z).length() < FLOAT and absf(at.y - _float.position.y - LIP) < 0.3 and ball.linear_velocity.length() > 0.3:
			ball.apply_central_force(-ball.linear_velocity.normalized() * MAT * ball.mass)
	var bob := sin(_course.clock * 2.6) * 0.05 * minf(1.0, _level)
	_float.position.y = _level + bob
	_water.visible = _level > 0.05
	_water.scale.y = maxf(0.01, _level + 0.1)
	for ball in _aboard:
		if is_instance_valid(ball) and ball.held:
			ball.global_position.y = _float.global_position.y + LIP + 0.16


func fill() -> void:
	_time = 0.0
	_aboard.clear()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if not ball.held and Vector2(at.x, at.z).length() < FLOAT + 0.1 and absf(at.y - LIP) < 0.6:
			ball.hold()
			_aboard.append(ball)
	_course.whoosh.emit(global_position)


func _let_go() -> void:
	_time = -1.0
	_stays = 2.0
	var way := Vector3.FORWARD.rotated(Vector3.UP, _out)
	for ball in _aboard:
		if is_instance_valid(ball) and ball.held:
			var to := to_global(way * _lands + Vector3.UP * (_rises + 0.17))
			ball.release(_lob.through_air(ball.global_position, to, 0.9))
	_aboard.clear()
