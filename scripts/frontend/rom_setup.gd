extends Control
## First-boot clean-room BYO-ROM setup & NitroFS importer screen for Phantasy Star Zero (NTR-C24E USA).
## Validates the user-supplied .nds ROM, copies/streams it to user://rom/psz.nds, and runs the
## upfront core extractors (tables, VN/credits/UI/palette media, core SFX). Stages/models/BGM extract lazily.

const _NdsRom := preload("res://scripts/rom_import/psz_nds_rom.gd")
const _TableExt := preload("res://scripts/rom_import/psz_table_extractor.gd")
const _MediaExt := preload("res://scripts/rom_import/psz_media_extractor.gd")
const _Sdat := preload("res://scripts/rom_import/psz_sdat_audio.gd")

const CHUNK_BYTES := 4194304  # 4 MB copy slices to keep memory footprint flat

var _shell: PSZDualScreen
var _file_dialog: FileDialog
var _select_btn: Button
var _launch_btn: Button
var _progress_bar: ProgressBar
var _status_lbl: Label
var _rom_info_lbl: Label
var _busy: bool = false
var _import_thread: Thread = null
var _web_cb_meta: Variant = null
var _web_cb_chunk: Variant = null
var _web_cb_error: Variant = null
var _web_fa: FileAccess = null
var _web_total_size: int = 0
var _web_received: int = 0


func _ready() -> void:
	if PSZAssetLoader.has_rom_ready():
		get_tree().change_scene_to_file.call_deferred("res://scenes/frontend/boot_sequence.tscn")
		return

	PSZTheme.apply(self)
	_build_ui()

	if get_viewport() != null and not get_viewport().files_dropped.is_connected(_on_files_dropped):
		get_viewport().files_dropped.connect(_on_files_dropped)


func _exit_tree() -> void:
	if _import_thread != null and _import_thread.is_started():
		_import_thread.wait_to_finish()
	_import_thread = null
	if _web_fa != null:
		_web_fa.close()
		_web_fa = null


# =============================================================================
# 1. Clean-Room Setup UI
# =============================================================================

func _build_ui() -> void:
	_shell = PSZDualScreen.new()
	add_child(_shell)
	_shell.build(false)

	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_tex.texture = PSZAssetLoader.load_texture(PSZTheme.TEX_MENU_BACKDROP)
	bg_tex.stretch_mode = TextureRect.STRETCH_SCALE
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shell.top_root.add_child(bg_tex)

	var tint := ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.05, 0.11, 0.21, 0.56)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shell.top_root.add_child(tint)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_shell.bottom_root.add_child(center)

	var window := PanelContainer.new()
	window.custom_minimum_size = Vector2(760, 470)
	window.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.96))
	center.add_child(window)
	PSZTheme.attach_scanlines(window)

	var outer_v := VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 12)
	window.add_child(outer_v)

	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", PSZTheme.make_header_style(true))
	outer_v.add_child(hdr)

	var hdr_lbl := Label.new()
	hdr_lbl.text = "PHANTASY STAR ZERO  —  FIRST-BOOT ROM SETUP"
	PSZTheme.style_outlined_title(hdr_lbl, 20)
	hdr.add_child(hdr_lbl)

	var body_m := MarginContainer.new()
	body_m.add_theme_constant_override("margin_left", 18)
	body_m.add_theme_constant_override("margin_right", 18)
	body_m.add_theme_constant_override("margin_top", 6)
	body_m.add_theme_constant_override("margin_bottom", 14)
	body_m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_v.add_child(body_m)

	var body_v := VBoxContainer.new()
	body_v.add_theme_constant_override("separation", 12)
	body_m.add_child(body_v)

	var notice_box := PanelContainer.new()
	notice_box.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	body_v.add_child(notice_box)

	var notice_lbl := Label.new()
	notice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_lbl.add_theme_font_size_override("font_size", 14)
	notice_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	notice_lbl.text = (
		"Bring-Your-Own-ROM Clean-Room Engine\n"
		+ "This repository distributes only original open-source game logic and UI chrome — no copyrighted ROM assets, "
		+ "textures, 3D models, or audio are included.\n\n"
		+ "Select or drag-and-drop your legally dumped Phantasy Star Zero (USA, NTR-C24E, 128 MB .nds) ROM to extract "
		+ "game tables, scripts, logos, UI icons, and SFX directly into user://rom_data/ and user://rom_assets/. "
		+ "Stages, 3D models, and BGM are decoded lazily on demand."
	)
	notice_box.add_child(notice_lbl)

	var info_box := PanelContainer.new()
	info_box.add_theme_stylebox_override("panel", PSZTheme.make_inner_style())
	body_v.add_child(info_box)

	_rom_info_lbl = Label.new()
	_rom_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rom_info_lbl.add_theme_font_size_override("font_size", 13)
	_rom_info_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	_rom_info_lbl.text = "Target ROM: NTR-C24E (USA)   |   Expected Retail SHA-256: %s" % PSZAssetLoader.RETAIL_SHA256
	info_box.add_child(_rom_info_lbl)

	var prog_v := VBoxContainer.new()
	prog_v.add_theme_constant_override("separation", 6)
	body_v.add_child(prog_v)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	_status_lbl.text = "Waiting for Phantasy Star Zero (USA) .nds file..."
	prog_v.add_child(_status_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.custom_minimum_size = Vector2(0, 26)
	prog_v.add_child(_progress_bar)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	body_v.add_child(btn_row)

	_select_btn = Button.new()
	_select_btn.text = "Select .nds ROM File..."
	_select_btn.custom_minimum_size = Vector2(260, 44)
	_select_btn.pressed.connect(_on_select_pressed)
	btn_row.add_child(_select_btn)

	_launch_btn = Button.new()
	_launch_btn.text = "Launch Game"
	_launch_btn.custom_minimum_size = Vector2(180, 44)
	_launch_btn.visible = false
	_launch_btn.pressed.connect(_go_to_boot)
	btn_row.add_child(_launch_btn)

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.use_native_dialog = true
	_file_dialog.filters = PackedStringArray(["*.nds, *.NDS ; Nintendo DS ROM"])
	_file_dialog.title = "Select Phantasy Star Zero (USA) .nds ROM"
	_file_dialog.file_selected.connect(_on_file_selected)
	add_child(_file_dialog)


func _on_select_pressed() -> void:
	if _busy:
		return
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		_trigger_web_file_picker()
		return
	_file_dialog.popup_centered_ratio(0.72)


func _on_files_dropped(files: PackedStringArray) -> void:
	if _busy or files.is_empty():
		return
	var p: String = files[0]
	if not p.to_lower().ends_with(".nds"):
		_set_error("Dropped file is not a .nds ROM: " + p.get_file())
		return
	_start_import_path(p)


func _on_file_selected(path: String) -> void:
	if not _busy and not path.is_empty():
		_start_import_path(path)


func _set_error(msg: String) -> void:
	_busy = false
	_select_btn.disabled = false
	_status_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DOWN)
	_status_lbl.text = "Error: " + msg
	_progress_bar.value = 0.0


