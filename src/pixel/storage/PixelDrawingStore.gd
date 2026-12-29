class_name PixelDrawingStore
extends RefCounted

## Owns the folder of .saksm files and remembers which one is open. Opening,
## dropping or starting a drawing never overwrites another drawing's file.
## Both paths are passed in so tests can use a temporary folder.

const DEFAULT_STATE_PATH := "user://pixel_editor.json"
const NEW_NAME := "drawing"
const STATE_KEY := "current_file"

var folder: String
var current_path: String = ""
var _state_path: String
## What fresh files are called; the character lesson uses its own name.
var _new_name: String

func _init(p_folder: String, p_state_path: String, p_new_name: String = NEW_NAME) -> void:
	folder = p_folder
	_state_path = p_state_path
	_new_name = p_new_name
	current_path = remembered_path(_state_path)
	if current_path.is_empty():
		start_new()
	elif not PixelDrawingFolder.is_same(current_path.get_base_dir(), folder):
		_bring_into_folder()

## The open drawing's path as stored in a state file, or "" when there is none.
static func remembered_path(state_path: String) -> String:
	if not FileAccess.file_exists(state_path):
		return ""
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(state_path))
	return String(parsed.get(STATE_KEY, "")) if parsed is Dictionary else ""

## The open drawing was last kept in another folder: an older version saved in
## Documents, or the game's folder has been moved. Carry on with it in `folder`.
## The file in the other folder is only ever copied, never changed or removed.
func _bring_into_folder() -> void:
	var old_path := current_path
	var same_name := folder.path_join(old_path.get_file())
	if FileAccess.file_exists(same_name):
		var old_is_gone := not FileAccess.file_exists(old_path)
		if old_is_gone or FileAccess.get_file_as_bytes(old_path) == FileAccess.get_file_as_bytes(same_name):
			_set_current(same_name)
			return
	if not FileAccess.file_exists(old_path):
		start_new()
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var copy_path := _unused_path(old_path.get_file().get_basename())
	if DirAccess.copy_absolute(old_path, copy_path) == OK:
		_set_current(copy_path)
	else:
		push_warning("Could not copy %s into %s." % [old_path, folder])

func current_name() -> String:
	return current_path.get_file()

func has_file() -> bool:
	return FileAccess.file_exists(current_path)

## Read the open drawing. Both fields stay empty when nothing is saved yet.
func load_current() -> SaksmFile.ReadResult:
	if not has_file():
		return SaksmFile.ReadResult.new()
	var result := read_file(current_path)
	if not result.error.is_empty():
		result.error = "%s has a mistake. %s" % [current_name(), result.error]
	return result

## Write the open drawing. Returns "" on success or a message to show.
func save(drawing: PixelDrawing, palette: Array[int]) -> String:
	var text := SaksmFile.write(drawing, palette)
	if has_file() and FileAccess.get_file_as_string(current_path) == text:
		return ""
	DirAccess.make_dir_recursive_absolute(current_path.get_base_dir())
	var file := FileAccess.open(current_path, FileAccess.WRITE)
	if file == null:
		return "Could not save %s: %s." % [current_name(), error_string(FileAccess.get_open_error())]
	if not file.store_string(text):
		return "Could not save %s. Is the disk full?" % current_name()
	return ""

## Switch to a fresh file name; the file itself appears on the first SAVE.
func start_new() -> void:
	_set_current(_unused_path(_new_name))

## Open a dropped file. One from elsewhere is copied into our folder first, so
## drawing on it never changes the original. Returns "" or a message to show.
func open_dropped(dropped_path: String) -> String:
	var path := PixelDrawingFolder.normalized(dropped_path)
	if path.get_extension().to_lower() != SaksmFile.EXTENSION:
		return "Only .%s drawings can be dropped here." % SaksmFile.EXTENSION
	var result := read_file(path)
	if not result.error.is_empty():
		return "%s can't be opened. %s" % [path.get_file(), result.error]
	if PixelDrawingFolder.is_same(path.get_base_dir(), folder):
		_set_current(path)
		return ""
	DirAccess.make_dir_recursive_absolute(folder)
	var copy_path := _unused_path(path.get_file().get_basename())
	if DirAccess.copy_absolute(path, copy_path) != OK:
		return "Could not copy %s into %s." % [path.get_file(), folder]
	_set_current(copy_path)
	return ""

static func read_file(path: String) -> SaksmFile.ReadResult:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		var result := SaksmFile.ReadResult.new()
		result.error = "It could not be read."
		return result
	return SaksmFile.read(file.get_as_text())

## "name.saksm", then "name 2.saksm" and so on, whichever is free first.
func _unused_path(base_name: String) -> String:
	var path := folder.path_join("%s.%s" % [base_name, SaksmFile.EXTENSION])
	var number := 2
	while FileAccess.file_exists(path):
		path = folder.path_join("%s %d.%s" % [base_name, number, SaksmFile.EXTENSION])
		number += 1
	return path

func _set_current(path: String) -> void:
	current_path = path
	var file := FileAccess.open(_state_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not remember the open drawing.")
		return
	file.store_string(JSON.stringify({STATE_KEY: current_path}, "\t"))
