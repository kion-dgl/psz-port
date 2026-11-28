class_name PSZSdatAudio
extends RefCounted
## Pure-GDScript Nintendo DS SDAT audio extractor and SSEQ+SBNK+SWAR synthesizer.
## Extracts system SSAR, weapon/player/technic/hit/voice SWAVs, and enemy SFX into
## user://rom_assets/audio/sfx/, and synthesizes / caches looped BGM WAVs on demand.

const _Formats := preload("res://scripts/rom_import/psz_rom_formats.gd")

const SFX_DIR := "user://rom_assets/audio/sfx"
const BGM_DIR := "user://rom_assets/audio/bgm"
const SYNTH_RATE := 16000

const IMA_INDEX_TABLE: Array[int] = [
	-1, -1, -1, -1, 2, 4, 6, 8,
	-1, -1, -1, -1, 2, 4, 6, 8,
]
const IMA_STEP_TABLE: Array[int] = [
	7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31,
	34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143,
	157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658,
	724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024,
	3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899,
	15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767,
]

static var _psg_tables: Array = []  # 8 x PackedFloat32Array (size 256, additive band-limited)


# =============================================================================
# 1. Public Entrypoints
# =============================================================================

static func extract_core_sfx(rom, progress_cb: Callable = Callable()) -> int:
	if rom == null or not rom.is_open():
		return 0
	var out_count := 0
	_report(progress_cb, 0.94, "Extracting System, Player & Weapon SFX...")

	# 1A. sound/sound_data_se.sdat
	var se_raw: PackedByteArray = rom.read_file("sound/sound_data_se.sdat")
	if not se_raw.is_empty():
		var se := SDATReader.new(se_raw)
		# System UI SSAR (SEQARC_SYSTEM index 0)
		var sys_map := {
			0: "se_system_decide",
			1: "se_system_cancel",
			2: "se_system_cursor",
			4: "se_system_window_open",
			5: "se_system_error",
			24: "se_system_message",
		}
		for idx: int in sys_map.keys():
			if _render_ssar_seq_to_wav(se, 0, idx, "%s/%s.wav" % [SFX_DIR, sys_map[idx]]):
				out_count += 1

		# Extract named SWARs -> wave_<name_lower>_%02d.wav
		var wnames := se.sym_names(3)
		for wi in range(wnames.size()):
			var wname: String = wnames[wi]
			if wname.is_empty():
				continue
			var extract_it := (
				wname in ["WAVE_SYSTEM", "WAVE_PLAYER", "WAVE_TECHNIC", "WAVE_HIT", "WAVE_OBJECT", "WAVE_COUNTER", "WAVE_CITY_OBJECT"]
				or wname.begins_with("WAVE_MAP_")
				or wname.begins_with("WAVE_VOICE_M")
				or wname.begins_with("WAVE_VOICE_F")
				or wname in ["WAVE_VOICE_SARISA", "WAVE_VOICE_KAY"]
			)
			if not extract_it:
				continue
			out_count += _dump_swar_wavs(se, wi, wname.to_lower())

	# 1B. sound/sound_data_se_arm.sdat -> wave_arm01..arm11
	var arm_raw: PackedByteArray = rom.read_file("sound/sound_data_se_arm.sdat")
	if not arm_raw.is_empty():
		var arm := SDATReader.new(arm_raw)
		var anames := arm.sym_names(3)
		for wi in range(mini(22, anames.size())):
			var wname: String = anames[wi]
			if wname.begins_with("WAVE_ARM"):
				out_count += _dump_swar_wavs(arm, wi, wname.to_lower())

	_report(progress_cb, 0.97, "Extracting Enemy & Boss SFX...")
	# 1C. sound/sound_data_se_enemy.sdat -> enemy_<fam>_{attack,hurt,death}.wav + Octopus SSAR cues
	var en_raw: PackedByteArray = rom.read_file("sound/sound_data_se_enemy.sdat")
	if not en_raw.is_empty():
		var en := SDATReader.new(en_raw)
		var enames := en.sym_names(3)
		for wi in range(enames.size()):
			var wname: String = enames[wi]
			if not wname.begins_with("WAVE_"):
				continue
			var fam := wname.substr(5).to_lower()
			var swavs: Array = en.load_swar_raw(wi)
			if swavs.is_empty():
				continue
			var idx_attack := 0
			var idx_hurt := 1 if swavs.size() >= 2 else 0
			var idx_death := swavs.size() - 1
			for pair in [["attack", idx_attack], ["hurt", idx_hurt], ["death", idx_death]]:
				var sw: Dictionary = swavs[int(pair[1])]
				var wav_p := "%s/enemy_%s_%s.wav" % [SFX_DIR, fam, str(pair[0])]
				if _write_mono_wav(wav_p, sw["samples"], int(sw["rate"])):
					out_count += 1
			# Also extract raw indexed waves needed by wave_bat_*, etc.
			if swavs.size() <= 8:
				for si in range(swavs.size()):
					var sw: Dictionary = swavs[si]
					var raw_p := "%s/wave_%s_%02d.wav" % [SFX_DIR, fam, si]
					if _write_mono_wav(raw_p, sw["samples"], int(sw["rate"])):
						out_count += 1

		# Octo Diablo SSAR cues
		var octo_subs := en.sym_seqarc_subnames(26)
		var wanted := {
			"SE_BOSS_OCTOPUS_APPEAR": "enemy_boss_octopus_appear",
			"SE_BOSS_OCTOPUS_SPIN": "enemy_boss_octopus_spin",
			"SE_BOSS_OCTOPUS_BIGCANON": "enemy_boss_octopus_bigcanon",
			"SE_BOSS_OCTOPUS_FROG": "enemy_boss_octopus_frog",
			"SE_BOSS_OCTOPUS_CLOWS": "enemy_boss_octopus_clows",
			"SE_BOSS_OCTOPUS_DRAIN": "enemy_boss_octopus_drain",
			"SE_BOSS_OCTOPUS_EAT": "enemy_boss_octopus_eat",
			"SE_BOSS_OCTOPUS_VOMIT": "enemy_boss_octopus_vomit",
		}
		for si in range(octo_subs.size()):
			var sname: String = octo_subs[si]
			if wanted.has(sname):
				if _render_ssar_seq_to_wav(en, 26, si, "%s/%s.wav" % [SFX_DIR, wanted[sname]]):
					out_count += 1

	_report(progress_cb, 1.0, "ROM Audio Ready.")
	return out_count


static func get_bgm_cache_path(track_stem: String) -> String:
	return "%s/%s.wav" % [BGM_DIR, track_stem]


static func should_loop_bgm(track_stem: String) -> bool:
	return not track_stem.begins_with("strm_") and track_stem != "seq_bgm_stageclear"


static func synthesize_bgm_wav(rom, track_stem: String) -> AudioStreamWAV:
	var cache_path := get_bgm_cache_path(track_stem)
	var looping := should_loop_bgm(track_stem)
	if FileAccess.file_exists(cache_path):
		var cached := load_wav_file(cache_path, looping)
		if cached != null:
			return cached
	if rom == null or not rom.is_open():
		return null

	# 1. STRM tracks (strm_opening, strm_ending)
	if track_stem.begins_with("strm_"):
		var bgm_raw: PackedByteArray = rom.read_file("sound/sound_data_bgm.sdat")
		if bgm_raw.is_empty():
			return null
		var sr := SDATReader.new(bgm_raw)
		var strm_names := sr.sym_names(7)
		var target_u := track_stem.to_upper()
		for i in range(strm_names.size()):
			if strm_names[i] == target_u:
				var st_bytes := sr.load_strm_bytes(i)
				if _decode_strm_to_wav(st_bytes, cache_path):
					return load_wav_file(cache_path, false)
		return null

	# 2. Modular stage BGM tracks: seq_bgm_stage01_normal / battle / rare
	if track_stem.begins_with("seq_bgm_stage"):
		var suffix := track_stem.trim_prefix("seq_bgm_stage")
		var parts := suffix.split("_")
		if parts.size() >= 2:
			var st := int(parts[0])
			var mode := parts[1]
			if st >= 1 and st <= 9:
				var sp_raw: PackedByteArray = rom.read_file("sound/sound_data_bgm_stage%02d.sdat" % st)
				if sp_raw.is_empty():
					return null
				var sr_st := SDATReader.new(sp_raw)
				var rel_raw: PackedByteArray = rom.read_file("sound/stage%02d.rel" % st)
				var ranges := _load_stage_rel_ranges(rel_raw)
				var norm_bpm := _infer_stage_norm_bpm(sr_st, ranges["normal"])
				var seq_idxs: Array[int] = ranges.get(mode, [])
				if seq_idxs.is_empty():
					var tok := mode.to_upper()
					var snames := sr_st.sym_names(0)
					for i in range(snames.size()):
						var nm: String = snames[i]
						if tok in nm and not ("IN" in nm) and not ("OUT" in nm):
							seq_idxs.append(i)
				if not seq_idxs.is_empty() and _render_stage_stitched(sr_st, st, mode, seq_idxs, norm_bpm, cache_path):
					return load_wav_file(cache_path, true)
		return null

	# 3. Standard SSEQ in sound/sound_data_bgm.sdat
	var main_raw: PackedByteArray = rom.read_file("sound/sound_data_bgm.sdat")
	if main_raw.is_empty():
		return null
	var sr_m := SDATReader.new(main_raw)
	var seq_names := sr_m.sym_names(0)
	var target_s := track_stem.to_upper()
	for i in range(seq_names.size()):
		if seq_names[i] == target_s:
			if _render_seq_to_wav(sr_m, i, cache_path, looping):
				return load_wav_file(cache_path, looping)
	return null


