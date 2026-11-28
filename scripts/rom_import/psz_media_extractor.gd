class_name PSZMediaExtractor
extends RefCounted
## Pure-GDScript extractor for PSZ Visual Novel scripts/portraits, ending credits,
## stage/effect UV & material animations, boot logos, title logo, palette icons, and UI sprites.

const _Formats := preload("res://scripts/rom_import/psz_rom_formats.gd")
const _Builder := preload("res://scripts/rom_import/psz_nsbmd_builder.gd")

const OBS_BTLAP2A_NAMES := [
	"attack", "heavy", "dodge",
	"tech_foie", "tech_barta", "tech_zonde", "tech_grants", "tech_megid",
	"tech_resta", "tech_anti", "tech_shifta", "tech_deband", "tech_jellen", "tech_zalure",
	"itm_monomate", "itm_dimate", "itm_trimate", "itm_monofluid", "itm_difluid", "itm_trifluid",
	"itm_sol_atomizer", "itm_star_atomizer", "itm_moon_atomizer",
	"remove_all", "remove", "itm_telepipe", "itm_trap_vision",
	"itm_heat_trap", "itm_ice_trap", "itm_light_trap", "itm_heal_trap",
]

const OBS_BTLAP2B_NAMES := [
	"interact", "photon_art",
	"tech_foie_charged", "tech_barta_charged", "tech_zonde_charged", "tech_grants_charged",
	"tech_megid_charged", "tech_resta_charged", "tech_shifta_charged", "tech_deband_charged",
	"tech_jellen_charged", "tech_zalure_charged", "tech_anti_charged",
]

const OBS_MENUAPC_NAMES := ["slot_empty", "slot_frame_active", "slot_frame_selected"]

const ZBB_OPS := {
	0x02: "CALL_EVENT", 0x03: "SAY", 0x04: "SAY_KEEP", 0x06: "CHOICE", 0x07: "GET_RET",
	0x14: "GET_FLAG", 0x15: "SET_FLAG", 0x16: "GET_PROGRESS", 0x17: "SET_PROGRESS",
	0x1A: "SHOW_CHARA", 0x1C: "SHOW_CHARA", 0x1D: "HIDE_CHARA", 0x1F: "HIDE_CHARA",
	0x20: "MOVE_CHARA", 0x22: "SET_BG", 0x25: "SET_CG", 0x3E: "PLAY_BGM", 0x3F: "STOP_BGM",
	0x45: "GET_SEX", 0x46: "GET_RACE", 0x47: "GET_JOB",
}


static func extract_core_media(rom, progress_cb: Callable = Callable()) -> Dictionary:
	_report(progress_cb, 0.78, "Compiling Story Scripts & Ending Credits...")
	_extract_vn_scripts(rom)
	_extract_ending_credits(rom)

	_report(progress_cb, 0.84, "Decoding Boot Logos, Title Logo & UI Sprites...")
	var logos_c := _extract_logos_and_core_ui(rom)

	_report(progress_cb, 0.88, "Extracting 47 Action Palette Icons...")
	var icons_c := _extract_palette_icons(rom)

	_report(progress_cb, 0.92, "Extracting Stage & Effect UV/Material Animations...")
	_extract_effect_uv_and_anims(rom)
	extract_stage_uv_anims(rom, ["00"])  # City upfront, field zones extracted lazily on demand!
	return {"logos": logos_c, "palette_icons": icons_c}


static func _report(cb: Callable, pct: float, msg: String) -> void:
	if cb.is_valid():
		cb.call(pct, msg)


static func _write_json(path: String, data: Variant) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var fa := FileAccess.open(path, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(data))
		fa.close()


static func _save_png(img: Image, path: String) -> void:
	if img == null:
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	img.save_png(path)


# =============================================================================
# 1. Boot Logos, Title Logo & Core UI Sprites
# =============================================================================

static func _extract_logos_and_core_ui(rom) -> int:
	var cnt := 0
	for stem in ["bgm_logo_nin", "bgm_logo_sega", "bgm_logo_cri", "bgm_logo_mobi", "bgm_logo_wifi"]:
		var ncgr: PackedByteArray = rom.read_file("sprite/logo/%s.NCGR" % stem)
		var nclr: PackedByteArray = rom.read_file("sprite/logo/%s.NCLR" % stem)
		var nscr: PackedByteArray = rom.read_file("sprite/logo/%s.NSCR" % stem)
		if ncgr.is_empty() or nclr.is_empty():
			continue
		var img: Image = _Formats.decode_ncgr_nclr_nscr(ncgr, nclr, nscr, false)
		if img != null:
			if img.get_width() == 256 and img.get_height() == 256:
				img = img.get_region(Rect2i(0, 0, 256, 192))
			_save_png(img, "user://rom_assets/textures/logos/%s.png" % stem)
			cnt += 1

	# Title logo: DSCSE title_m first (clean transparent cutout), fallback NTFT or bgm_psdstitle_ss
	var logo_img: Image = render_dscse_image(
		rom.read_file("titleseq/title_m.dscse"),
		rom.read_file("titleseq/title_m.ntft"),
		rom.read_file("titleseq/title_m.ntfp"),
		0
	)
	if logo_img == null:
		logo_img = _Formats.decode_ncgr_nclr_nscr(
			rom.read_file("sprite/titleseq/bgm_psdstitle_ss.NCGR"),
			rom.read_file("sprite/titleseq/bgm_psdstitle_ss.NCLR"),
			rom.read_file("sprite/titleseq/bgm_psdstitle_ss.NSCR"),
			true
		)
	if logo_img != null:
		_save_png(logo_img, "user://rom_assets/title/logo.png")

	# Key core UI backgrounds
	for uispec in [
		["sprite/quest_counter/bgs_qtc", "user://rom_assets/textures/ui/quest_counter_bgs_qtc.png"],
		["sprite/titleseq/bgs_csel", "user://rom_assets/textures/ui/titleseq_bgs_csel.png"],
	]:
		var pref: String = uispec[0]
		var im: Image = _Formats.decode_ncgr_nclr_nscr(
			rom.read_file(pref + ".NCGR"),
			rom.read_file(pref + ".NCLR"),
			rom.read_file(pref + ".NSCR"),
			false
		)
		if im != null:
			if im.get_width() == 256 and im.get_height() == 256:
				im = im.get_region(Rect2i(0, 0, 256, 192))
			_save_png(im, str(uispec[1]))

	return cnt


# =============================================================================
# 2. Action Palette Icons (47 OAM 1D Cells + DS Triad Housing + PB Silver Badge)
# =============================================================================

