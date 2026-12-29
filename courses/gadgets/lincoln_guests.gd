extends Node3D
## Extra people for the Lincoln holes. Their models are kept out of the repository, in
## models/private-lincoln-people.glb, and what they say in models/private-lincoln-lines.json.
## Without those files this gadget does nothing at all.
##
## `guests` is a list of {"who": the model's name, "at": [x, y, z], "turn": degrees, "does"}.
## `does` is one of:
##   "stand"  stays put
##   "tube"   an inflatable man, who sways and gets knocked about
##   "hoover" goes to and fro, `reach` metres each way
##   "walk"   marches round `loop`, a list of [x, z], or back and forth along it with
##            "back": true, at `speed` metres a second. `at` gives the height to look for ground from.
##            With "boots": true, balls that lie still in the way get kicked too, not stepped over,
##            towards the course's own middle and no more than once in `REST` seconds each
##   "van"    stands, and smokes from the back
##   "slap"   holds a fish by the tail in each hand and slaps balls that roll within reach, once for each
##            shot, towards `to`, [x, z], give or take `wide` degrees. The model comes in parts: the
##            name itself, then the name with _arm, _fish and, for where the second fish hangs, _other
## `size` makes somebody bigger or smaller than life. `near` is how close a ball has to come to be talked to.
## `touch` is for walkers: how far from their middle they kick a ball, in metres, before `size`. Their
## body takes up the first 0.64 of it, so much more than the usual 0.75 looks like kicking thin air.
## `lends` is a list of names whose models other gadgets on this hole use, through `lent`.
## Everyone finds the ground within 3 m of where they're put. Moving people go by the course's clock.

