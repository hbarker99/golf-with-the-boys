extends Node3D
## A saucer like the ones on a pinball machine: a ball that rolls into it gets caught, the
## arrow whirls round, and then it flings the ball out who knows where. Up the table is its
## own -z. `fan` is how far to each side it can fire in degrees, `power` its middling speed
## and `radius` how big it is. A ball going faster than `skips` rolls straight over it.

var _radius := 1.3
var _fan := 55.0
var _power := 14.0
var _skips := 20.0
var _dice: RandomNumberGenerator
var _arrow: Node3D
var _look: StandardMaterial3D
var _area: Area3D
var _caught: Array[Dictionary] = []
var _leaving := {}
var _time := 0.0


func setup(piece: Piece) -> void:
	_dice = piece.course.dice
	_radius = piece.number("radius", 1.3)
	_fan = piece.number("fan", 55.0)
	_power = piece.number("power", 14.0)
	_skips = piece.number("skips", 20.0)
	_look = Build.material(piece.color("ff8a2a"), 0.5)
	Build.mesh(self, Build.cylinder_mesh(_radius + 0.25, 0.03), Vector3.UP * 0.01, _look)
	Build.mesh(self, Build.cylinder_mesh(_radius, 0.03), Vector3.UP * 0.025, Build.material(Color("120a33")))
	_arrow = Node3D.new()
	_arrow.position.y = 0.06
	add_child(_arrow)
	Build.mesh(_arrow, Build.box_mesh(Vector3(0.16, 0.03, _radius)), Vector3(0, 0, -_radius * 0.45), _look)
	for side: float in [-1.0, 1.0]:
		var bar := Build.mesh(_arrow, Build.box_mesh(Vector3(0.6, 0.03, 0.16)), Vector3(side * 0.2, 0, -_radius * 0.85), _look)
		bar.rotation.y = -side * 0.8
	_area = Build.area(self, Vector3.UP * 0.3, Build.cone_shape(_radius * 0.8, 0.6, _radius * 0.8))


func _physics_process(delta: float) -> void:
	_time += delta
	for ball in _leaving.keys():
		if not is_instance_valid(ball) or _leaving[ball] < _time:
			_leaving.erase(ball)
	for body in _area.get_overlapping_bodies():
		if body is Ball and not body.held and not _leaving.has(body) and body.linear_velocity.length() < _skips:
			_catch(body)
	_look.emission_energy_multiplier = 0.5
	if _caught.is_empty():
		_arrow.rotation.y = sin(_time * 0.8) * deg_to_rad(_fan)
		return
	_look.emission_energy_multiplier = 1.4 if fposmod(_time * 6.0, 1.0) < 0.5 else 0.3
	for shot in _caught.duplicate():
		if not is_instance_valid(shot.ball) or not shot.ball.held:
			_caught.erase(shot)
			continue
		shot.wait -= delta
		# Whirls, then stops for a moment on the way it is going to fire.
		_arrow.rotation.y = shot.turn + maxf(0.0, shot.wait - 0.35) * 14.0
		if shot.wait <= 0.0:
			_caught.erase(shot)
			_fire(shot.ball, shot.turn)


func _catch(ball: Ball) -> void:
	ball.hold()
	ball.global_position = global_transform * Vector3(0, Ball.RADIUS + 0.1, 0)
	_caught.append({"ball": ball, "wait": _dice.randf_range(0.9, 1.9), "turn": deg_to_rad(_dice.randf_range(-_fan, _fan))})


func _fire(ball: Ball, turn: float) -> void:
	_leaving[ball] = _time + 1.0
	var way := (global_basis * Vector3.FORWARD.rotated(Vector3.UP, turn)).normalized()
	ball.release((way * 0.86 + global_basis.y * 0.5) * _power * _dice.randf_range(0.75, 1.3))
