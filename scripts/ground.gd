class_name Ground
## Hilly ground from a file of heights, one per corner of a square grid.
## `paint` has a letter for every corner: g for grass, c for cobbles, r for rock.
## It is only paint. The ball treats all of it as grass, unless a `surface` lies on top.

const PAINT := {"g": Color("4f9a45"), "c": Color("a59bb0"), "r": Color("74506a")}
## Steeper than this is bare rock, whatever it is painted.
const STEEP := 0.62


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
	for j in rows.size() - 1:
		for i in (rows[j] as Array).size() - 1:
			var a := Vector3(i * step, rows[j][i], j * step)
			var b := Vector3((i + 1) * step, rows[j][i + 1], j * step)
			var c := Vector3((i + 1) * step, rows[j + 1][i + 1], (j + 1) * step)
			var d := Vector3(i * step, rows[j + 1][i], (j + 1) * step)
			if maxf(maxf(a.y, b.y), maxf(c.y, d.y)) < bottom:
				continue
			var kind: String = (paint[j] as String)[i] if j < paint.size() else "g"
			var shade := 0.94 + 0.12 * float((i + j) % 2)
			for face: Array in [[a, b, d], [b, c, d]]:
				var side: Vector3 = face[1] - face[0]
				var normal := side.cross(face[2] - face[0]).normalized() * -1.0
				var color: Color = PAINT.get("r" if normal.y < STEEP else kind, PAINT.g)
				for corner: Vector3 in face:
					faces.append(corner)
					normals.append(normal)
					colors.append((color * shade).srgb_to_linear())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var shape_mesh := ArrayMesh.new()
	shape_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Build.mesh(parent, shape_mesh, Vector3.ZERO, Build.grid_material(Color.WHITE))
	var body := StaticBody3D.new()
	parent.add_child(body)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	Build.collision(body, shape)
	return true