static func load_wav_file(path: String, looping: bool = false) -> AudioStreamWAV:
	if not FileAccess.file_exists(path):
		return null
	var wav := AudioStreamWAV.load_from_file(path)
	if wav == null:
		return null
	if looping:
		var bytes_per_frame := 2 * (2 if wav.stereo else 1)
		var total_frames := int(wav.data.size() / maxi(1, bytes_per_frame))
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = total_frames
	else:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav


static func _report(cb: Callable, pct: float, msg: String) -> void:
	if cb.is_valid():
		cb.call(pct, msg)


# =============================================================================
# 2. Inner SDAT Reader
# =============================================================================

class SDATReader extends RefCounted:
	var data: PackedByteArray
	var symb_off: int = 0
	var info_off: int = 0
	var fat_off: int = 0
	var _swar_cache: Dictionary = {}

	func _init(raw: PackedByteArray) -> void:
		data = raw
		if raw.size() >= 0x30:
			symb_off = raw.decode_u32(0x10)
			info_off = raw.decode_u32(0x18)
			fat_off = raw.decode_u32(0x20)

	func sym_names(tbl_idx: int) -> Array[String]:
		var out: Array[String] = []
		if symb_off == 0 or symb_off + 8 + tbl_idx * 4 + 4 > data.size():
			return out
		var ro: int = data.decode_u32(symb_off + 8 + tbl_idx * 4)
		if ro == 0:
			return out
		var abs_r := symb_off + ro
		if abs_r + 4 > data.size():
			return out
		var cnt: int = data.decode_u32(abs_r)
		var stride := 8 if tbl_idx == 1 else 4
		for i in range(cnt):
			var off_pos := abs_r + 4 + i * stride
			if off_pos + 4 > data.size():
				break
			var so: int = data.decode_u32(off_pos)
			if so != 0 and symb_off + so < data.size():
				out.append(_Formats._ascii_cstr(data.slice(symb_off + so, mini(data.size(), symb_off + so + 64))))
			else:
				out.append("")
		return out

	func sym_seqarc_subnames(ssar_idx: int) -> Array[String]:
		var out: Array[String] = []
		if symb_off == 0:
			return out
		var ro: int = data.decode_u32(symb_off + 8 + 1 * 4)
		if ro == 0:
			return out
		var abs_r := symb_off + ro
		var cnt: int = data.decode_u32(abs_r)
		if ssar_idx < 0 or ssar_idx >= cnt:
			return out
		var sub_o: int = data.decode_u32(abs_r + 4 + ssar_idx * 8 + 4)
		if sub_o == 0 or symb_off + sub_o + 4 > data.size():
			return out
		var sc: int = data.decode_u32(symb_off + sub_o)
		for i in range(sc):
			var so: int = data.decode_u32(symb_off + sub_o + 4 + i * 4)
			if so != 0 and symb_off + so < data.size():
				out.append(_Formats._ascii_cstr(data.slice(symb_off + so, mini(data.size(), symb_off + so + 64))))
			else:
				out.append("")
		return out

	func fat_bytes(fid: int) -> PackedByteArray:
		var p := fat_off + 12 + fid * 16
		if p + 8 > data.size():
			return PackedByteArray()
		var off: int = data.decode_u32(p)
		var sz: int = data.decode_u32(p + 4)
		if off + sz > data.size():
			return PackedByteArray()
		return data.slice(off, off + sz)

	func seq_info(idx: int) -> Dictionary:
		var ro: int = data.decode_u32(info_off + 8 + 0 * 4)
		var rec_p := info_off + ro
		var cnt: int = data.decode_u32(rec_p)
		if idx < 0 or idx >= cnt:
			return {}
		var eo: int = data.decode_u32(rec_p + 4 + idx * 4)
		if eo == 0:
			return {}
		var ab := info_off + eo
		if ab + 12 > data.size():
			return {}
		var fid: int = data.decode_u16(ab)
		var bank_idx: int = data.decode_u16(ab + 4)
		var seq_vol: int = data[ab + 6]
		var raw := fat_bytes(fid)
		if raw.size() < 28:
			return {}
		var data_off: int = raw.decode_u32(24)
		return {
			"fid": fid,
			"bank_idx": bank_idx,
			"seq_vol": seq_vol,
			"sseq": raw.slice(data_off),
		}

	func ssar_bytes(ssar_idx: int) -> PackedByteArray:
		var ro: int = data.decode_u32(info_off + 8 + 1 * 4)
		var cnt: int = data.decode_u32(info_off + ro)
		if ssar_idx < 0 or ssar_idx >= cnt:
			return PackedByteArray()
		var eo: int = data.decode_u32(info_off + ro + 4 + ssar_idx * 4)
		if eo == 0:
			return PackedByteArray()
		var fid: int = data.decode_u16(info_off + eo)
		return fat_bytes(fid)

	func load_strm_bytes(strm_idx: int) -> PackedByteArray:
		var ro: int = data.decode_u32(info_off + 8 + 7 * 4)
		var cnt: int = data.decode_u32(info_off + ro)
		if strm_idx < 0 or strm_idx >= cnt:
			return PackedByteArray()
		var eo: int = data.decode_u32(info_off + ro + 4 + strm_idx * 4)
		if eo == 0:
			return PackedByteArray()
		var fid: int = data.decode_u16(info_off + eo)
		return fat_bytes(fid)

	func load_swar_raw(wid: int) -> Array:
		if _swar_cache.has(wid):
			return _swar_cache[wid]
		var ro: int = data.decode_u32(info_off + 8 + 3 * 4)
		var cnt: int = data.decode_u32(info_off + ro)
		if wid < 0 or wid >= cnt:
			return []
		var eo: int = data.decode_u32(info_off + ro + 4 + wid * 4)
		if eo == 0:
			return []
		var fid: int = data.decode_u16(info_off + eo)
		var raw := fat_bytes(fid)
		if raw.size() < 64:
			return []
		var n_swav: int = raw.decode_u32(56)
		var offs: Array[int] = []
		for i in range(n_swav):
			offs.append(raw.decode_u32(60 + i * 4))
		offs.append(raw.size())
		var waves: Array = []
		for i in range(n_swav):
			var sw := _decode_swav_inner(raw.slice(offs[i], offs[i + 1]))
			waves.append(sw)
		_swar_cache[wid] = waves
		return waves

	static func _decode_swav_inner(raw: PackedByteArray) -> Dictionary:
		if raw.size() < 16:
			return {"samples": PackedFloat32Array(), "rate": 16000, "loop": false, "loop_start": 0, "loop_len": 0}
		var wtype := raw[0]
		var loop_flag := raw[1] != 0
		var rate := maxi(4000, raw.decode_u16(2))
		var loop_start_w := raw.decode_u16(6)
		var loop_len_w := raw.decode_u32(8)
		var payload_off := 12
		var samples := PackedFloat32Array()
		var ls := 0
		var ll := 0
		if wtype == 0:
			var n := raw.size() - payload_off
			samples.resize(n)
			for i in range(n):
				var b := raw[payload_off + i]
				samples[i] = float(b - 256 if b >= 128 else b) / 128.0
			ls = loop_start_w * 4
			ll = loop_len_w * 4
		elif wtype == 1:
			var n := int((raw.size() - payload_off) / 2)
			samples.resize(n)
			for i in range(n):
				samples[i] = float(raw.decode_s16(payload_off + i * 2)) / 32768.0
			ls = loop_start_w * 2
			ll = loop_len_w * 2
		else:
			var pay_len := raw.size() - payload_off
			if pay_len >= 4:
				var n_samp := maxi(1, (pay_len - 4) * 2)
				samples = _decode_ima_inner(raw, payload_off, pay_len, n_samp)
				ls = maxi(0, (loop_start_w * 4 - 4) * 2) if loop_start_w > 0 else 0
				ll = loop_len_w * 8
		if ls >= samples.size():
			ls = 0
		ll = mini(ll, maxi(0, samples.size() - ls))
		return {"samples": samples, "rate": rate, "loop": loop_flag, "loop_start": ls, "loop_len": ll}

	static func _decode_ima_inner(buf: PackedByteArray, off: int, byte_len: int, n_samp: int) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		out.resize(n_samp)
		if byte_len < 4 or off + 4 > buf.size():
			return out
		var idx_tbl := [-1, -1, -1, -1, 2, 4, 6, 8, -1, -1, -1, -1, 2, 4, 6, 8]
		var stp_tbl := [
			7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31,
			34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143,
			157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658,
			724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024,
			3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899,
			15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767,
		]
		var pred: int = buf.decode_s16(off)
		var step_idx: int = clampi(buf[off + 2] & 0x7F, 0, 88)
		var step: int = int(stp_tbl[step_idx])
		var si := 0
		var end_off := mini(buf.size(), off + byte_len)
		for pos in range(off + 4, end_off):
			var b: int = buf[pos]
			for shift: int in [0, 4]:
				if si >= n_samp:
					return out
				var nib: int = (b >> shift) & 0xF
				var diff: int = step >> 3
				if (nib & 1) != 0: diff += step >> 2
				if (nib & 2) != 0: diff += step >> 1
				if (nib & 4) != 0: diff += step
				if (nib & 8) != 0: pred -= diff
				else: pred += diff
				pred = clampi(pred, -32768, 32767)
				step_idx = clampi(step_idx + int(idx_tbl[nib]), 0, 88)
				step = int(stp_tbl[step_idx])
				out[si] = float(pred) / 32768.0
				si += 1
		return out

	func load_bank(bank_idx: int) -> Dictionary:
		var ro: int = data.decode_u32(info_off + 8 + 2 * 4)
		var cnt: int = data.decode_u32(info_off + ro)
		if bank_idx < 0 or bank_idx >= cnt:
			return {"insts": [], "wars": {}}
		var eo: int = data.decode_u32(info_off + ro + 4 + bank_idx * 4)
		if eo == 0:
			return {"insts": [], "wars": {}}
		var ab := info_off + eo
		var fid: int = data.decode_u16(ab)
		var wars: Dictionary = {}
		for slot in range(4):
			var wid: int = data.decode_u16(ab + 4 + slot * 2)
			if wid != 0xFFFF:
				wars[slot] = load_swar_raw(wid)
		var raw := fat_bytes(fid)
		if raw.size() < 60:
			return {"insts": [], "wars": wars}
		var n_inst: int = raw.decode_u32(56)
		var insts: Array = []
		for i in range(n_inst):
			var rec: int = raw.decode_u32(60 + i * 4)
			var ftype := rec & 0xFF
			var foff := (rec >> 8) & 0xFFFF
			var entry := {"type": ftype, "regions": [], "adsr": []}
			if ftype in [1, 2, 3, 4, 5] and foff + 10 <= raw.size():
				var swav_id := raw.decode_u16(foff)
				var war_slot := raw.decode_u16(foff + 2)
				var base_note := raw[foff + 4]
				var atk := raw[foff + 5]
				var dec := raw[foff + 6]
				var sus := raw[foff + 7]
				var rel := raw[foff + 8]
				var rpan := raw[foff + 9]
				var rtype := 2 if ftype == 2 else (1 if ftype in [1, 3, 4, 5] else 0)
				(entry["regions"] as Array).append([0, 127, rtype, swav_id, war_slot, base_note, rpan])
				(entry["adsr"] as Array).append([atk, dec, sus, rel])
			elif ftype == 16 and foff + 2 <= raw.size():  # Drum Set
				var lo_n := raw[foff]
				var hi_n := raw[foff + 1]
				var n_r := hi_n - lo_n + 1
				for k in range(n_r):
					var p := foff + 2 + k * 12
					if p + 12 > raw.size():
						break
					var rtype := raw[p]
					var swav_id := raw.decode_u16(p + 2)
					var war_slot := raw.decode_u16(p + 4)
					var base_n := raw[p + 6]
					(entry["regions"] as Array).append([lo_n + k, lo_n + k, rtype, swav_id, war_slot, base_n, raw[p + 11]])
					(entry["adsr"] as Array).append([raw[p + 7], raw[p + 8], raw[p + 9], raw[p + 10]])
			elif ftype == 17 and foff + 8 <= raw.size():  # Key Split
				var thr := PackedByteArray()
				for k in range(8):
					var tv := raw[foff + k]
					if tv != 0:
						thr.append(tv)
				var prev := 0
				for k in range(thr.size()):
					var p := foff + 8 + k * 12
					if p + 12 > raw.size():
						break
					var hi := thr[k]
					var rtype := raw[p]
					var swav_id := raw.decode_u16(p + 2)
					var war_slot := raw.decode_u16(p + 4)
					var base_n := raw[p + 6]
					(entry["regions"] as Array).append([prev, hi, rtype, swav_id, war_slot, base_n, raw[p + 11]])
					(entry["adsr"] as Array).append([raw[p + 7], raw[p + 8], raw[p + 9], raw[p + 10]])
					prev = hi + 1
			insts.append(entry)
		return {"insts": insts, "wars": wars}


