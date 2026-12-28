extends Node3D
## A gong on the outside of the bend, right where the perfect bank shot goes. It sends a
## ball off at least as fast as it came, and can be heard all over the lair.
##
## It stands across its own x, and faces along its z. `radius` is how big it is, and `noise` how much a hit adds
## to waking the piece called `dragon`.

const GOLD := Color("f0b840")
const WOOD := Color("a03048")
## How far in front of it a ball counts as hitting it, and how gently it can touch it.
const DEEP := 0.5
const SOFT := 1.5

var _course: Course
var _dragon := ""
var _noise := 0.5
var _plate: Node3D
var _rung := 10.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_dragon = str(piece.data.get("dragon", ""))
	_noise = piece.number("noise", 0.5)
	var radius := piece.number("radius", 2.6)
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	var body := StaticBody3D.new()
	add_child(body)
	Build.collision(body, Build.box_shape(Vector3(radius * 2.0 + 1.0, 3.2, 0.5)), Vector3.UP * 1.3)
	Build.area(self, Vector3(0, 0.6, DEEP / 2.0 + 0.25), Build.box_shape(Vector3(radius * 2.0 + 0.6, 1.6, DEEP))).body_entered.connect(_on_hit)
	for side: float in [-1.0, 1.0]:
		bones.rod(self, Vector3((radius + 0.5) * side, -1, 0), Vector3((radius + 0.5) * side, radius * 2.0 + 1.6, 0), 0.32, WOOD, "wood")
	bones.rod(self, Vector3(-radius - 1.4, radius * 2.0 + 1.6, 0), Vector3(radius + 1.4, radius * 2.0 + 1.6, 0), 0.36, WOOD, "wood")
	_plate = Node3D.new()
	_plate.position.y = radius * 2.0 + 1.6
	add_child(_plate)
	var flat := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	var middle := Vector3.DOWN * (radius + 1.5)
	bones.mesh(_plate, Build.cylinder_mesh(radius, 0.36), Transform3D(flat, middle), GOLD.darkened(0.2), "metal")
	bones.mesh(_plate, Build.cylinder_mesh(radius * 0.84, 0.42), Transform3D(flat, middle), GOLD, "metal")
	bones.mesh(_plate, Build.cylinder_mesh(radius * 0.32, 0.62), Transform3D(flat, middle), GOLD.darkened(0.2), "metal")
	for side: float in [-1.0, 1.0]:
		bones.rod(_plate, Vector3.RIGHT * side * radius * 0.6, Vector3(side * radius * 0.6, -2.0, 0), 0.07, bones.IRON, "metal")


## A clean bounce: off at the angle it came in, and none of its speed lost.
func _on_hit(ball: Node3D) -> void:
	if not Hazards.is_ball(ball) or not ball is Ball:
		return
	var out := global_basis.z
	var into: float = -ball.linear_velocity.dot(out)
	if into < SOFT:
		return
	ball.launch(ball.linear_velocity + out * into * 2.0)
	if _rung < 0.4:
		return
	_course.announce(self, "ring")
	var him: Piece = _course.pieces.get(_dragon)
	if him:
		him.get_child(0).call("hear", _noise)


func ring() -> void:
	_rung = 0.0
	_course.whoosh.emit(global_position)
	_course.boom.emit(global_position, false)


func _physics_process(delta: float) -> void:
	_rung += delta
	_plate.rotation.x = 0.22 * exp(-_rung * 0.9) * sin(_rung * 7.0)
