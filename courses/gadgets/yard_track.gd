extends Node3D
## The dirt the knights ride on: a bumpy strip lying on the lawn over `over`, [x, z, width,
## depth]. `high` is how far the bumps go up. A gentle putt rolls over them and a hard one
## takes off. The shape itself is `dirt` in yard_ground.gd, so the horses can use it too.

const FINE := 0.5
const DIRT := """
shader_type spatial;
varying vec3 here;
NOISE
void vertex() {
	here = VERTEX;
}
void fragment() {
	vec2 p = here.xz;
	float blur = length(fwidth(p));
	float clear = 1.0 - smoothstep(0.03, 0.14, blur);
	float lumps = smoothly(p * 1.7) * 0.5 + smoothly(p * 5.3) * 0.3 + mix(0.5, smoothly(p * 19.0), clear) * 0.2;
	vec3 earth = mix(vec3(dot(COLOR.rgb, vec3(0.33))), COLOR.rgb, 0.62) * (0.95 + 0.6 * lumps);
	// Hoof prints: a horseshoe in about every other square.
	vec2 cell = p / vec2(0.75, 0.95);
	float own = some(cell);
	vec2 at = (fract(cell) - 0.5 - 0.22 * (vec2(some(cell + 5.0), some(cell + 9.0)) - 0.5)) * vec2(0.75, 0.95);
	float ring = abs(length(at * vec2(1.0, 0.85)) - 0.13);
	float shoe = (1.0 - smoothstep(0.025, 0.06, ring)) * step(-0.07, at.y * (own > 0.5 ? 1.0 : -1.0)) * step(0.4, some(cell + 21.0)) * clear;
	earth *= 1.0 - 0.35 * shoe;
	// Straw and trodden-in grass.
	float bits = smoothstep(0.80, 0.9, smoothly(vec2(p.x * 38.0 + p.y * 17.0, p.y * 9.0 - p.x * 5.0))) * clear;
	earth = mix(earth, vec3(0.42, 0.32, 0.14), bits * 0.25);
	earth = mix(earth, vec3(0.21, 0.25, 0.08), smoothstep(0.62, 0.8, smoothly(p * 0.45 + 7.0)) * 0.4);
	ALBEDO = earth;
	vec2 tip = vec2(smoothly(p * 4.0) - smoothly(p * 4.0 + vec2(0.4, 0.0)), smoothly(p * 4.0) - smoothly(p * 4.0 + vec2(0.0, 0.4))) * 0.8;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(tip.x, 0.0, tip.y, 0.0)).xyz * mix(0.3, 1.0, clear));
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}
"""


func setup(piece: Piece) -> void:
	var course := piece.course
	var ground: GDScript = course.gadget("yard_ground.gd")
	var file := str(piece.data.get("lawn", ""))
	var over: Array = piece.data.over
	var track := {"over": Rect2(over[0], over[1], over[2], over[3]), "high": piece.number("high", 0.35)}
	course.set_meta(&"yard_track", track)
	var across := ceili(float(over[2]) / FINE)
	var down := ceili(float(over[3]) / FINE)
	var dry := piece.color("8a6442")
	var damp := dry.darkened(0.38)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in down + 1:
		for i in across + 1:
			var x := float(over[0]) + float(over[2]) * i / across
			var z := float(over[1]) + float(over[3]) * j / down
			var up: float = ground.dirt(track, x, z)
			tool.set_color(damp.lerp(dry, clampf(up / float(track.high), 0.0, 1.0)).srgb_to_linear())
			tool.add_vertex(Vector3(x, ground.lawn_height(course, file, x, z) + up, z))
	for j in down:
		for i in across:
			var a := j * (across + 1) + i
			for c: int in [a, a + 1, a + across + 1, a + 1, a + across + 2, a + across + 1]:
				tool.add_index(c)
	tool.generate_normals()
	var made := tool.commit()
	var models: GDScript = course.gadget("yard_models.gd")
	Build.mesh(self, made, Vector3.ZERO, models.look(DIRT))
	var body := StaticBody3D.new()
	add_child(body)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(made.get_faces())
	Build.collision(body, shape)