# =============================================================================
# 3. SWAV & STRM Decoders
# =============================================================================

static func _decode_swav(raw: PackedByteArray) -> Dictionary:
	if raw.size() < 16:
		return {"samples": PackedFloat32Array(), "rate": 16000, "loop": false, "loop_start": 0, "loop_len": 0}
	var wtype := raw[0]
	var loop_flag := raw[1] != 0
	var rate := maxi(4000, raw.decode_u16(2))
	var loop_start_w := raw.decode_u16(6)
	var loop_len_w := raw.decode_u32(8)
	var payload_off := 12
	var samples := PackedFloat32Array()
	var ls := 0
	var ll := 0

	if wtype == 0:  # PCM8
		var n := raw.size() - payload_off
		samples.resize(n)
		for i in range(n):
			var b := raw[payload_off + i]
			samples[i] = float(b - 256 if b >= 128 else b) / 128.0
		ls = loop_start_w * 4
		ll = loop_len_w * 4
	elif wtype == 1:  # PCM16
		var n := int((raw.size() - payload_off) / 2)
		samples.resize(n)
		for i in range(n):
			samples[i] = float(raw.decode_s16(payload_off + i * 2)) / 32768.0
		ls = loop_start_w * 2
		ll = loop_len_w * 2
	else:  # IMA-ADPCM
		var pay_len := raw.size() - payload_off
		if pay_len >= 4:
			var n_samp := maxi(1, (pay_len - 4) * 2)
			samples = _decode_ima_adpcm_float(raw, payload_off, pay_len, n_samp)
			ls = maxi(0, (loop_start_w * 4 - 4) * 2) if loop_start_w > 0 else 0
			ll = loop_len_w * 8

	if ls >= samples.size():
		ls = 0
	ll = mini(ll, maxi(0, samples.size() - ls))
	return {"samples": samples, "rate": rate, "loop": loop_flag, "loop_start": ls, "loop_len": ll}


static func _decode_ima_adpcm_float(buf: PackedByteArray, off: int, byte_len: int, n_samp: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n_samp)
	if byte_len < 4 or off + 4 > buf.size():
		return out
	var pred: int = buf.decode_s16(off)
	var step_idx: int = clampi(buf[off + 2] & 0x7F, 0, 88)
	var step: int = IMA_STEP_TABLE[step_idx]
	var si := 0
	var end_off := mini(buf.size(), off + byte_len)
	for pos in range(off + 4, end_off):
		var b: int = buf[pos]
		for shift: int in [0, 4]:
			if si >= n_samp:
				return out
			var nib: int = (b >> shift) & 0xF
			var diff: int = step >> 3
			if (nib & 1) != 0: diff += step >> 2
			if (nib & 2) != 0: diff += step >> 1
			if (nib & 4) != 0: diff += step
			if (nib & 8) != 0:
				pred -= diff
			else:
				pred += diff
			pred = clampi(pred, -32768, 32767)
			step_idx = clampi(step_idx + IMA_INDEX_TABLE[nib], 0, 88)
			step = IMA_STEP_TABLE[step_idx]
			out[si] = float(pred) / 32768.0
			si += 1
	return out


