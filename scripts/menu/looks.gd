class_name Looks
## Everything a ball can wear, what it costs, and how it is drawn. All of it is only
## for show: nothing here touches how a ball moves.

const COLORS := {
	"Bone": "fbfaf5", "Mustard": "f0b429", "Sky": "5aa2e8", "Pink": "ee6fa8", "Grass": "62c274",
	"Lilac": "a98be0", "Orange": "ef7d3c", "Teal": "4fd0c5", "Red": "dd4b3e",
	"Lime": "b8d430", "Plum": "7b3f8f", "Navy": "2f4fa8", "Coal": "2b2f37"}
## What each thing costs. Anything at 0 is yours from the start.
const STOCK := {
	"pattern": {"Plain": 0, "Band": 0, "Spots": 40, "Beach ball": 60, "Football": 80, "Lucky eight": 120, "Not amused": 150, "Eyeball": 200},
	"trail": {"None": 0, "Smoke": 0, "Paint": 80, "Bubbles": 100, "Sparks": 150, "Fire": 200, "Loo roll": 250},
	"hat": {"None": 0, "Flat cap": 0, "Traffic cone": 80, "Propeller": 120, "Rubber duck": 180, "Viking": 200, "Smaller ball": 300, "Crown": 1000},
	"sink": {"A quiet nod": 0, "One sad popper": 0, "Confetti": 80, "Lost balloon": 120, "Small volcano": 220, "Fireworks": 300}}
const NAMES: Array[String] = [
	"Big Dave", "Shanks", "Gaz", "The Accountant", "Bogey", "Kevin", "Sandy", "Mulligan", "Uncle Rob", "Whoops", "Par Tea", "Divot",
	"Nan", "Two Putts", "The Vicar", "Lefty", "Grandad", "Chip"]
const PARTY: Array[Color] = [Color("e4513b"), Color("f0b429"), Color("5aa2e8"), Color("62c274"), Color("ee6fa8"), Color("fbfaf5")]
const SKIN := """
shader_type spatial;
uniform vec4 one : source_color;
uniform vec4 two : source_color;
uniform int pattern = 0;
uniform sampler2D dimples : hint_normal, filter_linear_mipmap_anisotropic;
varying vec3 p;
void vertex() {
	p = VERTEX;
}
// How far `v` is past `edge`, softened over one pixel.
float past(float edge, float v) {
	float w = max(fwidth(v), 0.0005);
	return smoothstep(edge - w, edge + w, v);
}
float ring(vec2 q, vec2 at, float r, float w) {
	return 1.0 - past(w, abs(length(q - at) - r));
}
void fragment() {
	vec3 n = normalize(p);
	vec3 a = abs(n);
	vec4 ink = vec4(0.016, 0.019, 0.026, 1.0);
	vec4 c = one;
	if (pattern == 1) {
		c = mix(two, one, past(0.3, a.y));
	} else if (pattern == 2) {
		float near = -1.0;
		for (int i = 0; i < 22; i++) {
			float y = 1.0 - (float(i) + 0.5) / 11.0;
			float t = float(i) * 2.399963;
			near = max(near, dot(n, vec3(cos(t) * sqrt(1.0 - y * y), y, sin(t) * sqrt(1.0 - y * y))));
		}
		c = mix(one, two, past(0.945, near));
	} else if (pattern == 3) {
		c = mix(one, two, step(1.0, mod(floor((atan(n.z, n.x) / PI + 1.0) * 3.0 + 0.5), 2.0)));
	} else if (pattern == 4) {
		float near = max(max(a.y + a.z * 1.618, a.x + a.y * 1.618), a.z + a.x * 1.618) / 1.902;
		c = mix(one, two, past(0.935, near));
	} else if (pattern == 5) {
		c = mix(one, two, past(0.86, n.z));
		if (n.z > 0.0) {
			// The figure has to show up on a dark spot too.
			vec4 figure = dot(two.rgb, vec3(0.3, 0.6, 0.1)) < 0.08 ? vec4(0.95, 0.93, 0.88, 1.0) : ink;
			c = mix(c, figure, max(ring(n.xy, vec2(0.0, 0.105), 0.085, 0.034), ring(n.xy, vec2(0.0, -0.1), 0.11, 0.036)));
		}
	} else if (pattern == 6 && n.z > 0.0) {
		float eyes = 1.0 - past(0.085, length(vec2(abs(n.x) - 0.26, n.y - 0.08)));
		float brows = (1.0 - past(0.036, abs(n.y - 0.25))) * (1.0 - past(0.14, abs(abs(n.x) - 0.26)));
		float mouth = (1.0 - past(0.036, abs(n.y + 0.28))) * (1.0 - past(0.21, abs(n.x)));
		c = mix(c, two, max(eyes, max(brows, mouth)));
	} else if (pattern == 7) {
		c = mix(one, two, past(0.8, n.z));
		c = mix(c, ink, past(0.95, n.z));
		if (n.z > 0.0) {
			c = mix(c, vec4(1.0), 1.0 - past(0.075, length(n.xy - vec2(0.11, 0.12))));
		}
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 0.4;
	NORMAL_MAP = texture(dimples, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
}
"""

