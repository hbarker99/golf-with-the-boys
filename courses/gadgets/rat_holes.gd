extends Node3D
## Holes at the foot of a wall. A ball that goes into one is dragged through by the rats
## and pushed out somewhere else. `holes` is [x, y, z] for the floor in front of each,
## and `exits` is [x, y, z, direction in degrees, speed]. Which goes where is shuffled
## for every game, and stays the same during it. Balls go into the wall along the
## holes' own `face`, a direction in degrees.

const TRIP := 2.0

var _course: Course
var _exits: Array = []
var _into := Vector3.FORWARD
var _inside: Array[Dictionary] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_exits = (piece.data.get("exits", []) as Array).duplicate()
	_into = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(piece.number("face", 0.0)))
	# Shuffled with the course's own dice.
	for i in range(_exits.size() - 1, 0, -1):
		var other := piece.course.dice.randi_range(0, i)
		var kept: Variant = _exits[i]
		_exits[i] = _exits[other]
		_exits[other] = kept
	var holes: Array = piece.data.get("holes", [])
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	for i in mini(holes.size(), _exits.size()):
		var place := Transform3D(Basis(Vector3.UP, deg_to_rad(piece.number("face", 0.0))), Piece.to_vector(holes[i], Vector3.ZERO))
		_hole(bones, place, true)
		var area := Build.area(self, Vector3.ZERO, Build.box_shape(Vector3(1.5, 1.4, 0.7)))
		area.transform = place * Transform3D(Basis(), Vector3(0, 0.7, 0.3))
		area.body_entered.connect(_on_body_entered.bind(i))
	for exit: Array in _exits:
		var place := Transform3D(Basis(Vector3.UP, deg_to_rad(exit[3])), Vector3(exit[0], exit[1], exit[2]))
		# Seen from the front, which is the way balls come out.
		_hole(bones, place.rotated_local(Vector3.UP, PI), false)


func _hole(bones: RefCounted, place: Transform3D, eyes: bool) -> void:
	var made := Node3D.new()
	made.transform = place
	add_child(made)
	bones.mesh(made, Build.cylinder_mesh(0.85, 0.1), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.75, 0.0)), bones.BLACK, "plain")
	bones.box(made, Vector3(0, 0.38, 0.0), Vector3(1.7, 0.76, 0.1), bones.BLACK)
	if eyes:
		for side: float in [-1.0, 1.0]:
			bones.ball(made, Vector3(0.2 * side, 0.6, 0.08), 0.08, Color("ff4040"), "glow")


func _on_body_entered(body: Node3D, which: int) -> void:
	if not Hazards.is_ball(body):
		return
	# Not when it only rolls past along the wall.
	var into: float = body.linear_velocity.dot(_into)
	if into < 0.5 * body.linear_velocity.length():
		return
	for each in _inside:
		if each.ball == body:
			return
	_inside.append({"ball": body, "wait": TRIP, "to": which})
	body.visible = false
	(body as Ball).hold.call_deferred()


func _physics_process(delta: float) -> void:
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
		ball.place(Vector3(exit[0], exit[1] + 0.3, exit[2]) + way * 0.9)
		ball.release(way * float(exit[4]))
		_course.whoosh.emit(ball.global_position)


## Lets go of whatever is inside if the course is rebuilt.
func _exit_tree() -> void:
	for each in _inside:
		if is_instance_valid(each.ball):
			each.ball.visible = true
