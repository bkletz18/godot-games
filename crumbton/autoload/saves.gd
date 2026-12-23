extends Node
## Reads and writes the save file. It is plain JSON, so you can open it and look.

signal save_failed(message: String)

const SAVE_PATH := "user://crumbton.json"
const TEST_PATH := "user://crumbton-test.json"

var path := SAVE_PATH


func has_save() -> bool:
	return FileAccess.file_exists(path)


func write(data: Dictionary) -> void:
	# Write to a second file first, so a crash can't leave a half-written save.
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		save_failed.emit("Couldn't save your game")
		return
	file.store_string(JSON.stringify(data))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)


func read() -> Dictionary:
	if not has_save():
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func keep_old(data: Dictionary) -> void:
	## Keeps a copy of a save from before version 4, in case you ever want to go back.
	if int(data.get("version", 1)) < 4:
		var f := FileAccess.open(path.replace(".json", "-before-v4.json"), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(data))