const SCALE := 1.6
const CLOSE := 1.6
const FAST := 17.0
## Kicks one ball can get before it has to lie still again.
const MOST := 3
const QUIET := 5.0
const REST := 12.0
## A slap lands this long after it starts, on a ball no further off than this.
const LANDS := 0.16
const ARM := 2.7
## The slap: seconds from the start, which way the arm points, which way the fish does, and how far it is
## turned to hit with its flat side. The first and the last are how he holds it the rest of the time.
const SLAP := [
	[0.0, Vector3(0.84, 0.10, 0.52), Vector3(0, -1, 0), 0.0],
	[0.08, Vector3(0.80, 0.55, -0.20), Vector3(0.65, 0.15, -0.75), 1.2],
	[LANDS, Vector3(0.0, -0.50, 0.86), Vector3(0.0, -0.80, 0.60), 1.57],
	[0.28, Vector3(-0.62, 0.05, 0.78), Vector3(-0.95, -0.10, 0.30), 1.57],
	[0.50, Vector3(-0.50, 0.10, 0.86), Vector3(-0.35, -0.90, 0.20), 1.2],
	[0.85, Vector3(0.70, 0.30, 0.62), Vector3(0.35, -0.93, 0.0), 0.3],
	[1.15, Vector3(0.84, 0.10, 0.52), Vector3(0, -1, 0), 0.0],
]
const FISH := """
shader_type spatial;
uniform float bend = 0.0;
uniform float seed = 0.0;
varying vec3 paint;
void vertex() {
	paint = COLOR.rgb;
	float down = max(-VERTEX.y, 0.0);
	float flop = bend + 0.10 * sin(TIME * 5.0 + seed) * (0.4 + 0.6 * step(0.86, fract(TIME * 0.23 + seed)) * 2.5);
	VERTEX.z += flop * down * down;
	VERTEX.y += flop * flop * down * down * 0.5;
}
void fragment() {
	ALBEDO = paint;
	ROUGHNESS = 0.32;
	SPECULAR = 0.7;
}
"""
const TUBE := """
shader_type spatial;
uniform float tall = 3.0;
uniform float loose = 1.0;
uniform float hit = 0.0;
uniform float seed = 0.0;
varying vec3 paint;
void vertex() {
	paint = COLOR.rgb;
	float up = clamp((VERTEX.y - 0.5) / tall, 0.0, 1.2);
	float t = TIME * 2.1 + seed;
	vec2 lean = vec2(sin(t + up * 2.6) + 0.5 * sin(t * 1.7 - up * 4.0), 0.55 * sin(t * 0.8 + 1.0 + up * 2.2));
	lean += hit * vec2(1.7 * sin(TIME * 17.0 + up * 5.0), 1.2 * cos(TIME * 14.0 + up * 4.0));
	vec2 off = lean * up * up * tall * 0.10 * loose;
	float flap = max(abs(VERTEX.x) - tall * 0.085, 0.0);
	VERTEX.y += flap * (0.45 * sin(TIME * 6.0 + sign(VERTEX.x) * 1.3 + flap * 2.0 + seed) + hit * sin(TIME * 23.0 + flap * 3.0));
	VERTEX.xz += off;
	VERTEX.y -= dot(off, off) * 0.35 / tall;
}
void fragment() {
	ALBEDO = paint;
	ROUGHNESS = 0.6;
}
"""
const WALK := """
shader_type spatial;
uniform float tall = 1.7;
uniform float stride = 0.0;
varying vec3 paint;
vec2 turned(vec2 at, float by) {
	return vec2(at.x * cos(by) - at.y * sin(by), at.x * sin(by) + at.y * cos(by));
}
void vertex() {
	paint = COLOR.rgb;
	vec3 at = VERTEX / tall;
	vec3 way = NORMAL;
	float side = smoothstep(-0.015, 0.015, at.x) * 2.0 - 1.0;
	float arm = max(smoothstep(0.100, 0.125, abs(at.x)), smoothstep(0.075, 0.095, at.z) * step(0.56, at.y)) * smoothstep(0.83, 0.77, at.y) * step(0.5, at.y);
	float leg = smoothstep(0.53, 0.46, at.y) * (1.0 - arm);
	float now = sin(stride) * side;
	float knee = smoothstep(0.31, 0.25, at.y) * leg * 0.75 * max(0.0, cos(stride) * side);
	at.yz = turned(at.yz - vec2(0.285, 0.0), knee) + vec2(0.285, 0.0);
	float hip = leg * -now * 0.50;
	at.yz = turned(at.yz - vec2(0.53, 0.0), hip) + vec2(0.53, 0.0);
	float shoulder = arm * now * 0.75;
	at.yz = turned(at.yz - vec2(0.80, 0.0), shoulder) + vec2(0.80, 0.0);
	way.yz = turned(way.yz, knee + hip + shoulder);
	at.x += 0.022 * cos(stride) * smoothstep(0.25, 0.5, at.y) * smoothstep(0.78, 0.6, at.y);
	at.y += 0.014 * abs(cos(stride));
	VERTEX = at * tall;
	NORMAL = way;
}
void fragment() {
	ALBEDO = paint;
	ROUGHNESS = 0.85;
}
"""

static var _shaders := {}

## The meshes for other gadgets, by name.
var lent := {}

var _course: Course
var _all: Array[Dictionary] = []
var _lines := {}
var _kicks := {}
## When each ball that lay still was last kicked.
var _booted := {}
## Balls that have had their slap for this shot.
var _slapped := {}
var _ready_in := 2


func setup(piece: Piece) -> void:
	_course = piece.course
	var folder := _course.gadget_folder.path_join("../models").simplify_path()
	var path := folder.path_join("private-lincoln-people.glb")
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return
	if FileAccess.file_exists(folder.path_join("private-lincoln-lines.json")):
		var said: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("private-lincoln-lines.json")))
		_lines = said if said is Dictionary else {}
	var made := document.generate_scene(state)
	for guest: Dictionary in piece.data.get("guests", []):
		var model := made.find_child(str(guest.who), true, false) as MeshInstance3D
		if model:
			_add(guest, model.mesh)
			if str(guest.get("does", "")) == "slap":
				_hang(_all[-1], guest, made)
	for who: String in piece.data.get("lends", []):
		var model := made.find_child(who, true, false) as MeshInstance3D
		if model:
			lent[who] = model.mesh
	made.queue_free()