static func _decode_ima_adpcm_s16(buf: PackedByteArray, off: int, byte_len: int, n_samp: int, dst_s16: PackedByteArray, dst_byte_off: int, dst_stride: int) -> void:
	if byte_len < 4 or off + 4 > buf.size():
		return
	var pred: int = buf.decode_s16(off)
	var step_idx: int = clampi(buf[off + 2] & 0x7F, 0, 88)
	var step: int = IMA_STEP_TABLE[step_idx]
	var si := 0
	var end_off := mini(buf.size(), off + byte_len)
	var dp := dst_byte_off
	for pos in range(off + 4, end_off):
		var b: int = buf[pos]
		for shift: int in [0, 4]:
			if si >= n_samp:
				return
			var nib: int = (b >> shift) & 0xF
			var diff: int = step >> 3
			if (nib & 1) != 0: diff += step >> 2
			if (nib & 2) != 0: diff += step >> 1
			if (nib & 4) != 0: diff += step
			if (nib & 8) != 0:
				pred -= diff
			else:
				pred += diff
			pred = clampi(pred, -32768, 32767)
			step_idx = clampi(step_idx + IMA_INDEX_TABLE[nib], 0, 88)
			step = IMA_STEP_TABLE[step_idx]
			dst_s16.encode_s16(dp, pred)
			dp += dst_stride
			si += 1


static func _decode_strm_to_wav(raw: PackedByteArray, out_wav: String) -> bool:
	if raw.size() < 68 or not _Formats._magic_eq(raw, 0, "STRM"):
		return false
	var wt := raw[24]
	var nch := clampi(raw[26], 1, 2)
	var rate := maxi(8000, raw.decode_u16(28))
	var nsmp: int = raw.decode_u32(36)
	var doff: int = raw.decode_u32(40)
	var nblk: int = raw.decode_u32(44)
	var blen: int = raw.decode_u32(48)
	var bsmp: int = raw.decode_u32(52)
	var lblen: int = raw.decode_u32(56)
	var lbsmp: int = raw.decode_u32(60)
	if nsmp <= 0 or nblk <= 0 or doff >= raw.size():
		return false

	var ds := 2 if rate >= 24000 else 1
	var out_rate := int(rate / ds)
	var out_nsmp := int((nsmp + ds - 1) / ds)
	var pcm := PackedByteArray()
	pcm.resize(out_nsmp * nch * 2)
	var samp_cursor := 0
	var pos := doff
	var stride := nch * 2
	var scratch_blk := PackedByteArray()
	scratch_blk.resize((bsmp + 4) * 2)

	for bi in range(nblk):
		var is_last := (bi == nblk - 1)
		var b_bytes := lblen if is_last else blen
		var b_samps := mini(lbsmp if is_last else bsmp, nsmp - samp_cursor)
		if b_samps <= 0:
			break
		for ch in range(nch):
			if pos + b_bytes > raw.size():
				break
			if ds == 1:
				var dst_off := samp_cursor * stride + ch * 2
				if wt == 2:
					_decode_ima_adpcm_s16(raw, pos, b_bytes, b_samps, pcm, dst_off, stride)
				elif wt == 1:
					var dp := dst_off
					for k in range(b_samps):
						pcm.encode_s16(dp, raw.decode_s16(pos + k * 2))
						dp += stride
				else:
					var dp := dst_off
					for k in range(b_samps):
						var sb := raw[pos + k]
						pcm.encode_s16(dp, (sb - 256 if sb >= 128 else sb) << 8)
						dp += stride
			else:
				if wt == 2:
					_decode_ima_adpcm_s16(raw, pos, b_bytes, b_samps, scratch_blk, 0, 2)
				elif wt == 1:
					for k in range(b_samps):
						scratch_blk.encode_s16(k * 2, raw.decode_s16(pos + k * 2))
				else:
					for k in range(b_samps):
						var sb := raw[pos + k]
						scratch_blk.encode_s16(k * 2, (sb - 256 if sb >= 128 else sb) << 8)
				var start_k := samp_cursor & 1
				var dst_idx := int((samp_cursor + start_k) / 2)
				var dp := dst_idx * stride + ch * 2
				var k := start_k
				while k < b_samps and dp + 2 <= pcm.size():
					pcm.encode_s16(dp, scratch_blk.decode_s16(k * 2))
					dp += stride
					k += 2
			pos += b_bytes
		samp_cursor += b_samps

	return _write_pcm16_wav_bytes(out_wav, pcm, nch, out_rate)


# =============================================================================
# 4. WAV Writers & SWAR Helpers
# =============================================================================

static func _dump_swar_wavs(sr: SDATReader, wid: int, prefix: String) -> int:
	var waves := sr.load_swar_raw(wid)
	var cnt := 0
	for si in range(waves.size()):
		var sw: Dictionary = waves[si]
		var wav_p := "%s/%s_%02d.wav" % [SFX_DIR, prefix, si]
		if _write_mono_wav(wav_p, sw["samples"], int(sw["rate"])):
			cnt += 1
	return cnt


static func _write_mono_wav(path: String, samples: PackedFloat32Array, rate: int) -> bool:
	if samples.is_empty():
		return false
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in range(samples.size()):
		pcm.encode_s16(i * 2, clampi(int(roundf(samples[i] * 32767.0)), -32768, 32767))
	return _write_pcm16_wav_bytes(path, pcm, 1, rate)


static func _write_pcm16_wav_bytes(path: String, pcm: PackedByteArray, channels: int, rate: int) -> bool:
	if pcm.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var fa := FileAccess.open(path, FileAccess.WRITE)
	if fa == null:
		return false
	var data_sz := pcm.size()
	var hdr := PackedByteArray()
	hdr.resize(44)
	hdr[0]=0x52; hdr[1]=0x49; hdr[2]=0x46; hdr[3]=0x46  # "RIFF"
	hdr.encode_u32(4, 36 + data_sz)
	hdr[8]=0x57; hdr[9]=0x41; hdr[10]=0x56; hdr[11]=0x45 # "WAVE"
	hdr[12]=0x66; hdr[13]=0x6D; hdr[14]=0x74; hdr[15]=0x20 # "fmt "
	hdr.encode_u32(16, 16)
	hdr.encode_u16(20, 1)  # PCM
	hdr.encode_u16(22, channels)
	hdr.encode_u32(24, rate)
	hdr.encode_u32(28, rate * channels * 2)
	hdr.encode_u16(32, channels * 2)
	hdr.encode_u16(34, 16)
	hdr[36]=0x64; hdr[37]=0x61; hdr[38]=0x74; hdr[39]=0x61 # "data"
	hdr.encode_u32(40, data_sz)
	fa.store_buffer(hdr)
	fa.store_buffer(pcm)
	fa.close()
	return true


# =============================================================================
# 5. SSAR Renderer (System UI + Boss Octopus Cues)
# =============================================================================

static func _read_vlq(buf: PackedByteArray, pos: int) -> Array:
	var val := 0
	var n := buf.size()
	for _k in range(4):
		if pos >= n:
			break
		var b := buf[pos]
		pos += 1
		val = (val << 7) | (b & 0x7F)
		if (b & 0x80) == 0:
			break
	return [val, pos]