func _on_worker_progress(pct: float, msg: String) -> void:
	_status_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	_progress_bar.value = clampf(pct * 100.0, 0.0, 100.0)
	_status_lbl.text = msg


func _start_import_path(src_path: String) -> void:
	_busy = true
	_select_btn.disabled = true
	_launch_btn.visible = false
	_on_worker_progress(0.02, "Inspecting NDS ROM header & computing SHA-256...")

	if DisplayServer.get_name() == "headless":
		var res := import_rom_from_path(src_path, Callable(self, "_on_worker_progress"))
		_on_worker_finished(res)
		return

	if _import_thread != null and _import_thread.is_started():
		_import_thread.wait_to_finish()
	_import_thread = Thread.new()
	_import_thread.start(func():
		var res := import_rom_from_path(src_path, func(pct: float, msg: String):
			_on_worker_progress.call_deferred(pct, msg)
		)
		_on_worker_finished.call_deferred(res)
	)


func _on_worker_finished(res: Dictionary) -> void:
	if _import_thread != null and _import_thread.is_started():
		_import_thread.wait_to_finish()
	_import_thread = null
	_busy = false
	_select_btn.disabled = false

	if not bool(res.get("ok", false)):
		_set_error(str(res.get("error", "ROM extraction failed.")))
		return

	GameState.db.reload()
	GameState.load_characters()

	var sha: String = str(res.get("sha256", ""))
	var exact: bool = bool(res.get("exact_retail", false))
	var badge := "EXACT RETAIL USA SHA-256 VERIFIED" if exact else "VALID C24E ROM (PATCHED / MODIFIED SHA-256)"
	_rom_info_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_UP if exact else PSZTheme.COL_TEXT_DARK)
	_rom_info_lbl.text = "Header: %s (%s)  |  %s\nSHA-256: %s" % [
		str(res.get("title", "PHANTASY STAR 0")),
		str(res.get("game_code", "C24E")),
		badge,
		sha,
	]
	_progress_bar.value = 100.0
	_status_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_UP)
	_status_lbl.text = "Import complete! %d enemies, %d items, %d logos, %d palette icons, %d SFX ready." % [
		int(res.get("enemies", 0)),
		int(res.get("items_mapped", 0)),
		int(res.get("logos", 0)),
		int(res.get("palette_icons", 0)),
		int(res.get("sfx", 0)),
	]
	_launch_btn.visible = true
	var tm := get_tree().create_timer(0.6)
	tm.timeout.connect(_go_to_boot)