static func _extract_palette_icons(rom) -> int:
	var nclr_raw: PackedByteArray = rom.read_file("sprite/obs_btl/obs_btlcom.NCLR")
	if nclr_raw.is_empty():
		return 0
	var pal: PackedByteArray = _Formats.decode_nclr_bytes(nclr_raw)
	if pal.size() < 4:
		return 0
	pal[3] = 0

	var out_dir := "user://rom_assets/textures/ui/palette"
	var manifest: Dictionary = {"icons": {}}
	var batches := [
		["obs_btlap2a", "sprite/actplt/obs_btlap2a.NCGR", "sprite/actplt/obs_btlap2a.NCER", OBS_BTLAP2A_NAMES],
		["obs_btlap2b", "sprite/actplt/obs_btlap2b.NCGR", "sprite/actplt/obs_btlap2b.NCER", OBS_BTLAP2B_NAMES],
		["obs_menuapc", "sprite/editactplt/obs_menuapc.NCGR", "sprite/editactplt/obs_menuapc.NCER", OBS_MENUAPC_NAMES],
	]
	var total := 0
	var grants_charged_img: Image = null

	for batch in batches:
		var bank_name: String = batch[0]
		var imgs := _decode_1d_cells(rom.read_file(batch[1]), rom.read_file(batch[2]), pal)
		var names: Array = batch[3]
		var limit: int = mini(imgs.size(), names.size())
		for idx in range(limit):
			var nm: String = str(names[idx])
			var im: Image = imgs[idx]
			if nm == "tech_grants_charged":
				grants_charged_img = im
			var dst := "%s/%s.png" % [out_dir, nm]
			_save_png(im, dst)
			manifest["icons"][nm] = {
				"bank": bank_name, "cell": idx,
				"res_path": "res://assets/textures/ui/palette/%s.png" % nm,
				"width": im.get_width(), "height": im.get_height(),
			}
			total += 1

	# DS-styled Photon Blast icon (silver-white tint of charged Grants burst) + 128x128 HUD octagon badge
	var pb_img := _make_silver_pb_icon(grants_charged_img)
	_save_png(pb_img, out_dir + "/photon_blast.png")
	_save_png(_make_hud_pb_badge(pb_img), "user://rom_assets/textures/ui/hud_hex_pb.png")
	manifest["icons"]["photon_blast"] = {
		"bank": "rom_derived", "cell": 0,
		"res_path": "res://assets/textures/ui/palette/photon_blast.png",
		"width": 64, "height": 64,
	}

	# DS triad backing frames (256x134 with 3 octagonal wells centered at (53,55), (117,83), (181,55))
	_save_png(_make_triad_bg(false), out_dir + "/palette_bg.png")
	_save_png(_make_triad_bg(true), out_dir + "/palette_bg_r.png")
	_write_json(out_dir + "/icon_manifest.json", manifest)
	return total


static func _decode_1d_cells(ncgr_raw: PackedByteArray, ncer_raw: PackedByteArray, pal: PackedByteArray) -> Array[Image]:
	var ncgr: PackedByteArray = _Formats.decompress_zpr(ncgr_raw)
	var ncer: PackedByteArray = _Formats.decompress_zpr(ncer_raw)
	if ncgr.size() < 48 or ncer.size() < 48:
		return []
	var goff: int = ncgr.decode_u16(12)
	var dsz: int = ncgr.decode_u32(goff + 24)
	var data_off: int = ncgr.decode_u32(goff + 28)
	var pix: PackedByteArray = ncgr.slice(goff + 8 + data_off, mini(ncgr.size(), goff + 8 + data_off + dsz))

	var coff: int = ncer.decode_u16(12)
	var n_cells: int = ncer.decode_u16(coff + 8)
	var bank_mode: int = ncer.decode_u16(coff + 10)
	var cell_off: int = ncer.decode_u32(coff + 12)
	var cbase: int = coff + 8 + cell_off
	var entry_sz: int = 16 if bank_mode == 1 else 8
	var pal_cnt: int = int(pal.size() / 4)

	var imgs: Array[Image] = []
	for ci in range(n_cells):
		var eo: int = cbase + ci * entry_sz
		var oam_off: int = ncer.decode_u32(eo + 4)
		var oam_start: int = cbase + n_cells * entry_sz + oam_off
		if oam_start + 6 > ncer.size():
			imgs.append(Image.create(64, 64, false, Image.FORMAT_RGBA8))
			continue
		var a2: int = ncer.decode_u16(oam_start + 4)
		var tile: int = a2 & 0x3FF
		var byte_off: int = tile * 128

		var buf := PackedByteArray()
		buf.resize(32 * 32 * 4)
		for tr in range(4):
			for tc in range(4):
				var tbase: int = byte_off + (tr * 4 + tc) * 64
				for y in range(8):
					for x in range(8):
						var s_off: int = tbase + y * 8 + x
						var px: int = pix[s_off] if s_off < pix.size() else 0
						if px < pal_cnt:
							var dp: int = ((tr * 8 + y) * 32 + (tc * 8 + x)) * 4
							var sp: int = px * 4
							buf[dp] = pal[sp]; buf[dp + 1] = pal[sp + 1]; buf[dp + 2] = pal[sp + 2]; buf[dp + 3] = pal[sp + 3]
		var im32 := Image.create_from_data(32, 32, false, Image.FORMAT_RGBA8, buf)
		var bbox: Rect2i = im32.get_used_rect()
		if bbox.size.x > 0 and bbox.size.y > 0:
			var crop := im32.get_region(bbox)
			var centered := Image.create(24, 24, false, Image.FORMAT_RGBA8)
			centered.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(int((24 - crop.get_width()) / 2), int((24 - crop.get_height()) / 2)))
			centered.resize(64, 64, Image.INTERPOLATE_NEAREST)
			imgs.append(centered)
		else:
			im32.resize(64, 64, Image.INTERPOLATE_NEAREST)
			imgs.append(im32)
	return imgs


static func _make_silver_pb_icon(src: Image) -> Image:
	if src == null:
		return Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var out: Image = src.duplicate() as Image
	for y in range(out.get_height()):
		for x in range(out.get_width()):
			var c: Color = out.get_pixel(x, y)
			if c.a > 0.05:
				var lum: float = c.r * 0.30 + c.g * 0.59 + c.b * 0.11
				var v := clampf(lum * 1.18 + 0.08, 0.0, 1.0)
				out.set_pixel(x, y, Color(v * 0.94, v * 0.97, minf(1.0, v * 1.04), c.a))
	return out


static func _make_hud_pb_badge(pb_icon: Image) -> Image:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var ctr := Vector2(63.5, 63.5)
	for y in range(sz):
		for x in range(sz):
			var dx := absf(float(x) - ctr.x)
			var dy := absf(float(y) - ctr.y)
			var d := maxf(maxf(dx, dy), (dx + dy) * 0.7071)
			if d <= 56.0:
				if d >= 51.0:
					img.set_pixel(x, y, Color8(232, 184, 52, 255))
				elif d >= 47.0:
					img.set_pixel(x, y, Color8(255, 224, 120, 220))
				else:
					img.set_pixel(x, y, Color8(10, 14, 22, 245))
	if pb_icon != null:
		var scaled := pb_icon.duplicate()
		scaled.resize(88, 88, Image.INTERPOLATE_NEAREST)
		img.blend_rect(scaled, Rect2i(0, 0, 88, 88), Vector2i(20, 20))
	return img


static func _make_triad_bg(is_back: bool) -> Image:
	var w := 256
	var h := 134
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var border_col := Color8(255, 165, 48, 255) if is_back else Color8(92, 188, 255, 255)
	var fill_col := Color8(16, 22, 34, 232)
	var well_col := Color8(8, 12, 20, 248)
	var centers := [Vector2(53, 55), Vector2(117, 83), Vector2(181, 55)]
	for y in range(h):
		for x in range(w):
			var min_d := 9999.0
			for c: Vector2 in centers:
				var dx := absf(float(x) - c.x)
				var dy := absf(float(y) - c.y)
				var d := maxf(maxf(dx, dy), (dx + dy) * 0.7071)
				if d < min_d:
					min_d = d
			if min_d <= 35.0:
				if min_d >= 31.5:
					img.set_pixel(x, y, border_col)
				elif min_d >= 27.0:
					img.set_pixel(x, y, fill_col)
				else:
					img.set_pixel(x, y, well_col)
	return img


# =============================================================================
# 3. Visual Novel Scripts, Ending Credits & Lazy Portrait/Event/Player/UI Decoders
# =============================================================================

