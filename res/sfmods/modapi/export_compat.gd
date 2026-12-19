extends RefCounted
## Reading the game's own scenes in the EXPORTED Steam game (for the level
## editor and the TAS). The fork was written against the game's project folder,
## where scenes are text files named x.tscn. In the export they are binary, and
## a folder listing shows x.tscn.remap instead (stage 7, 2026-12-06: the editor
## found no game objects or levels).
##
##   ExportCompat.scene_files(da)        x.tscn names in a folder, export or not
##   ExportCompat.level_name(path)       a level's level_name (root property)
##   ExportCompat.override_parents(path) parents of nodes a scene overrides inside instances
##   ExportCompat.script_constants(sc)   a script's constants, its base scripts' too

const LEVELS_JSON := "res://sfmods/modapi/game_levels.json"   # made by `sfmod modapi-update` from the decompile

static var _names = null


static func scene_files(da: DirAccess) -> PackedStringArray:
	var out := PackedStringArray()
	if da == null:
		return out
	for f in da.get_files():
		var n := f.trim_suffix(".remap")
		if n.ends_with(".tscn") and not out.has(n):
			out.append(n)
	return out


static func level_name(path: String) -> String:
	if _names == null:
		_names = {}
		var d = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_JSON)) if FileAccess.file_exists(LEVELS_JSON) else null
		if d is Dictionary:
			_names = d
	if _names.has(path):
		return str(_names[path])
	var st := _state(path)
	if st == null or st.get_node_count() == 0:
		return ""
	for i in st.get_node_property_count(0):
		if st.get_node_property_name(0, i) == &"level_name":
			return str(st.get_node_property_value(0, i))
	return ""


## The parent paths of nodes the scene sets properties on inside instanced
## scenes (what the fork found as [node] lines with no type= and no instance=).
static func override_parents(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var st := _state(path)
	if st == null:
		return out
	for i in range(1, st.get_node_count()):
		if st.get_node_type(i) == &"" and st.get_node_instance(i) == null and st.get_node_instance_placeholder(i) == "":
			out.append(str(st.get_node_path(i, true)))
	return out


static func _state(path: String) -> SceneState:
	if not ResourceLoader.exists(path):
		return null
	var ps = ResourceLoader.load(path, "PackedScene")
	return ps.get_state() if ps is PackedScene else null


## A script's constants, those of the scripts it extends included. Mod API extends
## some game scripts (items/spikes.gd, items/spring.gd ...): load() and
## get_script() then give Mod API's extension, and its own constant map lacks the
## game's (spikes' "sprites": the Art Studio found no spikes, 2026-12-08).
##   ExportCompat.script_constants(script)   {name: value}, nearest script first
static func script_constants(sc: Script) -> Dictionary:
	var out := {}
	var s := sc
	while s != null:
		var m := s.get_script_constant_map()
		for k in m:
			if not out.has(k):
				out[k] = m[k]
		s = s.get_base_script()
	return out
