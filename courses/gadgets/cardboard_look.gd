extends Node3D
## Turns everything on the course into cut and painted cardboard, including whatever
## breaks off later. It only changes how things look, never what the ball hits.
## `looks` says how each kind of piece is drawn: {"container": "ridged"}, where
## the name is the piece's id without its number. Anything else is plain painted card.
## A gadget can choose for one of its own meshes with set_meta("look", "edge").

const LOOKS := ["card", "layers", "ridged", "fence", "brick", "windows", "crate", "pot", "roll",
	"chevrons", "grass", "ground", "concrete", "road", "bank", "edge", "asphalt", "flat"]

const CODE := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 haze : source_color = vec3(0.83, 0.90, 0.92);
instance uniform vec4 base : source_color = vec4(1.0);
instance uniform vec3 box = vec3(0.0);
instance uniform int look = 0;
varying vec3 at;
varying vec3 facing;
varying vec3 world;
varying vec3 tint;
varying flat vec3 size;
varying flat int kind;

void vertex() {
	bool many = INSTANCE_CUSTOM.w > 0.5;
	size = many ? INSTANCE_CUSTOM.xyz : box;
	kind = many ? int(INSTANCE_CUSTOM.w + 0.5) - 1 : look;
	tint = many ? COLOR.rgb : base.rgb;
	at = many ? VERTEX * size : VERTEX;
	facing = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float scatter(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// The wavy inside of a sheet, `along` it and `up` through it, both in sheets' thicknesses.
vec3 cut_edge(float along, float up, vec3 plain) {
	float layer = fract(up);
	float wave = 0.54 + 0.3 * sin(along * 5.0 + floor(up) * 2.0);
	float paper = max(smoothstep(0.22, 0.08, abs(layer - wave)), max(step(layer, 0.13), step(0.93, layer)));
	vec3 c = mix(vec3(0.17, 0.085, 0.035), vec3(0.62, 0.39, 0.20), paper);
	float blur = max(fwidth(along) * 1.2, fwidth(up) * 2.0);
	return mix(c, vec3(0.42, 0.25, 0.12), smoothstep(0.5, 1.6, blur));
}

void fragment() {
	vec3 a = abs(facing);
	vec2 u = a.y > 0.6 ? at.xz : (a.x > a.z ? at.zy : at.xy);
	vec2 rim = (a.y > 0.6 ? size.xz : (a.x > a.z ? size.zy : size.xy)) * 0.5;
	bool side = a.y < 0.6;
	if (kind >= 13 && kind <= 15) u = UV;
	vec3 c = tint;
	float far = length(VERTEX);
	float fibre = texture(grain, u * vec2(0.13, 1.1)).r * 0.5 + texture(grain, u.yx * vec2(0.37, 0.05)).r * 0.3 + texture(grain, u * 1.7).r * 0.2;
	c *= 0.62 + 0.46 * fibre;

	if (kind == 2 && side) {
		c *= mix(0.70, 1.06, smoothstep(0.18, 0.34, abs(fract(u.x / 0.9) - 0.5)));
	} else if (kind == 3) {
		float run = a.x > a.z ? world.z : world.x;
		c = mix(c, vec3(0.84, 0.79, 0.66) * (0.8 + 0.4 * fibre), step(0.5, fract(run / 8.0)));
		c *= mix(1.0, 0.65, step(0.485, abs(fract(run / 4.0) - 0.5)));
		if (u.y > rim.y - 0.55) c = mix(vec3(0.80, 0.42, 0.02), vec3(0.03), step(0.5, fract((run + u.y) / 1.4)));
	} else if (kind == 4) {
		vec2 b = vec2(u.x / 1.5 + 0.5 * mod(floor(u.y / 0.7), 2.0), u.y / 0.7);
		vec2 f = fract(b);
		c *= 0.80 + 0.35 * scatter(floor(b));
		c = mix(c, vec3(0.80, 0.72, 0.58), max(step(f.x, 0.06), step(f.y, 0.12)) * 0.8 * smoothstep(1.2, 0.3, fwidth(b.x) * 6.0));
	} else if (kind == 5 && side) {
		vec2 cells = max(vec2(1.0), floor(rim * 2.0 / vec2(3.4, 4.2)));
		vec2 b = (u / (rim * 2.0) + 0.5) * cells;
		vec2 f = fract(b);
		float pane = step(0.24, f.x) * step(f.x, 0.76) * step(0.26, f.y) * step(f.y, 0.78);
		float on = scatter(floor(b) + floor(size.xz * 7.0));
		vec3 glass = mix(vec3(0.10, 0.19, 0.26), vec3(1.0, 0.66, 0.17), step(0.84, on));
		c = mix(c, glass * (0.85 + 0.3 * fibre), pane);
		c *= mix(1.0, 0.72, step(0.78, f.y) * step(f.y, 0.83) * step(0.2, f.x) * step(f.x, 0.8));
	} else if (kind == 6) {
		// Tape over the top and down the sides, and two arrows for which way is up.
		float tape = step(abs(a.y > 0.6 ? u.y : u.x), 0.13) * (a.y > 0.6 ? 1.0 : (a.z > 0.6 ? 0.0 : step(0.25, abs(u.y))));
		c = mix(c, vec3(0.80, 0.60, 0.30), tape * 0.75);
		if (a.z > 0.6) {
			vec2 p = vec2(abs(u.x) - 0.24, u.y);
			float arrow = step(abs(p.x), 0.05) * step(abs(p.y), 0.2) + step(abs(p.x), 0.32 - p.y) * step(0.12, p.y) * step(p.y, 0.32);
			c = mix(c, vec3(0.45, 0.06, 0.03), min(1.0, arrow + step(abs(u.y + 0.3), 0.03) * step(abs(u.x), 0.42)) * 0.85);
		}
	} else if (kind == 7) {
		// A tin with paint running down it.
		float turn = atan(at.z, at.x);
		float drip = 0.35 + 0.35 * sin(turn * 5.0) * sin(turn * 3.0 + 1.0) + 0.1 * sin(turn * 11.0);
		vec3 tin = vec3(0.72, 0.68, 0.58) * (0.8 + 0.4 * fibre);
		tin = mix(tin, tint * 0.6, step(abs(at.y + 0.55), 0.22) * 0.9);
		if (side) c = mix(tin, c, step(drip, at.y));
		else c = mix(c, tint * 1.25, step(0.45, fract(length(at.xz) * 1.4 - turn / TAU)) * 0.5);
	} else if (kind == 8) {
		if (!side) {
			float r = length(at.xz);
			c *= mix(0.62, 1.05, smoothstep(0.1, 0.3, abs(fract(r * 5.0 - atan(at.z, at.x) / TAU) - 0.5)));
			c = mix(c, vec3(0.25, 0.10, 0.12), step(r, 0.24));
		} else c *= mix(0.88, 1.06, step(0.5, fract(at.y / 0.5 + atan(at.z, at.x) / TAU)));
	} else if (kind == 9) {
		if (a.y > 0.6 && facing.y > 0.0) c = mix(c, vec3(0.86, 0.80, 0.62), step(0.72, fract(u.y / 4.0 - abs(u.x) * 0.22)) * 0.9);
	} else if (kind == 10) {
		c *= mix(0.90, 1.08, step(0.5, fract((world.x + world.z * 0.4) / 3.0)));
	} else if (kind == 11 && !side) {
		float patch = texture(grain, world.xz * 0.006).r;
		c = mix(c, vec3(0.50, 0.30, 0.13), smoothstep(0.5, 0.68, patch) * 0.45);
	} else if (kind == 12) {
		float swirl = texture(grain, world.xz * 0.02 + texture(grain, world.zx * 0.01).r * 0.25).r;
		c = mix(c, vec3(0.62, 0.62, 0.58), smoothstep(0.07, 0.01, abs(fract(swirl * 6.0) - 0.5)) * 0.6);
	} else if (kind == 13) {
		// Printed like a ruler, so you can still judge how far things are.
		float mark = abs(fract(u.y - 0.5) - 0.5);
		float fifth = abs(fract(u.y / 5.0 - 0.5) - 0.5) * 5.0;
		float shore = 5.0 - abs(u.x);
		vec2 blur = fwidth(u);
		float soft = smoothstep(1.2, 0.3, blur.y);
		float ticks = max(smoothstep(0.03 + blur.y, 0.03, mark) * step(shore, 0.55), smoothstep(0.05 + blur.y, 0.05, fifth) * step(shore, 1.3));
		c = mix(c, vec3(0.24, 0.12, 0.05), ticks * 0.7 * soft);
		c = mix(c, vec3(0.24, 0.12, 0.05), smoothstep(0.04 + blur.y, 0.04, fifth) * 0.16 * soft);
		// Strips of tape where one sheet meets the next.
		float seam = abs(mod(u.y + 11.0, 40.0) - 20.0);
		float torn = 0.42 + 0.10 * texture(grain, vec2(u.x * 0.21, floor(u.y / 40.0) * 0.37)).r;
		c = mix(c, vec3(0.74, 0.53, 0.26) * (0.85 + 0.3 * fibre), step(seam, torn) * 0.85);
		// Dusty tracks where the diggers have been.
		float ruts = abs(abs(u.x + 1.2 * sin(u.y * 0.05)) - 1.5);
		c *= mix(1.0, 0.88, smoothstep(0.42, 0.25, ruts) * step(0.4, fract(u.y * 1.6)) * soft);
	} else if (kind == 14) {
		float flute = 0.5 + 0.5 * cos(u.x * TAU / 0.36);
		c *= mix(0.82 + 0.24 * flute, 0.94, smoothstep(0.1, 0.3, fwidth(u.x)));
		// Which way up, as printed on every box, though here it's anyone's guess.
		vec2 p = vec2(mod(u.y, 30.0) - 15.0, u.x - 2.6);
		p.x = abs(p.x) - 0.85;
		float arrow = max(step(abs(p.x), 0.2) * step(abs(p.y + 0.3), 0.8), step(abs(p.x), (1.1 - p.y) * 0.75) * step(0.3, p.y));
		arrow = max(arrow, step(abs(p.y + 1.45), 0.1) * step(p.x, 0.7));
		c = mix(c, vec3(0.42, 0.07, 0.03) * (0.6 + 0.5 * fibre), arrow * 0.8);
	} else if (kind == 15) {
		c = cut_edge(u.x * 3.0, u.y, tint);
	} else if (kind == 16 && !side) {
		c *= 0.9 + 0.3 * texture(grain, world.xz * 0.2).r;
	}

	if (size.x > 0.0 && kind != 6 && kind != 17) {
		// A sheet shows its cut edge, and painted ones are rubbed bare at the corners.
		float thin = min(size.x, min(size.y, size.z));
		float wide = size.x + size.y + size.z - thin - max(size.x, max(size.y, size.z));
		float through = a.y > 0.6 ? size.y : (a.x > a.z ? size.x : size.z);
		if (kind == 1 ? side : (thin < 1.0 && wide > thin * 2.2 && through > thin * 1.01)) {
			bool upright = rim.x < rim.y;
			vec2 p = upright ? u.yx + rim.yx : u + rim;
			float deep = 2.0 * (upright ? rim.x : rim.y);
			float sheets = max(1.0, floor(deep / 0.26 + 0.5));
			c = cut_edge(p.x * sheets / deep * 0.55, p.y * sheets / deep, tint);
		} else {
			vec2 off = rim - abs(u);
			float bare = min(off.x, off.y) + (fibre - 0.5) * 0.16;
			float reach = clamp(min(rim.x, rim.y) * 0.12, 0.02, 0.14);
			c = mix(c, vec3(0.60, 0.41, 0.22), smoothstep(reach, reach * 0.3, bare) * 0.7);
		}
	}
	float fog = smoothstep(130.0, 620.0, far) * 0.8;
	ALBEDO = c * (1.0 - fog);
	EMISSION = haze * haze * fog * 0.9;
	if (kind == 17) {
		ALBEDO = c * 0.3;
		EMISSION = tint * 0.85;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
"

static var _paint: ShaderMaterial

var _course: Course
var _looks := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_looks = piece.data.get("looks", {})


func _ready() -> void:
	for piece: Piece in _course.pieces.values():
		for node in piece.find_children("*", "GeometryInstance3D", true, false):
			_dress(node)
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)


## Splinters, and pieces that are changed while the game runs.
func _on_node_added(node: Node) -> void:
	if (node is MeshInstance3D or node is CSGShape3D or node is MultiMeshInstance3D) and _course.is_ancestor_of(node):
		_dress(node)


func _dress(node: Node) -> void:
	if node.has_meta("dressed") or node.has_meta("plain"):
		return
	node.set_meta("dressed", true)
	if node is MultiMeshInstance3D:
		node.material_override = paint()
		return
	if not (node is MeshInstance3D or node is CSGShape3D):
		return
	var before: Material = node.material_override if node is MeshInstance3D else node.get("material")
	var owned := Piece.owner_of(node)
	var look := str(node.get_meta("look", _look_of(owned)))
	var mesh: Mesh = node.mesh if node is MeshInstance3D else null
	if owned and owned.data.get("type") == "crate" and mesh is BoxMesh and mesh.size.x < 0.2:
		node.visible = false
		return
	if before is StandardMaterial3D and before.albedo_color.a < 1.0:
		return
	if node is CSGShape3D:
		node.set("material", paint())
	else:
		node.material_override = paint()
	node.set_instance_shader_parameter("base", _color_of(before))
	node.set_instance_shader_parameter("look", maxi(0, LOOKS.find(look)))
	node.set_instance_shader_parameter("box", mesh.size if mesh is BoxMesh else Vector3.ZERO)


func _look_of(piece: Piece) -> String:
	if piece == null:
		return "card"
	var kind := piece.id.rstrip("0123456789").rstrip("-")
	return str(_looks.get(kind, _looks.get(piece.data.get("type"), "card")))


func _color_of(look: Material) -> Color:
	if look is StandardMaterial3D:
		return look.albedo_color
	if look is ShaderMaterial and look.get_shader_parameter("base") is Color:
		return look.get_shader_parameter("base")
	return Color("c99a62")


## One material for the lot, so the laptop draws it all in few goes.
static func paint() -> ShaderMaterial:
	if _paint == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.03
		noise.fractal_octaves = 4
		var grain := noise.get_seamless_image(256, 256)
		grain.generate_mipmaps()
		_paint = ShaderMaterial.new()
		_paint.shader = Shader.new()
		_paint.shader.code = CODE
		_paint.set_shader_parameter("grain", ImageTexture.create_from_image(grain))
	return _paint