static var _shader: Shader
static var _skins := {}
static var _hats: Node


## A whole look, with anything missing or unknown filled in. `index` is the player.
static func whole(look: Dictionary, index := 0) -> Dictionary:
	var codes := COLORS.values()
	# Everyone starts out in a colour of their own.
	var second: String = COLORS.Coal if index % 2 else COLORS.Bone
	if index == 0:
		second = COLORS.Red
	elif index == 11:
		second = COLORS.Mustard
	var made := {
		"color": codes[index % 12], "second": second,
		"pattern": "Band", "trail": "None", "hat": "None", "sink": "A quiet nod"}
	for key: String in made:
		var given := str(look.get(key, ""))
		if given in (STOCK[key] if STOCK.has(key) else codes):
			made[key] = given
	return made


static func price(kind: String, what: String) -> int:
	return STOCK[kind][what]


static func skin(look: Dictionary) -> ShaderMaterial:
	var key := [look.color, look.second, look.pattern]
	if not _skins.has(key):
		if _shader == null:
			_shader = Shader.new()
			_shader.code = SKIN
		var made := ShaderMaterial.new()
		made.shader = _shader
		made.set_shader_parameter("one", Color(look.color))
		made.set_shader_parameter("two", Color(look.second))
		made.set_shader_parameter("pattern", (STOCK.pattern as Dictionary).keys().find(look.pattern))
		made.set_shader_parameter("dimples", preload("res://menu/dimples.png"))
		_skins[key] = made
	return _skins[key]


## A hat for a ball of radius 1, or null for none.
static func hat(what: String) -> Node3D:
	if _hats == null:
		_hats = preload("res://menu/hats.glb").instantiate()
		paint(_hats)
	var found := _hats.find_child(what.replace(" ", "_"), true, false)
	return found.duplicate() if found else null


## The models only say what kind of stuff each part is made of. This is the stuff.
static func paint(root: Node) -> void:
	for each: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var kind := each.mesh.surface_get_material(0).resource_name
		if kind.begins_with("picture"):
			continue
		var made := StandardMaterial3D.new()
		made.vertex_color_use_as_albedo = true
		made.vertex_color_is_srgb = true
		made.roughness = 0.85
		if kind == "metal":
			made.metallic = 0.45
			made.roughness = 0.4
		elif kind == "lit":
			made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		elif kind == "lava":
			made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			made.vertex_color_use_as_albedo = false
			made.albedo_color = Color("ff8c28")
		each.material_override = made


# --- Trails and celebrations ----------------------------------------------

