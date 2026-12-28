extends Node3D
## A torture rack. It grabs any ball that rolls onto it, winds itself up and flings the
## ball roughly at `target`. `at` is the floor under its middle, and it throws towards
## its own negative z. `lob` is how fast it throws upwards, `wobble` how many degrees off
## it can be, and `short` how much too weak or strong the throw can be, as a share.

const WIND := 1.5

var _course: Course
var _target := Vector3.ZERO
var _lob := 9.0
var _wobble := 6.0
var _short := 0.1
var _held: Array[Dictionary] = []
var _roller: Node3D
var _bed: Node3D
var _kick := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_target = Piece.to_vector(piece.data.get("target"), Vector3.ZERO)
	_lob = piece.number("lob", 9.0)
	_wobble = piece.number("wobble", 6.0)
	_short = piece.number("short", 0.1)
	var size := piece.size(Vector3(4, 1.2, 4.6))
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	_bed = Node3D.new()
	add_child(_bed)
	bones.box(_bed, Vector3(0, 0.05, 0), Vector3(size.x, 0.1, size.z), bones.WOOD, "wood")
	# Only the far roller stands up. The near end is flat, so that you can roll on.
	_roller = Node3D.new()
	_roller.position = Vector3(0, 0.75, -size.z / 2.0 - 0.1)
	_bed.add_child(_roller)
	bones.rod(_roller, Vector3(-size.x / 2.0 - 0.4, 0, 0), Vector3(size.x / 2.0 + 0.4, 0, 0), 0.4, Color("6a4a32"), "wood")
	for side: float in [-1.0, 1.0]:
		var end := Vector3(side * (size.x / 2.0 + 0.5), 0, 0)
		for i in 3:
			var spoke := Vector3(0, cos(i * PI / 3.0), sin(i * PI / 3.0)) * 1.2
			bones.rod(_roller, end - spoke, end + spoke, 0.12, bones.WOOD, "wood")
	for side: float in [-1.0, 1.0]:
		bones.chain(_bed, Vector3(side * size.x * 0.3, 0.7, -size.z / 2.0), Vector3(side * size.x * 0.2, 0.25, 0.4), 0.0, 0.12)
	# Stops a ball rolling off the far end by itself.
	var stop := StaticBody3D.new()
	add_child(stop)
	Build.collision(stop, Build.box_shape(Vector3(size.x + 1.0, 1.6, 0.6)), Vector3(0, 0.8, -size.z / 2.0 - 0.3))
	var area := Build.area(self, Vector3(0, 0.7, 0), Build.box_shape(Vector3(size.x - 0.2, 1.4, size.z - 0.2)))
	area.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not Hazards.is_ball(body):
		return
	for each in _held:
		if each.ball == body:
			return
	_held.append({"ball": body, "wait": WIND})
	(body as Ball).hold.call_deferred()


func _physics_process(delta: float) -> void:
	_kick = move_toward(_kick, 0.0, delta * 2.5)
	_bed.rotation_degrees.x = -16.0 * _kick
	for each in _held.duplicate():
		var ball: Variant = each.ball
		if not is_instance_valid(ball) or (each.wait < WIND - 0.1 and not ball.held):
			_held.erase(each)
			continue
		each.wait -= delta
		var tight := 1.0 - float(each.wait) / WIND
		_roller.rotation.x += delta * 5.0 * tight
		var spot := global_transform * Vector3(sin(tight * 60.0) * 0.05 * tight, 0.4, 1.2 * tight)
		ball.global_position = ball.global_position.lerp(spot, 0.15)
		if each.wait <= 0.0:
			_held.erase(each)
			_fling(ball)


func _fling(ball: Ball) -> void:
	_kick = 1.0
	# From above the far roller, so that it doesn't catch on it.
	ball.place(global_transform * Vector3(0, 2.2, 0))
	var there := _target - ball.global_position
	var pull := Tuning.value("gravity")
	var seconds := (_lob + sqrt(maxf(0.0, _lob * _lob - 2.0 * pull * there.y))) / pull
	var flat := Vector3(there.x, 0, there.z) / seconds
	flat = flat.rotated(Vector3.UP, deg_to_rad(randf_range(-_wobble, _wobble))) * randf_range(1.0 - _short, 1.0 + _short)
	ball.release(flat + Vector3.UP * _lob)
	_course.cannon_fired.emit(global_position)
