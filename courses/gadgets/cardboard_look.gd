extends Node3D
## Gives everything on the course its material and shade, including whatever breaks off
## later. It only changes how things look, never what the ball hits.
## `looks` says how each kind of piece is drawn: {"container": "ridged"}, where
## the name is the piece's id without its number. Anything else is painted card.
## `models` swaps a kind of piece for one made in Blender, from courses/models: {"paint-pot":
## "tyres"}. Models that stand in for a bumper are 1 in radius and go from -1 to 1.
## A gadget can choose for one of its own meshes with set_meta("look", "edge") or
## set_meta("model", "portaloo"). Without this piece you just see the plain shapes.

const LOOKS := ["card", "layers", "ridged", "fence", "brick", "windows", "crate", "pot", "roll",
	"chevrons", "grass", "ground", "concrete", "road", "bank", "edge", "asphalt", "flat",
	"rubber", "metal", "plastic", "wood", "dirt", "steel_road", "wood_bank", "plastic_road"]

const TEXTURES := ["paper", "wood", "concrete", "metal", "rubber", "plastic", "dirt"]

const CODE := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray detail : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 above : source_color = vec3(0.80, 0.85, 0.92);
uniform vec3 below : source_color = vec3(0.68, 0.54, 0.40);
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
	if (kind < 0 || kind == 99) {
		// A model, with its paint in the vertices and its finish in the UV.
		kind = int(UV.x + 0.5);
		tint = COLOR.rgb;
		size = vec3(0.0);
	}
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
	bool road = kind == 13 || kind == 14 || kind == 23 || kind == 24 || kind == 25;
	if (road || kind == 15) u = UV;
	float lift = 0.0;
	float shade = 1.0;
	float rough = 0.95;
	float shine = 0.15;
	vec3 c = tint;
	float far = length(VERTEX);
	// Which surface it is, how big its pattern is, and how deep.
	int layer = 0;
	float scale = 0.45;
	float deep_bump = 0.0025;
	if (kind == 4 || kind == 12 || kind == 16) { layer = 2; scale = 0.22; deep_bump = 0.012; rough = 0.9; }
	else if (kind == 2 || kind == 19 || kind == 23) { layer = 3; scale = 0.4; deep_bump = 0.003; rough = 0.42; shine = 0.5; }
	else if (kind == 18) { layer = 4; scale = 0.9; deep_bump = 0.004; rough = 0.78; shine = 0.35; }
	else if (kind == 20 || kind == 25) { layer = 5; scale = 0.8; deep_bump = 0.0012; rough = 0.34; shine = 0.5; }
	else if (kind == 11 || kind == 22) { layer = 6; scale = 0.11; deep_bump = 0.05; rough = 1.0; u = world.xz; }
	else if (kind == 21 || kind == 24) { layer = 1; scale = 0.28; deep_bump = 0.004; rough = 0.8; }
	vec3 grit = texture(detail, vec3((road ? u.yx : u) * scale * (layer == 1 ? vec2(0.3, 1.3) : vec2(1.0)), float(layer))).rgb;
	float fibre = grit.r;
	c *= 0.45 + 1.1 * grit.r;
	lift += grit.g * deep_bump;

	if (kind == 2 && side) {
		// Pressed steel, rusting where the paint has chipped.
		float rib = smoothstep(0.17, 0.33, abs(fract(u.x / 0.9) - 0.5));
		lift += rib * 0.09 * smoothstep(0.35, 0.1, fwidth(u.x));
		c *= mix(0.80, 1.0, rib);
	} else if (kind == 3) {
		float run = a.x > a.z ? world.z : world.x;
		c = mix(c, vec3(0.84, 0.79, 0.66) * (0.8 + 0.4 * fibre), step(0.5, fract(run / 8.0)));
		c *= mix(1.0, 0.65, step(0.485, abs(fract(run / 4.0) - 0.5)));
		if (u.y > rim.y - 0.55) c = mix(vec3(0.80, 0.42, 0.02), vec3(0.03), step(0.5, fract((run + u.y) / 1.4)));
	} else if (kind == 4) {
		vec2 b = vec2(u.x / 1.5 + 0.5 * mod(floor(u.y / 0.7), 2.0), u.y / 0.7);
		vec2 f = fract(b);
		c *= 0.80 + 0.35 * scatter(floor(b));
		lift += 0.03 * smoothstep(0.0, 0.10, min(min(f.x, 1.0 - f.x) * 2.0, min(f.y, 1.0 - f.y))) * smoothstep(0.3, 0.1, fwidth(b.y));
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
		c = vec3(0.58, 0.36, 0.17) * (0.45 + 1.1 * fibre);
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
	} else if ((kind == 11 || kind == 22) && !side) {
		// Trodden mud: dark damp patches, and where the diggers have turned.
		float patch_of = texture(grain, world.xz * 0.006).r;
		float damp = smoothstep(0.52, 0.66, patch_of);
		c = mix(c, vec3(0.30, 0.19, 0.10) * (0.5 + fibre), damp * 0.75);
		float puddle = smoothstep(0.69, 0.72, patch_of - grit.g * 0.05);
		c = mix(c, vec3(0.13, 0.11, 0.09), puddle * 0.8);
		rough = mix(rough, 0.06, puddle);
		shine = mix(shine, 0.6, puddle);
		lift *= 1.0 - puddle;
		vec2 bend = vec2(length(world.xz - vec2(-30.0, -8.0)), length(world.xz - vec2(36.0, 70.0)));
		vec2 rut = min(abs(bend - vec2(31.0, 44.0)), abs(bend - vec2(34.2, 47.2)));
		float track = smoothstep(0.62, 0.45, min(rut.x, rut.y));
		float around = (rut.x < rut.y ? atan(world.z + 8.0, world.x + 30.0) * 32.0 : atan(world.z - 70.0, world.x - 36.0) * 45.0);
		c *= 1.0 - 0.30 * track * (0.5 + 0.5 * step(0.45, fract(around * 1.6)));
		lift -= track * 0.03 * step(0.45, fract(around * 1.6));
	} else if (kind == 12) {
		float swirl = texture(grain, world.xz * 0.02 + texture(grain, world.zx * 0.01).r * 0.25).r;
		c = mix(c, vec3(0.62, 0.62, 0.58), smoothstep(0.07, 0.01, abs(fract(swirl * 6.0) - 0.5)) * 0.6);
	} else if (kind == 13 || kind == 23 && facing.y > 0.6 || kind == 24 && facing.y > 0.6 || kind == 25 && facing.y > 0.6) {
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
		if (kind == 13) {
			float tape = step(seam, torn);
			c = mix(c, vec3(0.66, 0.45, 0.20) * (0.6 + 0.8 * fibre), tape * 0.9);
			rough = mix(rough, 0.35, tape);
			shine = mix(shine, 0.4, tape);
			lift += tape * 0.004;
		} else if (kind == 23) {
			// Tread plate.
			vec2 d = u * 3.2;
			vec2 cell = fract(d) - 0.5;
			float flip = mod(floor(d.x) + floor(d.y), 2.0) * 2.0 - 1.0;
			vec2 bar = vec2(cell.x + cell.y * flip, cell.x * flip - cell.y) * 0.707;
			float raised = smoothstep(0.13, 0.07, abs(bar.y)) * smoothstep(0.42, 0.34, abs(bar.x));
			lift += raised * 0.02 * smoothstep(0.5, 0.15, fwidth(d.y));
			c *= 1.0 + raised * 0.12;
		} else if (kind == 24) {
			// Sheets of ply, screwed down.
			vec2 sheet = vec2(u.x / 2.5, u.y / 5.0);
			vec2 gap = (0.5 - abs(fract(sheet) - 0.5)) * vec2(2.5, 5.0);
			float join = smoothstep(0.05, 0.02, min(gap.x, gap.y));
			c *= (0.82 + 0.3 * scatter(floor(sheet))) * (1.0 - 0.4 * join);
			lift -= join * 0.02;
			vec2 screw = vec2(gap.x - 0.16, abs(fract(u.y / 0.83) - 0.5) * 0.83);
			c *= 1.0 - 0.6 * smoothstep(0.05, 0.03, length(screw));
		}
		// Dusty tracks where the diggers have been.
		float ruts = abs(abs(u.x + 1.2 * sin(u.y * 0.05)) - 1.5);
		c *= mix(1.0, 0.88, smoothstep(0.42, 0.25, ruts) * step(0.4, fract(u.y * 1.6)) * soft);
	} else if (kind == 23 || kind == 25) {
		// Ribs across the way you go, so the chute looks blown out of plastic.
		if (kind == 25) {
			float rib = 0.5 + 0.5 * cos(u.y * TAU / 1.0);
			lift += rib * 0.03 * smoothstep(0.4, 0.1, fwidth(u.y));
			c *= 0.88 + 0.16 * rib;
		}
	} else if (kind == 24) {
		vec2 board = vec2(u.x / 1.15, u.y / 5.0 + floor(u.x / 1.15) * 0.4);
		vec2 gap = (0.5 - abs(fract(board) - 0.5)) * vec2(1.15, 5.0);
		float join = smoothstep(0.045, 0.015, min(gap.x, gap.y));
		c *= (0.88 + 0.2 * scatter(floor(board))) * (1.0 - 0.4 * join);
		lift -= join * 0.02;
	} else if (kind == 14) {
		float flute = 0.5 + 0.5 * cos(u.x * TAU / 0.36);
		lift += flute * 0.05 * smoothstep(0.16, 0.04, fwidth(u.x));
		c *= mix(0.86 + 0.16 * flute, 0.94, smoothstep(0.1, 0.3, fwidth(u.x)));
		// Which way up, as printed on every box, though here it's anyone's guess.
		vec2 p = vec2(mod(u.y, 30.0) - 15.0, u.x - 2.6);
		p.x = abs(p.x) - 0.85;
		float arrow = max(step(abs(p.x), 0.2) * step(abs(p.y + 0.3), 0.8), step(abs(p.x), (1.1 - p.y) * 0.75) * step(0.3, p.y));
		arrow = max(arrow, step(abs(p.y + 1.45), 0.1) * step(p.x, 0.7));
		c = mix(c, vec3(0.42, 0.07, 0.03) * (0.6 + 0.5 * fibre), arrow * 0.8);
	} else if (kind == 15) {
		c = cut_edge(u.x * 3.0, u.y, tint);
	}
	if (road) {
		// Less light gets into the fold and up under the lip.
		if (kind == 14 || facing.y < 0.6) shade *= mix(1.0, 0.66, smoothstep(2.6, 6.4, u.x)) * mix(0.84, 1.0, smoothstep(0.0, 1.1, u.x));
		else shade *= mix(0.84, 1.0, smoothstep(0.0, 1.3, 5.0 - abs(u.x)));
	}
	if (kind == 2 || kind == 19 || kind == 23) {
		float chips = texture(detail, vec3(u * 0.13, 3.0)).b;
		float bare = smoothstep(0.90, 0.96, chips) * (0.5 + 0.5 * step(0.35, grit.b));
		c = mix(c, vec3(0.34, 0.15, 0.06) * (0.4 + 1.2 * fibre), bare * 0.7);
		rough = mix(rough, 0.95, bare);
		lift -= bare * 0.004;
	} else if (kind == 18 || kind == 20) {
		c = mix(c, vec3(0.36, 0.27, 0.17), smoothstep(0.55, 0.95, grit.b) * 0.22);
	}

	if (size.x > 0.0 && kind != 6 && kind < 17 && kind != 2 && kind != 4 && kind != 12) {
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
	// Bumps, from how the height changes across the screen.
	vec3 n = normalize(NORMAL);
	vec3 across = dFdx(VERTEX);
	vec3 down = dFdy(VERTEX);
	vec3 r1 = cross(down, n);
	vec3 r2 = cross(n, across);
	float det = dot(across, r1);
	vec3 slope = sign(det) * (dFdx(lift) * r1 + dFdy(lift) * r2);
	NORMAL = normalize(abs(det) * n - slope * smoothstep(90.0, 20.0, far));

	// Blue light from the sky, warm light back up off the ground.
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	vec3 soft = mix(below * below, above * above, up * 0.5 + 0.5) * shade;
	float fog = smoothstep(110.0, 620.0, far) * 0.8;
	ALBEDO = c * (1.0 - fog) * mix(1.0, shade, 0.5);
	EMISSION = haze * haze * fog * 0.9 + c * soft * 0.95 * (1.0 - fog);
	ROUGHNESS = rough;
	SPECULAR = shine * (1.0 - fog);
	if (kind == 17) {
		ALBEDO = c * 0.3;
		EMISSION = tint * 0.85;
	}
}
"