func _go_to_boot() -> void:
	if PSZAssetLoader.has_rom_ready() and is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/frontend/boot_sequence.tscn")


# =============================================================================
# 2. Web HTML5 Chunked File Picker (Zero 128 MB Memory Spike)
# =============================================================================

func _trigger_web_file_picker() -> void:
	var js: Object = Engine.get_singleton("JavaScriptBridge")
	if js == null:
		_set_error("JavaScriptBridge unavailable in Web build.")
		return
	_web_cb_meta = js.create_callback(_on_web_file_meta)
	_web_cb_chunk = js.create_callback(_on_web_file_chunk)
	_web_cb_error = js.create_callback(_on_web_file_error)

	var win: Variant = js.get_interface("window")
	win._pszMetaCb = _web_cb_meta
	win._pszChunkCb = _web_cb_chunk
	win._pszErrCb = _web_cb_error

	js.eval("""
	(function() {
		var inp = document.createElement('input');
		inp.type = 'file';
		inp.accept = '.nds';
		inp.style.display = 'none';
		document.body.appendChild(inp);
		inp.onchange = function() {
			var file = inp.files && inp.files[0];
			if (inp.parentNode) inp.parentNode.removeChild(inp);
			if (!file) return;
			window._pszMetaCb(file.name, file.size);
			var CHUNK = 2097152;
			var off = 0;
			function nextChunk() {
				if (off >= file.size) {
					window._pszChunkCb('', 1);
					return;
				}
				var slice = file.slice(off, Math.min(off + CHUNK, file.size));
				var fr = new FileReader();
				fr.onload = function() {
					var b64 = String(fr.result || '');
					var comma = b64.indexOf(',');
					if (comma >= 0) b64 = b64.slice(comma + 1);
					off += CHUNK;
					window._pszChunkCb(b64, 0);
					setTimeout(nextChunk, 0);
				};
				fr.onerror = function() { window._pszErrCb('Browser failed to read .nds file.'); };
				fr.readAsDataURL(slice);
			}
			nextChunk();
		};
		inp.click();
	})();
	""")


func _on_web_file_meta(args: Array) -> void:
	if args.size() < 2:
		return
	var fname := str(args[0])
	_web_total_size = int(args[1])
	_web_received = 0
	if _web_total_size < 0x200:
		_set_error("Selected file is too small to be a DS ROM: " + fname)
		return
	_busy = true
	_select_btn.disabled = true
	_launch_btn.visible = false
	PSZAssetLoader.close_rom()
	PSZAssetLoader.clear_caches()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rom"))
	_web_fa = FileAccess.open(PSZAssetLoader.ROM_PATH, FileAccess.WRITE)
	if _web_fa == null:
		_set_error("Cannot open user://rom/psz.nds for writing.")
		return
	_on_worker_progress(0.01, "Streaming %s to IndexedDB storage..." % fname)


func _on_web_file_chunk(args: Array) -> void:
	if _web_fa == null or args.size() < 2:
		return
	var b64 := str(args[0])
	var done := int(args[1]) == 1
	if not b64.is_empty():
		var raw: PackedByteArray = Marshalls.base64_to_raw(b64)
		_web_fa.store_buffer(raw)
		_web_received += raw.size()
		var ratio := clampf(float(_web_received) / float(maxi(1, _web_total_size)), 0.0, 1.0)
		_on_worker_progress(0.01 + ratio * 0.06, "Uploading ROM (%d / %d MB)..." % [_web_received / 1048576, maxi(1, _web_total_size / 1048576)])
	if done:
		_web_fa.flush()
		_web_fa.close()
		_web_fa = null
		var res := _run_extraction_pipeline(Callable(self, "_on_worker_progress"))
		_on_worker_finished(res)


func _on_web_file_error(args: Array) -> void:
	if _web_fa != null:
		_web_fa.close()
		_web_fa = null
	_set_error(str(args[0]) if not args.is_empty() else "Browser file picker error.")


# =============================================================================
# 3. Reusable Static Import Pipeline (CLI / Tests / Native / Web)
# =============================================================================

