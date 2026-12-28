extends AnimatableBody3D
## The winch a crew would push round, still turning slowly by itself. Going past on the
## right its bars help a ball along, and on the left they get in the way. `at` is the deck
## under its middle: `radius` to the end of the bars, `bars` how many, and `period` the
## seconds for once round. Below 0 it turns the other way.

var _course: Course
var _period := 8.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_period = piece.number("period", 8.0)
	var radius := piece.number("radius", 2.6)
	var bars := int(piece.number("bars", 4))
	var wood := Build.material(piece.color("a8602c"))
	var drum := CylinderShape3D.new()
	drum.radius = 0.8
	drum.height = 1.8
	Build.collision(self, drum, Vector3.UP * 0.9)
	Build.mesh(self, Build.cylinder_mesh(0.8, 1.8), Vector3.UP * 0.9, Build.material(Color("6b4526")))
	Build.mesh(self, Build.cylinder_mesh(1.05, 0.35), Vector3.UP * 1.95, wood)
	for i in bars:
		var turn := Basis(Vector3.UP, TAU * i / bars)
		var size := Vector3(0.3, 0.4, radius - 0.6)
		var at := turn * Vector3(0, 0.3, -(radius + 0.6) / 2.0)
		Build.collision(self, Build.box_shape(size), at).basis = turn
		Build.mesh(self, Build.box_mesh(size), at, wood).basis = turn


func _physics_process(_delta: float) -> void:
	rotation.y = TAU * _course.clock / _period
