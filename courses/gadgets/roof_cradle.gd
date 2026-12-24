extends AnimatableBody3D
## A window cleaner's cradle between two roofs. It waits level with the piece for `level`
## seconds, goes up and comes back, waits again, goes down and comes back, each in `trip`
## seconds and `reach` metres. `size` is its floor, and it has a rail along both z sides.

var _course: Course
var _level := 3.0
var _trip := 2.6
var _reach := 4.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_level = piece.number("level", 3.0)
	_trip = piece.number("trip", 2.6)
	_reach = piece.number("reach", 4.0)
	sync_to_physics = false
	var size := piece.size(Vector3(7.7, 0.5, 6))
	var paint := Build.material(piece.color("ffd21f"), 0.3)
	Build.collision(self, Build.box_shape(size), Vector3.DOWN * size.y / 2.0)
	Build.mesh(self, Build.box_mesh(size), Vector3.DOWN * size.y / 2.0, paint)
	for side: float in [-1.0, 1.0]:
		var rail := Vector3(0, 0.5, side * (size.z / 2.0 - 0.1))
		Build.collision(self, Build.box_shape(Vector3(size.x, 1.0, 0.2)), rail)
		Build.mesh(self, Build.box_mesh(Vector3(size.x, 1.0, 0.2)), rail, paint)
		for end: float in [-1.0, 1.0]:
			Build.mesh(self, Build.cylinder_mesh(0.05, 16.0), Vector3(end * (size.x / 2.0 - 0.2), 8.0, side * (size.z / 2.0 - 0.1)), Build.material(Color("d8d0f0")))
	# The window cleaner, leaning on the rail and no help at all.
	var where := Vector3(-size.x / 4.0, 0, -size.z / 2.0 + 0.9)
	Build.collision(self, Build.cone_shape(0.5, 1.8, 0.5), where + Vector3.UP * 0.9)
	Build.mesh(self, Build.cylinder_mesh(0.5, 1.5, 0.4), where + Vector3.UP * 0.75, Build.material(Color("2f8cff"), 0.3))
	Build.mesh(self, Build.sphere_mesh(0.45, 14), where + Vector3.UP * 1.9, Build.material(Color("ffb0d8"), 0.2))
	Build.mesh(self, Build.cylinder_mesh(0.48, 0.3), where + Vector3.UP * 2.25, Build.material(Color("ffd21f"), 0.6))
	_move()


func beat() -> float:
	return fposmod(_course.clock, 2.0 * (_level + _trip))


func _move() -> void:
	var now := beat()
	var side := 1.0
	if now > _level + _trip:
		now -= _level + _trip
		side = -1.0
	position.y = side * _reach * pow(sin(PI * clampf((now - _level) / _trip, 0.0, 1.0)), 2.0)


func _physics_process(_delta: float) -> void:
	_move()
