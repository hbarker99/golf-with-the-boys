extends Node3D
## A one-way flap, like the one at the top of a pinball machine's plunger lane. Balls go
## through it towards its own -z and can't come back. `size` is how big the flap is.

var _body: StaticBody3D
var _flap: Node3D
var _size := Vector3(3.4, 1.3, 0.2)
var _open := 0.0
var _through := {}


func setup(piece: Piece) -> void:
	_size = piece.size(_size)
	_body = StaticBody3D.new()
	add_child(_body)
	Build.collision(_body, Build.box_shape(_size), Vector3.UP * _size.y / 2.0)
	_flap = Node3D.new()
	_flap.position = Vector3.UP * _size.y
	add_child(_flap)
	Build.mesh(_flap, Build.box_mesh(_size), Vector3.DOWN * _size.y / 2.0, Build.material(piece.color("5dff6a"), 0.45))


func _physics_process(delta: float) -> void:
	var pushed := false
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var place := to_local(ball.global_position)
		# Once it is through it stays through, however hard it comes back at the flap.
		if place.z < -_size.z / 2.0 - Ball.RADIUS - 0.03:
			_through[ball] = true
			_body.remove_collision_exception_with(ball)
		elif place.z > 0.5 or not _through.has(ball):
			_through.erase(ball)
			_body.add_collision_exception_with(ball)
			pushed = pushed or (absf(place.x) < _size.x / 2.0 and place.z < 1.0 and place.y < _size.y)
	_open = move_toward(_open, 1.0 if pushed else 0.0, delta * (10.0 if pushed else 3.0))
	_flap.rotation.x = _open * 1.3
