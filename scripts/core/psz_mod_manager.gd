class_name PSZModManager
extends Object
## Opt-In Mod & HD Texture Pack Manager for Phantasy Star Zero Godot Port.
##
## Cleanly separates:
##   1. Open-source engine code (res://scripts/, res://scenes/, res://data/)
##   2. User-dumped 1:1 original ROM assets (res://assets/, gitignored)
##   3. Opt-in non-original community/HD mod packs (res://mods/<id>/ and user://mods/<id>/)
##
## Each mod pack contains a `mod.json` manifest:
##   {
##     "id": "hd_vn_pack",
##     "name": "HD Visual Novel Pack (Nano Banana)",
##     "version": "0.1.0",
##     "description": "4x upscaled anime VN backgrounds and portraits.",
##     "author": "Community",
##     "default_enabled": false
##   }
## Enabled state is persisted per-client in `user://mods_config.json`.

const CONFIG_PATH := "user://mods_config.json"
const MOD_ROOTS: Array[String] = ["user://mods", "res://mods"]

static var _initialized: bool = false
static var _packs: Array[Dictionary] = []       # Discovered mod manifests
static var _enabled: Dictionary = {}            # pack_id: String -> bool
static var _tex_cache: Dictionary = {}          # resolved_path -> Texture2D
static var _glb_tex_index: Dictionary = {}      # pack_id -> Dictionary from texture_index.json


static func ensure_loaded() -> void:
	if _initialized:
		return
	_initialized = true
	_load_config()
	discover_packs()


static func discover_packs() -> Array[Dictionary]:
	_packs.clear()
	var seen: Dictionary = {}
	for root_dir in MOD_ROOTS:
		var da := DirAccess.open(root_dir)
		if da == null:
			continue
		da.list_dir_begin()
		var fname := da.get_next()
		while not fname.is_empty():
			if da.current_is_dir() and not fname.begins_with("."):
				var manifest_path := "%s/%s/mod.json" % [root_dir, fname]
				if FileAccess.file_exists(manifest_path):
					var parsed = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
					if parsed is Dictionary:
						var pid := str(parsed.get("id", fname))
						if not seen.has(pid):
							seen[pid] = true
							var info: Dictionary = parsed.duplicate(true)
							info["id"] = pid
							info["root"] = "%s/%s" % [root_dir, fname]
							info["is_user_mod"] = root_dir.begins_with("user://")
							_packs.append(info)
							if not _enabled.has(pid):
								var def_on := bool(info.get("default_enabled", false))
								if not def_on and OS.has_feature("web") and bool(info.get("web_default_enabled", false)):
									def_on = true
								_enabled[pid] = def_on
			fname = da.get_next()
		da.list_dir_end()
	return _packs


static func get_packs() -> Array[Dictionary]:
	ensure_loaded()
	return _packs


static func is_enabled(pack_id: String) -> bool:
	ensure_loaded()
	return bool(_enabled.get(pack_id, false))


static func set_enabled(pack_id: String, enabled: bool) -> void:
	ensure_loaded()
	_enabled[pack_id] = enabled
	_tex_cache.clear()
	_glb_tex_index.clear()
	_save_config()


static func has_any_pack() -> bool:
	ensure_loaded()
	return not _packs.is_empty()


static func has_override(original_res_path: String) -> bool:
	return not resolve_override_path(original_res_path).is_empty()


static func get_pack_asset_count(pack_id: String) -> int:
	ensure_loaded()
	for pack in _packs:
		if str(pack.get("id", "")) == pack_id:
			var root := str(pack.get("root", ""))
			if root.is_empty():
				return 0
			return _count_png_files(root)
	return 0


static func _count_png_files(dir_path: String) -> int:
	var da := DirAccess.open(dir_path)
	if da == null:
		return 0
	var cnt := 0
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if not fn.begins_with("."):
			var full := "%s/%s" % [dir_path, fn]
			if da.current_is_dir():
				cnt += _count_png_files(full)
			elif fn.ends_with(".png"):
				cnt += 1
		fn = da.get_next()
	da.list_dir_end()
	return cnt


static func resolve_override_path(original_res_path: String) -> String:
	ensure_loaded()
	if not original_res_path.begins_with("res://assets/"):
		return ""
	var rel := original_res_path.substr("res://assets/".length())
	for pack in _packs:
		var pid := str(pack.get("id", ""))
		if not bool(_enabled.get(pid, false)):
			continue
		var candidate := "%s/%s" % [str(pack.get("root", "")), rel]
		if candidate.begins_with("user://"):
			if FileAccess.file_exists(candidate):
				return candidate
		else:
			if ResourceLoader.exists(candidate) or FileAccess.file_exists(candidate):
				return candidate
	return ""