static func _render_ssar_seq_to_wav(sr: SDATReader, ssar_idx: int, seq_idx: int, out_wav: String) -> bool:
	var raw := sr.ssar_bytes(ssar_idx)
	if raw.size() < 32:
		return false
	var data_off: int = raw.decode_u32(24)
	var n_seq: int = raw.decode_u32(28)
	if seq_idx < 0 or seq_idx >= n_seq:
		return false
	var rec_off := 32 + seq_idx * 12
	var seq_off: int = raw.decode_u32(rec_off)
	var bank_id: int = raw.decode_u16(rec_off + 4)
	var nxt_off: int = raw.decode_u32(32 + (seq_idx + 1) * 12) if (seq_idx + 1 < n_seq) else (raw.size() - data_off)
	var sseq := raw.slice(data_off + seq_off, data_off + nxt_off)
	if sseq.is_empty():
		return false

	var bank := sr.load_bank(bank_id)
	var insts: Array = bank["insts"]
	var wars: Dictionary = bank["wars"]

	var pos := 0; var tick := 0; var tempo := 120.0
	var prog := 0; var vol := 127; var bend_range := 2
	var notes: Array = []; var bends: Array = []
	var steps := 0
	while pos < sseq.size() and steps < 500:
		steps += 1
		var cmd := sseq[pos]; pos += 1
		if cmd == 0xFF:
			break
		elif cmd < 0x80:
			if pos >= sseq.size(): break
			var vel := sseq[pos]; pos += 1
			var vr := _read_vlq(sseq, pos); var dur: int = vr[0]; pos = int(vr[1])
			var t0 := float(tick) / 48.0 * (60.0 / tempo)
			var d0 := maxf(0.015, float(dur) / 48.0 * (60.0 / tempo))
			notes.append([t0, d0, cmd, vel, prog, vol, bend_range])
		elif cmd == 0x80:
			var vr := _read_vlq(sseq, pos); tick += int(vr[0]); pos = int(vr[1])
		elif cmd == 0x81:
			var vr := _read_vlq(sseq, pos); prog = int(vr[0]); pos = int(vr[1])
		elif cmd == 0xC1:
			if pos < sseq.size(): vol = sseq[pos]
			pos += 1
		elif cmd == 0xC4:
			if pos < sseq.size():
				bends.append([float(tick) / 48.0 * (60.0 / tempo), sseq.decode_s8(pos)])
			pos += 1
		elif cmd == 0xC5:
			if pos < sseq.size(): bend_range = maxi(1, sseq[pos])
			pos += 1
		elif cmd == 0xE1:
			if pos + 2 <= sseq.size():
				var tv := sseq.decode_u16(pos)
				if tv >= 40 and tv <= 300: tempo = float(tv)
			pos += 2
		elif cmd >= 0xC0 and cmd <= 0xDF:
			pos += 1
		elif cmd >= 0xE0 and cmd <= 0xE3:
			pos += 2
		elif cmd == 0x94 or cmd == 0x95:
			pos += 3
		elif cmd >= 0xB0 and cmd <= 0xBD:
			pos += 3
		elif cmd == 0xFE:
			pos += 2

	if notes.is_empty():
		return false
	var ss_rate := 32000
	var max_end := 0.0
	for n in notes: max_end = maxf(max_end, float(n[0]) + float(n[1]) + 0.15)
	var total_n := maxi(1024, int(ceilf(max_end * float(ss_rate))))
	var mix := PackedFloat32Array(); mix.resize(total_n)

	for n in notes:
		var t0: float = n[0]; var d0: float = n[1]; var note: int = n[2]; var vel: int = n[3]
		var pr: int = n[4]; var nvol: int = n[5]; var br: int = n[6]
		if pr < 0 or pr >= insts.size(): continue
		var regs: Array = insts[pr]["regions"]
		if regs.is_empty(): continue
		var reg: Array = regs[0]
		var adsr: Array = insts[pr]["adsr"][0]
		var wlist: Array = wars.get(int(reg[4]), [])
		var sw_id := int(reg[3])
		if sw_id >= wlist.size(): continue
		var sw: Dictionary = wlist[sw_id]
		var wsamp: PackedFloat32Array = sw["samples"]
		if wsamp.size() < 4: continue

		var start_i := int(roundf(t0 * float(ss_rate)))
		var n_out := mini(total_n - start_i, maxi(32, int(roundf((d0 + 0.06) * float(ss_rate)))))
		if n_out <= 4: continue
		var base_ratio := (float(sw["rate"]) / float(ss_rate)) * pow(2.0, float(note - int(reg[5])) / 12.0)
		var g := (float(vel) / 127.0) * (float(nvol) / 127.0)
		var rel_n := mini(n_out, maxi(16, int(0.05 * float(ss_rate))))
		var hold_n := n_out - rel_n
		var sus_f := float(adsr[2]) / 127.0
		var wpos := 0.0
		var b_start := 0.0
		if not bends.is_empty(): b_start = float(bends[0][1])
		var bi := 0
		for i in range(n_out):
			var tm := t0 + float(i) / float(ss_rate)
			while bi + 1 < bends.size() and float(bends[bi + 1][0]) <= tm:
				bi += 1
				b_start = float(bends[bi][1])
			var ratio := base_ratio * pow(2.0, ((b_start / 128.0) * float(br)) / 12.0)
			if bool(sw["loop"]) and int(sw["loop_len"]) > 4 and wpos >= float(int(sw["loop_start"]) + int(sw["loop_len"])):
				wpos = float(sw["loop_start"]) + fposmod(wpos - float(sw["loop_start"]), float(sw["loop_len"]))
			var i0 := int(wpos)
			if i0 >= wsamp.size() - 1: break
			var frac := wpos - float(i0)
			var val := wsamp[i0] * (1.0 - frac) + wsamp[i0 + 1] * frac
			var env := 1.0 if i < hold_n else (1.0 - float(i - hold_n) / float(maxi(1, rel_n)))
			env *= (0.5 + 0.5 * sus_f)
			mix[start_i + i] += val * env * g
			wpos += ratio

	var pk := 0.0
	for i in range(total_n): pk = maxf(pk, absf(mix[i]))
	if pk < 1e-4:
		return false
	var sc := 0.9 / pk
	for i in range(total_n): mix[i] *= sc
	return _write_mono_wav(out_wav, mix, ss_rate)


# =============================================================================
# 6. Full Multi-Track SSEQ BGM Simulator & Fast Mixer
# =============================================================================

static func _ensure_psg_tables() -> void:
	if not _psg_tables.is_empty():
		return
	for d_id in range(8):
		var tbl := PackedFloat32Array()
		tbl.resize(256)
		var duty := float(clampi((d_id & 7) + 1, 1, 7)) / 8.0
		for k in range(1, 13):
			var coeff := (2.0 / (float(k) * PI)) * sin(float(k) * PI * duty)
			if absf(coeff) < 1e-4:
				continue
			for p in range(256):
				tbl[p] += coeff * sin(TAU * float(k) * (float(p) / 256.0)) * 0.55
		_psg_tables.append(tbl)


static func _make_track(tid: int, start_off: int) -> Dictionary:
	return {
		"tid": tid, "pos": start_off, "tick": 0, "prog": 0,
		"vol": 127, "expr": 127, "pan": 64, "transpose": 0,
		"pitch_bend": 0, "bend_range": 2,
		"atk_ovr": 255, "dec_ovr": 255, "sus_ovr": 255, "rel_ovr": 255,
		"tie_mode": 0, "cmp_flag": true,
		"call_stack": [], "loop_stack": [],
		"done": false, "steps": 0,
	}