func _add(guest: Dictionary, shape: Mesh) -> void:
	var does := str(guest.get("does", "stand"))
	var big := SCALE * float(guest.get("size", 1.0))
	var size := shape.get_aabb()
	var body: PhysicsBody3D = StaticBody3D.new()
	if does in ["walk", "hoover", "slap"]:
		var moving := AnimatableBody3D.new()
		moving.sync_to_physics = false
		body = moving
	body.collision_layer = Build.SOLID
	body.position = Vector3(guest.at[0], guest.at[1], guest.at[2])
	body.rotation.y = deg_to_rad(float(guest.get("turn", 0.0)))
	add_child(body)
	var look: Material = _cloth()
	match does:
		"tube":
			look = _paint("tube", TUBE)
			look.set_shader_parameter("tall", size.end.y)
			look.set_shader_parameter("loose", float(guest.get("loose", 1.0)))
			look.set_shader_parameter("seed", float(_all.size()) * 2.4)
			var blower := 1.0 if size.end.y > 4.0 else 0.85
			Build.collision(body, Build.box_shape(Vector3(blower, 0.5, blower) * big), Vector3(0, 0.25, 0) * big)
			var pole := CapsuleShape3D.new()
			pole.radius = 0.38 * big
			pole.height = size.end.y * big * 0.6
			Build.collision(body, pole, Vector3(0, size.end.y * 0.3 * big, 0))
		"walk":
			look = _paint("walk", WALK)
			look.set_shader_parameter("tall", size.size.y)
			var tall := CapsuleShape3D.new()
			tall.radius = 0.3 * big
			tall.height = size.size.y * big
			Build.collision(body, tall, Vector3.UP * size.size.y * big / 2.0)
		"slap":
			var post := CapsuleShape3D.new()
			post.radius = 0.3 * big
			post.height = size.size.y * big
			Build.collision(body, post, Vector3.UP * size.size.y * big / 2.0)
		"van":
			Build.collision(body, Build.box_shape(Vector3(4.4, 1.9, 1.75) * big), Vector3(0, 0.95, 0) * big)
			for box: Array in guest.get("solid", []):
				Build.collision(body, Build.box_shape(Vector3(box[3], box[4], box[5]) * big), Vector3(box[0], box[1], box[2]) * big)
			_smoke(body, Vector3(2.3, 0.95, 0) * big)
		_:
			var wide := Vector3(guest.solid[0], guest.solid[1], guest.solid[2]) if guest.has("solid") else Vector3(maxf(0.4, size.size.x - 0.3), size.size.y, 0.5)
			Build.collision(body, Build.box_shape(wide * big), Vector3(0.0 if guest.has("solid") else size.get_center().x, wide.y / 2.0, 0.0) * big)
	var shown := Build.mesh(body, shape, Vector3.ZERO, look)
	shown.scale = Vector3.ONE * big
	shown.visibility_range_end = float(guest.get("seen", 160.0))
	if does == "tube":
		shown.extra_cull_margin = 3.0
	_all.append({"who": str(guest.who), "does": does, "body": body, "shown": shown, "look": look, "home": body.position, "turn": body.rotation.y,
		"tall": size.end.y * big, "near": float(guest.get("near", maxf(size.size.x, 1.0) * big * 0.5 + 0.7)), "reach": float(guest.get("reach", 0.8)),
		"loop": guest.get("loop", []), "back": bool(guest.get("back", false)), "speed": float(guest.get("speed", 3.6)),
		"path": null, "big": float(guest.get("size", 1.0)), "touch": float(guest.get("touch", 0.75)), "boots": bool(guest.get("boots", false)), "hit": -9.0, "said": -99.0, "kicked": -9.0, "over": -9.0, "heard": 0})