## One puff behind a rolling ball. `size` is the ball's radius, `way` where it is going.
static func trail(bits: Bits, look: Dictionary, at: Vector3, up: Vector3, way: Vector3, size: float) -> void:
	var foot := at - up * size * 0.97
	var flat := Basis.looking_at(way, up) if way.length() > 0.01 and absf(way.normalized().dot(up)) < 0.99 else Basis.IDENTITY
	match str(look.trail):
		"Smoke":
			bits.add({"at": at, "go": _any(0.3, size) + up * 0.7 * size, "size": 0.45 * size, "grow": 1.4, "life": 1.1,
				"color": [Color("d9d6d0"), Color("bdb9b3"), Color("f3f1ea")].pick_random()})
		"Fire":
			bits.add({"at": at + _any(0.3, size), "go": _any(0.4, size) + up * 1.8 * size, "size": 0.6 * size, "life": 0.65,
				"color": [Color("ff5a1f"), Color("ff9a24"), Color("ffd23c")].pick_random()})
		"Bubbles":
			if randf() < 0.45:
				bits.add({"at": at, "go": _any(0.5, size) + up * randf_range(0.9, 1.9) * size, "size": randf_range(0.15, 0.45) * size,
					"life": 1.6, "color": [Color("bff1fb"), Color("e9fcff"), Color("8fdcf0")].pick_random()})
		"Paint":
			bits.add({"box": true, "flat": true, "at": foot, "turn": flat, "shape": Vector3(1.1, 0.02, 0.9) * size, "life": 1.9, "color": Color(look.color)})
		"Loo roll":
			bits.add({"box": true, "flat": true, "at": foot, "turn": flat, "shape": Vector3(0.85, 0.02, 0.9) * size, "life": 2.1,
				"color": [Color.WHITE, Color("eceae4")].pick_random()})
		"Sparks":
			for i in 2:
				bits.add({"at": at - up * size * 0.9, "go": _any(2.4, size) + up * randf_range(2.0, 4.5) * size, "fall": up * -11.0 * size,
					"size": 0.12 * size, "life": 0.7, "color": [Color("fff6c9"), Color("ffc93c"), Color("ff9a24")].pick_random()})


## What happens when a ball goes in. `size` is how big, where 1 fills the menu's stand.
static func party(bits: Bits, look: Dictionary, at: Vector3, up: Vector3, size: float) -> void:
	var down := -up * size
	match str(look.sink):
		"Confetti":
			for i in 190:
				_paper(bits, at, _any(4.4, size) * 0.9 + up * randf_range(7.0, 14.0) * size, down, size, 0.26)
		"One sad popper":
			for i in 4:
				_paper(bits, at, _any(0.8, size) + up * randf_range(4.2, 5.4) * size, down, size, 0.34)
		"Fireworks":
			var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
			var spots: Array[Vector2] = [Vector2(-2.4, 4.2), Vector2(1.6, 5.0), Vector2(0.0, 3.4)]
			for i in 3:
				var middle := at + (side * spots[i].x + up * spots[i].y) * size
				var tint: Color = PARTY[i * 2 % 5]
				bits.later(i * 0.45, func() -> void:
					for k in 90:
						bits.add({"at": middle, "go": _any(1.0, 1.0).normalized() * randf_range(4.6, 6.2) * size, "fall": down * 2.5, "drag": 1.7,
							"size": 0.2 * size, "life": 1.3, "color": tint if randf() < 0.5 else Color("fff3d0")}))
		"Small volcano":
			for i in 26:
				bits.later(i * 0.045, func() -> void:
					for k in 6:
						bits.add({"at": at + _any(0.4, size), "go": _any(1.8, size) + up * randf_range(6.0, 10.0) * size, "fall": down * 13.0,
							"size": 0.42 * size, "life": 1.4, "color": [Color("ff4d14"), Color("ff8a1c"), Color("ffd23c"), Color("5a2d3f")].pick_random()}))
		"Lost balloon":
			var drift := up * 2.0 * size + _any(0.35, size)
			bits.add({"flat": true, "at": at, "go": drift, "size": 1.0, "shape": Vector3(1.5, 1.8, 1.5) * size, "life": 4.2, "color": Color(look.color)})
			bits.add({"box": true, "flat": true, "at": at + down * 1.55, "go": drift, "shape": Vector3(0.03, 1.4, 0.03) * size, "life": 4.2, "color": Color.WHITE})


static func _paper(bits: Bits, at: Vector3, go: Vector3, down: Vector3, size: float, wide: float) -> void:
	bits.add({"box": true, "at": at, "go": go, "fall": down * 7.0, "drag": 1.4, "shape": Vector3(1.0, 0.08, 0.6) * wide * size,
		"life": 2.6, "spin": randf_range(5.0, 11.0), "color": PARTY.pick_random()})


static func _any(reach: float, size: float) -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * reach * size
