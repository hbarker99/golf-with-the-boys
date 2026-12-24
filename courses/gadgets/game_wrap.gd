extends Node3D
## The edges of the screen, `wide` metres apart along its x, with an opening `size` z long in
## each. Go out of one and you come in at the other, just as fast.

var _course: Course
var _half := 42.0
var _long := 6.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_half = piece.number("wide", 84.0) / 2.0
	_long = piece.size(Vector3(1, 3, 6)).z
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color(piece.color("5dff6a"), 0.3)
	var edge := Build.material(piece.color("5dff6a"), 1.0)
	for side: float in [-1.0, 1.0]:
		Build.mesh(self, Build.box_mesh(Vector3(0.1, 3, _long)), Vector3(side * _half, 1.5, 0), glass)
		Build.mesh(self, Build.box_mesh(Vector3(0.3, 0.3, _long)), Vector3(side * _half, 3.1, 0), edge)
		for end: float in [-1.0, 1.0]:
			Build.mesh(self, Build.box_mesh(Vector3(0.3, 3.2, 0.3)), Vector3(side * _half, 1.6, end * _long / 2.0), edge)


func _physics_process(_delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		var speed := global_basis.inverse() * ball.linear_velocity
		if ball.held or absf(at.x) < _half or absf(at.x) > _half + 3.0 or absf(at.z) > _long / 2.0 + 0.3 or signf(speed.x) != signf(at.x):
			continue
		var was := ball.linear_velocity
		at.x = -signf(at.x) * (_half - 0.05)
		ball.place(to_global(at))
		ball.launch(was, was.length())
		_course.announce(self, &"blip", [ball.global_position])


func blip(at: Vector3) -> void:
	_course.whoosh.emit(at)
