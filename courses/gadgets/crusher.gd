extends Node3D
## Two spiky jaws on rams that slam together across the road and grind apart again. `at` is the
## middle of the road, `turn` faces along it, and `reach` is how far each one draws back.
## They meet every `seconds`, `late` seconds behind the clock, and leave a crack between.

const RADIUS := 2.3
const CRACK := 0.55

var _course: Course
var _reach := 4.0
var _seconds := 5.0
var _late := 0.0
var _rocks: Array[AnimatableBody3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_reach = piece.number("reach", _reach)
	_seconds = maxf(1.5, piece.number("seconds", _seconds))
	_late = piece.number("late", 0.0)
	for side: float in [-1.0, 1.0]:
		var rock := AnimatableBody3D.new()
		rock.sync_to_physics = false
		add_child(rock)
		var shape := SphereShape3D.new()
		shape.radius = RADIUS
		Build.collision(rock, shape, Vector3.UP * 1.3)
		var facing := Basis(Vector3.UP, 0.0 if side < 0.0 else PI)
		var jaw: Mesh = _course.gadget("clay_look.gd").model(_course, "crusher")
		var ram: Mesh = _course.gadget("clay_look.gd").model(_course, "ram")
		if jaw and ram:
			Build.mesh(rock, jaw, Vector3.UP * 1.3, Build.material(Color.WHITE)).basis = facing
			Build.mesh(self, ram, Vector3(side * 10.5, 1.3, 0), Build.material(Color.WHITE)).basis = facing
		else:
			Build.mesh(rock, Build.sphere_mesh(RADIUS, 24), Vector3.UP * 1.3, Build.material(Color("b5532f")))
		for i in 9:
			var way := Vector3(-side, 0, 0).rotated(Vector3.UP, (i % 3 - 1) * 0.6).rotated(Vector3.BACK, (floori(i / 3.0) - 1) * 0.5)
			var spike := Build.mesh(rock, Build.cylinder_mesh(0.28, 0.9, 0.02), Vector3.UP * 1.3 + way * (RADIUS + 0.25), Build.material(Color("ece6da")))
			spike.quaternion = Quaternion(Vector3.UP, way)
		rock.set_meta("side", side)
		_rocks.append(rock)
	_go()


func _physics_process(_delta: float) -> void:
	_go()


## Slams shut in a moment, waits, creeps apart, and shakes just before the next one.
func _go() -> void:
	var part := fposmod((_course.clock - _late) / _seconds, 1.0) * _seconds
	var open := 0.0
	if part > 0.6:
		open = smoothstep(0.6, 0.6 + _seconds * 0.35, part)
	if part > _seconds - 0.18:
		open = (_seconds - part) / 0.18
	var shake := 0.08 * sin(part * 60.0) if part > _seconds - 0.9 and part < _seconds - 0.18 else 0.0
	for rock in _rocks:
		rock.position.x = float(rock.get_meta("side")) * (RADIUS + CRACK + open * _reach) + shake