static func _extract_vn_scripts(rom) -> void:
	var sp_banks: Array = _Formats.parse_text_bin(rom.read_file("event/text/text_story_name.bin"))
	var speakers: Array = sp_banks[0] if not sp_banks.is_empty() else []
	var text_map := {
		"npc": "event/text/text_story_npc.bin",
		"st01h": "event/text/text_story_01h.bin", "st01n": "event/text/text_story_01n.bin", "st01c": "event/text/text_story_01c.bin",
		"st02h": "event/text/text_story_02h.bin", "st02n": "event/text/text_story_02n.bin", "st02c": "event/text/text_story_02c.bin",
		"st03h": "event/text/text_story_03h.bin", "st03n": "event/text/text_story_03n.bin", "st03c": "event/text/text_story_03c.bin",
		"st04s": "event/text/text_story_04.bin", "st05s": "event/text/text_story_05.bin", "st06s": "event/text/text_story_06.bin",
		"st07h": "event/text/text_story_07h.bin", "st07nc": "event/text/text_story_07nc.bin",
		"tutorial": "event/text/text_story_tutorial.bin", "ending": "event/text/text_story_ending.bin",
	}
	for i in range(1, 16):
		text_map["sq%02d" % i] = "event/text/text_sub_%02d.bin" % i

	var texts_json: Dictionary = {}
	for tk: String in text_map.keys():
		var banks := _parse_event_text_banks(rom.read_file(text_map[tk]))
		var bstr: Dictionary = {}
		for bi: int in banks.keys():
			bstr[str(bi)] = banks[bi]
		texts_json[tk] = bstr

	var npc_bank_map := {
		"npc10": ["npc", 0], "npc11": ["npc", 1], "npc12": ["npc", 2], "npc13": ["npc", 3],
		"npc20": ["npc", 4], "npc21": ["npc", 5], "npc22": ["npc", 6], "npc23": ["npc", 7], "npc30": ["npc", 8],
	}
	var re_ev := RegEx.new()
	re_ev.compile("^(st\\d+(?:h|n|c|s|nc)|sq\\d+)_ev(\\d+)$")

	var scripts: Dictionary = {}
	for zp: String in rom.list_files("event/script/"):
		if not zp.ends_with(".zbb"):
			continue
		var key := zp.get_file().get_basename()
		if key.begins_with("db_test"):
			continue
		var code := _decode_zbb_lines(rom.read_file(zp))
		var tfile := ""
		var tbank := 0
		if npc_bank_map.has(key):
			tfile = str(npc_bank_map[key][0]); tbank = int(npc_bank_map[key][1])
		else:
			var m := re_ev.search(key)
			if m != null:
				tfile = m.get_string(1)
				tbank = 0 if key == "st01n_ev10" else int(m.get_string(2))
			elif key == "tutorial_kai": tfile = "tutorial"; tbank = 0
			elif key == "tutorial_sarisa": tfile = "tutorial"; tbank = 1
			elif key == "ending": tfile = "ending"; tbank = 0
		scripts[key] = {"text_file": tfile, "text_bank": tbank, "code": code}

	var event_id_map := {
		"1000": "st01h_ev00", "1001": "st01h_ev01", "1002": "st01h_ev02", "1003": "st01h_ev03", "1004": "st01h_ev04",
		"1005": "st01h_ev05", "1006": "st01h_ev06", "1007": "st01h_ev07", "1008": "st01h_ev08", "1009": "st01h_ev09",
		"1100": "st01n_ev00", "1101": "st01n_ev01", "1102": "st01n_ev02", "1103": "st01n_ev03", "1104": "st01n_ev04",
		"1105": "st01n_ev05", "1106": "st01n_ev06", "1107": "st01n_ev07", "1108": "st01n_ev08", "1110": "st01n_ev10",
		"9000": "tutorial_kai", "9001": "tutorial_sarisa",
		"1200": "st01c_ev00", "1201": "st01c_ev01", "1202": "st01c_ev02", "1203": "st01c_ev03", "1204": "st01c_ev04",
		"1205": "st01c_ev05", "1206": "st01c_ev06", "1207": "st01c_ev07", "1208": "st01c_ev08",
		"2000": "st02h_ev00", "2001": "st02h_ev01", "2002": "st02h_ev02", "2003": "st02h_ev03", "2004": "st02h_ev04",
		"2005": "st02h_ev05", "2006": "st02h_ev06", "2007": "st02h_ev07", "2008": "st02h_ev08", "2009": "st02h_ev09",
		"2100": "st02n_ev00", "2101": "st02n_ev01", "2102": "st02n_ev02", "2103": "st02n_ev03", "2104": "st02n_ev04",
		"2105": "st02n_ev05", "2106": "st02n_ev06", "2107": "st02n_ev07", "2108": "st02n_ev08",
		"2200": "st02c_ev00", "2201": "st02c_ev01", "2202": "st02c_ev02", "2203": "st02c_ev03", "2204": "st02c_ev04",
		"2205": "st02c_ev05", "2206": "st02c_ev06", "2207": "st02c_ev07", "2208": "st02c_ev08", "2209": "st02c_ev09",
		"3000": "st03h_ev00", "3001": "st03h_ev01", "3002": "st03h_ev02", "3003": "st03h_ev03", "3004": "st03h_ev04",
		"3005": "st03h_ev05", "3006": "st03h_ev06", "3007": "st03h_ev07",
		"3100": "st03n_ev00", "3101": "st03n_ev01", "3102": "st03n_ev02", "3103": "st03n_ev03", "3104": "st03n_ev04",
		"3105": "st03n_ev05", "3106": "st03n_ev06", "3107": "st03n_ev07",
		"3200": "st03c_ev00", "3201": "st03c_ev01", "3202": "st03c_ev02", "3203": "st03c_ev03", "3204": "st03c_ev04",
		"3205": "st03c_ev05", "3206": "st03c_ev06",
		"4000": "st04s_ev00", "4001": "st04s_ev01", "4002": "st04s_ev02", "4003": "st04s_ev03", "4004": "st04s_ev04",
		"4005": "st04s_ev05", "4006": "st04s_ev06",
		"5000": "st05s_ev00", "5001": "st05s_ev01", "5002": "st05s_ev02", "5003": "st05s_ev03", "5004": "st05s_ev04",
		"5005": "st05s_ev05", "5006": "st05s_ev06",
		"6000": "st06s_ev00", "6001": "st06s_ev01", "6002": "st06s_ev02", "6003": "st06s_ev03", "6004": "st06s_ev04",
		"7000": "st07h_ev00", "7001": "st07h_ev01", "7002": "st07h_ev02", "7003": "st07h_ev03", "7004": "st07h_ev04",
		"7005": "st07h_ev05",
	}
	_write_json("user://rom_data/events/vn_scripts.json", {
		"speakers": speakers, "event_id_map": event_id_map, "scripts": scripts, "texts": texts_json,
	})


static func _parse_event_text_banks(raw: PackedByteArray) -> Dictionary:
	if raw.is_empty():
		return {}
	var dec: PackedByteArray = _Formats.decompress_zpr(raw)
	if dec.size() < 0x80:
		return {}
	var nz: Array = []
	for i in range(32):
		var o: int = dec.decode_u32(i * 4)
		if o > 0 and o < dec.size():
			nz.append([i, o])
	if nz.is_empty():
		return {}
	var pool_start: int = dec.decode_u32(int(nz[0][1]))
	var banks: Dictionary = {}
	for k in range(nz.size()):
		var bi: int = int(nz[k][0])
		var off: int = int(nz[k][1])
		var arr_end: int = int(nz[k + 1][1]) if k + 1 < nz.size() else pool_start
		arr_end = mini(arr_end, pool_start)
		var cnt: int = maxi(0, int((arr_end - off) / 4))
		var soffs: Array[int] = []
		for idx in range(cnt):
			soffs.append(dec.decode_u32(off + idx * 4))
		var lines: Array[String] = []
		for idx in range(cnt):
			var so: int = soffs[idx]
			if so + 8 > dec.size():
				lines.append("")
				continue
			var l1: int = dec.decode_u32(so)
			var l2: int = dec.decode_u32(so + 4)
			if l1 == l2 and l1 <= 4096 and so + 8 + l1 <= dec.size():
				lines.append(_Formats._clean_utf8(dec.slice(so + 8, so + 8 + l1)))
			else:
				var end_s: int = soffs[idx + 1] if idx + 1 < cnt else dec.size()
				var raw_slice := dec.slice(so + 8, end_s)
				var nul := raw_slice.find(0)
				if nul >= 0:
					raw_slice = raw_slice.slice(0, nul)
				lines.append(_Formats._clean_utf8(raw_slice))
		banks[bi] = lines
	return banks