static func _simulate_sseq(
	sseq: PackedByteArray,
	seq_vol: int,
	max_ticks: int,
	init_vars: Dictionary,
	seed: int,
	fixed_bpm: float = -1.0,
	stop_on_v16: bool = false,
	min_loop_ticks: int = 0
) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var vars := PackedInt32Array(); vars.resize(32)
	for vk: int in init_vars.keys():
		if vk >= 0 and vk < 32:
			vars[vk] = int(init_vars[vk])

	var tracks: Dictionary = {}
	var pos := 0
	var header_ticks := 0
	while pos < sseq.size() and header_ticks < 24:
		var cmd := sseq[pos]
		if cmd == 0xFE:
			pos += 1
			if pos + 2 > sseq.size(): break
			var mask := sseq.decode_u16(pos); pos += 2
			tracks[0] = _make_track(0, pos)
			for b in range(16):
				if ((mask >> b) & 1) != 0 and b != 0:
					tracks[b] = _make_track(b, pos)
		elif cmd == 0x93:
			pos += 1
			if pos + 4 > sseq.size(): break
			var tid := sseq[pos] & 0x0F
			var off := sseq[pos + 1] | (sseq[pos + 2] << 8) | (sseq[pos + 3] << 16)
			pos += 4
			tracks[tid] = _make_track(tid, off)
		elif cmd == 0xFF:
			break
		else:
			if 0 in tracks:
				(tracks[0] as Dictionary)["pos"] = pos
			break
		header_ticks += 1

	if tracks.is_empty():
		tracks[0] = _make_track(0, 0)
	if 0 in tracks and tracks.size() > 1 and pos < sseq.size():
		(tracks[0] as Dictionary)["pos"] = pos

	var mvol := 127
	var init_bpm := fixed_bpm if fixed_bpm > 0.0 else 120.0
	var tempo_map: Array = [[0, init_bpm]]
	var events: Array = []
	var v16_trigger_tick := -1

	var exec_cmd := func(tr: Dictionary, cmd: int, override_mode: bool, ovr_val: int, exec_flag: bool) -> bool:
		var nlen := sseq.size()
		if cmd < 0x80:
			if int(tr["pos"]) >= nlen: tr["done"] = true; return false
			var vel := sseq[int(tr["pos"])]; tr["pos"] = int(tr["pos"]) + 1
			var dur := 0
			if not override_mode:
				var vr := _read_vlq(sseq, int(tr["pos"])); dur = int(vr[0]); tr["pos"] = int(vr[1])
			else:
				dur = ovr_val
			if exec_flag and vel > 0:
				var n_pitch := clampi(cmd + int(tr["transpose"]), 0, 127)
				events.append([
					int(tr["tick"]), maxi(2, dur), n_pitch, vel, int(tr["prog"]),
					seq_vol, int(tr["vol"]), int(tr["expr"]), mvol, int(tr["pan"]),
					int(tr["pitch_bend"]), int(tr["bend_range"]),
					int(tr["atk_ovr"]), int(tr["dec_ovr"]), int(tr["sus_ovr"]), int(tr["rel_ovr"])
				])
			return true

		if cmd == 0x80:
			var dt := ovr_val
			if not override_mode:
				var vr := _read_vlq(sseq, int(tr["pos"])); dt = int(vr[0]); tr["pos"] = int(vr[1])
			if exec_flag and dt > 0:
				tr["tick"] = int(tr["tick"]) + dt
			return true

		if cmd == 0x81:
			var pr := ovr_val
			if not override_mode:
				var vr := _read_vlq(sseq, int(tr["pos"])); pr = int(vr[0]); tr["pos"] = int(vr[1])
			if exec_flag: tr["prog"] = pr
			return true

		if cmd == 0x93:
			if not override_mode: tr["pos"] = int(tr["pos"]) + 4
			return true

		if cmd == 0x94:
			var tp := int(tr["pos"])
			if tp + 3 > nlen: tr["done"] = true; return false
			var tgt := sseq[tp] | (sseq[tp + 1] << 8) | (sseq[tp + 2] << 16)
			var jfrom := tp - 1
			tr["pos"] = tp + 3
			if exec_flag:
				if tgt <= jfrom:
					if vars[29] == 0 and int(tr["tick"]) >= 1600: vars[29] = 1
					if int(tr["tick"]) >= max_ticks or (min_loop_ticks > 0 and int(tr["tick"]) >= min_loop_ticks):
						tr["done"] = true; return false
				tr["pos"] = tgt
			return true

		if cmd == 0x95:
			var tp := int(tr["pos"])
			if tp + 3 > nlen: tr["done"] = true; return false
			var tgt := sseq[tp] | (sseq[tp + 1] << 8) | (sseq[tp + 2] << 16)
			var ret := tp + 3
			tr["pos"] = ret
			var cs: Array = tr["call_stack"]
			if exec_flag and tgt < nlen and cs.size() < 16:
				cs.append(ret); tr["pos"] = tgt
			return true

		if cmd == 0xFD:
			if exec_flag:
				var cs: Array = tr["call_stack"]
				if not cs.is_empty(): tr["pos"] = cs.pop_back()
				else: tr["done"] = true; return false
			return true

		if cmd == 0xFF:
			if exec_flag: tr["done"] = true; return false
			return true

		if cmd == 0xD4:
			var cnt := ovr_val
			if not override_mode:
				cnt = sseq[int(tr["pos"])] if int(tr["pos"]) < nlen else 0
				tr["pos"] = int(tr["pos"]) + 1
			if exec_flag: (tr["loop_stack"] as Array).append([int(tr["pos"]), cnt])
			return true

		if cmd == 0xFC:
			var ls: Array = tr["loop_stack"]
			if exec_flag and not ls.is_empty():
				var top: Array = ls.pop_back()
				var lpos := int(top[0]); var rem := int(top[1])
				if rem == 0:
					if int(tr["tick"]) < max_ticks and (min_loop_ticks <= 0 or int(tr["tick"]) < min_loop_ticks):
						ls.append([lpos, 0]); tr["pos"] = lpos
					else:
						tr["done"] = true; return false
				elif rem > 1:
					ls.append([lpos, rem - 1]); tr["pos"] = lpos
			return true

		if cmd >= 0xB0 and cmd <= 0xBD:
			var tp := int(tr["pos"])
			if tp >= nlen: tr["done"] = true; return false
			var vid := sseq[tp] & 0x1F; tp += 1
			var val := ovr_val
			if not override_mode:
				if tp + 2 > nlen: tr["done"] = true; return false
				val = sseq.decode_s16(tp); tp += 2
			tr["pos"] = tp
			if exec_flag:
				match cmd:
					0xB0:
						vars[vid] = val
						if stop_on_v16 and vid == 16 and val == 1 and v16_trigger_tick < 0 and int(tr["tick"]) > 0:
							v16_trigger_tick = int(tr["tick"])
					0xB1: vars[vid] = clampi(vars[vid] + val, -32768, 32767)
					0xB2: vars[vid] = clampi(vars[vid] - val, -32768, 32767)
					0xB3: vars[vid] = clampi(vars[vid] * val, -32768, 32767)
					0xB4:
						if val != 0: vars[vid] = int(vars[vid] / val)
					0xB5: vars[vid] = (vars[vid] << val) if val >= 0 else (vars[vid] >> (-val))
					0xB6:
						vars[vid] = rng.randi_range(0, val) if val >= 0 else -rng.randi_range(0, -val)
					0xB8: tr["cmp_flag"] = (vars[vid] == val)
					0xB9: tr["cmp_flag"] = (vars[vid] >= val)
					0xBA: tr["cmp_flag"] = (vars[vid] > val)
					0xBB: tr["cmp_flag"] = (vars[vid] <= val)
					0xBC: tr["cmp_flag"] = (vars[vid] < val)
					0xBD: tr["cmp_flag"] = (vars[vid] != val)
			return true

		if cmd >= 0xC0 and cmd <= 0xDF:
			var val := ovr_val & 0xFF
			if not override_mode:
				if int(tr["pos"]) >= nlen: tr["done"] = true; return false
				val = sseq[int(tr["pos"])]; tr["pos"] = int(tr["pos"]) + 1
			if exec_flag:
				match cmd:
					0xC0: tr["pan"] = clampi(val, 0, 127)
					0xC1: tr["vol"] = clampi(val, 0, 127)
					0xC2: mvol = clampi(val, 0, 127)
					0xC3: tr["transpose"] = (val - 256) if val >= 128 else val
					0xC4: tr["pitch_bend"] = (val - 256) if val >= 128 else val
					0xC5: tr["bend_range"] = clampi(val, 1, 24)
					0xC7: tr["tie_mode"] = val
					0xD0: tr["atk_ovr"] = val
					0xD1: tr["dec_ovr"] = val
					0xD2: tr["sus_ovr"] = val
					0xD3: tr["rel_ovr"] = val
					0xD5: tr["expr"] = clampi(val, 0, 127)
			return true

		if cmd >= 0xE0 and cmd <= 0xE3:
			var val_u := ovr_val & 0xFFFF
			if not override_mode:
				if int(tr["pos"]) + 2 > nlen: tr["done"] = true; return false
				val_u = sseq.decode_u16(int(tr["pos"])); tr["pos"] = int(tr["pos"]) + 2
			if exec_flag and cmd == 0xE1 and fixed_bpm <= 0.0 and val_u >= 40 and val_u <= 300:
				var tk := int(tr["tick"])
				if not tempo_map.is_empty() and int((tempo_map[tempo_map.size() - 1] as Array)[0]) == tk:
					tempo_map[tempo_map.size() - 1] = [tk, float(val_u)]
				else:
					tempo_map.append([tk, float(val_u)])
			return true

		if cmd == 0xFE and not override_mode:
			tr["pos"] = int(tr["pos"]) + 2
		return true

	var step_track := func(tr: Dictionary) -> void:
		var tp := int(tr["pos"])
		if tp >= sseq.size() or int(tr["steps"]) >= 60000:
			tr["done"] = true; return
		tr["steps"] = int(tr["steps"]) + 1
		var exec_flag := true
		var cmd := sseq[tp]; tr["pos"] = tp + 1
		while cmd in [0xA2, 0xA0, 0xA1]:
			tp = int(tr["pos"])
			if tp >= sseq.size(): tr["done"] = true; return
			if cmd == 0xA2:
				exec_flag = exec_flag and bool(tr["cmp_flag"])
				cmd = sseq[tp]; tr["pos"] = tp + 1
			elif cmd == 0xA0:
				var sub := sseq[tp]; tr["pos"] = tp + 1
				var sp := int(tr["pos"])
				if sub < 0x80:
					if sp + 5 > sseq.size(): tr["done"] = true; return
					var mn := sseq.decode_s16(sp + 1); var mx := sseq.decode_s16(sp + 3)
					var rv := rng.randi_range(mini(mn, mx), maxi(mn, mx))
					exec_cmd.call(tr, sub, true, rv, exec_flag)
					tr["pos"] = sp + 5; return
				elif sub >= 0xB0 and sub <= 0xBD:
					if sp + 5 > sseq.size(): tr["done"] = true; return
					var mn := sseq.decode_s16(sp + 1); var mx := sseq.decode_s16(sp + 3)
					var rv := rng.randi_range(mini(mn, mx), maxi(mn, mx))
					exec_cmd.call(tr, sub, true, rv, exec_flag)
					tr["pos"] = sp + 5; return
				else:
					if sp + 4 > sseq.size(): tr["done"] = true; return
					var mn := sseq.decode_s16(sp); var mx := sseq.decode_s16(sp + 2)
					var rv := rng.randi_range(mini(mn, mx), maxi(mn, mx))
					tr["pos"] = sp + 4
					exec_cmd.call(tr, sub, true, rv, exec_flag); return
			elif cmd == 0xA1:
				var sub := sseq[tp]; tr["pos"] = tp + 1
				var sp := int(tr["pos"])
				if sub < 0x80 or (sub >= 0xB0 and sub <= 0xBD):
					if sp + 2 > sseq.size(): tr["done"] = true; return
					var vid := sseq[sp + 1] & 0x1F
					exec_cmd.call(tr, sub, true, vars[vid], exec_flag)
					tr["pos"] = sp + 2; return
				else:
					if sp + 1 > sseq.size(): tr["done"] = true; return
					var vid := sseq[sp] & 0x1F
					tr["pos"] = sp + 1
					exec_cmd.call(tr, sub, true, vars[vid], exec_flag); return
		exec_cmd.call(tr, cmd, false, 0, exec_flag)

	var tids := tracks.keys(); tids.sort()
	while true:
		if stop_on_v16 and v16_trigger_tick >= 0:
			break
		var active_tr: Variant = null
		var best_tk := max_ticks + 1
		for tid in tids:
			var tr: Dictionary = tracks[tid]
			if not bool(tr["done"]) and int(tr["tick"]) < max_ticks and int(tr["tick"]) < best_tk:
				best_tk = int(tr["tick"]); active_tr = tr
		if active_tr == null:
			break
		step_track.call(active_tr)

	var end_tick := 0
	for tid in tids:
		end_tick = maxi(end_tick, int((tracks[tid] as Dictionary)["tick"]))
	if v16_trigger_tick >= 0:
		end_tick = v16_trigger_tick
	return {"events": events, "tempo_map": tempo_map, "end_tick": end_tick}


