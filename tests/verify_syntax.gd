extends Node
## Loads every GDScript and PackedScene in res://scripts, res://scenes, and res://tests inside a live SceneTree
## (so Autoloads like GameState and QuestManager are active) and verifies zero parse/compile errors.

var _checked: int = 0
var _failed: int = 0


func _walk_dir(res_dir: String, out_files: Array[String]) -> void:
	var da := DirAccess.open(res_dir)
	if da == null:
		return
	da.list_dir_begin()
	while true:
		var fn := da.get_next()
		if fn.is_empty():
			break
		if fn.begins_with("."):
			continue
		var full := res_dir.path_join(fn)
		if da.current_is_dir():
			_walk_dir(full, out_files)
		elif fn.ends_with(".gd") or fn.ends_with(".tscn"):
			out_files.append(full)
	da.list_dir_end()


func _ready() -> void:
	var files: Array[String] = []
	for root_dir: String in ["res://scripts", "res://scenes", "res://tests"]:
		_walk_dir(root_dir, files)
	files.sort()

	for path: String in files:
		if path == "res://tests/verify_syntax.gd" or path == "res://tests/verify_syntax.tscn":
			continue
		_checked += 1
		var res: Resource = ResourceLoader.load(path)
		if res == null:
			_failed += 1
			printerr("FAIL: Failed to load %s" % path)
		elif path.ends_with(".gd") and not (res is GDScript):
			_failed += 1
			printerr("FAIL: Not a GDScript %s" % path)
		elif path.ends_with(".tscn") and not (res is PackedScene):
			_failed += 1
			printerr("FAIL: Not a PackedScene %s" % path)

	print("=== VERIFY SYNTAX SUMMARY: checked=%d failed=%d ===" % [_checked, _failed])
	if _failed == 0 and _checked > 0:
		print("SYNTAX_PASS")
		get_tree().quit(0)
	else:
		print("SYNTAX_FAIL")
		get_tree().quit(1)
