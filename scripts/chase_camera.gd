class_name ChaseCamera
extends Camera3D
## Sits behind the ball and rolls over with it when gravity flips. On a planet it goes
## round with the ball, and out in space it looks where the ball is heading.

var yaw := 0.0
var orbit := 0.0
var pitch := 22.0
var distance := 8.0

var _focus := Vector3.ZERO
var _roll := 0.0
## Up and straight ahead on a planet, before yaw.
var _frame := Basis.IDENTITY
var _in_space := false
## Says whether a place is inside a building. The camera comes closer rather than go in, unless
## that leaves it on top of the ball. Then it goes in, and Peek lets you see through the wall.
var indoors := Callable()
## How much of the way back it goes because of that, and whether it went in.
var _back := 1.0
var _went_in := false


func _ready() -> void:
	fov = 65.0
	far = 900.0


func snap_to(point: Vector3) -> void:
	_focus = point


func look(turn: Vector2, zoom: float) -> void:
	orbit = wrapf(orbit + turn.x, -180.0, 180.0)
	pitch = clampf(pitch + turn.y, -5.0, 80.0)
	distance = clampf(distance * (1.0 + zoom), 3.0, 40.0)


## The usual view of a ball. `level` keeps the camera the right way up on a planet.
func watch(ball: Ball, delta: float, level := false) -> void:
	if ball.planet == null or level:
		_in_space = false
		follow(ball.global_position, Vector3.UP if level else ball.up, delta)
		return
	_focus = _focus.lerp(ball.global_position, 1.0 - exp(-14.0 * delta))
	var turn := Basis(Vector3.UP, deg_to_rad(yaw + orbit))
	var speed := ball.linear_velocity.length()
	if ball.flying() and not ball.held and speed > 2.0:
		_in_space = true
		var way := ball.linear_velocity / speed
		var above := ball.up.slide(way)
		if above.length() < 0.35:
			above = _frame.y.slide(way)
		if above.length() > 0.01:
			_frame = _towards(Basis.looking_at(way, above) * turn.inverse(), 3.0 * delta)
	else:
		if _in_space:
			# Keep looking the way it came down, rather than swinging round.
			_in_space = false
			yaw = ball.yaw_of(-(_frame * turn).z) - orbit
		_frame = _towards(Planet.facing(ball.up, ball.north), 7.0 * delta)
	var view := _frame * turn
	_look_from(-view.z, view.y, delta)


func _towards(want: Basis, part: float) -> Basis:
	return Basis(_frame.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), 1.0 - exp(-part)))


## Straight to where it belongs, with no swinging round.
func settle_behind(ball: Ball) -> void:
	_focus = ball.global_position
	_in_space = false
	_frame = Planet.facing(ball.up, ball.north) if ball.planet else Basis.IDENTITY


func follow(point: Vector3, ball_up: Vector3, delta: float) -> void:
	_focus = _focus.lerp(point, 1.0 - exp(-14.0 * delta))
	var flipped := ball_up.y < 0.0
	_roll = lerpf(_roll, PI if flipped else 0.0, 1.0 - exp(-5.0 * delta))
	var turn := orbit * (-1.0 if flipped else 1.0)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw + turn))
	_look_from(forward, Vector3.UP.rotated(forward, _roll), delta)


func _look_from(forward: Vector3, above: Vector3, delta: float) -> void:
	var tilt := deg_to_rad(pitch)
	var offset := (-forward * cos(tilt) + above * sin(tilt)) * distance
	var from := _focus + above * 0.8
	var target := from + offset
	# Stay above the ground, and out of buildings. Other walls don't matter, since you can see
	# through them.
	var clear := _outdoors(from, target)
	_back = lerpf(_back, clear, 1.0 - exp(-(14.0 if clear < _back else 4.0) * delta))
	var reach := minf(_reach(from, target, above), _back)
	target = from + offset * maxf(0.15, reach)
	var aim := from + forward * 1.5
	global_position = target
	if absf((aim - target).normalized().dot(above)) < 0.999:
		look_at(aim, above)


## How much of the way back there is before the camera would be in a building.
func _outdoors(from: Vector3, to: Vector3) -> float:
	if not indoors.is_valid():
		_went_in = false
		return 1.0
	var long := from.distance_to(to)
	var steps := ceili(long / 0.3)
	# A ball right by a wall can be a little inside it, going by the map.
	var out := false
	for i in steps + 1:
		var inside: bool = indoors.call(from.lerp(to, float(i) / steps))
		if inside and out:
			var room := long * i / steps - 0.5
			_went_in = room < (3.6 if _went_in else 2.6)
			return 1.0 if _went_in else room / long
		out = out or not inside
	_went_in = false
	return 1.0


## How much of the way back there is before the camera would sink into the ground.
func _reach(from: Vector3, to: Vector3, above: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(from, to, Build.SOLID)
	var skip: Array[RID] = []
	for i in 12:
		ray.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			break
		if hit.normal.dot(above) > 0.5:
			return (hit.position - from).length() / (to - from).length() - 0.05
		skip.append(hit.rid)
	return 1.0
