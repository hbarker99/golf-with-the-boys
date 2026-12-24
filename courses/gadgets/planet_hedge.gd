extends StaticBody3D
## A hedge that goes right round a planet, with gaps to get through. `on` is the planet's id,
## `axis` the direction it goes round and `angle` how many degrees from there it stands.
## `gaps` are where the openings are, in degrees round from straight ahead, each `wide`
## metres. `high` is how tall it is.

const PART := 1.3
const THICK := 0.9

var _course: Course
var _piece: Piece


func setup(piece: Piece) -> void:
	_course = piece.course
	_piece = piece


func _ready() -> void:
	var on: Piece = _course.pieces.get(str(_piece.data.get("on", "")))
	if on == null:
		return
	var radius := on.number("radius", 10.0)
	global_transform = Transform3D(Basis(), on.global_position)
	var axis := Piece.to_vector(_piece.data.get("axis"), Vector3.UP).normalized()
	var lean := deg_to_rad(_piece.number("angle", 60.0))
	var high := _piece.number("high", 1.4)
	var frame := Planet.facing(axis)
	var ring := radius * sin(lean)
	var half := _piece.number("wide", 3.6) / 2.0 / ring
	var gaps: Array[float] = []
	for gap: Variant in _piece.data.get("gaps", []):
		gaps.append(deg_to_rad(float(gap)))
	gaps.sort()
	if gaps.is_empty():
		gaps.append(0.0)
		half = 0.0
	var leaves := Build.material(_piece.color("4d9a45"))
	var posts := Build.material(Color("e9e4d6"))
	for i in gaps.size():
		var from := gaps[i] + half
		var to := gaps[(i + 1) % gaps.size()] - half + (TAU if i == gaps.size() - 1 else 0.0)
		var count := maxi(1, roundi((to - from) * ring / PART))
		var step := (to - from) / count
		for part in count:
			var place := _at(frame, lean, from + step * (part + 0.5), radius)
			var size := Vector3(step * (ring + high) + 0.06, high + 0.5, THICK)
			Build.collision(self, Build.box_shape(size)).transform = place * Transform3D(Basis(), Vector3.UP * (high - 0.5) / 2.0)
			var bush := Build.mesh(self, Build.box_mesh(size), Vector3.ZERO, leaves)
			bush.transform = place * Transform3D(Basis(), Vector3.UP * (high - 0.5) / 2.0)
			var top := Build.mesh(self, Build.sphere_mesh(0.62, 10), Vector3.ZERO, leaves)
			top.transform = place * Transform3D(Basis(), Vector3.UP * (high - 0.18))
		if half > 0.0:
			for end: float in [from, to]:
				var post := _at(frame, lean, end, radius)
				Build.mesh(self, Build.box_mesh(Vector3(0.35, high + 1.4, 1.1)), Vector3.ZERO, posts).transform = post * Transform3D(Basis(), Vector3.UP * high / 2.0)
				Build.collision(self, Build.box_shape(Vector3(0.35, high + 1.4, 1.1))).transform = post * Transform3D(Basis(), Vector3.UP * high / 2.0)


## The ground there, with x along the hedge and z through it.
func _at(frame: Basis, lean: float, round_way: float, radius: float) -> Transform3D:
	var out := frame * (Vector3.UP * cos(lean) + Vector3.FORWARD.rotated(Vector3.UP, -round_way) * sin(lean))
	var along := (frame * Vector3.FORWARD.rotated(Vector3.UP, -round_way - PI / 2.0)).normalized()
	return Transform3D(Basis(along, out, along.cross(out)).orthonormalized(), out * radius)