## The arm that swings, and the two fish.
func _hang(each: Dictionary, guest: Dictionary, made: Node) -> void:
	var parts: Array[Node3D] = []
	for part: String in ["_arm", "_fish", "_other"]:
		parts.append(made.find_child(str(guest.who) + part, true, false) as Node3D)
	if parts.has(null):
		each.does = "stand"
		return
	var arm := Node3D.new()
	arm.position = parts[0].position
	each.shown.add_child(arm)
	var hand := Node3D.new()
	each.shown.add_child(hand)
	var other := Node3D.new()
	other.position = parts[2].position
	other.scale = Vector3.ONE * 0.86
	each.shown.add_child(other)
	var seen: float = each.shown.visibility_range_end
	Build.mesh(arm, parts[0].mesh, Vector3.ZERO, _cloth()).visibility_range_end = seen
	for i in 2:
		var skin := _paint("fish", FISH)
		skin.set_shader_parameter("seed", i * 2.3)
		var fish := Build.mesh([hand, other][i], parts[1].mesh, Vector3.ZERO, skin)
		fish.visibility_range_end = seen
		fish.extra_cull_margin = 1.0
		if i == 0:
			each["skin"] = skin
	each["arm"] = arm
	each["hand"] = hand
	each["held"] = parts[1].position - parts[0].position
	each["began"] = -9.0
	each["landed"] = true
	each["to"] = Vector3(guest.to[0], 0, guest.to[1])
	each["wide"] = float(guest.get("wide", 14.0))
	_pose(each)


static func _cloth() -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.vertex_color_use_as_albedo = true
	made.roughness = 0.85
	return made


static func _paint(name: String, code: String) -> ShaderMaterial:
	if not _shaders.has(name) or _shaders[name].code != code:
		_shaders[name] = Shader.new()
		_shaders[name].code = code
	var made := ShaderMaterial.new()
	made.shader = _shaders[name]
	return made


func _smoke(parent: Node3D, at: Vector3) -> void:
	var puffs := CPUParticles3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.35
	ball.height = 0.7
	ball.radial_segments = 8
	ball.rings = 4
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(1, 1, 1, 0.55)
	grey.vertex_color_use_as_albedo = true
	grey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ball.material = grey
	puffs.mesh = ball
	puffs.amount = 14
	puffs.lifetime = 2.6
	puffs.direction = Vector3(0.4, 1, 0)
	puffs.spread = 14.0
	puffs.gravity = Vector3(0.3, 0.5, 0)
	puffs.initial_velocity_min = 0.8
	puffs.initial_velocity_max = 1.5
	var grows := Curve.new()
	grows.add_point(Vector2(0, 0.25))
	grows.add_point(Vector2(1, 1.0))
	puffs.scale_amount_curve = grows
	puffs.scale_amount_max = 1.6
	var fades := Gradient.new()
	fades.set_color(0, Color(0.30, 0.30, 0.32, 0.9))
	fades.set_color(1, Color(0.75, 0.75, 0.75, 0.0))
	puffs.color_ramp = fades
	puffs.position = at
	parent.add_child(puffs)


## The ground under a place, looking down from a little above it.
func _ground(at: Vector3, up := 3.0) -> float:
	var skip: Array[RID] = []
	for each in _all:
		skip.append(each.body.get_rid())
	var ask := PhysicsRayQueryParameters3D.create(at + Vector3.UP * up, at + Vector3.DOWN * 3.0, Build.SOLID, skip)
	var found := get_world_3d().direct_space_state.intersect_ray(ask)
	return found.position.y if found else at.y


