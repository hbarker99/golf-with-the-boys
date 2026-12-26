extends RefCounted
## Not a gadget: the castle yard's gadgets use it to find the height of the lawn. They all
## share one place and turn with the lawn, so x is across the yard and -z along it.

static var _known := {}


static func height(course: Course, file: String, x: float, z: float) -> float:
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
