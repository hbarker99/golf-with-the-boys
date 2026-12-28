extends Node3D
## Pushes a ball along a raised track for as long as it is on it, so that once you're in
## you always come out at the other end. `road` is the same as the track's own, from
## pier_lane.gd. It pushes with `push` until the ball does `speed`, and never slows it.
## Lights run along the middle to show which way it goes.

const SPACING := 3

var _points: Array[Vector3] = []
var _wide := 1.0
var _push := 30.0
var _speed := 13.0
var _box := AABB()
var _lights: Array[StandardMaterial3D] = []
var _time := 0.0


func setup(piece: Piece) -> void:
	_push = piece.number("push", 30.0)
	_speed = piece.number("speed", 13.0)
	for line: Array in piece.data.get("road", []):
		_points.append(Vector3(line[0], line[1], line[2]))
		_wide = line[3]
	_box = AABB(_points[0], Vector3.ZERO)
	for point in _points:
		_box = _box.expand(point)
	_box = _box.grow(1.5)
	for i in range(1, _points.size() - 1, SPACING):
		var look := Build.material(piece.color("ffd21f"), 0.3)
		_lights.append(look)
		var way := (_points[i + 1] - _points[i]).normalized()
		var arrow := Node3D.new()
		add_child(arrow)
		arrow.transform = Transform3D(Basis.looking_at(way, Vector3.UP), _points[i] + Vector3.UP * 0.03)
		for side: float in [-1.0, 1.0]:
			var bar := Build.mesh(arrow, Build.box_mesh(Vector3(_wide * 0.9, 0.02, 0.2)), Vector3(side * _wide * 0.38, 0, 0), look)
			bar.rotation.y = -side * 0.6


func _physics_process(delta: float) -> void:
	_time += delta
	for i in _lights.size():
		_lights[i].emission_energy_multiplier = 1.2 if fposmod(_time * 1.2 - i * 0.2, 1.0) < 0.3 else 0.3
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var place := to_local(ball.global_position)
		if not _box.has_point(place):
			continue
		var i := _under(place)
		if i < 0:
			continue
		var way := (global_basis * (_points[i + 1] - _points[i])).normalized()
		if ball.linear_velocity.dot(way) < _speed:
			ball.linear_velocity += way * _push * delta
		ball.unsettle()


## Which stretch of track the ball is on, or -1. A track can pass over itself, so height counts.
func _under(place: Vector3) -> int:
	for i in _points.size() - 1:
		var on := Geometry3D.get_closest_point_to_segment(place, _points[i], _points[i + 1])
		var off := place - on
		if Vector2(off.x, off.z).length() < _wide and off.y > -0.1 and off.y < 0.9:
			return i
	return -1