## Done once the course has its ground: puts everyone on it and works out the walks.
func _settle() -> void:
	for each in _all:
		if each.does != "walk":
			each.home.y = _ground(each.home)
			each.body.position = each.home
			continue
		var flat := Curve3D.new()
		var corners: Array = each.loop
		var many := corners.size()
		for i in (many if each.back else many + 1):
			var here := _corner(corners, i, each.back)
			var before := _corner(corners, i - 1, each.back)
			var after := _corner(corners, i + 1, each.back)
			var way := (after - before).normalized() * minf(here.distance_to(before), here.distance_to(after)) * 0.3
			flat.add_point(here, -way, way)
		# The walk again, now lying on the ground.
		var path := Curve3D.new()
		var steps := maxi(8, int(flat.get_baked_length() / 1.0))
		var high: float = each.home.y
		for i in steps + 1:
			var at := flat.sample_baked(flat.get_baked_length() * i / steps)
			at.y = high
			high = _ground(at, 2.5)
			path.add_point(Vector3(at.x, high, at.z))
		each.path = path


func _corner(corners: Array, i: int, ends: bool) -> Vector3:
	var at: Array = corners[clampi(i, 0, corners.size() - 1) if ends else posmod(i, corners.size())]
	return Vector3(at[0], 0, at[1])


## Where moving people are comes from the clock alone, so it can be wound back.
func _move(each: Dictionary) -> void:
	var body: Node3D = each.body
	if each.does == "hoover":
		var push := sin(_course.clock * 1.7) * float(each.reach)
		body.position = each.home + Vector3(sin(each.turn), 0, cos(each.turn)) * push
		return
	if each.path == null:
		return
	var path: Curve3D = each.path
	var long := path.get_baked_length()
	var gone := fposmod(_course.clock * float(each.speed), long * (2.0 if each.back else 1.0))
	var turning := 1.0
	var along := gone
	if each.back and gone > long:
		along = 2.0 * long - gone
		turning = -1.0
	var here := path.sample_baked(along)
	var way := path.sample_baked(minf(along + 0.4, long)) - path.sample_baked(maxf(along - 0.4, 0.0))
	body.position = here
	var face := atan2(way.x * turning, way.z * turning)
	if each.back:
		# Turns round on the spot at each end instead of flicking over.
		var ending := minf(along, long - along)
		if ending < 0.6:
			var part := 0.5 + 0.5 * ending / 0.6
			var leaving := (along < long * 0.5) == (turning > 0.0)
			face += PI * (1.0 - part) * (1.0 if leaving else -1.0)
	body.rotation.y = face
	body.position.y += sin(clampf((_course.clock - float(each.over)) / 0.7, 0.0, 1.0) * PI) * 0.6
	each.look.set_shader_parameter("stride", gone / (float(each.tall) * 0.80) * TAU)


func _physics_process(delta: float) -> void:
	if _all.is_empty():
		return
	if _ready_in > 0:
		_ready_in -= 1
		if _ready_in == 0:
			_settle()
		return
	var balls := get_tree().get_nodes_in_group("balls")
	for each in _all:
		if each.does == "slap":
			_fish_about(each, balls, delta)
			continue
		if each.does in ["walk", "hoover"]:
			_move(each)
		if each.does == "tube":
			each.look.set_shader_parameter("hit", clampf(1.0 - (_course.clock - float(each.hit)) / 2.5, 0.0, 1.0) if _course.clock >= float(each.hit) else 0.0)
		var lying := false
		for ball: Ball in balls:
			if ball.held or not ball.visible:
				continue
			var apart: Vector3 = ball.global_position - each.body.global_position
			var high := apart.y
			apart.y = 0.0
			var close: float = CLOSE * float(each.big) if each.does == "walk" else float(each.near)
			if apart.length() > close or high < -0.8 or high > float(each.tall):
				continue
			var speed := ball.linear_velocity.length()
			if ball.settled or speed < 0.15:
				_kicks.erase(ball)
				if each.boots and absf(_course.clock - float(_booted.get(ball, -99.0))) > REST:
					if apart.length() < float(each.touch) * float(each.big):
						_boot(each, ball)
				else:
					lying = true
				continue
			if speed > 1.5:
				_speak(each)
			var touch := float(each.touch) * float(each.big) + maxf(speed - FAST, 0.0) / 60.0
			if each.does == "walk" and apart.length() < touch and absf(_course.clock - float(each.kicked)) > 0.9:
				_kick(each, ball, apart, speed)
		# Whoever moves steps over a ball that's lying still, so nobody's lie is spoiled.
		if each.does in ["walk", "hoover"]:
			each.body.collision_layer = 0 if lying else Build.SOLID
			if lying and absf(_course.clock - float(each.over)) > 1.5:
				each.over = _course.clock


