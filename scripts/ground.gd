class_name Ground
## Hilly ground from a file of heights, one per corner of a square grid.
## `paint` has a letter for every corner: g for grass, c for cobbles, r for rock.
## It is only paint. The ball treats all of it as grass, unless a `surface` lies on top.

const PAINT := {"g": Color("4f9a45"), "c": Color("a59bb0"), "r": Color("74506a")}
## Steeper than this is bare rock, whatever it is painted.
const STEEP := 0.62
## The heights are joined up with curves, each square being cut in this many.
const CUTS := 3


static func build(parent: Node3D, file: Dictionary) -> bool:
	if not file.get("heights") is Array or file.heights.is_empty():
		return false
	var step := float(file.get("step", 1.5))
	var rows: Array = file.heights
	var paint: Array = file.get("paint", [])
	# Parts below this are left out, to save building what nobody can reach.
	var bottom := float(file.get("bottom", -1000.0))
	var faces := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var smooth := _smooth(rows)
	var fine := step / CUTS
	for j in smooth.size() - 1:
		var near := smooth[j]
		var far := smooth[j + 1]
		for i in near.size() - 1:
			if maxf(maxf(near[i], near[i + 1]), maxf(far[i], far[i + 1])) < bottom:
				continue
			var a := Vector3(i * fine, near[i], j * fine)
			var b := Vector3((i + 1) * fine, near[i + 1], j * fine)
			var c := Vector3((i + 1) * fine, far[i + 1], (j + 1) * fine)
			var d := Vector3(i * fine, far[i], (j + 1) * fine)
			var row := j / CUTS
			var column := i / CUTS
			var kind: String = (paint[row] as String)[column] if row < paint.size() else "g"
			var shade := 0.94 + 0.12 * float((row + column) % 2)
			for face: Array in [[a, b, d], [b, c, d]]:
				var side: Vector3 = face[1] - face[0]
				var normal := side.cross(face[2] - face[0]).normalized() * -1.0
				var color: Color = (PAINT.get("r" if normal.y < STEEP else kind, PAINT.g) * shade).srgb_to_linear()
				for corner: Vector3 in face:
					faces.append(corner)
					normals.append(normal)
					colors.append(color)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var shape_mesh := ArrayMesh.new()
	shape_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Build.mesh(parent, shape_mesh, Vector3.ZERO, Build.grid_material(Color.WHITE)).set_meta("ground", true)
	var body := StaticBody3D.new()
	parent.add_child(body)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	Build.collision(body, shape)
	return true


## Heights on the finer grid. Every height in the file stays exactly where it is,
## and flat stretches stay flat right up to the edge of a slope.
static func _smooth(rows: Array) -> Array[PackedFloat32Array]:
	var across: Array[PackedFloat32Array] = []
	for row: Array in rows:
		across.append(_curve(PackedFloat32Array(row)))
	var made: Array[PackedFloat32Array] = []
	for j in (rows.size() - 1) * CUTS + 1:
		var line := PackedFloat32Array()
		line.resize(across[0].size())
		made.append(line)
	for i in across[0].size():
		var column := PackedFloat32Array()
		for line in across:
			column.append(line[i])
		column = _curve(column)
		for j in column.size():
			made[j][i] = column[j]
	return made


## A curve through every point that never goes above or below its neighbours.
static func _curve(points: PackedFloat32Array) -> PackedFloat32Array:
	var count := points.size()
	var slopes := PackedFloat32Array()
	slopes.resize(count)
	for i in range(1, count - 1):
		var back := points[i] - points[i - 1]
		var on := points[i + 1] - points[i]
		slopes[i] = 2.0 * back * on / (back + on) if back * on > 0.0 else 0.0
	var made := PackedFloat32Array()
	for i in count - 1:
		var rise := points[i + 1] - points[i]
		for cut in CUTS:
			var t := float(cut) / CUTS
			made.append(points[i] + t * (slopes[i] + t * (
				3.0 * rise - 2.0 * slopes[i] - slopes[i + 1] + t * (slopes[i] + slopes[i + 1] - 2.0 * rise))))
	made.append(points[count - 1])
	return made