static func _decode_zbb_lines(raw: PackedByteArray) -> Array[String]:
	if raw.is_empty():
		return []
	var dec: PackedByteArray = _Formats.decompress_zpr(raw)
	for i in range(dec.size()):
		dec[i] = dec[i] ^ 0xFF
	var out: Array[String] = []
	var start := 0
	for pos in range(dec.size() + 1):
		if pos == dec.size() or dec[pos] == 0x0A:
			var end_l := pos
			while end_l > start and dec[end_l - 1] == 0x0D:
				end_l -= 1
			if end_l > start:
				var s := ""
				var i := start
				while i < end_l:
					var b: int = dec[i]
					if b == 0x94 and i + 1 < end_l:
						var op: int = dec[i + 1]
						s += "@" + str(ZBB_OPS.get(op, "OP_%02X" % op))
						i += 2
					elif b == 0x84: s += "IF "; i += 1
					elif b == 0x85: s += " THEN "; i += 1
					elif b == 0x86: s += "LABEL "; i += 1
					elif b == 0x87: s += "GOTO "; i += 1
					elif b == 0x88: s += "GOSUB "; i += 1
					elif b == 0x89: s += "RETURN"; i += 1
					elif b == 0x8A: s += "END"; i += 1
					elif b == 0x96: s += "WHILE "; i += 1
					elif b == 0x97: s += "WEND"; i += 1
					elif b >= 0x20 and b <= 0x7E:
						s += String.chr(b); i += 1
					else:
						i += 1
				s = s.strip_edges()
				if not s.is_empty():
					out.append(s)
			start = pos + 1
	return out


static func _extract_ending_credits(rom) -> void:
	var cpath := "ending/text/common_text.bin"
	if not rom.has_file(cpath):
		cpath = "ending/common_text.bin"
	var cred_lines: Array[String] = []
	if rom.has_file(cpath):
		var secs: Array = _Formats.parse_text_bin(rom.read_file(cpath))
		if not secs.is_empty():
			var sec0: Array = secs[0]
			var half: int = int(sec0.size() / 2) if (sec0.size() >= 800 and sec0.size() % 2 == 0 and str(sec0[int(sec0.size() / 2)]) in ["C", "L", "R"]) else sec0.size()
			for i in range(half):
				var t := str(sec0[i]).strip_edges()
				if t == "0" or t.is_empty(): cred_lines.append("")
				elif t == "*SEGA": cred_lines.append("SEGA")
				elif t == "*0": cred_lines.append("PHANTASY STAR ZERO")
				elif t.begins_with("*") and t.length() == 2 and t[1].is_valid_int(): continue
				else: cred_lines.append(t)
	var script_raw: PackedByteArray = _Formats.decompress_zpr(rom.read_file("ending/ending_sclipt_sub.txt"))
	var script_txt := _Formats._ascii_raw(script_raw) if not script_raw.is_empty() else ""
	_write_json("user://rom_data/events/ending_credits.json", {"credits": cred_lines, "script": script_txt})


# =============================================================================
# 4. Stage & Effect BTA0 / BMA0 / BTP0 / BCA0 Metadata
# =============================================================================

static func extract_stage_uv_anims(rom, only_zones: Array = []) -> Dictionary:
	var out: Dictionary = {}
	var existing_p := "user://rom_data/animations/stage_uv_anims.json"
	if FileAccess.file_exists(existing_p) and not only_zones.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(existing_p))
		if parsed is Dictionary:
			out = parsed

	for sp: String in rom.list_files("scene/"):
		if not sp.ends_with(".narc"):
			continue
		var parts := sp.trim_prefix("scene/").split("/")
		if parts.size() < 3:
			continue
		if not only_zones.is_empty() and not (parts[0] in only_zones):
			continue
		var rm := sp.get_file().get_basename()
		var dec_dict := _decode_room_bta(rom.read_file(sp))
		if not dec_dict.is_empty():
			out[rm] = dec_dict
	_write_json(existing_p, out)
	return out


static func _decode_room_bta(narc_raw: PackedByteArray) -> Dictionary:
	var ents: Array[Dictionary] = _Formats.parse_narc(narc_raw)
	var bmd_data := PackedByteArray(); var bta_data := PackedByteArray()
	for ent in ents:
		var d: PackedByteArray = ent["data"]
		if bmd_data.is_empty() and _Formats._magic_eq(d, 0, "BMD0"): bmd_data = d
		elif bta_data.is_empty() and _Formats._magic_eq(d, 0, "BTA0"): bta_data = d
	if bta_data.is_empty():
		return {}
	var bmd_mats: Dictionary = {}
	if not bmd_data.is_empty():
		var models := _Builder.decode_nsbmd(bmd_data)
		if not models.is_empty():
			for m: Dictionary in models[0].get("materials", []):
				bmd_mats[str(m["name"])] = m
	return _decode_bta0_srt0(bta_data, bmd_mats)


