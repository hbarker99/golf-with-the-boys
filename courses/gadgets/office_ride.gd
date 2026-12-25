extends Node3D
## Carries everyone from one hole of the office to the next. The balls hop back out of the
## hole, get on, go along `route`, and it all goes dark until they are over the next tee.
##
## `route` and `come` are [x, y, z] points in the course that are gone through smoothly, so
## put the piece at 0, 0, 0. `cup` is the top of the hole. `kind` is one of these:
##   beads  the balls go down (or up) one after another, with nothing to sit in. `line`
##          draws what they are on: "cable", "pipe" (seen from inside) or "" for nothing.
##   cart   something on wheels comes along `come` and drives off along `route`
##   plane  the same, but it flies, and leans into the bends
## `seconds` is how long the way there takes. `eye` is where the camera is, either as [x, y, z]
## from the balls or as [how far behind, how high]. `look` is where it stands at the hole,
## from the hole. `doors` is [x, y, z, wide, high]: two doors that open for it and close
## behind it. `to` is the next course, `tee` its tee and `above` where the camera comes out
## there.

signal arrived

## The inside of an old waste pipe. UV is round it and metres along it.
const PIPE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p, float round_it) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = vec2(mod(i.x, round_it), i.y);
	vec2 b = vec2(mod(i.x + 1.0, round_it), i.y);
	return mix(mix(hash(a), hash(b), f.x), mix(hash(a + vec2(0.0, 1.0)), hash(b + vec2(0.0, 1.0)), f.x), f.y);
}
void fragment() {
	float along = UV.y;
	float turn = UV.x;
	float joint = abs(fract(along / 5.0) - 0.5) * 5.0;
	float seam = 1.0 - smoothstep(0.18, 0.3, joint);
	float lumps = noise(vec2(turn * 9.0, along * 0.7), 9.0) * 0.65 + noise(vec2(turn * 26.0, along * 2.3), 26.0) * 0.35;
	float gunk = smoothstep(0.56, 0.66, lumps + 0.16 * (1.0 - smoothstep(0.2, 1.3, joint)));
	// The water winds its way round on the way down.
	float place = fract(turn + along * 0.035);
	float edge = 0.17 + 0.03 * sin(along * 1.7 + TIME * 3.0);
	float water = 1.0 - smoothstep(edge - 0.02, edge, abs(place - 0.5));
	float ripple = noise(vec2(turn * 30.0, along * 1.1 - TIME * 13.0), 30.0);
	float far = length(VERTEX);
	float lamp = 1.25 / (1.0 + far * 0.035 + far * far * 0.0035);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float bump = noise(vec2(turn * 40.0, along * 5.0), 40.0);
	vec3 metal = mix(vec3(0.36, 0.55, 0.58), vec3(0.55, 0.74, 0.74), bump * 0.6 + 0.2);
	metal = mix(metal, vec3(0.62, 0.42, 0.26), smoothstep(0.55, 0.8, noise(vec2(turn * 12.0, along * 1.4 + 40.0), 12.0)) * 0.6);
	metal = mix(metal, vec3(0.86, 0.66, 0.36) * (0.8 + 0.3 * bump), seam);
	vec3 paint = mix(metal, mix(vec3(0.26, 0.38, 0.16), vec3(0.46, 0.56, 0.2), bump), gunk);
	paint = mix(paint, vec3(0.42, 0.78, 0.86) + 0.35 * smoothstep(0.62, 0.8, ripple), water * 0.82);
	// A wet shine that slides along with you.
	float shine = pow(1.0 - abs(fract(turn * 2.0 + 0.12 * sin(along * 0.9)) - 0.5) * 2.0, 14.0) * (1.0 - gunk * 0.5);
	float groove = 1.0 - 0.45 * smoothstep(0.3, 0.36, joint) * (1.0 - smoothstep(0.36, 0.6, joint));
	ALBEDO = mix(vec3(0.02, 0.05, 0.06), paint * (0.72 + 0.4 * facing) * groove + shine * 0.3, clamp(lamp, 0.0, 1.0));
}
"""

const HOP := 0.55
const OUT := 0.35
const GO := 1.6
const EVERY := 0.2
const DARK := 0.45
const REST := 1.25

var to := ""

var _course: Course
var _kind := "cart"
var _drawn := ""
var _cup := Vector3.ZERO
var _way := Curve3D.new()
var _come := Curve3D.new()
var _seconds := 6.0
var _eye: Array = [9.0, 4.0]
var _look_from := Vector3(4.4, 3.8, 6.2)
var _tee := Vector3.ZERO
var _above := Vector3.ZERO
var _cart := Node3D.new()
var _doors: Array[Node3D] = []
var _door_wide := 0.0
var _colors: Array[Color] = []
var _balls: Array[MeshInstance3D] = []
var _camera: Camera3D
var _first := Transform3D.IDENTITY
var _first_fov := 65.0
var _time := 0.0
var _night: MeshInstance3D
static var _pipe: ShaderMaterial
## What is only there during a ride.
var _made: Array[Node] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	to = str(piece.data.get("to", ""))
	_kind = str(piece.data.get("kind", _kind))
	_drawn = str(piece.data.get("line", ""))
	_seconds = piece.number("seconds", _seconds)
	_eye = piece.data.get("eye", _eye)
	_cup = _place(piece.data.get("cup", [0, 0, 0]))
	_look_from = _place(piece.data.get("look", [4.4, 3.8, 6.2]))
	_tee = _place(piece.data.get("tee", [0, 0, 0]))
	_above = _place(piece.data.get("above", [_tee.x + 3.0, _tee.y + 11.0, _tee.z + 9.0]))
	_way = _curve(piece.data.get("route", [[0, 0, 0], [0, 0, -10]]))
	_come = _curve(piece.data.get("come", []))
	add_to_group("ride")
	add_child(_cart)
	_cart.visible = false
	if _kind != "beads":
		_plain_cart()
	if piece.data.has("doors"):
		var where: Array = piece.data.doors
		_door_wide = float(where[3]) / 2.0
		for side: float in [-1.0, 1.0]:
			var door := Node3D.new()
			door.position = _place(where) + Vector3(side * _door_wide / 2.0, 0, 0)
			door.set_meta("shut", door.position)
			door.set_meta("side", side)
			add_child(door)
			Build.mesh(door, Build.box_mesh(Vector3(_door_wide, where[4], 0.4)), Vector3.UP * float(where[4]) / 2.0, Build.material(Color("d8d2c8")))
			_doors.append(door)
	set_process(false)


func _place(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2])


func _curve(points: Array) -> Curve3D:
	var made := Curve3D.new()
	for i in points.size():
		var lean := (_place(points[mini(points.size() - 1, i + 1)]) - _place(points[maxi(0, i - 1)])) / 6.0
		made.add_point(_place(points[i]), -lean, lean)
	return made


## What it looks like until office_look.gd hangs a model on it. Its nose is at -z.
func _plain_cart() -> void:
	if _kind == "plane":
		for side: float in [-1.0, 1.0]:
			var wing := Build.mesh(_cart, Build.box_mesh(Vector3(2.4, 0.08, 5.0)), Vector3(side * 1.2, 0.5, 0), Build.material(Color("fff6e0")))
			wing.rotation.z = side * 0.15
		return
	Build.mesh(_cart, Build.box_mesh(Vector3(2.6, 0.4, 4.4)), Vector3.UP * 0.7, Build.material(Color("e8744f")))
	for x: float in [-1.2, 1.2]:
		for z: float in [-1.4, 1.4]:
			var wheel := Build.mesh(_cart, Build.cylinder_mesh(0.5, 0.3), Vector3(x, 0.5, z), Build.material(Color("22252c")))
			wheel.rotation.z = PI / 2.0


func board(color: Color, _from: Vector3) -> void:
	_colors.append(color)


func leave(camera: Camera3D) -> void:
	var aboard := _colors.duplicate()
	_get_ready()
	_colors = aboard
	_camera = camera
	_first = camera.global_transform
	_first_fov = camera.fov
	_time = 0.0
	for color in _colors:
		var ball := Build.mesh(self, Build.sphere_mesh(Ball.RADIUS, 20), _cup, Build.material(color, 0.15))
		ball.add_to_group("lamp")
		ball.visible = false
		_balls.append(ball)
		_made.append(ball)
	if _drawn != "":
		_draw_line()
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.no_depth_test = true
	dark.render_priority = 100
	dark.albedo_color = Color(0.03, 0.02, 0.03, 0.0)
	_night = Build.mesh(self, Build.sphere_mesh(1.0, 12), Vector3.ZERO, dark)
	_night.add_to_group("lamp")
	_made.append(_night)
	_night.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_process(true)
	_process(0.0)


## The cable or the pipe, all along the route.
func _draw_line() -> void:
	var inside := _drawn == "pipe"
	var wide := 1.7 if inside else 0.34
	var sides := 32 if inside else 14
	var drop := Vector3.ZERO if inside else Vector3.DOWN * (Ball.RADIUS + wide)
	# The pipe starts a bit early, because the camera is behind the balls.
	var early := 7.0 if inside else 0.0
	var long := _way.get_baked_length() + early
	var steps := int(long / (0.25 if inside else 0.8))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each ring is turned on from the one before, so that nothing twists in the bends.
	var turn := _turn(_way, 0.0)
	for i in steps + 1:
		var along := long * i / steps
		var on := along - early
		var ahead := _turn(_way, on) * Vector3.FORWARD
		turn = Basis(Quaternion(turn * Vector3.FORWARD, ahead)) * turn
		# A fat ring where two lengths of pipe meet.
		var out := wide - (0.13 * (1.0 - smoothstep(0.2, 0.36, absf(fposmod(along / 5.0, 1.0) - 0.5) * 5.0)) if inside else 0.0)
		for k in sides + 1:
			var way := turn * Vector3(cos(TAU * k / sides), sin(TAU * k / sides), 0)
			tool.set_normal(way)
			tool.set_uv(Vector2(float(k) / sides, along))
			tool.add_vertex(_way.sample_baked(maxf(on, 0.0)) + ahead * minf(on, 0.0) + drop + way * out)
	for i in steps:
		for k in sides:
			var a := i * (sides + 1) + k
			var c := a + sides + 1
			for corner: int in [a, c, c + 1, a, c + 1, a + 1]:
				tool.add_index(corner)
	var line := Build.mesh(self, tool.commit(), Vector3.ZERO, _pipe_look() if inside else _cable_look())
	line.add_to_group("lamp")
	_made.append(line)


func _cable_look() -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.albedo_color = Color("2b4766")
	return look


static func _pipe_look() -> ShaderMaterial:
	if _pipe == null:
		_pipe = ShaderMaterial.new()
		_pipe.shader = Shader.new()
		_pipe.shader.code = PIPE
	return _pipe


## Handed over early, so that the graphics card has met it before the ride.
func looks_later() -> Array:
	return [_pipe_look()] if _drawn == "pipe" else []


## Facing along a line, the right way up even when it goes straight down.
func _turn(way: Curve3D, along: float) -> Basis:
	var long := way.get_baked_length()
	var from := clampf(along, 0.0, maxf(0.0, long - 0.5))
	var ahead := (way.sample_baked(from + 0.5) - way.sample_baked(from)).normalized()
	return Basis.looking_at(ahead, Vector3.UP if absf(ahead.y) < 0.9 else Vector3.BACK)


## Gentle at both ends, and steady in between.
func _ease(share: float) -> float:
	return lerpf(clampf(share, 0.0, 1.0), smoothstep(0.0, 1.0, share), 0.75)


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_camera):
		return
	var far := _way.get_baked_length()
	var going := _time - GO - 0.12 * _balls.size() - (0.3 if _kind == "beads" else HOP)
	var done := _seconds + (EVERY * _balls.size() if _kind == "beads" else 0.0) + (1.3 if _door_wide > 0.0 else 0.0)
	for i in _balls.size():
		var out := clampf((_time - OUT - 0.12 * i) / HOP, 0.0, 1.0)
		var spot := _cup + Vector3(REST, Ball.RADIUS, 0).rotated(Vector3.UP, TAU * i / _balls.size() + 0.7)
		_balls[i].visible = out > 0.0
		_balls[i].position = (_cup + Vector3.DOWN * 0.3).lerp(spot, out) + Vector3.UP * sin(out * PI) * 1.4
	if _kind == "beads":
		for i in _balls.size():
			var late := going - EVERY * i
			if late > 0.0:
				_balls[i].position = _way.sample_baked(_ease(late / _seconds) * far)
			elif late > -0.3:
				var on := 1.0 + late / 0.3
				_balls[i].position = _balls[i].position.lerp(_way.sample_baked(0.0), on) + Vector3.UP * sin(on * PI) * 0.6
	else:
		_drive(going, far)
		for i in _balls.size():
			var on := clampf((_time - GO - 0.12 * i) / HOP, 0.0, 1.0)
			var row := i / 2
			var seat := _cart.transform * Vector3((-0.45 if i % 2 == 0 else 0.45), 1.08 if _kind == "cart" else 0.87, 0.55 + 0.5 * row)
			if on > 0.0:
				_balls[i].position = _balls[i].position.lerp(seat, on) + Vector3.UP * sin(on * PI) * 2.0
	_film(going, far)
	for door in _doors:
		var open := smoothstep(_seconds * 0.35, _seconds * 0.6, going) - smoothstep(_seconds + 0.1, _seconds + 0.9, going)
		door.position = door.get_meta("shut") + Vector3.RIGHT * float(door.get_meta("side")) * open * _door_wide * 0.94
	_night.global_position = _camera.global_position
	var black := smoothstep(done - DARK, done - 0.05, going)
	if _drawn != "":
		# A blink hides the jump down the hole.
		black = maxf(black, smoothstep(0.25, 0.08, absf(going - 0.3)))
	if to == "":
		# Nowhere else to be, so the picture stays for the final scores.
		black = 0.0
	(_night.material_override as StandardMaterial3D).albedo_color.a = black
	_night.visible = black > 0.0
	if going >= done:
		if to != "":
			_camera.look_at_from_position(_above, _tee)
			_camera.fov = 65.0
		_get_ready()
		arrived.emit()


## Puts everything back, for somebody who plays the hole again.
func _get_ready() -> void:
	set_process(false)
	_cart.visible = false
	for each: Node in _made:
		each.queue_free()
	_made.clear()
	_balls.clear()
	_colors.clear()


## Rolls up at first, and then goes.
func _drive(going: float, far: float) -> void:
	_cart.visible = true
	var here := _turn(_way, 0.0)
	if going < 0.0:
		if _come.point_count < 2:
			_cart.transform = Transform3D(here, _way.sample_baked(0.0))
			return
		var share := clampf(_time / GO, 0.0, 1.0)
		var along := (1.0 - (1.0 - share) * (1.0 - share)) * _come.get_baked_length()
		_cart.transform = Transform3D(_turn(_come, along).slerp(here, smoothstep(0.6, 1.0, share)), _come.sample_baked(along))
		return
	var along := _ease(going / _seconds) * far
	var turn := _turn(_way, along)
	if _kind == "plane":
		var bend := (_turn(_way, minf(far, along + 4.0)) * Vector3.FORWARD).dot(turn.x)
		turn = turn * Basis(Vector3.FORWARD, clampf(bend * 1.8, -0.7, 0.7) * smoothstep(0.0, 6.0, along))
	_cart.transform = Transform3D(turn, _way.sample_baked(along))


func _film(going: float, far: float) -> void:
	var at_hole := Transform3D(Basis.IDENTITY, _cup + _look_from).looking_at(_cup + Vector3.UP * 0.4)
	var blend := smoothstep(0.0, 1.0, _time)
	var now := _first.interpolate_with(at_hole, blend)
	_camera.fov = lerpf(_first_fov, 60.0, blend)
	var middle := maxf(0.0, going - (EVERY * (_balls.size() - 1) * (1.0 if _drawn == "pipe" else 0.5) if _kind == "beads" else 0.0))
	if going > 0.0:
		var along := _ease(middle / _seconds) * far
		var focus := _way.sample_baked(along)
		var eye := focus
		if _eye.size() == 3:
			eye += _place(_eye)
		else:
			var back := along - float(_eye[0])
			eye = _way.sample_baked(maxf(0.0, back)) + _turn(_way, 0.0).z * clampf(-back, 0.0, 4.0) + Vector3.UP * float(_eye[1])
			focus = _way.sample_baked(minf(far, along + 1.5)) + Vector3.UP * minf(1.0, float(_eye[1]) * 0.5)
		var ahead := (focus - eye).normalized()
		var chase := Transform3D(Basis.looking_at(ahead, Vector3.UP if absf(ahead.y) < 0.97 else Vector3.BACK), eye)
		# Down a hole there is nothing in between.
		now = at_hole.interpolate_with(chase, smoothstep(0.0, 1.6, going)) if _drawn == "" else (chase if going > 0.3 else at_hole)
	_camera.global_transform = now