static func _ticks_to_seconds(ticks: float, tempo_map: Array) -> float:
	if ticks <= 0.0:
		return 0.0
	var sec := 0.0
	var prev_tk := 0.0
	var cur_bpm: float = float((tempo_map[0] as Array)[1]) if not tempo_map.is_empty() else 120.0
	for i in range(1, tempo_map.size()):
		var tk := float((tempo_map[i] as Array)[0])
		if tk >= ticks:
			break
		if tk > prev_tk:
			sec += (tk - prev_tk) / 48.0 * (60.0 / cur_bpm)
			prev_tk = tk
		cur_bpm = float((tempo_map[i] as Array)[1])
	sec += (ticks - prev_tk) / 48.0 * (60.0 / cur_bpm)
	return sec


static func _mix_timeline_to_wav(
	timeline: Array,
	insts: Array,
	wars: Dictionary,
	total_sec: float,
	out_wav: String,
	seamless_loop: bool
) -> bool:
	if timeline.is_empty() or total_sec <= 0.25:
		return false
	_ensure_psg_tables()
	var sr := float(SYNTH_RATE)
	var total_samps := maxi(SYNTH_RATE >> 1, int(roundf(total_sec * sr)))
	var tail_pad := int(1.25 * sr) if seamless_loop else int(0.8 * sr)
	var buf_len := total_samps + tail_pad
	var mix_l := PackedFloat32Array(); mix_l.resize(buf_len)
	var mix_r := PackedFloat32Array(); mix_r.resize(buf_len)

	var inv_127 := 1.0 / 127.0
	for item in timeline:
		var t_sec: float = item[0]
		var d_sec: float = item[1]
		var ev: Array = item[2]
		var prog: int = ev[4]
		if prog < 0 or prog >= insts.size():
			continue
		var note: int = ev[2]
		var inst: Dictionary = insts[prog]
		var regs: Array = inst["regions"]
		var reg_idx := -1
		for ri in range(regs.size()):
			var r: Array = regs[ri]
			if note >= int(r[0]) and note <= int(r[1]):
				reg_idx = ri; break
		if reg_idx < 0:
			continue
		var reg: Array = regs[reg_idx]
		var rtype: int = reg[2]; var swav_id: int = reg[3]; var war_slot: int = reg[4]
		var base_note: int = reg[5]; var rpan: int = reg[6]
		var adsr: Array = inst["adsr"][reg_idx]
		var atk: int = ev[12] if int(ev[12]) != 255 else int(adsr[0])
		var dec: int = ev[13] if int(ev[13]) != 255 else int(adsr[1])
		var sus: int = ev[14] if int(ev[14]) != 255 else int(adsr[2])
		var rel: int = ev[15] if int(ev[15]) != 255 else int(adsr[3])

		var start_i := int(roundf(t_sec * sr))
		if start_i < 0 or start_i >= total_samps:
			continue
		var semi_bend := (float(ev[10]) / 128.0) * float(ev[11])
		var hold_samps := maxi(8, int(roundf(d_sec * sr)))
		var rel_sec := clampf(0.015 + pow((127.0 - float(clampi(rel, 0, 127))) * inv_127, 2.2) * 1.4, 0.02, 0.95)
		var rel_samps := maxi(16, int(roundf(rel_sec * sr)))
		var n_out := mini(buf_len - start_i, hold_samps + rel_samps)
		if n_out <= 8:
			continue

		var wsamp := PackedFloat32Array()
		var wlen := 0; var loop_f := false; var ls := 0; var ll := 0; var lend := 0
		var ratio := 1.0; var base_gain := 0.34
		var is_psg := (rtype == 2)
		var psg_tbl := PackedFloat32Array()
		var psg_step := 0.0

		if is_psg:
			var freq_hz := 440.0 * pow(2.0, (float(note - base_note) + 60.0 + semi_bend - 69.0) / 12.0)
			psg_tbl = _psg_tables[swav_id & 7]
			psg_step = freq_hz * 256.0 / sr
			base_gain = 0.22
		elif rtype == 1:
			var wlist: Array = wars.get(war_slot, [])
			if swav_id < 0 or swav_id >= wlist.size(): continue
			var sw: Dictionary = wlist[swav_id]
			wsamp = sw["samples"]; wlen = wsamp.size()
			if wlen < 4: continue
			ratio = (float(sw["rate"]) / sr) * pow(2.0, (float(note - base_note) + semi_bend) / 12.0)
			loop_f = bool(sw["loop"]) and int(sw["loop_len"]) > 8 and int(sw["loop_start"]) + int(sw["loop_len"]) <= wlen
			ls = int(sw["loop_start"]); ll = int(sw["loop_len"]); lend = ls + ll
			if not loop_f:
				var max_v := int((float(wlen) - 1.001) / maxf(1e-6, ratio))
				if max_v <= 4: continue
				if max_v < n_out: n_out = max_v
		else:
			continue

		var actual_hold := mini(hold_samps, n_out)
		var actual_rel := maxi(1, n_out - actual_hold)
		var g := (
			pow(float(ev[3]) * inv_127, 1.8)
			* pow(float(ev[6]) * inv_127, 1.8)
			* pow(float(ev[7]) * inv_127, 1.8)
			* pow(float(ev[8]) * inv_127, 1.5)
			* pow(float(ev[5]) * inv_127, 1.3)
			* base_gain
		)
		var eff_pan := float(clampi(int(ev[9]) + (rpan - 64), 0, 127)) * inv_127
		var gl := g * sqrt(maxf(0.0, 1.0 - eff_pan))
		var gr := g * sqrt(maxf(0.0, eff_pan))

		# Piecewise inline ADSR state
		var atk_sec := 0.002 + pow((127.0 - float(clampi(atk, 0, 127))) * inv_127, 2.6) * 0.85
		var atk_n := mini(actual_hold, maxi(1, int(atk_sec * sr)))
		var fast_atk := (atk >= 126 or atk_n <= 1)
		if fast_atk:
			atk_n = mini(actual_hold, 32)
		var sus_lvl := pow(float(clampi(sus, 0, 127)) * inv_127, 1.65)
		var flat_hold := (sus >= 126 or dec >= 126)
		var dec_tau := maxf(1.0, (0.015 + pow((127.0 - float(clampi(dec, 0, 127))) * inv_127, 2.4) * 2.2) * sr / 3.0)
		var dec_mul := exp(-1.0 / dec_tau)
		var dec_val := 1.0 - sus_lvl
		var end_hold := sus_lvl if flat_hold else (sus_lvl + dec_val * exp(-float(maxi(0, actual_hold - atk_n)) / dec_tau))
		if dec >= 126 and not flat_hold: end_hold = sus_lvl

		var wpos := 0.0
		var ph := 0.0
		var f_ls := float(ls); var f_ll := float(ll); var f_lend := float(lend)
		var wlimit := wlen - 2
		var inv_atk := 1.0 / float(maxi(1, atk_n))
		var inv_rel := 1.0 / float(maxi(1, actual_rel - 1))

		for i in range(n_out):
			var samp_v := 0.0
			if is_psg:
				var p0 := int(ph) & 255
				samp_v = psg_tbl[p0]
				ph += psg_step
			else:
				if loop_f and wpos >= f_lend:
					wpos = f_ls + fposmod(wpos - f_ls, f_ll)
				var i0 := mini(wlimit, int(wpos))
				var frac := wpos - float(i0)
				samp_v = wsamp[i0] * (1.0 - frac) + wsamp[i0 + 1] * frac
				wpos += ratio

			var env := 1.0
			if i < atk_n:
				env = float(i) * inv_atk
			elif i < actual_hold:
				if flat_hold:
					env = sus_lvl if dec >= 126 else 1.0
				else:
					env = sus_lvl + dec_val
					dec_val *= dec_mul
			else:
				var rf := 1.0 - float(i - actual_hold) * inv_rel
				env = end_hold * rf * rf

			var out_v := samp_v * env
			mix_l[start_i + i] += out_v * gl
			mix_r[start_i + i] += out_v * gr

	# Seamless tail wrap + DC removal + RMS normalize + soft limit
	if seamless_loop and tail_pad > 0:
		var ov := mini(total_samps, tail_pad)
		for i in range(ov):
			mix_l[i] += mix_l[total_samps + i]
			mix_r[i] += mix_r[total_samps + i]

	var sum_l := 0.0; var sum_r := 0.0
	for i in range(total_samps):
		sum_l += mix_l[i]; sum_r += mix_r[i]
	var mean_l := sum_l / float(total_samps)
	var mean_r := sum_r / float(total_samps)

	var sq_sum := 0.0
	for i in range(total_samps):
		var vl := mix_l[i] - mean_l; var vr := mix_r[i] - mean_r
		mix_l[i] = vl; mix_r[i] = vr
		sq_sum += vl * vl + vr * vr
	var rms := sqrt(0.5 * sq_sum / float(total_samps))
	if rms < 1e-5:
		return false

	var gain := minf(8.0, 0.16 / rms) * 1.15
	var pk := 1e-4
	for i in range(total_samps):
		var xl := tanh(mix_l[i] * gain) * 0.88
		var xr := tanh(mix_r[i] * gain) * 0.88
		mix_l[i] = xl; mix_r[i] = xr
		pk = maxf(pk, maxf(absf(xl), absf(xr)))
	var post_sc := (0.92 / pk) if pk > 0.92 else 1.0

	if seamless_loop:
		var ramp := mini(int(total_samps / 20), int(0.004 * sr))
		if ramp > 2:
			var inv_r := 1.0 / float(ramp - 1)
			for i in range(ramp):
				var fi := float(i) * inv_r
				mix_l[i] *= fi; mix_r[i] *= fi
				mix_l[total_samps - 1 - i] *= fi; mix_r[total_samps - 1 - i] *= fi
	else:
		var fin := mini(int(total_samps / 10), int(0.02 * sr))
		var fout := mini(int(total_samps / 6), int(0.45 * sr))
		for i in range(fin):
			var fi := float(i) / float(maxi(1, fin - 1))
			mix_l[i] *= fi; mix_r[i] *= fi
		for i in range(fout):
			var fo := 1.0 - float(i) / float(maxi(1, fout - 1))
			mix_l[total_samps - fout + i] *= fo; mix_r[total_samps - fout + i] *= fo

	var pcm := PackedByteArray(); pcm.resize(total_samps * 4)
	var scale_s16 := 32767.0 * post_sc
	for i in range(total_samps):
		pcm.encode_s16(i * 4, clampi(int(roundf(mix_l[i] * scale_s16)), -32768, 32767))
		pcm.encode_s16(i * 4 + 2, clampi(int(roundf(mix_r[i] * scale_s16)), -32768, 32767))
	return _write_pcm16_wav_bytes(out_wav, pcm, 2, SYNTH_RATE)