static func _decode_bta0_srt0(raw_bta: PackedByteArray, bmd_mats: Dictionary = {}) -> Dictionary:
	var data: PackedByteArray = _Formats.decompress_zpr(raw_bta)
	if data.size() < 28 or not _Formats._magic_eq(data, 0, "BTA0"):
		return {}
	var n_blk: int = data[14]
	var off: int = data.decode_u32(16) if n_blk >= 1 else 20
	if off + 12 > data.size() or not _Formats._magic_eq(data, off, "SRT0"):
		return {}
	var anms: Array[Dictionary] = _Formats.read_nitro_dict(data, off + 8)
	if anms.is_empty():
		return {}
	var a_off: int = off + (anms[0]["val"] as PackedByteArray).decode_u32(0)
	if a_off + 12 > data.size():
		return {}
	var num_frame: int = data.decode_u16(a_off + 4)
	if num_frame == 0:
		return {}
	var mdict := _Formats.read_nitro_dict(data, a_off + 8)
	var animated_mats: Dictionary = {}
	for item in mdict:
		var mname: String = item["name"]
		var mval: PackedByteArray = item["val"]
		if mval.size() < 40:
			continue
		var bmd_mat: Dictionary = bmd_mats.get(mname, {})
		var base_uv_t: Vector2 = bmd_mat.get("uv_trans", Vector2.ZERO)
		var base_uv_s: Vector2 = bmd_mat.get("uv_scale", Vector2.ONE)
		var tex_mtx_mode: int = int(bmd_mat.get("tex_mtx_mode", 0))
		var flip_s := bool(bmd_mat.get("flip_s", false))
		var flip_t := bool(bmd_mat.get("flip_t", false))

		var chans: Dictionary = {}
		var cnames := ["scale_s", "scale_t", "rot", "trans_s", "trans_t"]
		for ci in range(5):
			var ex_info: int = mval.decode_u32(ci * 8)
			var raw_val: int = mval.decode_u32(ci * 8 + 4)
			if (ex_info & 0x20000000) != 0:
				continue
			var is_fx16: bool = (ex_info & 0x10000000) != 0
			var step: int = 1 << ((ex_info >> 30) & 3)
			var n_samples: int = maxi(1, int((num_frame + step - 1) / step))
			var arr_off: int = a_off + raw_val
			var vals: Array[float] = []
			var vmin := 1e9; var vmax := -1e9
			for fi in range(n_samples):
				var v := 0.0
				if cnames[ci] == "rot":
					if arr_off + fi * 4 + 4 <= data.size():
						v = float(data.decode_s16(arr_off + fi * 4)) / 4096.0
				elif is_fx16:
					if arr_off + fi * 2 + 2 <= data.size():
						v = float(data.decode_s16(arr_off + fi * 2)) / 4096.0
				else:
					if arr_off + fi * 4 + 4 <= data.size():
						v = float(data.decode_s32(arr_off + fi * 4)) / 4096.0
				vals.append(snappedf(v, 0.00001))
				vmin = minf(vmin, v); vmax = maxf(vmax, v)
			if vals.is_empty() or (vmax - vmin < 1e-4):
				continue
			if cnames[ci] == "trans_s" and not bmd_mat.is_empty():
				var s_mul := base_uv_s.x if tex_mtx_mode == 2 else 1.0
				for vi in range(vals.size()): vals[vi] = snappedf((vals[vi] - base_uv_t.x) * s_mul, 0.0001)
				if flip_s: chans["mirror_s"] = true
			elif cnames[ci] == "trans_t" and not bmd_mat.is_empty():
				var t_mul := base_uv_s.y if tex_mtx_mode == 2 else 1.0
				for vi in range(vals.size()): vals[vi] = snappedf((vals[vi] - base_uv_t.y) * t_mul, 0.0001)
				if flip_t: chans["mirror_t"] = true

			var dur := maxf(1.0 / 30.0, float(num_frame) / 30.0)
			var v0 := vals[0]; var v1 := vals[vals.size() - 1]; var span := v1 - v0
			var is_lin := true
			if vals.size() >= 3:
				for idx in range(vals.size()):
					if absf(vals[idx] - (v0 + span * (float(idx) / float(vals.size() - 1)))) > 0.03:
						is_lin = false; break
			if is_lin:
				chans[cnames[ci]] = {"linear": [snappedf(v0, 0.0001), snappedf(span / dur, 0.0001)]}
			else:
				var zero_diffs := 0
				for idx in range(vals.size() - 1):
					if absf(vals[idx + 1] - vals[idx]) < 1e-4: zero_diffs += 1
				if float(zero_diffs) / float(maxi(1, vals.size() - 1)) >= 0.45:
					var rle: Array = []; var cur_v := vals[0]; var cur_c := step
					for idx in range(1, vals.size()):
						if absf(vals[idx] - cur_v) < 1e-4: cur_c += step
						else: rle.append([snappedf(cur_v, 0.0001), cur_c]); cur_v = vals[idx]; cur_c = step
					rle.append([snappedf(cur_v, 0.0001), cur_c])
					chans[cnames[ci]] = {"rle": rle}
				else:
					chans[cnames[ci]] = {"keys": vals}
		if not chans.is_empty():
			animated_mats[mname] = chans
	if animated_mats.is_empty():
		return {}
	return {"frames": num_frame, "fps": 30.0, "materials": animated_mats}


static func _extract_effect_uv_and_anims(rom) -> void:
	var uv_anims: Dictionary = {}
	var fx_anims: Dictionary = {}
	for pack in [["item/effect_dat.narc", "item/effect_tex.narc"], ["item/global_dat.narc", "item/global_tex.narc"], ["item/middle_dat.narc", "item/middle_tex.narc"]]:
		var dat_ents: Array[Dictionary] = _Formats.parse_narc(rom.read_file(pack[0]))
		var tex_ents: Array[Dictionary] = _Formats.parse_narc(rom.read_file(pack[1]))
		var tex_merged := _Builder._collect_narc_textures(tex_ents)
		var bta_map: Dictionary = {}; var bma_map: Dictionary = {}; var btp_map: Dictionary = {}; var bca_map: Dictionary = {}
		for ent in dat_ents:
			var ed: PackedByteArray = _Formats.decompress_zpr(ent["data"])
			var st := str(ent["name"]).get_basename()
			if _Formats._magic_eq(ed, 0, "BTA0"): bta_map[st] = ed
			elif _Formats._magic_eq(ed, 0, "BMA0"): bma_map[st] = ed
			elif _Formats._magic_eq(ed, 0, "BTP0"): btp_map[st] = ed
			elif _Formats._magic_eq(ed, 0, "BCA0"): bca_map[st] = ed
		for ent in dat_ents:
			var ed: PackedByteArray = _Formats.decompress_zpr(ent["data"])
			if not _Formats._magic_eq(ed, 0, "BMD0"): continue
			var st := str(ent["name"]).get_basename()
			var models := _Builder.decode_nsbmd(ed, PackedByteArray(), tex_merged["ts"], tex_merged["ps"], tex_merged["po"])
			if models.is_empty(): continue
			var m0: Dictionary = models[0]
			var meta := {"native": _compute_mesh_extents(m0.get("primitives", []))}
			var max_f := 0
			if bta_map.has(st):
				var dec := _decode_bta0_srt0(bta_map[st], {})
				if not dec.is_empty():
					uv_anims[st] = dec
					var bf := int(dec.get("frames", 0))
					meta["bta"] = {"type": "BTA0", "frames": bf, "fps": 30, "duration": snappedf(float(bf) / 30.0, 0.0001)}
					max_f = maxi(max_f, bf)
			if bma_map.has(st):
				var mm := _extract_bma_meta(bma_map[st])
				if not mm.is_empty():
					meta["bma"] = mm; max_f = maxi(max_f, int(mm["frames"]))
			if bca_map.has(st):
				var bcs := _Builder.decode_nsbca(bca_map[st])
				if not bcs.is_empty():
					var cf := int(bcs[0]["frames"])
					meta["bca"] = {"type": "BCA0", "frames": cf, "fps": 30, "duration": snappedf(float(cf) / 30.0, 0.0001)}
					max_f = maxi(max_f, cf)
			if btp_map.has(st):
				var pm := _extract_btp_meta(btp_map[st], st)
				if not pm.is_empty():
					meta["btp"] = pm; max_f = maxi(max_f, int(pm["frames"]))
			meta["frames"] = max_f; meta["fps"] = 30
			meta["duration"] = snappedf(float(max_f) / 30.0, 0.0001) if max_f > 0 else 0.0
			fx_anims[st] = meta

	for fp: String in rom.list_files("scene/fse/"):
		if not fp.ends_with(".narc"): continue
		var st := fp.get_file().get_basename()
		var ents: Array[Dictionary] = _Formats.parse_narc(rom.read_file(fp))
		var bta := PackedByteArray()
		for ent in ents:
			if _Formats._magic_eq(ent["data"], 0, "BTA0"): bta = ent["data"]; break
		if not bta.is_empty():
			var dec := _decode_bta0_srt0(bta, {})
			if not dec.is_empty():
				uv_anims["fse_" + st] = dec; uv_anims[st] = dec
	_write_json("user://rom_data/animations/effect_uv_anims.json", uv_anims)
	_write_json("user://rom_data/animations/effect_anims.json", fx_anims)


