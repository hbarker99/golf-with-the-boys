extends StaticBody3D
## A kettle that boils over and over. Its lid rattles, and then steam shoots out of the
## spout along the piece's own negative z, and pushes balls with it. `radius` and `high`
## are its size, `reach` and `wide` those of the steam, and `push` how hard it blows.
## `period` is in seconds. It rattles for `warn` of them and blows for `blow`.

const PUFFS := 16

var _course: Course
var _radius := 3.8
var _high := 9.0
var _reach := 12.0
var _wide := 8.0
var _push := 15.0
var _period := 6.0
var _warn := 1.1
var _blow := 2.0
var _lid := Node3D.new()
var _puffs: Array[MeshInstance3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_radius = piece.number("radius", _radius)
	_high = piece.number("high", _high)
	_reach = piece.number("reach", _reach)
	_wide = piece.number("wide", _wide)
	_push = piece.number("push", _push)
	_period = piece.number("period", _period)
	_warn = piece.number("warn", _warn)
	_blow = piece.number("blow", _blow)
	var shape := CylinderShape3D.new()
	shape.radius = _radius
	shape.height = _high
	Build.collision(self, shape, Vector3.UP * _high / 2.0)
	Build.mesh(self, Build.cylinder_mesh(_radius, _high, _radius * 0.72), Vector3.UP * _high / 2.0, Build.material(piece.color("fff6e0")))
	var spout := Build.mesh(self, Build.cylinder_mesh(0.9, 3.4, 0.55), Vector3(0, _high * 0.55, -_radius - 0.5), Build.material(piece.color("fff6e0")))
	spout.rotation.x = deg_to_rad(-60)
	_lid.position.y = _high
	add_child(_lid)
	Build.mesh(_lid, Build.cylinder_mesh(_radius * 0.72, 0.6, _radius * 0.55), Vector3.UP * 0.3, Build.material(Color("24384f")))
	Build.mesh(_lid, Build.sphere_mesh(0.6), Vector3.UP * 1.0, Build.material(Color("e8744f")))
	var steam := Build.material(Color(1, 1, 1, 0.42))
	for i in PUFFS:
		var puff := Build.mesh(self, Build.sphere_mesh(1.0, 12), Vector3.ZERO, steam)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.add_to_group("lamp")
		_puffs.append(puff)


func _physics_process(delta: float) -> void:
	var now := fposmod(_course.clock, _period)
	var quiet := _period - _warn - _blow
	var hot := now > quiet
	var blowing := now > quiet + _warn
	_lid.position.y = _high + (absf(sin(now * 26.0)) * (0.55 if blowing else 0.3) if hot else 0.0)
	_lid.rotation.z = sin(now * 31.0) * 0.07 if hot else 0.0
	var since := now - quiet - _warn
	for i in _puffs.size():
		var part := fposmod(since * 0.95 + float(i) / PUFFS, 1.0)
		var puff := _puffs[i]
		# Only a wisp before it goes, and nothing before the first has had time to get there.
		var started := since - part / 0.95 > -0.02
		puff.visible = (blowing and started) or (hot and not blowing and i < 3)
		if not blowing:
			part = fposmod(now * 1.4 + i / 3.0, 1.0) * 0.12
		var sway := sin(i * 2.4) * _wide * 0.4 * part
		puff.position = Vector3(sway, lerpf(_high * 0.62, 1.0, minf(1.0, part * 2.6)) + sin(i * 1.7) * 0.4, -_radius - 1.4 - part * _reach)
		puff.scale = Vector3.ONE * lerpf(0.4, 2.2, sqrt(part)) * (1.0 - 0.6 * smoothstep(0.75, 1.0, part))
	if not blowing or since < 0.25:
		return
	for node in get_tree().get_nodes_in_group("balls"):
		var ball := node as Ball
		if ball.held:
			continue
		var at := to_local(ball.global_position)
		if absf(at.x) < _wide / 2.0 and at.z < -_radius and at.z > -_radius - _reach and at.y > -0.2 and at.y < 4.0:
			ball.unsettle()
			ball.linear_velocity -= global_basis.z * _push * (1.0 - 0.45 * (-at.z - _radius) / _reach) * delta