static func _render_seq_to_wav(sr: SDATReader, seq_idx: int, out_wav: String, looping: bool) -> bool:
	var info := sr.seq_info(seq_idx)
	if info.is_empty():
		return false
	var bank := sr.load_bank(int(info["bank_idx"]))
	var insts: Array = bank["insts"]; var wars: Dictionary = bank["wars"]
	if insts.is_empty():
		return false
	var sim := _simulate_sseq(info["sseq"], int(info["seq_vol"]), 5760, {24: 0, 29: 0, 30: 0, 31: 0}, 100 + seq_idx)
	var evs: Array = sim["events"]
	var tmap: Array = sim["tempo_map"]
	if evs.is_empty():
		return false
	var max_note_tk := 0
	for e in evs:
		max_note_tk = maxi(max_note_tk, int(e[0]) + int(e[1]))
	var bar_tk := 192
	var last_bar := maxi(1, int((max_note_tk + bar_tk - 1) / bar_tk))
	var active_tk := last_bar * bar_tk
	var nat_sec := _ticks_to_seconds(float(active_tk), tmap)
	var target_sec := nat_sec

	if nat_sec < 16.0 and active_tk > 0 and looping:
		var reps := clampi(int(roundf(24.0 / maxf(1.0, nat_sec))), 2, 4)
		var tiled: Array = []
		for r in range(reps):
			var off := r * active_tk
			for e in evs:
				if int(e[0]) < active_tk:
					var cpy: Array = (e as Array).duplicate()
					cpy[0] = int(e[0]) + off
					tiled.append(cpy)
		evs = tiled
		target_sec = nat_sec * float(reps)
	elif looping:
		var tb := last_bar
		for b in range(last_bar, 0, -1):
			if _ticks_to_seconds(float(b * bar_tk), tmap) <= 36.0:
				tb = b; break
		target_sec = clampf(_ticks_to_seconds(float(tb * bar_tk), tmap), 10.0, 36.0)

	var timeline: Array = []
	for e in evs:
		var t0 := _ticks_to_seconds(float(e[0]), tmap)
		if t0 >= target_sec: continue
		var t1 := _ticks_to_seconds(float(int(e[0]) + int(e[1])), tmap)
		timeline.append([t0, clampf(t1 - t0, 0.035, 6.0), e])
	return _mix_timeline_to_wav(timeline, insts, wars, target_sec, out_wav, looping)


static func _load_stage_rel_ranges(rel_raw: PackedByteArray) -> Dictionary:
	var out := {"normal": [], "battle": [], "rare": []}
	var ds: Dictionary = _Formats.parse_dsif(rel_raw)
	if ds.is_empty():
		return out
	var raw: PackedByteArray = ds["raw"]
	var ro := int(ds["root_off"])
	if ro + 44 > raw.size():
		return out
	var norm_s := raw.decode_s32(ro + 4)
	var bat_s := raw.decode_s32(ro + 8)
	var rare_s := raw.decode_s32(ro + 20)
	var n_phr := raw.decode_s32(ro + 32)
	var n_rare := raw.decode_s32(ro + 40)
	var n_list: Array[int] = []; var b_list: Array[int] = []; var r_list: Array[int] = []
	for i in range(n_phr): n_list.append(norm_s + i); b_list.append(bat_s + i)
	for i in range(n_rare): r_list.append(rare_s + i)
	return {"normal": n_list, "battle": b_list, "rare": r_list}


static func _infer_stage_norm_bpm(sr: SDATReader, norm_idxs: Array) -> float:
	if norm_idxs.is_empty():
		return 150.0
	var ri := sr.seq_info(int(norm_idxs[0]))
	if ri.is_empty():
		return 150.0
	var sim := _simulate_sseq(ri["sseq"], int(ri["seq_vol"]), 960, {16: 0, 23: 1, 31: 0}, 42, -1.0, true)
	var tmap: Array = sim["tempo_map"]
	return float((tmap[0] as Array)[1]) if not tmap.is_empty() else 150.0


static func _render_stage_stitched(sr: SDATReader, st: int, mode: String, seq_idxs: Array[int], locked_bpm: float, out_wav: String) -> bool:
	var first := sr.seq_info(seq_idxs[0])
	if first.is_empty():
		return false
	var bank := sr.load_bank(int(first["bank_idx"]))
	var insts: Array = bank["insts"]; var wars: Dictionary = bank["wars"]
	if insts.is_empty():
		return false
	var sec_per_tick := 60.0 / (48.0 * locked_bpm)
	var cursor_sec := 0.0
	var timeline: Array = []

	for pos_idx in range(seq_idxs.size()):
		var si := sr.seq_info(seq_idxs[pos_idx])
		if si.is_empty(): continue
		var iv := {16: 0, 23: 1, 31: 1 if mode == "battle" else 0}
		var sim := _simulate_sseq(si["sseq"], int(si["seq_vol"]), 2048, iv, 1000 + st * 100 + pos_idx, locked_bpm, true)
		var evs: Array = sim["events"]
		var end_tk := int(sim["end_tick"])
		if end_tk < 96:
			for e in evs: end_tk = maxi(end_tk, int(e[0]))
			if end_tk == 0: end_tk = 192
		end_tk = mini(end_tk, 1536)
		var phr_tk := maxi(192, int(roundf(float(end_tk) / 48.0)) * 48)
		for e in evs:
			if int(e[0]) >= phr_tk: continue
			timeline.append([cursor_sec + float(e[0]) * sec_per_tick, clampf(float(e[1]) * sec_per_tick, 0.035, 5.0), e])
		cursor_sec += float(phr_tk) * sec_per_tick
		if cursor_sec >= 28.0:
			break

	return _mix_timeline_to_wav(timeline, insts, wars, cursor_sec, out_wav, true)