static var _paint: ShaderMaterial
static var _models := {}

var _course: Course
var _looks := {}
var _swaps := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_looks = piece.data.get("looks", {})
	_swaps = piece.data.get("models", {})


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
		node.material_override = _look_material()
		if node.has_meta("model"):
			node.multimesh.mesh = _model(str(node.get_meta("model")))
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
	var swap := str(node.get_meta("model", _swaps.get(_kind_of(owned), "")))
	if swap and mesh and _model(swap):
		if mesh is CylinderMesh:
			node.set_meta("model_scale", Vector3(mesh.bottom_radius, mesh.height / 2.0, mesh.bottom_radius))
		_wear(node, _model(swap))
		return
	if node is CSGShape3D:
		node.set("material", _look_material())
	else:
		node.material_override = _look_material()
	node.set_instance_shader_parameter("base", _color_of(before))
	node.set_instance_shader_parameter("look", maxi(0, LOOKS.find(look)))
	node.set_instance_shader_parameter("box", mesh.size if mesh is BoxMesh else Vector3.ZERO)


## Shows a model in place of the plain shape. It hangs off the shape's own node, so it
## still moves and wobbles with it.
func _wear(node: MeshInstance3D, model: Mesh) -> void:
	node.mesh = null
	var shown := MeshInstance3D.new()
	shown.set_meta("dressed", true)
	shown.mesh = model
	shown.scale = node.get_meta("model_scale", Vector3.ONE)
	shown.position = node.get_meta("model_shift", Vector3.ZERO)
	shown.material_override = _look_material()
	shown.rotation.y = float(hash(str(node.global_position.snappedf(0.1))) % 628) / 100.0 if node.get_parent() is Contraptions.Bumper else 0.0
	node.add_child(shown)
	shown.set_instance_shader_parameter("look", 99)