static func import_rom_from_path(src_path: String, progress_cb: Callable = Callable()) -> Dictionary:
	if src_path.is_empty() or not FileAccess.file_exists(src_path):
		return {"ok": false, "error": "ROM file not found: " + src_path}

	_report(progress_cb, 0.03, "Verifying ROM header & NitroFS tables...")
	var probe = _NdsRom.open_file(src_path, true)
	if probe == null or not probe.is_valid_psz_usa():
		var bad_code := str(probe.game_code) if probe != null else ""
		if probe != null:
			probe.close()
		return {
			"ok": false,
			"error": "Invalid ROM (expected Phantasy Star Zero USA NTR-C24E, got '%s')." % bad_code,
			"game_code": bad_code,
		}
	probe.close()

	PSZAssetLoader.close_rom()
	PSZAssetLoader.clear_caches()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rom"))
	var abs_src := ProjectSettings.globalize_path(src_path)
	var abs_dst := ProjectSettings.globalize_path(PSZAssetLoader.ROM_PATH)
	if abs_src != abs_dst:
		_report(progress_cb, 0.06, "Copying ROM into user://rom/psz.nds...")
		var fin := FileAccess.open(src_path, FileAccess.READ)
		var fout := FileAccess.open(PSZAssetLoader.ROM_PATH, FileAccess.WRITE)
		if fin == null or fout == null:
			if fin != null: fin.close()
			if fout != null: fout.close()
			return {"ok": false, "error": "Failed to copy ROM into user://rom/psz.nds."}
		var total := fin.get_length()
		var copied := 0
		while copied < total:
			var n := mini(CHUNK_BYTES, total - copied)
			var buf := fin.get_buffer(n)
			if buf.is_empty():
				break
			fout.store_buffer(buf)
			copied += buf.size()
		fin.close()
		fout.flush()
		fout.close()
		if copied != total:
			return {"ok": false, "error": "Incomplete ROM copy (%d / %d bytes)." % [copied, total]}

	return _run_extraction_pipeline(progress_cb)


static func import_rom_from_bytes(rom_bytes: PackedByteArray, progress_cb: Callable = Callable()) -> Dictionary:
	if rom_bytes.size() < 0x200:
		return {"ok": false, "error": "ROM byte buffer is too small."}
	var probe = _NdsRom.new()
	if not probe.load_from_bytes(rom_bytes, true) or not probe.is_valid_psz_usa():
		var bad_code := str(probe.game_code)
		probe.close()
		return {"ok": false, "error": "Invalid ROM bytes (expected NTR-C24E, got '%s')." % bad_code}
	probe.close()

	PSZAssetLoader.close_rom()
	PSZAssetLoader.clear_caches()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rom"))
	var fout := FileAccess.open(PSZAssetLoader.ROM_PATH, FileAccess.WRITE)
	if fout == null:
		return {"ok": false, "error": "Cannot write user://rom/psz.nds."}
	fout.store_buffer(rom_bytes)
	fout.flush()
	fout.close()
	return _run_extraction_pipeline(progress_cb)


static func _run_extraction_pipeline(progress_cb: Callable = Callable()) -> Dictionary:
	var rom = _NdsRom.open_file(PSZAssetLoader.ROM_PATH, true)
	if rom == null or not rom.is_valid_psz_usa():
		var code := str(rom.game_code) if rom != null else ""
		if rom != null:
			rom.close()
		return {"ok": false, "error": "Stored ROM invalid (expected NTR-C24E, got '%s')." % code}

	# Ensure manifest isn't marked ready until all core stages succeed
	var abs_manifest := ProjectSettings.globalize_path(PSZAssetLoader.MANIFEST_PATH)
	if FileAccess.file_exists(PSZAssetLoader.MANIFEST_PATH):
		DirAccess.remove_absolute(abs_manifest)

	var t0 := Time.get_ticks_msec()
	var table_res: Dictionary = _TableExt.extract_core_tables(rom, progress_cb)
	if int(table_res.get("enemies", 0)) < 50 or int(table_res.get("items_mapped", 0)) < 400:
		rom.close()
		if FileAccess.file_exists(PSZAssetLoader.MANIFEST_PATH):
			DirAccess.remove_absolute(abs_manifest)
		return {"ok": false, "error": "Core table extraction produced incomplete data."}

	var media_res: Dictionary = _MediaExt.extract_core_media(rom, progress_cb)
	var sfx_count: int = _Sdat.extract_core_sfx(rom, progress_cb)

	# Confirm manifest after all 3 stages completed cleanly
	_TableExt.write_manifest(rom)
	var out := {
		"ok": true,
		"game_code": rom.game_code,
		"title": rom.title,
		"sha256": rom.sha256,
		"exact_retail": rom.is_exact_retail_usa_sha256(),
		"enemies": int(table_res.get("enemies", 0)),
		"items_mapped": int(table_res.get("items_mapped", 0)),
		"logos": int(media_res.get("logos", 0)),
		"palette_icons": int(media_res.get("palette_icons", 0)),
		"sfx": sfx_count,
		"elapsed_ms": Time.get_ticks_msec() - t0,
	}
	rom.close()
	PSZAssetLoader.close_rom()
	PSZAssetLoader.clear_caches()
	_report(progress_cb, 1.0, "ROM import complete!")
	return out


static func _report(cb: Callable, pct: float, msg: String) -> void:
	if cb.is_valid():
		cb.call(pct, msg)
