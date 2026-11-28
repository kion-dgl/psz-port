class_name PSZNdsRom
extends RefCounted
## Pure-GDScript Nintendo DS (.nds) ROM NitroFS + ARM9/Overlay BLZ reader.
## Reads chunks on demand via FileAccess without pinning the full 128 MB ROM in RAM.

const EXPECTED_GAME_CODE := "C24E"
const RETAIL_USA_SHA256 := "a4fb8d5b2768b1f9b1d0bfbee1a913bcef487a729133ba11797c2cec936f4156"

var rom_path: String = ""
var title: String = ""
var game_code: String = ""
var maker_code: String = ""
var rom_size: int = 0
var sha256: String = ""

var arm9_rom_off: int = 0
var arm9_ram_addr: int = 0
var arm9_size: int = 0
var fnt_off: int = 0
var fnt_size: int = 0
var fat_off: int = 0
var fat_size: int = 0
var ov9_off: int = 0
var ov9_size: int = 0

var _fa: FileAccess = null
var _ram_bytes: PackedByteArray = PackedByteArray()
var _file_map: Dictionary = {}  # nitro_path -> [offset, size]
var _dir_files: Dictionary = {}  # nitro_dir -> Array[String]
var _dir_subdirs: Dictionary = {}  # nitro_dir -> Array[String]
var _arm9_cache: PackedByteArray = PackedByteArray()
var _ov_cache: Dictionary = {}  # int -> PackedByteArray


static func open_file(path: String, compute_hash: bool = false):
	var rom = new()
	if not rom.load_from_file(path, compute_hash):
		return null
	return rom


func load_from_file(path: String, compute_hash: bool = false) -> bool:
	close()
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		return false
	rom_path = path
	_fa = fa
	rom_size = fa.get_length()
	if rom_size < 0x200:
		close()
		return false
	if not _parse_header_and_tables():
		close()
		return false
	if compute_hash:
		sha256 = compute_sha256()
	return true


func load_from_bytes(bytes: PackedByteArray, compute_hash: bool = false) -> bool:
	close()
	if bytes.size() < 0x200:
		return false
	_ram_bytes = bytes
	rom_size = bytes.size()
	if not _parse_header_and_tables():
		close()
		return false
	if compute_hash:
		var hc := HashingContext.new()
		hc.start(HashingContext.HASH_SHA256)
		hc.update(bytes)
		sha256 = hc.finish().hex_encode()
	return true


func close() -> void:
	if _fa != null:
		_fa.close()
		_fa = null
	_ram_bytes = PackedByteArray()
	_file_map.clear()
	_dir_files.clear()
	_dir_subdirs.clear()
	_arm9_cache = PackedByteArray()
	_ov_cache.clear()


func is_open() -> bool:
	return _fa != null or not _ram_bytes.is_empty()


func is_valid_psz_usa() -> bool:
	return is_open() and game_code == EXPECTED_GAME_CODE and _file_map.size() > 100


func is_exact_retail_usa_sha256() -> bool:
	if sha256.is_empty() and is_open():
		sha256 = compute_sha256()
	return sha256 == RETAIL_USA_SHA256


func compute_sha256() -> String:
	if not _ram_bytes.is_empty():
		var hc_mem := HashingContext.new()
		hc_mem.start(HashingContext.HASH_SHA256)
		hc_mem.update(_ram_bytes)
		return hc_mem.finish().hex_encode()
	if _fa == null:
		return ""
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	var chunk_size: int = 1024 * 1024
	var pos: int = 0
	_fa.seek(0)
	while pos < rom_size:
		var to_read := mini(chunk_size, rom_size - pos)
		var buf := _fa.get_buffer(to_read)
		if buf.is_empty():
			break
		hc.update(buf)
		pos += buf.size()
	return hc.finish().hex_encode()


func read_range(offset: int, length: int) -> PackedByteArray:
	if length <= 0 or offset < 0 or offset + length > rom_size:
		return PackedByteArray()
	if not _ram_bytes.is_empty():
		return _ram_bytes.slice(offset, offset + length)
	if _fa == null:
		return PackedByteArray()
	_fa.seek(offset)
	return _fa.get_buffer(length)


func has_file(nitro_path: String) -> bool:
	return _file_map.has(_norm_path(nitro_path))


