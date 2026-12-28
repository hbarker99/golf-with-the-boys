extends Node3D
## A pipe in the wall that fires balls further up the road. Steam builds up in it for
## `build` seconds, shown on its dial, and then it goes off by itself and starts again.
## The more steam there is when a ball rolls in, the further along it comes out.
##
## `at` is the middle of its mouth, and balls go in along its own negative z. `exits` is
## [x, y, z, direction in degrees, speed, how full it has to be], the nearest one first.
## `line` has the points the pipe runs along, only to look at.

const TRIP := 1.3
const BLOW := 1.4

var _course: Course
var _build := 10.0
var _exits: Array = []
var _time := 0.0
var _inside: Array[Dictionary] = []
var _needle: Node3D
var _steam: Array[CPUParticles3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_build = piece.number("build", 10.0)
	_exits = piece.data.get("exits", [])
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	var copper := Color("b0603a")
	var flat := Basis(Vector3.RIGHT, PI / 2.0)
	bones.mesh(self, Build.cylinder_mesh(1.7, 1.2), Transform3D(flat, Vector3(0, 0, -0.75)), copper, "metal")
	bones.mesh(self, Build.cylinder_mesh(1.4, 0.1), Transform3D(flat, Vector3(0, 0, -0.12)), bones.BLACK, "plain")
	var area := Build.area(self, Vector3(0, -0.1, 0.0), Build.box_shape(Vector3(2.4, 2.6, 1.0)))
	area.body_entered.connect(_on_body_entered)
	var line: Array = piece.data.get("line", [])
	var back := piece.transform.affine_inverse()
	for i in line.size() - 1:
		var a := back * Piece.to_vector(line[i], Vector3.ZERO)
		var b := back * Piece.to_vector(line[i + 1], Vector3.ZERO)
		bones.rod(self, a, b, 1.0, copper, "metal")
		bones.ball(self, b, 1.12, copper.darkened(0.25), "metal")
	for exit: Array in _exits:
		var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(exit[3]))
		var mouth := Vector3(exit[0], exit[1], exit[2])
		bones.rod(self, back * (mouth - way * 1.8 + Vector3.UP * 0.5), back * mouth, 0.8, copper, "metal")
		bones.rod(self, back * mouth, back * (mouth + way * 0.06), 0.65, bones.BLACK, "plain")
		_steam.append(_puffs(back * mouth, back.basis * way))
	_dial(bones)


func _puffs(at: Vector3, way: Vector3) -> CPUParticles3D:
	var made := CPUParticles3D.new()
	made.emitting = false
	made.position = at
	made.direction = way
	made.spread = 12.0
	made.gravity = Vector3.UP * 3.0
	made.initial_velocity_min = 4.0
	made.initial_velocity_max = 9.0
	made.amount = 24
	made.lifetime = 1.0
	made.mesh = Build.sphere_mesh(0.35, 6)
	made.material_override = Build.material(Color("e8dcf0"))
	made.set_meta("ps1", "plain")
	add_child(made)
	return made


func _dial(bones: RefCounted) -> void:
	var dial := Node3D.new()
	dial.position = Vector3(2.9, 3.3, 0.6)
	add_child(dial)
	bones.rod(self, dial.position, Vector3(1.0, 0.8, -0.8), 0.22, Color("8a4428"), "metal")
	var flat := Basis(Vector3.RIGHT, PI / 2.0)
	bones.mesh(dial, Build.cylinder_mesh(1.7, 0.3), Transform3D(flat, Vector3(0, 0, -0.1)), Color("c9a040"), "metal")
	bones.mesh(dial, Build.cylinder_mesh(1.45, 0.3), Transform3D(flat, Vector3(0, 0, 0.02)), Color("f0e8d8"), "plain")
	for i in 13:
		var part := i / 12.0
		var angle := lerpf(2.3, -2.3, part)
		var color := Color("50b060")
		if _exits.size() > 2 and part >= float(_exits[2][5]):
			color = Color("e02020")
		elif _exits.size() > 1 and part >= float(_exits[1][5]):
			color = Color("e0a020")
		bones.mesh(dial, Build.box_mesh(Vector3(0.3, 0.3, 0.08)), Transform3D(Basis(Vector3.BACK, angle), Vector3(-sin(angle), cos(angle), 0.0) * 1.15 + Vector3.BACK * 0.2), color, "glow")
	_needle = Node3D.new()
	_needle.position.z = 0.28
	dial.add_child(_needle)
	bones.box(_needle, Vector3(0, 0.45, 0), Vector3(0.14, 1.1, 0.06), bones.BLACK)


func full() -> float:
	return clampf(_time / _build, 0.0, 1.0)


func _on_body_entered(body: Node3D) -> void:
	if not Hazards.is_ball(body):
		return
	for each in _inside:
		if each.ball == body:
			return
	var to := 0
	for i in _exits.size():
		if full() >= float(_exits[i][5]) and _time <= _build:
			to = i
	_inside.append({"ball": body, "wait": TRIP, "to": to})
	body.visible = false
	(body as Ball).hold.call_deferred()


func _physics_process(delta: float) -> void:
	_time += delta
	if _time >= _build + BLOW:
		_time = 0.0
	var blowing := _time > _build
	for each in _steam:
		each.emitting = blowing
	var shake := 0.05 * sin(_time * 50.0) * smoothstep(0.6, 1.0, full())
	_needle.rotation.z = lerpf(2.3, -2.3, 0.0 if blowing else full()) + shake
	for each in _inside.duplicate():
		var ball: Variant = each.ball
		if not is_instance_valid(ball) or (each.wait < TRIP - 0.1 and not ball.held):
			if is_instance_valid(ball):
				ball.visible = true
			_inside.erase(each)
			continue
		each.wait -= delta
		if each.wait > 0.0:
			continue
		_inside.erase(each)
		var exit: Array = _exits[each.to]
		var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(exit[3]))
		ball.visible = true
		ball.place(Vector3(exit[0], exit[1], exit[2]) + way * 0.6)
		ball.release(way * float(exit[4]))
		_course.cannon_fired.emit(ball.global_position)


## Lets go of whatever is inside if the course is rebuilt.
func _exit_tree() -> void:
	for each in _inside:
		if is_instance_valid(each.ball):
			each.ball.visible = true
