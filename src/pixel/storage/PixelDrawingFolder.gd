class_name PixelDrawingFolder
extends RefCounted

## Chooses where .saksm drawings are kept: in the same folder as the game, so
## they are easy to find and travel with it. Some places can't be written to
## (Program Files, a mounted .dmg, a locked-down school PC); there, and when
## running from the Godot editor, drawings go to Documents instead. In a web
## browser only user:// survives a page refresh, so drawings go there.

const DOCUMENTS_FOLDER_NAME := "Pixel Editor"
const FALLBACK_FOLDER := "user://pixel_drawings"
const WRITE_TEST_NAME := ".hcm_write_test_%d"
const MAC_BUNDLE_SUFFIX := ".app/Contents/MacOS"

static func choose() -> String:
	if OS.has_feature("web"):
		return FALLBACK_FOLDER
	if not OS.has_feature("editor"):
		var beside := beside_executable(OS.get_executable_path())
		if can_write_in(beside):
			return beside
	return _documents_folder()

## The folder the player sees the game in. On a Mac the executable is hidden
## inside the .app bundle, so this is the folder that holds the bundle.
static func beside_executable(executable_path: String) -> String:
	var folder := normalized(executable_path).get_base_dir()
	if folder.ends_with(MAC_BUNDLE_SUFFIX):
		return folder.trim_suffix(MAC_BUNDLE_SUFFIX).get_base_dir()
	return folder

## Try a real write: permissions, read-only disks and Windows' ransomware
## protection can each refuse one, and only trying reveals all of them.
static func can_write_in(folder: String) -> bool:
	var test_path := folder.path_join(WRITE_TEST_NAME % Time.get_ticks_usec())
	var file := FileAccess.open(test_path, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_string("test")
	file.close()
	DirAccess.remove_absolute(test_path)
	return written

## Windows hands over paths with backslashes; use one spelling everywhere.
static func normalized(path: String) -> String:
	return path.replace("\\", "/") if OS.has_feature("windows") else path

## Whether both name the same folder. Windows and macOS ignore upper/lower case.
static func is_same(first: String, second: String) -> bool:
	var a := normalized(first).simplify_path()
	var b := normalized(second).simplify_path()
	if OS.has_feature("windows") or OS.has_feature("macos"):
		return a.nocasecmp_to(b) == 0
	return a == b

static func _documents_folder() -> String:
	var documents := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if not documents.is_empty():
		var wanted := documents.path_join(DOCUMENTS_FOLDER_NAME)
		if DirAccess.make_dir_recursive_absolute(wanted) == OK and can_write_in(wanted):
			return wanted
	return ProjectSettings.globalize_path(FALLBACK_FOLDER)
