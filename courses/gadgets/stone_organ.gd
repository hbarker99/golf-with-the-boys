extends Node3D
## Stone columns that come up out of the road in a wave and sink back level with it.
## The top glows just before it comes up. Ride one, or go between them.
##
## `columns` is [x, y, z] for the floor under each and where it is in the wave, from
## 0 to 1. `period` is how long the wave takes, `up` the share of it a column is up for,
## and `tall` how high it gets.

const RADIUS := 1.08
const WARN := 0.09
## Notes that sound all right in any order.
const NOTES := [1.0, 1.125, 1.25, 1.5, 1.6875, 2.0]

var _course: Course
var _period := 7.0
var _up := 0.4
var _tall := 1.2
var _time := 0.0
var _columns: Array[Dictionary] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_period = piece.number("period", 7.0)
	_up = piece.number("up", 0.4)
	_tall = piece.number("tall", 1.2)
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	var points := PackedVector3Array()
	for i in 6:
		var corner := Vector3(RADIUS, 0, 0).rotated(Vector3.UP, TAU * i / 6.0)
		points.append(corner)
		points.append(corner + Vector3.DOWN * 3.0)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var look := Build.cylinder_mesh(RADIUS, 3.0)
	look.radial_segments = 6
	var top := Build.cylinder_mesh(RADIUS * 0.9, 0.05)
	top.radial_segments = 6
	for each: Array in piece.data.get("columns", []):
		var body := AnimatableBody3D.new()
		body.position = Vector3(each[0], each[1], each[2])
		add_child(body)
		Build.collision(body, shape)
		# Godot starts the six sides a quarter turn round from ours.
		var turn := Basis(Vector3.UP, PI / 2.0)
		bones.mesh(body, look, Transform3D(turn, Vector3.DOWN * 1.5), Color("8a7894"), "rock")
		var cap: MeshInstance3D = bones.mesh(body, top, Transform3D(turn, Vector3.UP * 0.03), Color("ffb060"), "glow")
		_columns.append({"body": body, "floor": body.position, "cap": cap, "phase": float(each[3]), "high": false})
	_move()


func _physics_process(delta: float) -> void:
	_time += delta
	_move()


func _move() -> void:
	for i in _columns.size():
		var each := _columns[i]
		var part := fposmod(_time / _period - float(each.phase), 1.0)
		var high := 0.0
		if part < _up:
			high = smoothstep(0.0, 0.12, part) * smoothstep(_up, _up - 0.12, part)
		each.body.position = each.floor + Vector3.UP * (high * (_tall + 0.12) - 0.12)
		each.cap.visible = part > 1.0 - WARN or high > 0.0
		if high > 0.5 and not each.high and is_inside_tree():
			_sing(i)
		each.high = high > 0.5


func _sing(i: int) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.global_position.distance_to(_columns[i].body.global_position) < RADIUS + 0.6:
			var game := _course.get_parent() as Sandbox
			if game:
				game.sounds.play("holed", 0.5, NOTES[i % NOTES.size()])
			return
