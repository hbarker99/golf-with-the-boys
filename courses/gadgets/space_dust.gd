extends Node3D
## Thin dust in space that brings a stray ball back down. It slows a ball that has been
## flying for more than `after` seconds, and more so one that is further than `radius` from
## `at`, so that the planets can catch it. A really hard putt still gets away.

const LONG_FLIGHT := 0.25

var _after := 8.0
var _radius := 100.0
var _slow := 0.6


func setup(piece: Piece) -> void:
	_after = piece.number("after", 8.0)
	_radius = piece.number("radius", 100.0)
	_slow = piece.number("slow", 0.6)


func _physics_process(delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or ball.grounded or ball.settled:
			continue
		var slow := LONG_FLIGHT if ball.adrift > _after else 0.0
		# Only on the way out, or it would never get back.
		var out := ball.global_position - global_position
		if out.length() > _radius and out.dot(ball.linear_velocity) > 0.0:
			slow += _slow
		if slow > 0.0:
			ball.linear_velocity *= exp(-slow * delta)