static func _compute_mesh_extents(primitives: Array) -> Dictionary:
	var mn := Vector3(1e9, 1e9, 1e9); var mx := Vector3(-1e9, -1e9, -1e9)
	for pr in primitives:
		for p: Vector3 in pr.get("positions", PackedVector3Array()):
			mn = Vector3(minf(mn.x, p.x), minf(mn.y, p.y), minf(mn.z, p.z))
			mx = Vector3(maxf(mx.x, p.x), maxf(mx.y, p.y), maxf(mx.z, p.z))
	if mn.x > mx.x:
		return {"min": [0.0, 0.0, 0.0], "max": [0.0, 0.0, 0.0], "extents": [0.0, 0.0, 0.0]}
	var ex := mx - mn
	return {
		"min": [snappedf(mn.x, 0.0001), snappedf(mn.y, 0.0001), snappedf(mn.z, 0.0001)],
		"max": [snappedf(mx.x, 0.0001), snappedf(mx.y, 0.0001), snappedf(mx.z, 0.0001)],
		"extents": [snappedf(ex.x, 0.0001), snappedf(ex.y, 0.0001), snappedf(ex.z, 0.0001)],
	}


static func _extract_bma_meta(data: PackedByteArray) -> Dictionary:
	if data.size() < 28 or not _Formats._magic_eq(data, 0, "BMA0"): return {}
	var off: int = data.decode_u32(16) if data[14] >= 1 else 20
	if off + 12 > data.size() or not _Formats._magic_eq(data, off, "MAT0"): return {}
	var anms := _Formats.read_nitro_dict(data, off + 8)
	if anms.is_empty(): return {}
	var a_off: int = off + (anms[0]["val"] as PackedByteArray).decode_u32(0)
	if a_off + 8 > data.size(): return {}
	var n_frames: int = data.decode_u16(a_off + 4)
	return {"type": "BMA0", "frames": n_frames, "fps": 30, "duration": snappedf(float(n_frames) / 30.0, 0.0001)}


static func _extract_btp_meta(data: PackedByteArray, stem: String) -> Dictionary:
	if data.size() < 28 or not _Formats._magic_eq(data, 0, "BTP0"): return {}
	var off: int = data.decode_u32(16) if data[14] >= 1 else 20
	if off + 12 > data.size() or not _Formats._magic_eq(data, off, "PAT0"): return {}
	var anms := _Formats.read_nitro_dict(data, off + 8)
	if anms.is_empty(): return {}
	var a_off: int = off + (anms[0]["val"] as PackedByteArray).decode_u32(0)
	if a_off + 12 > data.size(): return {}
	var n_frames: int = data.decode_u16(a_off + 4)
	var n_tex: int = data[a_off + 6]
	var off_tex: int = data.decode_u16(a_off + 8)
	var tex_names: Array[String] = []
	for i in range(n_tex):
		tex_names.append(_Formats._ascii_cstr(data.slice(a_off + off_tex + i * 16, a_off + off_tex + (i + 1) * 16)))
	var mats: Dictionary = {}
	for mitem in _Formats.read_nitro_dict(data, a_off + 12):
		var mval: PackedByteArray = mitem["val"]
		if mval.size() < 8: continue
		var num_fv: int = mval.decode_u16(0)
		var k_off: int = mval.decode_u16(6)
		var seq: Array[String] = []
		for ki in range(num_fv):
			var ko := a_off + k_off + ki * 4
			if ko + 4 > data.size(): break
			var tidx: int = data[ko + 2]
			if tidx < tex_names.size() and not tex_names[tidx].is_empty():
				seq.append("res://assets/textures/effects/btp/%s/%s.png" % [stem, tex_names[tidx]])
		if not seq.is_empty():
			mats[mitem["name"]] = seq
	var out := {"type": "BTP0", "frames": n_frames, "fps": 30, "duration": snappedf(float(n_frames) / 30.0, 0.0001)}
	if not mats.is_empty(): out["materials"] = mats
	return out


# =============================================================================
# 5. Lazy Texture Extractors (DSCSE Portraits, Event BGs, Player Variants, UI)
# =============================================================================

static func extract_event_texture(rom, res_path: String) -> Image:
	var cache_path := res_path.replace("res://assets/", "user://rom_assets/")
	var rel := res_path.trim_prefix("res://assets/textures/events/")
	var img: Image = null
	if rel.begins_with("portraits/"):
		var parts := rel.trim_prefix("portraits/").get_basename().split("_")
		if parts.size() >= 2:
			var cid := parts[0]; var fidx := int(parts[1])
			img = render_dscse_image(
				rom.read_file("event/character/%s.dscse" % cid),
				rom.read_file("event/character/%s.ntft" % cid),
				rom.read_file("event/character/%s.ntfp" % cid),
				fidx
			)
	elif rel.begins_with("bg_"):
		var stem := rel.get_basename().trim_prefix("bg_")
		img = _decode_ntft_ntfp(rom.read_file("event/background/%s.ntft" % stem), rom.read_file("event/background/%s.ntfp" % stem))
		if img != null and img.get_height() > 192: img = img.get_region(Rect2i(0, 0, 256, 192))
	elif rel.begins_with("ev_"):
		var stem := rel.get_basename().trim_prefix("ev_")
		img = _decode_ntft_ntfp(rom.read_file("event/event/%s.ntft" % stem), PackedByteArray())
		if img != null and img.get_height() > 192: img = img.get_region(Rect2i(0, 0, 256, 192))
	elif rel.begins_with("ch_"):
		var stem := rel.get_basename().trim_prefix("ch_")
		img = _decode_ntft_ntfp(rom.read_file("event/character/%s.ntft" % stem), rom.read_file("event/character/%s.ntfp" % stem))
	if img != null:
		_save_png(img, cache_path)
	return img


static func extract_player_texture(rom, res_path: String) -> Image:
	var rel := res_path.trim_prefix("res://assets/textures/players/")
	var parts := rel.split("/")
	if parts.size() < 2:
		return null
	var code := parts[0]; var stem := parts[1].get_basename()
	var zents: Array[Dictionary] = _Formats.parse_zarc(rom.read_file("player/player_%s_tex.zarc" % code))
	for ent in zents:
		if str(ent["name"]).replace(".nsbtx", "") == stem and _Formats._magic_eq(ent["data"], 0, "BTX0"):
			var btx: Dictionary = _Formats.decode_nsbtx(ent["data"])
			var specs: Dictionary = btx["tex_specs"]
			if specs.is_empty(): break
			var tname: String = specs.keys()[0]
			var spec: Dictionary = specs[tname]
			var pals: Dictionary = btx["palettes"]; var poffs: Dictionary = btx["pal_offsets"]
			var td: Dictionary = _Formats.decode_ds_texture(spec, pals[pals.keys()[0]] if not pals.is_empty() else PackedInt32Array(), int(poffs[poffs.keys()[0]]) if (int(spec["fmt"]) == 5 and not poffs.is_empty()) else 0)
			var img: Image = td["image"]
			if img != null:
				_save_png(img, res_path.replace("res://assets/", "user://rom_assets/"))
			return img
	return null


static func extract_ui_texture(rom, res_path: String) -> Image:
	var cache_path := res_path.replace("res://assets/", "user://rom_assets/")
	var fname := res_path.get_file().get_basename()
	for sp: String in rom.list_files("sprite/"):
		if not sp.ends_with(".NCGR"):
			continue
		var sub := sp.get_base_dir().trim_prefix("sprite/").replace("/", "_")
		var stem := sp.get_file().get_basename()
		if "%s_%s" % [sub, stem] == fname:
			var pref := sp.substr(0, sp.length() - 5)
			var nclr: PackedByteArray = rom.read_file(pref + ".NCLR")
			if nclr.is_empty():
				for f: String in rom.list_dir(sp.get_base_dir()):
					if f.ends_with(".NCLR"):
						nclr = rom.read_file(sp.get_base_dir() + "/" + f); break
			var nscr: PackedByteArray = rom.read_file(pref + ".NSCR")
			var img: Image = _Formats.decode_ncgr_nclr_nscr(rom.read_file(sp), nclr, nscr, nscr.is_empty())
			if img != null:
				if not nscr.is_empty() and img.get_width() == 256 and img.get_height() == 256:
					img = img.get_region(Rect2i(0, 0, 256, 192))
				_save_png(img, cache_path)
			return img
	return null


