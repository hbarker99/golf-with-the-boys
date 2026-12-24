extends Node3D
## Glowing jellyfish that drift about a field and bounce balls off, like the bumpers on a
## pinball table, and smoking vents that blow every so often and push everything near them
## away, jellyfish and balls alike.
##
## `jellies` has a line for each: [x, y, z, how far it drifts in x, in z, radius, seconds
## for one lap, color], with y the ground under it. `vents` too: [x, y, z, push x, push z,
## reach, every how many seconds, where in that it starts], x and z of the push being how
## hard it blows that way. It rumbles for a moment first. `leaves` is the chance that this
## is a game where they all turn the same color, swim up and leave the field empty a while.

const RUMBLE := 2.0
const BLOW := 1.4
const TALL := 1.7
## How far a vent moves a jellyfish, and how long that takes to come right again.
const SHOVED := 4.5
const BACK := 7.0
const AWAY := 45.0


class Jelly extends AnimatableBody3D:
	var bell: Node3D
	var paint: StandardMaterial3D
	var _hit := 1.0

	func bump() -> void:
		_hit = 0.0

	func _physics_process(delta: float) -> void:
		_hit = minf(1.0, _hit + delta * 1.8)

	## Squashed when it has just been hit, and otherwise always slowly swimming.
	func pulse(time: float) -> void:
		var squash := sin(_hit * PI * 3.0) * (1.0 - _hit) * 0.3 + sin(time * 2.1) * 0.05
		bell.scale = Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash)


var _course: Course
var _lines: Array = []
var _vents: Array = []
var _jellies: Array[Jelly] = []
var _smoke: Array[CPUParticles3D] = []
var _mouths: Array[StandardMaterial3D] = []
var _leaves_at := INF


func setup(piece: Piece) -> void:
	_course = piece.course
	_lines = piece.data.get("jellies", [])
	_vents = piece.data.get("vents", [])
	if _course.happens(piece.id + "-leaves", piece.number("leaves", 0.0)):
		_leaves_at = _course.dice.randf_range(50.0, 160.0)
	for line: Array in _lines:
		_jellies.append(_make(float(line[5]), Color(line[7])))
	for vent: Array in _vents:
		_build_vent(vent)
	_move(0.0)


func _make(radius: float, color: Color) -> Jelly:
	var made := Jelly.new()
	made.sync_to_physics = false
	made.add_to_group("bumpers")
	add_child(made)
	# Upright sides as high as a rolling ball could ever hit, and round on top.
	var skirt := CylinderShape3D.new()
	skirt.radius = radius
	skirt.height = TALL
	Build.collision(made, skirt, Vector3.UP * TALL / 2.0)
	var dome := SphereShape3D.new()
	dome.radius = radius
	Build.collision(made, dome, Vector3.UP * TALL)
	made.paint = Build.material(color, 0.55).duplicate()
	made.bell = Node3D.new()
	made.bell.position.y = TALL
	made.add_child(made.bell)
	var cap := SphereMesh.new()
	cap.radius = radius
	cap.height = radius
	cap.is_hemisphere = true
	Build.mesh(made.bell, cap, Vector3.ZERO, made.paint)
	Build.mesh(made.bell, Build.cylinder_mesh(radius, 0.35), Vector3.DOWN * 0.17, made.paint)
	for i in 10:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 10.0)
		Build.mesh(made.bell, Build.cylinder_mesh(0.05, TALL - 0.35, 0.13), way * radius * 0.9 + Vector3.DOWN * (TALL + 0.3) / 2.0, made.paint)
	return made


