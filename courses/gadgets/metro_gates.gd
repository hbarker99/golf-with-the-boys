extends Node3D
## A row of ticket gates across its own x, `size` being the whole row. The flaps open and
## shut by the course's clock, one step every `step` seconds, and one is always open.

const LANES := 4
## Which are shut in each step, a bit for each lane.
const TURNS: Array[int] = [0b0101, 0b1011, 0b0110, 0b1101, 0b1010, 0b0111]

var _course: Course
var _step := 1.6
var _flaps: Array[Dictionary] = []
var _kicked := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_step = piece.number("step", 1.6)
	var size := piece.size(Vector3(14, 1.6, 3.0))
	var post := 0.7
	var lane := (size.x - post * (LANES + 1)) / LANES
	for i in LANES + 1:
		Build.box(self, Vector3(-size.x / 2.0 + post / 2.0 + i * (lane + post), size.y / 2.0, 0), Vector3(post, size.y, size.z), piece.color("3a3470"))
	for i in LANES:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		add_child(body)
		body.position = Vector3(-size.x / 2.0 + post + lane / 2.0 + i * (lane + post), 0, 0)
		var shape := Build.collision(body, Build.box_shape(Vector3(lane, 1.4, 0.3)), Vector3.UP * 0.8)
		var red := Build.mesh(body, Build.box_mesh(Vector3(lane, 1.3, 0.2)), Vector3.UP * 0.8, Build.material(Color("ff3b4a"), 0.8))
		var lamp := Build.mesh(body, Build.box_mesh(Vector3(lane * 0.8, 0.02, size.z * 0.7)), Vector3.UP * 0.012, Build.material(Color("5dff6a"), 0.6))
		_flaps.append({"shape": shape, "red": red, "lamp": lamp, "x": body.position.x, "wide": lane, "shut": false})


func _physics_process(_delta: float) -> void:
	var turn := TURNS[int(floorf(_course.clock / _step)) % TURNS.size()]
	for i in LANES:
		var flap := _flaps[i]
		var shut := turn >> i & 1 == 1
		if shut == flap.shut:
			continue
		flap.shut = shut
		flap.shape.disabled = not shut
		flap.red.visible = shut
		flap.lamp.visible = not shut
		if shut:
			_snap(flap)
	

## Whoever is in the way when it shuts gets helped through.
func _snap(flap: Dictionary) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if not ball.held and absf(at.x - flap.x) < flap.wide / 2.0 and absf(at.z) < 0.5 and at.y < 1.6:
			ball.global_position = global_transform * Vector3(at.x, at.y, -0.45)
			ball.launch(global_basis * Vector3(_course.dice.randf_range(-2.0, 2.0), 1.5, -9.0))
