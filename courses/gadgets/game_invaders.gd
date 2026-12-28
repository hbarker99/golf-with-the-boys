extends Node3D
## Invaders, marching side to side across the lane (their z) in `steps` jerky steps, and a
## stride closer (+x) after every shot, for up to `most` strides. Then they go back to where
## they began. Hit one at more than `need` metres a second and it's gone for the hole.

const SHAPES := [["..#..#..", ".######.", "##.##.##", "########", ".#.##.#.", "#......#"], [".#....#.", "..####..", ".######.", "##.##.##", "########", "#.#..#.#"]]
const CELL := 0.42
const HALF := Vector3(1.0, 1.3, 1.7)

var _course: Course
var _march := 5.0
var _period := 6.0
var _stride := 3.0
var _most := 6
var _need := 7.0
var _taken := 0
var _counted := -9.0
var _still := {}
var _all: Array[AnimatableBody3D] = []
var _homes: Array[Vector3] = []
var _x := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_march = piece.number("march", 5.0)
	_period = piece.number("period", 6.0)
	_stride = piece.number("stride", 3.0)
	_most = int(piece.number("most", 6))
	_need = piece.number("need", 7.0)
	var paints := ["5dff6a", "ffd21f", "ff4fa0"]
	var places: Array = piece.data.get("places", [[0, 0]])
	for i in places.size():
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = Build.SOLID
		add_child(body)
		Build.collision(body, Build.box_shape(HALF * 2.0), Vector3.UP * HALF.y)
		var look := Build.material(Color(paints[i % 3]), 0.6)
		var shape: Array = SHAPES[i % 2]
		for row in shape.size():
			for col in 8:
				if shape[row][col] == "#":
					Build.mesh(body, Build.box_mesh(Vector3(CELL * 1.8, CELL, CELL)), Vector3(0, (5.5 - row) * CELL, (col - 3.5) * CELL), look)
		_homes.append(Vector3(places[i][0], 0, places[i][1]))
		_all.append(body)
	_go()


## Where the march is by now: 8 jerky steps over and 8 back.
func _go() -> void:
	var beat := fposmod(_course.clock / _period, 1.0) * 16.0
	var step := floorf(beat) + smoothstep(0.0, 0.45, beat - floorf(beat))
	var over := (step if step <= 8.0 else 16.0 - step) / 8.0 - 0.5
	for i in _all.size():
		if is_instance_valid(_all[i]):
			_all[i].position = _homes[i] + Vector3(_x, 0, over * _march)


func _physics_process(delta: float) -> void:
	_x = move_toward(_x, _taken * _stride, delta * 8.0)
	_go()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var speed := ball.linear_velocity.length()
		if _still.get(ball.get_instance_id(), false) and speed > 1.0 and _course.clock > _counted + 1.5:
			_counted = _course.clock
			_course.announce(self, &"advance", [(_taken + 1) % (_most + 1)])
		_still[ball.get_instance_id()] = ball.settled
		if speed < _need:
			continue
		for i in _all.size():
			var body := _all[i]
			if not is_instance_valid(body) or body.collision_layer == 0:
				continue
			var ahead := body.to_local(ball.global_position + ball.linear_velocity * delta * 2.0) - Vector3.UP * HALF.y
			if absf(ahead.x) < HALF.x + 0.2 and absf(ahead.y) < HALF.y + 0.2 and absf(ahead.z) < HALF.z + 0.2:
				_course.announce(self, &"pop", [i])
				# It goes down fighting: the ball is slowed and knocked off its line.
				var turn := clampf((ahead.z) / HALF.z, -1.0, 1.0) * 0.5 * signf(-ball.linear_velocity.x)
				ball.linear_velocity = ball.linear_velocity.rotated(Vector3.UP, turn) * 0.6
				break


func advance(to: int) -> void:
	_taken = to


func pop(i: int) -> void:
	var body := _all[i]
	body.collision_layer = 0
	_course.boom.emit(body.global_position, false)
	for bit in body.get_children():
		if bit is MeshInstance3D:
			var tween := bit.create_tween().set_parallel()
			tween.tween_property(bit, "position", bit.position * Vector3(1, 1.8, 2.2) + Vector3(0, 0.6, 0), 0.4)
			tween.tween_property(bit, "scale", Vector3.ONE * 0.01, 0.45)
	body.create_tween().tween_callback(body.queue_free).set_delay(0.6)
