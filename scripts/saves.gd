extends Node
## Crew saves. The host owns the save; friends who join don't need a copy.
##
## Each save is one JSON file in user://saves/. The "meta" block is what the
## load screen shows, "world" is whatever world.gd hands us.

const DIR := "user://saves"
const VERSION := 1

## The save the current session writes to. Empty = unsaved session.
var current_id := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


func list_saves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return out
	for file in dir.get_files():
		if not file.ends_with(".json"):
			continue
		var data := read(file.get_basename())
		if data.is_empty():
			continue
		var meta: Dictionary = data.get("meta", {})
		meta["id"] = file.get_basename()
		out.append(meta)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("last_played", 0)) > float(b.get("last_played", 0)))
	return out


func most_recent() -> Dictionary:
	var all := list_saves()
	return all[0] if not all.is_empty() else {}


## Makes a fresh save and returns its id.
func create(barge_name: String) -> String:
	var clean := barge_name.strip_edges().left(32)
	if clean.is_empty():
		clean = "The Optimist"
	var id := "%d_%04d" % [int(Time.get_unix_time_from_system()), randi() % 10000]
	var now := Time.get_unix_time_from_system()
	var data := {
		"version": VERSION,
		"meta": {
			"name": clean,
			"created": now,
			"last_played": now,
			"playtime": 0.0,
			"money": 0,
			"hauls": 0,
		},
		"world": {},
	}
	if not _write_file(id, data):
		return ""
	return id


func read(id: String) -> Dictionary:
	var path := _path(id)
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Save %s is unreadable, skipping it" % id)
		return {}
	return parsed


## Writes the world state into a save, keeping its name and created date.
func write_world(id: String, world_data: Dictionary, playtime: float) -> bool:
	if id.is_empty():
		return false
	var data := read(id)
	if data.is_empty():
		return false
	var meta: Dictionary = data["meta"]
	meta["last_played"] = Time.get_unix_time_from_system()
	meta["playtime"] = playtime
	meta["money"] = world_data.get("money", 0)
	meta["hauls"] = world_data.get("hauls", 0)
	data["version"] = VERSION
	data["world"] = world_data
	return _write_file(id, data)


func delete(id: String) -> void:
	DirAccess.remove_absolute(_path(id))
	DirAccess.remove_absolute(_path(id) + ".bak")
	if current_id == id:
		current_id = ""


func rename(id: String, new_name: String) -> void:
	var data := read(id)
	if data.is_empty() or new_name.strip_edges().is_empty():
		return
	data["meta"]["name"] = new_name.strip_edges().left(32)
	_write_file(id, data)


func _path(id: String) -> String:
	return "%s/%s.json" % [DIR, id]


func _write_file(id: String, data: Dictionary) -> bool:
	# write to a temp file then swap, so a crash mid-save can't eat the crew's progress
	var path := _path(id)
	var tmp := path + ".tmp"
	DirAccess.make_dir_recursive_absolute(DIR)  # in case it's been cleared away since we started
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Couldn't write save %s (error %d)" % [id, FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK


static func format_playtime(seconds: float) -> String:
	var mins := int(seconds / 60.0)
	if mins < 60:
		return "%d min" % mins
	return "%d h %02d min" % [mins / 60, mins % 60]


static func format_date(unix: float) -> String:
	var bias_min: int = Time.get_time_zone_from_system().get("bias", 0)
	var d := Time.get_datetime_dict_from_unix_time(int(unix) + bias_min * 60)
	return "%04d-%02d-%02d %02d:%02d" % [d["year"], d["month"], d["day"], d["hour"], d["minute"]]