static func extract_btp_texture(rom, res_path: String) -> Image:
	var parts := res_path.trim_prefix("res://assets/textures/effects/btp/").split("/")
	if parts.size() < 2:
		return null
	var tname := parts[1].get_basename()
	for tpack in ["item/effect_tex.narc", "item/global_tex.narc", "item/middle_tex.narc"]:
		for ent in _Formats.parse_narc(rom.read_file(tpack)):
			var td_raw: PackedByteArray = _Formats.decompress_zpr(ent["data"])
			if not _Formats._magic_eq(td_raw, 0, "BTX0"): continue
			var btx: Dictionary = _Formats.decode_nsbtx(td_raw)
			if (btx["tex_specs"] as Dictionary).has(tname):
				var spec: Dictionary = btx["tex_specs"][tname]
				var pals: Dictionary = btx["palettes"]; var poffs: Dictionary = btx["pal_offsets"]
				var pname := ""
				for pn: String in pals.keys():
					if pn.begins_with(tname) or tname.begins_with(pn.replace("_pl", "")):
						pname = pn; break
				if pname.is_empty() and not pals.is_empty(): pname = pals.keys()[0]
				var dec: Dictionary = _Formats.decode_ds_texture(spec, pals.get(pname, PackedInt32Array()), int(poffs.get(pname, 0)))
				var img: Image = dec["image"]
				if img != null: _save_png(img, res_path.replace("res://assets/", "user://rom_assets/"))
				return img
	return null


static func _decode_ntft_ntfp(ntft_raw: PackedByteArray, ntfp_raw: PackedByteArray) -> Image:
	var raw: PackedByteArray = _Formats.decompress_zpr(ntft_raw)
	if raw.is_empty():
		return null
	var pal := PackedByteArray()
	if not ntfp_raw.is_empty():
		var praw: PackedByteArray = _Formats.decompress_zpr(ntfp_raw)
		if praw.size() >= 4:
			var pcnt := int(praw.size() / 2)
			pal.resize(pcnt * 4)
			for i in range(pcnt):
				var c: int = praw.decode_u16(i * 2)
				pal[i * 4 + 0] = int(((c >> 0) & 31) * 255 / 31)
				pal[i * 4 + 1] = int(((c >> 5) & 31) * 255 / 31)
				pal[i * 4 + 2] = int(((c >> 10) & 31) * 255 / 31)
				pal[i * 4 + 3] = 0 if i == 0 else 255

	var w := 256
	if pal.size() <= 8:
		var h: int = clampi(int(int(raw.size() / 2) / w), 1, 256)
		var out := PackedByteArray(); out.resize(w * h * 4)
		var cnt: int = mini(w * h, int(raw.size() / 2))
		for i in range(cnt):
			var c: int = raw.decode_u16(i * 2)
			out[i * 4 + 0] = int(((c >> 0) & 31) * 255 / 31)
			out[i * 4 + 1] = int(((c >> 5) & 31) * 255 / 31)
			out[i * 4 + 2] = int(((c >> 10) & 31) * 255 / 31)
			out[i * 4 + 3] = 255
		return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)
	else:
		var h: int = clampi(int(raw.size() / w), 1, 256)
		var out := PackedByteArray(); out.resize(w * h * 4)
		var p_cnt := int(pal.size() / 4)
		var cnt: int = mini(w * h, raw.size())
		for i in range(cnt):
			var ci: int = raw[i]
			if ci < p_cnt:
				out[i * 4 + 0] = pal[ci * 4]; out[i * 4 + 1] = pal[ci * 4 + 1]
				out[i * 4 + 2] = pal[ci * 4 + 2]; out[i * 4 + 3] = pal[ci * 4 + 3]
		return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)


static func render_dscse_image(dscse_raw: PackedByteArray, ntft_raw: PackedByteArray, ntfp_raw: PackedByteArray, frame_idx: int) -> Image:
	if dscse_raw.is_empty() or ntft_raw.is_empty() or ntfp_raw.is_empty():
		return null
	var dec: PackedByteArray = _Formats.decompress_zpr(dscse_raw)
	var ntft: PackedByteArray = _Formats.decompress_zpr(ntft_raw)
	var ntfp: PackedByteArray = _Formats.decompress_zpr(ntfp_raw)
	if dec.size() < 8:
		return null
	var n_frames: int = dec.decode_u32(0)
	if frame_idx < 0 or frame_idx >= n_frames:
		return null
	var foff: int = dec.decode_u32(4 + frame_idx * 4)
	var fend: int = dec.decode_u32(4 + (frame_idx + 1) * 4) if frame_idx + 1 < n_frames else dec.size()
	if fend - foff < 400:
		return null
	var sec0_rel: int = dec.decode_u32(foff + 16)
	var sec0: int = foff + sec0_rel
	var n_parts: int = dec.decode_u32(sec0)
	var arr_off: int = dec.decode_u32(sec0 + 4)
	var dl_off: int = dec.decode_u32(sec0 + 8)
	if n_parts == 0 or n_parts > 32:
		return null

	var nodes: Array = []
	for i in range(n_parts):
		var noff: int = sec0 + arr_off + i * 44
		var child_b: int = dec.decode_s32(noff)
		var sib_b: int = dec.decode_s32(noff + 4)
		nodes.append({
			"child": (i + int(child_b / 44)) if child_b > 0 else -1,
			"sib": (i + int(sib_b / 44)) if sib_b > 0 else -1,
			"tx": dec.decode_s32(noff + 8), "ty": dec.decode_s32(noff + 12),
			"px": dec.decode_s32(noff + 28), "py": dec.decode_s32(noff + 32),
		})
	var world_pos: Dictionary = {}
	_walk_dscse_nodes(0, 0, 0, nodes, world_pos)

	var quads: Array = []
	for i in range(n_parts):
		var qoff: int = sec0 + dl_off + i * 108
		if qoff + 108 > fend: break
		if n_parts == 9 and (i == 6 or i == 8): continue
		var q := _decode_dscse_quad(dec.slice(qoff, qoff + 108))
		if q.is_empty(): continue
		if i == 0 and (int(q["u1"]) - int(q["u0"])) <= 16 and (int(q["v1"]) - int(q["v0"])) <= 16: continue
		if (int(q["x1"]) - int(q["x0"])) <= 8 and (int(q["y1"]) - int(q["y0"])) <= 8: continue
		var wp: Vector2i = world_pos.get(i, Vector2i.ZERO)
		var nd: Dictionary = nodes[i]
		quads.append([int(q["z"]), i, wp.x - int(nd["px"]), wp.y - int(nd["py"]), q])
	if quads.is_empty():
		return null
	quads.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])

	var W := 512; var H := 512; var OX := 128; var OY := 128
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for entry in quads:
		var wx: int = entry[2]; var wy: int = entry[3]; var q: Dictionary = entry[4]
		var x0: int = q["x0"]; var x1: int = q["x1"]; var y0: int = q["y0"]; var y1: int = q["y1"]
		var u0: int = q["u0"]; var u1: int = q["u1"]; var v0: int = q["v0"]; var v1: int = q["v1"]
		var qw := x1 - x0; var qh := y1 - y0
		if qw <= 0 or qh <= 0: continue
		for dy in range(qh):
			var sy := OY + wy + y0 + dy
			if sy < 0 or sy >= H: continue
			var v := v0 + int(dy * (v1 - v0) / maxi(1, qh))
			if bool(q["v_flip"]): v = v1 - 1 - (v - v0)
			for dx in range(qw):
				var sx := OX + wx + x0 + dx
				if sx < 0 or sx >= W: continue
				var u := u0 + int(dx * (u1 - u0) / maxi(1, qw))
				if bool(q["u_flip"]): u = u1 - 1 - (u - u0)
				var sc := _sample_nds_tex_rgba(ntft, ntfp, int(q["tex_param"]), int(q["pltt_base"]), u, v)
				if sc.a <= 0.0: continue
				if sc.a >= 0.999:
					img.set_pixel(sx, sy, sc)
				else:
					var dc := img.get_pixel(sx, sy)
					if dc.a <= 0.0: img.set_pixel(sx, sy, sc)
					else: img.set_pixel(sx, sy, dc.blend(sc))

	var bbox := img.get_used_rect()
	if bbox.size.x <= 0 or bbox.size.y <= 0:
		return null
	var rx0 := maxi(0, bbox.position.x - 4)
	var ry0 := maxi(0, bbox.position.y - 4)
	var rx1 := mini(W, bbox.end.x + 4)
	var ry1 := mini(H, bbox.end.y + 4)
	return img.get_region(Rect2i(rx0, ry0, rx1 - rx0, ry1 - ry0))


