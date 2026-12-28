extends AnimatableBody3D
## A dead satellite whose solar panels turn like the sails of a windmill. A ball gets
## through between them. It faces along its own z, so `turn` points it down the flight
## path. `length` is how far the panels reach, `width` how wide they are at the end,
## `count` how many there are, and `seconds` a whole turn.

const THICK := 0.6
const BODY := 1.7

var _seconds := 16.0
var _start: Basis
var _time := 0.0


func setup(piece: Piece) -> void:
	sync_to_physics = false
	_seconds = piece.number("seconds", 16.0)
	var length := piece.number("length", 12.0)
	var width := piece.number("width", 4.0)
	var count := int(piece.number("count", 4))
	var panel := Build.grid_material(piece.color("3f6fd8"), true)
	var frame := Build.material(Color("e9e4d6"))
	var gold := Build.material(Color("e8b04a"), 0.2)
	var hub := Build.cylinder_mesh(BODY, 4.5)
	Build.mesh(self, hub, Vector3.ZERO, gold).rotation.x = PI / 2.0
	var middle := SphereShape3D.new()
	middle.radius = BODY + 0.3
	Build.collision(self, middle)
	Build.mesh(self, Build.cylinder_mesh(0.2, 3.0), Vector3(0, 0, 3.5), frame).rotation.x = PI / 2.0
	Build.mesh(self, Build.sphere_mesh(0.5), Vector3(0, 0, 5.0), Build.material(Color("ff5a4e"), 1.5))
	for i in count:
		var arm := Basis(Vector3.BACK, TAU * i / count)
		var reach := length - BODY
		var out := Vector3(0, BODY + reach / 2.0, 0)
		var solid := Build.collision(self, Build.box_shape(Vector3(width, reach, THICK)))
		solid.transform = Transform3D(arm, arm * out)
		var face := Build.mesh(self, Build.box_mesh(Vector3(width, reach, THICK)), Vector3.ZERO, panel)
		face.transform = solid.transform
		var spine := Build.mesh(self, Build.box_mesh(Vector3(0.35, reach, THICK + 0.3)), Vector3.ZERO, frame)
		spine.transform = solid.transform


func _ready() -> void:
	_start = basis


func _physics_process(delta: float) -> void:
	_time += delta
	basis = _start * Basis(Vector3.BACK, TAU * _time / _seconds)
