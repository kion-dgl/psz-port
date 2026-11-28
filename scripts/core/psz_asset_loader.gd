class_name PSZAssetLoader
extends RefCounted
## Unified asset and data loader supporting both bundled builds (psz-godot-port)
## and clean-room Bring-Your-Own-ROM builds (psz-port) via Pure-GDScript NitroFS extraction.

const _NdsRom := preload("res://scripts/rom_import/psz_nds_rom.gd")
const _TableExt := preload("res://scripts/rom_import/psz_table_extractor.gd")
const _MediaExt := preload("res://scripts/rom_import/psz_media_extractor.gd")
const _Nsbmd := preload("res://scripts/rom_import/psz_nsbmd_builder.gd")
const _Sdat := preload("res://scripts/rom_import/psz_sdat_audio.gd")

const ROM_PATH := "user://rom/psz.nds"
const MANIFEST_PATH := "user://rom_data/import_manifest.json"
const RETAIL_SHA256 := "a4fb8d5b2768b1f9b1d0bfbee1a913bcef487a729133ba11797c2cec936f4156"

const UI_CHROME_FILES: Array[String] = [
	"psz_menu_backdrop.png",
	"psz_frame_window.png",
	"psz_frame_hud.png",
	"psz_frame_ribbon.png",
	"psz_pill_normal.png",
	"psz_pill_active.png",
]

const TITLE_CHROME_FILES: Array[String] = [
	"title-config.json",
	"halo.png",
	"horizon.png",
	"moon.png",
	"nebula.png",
	"rock.png",
]

static var _bundled_checked: bool = false
static var _bundled: bool = false
static var _rom_instance: Variant = null
static var _tex_cache: Dictionary = {}
static var _model_cache: Dictionary = {}
static var _anim_cache: Dictionary = {}
static var _audio_cache: Dictionary = {}
static var _uv_zones_extracted: Dictionary = {"00": true}
static var _synth_jobs: Dictionary = {}  # stem -> { "thread": Thread, "callbacks": Array[Callable], "stream": AudioStream }


# =============================================================================
# 1. Mode Detection & ROM Session Lifecycle
# =============================================================================

static func is_bundled_mode() -> bool:
	if not _bundled_checked:
		_bundled_checked = true
		_bundled = FileAccess.file_exists("res://data/config/item_db.json")
	return _bundled