func read_file(nitro_path: String) -> PackedByteArray:
	var key := _norm_path(nitro_path)
	if not _file_map.has(key):
		return PackedByteArray()
	var span: Array = _file_map[key]
	return read_range(int(span[0]), int(span[1]))


func list_dir(nitro_dir: String = "") -> Array[String]:
	var norm := _norm_dir(nitro_dir)
	var out: Array[String] = []
	if _dir_files.has(norm):
		for entry in _dir_files[norm]:
			out.append(str(entry))
	return out


func list_subdirs(nitro_dir: String = "") -> Array[String]:
	var norm := _norm_dir(nitro_dir)
	var out: Array[String] = []
	if _dir_subdirs.has(norm):
		for entry in _dir_subdirs[norm]:
			out.append(str(entry))
	return out


func list_files(prefix: String = "") -> PackedStringArray:
	var norm := _norm_path(prefix)
	var out := PackedStringArray()
	for k in _file_map.keys():
		var ks := str(k)
		if norm.is_empty() or ks.begins_with(norm):
			out.append(ks)
	out.sort()
	return out


func get_file_count() -> int:
	return _file_map.size()


func read_arm9() -> PackedByteArray:
	if not _arm9_cache.is_empty():
		return _arm9_cache
	var raw := read_range(arm9_rom_off, arm9_size)
	if raw.is_empty():
		return raw
	if _has_arm9_blz_compression(raw):
		_arm9_cache = decompress_blz(raw)
	else:
		_arm9_cache = raw
	return _arm9_cache


func read_overlay(overlay_id: int) -> PackedByteArray:
	if _ov_cache.has(overlay_id):
		return _ov_cache[overlay_id] as PackedByteArray
	var ov_count: int = int(ov9_size / 32)
	if overlay_id < 0 or overlay_id >= ov_count:
		return PackedByteArray()
	var ov_tbl := read_range(ov9_off + overlay_id * 32, 32)
	if ov_tbl.size() < 32:
		return PackedByteArray()
	var file_id: int = ov_tbl.decode_u32(24)
	var flags: int = ov_tbl.decode_u32(28)
	var fat_entry := read_range(fat_off + file_id * 8, 8)
	if fat_entry.size() < 8:
		return PackedByteArray()
	var start_off: int = fat_entry.decode_u32(0)
	var end_off: int = fat_entry.decode_u32(4)
	var raw := read_range(start_off, end_off - start_off)
	var out: PackedByteArray
	if (flags & (1 << 24)) != 0:
		out = decompress_blz(raw)
	else:
		out = raw
	_ov_cache[overlay_id] = out
	return out


static func decompress_blz(data: PackedByteArray) -> PackedByteArray:
	var raw_len: int = data.size()
	if raw_len < 8:
		return data
	var btop: int = data.decode_u32(raw_len - 8)
	var inc_len: int = data.decode_s32(raw_len - 4)
	var hdr_len: int = (btop >> 24) & 0xFF
	var comp_sub: int = btop & 0xFFFFFF
	if inc_len < 0 or comp_sub > raw_len or hdr_len < 8 or hdr_len > comp_sub:
		return data
	var out_len: int = raw_len + inc_len
	var out := PackedByteArray()
	out.resize(out_len)
	for i in range(raw_len):
		out[i] = data[i]
	var in_pos: int = raw_len - hdr_len
	var out_pos: int = out_len
	var stop_pos: int = raw_len - comp_sub
	while in_pos > stop_pos:
		in_pos -= 1
		var flags: int = data[in_pos]
		for _bit in range(8):
			if in_pos <= stop_pos:
				break
			if (flags & 0x80) != 0:
				in_pos -= 2
				if in_pos < 0:
					return data
				var d: int = (data[in_pos + 1] << 8) | data[in_pos]
				var cnt: int = (d >> 12) + 3
				var disp: int = (d & 0xFFF) + 3
				for _k in range(cnt):
					out_pos -= 1
					if out_pos < 0 or out_pos + disp >= out_len:
						return data
					out[out_pos] = out[out_pos + disp]
			else:
				in_pos -= 1
				out_pos -= 1
				if in_pos < 0 or out_pos < 0:
					return data
				out[out_pos] = data[in_pos]
			flags = (flags << 1) & 0xFF
	return out