static func load_texture(original_res_path: String) -> Texture2D:
	ensure_loaded()
	var ov_path := resolve_override_path(original_res_path)
	if not ov_path.is_empty():
		if _tex_cache.has(ov_path):
			return _tex_cache[ov_path] as Texture2D
		var tex: Texture2D = null
		if ov_path.begins_with("user://"):
			var img := Image.load_from_file(ov_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
		elif ResourceLoader.exists(ov_path):
			tex = load(ov_path) as Texture2D
		else:
			var img := Image.load_from_file(ov_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
		if tex != null:
			_tex_cache[ov_path] = tex
			return tex
	return PSZAssetLoader.load_texture(original_res_path)


static func _load_config() -> void:
	_enabled.clear()
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if parsed is Dictionary:
		for k in parsed:
			_enabled[str(k)] = bool(parsed[k])


static func _load_tex_file(tex_path: String) -> Texture2D:
	if _tex_cache.has(tex_path):
		return _tex_cache[tex_path] as Texture2D
	var tex: Texture2D = null
	if tex_path.begins_with("user://"):
		var img := Image.load_from_file(tex_path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	elif ResourceLoader.exists(tex_path):
		tex = load(tex_path) as Texture2D
	else:
		var img := Image.load_from_file(tex_path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		var img := tex.get_image()
		if img != null and not img.is_empty() and not img.has_mipmaps():
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
		_tex_cache[tex_path] = tex
	return tex


static func _get_pack_3d_index(pack: Dictionary) -> Dictionary:
	var pid := str(pack.get("id", ""))
	if _glb_tex_index.has(pid):
		return _glb_tex_index[pid] as Dictionary
	var root := str(pack.get("root", ""))
	var idx_path := "%s/texture_index.json" % root
	var loaded: Dictionary = {}
	if not root.is_empty() and FileAccess.file_exists(idx_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(idx_path))
		if parsed is Dictionary:
			loaded = parsed as Dictionary
	_glb_tex_index[pid] = loaded
	return loaded


static func get_3d_override_texture(glb_res_path: String, mat_name: String) -> Texture2D:
	ensure_loaded()
	if not glb_res_path.begins_with("res://assets/"):
		return null
	var rel := glb_res_path.substr("res://assets/".length())
	for pack in _packs:
		var pid := str(pack.get("id", ""))
		if not bool(_enabled.get(pid, false)):
			continue
		var idx_dict := _get_pack_3d_index(pack)
		var glbs: Dictionary = idx_dict.get("glbs", {})
		if not glbs.has(rel):
			continue
		var mat_map: Dictionary = glbs[rel]
		if not mat_map.has(mat_name):
			continue
		var tex_rel := str(mat_map[mat_name])
		var full_p := "%s/%s" % [str(pack.get("root", "")), tex_rel]
		if FileAccess.file_exists(full_p) or ResourceLoader.exists(full_p):
			var tex := _load_tex_file(full_p)
			if tex != null:
				return tex
	return null


static func apply_3d_overrides(root: Node, glb_res_path: String) -> int:
	if root == null or glb_res_path.is_empty():
		return 0
	ensure_loaded()
	root.set_meta("_psz_glb_path", glb_res_path)
	var changed := 0
	var queue: Array[Node] = [root]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var ov_mat := mi.get_surface_override_material(s) as StandardMaterial3D
					var mesh_mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
					var base_mat := ov_mat if ov_mat != null else mesh_mat
					if base_mat == null:
						continue
					var mname := base_mat.resource_name
					if mname.is_empty() and mesh_mat != null:
						mname = mesh_mat.resource_name
					var hd_tex := get_3d_override_texture(glb_res_path, mname)
					if hd_tex != null:
						var target_mat: StandardMaterial3D
						if ov_mat != null:
							target_mat = ov_mat
						else:
							target_mat = base_mat.duplicate() as StandardMaterial3D
							mi.set_surface_override_material(s, target_mat)
						if not target_mat.has_meta("_ds_albedo_tex"):
							target_mat.set_meta("_ds_albedo_tex", target_mat.albedo_texture)
							target_mat.set_meta("_ds_filter", int(target_mat.texture_filter))
						target_mat.albedo_texture = hd_tex
						target_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
						changed += 1
					elif ov_mat != null and ov_mat.has_meta("_ds_albedo_tex"):
						ov_mat.albedo_texture = ov_mat.get_meta("_ds_albedo_tex") as Texture2D
						ov_mat.texture_filter = int(ov_mat.get_meta("_ds_filter")) as BaseMaterial3D.TextureFilter
		for ch in cur.get_children():
			queue.append(ch)
	return changed


static func refresh_scene_3d_overrides(root: Node) -> int:
	if root == null:
		return 0
	ensure_loaded()
	var total := 0
	var queue: Array[Node] = [root]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur.has_meta("_psz_glb_path"):
			total += apply_3d_overrides(cur, str(cur.get_meta("_psz_glb_path")))
		elif cur.has_meta("_psz_variant_tex_path"):
			var tpath := str(cur.get_meta("_psz_variant_tex_path"))
			var vtex := load_texture(tpath)
			if vtex != null:
				var is_hd := has_override(tpath)
				var q2: Array[Node] = [cur]
				while not q2.is_empty():
					var n2: Node = q2.pop_front()
					if n2 is MeshInstance3D:
						var mi2 := n2 as MeshInstance3D
						if mi2.mesh != null:
							for s in range(mi2.mesh.get_surface_count()):
								var om := mi2.get_surface_override_material(s) as StandardMaterial3D
								if om != null:
									om.albedo_texture = vtex
									om.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if is_hd else BaseMaterial3D.TEXTURE_FILTER_NEAREST
					for ch2 in n2.get_children():
						q2.append(ch2)
		for ch in cur.get_children():
			queue.append(ch)
	return total


static func _save_config() -> void:
	var f := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_enabled, "  "))
		f.close()