## Sends the ball the way she's walking, never slower than it came.
func _kick(each: Dictionary, ball: Ball, apart: Vector3, speed: float) -> void:
	if speed > FAST:
		var out := apart.normalized() if apart.length() > 0.05 else Vector3.RIGHT
		if ball.linear_velocity.dot(out) < 0.0 and apart.length() < 0.95 * float(each.big) + speed / 60.0:
			ball.linear_velocity = ball.linear_velocity.bounce(out)
			each.kicked = _course.clock
		return
	if int(_kicks.get(ball, 0)) >= MOST:
		return
	_kicks[ball] = int(_kicks.get(ball, 0)) + 1
	each.kicked = _course.clock
	var way: Vector3 = each.body.global_basis.z.rotated(Vector3.UP, deg_to_rad(_course.dice.randf_range(-22.0, 22.0)))
	var hard := clampf(speed * 1.1, 11.0, FAST)
	ball.unsettle()
	ball.linear_velocity = way * hard + Vector3.UP * 2.0
	ball.angular_velocity = Vector3.UP.cross(way) * hard / ball.RADIUS


## A ball that lies in the way, on along the walk and a little inwards.
func _boot(each: Dictionary, ball: Ball) -> void:
	_booted[ball] = _course.clock
	_kicks[ball] = MOST
	each.kicked = _course.clock
	var inwards := -ball.global_position
	inwards.y = 0.0
	var way: Vector3 = (each.body.global_basis.z + inwards.normalized() * _course.dice.randf_range(0.1, 0.6)).normalized()
	ball.launch(way * _course.dice.randf_range(7.0, 10.0) + Vector3.UP * 1.5)
	_speak(each)


## Looks at whichever ball is nearest and slaps the ones that roll past.
func _fish_about(each: Dictionary, balls: Array, delta: float) -> void:
	var body: PhysicsBody3D = each.body
	var since := _course.clock - float(each.began)
	if since < 0.0:
		each.began = -9.0
		each.landed = true
		since = 9.0
	var nearest: Ball = null
	var least := 15.0
	for ball: Ball in balls:
		if ball.held or not ball.visible:
			continue
		if ball.settled:
			_slapped.erase(ball)
		var apart := _flat(ball.global_position - body.global_position)
		var high := ball.global_position.y - body.global_position.y
		if high < -0.8 or high > 2.4:
			continue
		if apart.length() < least:
			least = apart.length()
			nearest = ball
		if ball.settled or _slapped.has(ball) or since < 0.6 or ball.linear_velocity.length() < 0.6:
			continue
		if _flat(apart + ball.linear_velocity * LANDS).length() < ARM - 0.3:
			_course.announce(self, &"slap", [_all.find(each)])
			since = 0.0
	var turn := fposmod(float(body.rotation.y), TAU)
	var want := atan2(nearest.global_position.x - body.global_position.x, nearest.global_position.z - body.global_position.z) if nearest else float(each.turn)
	if since < LANDS or since > 0.6:
		body.rotation.y = lerp_angle(turn, want, 1.0 - exp(-delta * (28.0 if since < LANDS else 2.5)))
	if not each.landed and since >= LANDS:
		each.landed = true
		for ball: Ball in balls:
			var apart := _flat(ball.global_position - body.global_position)
			var high := ball.global_position.y - body.global_position.y
			if ball.held or not ball.visible or ball.settled or _slapped.has(ball) or apart.length() > ARM or high < -0.8 or high > 2.4:
				continue
			_slapped[ball] = true
			var way := _flat(each.to - ball.global_position).normalized().rotated(Vector3.UP, deg_to_rad(_course.dice.randf_range(-1.0, 1.0) * float(each.wide)))
			ball.launch(way * _course.dice.randf_range(14.0, 18.0) + Vector3.UP * 3.0)
			_course.announce(self, &"smack", [_all.find(each)])
	# The ball may fly right through where he stands.
	body.collision_layer = Build.SOLID if since > 0.7 else 0


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0, way.z)