func _has_arm9_blz_compression(raw_arm9: PackedByteArray) -> bool:
	var search_limit: int = mini(raw_arm9.size() - 4, 0x8000)
	for off in range(0x20, search_limit, 4):
		if raw_arm9.decode_u32(off) == 0xDEC00621 and off >= 8:
			var comp_static_end: int = raw_arm9.decode_u32(off - 8)
			return comp_static_end > arm9_ram_addr
	# Fallback check on BLZ footer sanity
	if raw_arm9.size() >= 12:
		var btop: int = raw_arm9.decode_u32(raw_arm9.size() - 8)
		var inc_len: int = raw_arm9.decode_s32(raw_arm9.size() - 4)
		var hdr_len: int = (btop >> 24) & 0xFF
		var comp_sub: int = btop & 0xFFFFFF
		return inc_len > 0 and hdr_len >= 8 and hdr_len <= 16 and comp_sub <= raw_arm9.size()
	return false


func _parse_header_and_tables() -> bool:
	var hdr := read_range(0, 0x200)
	if hdr.size() < 0x90:
		return false
	title = _ascii_cstr(hdr.slice(0, 12)).strip_edges()
	game_code = _ascii_cstr(hdr.slice(12, 16))
	maker_code = _ascii_cstr(hdr.slice(16, 18))
	arm9_rom_off = hdr.decode_u32(0x20)
	arm9_ram_addr = hdr.decode_u32(0x28)
	arm9_size = hdr.decode_u32(0x2C)
	fnt_off = hdr.decode_u32(0x40)
	fnt_size = hdr.decode_u32(0x44)
	fat_off = hdr.decode_u32(0x48)
	fat_size = hdr.decode_u32(0x4C)
	ov9_off = hdr.decode_u32(0x50)
	ov9_size = hdr.decode_u32(0x54)
	if fnt_size == 0 or fat_size == 0 or fnt_off + fnt_size > rom_size or fat_off + fat_size > rom_size:
		return false
	return _parse_nitrofs()


func _parse_nitrofs() -> bool:
	var fnt := read_range(fnt_off, fnt_size)
	var fat := read_range(fat_off, fat_size)
	if fnt.size() < 8 or fat.size() < 8:
		return false
	var queue: Array = [[0xF000, ""]]
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		var dir_id: int = int(item[0])
		var dir_path: String = str(item[1])
		var entry_off: int = (dir_id - 0xF000) * 8
		if entry_off + 8 > fnt.size():
			continue
		var sub_off: int = fnt.decode_u32(entry_off)
		var fid: int = fnt.decode_u16(entry_off + 4)
		var cur: int = sub_off
		var files_here: Array[String] = []
		var subdirs_here: Array[String] = []
		while cur < fnt.size():
			var tag: int = fnt[cur]
			cur += 1
			if tag == 0:
				break
			var is_dir: bool = (tag & 0x80) != 0
			var name_len: int = tag & 0x7F
			if cur + name_len > fnt.size():
				break
			var entry_name: String = fnt.slice(cur, cur + name_len).get_string_from_ascii()
			cur += name_len
			if is_dir:
				if cur + 2 > fnt.size():
					break
				var sub_dir_id: int = fnt.decode_u16(cur)
				cur += 2
				var sub_path: String = entry_name if dir_path.is_empty() else (dir_path + "/" + entry_name)
				subdirs_here.append(entry_name)
				queue.append([sub_dir_id, sub_path])
			else:
				var foff: int = fid * 8
				if foff + 8 <= fat.size():
					var start_off: int = fat.decode_u32(foff)
					var end_off: int = fat.decode_u32(foff + 4)
					var fpath: String = entry_name if dir_path.is_empty() else (dir_path + "/" + entry_name)
					_file_map[fpath] = [start_off, maxi(0, end_off - start_off)]
					files_here.append(entry_name)
				fid += 1
		_dir_files[dir_path] = files_here
		_dir_subdirs[dir_path] = subdirs_here
	return _file_map.size() > 0


static func _norm_path(p: String) -> String:
	var s := p.strip_edges()
	while s.begins_with("/"):
		s = s.substr(1)
	if s.begins_with("files/"):
		s = s.substr(6)
	return s


static func _norm_dir(p: String) -> String:
	var s := _norm_path(p)
	while s.ends_with("/"):
		s = s.substr(0, s.length() - 1)
	return s


static func _ascii_cstr(buf: PackedByteArray) -> String:
	var end_idx: int = buf.find(0)
	if end_idx >= 0:
		buf = buf.slice(0, end_idx)
	return buf.get_string_from_ascii()
