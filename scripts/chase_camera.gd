class_name ChaseCamera
extends Camera3D
## Sits behind the ball and rolls over with it when gravity flips.

var yaw := 0.0
var orbit := 0.0
var pitch := 22.0
var distance := 8.0

var _focus := Vector3.ZERO
var _roll := 0.0


func _ready() -> void:
	fov = 65.0
	far = 400.0


func snap_to(point: Vector3) -> void:
	_focus = point


func look(turn: Vector2, zoom: float) -> void:
	orbit = wrapf(orbit + turn.x, -180.0, 180.0)
	pitch = clampf(pitch + turn.y, -5.0, 80.0)
	distance = clampf(distance * (1.0 + zoom), 3.0, 40.0)


func follow(point: Vector3, ball_up: Vector3, delta: float) -> void:
	_focus = _focus.lerp(point, 1.0 - exp(-14.0 * delta))
	var flipped := ball_up.y < 0.0
	_roll = lerpf(_roll, PI if flipped else 0.0, 1.0 - exp(-5.0 * delta))
	var turn := orbit * (-1.0 if flipped else 1.0)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw + turn))
	var above := Vector3.UP.rotated(forward, _roll)
	var tilt := deg_to_rad(pitch)
	var offset := (-forward * cos(tilt) + above * sin(tilt)) * distance
	var from := _focus + above * 0.8
	var target := from + offset
	var ray := PhysicsRayQueryParameters3D.create(from, target, Build.SOLID)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		target = from + offset * maxf(0.15, (hit.position - from).length() / offset.length() - 0.05)
	var aim := from + forward * 1.5
	global_position = target
	if absf((aim - target).normalized().dot(above)) < 0.999:
		look_at(aim, above)