## A slap starts.
func slap(index: int) -> void:
	_all[index].began = _course.clock
	_all[index].landed = false


## And hits something.
func smack(index: int) -> void:
	var path := _course.gadget_folder.path_join("../sounds/lincoln-slap.ogg").simplify_path()
	if not FileAccess.file_exists(path):
		_course.whoosh.emit(_all[index].body.global_position)
		return
	var wet := AudioStreamPlayer3D.new()
	wet.stream = AudioStreamOggVorbis.load_from_file(path)
	wet.pitch_scale = randf_range(0.92, 1.1)
	wet.unit_size = 14.0
	_all[index].body.add_child(wet)
	wet.position.y = 1.0
	wet.play()
	wet.finished.connect(wet.queue_free)


func _process(_delta: float) -> void:
	for each in _all:
		if each.does == "slap":
			_pose(each)


func _pose(each: Dictionary) -> void:
	var since := clampf(_course.clock - float(each.began), 0.0, 9.0)
	var k := 0
	while k < SLAP.size() - 2 and since > float(SLAP[k + 1][0]):
		k += 1
	var from: Array = SLAP[k]
	var to: Array = SLAP[k + 1]
	var part := clampf((since - float(from[0])) / (float(to[0]) - float(from[0])), 0.0, 1.0)
	part = part * part * (3.0 - 2.0 * part) if k > 2 else part
	var arm := (from[1] as Vector3).normalized().slerp((to[1] as Vector3).normalized(), part)
	var fish := (from[2] as Vector3).normalized().slerp((to[2] as Vector3).normalized(), part)
	var twist := lerpf(from[3], to[3], part)
	var held: Vector3 = each.held
	each.arm.quaternion = Quaternion(held.normalized(), arm)
	each.hand.position = each.arm.position + arm * held.length()
	each.hand.quaternion = Quaternion(Vector3.DOWN, fish) * Quaternion(Vector3.UP, twist)
	# It lags behind on the way in and flaps about after.
	var after := since - LANDS
	each.skin.set_shader_parameter("bend", 0.0 if since > 2.5 else (0.4 * sin(PI * since / LANDS) if after < 0.0 else -0.5 * sin(after * 19.0) * exp(-after * 2.6)))


func _speak(each: Dictionary) -> void:
	each.hit = _course.clock
	if absf(_course.clock - float(each.said)) < QUIET:
		return
	each.said = _course.clock
	_course.announce(self, &"shout", [_all.find(each), int(each.heard)])
	each.heard = int(each.heard) + 1


func shout(index: int, turn: int) -> void:
	var each := _all[index]
	var said: Array = _lines.get(each.who, [])
	_course.whoosh.emit(each.body.global_position)
	if said.is_empty():
		return
	var words := Label3D.new()
	words.text = str(said[turn % said.size()])
	words.font_size = 64
	words.outline_size = 18
	words.pixel_size = 0.0085
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.position = Vector3(0, minf(float(each.tall), 5.0) + 0.7, 0)
	each.body.add_child(words)
	var gone := words.create_tween()
	gone.tween_interval(2.6)
	gone.tween_property(words, "modulate:a", 0.0, 0.4)
	gone.parallel().tween_property(words, "outline_modulate:a", 0.0, 0.4)
	gone.tween_callback(words.queue_free)