static func has_rom_ready() -> bool:
	if is_bundled_mode():
		return true
	if not FileAccess.file_exists(ROM_PATH) or not FileAccess.file_exists(MANIFEST_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not (parsed is Dictionary):
		return false
	var m: Dictionary = parsed as Dictionary
	return int(m.get("format_version", 0)) == _TableExt.FORMAT_VERSION and str(m.get("game_code", "")) == "C24E"


static func get_rom():
	if _rom_instance != null and _rom_instance.is_open():
		return _rom_instance
	if not FileAccess.file_exists(ROM_PATH):
		return null
	var rom = _NdsRom.open_file(ROM_PATH, false)
	if rom != null and rom.is_valid_psz_usa():
		_rom_instance = rom
		return _rom_instance
	return null


static func close_rom() -> void:
	if _rom_instance != null:
		_rom_instance.close()
		_rom_instance = null


static func clear_caches() -> void:
	_tex_cache.clear()
	_model_cache.clear()
	_anim_cache.clear()
	_audio_cache.clear()
	_Nsbmd.clear_caches()


static func clear_rom_and_cache() -> void:
	for stem: String in _synth_jobs.keys():
		var job: Dictionary = _synth_jobs[stem]
		var th := job.get("thread", null) as Thread
		if th != null and th.is_started():
			th.wait_to_finish()
	_synth_jobs.clear()
	close_rom()
	clear_caches()
	_uv_zones_extracted = {"00": true}
	for udir: String in ["user://rom", "user://rom_data", "user://rom_assets", "user://rom_cache"]:
		_remove_dir_recursive(ProjectSettings.globalize_path(udir))


static func get_rom_status() -> Dictionary:
	var stats := {"files": 0, "bytes": 0}
	_accumulate_dir_stats(ProjectSettings.globalize_path("user://rom_data"), stats)
	_accumulate_dir_stats(ProjectSettings.globalize_path("user://rom_assets"), stats)
	var m := {}
	if FileAccess.file_exists(MANIFEST_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
		if parsed is Dictionary:
			m = parsed as Dictionary
	var sha := str(m.get("sha256", ""))
	return {
		"bundled": is_bundled_mode(),
		"ready": has_rom_ready(),
		"game_code": str(m.get("game_code", "")),
		"title": str(m.get("title", "")),
		"sha256": sha,
		"exact_retail": sha == RETAIL_SHA256,
		"imported_at": str(m.get("imported_at", "")),
		"cache_files": int(stats["files"]),
		"cache_bytes": int(stats["bytes"]),
	}


# =============================================================================
# 2. Clean-Room UI Chrome & Data/JSON Resolution
# =============================================================================

static func _resolve_ui_chrome(res_path: String) -> String:
	var fn := res_path.get_file()
	if res_path.begins_with("res://assets/textures/ui/") and fn in UI_CHROME_FILES:
		var cand := "res://ui_chrome/" + fn
		if ResourceLoader.exists(cand) or FileAccess.file_exists(cand):
			return cand
	elif res_path.begins_with("res://assets/title/") and fn in TITLE_CHROME_FILES:
		var cand := "res://ui_chrome/title/" + fn
		if ResourceLoader.exists(cand) or FileAccess.file_exists(cand):
			return cand
	return ""


static func _normalize_data_res_path(res_path: String) -> String:
	if res_path.begins_with("res://assets/collision/"):
		return "res://data/stages/collision/" + res_path.trim_prefix("res://assets/collision/")
	return res_path


static func resolve_data_path(res_path: String) -> String:
	if res_path.is_empty():
		return ""
	var norm := _normalize_data_res_path(res_path)
	var chrome := _resolve_ui_chrome(norm)
	if not chrome.is_empty() and (not FileAccess.file_exists(norm) or not is_bundled_mode()):
		return chrome
	if FileAccess.file_exists(norm):
		return norm
	if norm.begins_with("res://data/"):
		var rel := norm.trim_prefix("res://data/")
		var user_p := "user://rom_data/" + rel
		if FileAccess.file_exists(user_p):
			return user_p
		var rom = get_rom()
		if rom != null:
			if rel.begins_with("stages/collision/") and rel.ends_with(".collision.json"):
				var stem := rel.get_file().replace(".collision.json", "")
				_TableExt.extract_collision_json(rom, stem)
			elif rel.begins_with("stages/setdata/") and rel.ends_with(".set.json"):
				_TableExt.extract_setdata_json(rom, rel.get_file())
			elif rel.begins_with("stages/deploy/"):
				var parts := rel.trim_prefix("stages/deploy/").split("/")
				if parts.size() >= 2 and parts[1].ends_with(".deploy.json"):
					_TableExt.extract_deploy_json(rom, parts[0], parts[1].replace(".deploy.json", ""))
			elif rel == "animations/stage_uv_anims.json":
				_MediaExt.extract_stage_uv_anims(rom, ["00"])
			if FileAccess.file_exists(user_p):
				return user_p
	if ResourceLoader.exists(norm):
		return norm
	return ""


static func ensure_stage_uv_zone(zone_code: String) -> String:
	if is_bundled_mode():
		return "res://data/animations/stage_uv_anims.json"
	if zone_code.length() == 2 and not _uv_zones_extracted.has(zone_code):
		_uv_zones_extracted[zone_code] = true
		var rom = get_rom()
		if rom != null:
			_MediaExt.extract_stage_uv_anims(rom, [zone_code])
	return "user://rom_data/animations/stage_uv_anims.json"


static func load_json(res_path: String) -> Variant:
	var rp := resolve_data_path(res_path)
	if rp.is_empty() or not FileAccess.file_exists(rp):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(rp))


# =============================================================================
# 3. Textures, 3D Models & AnimationLibraries
# =============================================================================

static func load_texture(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D

	var chrome := _resolve_ui_chrome(res_path)
	if is_bundled_mode() and ResourceLoader.exists(res_path):
		var bt := ResourceLoader.load(res_path) as Texture2D
		if bt != null:
			_tex_cache[res_path] = bt
			return bt
	if not chrome.is_empty() and not is_bundled_mode():
		var ct := _load_texture_direct(chrome)
		if ct != null:
			_tex_cache[res_path] = ct
			return ct
	if ResourceLoader.exists(res_path):
		var t := ResourceLoader.load(res_path) as Texture2D
		if t != null:
			_tex_cache[res_path] = t
			return t
	if not chrome.is_empty():
		var ct2 := _load_texture_direct(chrome)
		if ct2 != null:
			_tex_cache[res_path] = ct2
			return ct2

	if res_path.begins_with("res://assets/"):
		var user_p := "user://rom_assets/" + res_path.trim_prefix("res://assets/")
		if FileAccess.file_exists(user_p):
			var ut := _load_image_tex_from_file(user_p)
			if ut != null:
				_tex_cache[res_path] = ut
				return ut
		var rom = get_rom()
		if rom != null:
			var img: Image = null
			if res_path.begins_with("res://assets/textures/events/"):
				img = _MediaExt.extract_event_texture(rom, res_path)
			elif res_path.begins_with("res://assets/textures/players/"):
				img = _MediaExt.extract_player_texture(rom, res_path)
			elif res_path.begins_with("res://assets/textures/effects/btp/"):
				img = _MediaExt.extract_btp_texture(rom, res_path)
			elif res_path.begins_with("res://assets/textures/ui_full/") or res_path.begins_with("res://assets/textures/ui/"):
				img = _MediaExt.extract_ui_texture(rom, res_path)
			if img != null:
				var itex := ImageTexture.create_from_image(img)
				_tex_cache[res_path] = itex
				return itex
	return null


static func load_model_packed(res_path: String) -> PackedScene:
	if res_path.is_empty():
		return null
	if _model_cache.has(res_path):
		return _model_cache[res_path] as PackedScene
	if ResourceLoader.exists(res_path):
		var ps := ResourceLoader.load(res_path) as PackedScene
		_model_cache[res_path] = ps
		return ps
	var rom = get_rom()
	if rom == null:
		return null
	var proto: Node3D = _Nsbmd.build_scene_for_res_path(rom, res_path)
	if proto == null:
		return null
	_set_owner_recursive(proto, proto)
	var packed := PackedScene.new()
	var err := packed.pack(proto)
	proto.free()
	if err != OK:
		return null
	_model_cache[res_path] = packed
	return packed


static func instantiate_model(res_path: String) -> Node3D:
	var ps := load_model_packed(res_path)
	if ps != null:
		return ps.instantiate() as Node3D
	return null


static func load_animation_library(res_path: String) -> AnimationLibrary:
	if res_path.is_empty():
		return null
	if _anim_cache.has(res_path):
		return _anim_cache[res_path] as AnimationLibrary
	if ResourceLoader.exists(res_path):
		var lib := ResourceLoader.load(res_path) as AnimationLibrary
		_anim_cache[res_path] = lib
		return lib
	var rom = get_rom()
	if rom == null:
		return null
	var built: AnimationLibrary = _Nsbmd.build_anim_library_for_res_path(rom, res_path)
	if built != null:
		_anim_cache[res_path] = built
	return built


# =============================================================================
# 4. Audio (SFX + Sync/Async BGM Synthesis)
# =============================================================================

static func load_audio(res_path: String) -> AudioStream:
	if res_path.is_empty():
		return null
	if _audio_cache.has(res_path):
		return _audio_cache[res_path] as AudioStream
	if ResourceLoader.exists(res_path):
		var st := ResourceLoader.load(res_path) as AudioStream
		if st != null:
			_audio_cache[res_path] = st
			return st

	if res_path.begins_with("res://assets/audio/sfx/"):
		var sfx_p := "user://rom_assets/audio/sfx/" + res_path.get_file()
		var wav := _Sdat.load_wav_file(sfx_p, false)
		if wav != null:
			_audio_cache[res_path] = wav
			return wav
	elif res_path.begins_with("res://assets/audio/bgm/"):
		var stem := res_path.get_file().get_basename()
		var bgm_p: String = _Sdat.get_bgm_cache_path(stem)
		var looping: bool = _Sdat.should_loop_bgm(stem)
		if FileAccess.file_exists(bgm_p):
			var cwav := _Sdat.load_wav_file(bgm_p, looping)
			if cwav != null:
				_audio_cache[res_path] = cwav
				return cwav
		var rom = get_rom()
		if rom != null:
			var swav: AudioStreamWAV = _Sdat.synthesize_bgm_wav(rom, stem)
			if swav != null:
				_audio_cache[res_path] = swav
				return swav
	return null


static func is_bgm_cached(res_path: String) -> bool:
	if res_path.is_empty():
		return false
	if _audio_cache.has(res_path) or ResourceLoader.exists(res_path):
		return true
	if res_path.begins_with("res://assets/audio/bgm/"):
		return FileAccess.file_exists(_Sdat.get_bgm_cache_path(res_path.get_file().get_basename()))
	return false


static func synthesize_bgm_async(res_path: String, on_ready: Callable) -> void:
	if is_bgm_cached(res_path) or is_bundled_mode() or OS.has_feature("web") or DisplayServer.get_name() == "headless":
		var st := load_audio(res_path)
		if on_ready.is_valid():
			on_ready.call(st)
		return

	var stem := res_path.get_file().get_basename()
	if _synth_jobs.has(stem):
		var job: Dictionary = _synth_jobs[stem]
		var cbs: Array = job["callbacks"]
		if on_ready.is_valid():
			cbs.append(on_ready)
		return

	var th := Thread.new()
	var cbs: Array[Callable] = []
	if on_ready.is_valid():
		cbs.append(on_ready)
	_synth_jobs[stem] = {"thread": th, "callbacks": cbs, "res_path": res_path}
	th.start(func():
		var t_rom = _NdsRom.open_file(ROM_PATH, false)
		var wav: AudioStreamWAV = null
		if t_rom != null and t_rom.is_open():
			wav = _Sdat.synthesize_bgm_wav(t_rom, stem)
			t_rom.close()
		_on_bgm_thread_done.call_deferred(stem, res_path, wav)
	)


static func _on_bgm_thread_done(stem: String, res_path: String, wav: AudioStreamWAV) -> void:
	var job: Dictionary = _synth_jobs.get(stem, {})
	_synth_jobs.erase(stem)
	var th := job.get("thread", null) as Thread
	if th != null and th.is_started():
		th.wait_to_finish()
	if wav != null:
		_audio_cache[res_path] = wav
	for cb_v in job.get("callbacks", []):
		var cb: Callable = cb_v
		if cb.is_valid():
			cb.call(wav)


# =============================================================================
# 5. Fast Non-Loading Existence Query
# =============================================================================

static func exists(res_path: String) -> bool:
	if res_path.is_empty():
		return false
	if ResourceLoader.exists(res_path) or FileAccess.file_exists(res_path):
		return true
	var chrome := _resolve_ui_chrome(res_path)
	if not chrome.is_empty() and (ResourceLoader.exists(chrome) or FileAccess.file_exists(chrome)):
		return true

	var norm := _normalize_data_res_path(res_path)
	if norm.begins_with("res://data/"):
		var rel := norm.trim_prefix("res://data/")
		if FileAccess.file_exists("user://rom_data/" + rel):
			return true
		var rom = get_rom()
		if rom == null:
			return false
		if rel.begins_with("stages/collision/") and rel.ends_with(".collision.json"):
			var stem := rel.get_file().replace(".collision.json", "")
			if stem.length() >= 4 and stem.begins_with("s"):
				return rom.has_file("scene/%s/%s/%s.narc" % [stem.substr(1, 2), stem.substr(3, 1), stem])
			return false
		if rel.begins_with("stages/setdata/") and rel.ends_with(".set.json"):
			return not resolve_data_path(res_path).is_empty()
		if rel.begins_with("stages/deploy/") and rel.ends_with(".deploy.json"):
			var parts := rel.trim_prefix("stages/deploy/").split("/")
			if parts.size() >= 2:
				return rom.has_file("enemy/deploy/%s/%s.rel" % [parts[0], parts[1].replace(".deploy.json", "")])
		if rel.begins_with("animations/") and rel.ends_with(".tres"):
			if rel == "animations/chara_create_anims.tres" or rel == "animations/player_common_anims.tres":
				return true
			if rel.begins_with("animations/player/city_"):
				return rom.has_file("player/99_city_%s.narc" % rel.get_file().get_basename().trim_prefix("city_"))
			if rel.begins_with("animations/weapons/"):
				var wparts := rel.trim_prefix("animations/weapons/").split("/")
				var cat := (wparts[1] if wparts.size() >= 2 else wparts[0]).get_basename()
				return _Nsbmd.WEAPON_STEMS.has(cat)
			if rel.begins_with("animations/pb/"):
				return rom.has_file("player/%s.narc" % rel.get_file().get_basename())
			if rel.begins_with("animations/npcs/"):
				return load_animation_library(res_path) != null
			if rel.begins_with("animations/enemies/"):
				var estem := rel.get_file().get_basename()
				if estem in ["boss_octopus_st", "boss_octopus_tt"]: return rom.has_file("enemy/boss_octopus.narc")
				if estem in ["boss_robot_chaos", "boss_robot_mobius"]: return rom.has_file("enemy/boss_robot.narc")
				if estem.begins_with("boss_mother_piece_"): return rom.has_file("enemy/boss_mother_piece.narc")
				return rom.has_file("enemy/%s.narc" % estem)
		return false

	if res_path.begins_with("res://assets/"):
		var rel_a := res_path.trim_prefix("res://assets/")
		if FileAccess.file_exists("user://rom_assets/" + rel_a):
			return true
		var rom = get_rom()
		if rom == null:
			return false
		if rel_a.begins_with("audio/sfx/"):
			return FileAccess.file_exists("user://rom_assets/audio/sfx/" + rel_a.get_file())
		if rel_a.begins_with("audio/bgm/"):
			var bstem := rel_a.get_file().get_basename()
			return bstem.begins_with("seq_bgm_") or bstem.begins_with("strm_")
		if rel_a.begins_with("stages/"):
			return rom.has_file("scene/" + rel_a.replace(".glb", ".narc"))
		if rel_a.begins_with("players/"):
			return load_model_packed(res_path) != null
		if rel_a.begins_with("weapons/"):
			return load_model_packed(res_path) != null
		if rel_a.begins_with("enemies/"):
			var estem := rel_a.get_file().get_basename()
			if estem == "boss_dragon_horn": return rom.has_file("enemy/boss_dragon.narc")
			if estem in ["boss_octopus_st", "boss_octopus_tt", "o0b_kaeru"]: return rom.has_file("enemy/boss_octopus.narc")
			if estem in ["boss_robot_chaos", "boss_robot_mobius"]: return rom.has_file("enemy/boss_robot.narc")
			if estem in ["boss_mother_kao_a", "boss_mother_kao_b"]: return rom.has_file("enemy/boss_mother.narc")
			if estem.begins_with("boss_mother_piece_"): return rom.has_file("enemy/boss_mother_piece.narc")
			return rom.has_file("enemy/%s.narc" % estem)
		if rel_a.begins_with("effects/boss/"):
			var stem := rel_a.get_file().get_basename()
			var np: String = str(_Nsbmd.BOSS_EFFECT_NARC_MAP.get(stem, "enemy/boss_octopus.narc"))
			return rom.has_file(np)
		if rel_a.begins_with("objects/traps/"):
			return rom.has_file("item/effect_dat.narc")
		if rel_a.begins_with("objects/"):
			var oparts := rel_a.trim_prefix("objects/").split("/")
			if oparts.size() >= 2:
				var pref: String = oparts[0]
				var ndir: String = "special" if pref.begins_with("special_") else pref.substr(1, 2)
				if not rom.has_file("object/%s/%s_mdl.narc" % [ndir, pref]):
					return false
				return load_model_packed(res_path) != null
		if rel_a.begins_with("models/pb/"):
			return rom.has_file("player/%s.narc" % rel_a.get_file().get_basename())
		if rel_a.begins_with("models/ending/"):
			return rom.has_file("ending/model/%s.nsbmd" % rel_a.get_file().get_basename())
		if rel_a.begins_with("models/title/dstitle.glb"):
			return rom.has_file("titleseq/titletop/model/dstitle.nsbmd")
		if rel_a.begins_with("models/effects/fse/"):
			return rom.has_file("scene/fse/%s.narc" % rel_a.get_file().get_basename())
		if rel_a.begins_with("models/effects/"):
			return load_model_packed(res_path) != null
		if rel_a.begins_with("textures/events/"):
			var fn := rel_a.trim_prefix("textures/events/").get_basename()
			if rel_a.begins_with("textures/events/portraits/"):
				return rom.has_file("event/character/%s.dscse" % fn.split("_")[0])
			if fn.begins_with("bg_"): return rom.has_file("event/background/%s.ntft" % fn.trim_prefix("bg_"))
			if fn.begins_with("ev_"): return rom.has_file("event/event/%s.ntft" % fn.trim_prefix("ev_"))
			if fn.begins_with("ch_"): return rom.has_file("event/character/%s.ntft" % fn.trim_prefix("ch_"))
		if rel_a.begins_with("textures/players/"):
			var pp := rel_a.trim_prefix("textures/players/").split("/")
			return pp.size() >= 2 and rom.has_file("player/player_%s_tex.zarc" % pp[0])
		if rel_a.begins_with("textures/ui_full/") or rel_a.begins_with("textures/ui/"):
			return load_texture(res_path) != null
		if rel_a.begins_with("textures/effects/btp/"):
			return load_texture(res_path) != null
	return false


# =============================================================================
# 6. Internal Helpers
# =============================================================================

static func _load_texture_direct(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return _load_image_tex_from_file(path)


static func _load_image_tex_from_file(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


static func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for ch in node.get_children():
		ch.owner = owner_root
		_set_owner_recursive(ch, owner_root)


static func _accumulate_dir_stats(abs_dir: String, stats: Dictionary) -> void:
	var da := DirAccess.open(abs_dir)
	if da == null:
		return
	da.list_dir_begin()
	while true:
		var fn := da.get_next()
		if fn.is_empty():
			break
		if fn.begins_with("."):
			continue
		var full := abs_dir.path_join(fn)
		if da.current_is_dir():
			_accumulate_dir_stats(full, stats)
		else:
			stats["files"] = int(stats["files"]) + 1
			stats["bytes"] = int(stats["bytes"]) + FileAccess.get_size(full)
	da.list_dir_end()


static func _remove_dir_recursive(abs_dir: String) -> void:
	var da := DirAccess.open(abs_dir)
	if da == null:
		return
	da.list_dir_begin()
	while true:
		var fn := da.get_next()
		if fn.is_empty():
			break
		if fn == "." or fn == "..":
			continue
		var full := abs_dir.path_join(fn)
		if da.current_is_dir():
			_remove_dir_recursive(full)
		else:
			DirAccess.remove_absolute(full)
	da.list_dir_end()
	DirAccess.remove_absolute(abs_dir)