func _build_vent(vent: Array) -> void:
	var at := Vector3(vent[0], vent[1], vent[2])
	var rock := Build.material(Color("3a3244"))
	var body := StaticBody3D.new()
	body.position = at
	add_child(body)
	Build.collision(body, Build.cone_shape(1.9, 6.0, 0.9), Vector3.UP * 3.0)
	Build.mesh(body, Build.cylinder_mesh(1.9, 6.0, 0.9), Vector3.UP * 3.0, rock)
	var glow: StandardMaterial3D = Build.material(Color("ff8a3c"), 0.3).duplicate()
	Build.mesh(body, Build.cylinder_mesh(0.75, 0.1), Vector3.UP * 6.0, glow)
	# Where it blows from: a crack low down on the side of the field.
	var way := Vector3(vent[3], 0, vent[4]).normalized()
	Build.mesh(body, Build.sphere_mesh(0.8), Vector3.UP * 0.9 + way * 1.25, glow)
	_mouths.append(glow)
	var smoke := CPUParticles3D.new()
	smoke.mesh = Build.sphere_mesh(0.45, 8)
	smoke.material_override = Build.material(Color("8f86a8"))
	smoke.amount = 60
	smoke.lifetime = 1.3
	smoke.direction = way
	smoke.spread = 24.0
	smoke.gravity = Vector3.UP * 1.5
	smoke.initial_velocity_min = float(vent[5]) * 0.5
	smoke.initial_velocity_max = float(vent[5])
	smoke.scale_amount_min = 0.4
	smoke.emitting = false
	smoke.position = Vector3.UP * 0.9 + way * 1.4
	body.add_child(smoke)
	_smoke.append(smoke)


## Seconds since a vent last started to blow. Below 0 it is still rumbling, or quiet.
func _since(vent: Array, time: float) -> float:
	return fposmod(time + float(vent[7]) * float(vent[6]), float(vent[6])) - RUMBLE


func _physics_process(_delta: float) -> void:
	var time := _course.clock
	_move(time)
	for i in _vents.size():
		var vent: Array = _vents[i]
		var since := _since(vent, time)
		var on := since >= 0.0 and since < BLOW
		_smoke[i].emitting = on
		_mouths[i].emission_energy_multiplier = 3.0 if on else (0.4 + 1.6 * absf(sin(time * 18.0)) if since < 0.0 else 0.3)
		if not on:
			continue
		var from := Vector3(vent[0], vent[1], vent[2])
		for ball: Ball in get_tree().get_nodes_in_group("balls"):
			var share := _share(vent, ball.global_position - from)
			if share > 0.0 and not ball.held:
				ball.unsettle()
				ball.apply_central_force(Vector3(vent[3], 0, vent[4]) * share * ball.mass)


## How much of a vent's blast gets to a place, from 0 to 1. It spreads out in front of it.
func _share(vent: Array, off: Vector3) -> float:
	var way := Vector3(vent[3], 0, vent[4]).normalized()
	var ahead := off.dot(way)
	var reach := float(vent[5])
	if ahead < 0.0 or ahead > reach or absf(off.y) > 5.0 or off.slide(way).slide(Vector3.UP).length() > 1.8 + ahead * 0.4:
		return 0.0
	return 1.0 - 0.7 * ahead / reach


func _move(time: float) -> void:
	var gone := smoothstep(_leaves_at, _leaves_at + 7.0, time) * (1.0 - smoothstep(_leaves_at + AWAY, _leaves_at + AWAY + 7.0, time))
	var same := time > _leaves_at - 4.0 and time < _leaves_at + AWAY + 7.0
	for i in _jellies.size():
		var line: Array = _lines[i]
		var turn := TAU * (time / float(line[6]) + i * 0.37)
		var at := Vector3(line[0], line[1], line[2]) + Vector3(sin(turn) * float(line[3]), 0, sin(turn * 2.0 + i) * float(line[4]))
		for vent: Array in _vents:
			var since := _since(vent, time)
			if since > 0.0 and since < BACK:
				var share := _share(vent, at - Vector3(vent[0], vent[1], vent[2]))
				at += Vector3(vent[3], 0, vent[4]).normalized() * SHOVED * share * smoothstep(0.0, 1.2, since) * (1.0 - smoothstep(2.0, BACK, since))
		at.y += gone * 26.0
		var jelly := _jellies[i]
		jelly.position = at
		jelly.pulse(time + i * 1.7)
		var color := Color("ff4a3d") if same else Color(line[7])
		jelly.paint.albedo_color = color
		jelly.paint.emission = color
