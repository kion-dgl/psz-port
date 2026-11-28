extends Node
## End-to-end clean-room BYO-ROM verification suite for psz-port.
## Requires PSZ_TEST_ROM env var or --rom=/path/to/rom.nds CLI argument (no hardcoded paths).

const _RomSetup := preload("res://scripts/frontend/rom_setup.gd")

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % msg)
	else:
		_failed += 1
		printerr("FAIL: %s" % msg)


func _has_mesh_recursive(n: Node) -> bool:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return true
	for ch in n.get_children():
		if _has_mesh_recursive(ch):
			return true
	return false


func _resolve_rom_path() -> String:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--rom="):
			return arg.trim_prefix("--rom=")
	return OS.get_environment("PSZ_TEST_ROM")


func _ready() -> void:
	var rom_path := _resolve_rom_path()
	if rom_path.is_empty() or not FileAccess.file_exists(rom_path):
		printerr("FAIL: Set PSZ_TEST_ROM or pass -- --rom=/path/to/psz-usa.nds")
		get_tree().quit(2)
		return

	# 1. Clean-room non-bundled gate
	_check(not PSZAssetLoader.is_bundled_mode(), "PSZAssetLoader runs in clean-room non-bundled mode")
	PSZAssetLoader.clear_rom_and_cache()
	_check(not PSZAssetLoader.has_rom_ready(), "has_rom_ready() is false after clearing user://rom*")

	# 2. Run core ROM import
	var t0 := Time.get_ticks_msec()
	var res: Dictionary = _RomSetup.import_rom_from_path(rom_path)
	var elapsed := Time.get_ticks_msec() - t0
	print("Core import finished in %dms: %s" % [elapsed, str(res)])
	_check(bool(res.get("ok", false)), "import_rom_from_path succeeded")
	_check(str(res.get("game_code", "")) == "C24E", "ROM header game_code == C24E")
	_check(PSZAssetLoader.has_rom_ready(), "has_rom_ready() is true after import")

	# 3. Reload GameState DB and verify extracted table counts
	GameState.db.reload()
	GameState.load_characters()
	_check(GameState.db.enemies_by_id.size() >= 60, "DB enemies count >= 60 (%d)" % GameState.db.enemies_by_id.size())
	_check(GameState.db.weapons_by_id.size() >= 250, "DB weapons count >= 250 (%d)" % GameState.db.weapons_by_id.size())
	_check(GameState.db.armors_by_id.size() >= 50, "DB armors count >= 50 (%d)" % GameState.db.armors_by_id.size())
	_check(GameState.db.quests_list.size() >= 15, "DB quests count >= 15 (%d)" % GameState.db.quests_list.size())
	_check(GameState.db.areas_list.size() >= 9, "DB areas count >= 9 (%d)" % GameState.db.areas_list.size())
	_check(GameState.db.apc_partners_list.size() == 4, "DB APC partners == 4 (%d)" % GameState.db.apc_partners_list.size())
	_check(not GameState.db.ui_text.is_empty(), "DB ui_text loaded without JSON errors")

	# 4. Lazy 3D NSBMD model instantiation across all asset categories
	var model_paths: Array[String] = [
		"res://assets/stages/00/e/s00e_sa1.glb",
		"res://assets/stages/01/a/s01a_ga1.glb",
		"res://assets/players/pc_000_000.glb",
		"res://assets/enemies/boss_dragon.glb",
		"res://assets/enemies/boss_octopus.glb",
		"res://assets/enemies/o0b_kaeru.glb",
		"res://assets/weapons/wbac01_1_b.glb",
		"res://assets/objects/o00a/o0c_trebox.glb",
		"res://assets/objects/special_c1/np_002_00_0.glb",
		"res://assets/models/title/dstitle.glb",
	]
	for mp: String in model_paths:
		var inst: Node3D = PSZAssetLoader.instantiate_model(mp)
		_check(inst != null and _has_mesh_recursive(inst), "Instantiate 3D model %s" % mp)
		if inst != null:
			inst.free()

	# 5. Lazy AnimationLibrary decoding
	var anim_paths: Array[String] = [
		"res://data/animations/weapons/m/saber.tres",
		"res://data/animations/enemies/boss_dragon.tres",
		"res://data/animations/enemies/boss_octopus.tres",
	]
	for ap: String in anim_paths:
		var lib: AnimationLibrary = PSZAssetLoader.load_animation_library(ap)
		_check(lib != null and not lib.get_animation_list().is_empty(), "Load AnimationLibrary %s (%d clips)" % [ap, lib.get_animation_list().size() if lib != null else 0])

	# 6. Lazy collision, setdata, deploy, and stage UV zone 01
	var col_v: Variant = PSZAssetLoader.load_json("res://data/stages/collision/s01a_ga1.collision.json")
	_check(col_v is Dictionary and not (col_v as Dictionary).is_empty(), "Lazy collision s01a_ga1")
	var set_v: Variant = PSZAssetLoader.load_json("res://data/stages/setdata/s01a_ga1.set.json")
	_check((set_v is Dictionary and not (set_v as Dictionary).is_empty()) or (set_v is Array and not (set_v as Array).is_empty()), "Lazy setdata s01a_ga1")
	var dep_v: Variant = PSZAssetLoader.load_json("res://data/stages/deploy/s/s01a_ib1.deploy.json")
	_check(dep_v is Dictionary and not (dep_v as Dictionary).is_empty(), "Lazy deploy s/s01a_ib1")

	var uv_path := PSZAssetLoader.ensure_stage_uv_zone("01")
	var uv_json: Variant = JSON.parse_string(FileAccess.get_file_as_string(uv_path)) if FileAccess.file_exists(uv_path) else null
	var has_s01_uv := false
	if uv_json is Dictionary:
		for k in (uv_json as Dictionary).keys():
			if str(k).begins_with("s01"):
				has_s01_uv = true
				break
	_check(has_s01_uv, "Lazy stage UV zone 01 extracted")

	# 7. Textures (event portrait/BG, player skin, boot logo, title logo, palette icon)
	var tex_paths: Array[String] = [
		"res://assets/textures/events/portraits/c01_0.png",
		"res://assets/textures/events/bg_b01.png",
		"res://assets/textures/players/000/pc_000_000.png",
		"res://assets/textures/logos/bgm_logo_nin.png",
		"res://assets/title/logo.png",
		"res://assets/textures/ui/palette/attack.png",
	]
	for tp: String in tex_paths:
		var tx: Texture2D = PSZAssetLoader.load_texture(tp)
		_check(tx != null and tx.get_width() > 0 and tx.get_height() > 0, "Texture %s" % tp)

	# 8. Core SFX + BGM synthesis (< 60s)
	for sp: String in [
		"res://assets/audio/sfx/se_system_cursor.wav",
		"res://assets/audio/sfx/wave_player_21.wav",
		"res://assets/audio/sfx/enemy_booma_attack.wav",
	]:
		var sw := PSZAssetLoader.load_audio(sp) as AudioStreamWAV
		_check(sw != null and not sw.data.is_empty(), "SFX %s" % sp.get_file())

	for bp: String in [
		"res://assets/audio/bgm/seq_bgm_title.wav",
		"res://assets/audio/bgm/seq_bgm_stage01_normal.wav",
	]:
		var bw := PSZAssetLoader.load_audio(bp) as AudioStreamWAV
		var blen := bw.get_length() if bw != null else 0.0
		_check(bw != null and not bw.data.is_empty() and blen > 5.0 and blen < 60.0, "BGM %s len=%.2fs (< 60s)" % [bp.get_file(), blen])

	# 9. Scene smoke test: title_screen.tscn & dairon_city.tscn
	GameState.ensure_default_character()
	var ts_ps := ResourceLoader.load("res://scenes/frontend/title_screen.tscn") as PackedScene
	_check(ts_ps != null, "Load title_screen.tscn")
	if ts_ps != null:
		var ts_n := ts_ps.instantiate()
		add_child(ts_n)
		await get_tree().process_frame
		await get_tree().process_frame
		_check(is_instance_valid(ts_n), "title_screen.tscn ran 2 frames")
		ts_n.queue_free()
		await get_tree().process_frame

	var dc_ps := ResourceLoader.load("res://scenes/stages/dairon_city.tscn") as PackedScene
	_check(dc_ps != null, "Load dairon_city.tscn")
	if dc_ps != null:
		var dc_n := dc_ps.instantiate()
		add_child(dc_n)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		_check(is_instance_valid(dc_n), "dairon_city.tscn ran 3 frames")
		dc_n.queue_free()
		await get_tree().process_frame

	PSZAssetLoader.close_rom()
	print("=== VERIFY BYO-ROM SUMMARY: passed=%d failed=%d ===" % [_passed, _failed])
	if _failed == 0:
		print("BYO_ROM_PASS")
		get_tree().quit(0)
	else:
		print("BYO_ROM_FAIL")
		get_tree().quit(1)
