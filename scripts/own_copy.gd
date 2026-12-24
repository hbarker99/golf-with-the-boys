extends Node
## Makes the game run from a copy of its own .pck file. A new version is copied over
## the original while the game is open, and gadgets are compiled against the game's
## code whenever one changes. Read from a file that is no longer the same, none of
## them would work. This has to be the first thing that loads.

const FOLDER := "user://running"


func _init() -> void:
	var pack := path()
	if pack.is_empty() or not FileAccess.file_exists(pack):
		return
	DirAccess.make_dir_recursive_absolute(FOLDER)
	# The copy may still be in use by a game that is just closing, so take a new name.
	for old in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(old))
	var copy := FOLDER.path_join("%s-%d.pck" % [FileAccess.get_md5(pack).left(8), OS.get_process_id()])
	if DirAccess.copy_absolute(pack, ProjectSettings.globalize_path(copy)) == OK:
		ProjectSettings.load_resource_pack(copy)


## Where a new version of the game turns up. Empty in the Godot editor.
static func path() -> String:
	for each in OS.get_cmdline_user_args():
		if each.begins_with("--pack="):
			return each.trim_prefix("--pack=")
	return "" if OS.has_feature("editor") else OS.get_executable_path().get_basename() + ".pck"