static func _walk_dscse_nodes(idx: int, px: int, py: int, nodes: Array, world_pos: Dictionary) -> void:
	if idx < 0 or idx >= nodes.size() or world_pos.has(idx): return
	var nd: Dictionary = nodes[idx]
	var wx: int = px + int(nd["tx"]); var wy: int = py + int(nd["ty"])
	world_pos[idx] = Vector2i(wx, wy)
	if int(nd["child"]) >= 0: _walk_dscse_nodes(int(nd["child"]), wx, wy, nodes, world_pos)
	if int(nd["sib"]) >= 0: _walk_dscse_nodes(int(nd["sib"]), px, py, nodes, world_pos)


static func _decode_dscse_quad(chunk: PackedByteArray) -> Dictionary:
	if chunk.size() < 108: return {}
	var tex_param: int = chunk.decode_u32(0)
	var pltt_base: int = chunk.decode_u32(4)
	var fmt: int = (tex_param >> 26) & 7
	if fmt == 0: return {}
	var param_cnt := {0x00: 0, 0x20: 1, 0x21: 1, 0x22: 1, 0x23: 2, 0x24: 1, 0x25: 1, 0x26: 1, 0x27: 1, 0x28: 1, 0x29: 1, 0x2A: 1, 0x2B: 1, 0x30: 1, 0x31: 1, 0x32: 1, 0x33: 1, 0x40: 1, 0x41: 0}
	var u_list: Array[float] = []; var v_list: Array[float] = []
	var x_list: Array[int] = []; var y_list: Array[int] = []; var cur_z := 0
	var pos := 12
	while pos + 4 <= chunk.size():
		var c0 := chunk[pos]; var c1 := chunk[pos + 1]; var c2 := chunk[pos + 2]; var c3 := chunk[pos + 3]
		pos += 4
		for op: int in [c0, c1, c2, c3]:
			var n_p: int = int(param_cnt.get(op, 0))
			if pos + n_p * 4 > chunk.size(): break
			var p_off := pos
			pos += n_p * 4
			if op == 0x22:
				u_list.append(float(chunk.decode_s16(p_off)) / 16.0)
				v_list.append(float(chunk.decode_s16(p_off + 2)) / 16.0)
			elif op == 0x23:
				x_list.append(chunk.decode_s16(p_off)); y_list.append(chunk.decode_s16(p_off + 2)); cur_z = chunk.decode_s16(p_off + 4)
			elif op == 0x25:
				x_list.append(chunk.decode_s16(p_off)); y_list.append(chunk.decode_s16(p_off + 2))
			elif op == 0x41:
				pos = chunk.size(); break
	if u_list.size() < 4 or x_list.size() < 4: return {}
	var u0 := 1e9; var u1 := -1e9; var v0 := 1e9; var v1 := -1e9
	for u in u_list: u0 = minf(u0, u); u1 = maxf(u1, u)
	for v in v_list: v0 = minf(v0, v); v1 = maxf(v1, v)
	var x0 := 999999; var x1 := -999999; var y0 := 999999; var y1 := -999999
	for x in x_list: x0 = mini(x0, x); x1 = maxi(x1, x)
	for y in y_list: y0 = mini(y0, y); y1 = maxi(y1, y)
	return {
		"tex_param": tex_param, "pltt_base": pltt_base, "z": cur_z,
		"u0": int(roundf(u0)), "u1": int(roundf(u1)), "v0": int(roundf(v0)), "v1": int(roundf(v1)),
		"x0": x0, "x1": x1, "y0": y0, "y1": y1,
		"u_flip": u_list[0] > u_list[2], "v_flip": v_list[0] > v_list[1],
	}


static func _sample_nds_tex_rgba(ntft: PackedByteArray, ntfp: PackedByteArray, tex_param: int, pltt_base: int, u: int, v: int) -> Color:
	var addr := (tex_param & 0xFFFF) << 3
	var w := 8 << ((tex_param >> 20) & 7); var h := 8 << ((tex_param >> 23) & 7)
	var fmt := (tex_param >> 26) & 7
	var c0t := ((tex_param >> 29) & 1) != 0
	if u < 0 or v < 0 or u >= w or v >= h: return Color(0, 0, 0, 0)
	var pal_off := pltt_base << (3 if fmt == 2 else 4)
	var px_idx := v * w + u
	var ci := 0; var a := 1.0
	if fmt == 1:
		if addr + px_idx >= ntft.size(): return Color(0, 0, 0, 0)
		var b := ntft[addr + px_idx]
		var a3 := (b >> 5) & 7
		if a3 == 0: return Color(0, 0, 0, 0)
		ci = b & 31; a = float(a3) / 7.0
	elif fmt == 4:
		if addr + px_idx >= ntft.size(): return Color(0, 0, 0, 0)
		ci = ntft[addr + px_idx]
		if ci == 0 and c0t: return Color(0, 0, 0, 0)
	elif fmt == 3:
		var off := addr + (px_idx >> 1)
		if off >= ntft.size(): return Color(0, 0, 0, 0)
		var b := ntft[off]
		ci = (b >> 4) if (px_idx & 1) != 0 else (b & 0xF)
		if ci == 0 and c0t: return Color(0, 0, 0, 0)
	elif fmt == 6:
		if addr + px_idx >= ntft.size(): return Color(0, 0, 0, 0)
		var b := ntft[addr + px_idx]
		var a5 := (b >> 3) & 31
		if a5 == 0: return Color(0, 0, 0, 0)
		ci = b & 7; a = float(a5) / 31.0
	elif fmt == 2:
		var off := addr + (px_idx >> 2)
		if off >= ntft.size(): return Color(0, 0, 0, 0)
		ci = (ntft[off] >> ((px_idx & 3) * 2)) & 3
		if ci == 0 and c0t: return Color(0, 0, 0, 0)
	elif fmt == 7:
		var off := addr + px_idx * 2
		if off + 2 > ntft.size(): return Color(0, 0, 0, 0)
		var v16 := ntft.decode_u16(off)
		if (v16 & 0x8000) == 0: return Color(0, 0, 0, 0)
		return Color(float(v16 & 31) / 31.0, float((v16 >> 5) & 31) / 31.0, float((v16 >> 10) & 31) / 31.0, 1.0)
	else:
		return Color(0, 0, 0, 0)
	var po := pal_off + ci * 2
	if po + 2 > ntfp.size(): return Color(0, 0, 0, 0)
	var val := ntfp.decode_u16(po)
	return Color(float(val & 31) / 31.0, float((val >> 5) & 31) / 31.0, float((val >> 10) & 31) / 31.0, a)
