extends RefCounted
## Not a gadget: the castle yard's gadgets use it to find the height of the lawn. They all
## share one place and turn with the lawn, so x is across the yard and -z along it.

static var _known := {}


## The height a ball rolls at, with the dirt of the jousting track on top of the lawn.
static func height(course: Course, file: String, x: float, z: float) -> float:
	var up := lawn_height(course, file, x, z)
	if course.has_meta(&"yard_track"):
		up += maxf(0.0, dirt(course.get_meta(&"yard_track"), x, z))
	return up


## How far the dirt stands above the lawn. Below 0 it is under it: past the edges it dips
## into the lawn, so that there is no step to roll over.
static func dirt(track: Dictionary, x: float, z: float) -> float:
	var over: Rect2 = track.over
	var edge := minf(minf(x - over.position.x, over.end.x - x), minf(z - over.position.y, over.end.y - z))
	if edge <= 0.0:
		return -0.15
	var high: float = track.high
	# Hooves have been up and down it all day: long waves along it, never quite straight
	# across, and a lump here and there.
	var waves := sin(z * TAU / 7.3 + 1.1 * sin(x * 0.42)) * 0.5 + 0.5
	var lumps := maxf(0.0, sin(x * 0.93 + 0.6 * sin(z * 0.21)) * sin(z * 0.61 + x * 0.17))
	return lerpf(-0.15, 0.07 + high * (0.62 * waves + 0.38 * lumps), smoothstep(0.0, 1.8, edge))


static func lawn_height(course: Course, file: String, x: float, z: float) -> float:
	if not _known.has(file):
		var from := course.ground(file)
		if from.is_empty():
			return 0.0
		_known[file] = {"rows": Ground._smooth(from.heights), "fine": float(from.step) / Ground.CUTS, "corner": from.corner}
	var lawn: Dictionary = _known[file]
	var rows: Array[PackedFloat32Array] = lawn.rows
	var across := clampf((x - float(lawn.corner[0])) / float(lawn.fine), 0.0, rows[0].size() - 1.001)
	var down := clampf((z - float(lawn.corner[1])) / float(lawn.fine), 0.0, rows.size() - 1.001)
	var i := int(across)
	var j := int(down)
	return lerpf(lerpf(rows[j][i], rows[j][i + 1], across - i), lerpf(rows[j + 1][i], rows[j + 1][i + 1], across - i), down - j)
