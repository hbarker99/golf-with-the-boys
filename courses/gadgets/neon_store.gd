extends RefCounted
## The models and pictures of the neon holes. Each is read once and then shared, and a ride
## can have those of the next hole read in the background while this one is played.
## Nobody may change what is in here: paint goes over the meshes, not in them.

## By file: mesh by name for a model, and a texture for a picture.
static var _read := {}
static var _lock := Mutex.new()


## The meshes in a model by name. Empty if it doesn't work.
static func model(path: String) -> Dictionary:
	var found: Dictionary = _find(path, {})
	if found:
		return found
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return {}
	var scene := document.generate_scene(state)
	for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		found[str(each.name)] = each.mesh
	scene.free()
	return _keep(path, found)


## Null if it is missing.
static func picture(path: String) -> Texture2D:
	var found: Texture2D = _find(path, null)
	if found:
		return found
	var image := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if image == null:
		return null
	image.generate_mipmaps()
	return _keep(path, ImageTexture.create_from_image(image))


## Every file that the look of a course is made of, going by its pieces.
static func needs(pieces: Array, gadgets: String) -> PackedStringArray:
	var models := gadgets.path_join("../models").simplify_path()
	var textures := gadgets.path_join("../textures").simplify_path()
	var starts := []
	for piece: Dictionary in pieces:
		if str(piece.get("file", "")) == "pin_look.gd":
			starts.append("pin-")
		elif str(piece.get("file", "")) == "city_look.gd":
			var called := str(piece.get("model", "street"))
			starts.append_array(["neon-%s." % called, "neon-%s-" % called, called + "-"])
	var paths := PackedStringArray()
	for folder: String in [models, textures]:
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() in ["glb", "png", "jpg"] and starts.any(func(start: String) -> bool: return file.begins_with(start)):
				paths.append(folder.path_join(file))
	return paths


static func read(path: String) -> void:
	if path.ends_with(".glb"):
		model(path)
	else:
		picture(path)


static func _find(path: String, otherwise: Variant) -> Variant:
	_lock.lock()
	var found: Variant = _read.get(path, otherwise)
	_lock.unlock()
	return found


## Whoever was first wins, so that there is only one of it.
static func _keep(path: String, made: Variant) -> Variant:
	_lock.lock()
	if not _read.has(path):
		_read[path] = made
	var kept: Variant = _read[path]
	_lock.unlock()
	return kept