## Read straight from the file, so a new model can turn up without a new build.
func _model(file: String) -> Mesh:
	if not _models.has(file):
		_models[file] = null
		var path := _course.gadget_folder.path_join("../models").path_join(file + ".glb").simplify_path()
		var state := GLTFState.new()
		var reader := GLTFDocument.new()
		if file.is_valid_filename() and FileAccess.file_exists(path) and reader.append_from_file(path, state) == OK:
			var scene := reader.generate_scene(state)
			for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				_models[file] = part.mesh
			scene.free()
		if _models[file] == null:
			_course.problem.emit("The model %s couldn't be read" % file)
	return _models[file]


func _kind_of(piece: Piece) -> String:
	return piece.id.rstrip("0123456789").rstrip("-") if piece else ""


func _look_of(piece: Piece) -> String:
	if piece == null:
		return "card"
	var kind := _kind_of(piece)
	return str(_looks.get(kind, _looks.get(piece.data.get("type"), "card")))


func _color_of(look: Material) -> Color:
	if look is StandardMaterial3D:
		return look.albedo_color
	if look is ShaderMaterial and look.get_shader_parameter("base") is Color:
		return look.get_shader_parameter("base")
	return Color("c99a62")


## One material for the lot, so the laptop draws it all in few goes.
func _look_material() -> ShaderMaterial:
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
		var layers: Array[Image] = []
		for file: String in TEXTURES:
			var path := _course.gadget_folder.path_join("../textures").path_join(file + ".png").simplify_path()
			var picture := Image.load_from_file(path) if FileAccess.file_exists(path) else null
			if picture == null:
				_course.problem.emit("The texture %s couldn't be read" % file)
				picture = Image.create_empty(512, 512, false, Image.FORMAT_RGB8)
				picture.fill(Color(0.5, 0.5, 0.5))
			picture.convert(Image.FORMAT_RGB8)
			picture.generate_mipmaps()
			layers.append(picture)
		var detail := Texture2DArray.new()
		detail.create_from_images(layers)
		_paint.set_shader_parameter("detail", detail)
	return _paint
