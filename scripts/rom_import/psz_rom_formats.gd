class_name PSZRomFormats
extends RefCounted
## Pure-GDScript Nintendo DS + Phantasy Star Zero container, text, 2D graphic,
## texture, collision, setdata, and deploy decoders.
## 1:1 port of verified decoders in tools/converters/psz_formats.py & convert_all.py.


static func decompress_zpr(data: PackedByteArray) -> PackedByteArray:
	if data.size() < 16:
		return data
	if data[0] != 0x5A or data[1] != 0x50 or data[2] != 0x52 or data[3] != 0x00:  # "ZPR\x00"
		return data
	var src_len: int = data.size()
	var pos: int = 16
	var ctrl: int = 0
	var ctrl_left: int = 1
	var out := PackedByteArray()
	while pos < src_len:
		# Read literal run bits (XOR 0x95)
		while true:
			ctrl_left -= 1
			if ctrl_left == 0:
				if pos >= src_len:
					return out
				ctrl = data[pos] ^ 0x95
				pos += 1
				ctrl_left = 8
			var bit: int = ctrl & 1
			ctrl >>= 1
			if bit == 0:
				break
			if pos >= src_len:
				return out
			out.append(data[pos] ^ 0x95)
			pos += 1

		# Next bit decides long back-ref vs short back-ref
		ctrl_left -= 1
		if ctrl_left == 0:
			if pos >= src_len:
				break
			ctrl = data[pos] ^ 0x95
			pos += 1
			ctrl_left = 8
		var long_bit: int = ctrl & 1
		ctrl >>= 1

		var length: int = 0
		var off: int = 0
		if long_bit != 0:
			var b1: int = (data[pos] ^ 0x95) if pos < src_len else 0
			pos += 1
			var b2: int = (data[pos] ^ 0x95) if pos < src_len else 0
			pos += 1
			if (b1 | b2) == 0:
				break
			off = (b2 << 5) + (b1 >> 3) - 0x2000
			if (b1 & 7) != 0:
				length = (b1 & 7) + 2
			else:
				var lb: int = (data[pos] ^ 0x95) if pos < src_len else 0
				pos += 1
				length = lb + 10
		else:
			ctrl_left -= 1
			if ctrl_left == 0:
				ctrl = (data[pos] ^ 0x95) if pos < src_len else 0
				pos += 1
				ctrl_left = 8
			var lb1: int = ctrl & 1
			ctrl >>= 1
			ctrl_left -= 1
			if ctrl_left == 0:
				ctrl = (data[pos] ^ 0x95) if pos < src_len else 0
				pos += 1
				ctrl_left = 8
			var lb2: int = ctrl & 1
			ctrl >>= 1
			length = (lb1 << 1) + 2 + lb2
			var ob: int = (data[pos] ^ 0x95) if pos < src_len else 0
			pos += 1
			off = ob - 0x100

		for _k in range(length):
			var idx: int = out.size() + off
			out.append(out[idx] if (idx >= 0 and idx < out.size()) else 0)
	return out


static func parse_zarc(data: PackedByteArray) -> Array[Dictionary]:
	var dec := decompress_zpr(data)
	if dec.size() < 32 or not _magic_eq(dec, 0, "ZARC"):
		return []
	var hdr_sz: int = dec.decode_u32(12)
	var count: int = dec.decode_u32(16)
	var esz: int = dec.decode_u32(20)
	if esz < 20:
		esz = 0x40
	var out: Array[Dictionary] = []
	for i in range(count):
		var base: int = hdr_sz + i * esz
		if base + esz > dec.size():
			break
		var off: int = dec.decode_u32(base)
		var sz: int = dec.decode_u32(base + 4)
		var name := _ascii_cstr(dec.slice(base + 16, base + esz))
		var raw := dec.slice(off, mini(dec.size(), off + sz))
		out.append({"name": name, "data": decompress_zpr(raw)})
	return out


static func parse_narc(data: PackedByteArray) -> Array[Dictionary]:
	var dec := decompress_zpr(data)
	if dec.size() < 28 or not _magic_eq(dec, 0, "NARC"):
		return []
	var off: int = 16
	if off + 12 > dec.size() or not _magic_eq(dec, off, "BTAF"):
		return []
	var btaf_size: int = dec.decode_u32(off + 4)
	var num_files: int = dec.decode_u32(off + 8)
	var ranges: Array = []
	for i in range(num_files):
		var roff: int = off + 12 + i * 8
		if roff + 8 > dec.size():
			break
		ranges.append([dec.decode_u32(roff), dec.decode_u32(roff + 4)])
	off += btaf_size
	if off + 8 > dec.size():
		return []
	var btnf_size: int = dec.decode_u32(off + 4)
	var names: Array[String] = []
	if btnf_size >= 16 and off + btnf_size <= dec.size():
		var sub_off: int = dec.decode_u32(off + 8)
		var p: int = off + 8 + sub_off
		var end_btnf: int = off + btnf_size
		while p < end_btnf:
			var ln: int = dec[p]
			p += 1
			if ln == 0:
				break
			if ln < 0x80:
				if p + ln > end_btnf:
					break
				names.append(_ascii_raw(dec.slice(p, p + ln)))
				p += ln
			else:
				p += (ln & 0x7F) + 2
	off += btnf_size
	var img_base: int = off + 8
	var out: Array[Dictionary] = []
	for i in range(ranges.size()):
		var span: Array = ranges[i]
		var nm: String = names[i] if i < names.size() else ("file_%03d" % i)
		var s: int = img_base + int(span[0])
		var e: int = mini(dec.size(), img_base + int(span[1]))
		out.append({"name": nm, "data": dec.slice(s, e) if e >= s else PackedByteArray()})
	return out


static func parse_dsif(data: PackedByteArray) -> Dictionary:
	var dec := decompress_zpr(data)
	if dec.size() < 0x30:
		return {}
	if dec[0] != 0x44 or dec[1] != 0x53 or dec[2] != 0x49 or dec[3] != 0x46:  # "DSIF"
		return {}
	var doff: int = dec.decode_u32(12)
	var dsz: int = dec.decode_u32(16)
	var nof_off: int = dec.decode_u32(20)
	var nof_sz: int = dec.decode_u32(24)
	var ver: int = dec.decode_u32(28)
	if doff + 16 > dec.size():
		return {}
	var ndr_magic := _ascii_raw(dec.slice(doff, doff + 4))
	var ndr_sz: int = dec.decode_u32(doff + 4)
	var root_off: int = dec.decode_u32(doff + 8)
	return {
		"raw": dec,
		"data_off": doff,
		"data_size": dsz,
		"ndr_magic": ndr_magic,
		"ndr_size": ndr_sz,
		"root_off": doff + root_off,
		"root_rel": root_off,
		"nof0_off": nof_off,
		"nof0_size": nof_sz,
		"version": ver,
	}


static func parse_text_bin(data: PackedByteArray) -> Array:
	var dec := decompress_zpr(data)
	if dec.size() < 0x84:
		return []
	var sec_offs: Array[int] = []
	for i in range(32):
		var o: int = dec.decode_u32(i * 4)
		if o == 0:
			break
		if o < dec.size():
			sec_offs.append(o)
	var sections: Array = []
	for so in sec_offs:
		if so + 4 > dec.size():
			continue
		var first_str: int = dec.decode_u32(so)
		if first_str <= so or first_str >= dec.size():
			continue
		var count: int = int((first_str - so) / 4)
		var strings: Array[String] = []
		for i in range(count):
			var pos: int = dec.decode_u32(so + i * 4)
			if pos + 8 > dec.size():
				continue
			var byte_len: int = dec.decode_u32(pos + 4)
			if pos + 8 + byte_len <= dec.size():
				var raw_s := dec.slice(pos + 8, pos + 8 + byte_len)
				strings.append(_clean_utf8(raw_s))
		sections.append(strings)
	return sections


static func decode_bin21(data: PackedByteArray) -> Array:
	var d := decompress_zpr(data)
	if d.size() < 8:
		return []
	var n_sec: int = d.decode_u16(0)
	if 2 + n_sec * 2 + 2 > d.size():
		return []
	var f4: Array[int] = []
	for i in range(n_sec):
		f4.append(d.decode_u16(2 + i * 2))
	var f8_hdr: int = 2 + n_sec * 2
	var n_offs: int = d.decode_u16(f8_hdr)
	var fc: int = f8_hdr + 2 + n_offs * 2
	if fc > d.size():
		return []
	var f8: Array[int] = []
	for i in range(n_offs):
		f8.append(d.decode_u16(f8_hdr + 2 + i * 2))
	var secs: Array = []
	for k in range(n_sec):
		var b: int = f4[k]
		var e: int = f4[k + 1] if (k + 1 < n_sec) else (n_offs - 1)
		var rows: Array[String] = []
		for i in range(b, e):
			if i + 1 >= f8.size():
				break
			var s_off: int = fc + f8[i]
			var e_off: int = mini(d.size(), fc + f8[i + 1])
			var slice := d.slice(s_off, e_off)
			while not slice.is_empty() and slice[slice.size() - 1] == 0:
				slice.resize(slice.size() - 1)
			rows.append(_clean_utf8(slice))
		secs.append(rows)
	return secs


static func parse_item_name_bin(data: PackedByteArray) -> Array[String]:
	var dec := decompress_zpr(data)
	if dec.size() < 16:
		return []
	var num_groups: int = dec.decode_u32(0)
	if num_groups == 0 or num_groups > 2000:
		return []
	var pos: int = 0
	for probe_str: String in ["Monomate", "Saber", "Dimate", "Handgun"]:
		var needle: PackedByteArray = probe_str.to_ascii_buffer()
		needle.append(0)
		var idx := _find_bytes(dec, needle)
		if idx != -1:
			var p: int = idx
			while p > 0 and (dec[p - 1] == 0 or (dec[p - 1] >= 0x20 and dec[p - 1] < 0x7F)):
				p -= 1
			pos = p
			break
	if pos == 0:
		pos = mini(dec.size(), 0x800)
	var strings: Array[String] = []
	var start: int = pos
	for i in range(pos, dec.size()):
		if dec[i] == 0:
			if i > start:
				var part := _ascii_raw(dec.slice(start, i)).strip_edges()
				if not part.is_empty():
					strings.append(part)
			start = i + 1
	if start < dec.size():
		var tail := _ascii_raw(dec.slice(start, dec.size())).strip_edges()
		if not tail.is_empty():
			strings.append(tail)
	return strings


static func rgb555_to_rgba8(c: int, transparent: bool = false) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(4)
	out[0] = int(((c >> 0) & 31) * 255 / 31)
	out[1] = int(((c >> 5) & 31) * 255 / 31)
	out[2] = int(((c >> 10) & 31) * 255 / 31)
	out[3] = 0 if transparent else 255
	return out


static func decode_nclr(data: PackedByteArray) -> Array[Color]:
	var dec := decompress_zpr(data)
	var out: Array[Color] = []
	if dec.size() < 40 or not _magic_eq(dec, 0, "RLCN"):
		out.resize(256)
		out.fill(Color(0, 0, 0, 1))
		return out
	var off: int = dec.decode_u16(12)
	var pal_sz: int = dec.decode_u32(off + 16)
	var pal_off: int = dec.decode_u32(off + 20)
	var pstart: int = off + 8 + pal_off
	var avail: int = maxi(0, int((dec.size() - pstart) / 2))
	var count: int = mini(avail, maxi(16, int(pal_sz / 2)))
	out.resize(count)
	for i in range(count):
		var c: int = dec.decode_u16(pstart + i * 2)
		out[i] = Color(
			float((c >> 0) & 31) / 31.0,
			float((c >> 5) & 31) / 31.0,
			float((c >> 10) & 31) / 31.0,
			1.0
		)
	return out


static func decode_nclr_bytes(data: PackedByteArray) -> PackedByteArray:
	var dec := decompress_zpr(data)
	var rgba := PackedByteArray()
	if dec.size() < 40 or not _magic_eq(dec, 0, "RLCN"):
		rgba.resize(256 * 4)
		for i in range(256):
			rgba[i * 4 + 3] = 255
		return rgba
	var off: int = dec.decode_u16(12)
	var pal_sz: int = dec.decode_u32(off + 16)
	var pal_off: int = dec.decode_u32(off + 20)
	var pstart: int = off + 8 + pal_off
	var avail: int = maxi(0, int((dec.size() - pstart) / 2))
	var count: int = mini(avail, maxi(16, int(pal_sz / 2)))
	rgba.resize(count * 4)
	for i in range(count):
		var c: int = dec.decode_u16(pstart + i * 2)
		rgba[i * 4 + 0] = int(((c >> 0) & 31) * 255 / 31)
		rgba[i * 4 + 1] = int(((c >> 5) & 31) * 255 / 31)
		rgba[i * 4 + 2] = int(((c >> 10) & 31) * 255 / 31)
		rgba[i * 4 + 3] = 255
	return rgba


static func decode_ncgr_nclr_nscr(
	ncgr_bytes: PackedByteArray,
	nclr_bytes: PackedByteArray,
	nscr_bytes: PackedByteArray = PackedByteArray(),
	transparent_idx0: bool = false,
) -> Image:
	var ncgr := decompress_zpr(ncgr_bytes)
	if ncgr.size() < 48 or not _magic_eq(ncgr, 0, "RGCN"):
		return null
	var pal := decode_nclr_bytes(nclr_bytes)
	var pal_cnt: int = int(pal.size() / 4)
	if pal_cnt == 0:
		return null
	if transparent_idx0:
		pal[3] = 0

	var off: int = ncgr.decode_u16(12)
	var tiles_y: int = ncgr.decode_u16(off + 8)
	var tiles_x: int = ncgr.decode_u16(off + 10)
	var fmt: int = ncgr.decode_u32(off + 12)
	var data_sz: int = ncgr.decode_u32(off + 24)
	var data_off: int = ncgr.decode_u32(off + 28)
	var pix_start: int = off + 8 + data_off
	var pix_data := ncgr.slice(pix_start, mini(ncgr.size(), pix_start + data_sz))
	var bpp: int = 4 if fmt == 3 else 8
	var tile_bytes: int = 32 if bpp == 4 else 64

	var tw: int = 32
	var th: int = 1
	var has_nscr := false
	var nscr := PackedByteArray()
	var soff: int = 0
	if not nscr_bytes.is_empty():
		nscr = decompress_zpr(nscr_bytes)
		if nscr.size() >= 36 and _magic_eq(nscr, 0, "RCSN"):
			soff = nscr.decode_u16(12)
			var scr_w: int = nscr.decode_u16(soff + 8)
			var scr_h: int = nscr.decode_u16(soff + 10)
			tw = maxi(1, int(scr_w / 8))
			th = maxi(1, int(scr_h / 8))
			has_nscr = true
	if not has_nscr:
		tw = tiles_x if tiles_x < 0xFFFF else 32
		th = tiles_y if tiles_y < 0xFFFF else maxi(1, int(int(pix_data.size() / tile_bytes) / maxi(1, tw)))

	var w: int = tw * 8
	var h: int = th * 8
	var img_bytes := PackedByteArray()
	img_bytes.resize(w * h * 4)

	if has_nscr:
		var map_start: int = soff + 20
		for ty in range(th):
			for tx in range(tw):
				var mpos: int = map_start + (ty * tw + tx) * 2
				if mpos + 2 > nscr.size():
					continue
				var entry: int = nscr.decode_u16(mpos)
				var tidx: int = entry & 0x03FF
				var hflip: bool = (entry & 0x0400) != 0
				var vflip: bool = (entry & 0x0800) != 0
				var pbank: int = (entry >> 12) & 0x0F
				_blit_tile(img_bytes, w, tx * 8, ty * 8, pix_data, tidx, tile_bytes, bpp, pal, pal_cnt, pbank, hflip, vflip)
	else:
		for ty in range(th):
			for tx in range(tw):
				_blit_tile(img_bytes, w, tx * 8, ty * 8, pix_data, ty * tw + tx, tile_bytes, bpp, pal, pal_cnt, 0, false, false)

	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, img_bytes)


static func _blit_tile(
	dst: PackedByteArray,
	img_w: int,
	dx: int,
	dy: int,
	pix_data: PackedByteArray,
	tidx: int,
	tile_bytes: int,
	bpp: int,
	pal: PackedByteArray,
	pal_cnt: int,
	pal_bank: int,
	hflip: bool,
	vflip: bool,
) -> void:
	var base: int = tidx * tile_bytes
	if base + tile_bytes > pix_data.size():
		return
	var pbase: int = pal_bank * 16
	for y in range(8):
		var oy: int = (7 - y) if vflip else y
		for x in range(8):
			var ox: int = (7 - x) if hflip else x
			var ci: int = 0
			if bpp == 8:
				ci = pix_data[base + y * 8 + x]
			else:
				var b: int = pix_data[base + y * 4 + (x >> 1)]
				ci = pbase + ((b & 0x0F) if (x & 1) == 0 else ((b >> 4) & 0x0F))
			if ci < pal_cnt:
				var dp: int = ((dy + oy) * img_w + (dx + ox)) * 4
				var sp: int = ci * 4
				dst[dp] = pal[sp]
				dst[dp + 1] = pal[sp + 1]
				dst[dp + 2] = pal[sp + 2]
				dst[dp + 3] = pal[sp + 3]


static func read_nitro_dict(data: PackedByteArray, offset: int) -> Array[Dictionary]:
	if offset + 8 > data.size():
		return []
	var count: int = data[offset + 1]
	var info_off: int = data.decode_u16(offset + 6)
	var p: int = offset + info_off
	if p + 4 > data.size():
		return []
	var entry_size: int = data.decode_u16(p)
	p += 4
	var vals: Array[PackedByteArray] = []
	for _i in range(count):
		if p + entry_size > data.size():
			break
		vals.append(data.slice(p, p + entry_size))
		p += entry_size
	var out: Array[Dictionary] = []
	for i in range(vals.size()):
		if p + 16 > data.size():
			break
		var nm := _ascii_cstr(data.slice(p, p + 16))
		p += 16
		out.append({"name": nm, "val": vals[i]})
	return out


static func decode_tex0_block(data: PackedByteArray, tex0_off: int) -> Dictionary:
	if tex0_off + 60 > data.size() or not _magic_eq(data, tex0_off, "TEX0"):
		return {"tex_specs": {}, "palettes": {}, "pal_offsets": {}}
	var tex_dict_off: int = data.decode_u16(tex0_off + 14)
	var tex_data_off: int = data.decode_u32(tex0_off + 20)
	var comp_tex_data_off: int = data.decode_u32(tex0_off + 36)
	var comp_idx_data_off: int = data.decode_u32(tex0_off + 40)
	var pal_dict_off: int = data.decode_u32(tex0_off + 52)
	var pal_data_off: int = data.decode_u32(tex0_off + 56)

	var pal_dict := read_nitro_dict(data, tex0_off + pal_dict_off)
	var palettes: Dictionary = {}
	var pal_offsets: Dictionary = {}
	for item in pal_dict:
		var pname: String = item["name"]
		var pval: PackedByteArray = item["val"]
		var poff: int = (pval.decode_u16(0) & 0x1FFF) << 3
		pal_offsets[pname] = poff
		var pabs: int = tex0_off + pal_data_off + poff
		var avail: int = maxi(0, int((data.size() - pabs) / 2))
		var cnt: int = mini(256, avail)
		var cols := PackedInt32Array()
		cols.resize(cnt)
		for i in range(cnt):
			cols[i] = data.decode_u16(pabs + i * 2)
		palettes[pname] = cols

	var tex_dict := read_nitro_dict(data, tex0_off + tex_dict_off)
	var tex_specs: Dictionary = {}
	for item in tex_dict:
		var tname: String = item["name"]
		var tval: PackedByteArray = item["val"]
		var param: int = tval.decode_u32(0)
		var offset_bytes: int = (param & 0xFFFF) << 3
		var width: int = 8 << ((param >> 20) & 7)
		var height: int = 8 << ((param >> 23) & 7)
		var fmt: int = (param >> 26) & 7
		var color0_trans: bool = ((param >> 29) & 1) != 0
		tex_specs[tname] = {
			"name": tname,
			"offset": offset_bytes,
			"width": width,
			"height": height,
			"fmt": fmt,
			"color0_trans": color0_trans,
			"tex_base": tex0_off + tex_data_off,
			"comp_tex_base": tex0_off + comp_tex_data_off,
			"comp_idx_base": tex0_off + comp_idx_data_off,
			"raw_data": data,
			"pal_base": tex0_off + pal_data_off,
		}
	return {"tex_specs": tex_specs, "palettes": palettes, "pal_offsets": pal_offsets}


static func decode_nsbtx(data: PackedByteArray) -> Dictionary:
	var dec := decompress_zpr(data)
	if dec.size() < 20 or not _magic_eq(dec, 0, "BTX0"):
		return {"tex_specs": {}, "palettes": {}, "pal_offsets": {}}
	var nblk: int = dec.decode_u16(14)
	for i in range(nblk):
		var boff: int = dec.decode_u32(16 + i * 4)
		if boff + 4 <= dec.size() and _magic_eq(dec, boff, "TEX0"):
			return decode_tex0_block(dec, boff)
	return {"tex_specs": {}, "palettes": {}, "pal_offsets": {}}


static func decode_ds_texture(spec: Dictionary, pal: PackedInt32Array = PackedInt32Array(), pal_raw_off: int = 0) -> Dictionary:
	var w: int = int(spec["width"])
	var h: int = int(spec["height"])
	var fmt: int = int(spec["fmt"])
	var c0t: bool = bool(spec["color0_trans"])
	var raw: PackedByteArray = spec["raw_data"]
	var off: int = int(spec["offset"])
	var rgba := PackedByteArray()
	rgba.resize(w * h * 4)
	var has_alpha := false
	var has_translucent := false
	var n_pix: int = w * h
	var pal_sz: int = pal.size()

	if fmt == 1:
		var base: int = int(spec["tex_base"]) + off
		var cnt := mini(n_pix, raw.size() - base)
		for i in range(cnt):
			var b: int = raw[base + i]
			var ci: int = b & 31
			var a: int = int(((b >> 5) & 7) * 255 / 7)
			_write_pal_px(rgba, i * 4, pal, pal_sz, ci, a)
			if a < 255:
				has_alpha = true
				if a > 0:
					has_translucent = true
	elif fmt == 2:
		var base: int = int(spec["tex_base"]) + off
		var n_bytes: int = mini(int((n_pix + 3) / 4), raw.size() - base)
		for i in range(n_bytes):
			var b: int = raw[base + i]
			for k in range(4):
				var pi: int = i * 4 + k
				if pi >= n_pix:
					break
				var ci: int = (b >> (k * 2)) & 3
				var a: int = 0 if (c0t and ci == 0) else 255
				if a == 0:
					has_alpha = true
				_write_pal_px(rgba, pi * 4, pal, pal_sz, ci, a)
	elif fmt == 3:
		var base: int = int(spec["tex_base"]) + off
		var n_bytes: int = mini(int((n_pix + 1) / 2), raw.size() - base)
		for i in range(n_bytes):
			var b: int = raw[base + i]
			for k in range(2):
				var pi: int = i * 2 + k
				if pi >= n_pix:
					break
				var ci: int = (b >> (k * 4)) & 15
				var a: int = 0 if (c0t and ci == 0) else 255
				if a == 0:
					has_alpha = true
				_write_pal_px(rgba, pi * 4, pal, pal_sz, ci, a)
	elif fmt == 4:
		var base: int = int(spec["tex_base"]) + off
		var cnt := mini(n_pix, raw.size() - base)
		for i in range(cnt):
			var ci: int = raw[base + i]
			var a: int = 0 if (c0t and ci == 0) else 255
			if a == 0:
				has_alpha = true
			_write_pal_px(rgba, i * 4, pal, pal_sz, ci, a)
	elif fmt == 5:
		var tbase: int = int(spec["comp_tex_base"]) + off
		var ibase: int = int(spec["comp_idx_base"]) + (off >> 1)
		var pbase: int = int(spec["pal_base"]) + pal_raw_off
		var bx_cnt: int = int(w / 4)
		var by_cnt: int = int(h / 4)
		var c_r: Array[int] = [0, 0, 0, 0]
		var c_g: Array[int] = [0, 0, 0, 0]
		var c_b: Array[int] = [0, 0, 0, 0]
		var c_a: Array[int] = [255, 255, 255, 255]
		for by in range(by_cnt):
			for bx in range(bx_cnt):
				var bidx: int = by * bx_cnt + bx
				if tbase + bidx * 4 + 4 > raw.size() or ibase + bidx * 2 + 2 > raw.size():
					continue
				var texel: int = raw.decode_u32(tbase + bidx * 4)
				var pinfo: int = raw.decode_u16(ibase + bidx * 2)
				var poff: int = (pinfo & 0x3FFF) << 2
				var mode: int = (pinfo >> 14) & 3
				var pabs: int = pbase + poff
				_decode_555_slot(raw, pabs, 0, c_r, c_g, c_b, c_a)
				_decode_555_slot(raw, pabs, 1, c_r, c_g, c_b, c_a)
				if mode == 0:
					_decode_555_slot(raw, pabs, 2, c_r, c_g, c_b, c_a)
					c_r[3] = 0; c_g[3] = 0; c_b[3] = 0; c_a[3] = 0
				elif mode == 1:
					c_r[2] = int((c_r[0] + c_r[1]) / 2)
					c_g[2] = int((c_g[0] + c_g[1]) / 2)
					c_b[2] = int((c_b[0] + c_b[1]) / 2)
					c_a[2] = 255
					c_r[3] = 0; c_g[3] = 0; c_b[3] = 0; c_a[3] = 0
				elif mode == 2:
					_decode_555_slot(raw, pabs, 2, c_r, c_g, c_b, c_a)
					_decode_555_slot(raw, pabs, 3, c_r, c_g, c_b, c_a)
				else:
					c_r[2] = int((c_r[0] * 5 + c_r[1] * 3) / 8)
					c_g[2] = int((c_g[0] * 5 + c_g[1] * 3) / 8)
					c_b[2] = int((c_b[0] * 5 + c_b[1] * 3) / 8)
					c_a[2] = 255
					c_r[3] = int((c_r[0] * 3 + c_r[1] * 5) / 8)
					c_g[3] = int((c_g[0] * 3 + c_g[1] * 5) / 8)
					c_b[3] = int((c_b[0] * 3 + c_b[1] * 5) / 8)
					c_a[3] = 255
				for ty in range(4):
					var row_bits: int = (texel >> (ty * 8)) & 0xFF
					var row_off: int = (by * 4 + ty) * w
					for tx in range(4):
						var ci: int = (row_bits >> (tx * 2)) & 3
						if c_a[ci] == 0:
							has_alpha = true
						var dp: int = (row_off + bx * 4 + tx) * 4
						rgba[dp] = c_r[ci]
						rgba[dp + 1] = c_g[ci]
						rgba[dp + 2] = c_b[ci]
						rgba[dp + 3] = c_a[ci]
	elif fmt == 6:
		var base: int = int(spec["tex_base"]) + off
		var cnt := mini(n_pix, raw.size() - base)
		for i in range(cnt):
			var b: int = raw[base + i]
			var ci: int = b & 7
			var a: int = int(((b >> 3) & 31) * 255 / 31)
			_write_pal_px(rgba, i * 4, pal, pal_sz, ci, a)
			if a < 255:
				has_alpha = true
				if a > 0:
					has_translucent = true
	elif fmt == 7:
		var base: int = int(spec["tex_base"]) + off
		for i in range(n_pix):
			if base + i * 2 + 2 > raw.size():
				break
			var c: int = raw.decode_u16(base + i * 2)
			var a: int = 255 if (c & 0x8000) != 0 else 0
			if a == 0:
				has_alpha = true
			rgba[i * 4 + 0] = int(((c >> 0) & 31) * 255 / 31)
			rgba[i * 4 + 1] = int(((c >> 5) & 31) * 255 / 31)
			rgba[i * 4 + 2] = int(((c >> 10) & 31) * 255 / 31)
			rgba[i * 4 + 3] = a

	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, rgba)
	return {
		"width": w,
		"height": h,
		"rgba": rgba,
		"image": img,
		"has_alpha": has_alpha,
		"has_translucent": has_translucent,
	}


static func _write_pal_px(rgba: PackedByteArray, dp: int, pal: PackedInt32Array, pal_sz: int, ci: int, a: int) -> void:
	if ci >= 0 and ci < pal_sz:
		var c: int = pal[ci]
		rgba[dp] = int(((c >> 0) & 31) * 255 / 31)
		rgba[dp + 1] = int(((c >> 5) & 31) * 255 / 31)
		rgba[dp + 2] = int(((c >> 10) & 31) * 255 / 31)
		rgba[dp + 3] = a
	else:
		rgba[dp] = 255
		rgba[dp + 1] = 0
		rgba[dp + 2] = 255
		rgba[dp + 3] = a


static func _decode_555_slot(
	raw: PackedByteArray,
	pabs: int,
	k: int,
	c_r: Array[int],
	c_g: Array[int],
	c_b: Array[int],
	c_a: Array[int],
) -> void:
	if pabs + k * 2 + 2 > raw.size():
		c_r[k] = 255; c_g[k] = 0; c_b[k] = 255; c_a[k] = 255
		return
	var c: int = raw.decode_u16(pabs + k * 2)
	c_r[k] = int(((c >> 0) & 31) * 255 / 31)
	c_g[k] = int(((c >> 5) & 31) * 255 / 31)
	c_b[k] = int(((c >> 10) & 31) * 255 / 31)
	c_a[k] = 255


static func decode_node_matrix(data: PackedByteArray, off: int) -> Transform3D:
	var flags: int = data.decode_u16(off)
	var m00: float = float(data.decode_s16(off + 2)) / 4096.0
	var p: int = off + 4
	var origin := Vector3.ZERO
	if (flags & 1) == 0:
		origin.x = float(data.decode_s32(p)) / 4096.0
		origin.y = float(data.decode_s32(p + 4)) / 4096.0
		origin.z = float(data.decode_s32(p + 8)) / 4096.0
		p += 12

	# Columns of m[:3,:3] == rows of row-major NITRO 3x3 rotation matrix
	var bx := Vector3(1, 0, 0)
	var by := Vector3(0, 1, 0)
	var bz := Vector3(0, 0, 1)
	if (flags & 8) != 0:
		var a: float = float(data.decode_s16(p)) / 4096.0
		var b: float = float(data.decode_s16(p + 2)) / 4096.0
		p += 4
		var piv_idx: int = (flags >> 4) & 0xF
		var neg: bool = ((flags >> 8) & 1) != 0
		var sign_c: float = -1.0 if ((flags >> 9) & 1) != 0 else 1.0
		var sign_d: float = -1.0 if ((flags >> 10) & 1) != 0 else 1.0
		var rot := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		var pr: int = int(piv_idx / 3)
		var pc: int = piv_idx % 3
		if pr < 3 and pc < 3:
			rot[pr * 3 + pc] = -1.0 if neg else 1.0
			var rows: Array[int] = []
			var cols: Array[int] = []
			for idx in range(3):
				if idx != pr:
					rows.append(idx)
				if idx != pc:
					cols.append(idx)
			rot[rows[0] * 3 + cols[0]] = a
			rot[rows[0] * 3 + cols[1]] = b
			rot[rows[1] * 3 + cols[0]] = sign_c * b
			rot[rows[1] * 3 + cols[1]] = sign_d * a
			bx = Vector3(rot[0], rot[1], rot[2])
			by = Vector3(rot[3], rot[4], rot[5])
			bz = Vector3(rot[6], rot[7], rot[8])
	elif (flags & 2) == 0:
		var v0 := float(data.decode_s16(p + 0)) / 4096.0
		var v1 := float(data.decode_s16(p + 2)) / 4096.0
		var v2 := float(data.decode_s16(p + 4)) / 4096.0
		var v3 := float(data.decode_s16(p + 6)) / 4096.0
		var v4 := float(data.decode_s16(p + 8)) / 4096.0
		var v5 := float(data.decode_s16(p + 10)) / 4096.0
		var v6 := float(data.decode_s16(p + 12)) / 4096.0
		var v7 := float(data.decode_s16(p + 14)) / 4096.0
		p += 16
		bx = Vector3(m00, v0, v1)
		by = Vector3(v2, v3, v4)
		bz = Vector3(v5, v6, v7)

	if (flags & 4) == 0:
		var sx: float = float(data.decode_s32(p)) / 4096.0
		var sy: float = float(data.decode_s32(p + 4)) / 4096.0
		var sz: float = float(data.decode_s32(p + 8)) / 4096.0
		bx *= sx
		by *= sy
		bz *= sz

	return Transform3D(Basis(bx, by, bz), origin)


static func parse_stage_collision_dsif(raw: PackedByteArray) -> Dictionary:
	var info := parse_dsif(raw)
	if info.is_empty():
		return {}
	var b: PackedByteArray = info["raw"]
	var doff: int = int(info["data_off"])
	var roff: int = int(info["root_off"])
	if roff + 32 > b.size():
		return {}
	var n_verts: int = b.decode_u32(roff + 0)
	var verts_rel: int = b.decode_u32(roff + 4)
	var n_tris: int = b.decode_u32(roff + 8)
	var tris_rel: int = b.decode_u32(roff + 12)
	var min_x: int = b.decode_s32(roff + 16)
	var min_z: int = b.decode_s32(roff + 20)
	var max_x: int = b.decode_s32(roff + 24)
	var max_z: int = b.decode_s32(roff + 28)
	if n_verts == 0 or n_verts > 20000 or n_tris == 0 or n_tris > 40000:
		return {}
	var v_off: int = doff + verts_rel
	var t_off: int = doff + tris_rel
	if v_off + n_verts * 8 > b.size() or t_off + n_tris * 8 > b.size():
		return {}
	var verts: Array = []
	for i in range(n_verts):
		var vx: float = float(b.decode_s32(v_off + i * 8)) / 4096.0
		var vz: float = float(b.decode_s32(v_off + i * 8 + 4)) / 4096.0
		verts.append([snappedf(vx, 0.0001), snappedf(vz, 0.0001)])
	var tris: Array = []
	for i in range(n_tris):
		var i0: int = b.decode_u16(t_off + i * 8)
		var i1: int = b.decode_u16(t_off + i * 8 + 2)
		var i2: int = b.decode_u16(t_off + i * 8 + 4)
		var flags: int = b.decode_u16(t_off + i * 8 + 6)
		if i0 < n_verts and i1 < n_verts and i2 < n_verts:
			tris.append([i0, i1, i2, flags])
	return {
		"bounds": {
			"min_x": snappedf(float(min_x) / 4096.0, 0.0001),
			"min_z": snappedf(float(min_z) / 4096.0, 0.0001),
			"max_x": snappedf(float(max_x) / 4096.0, 0.0001),
			"max_z": snappedf(float(max_z) / 4096.0, 0.0001),
		},
		"vertices": verts,
		"triangles": tris,
	}


static func parse_room_doors_dsif(raw: PackedByteArray) -> Dictionary:
	if raw.size() < 0x40 or not _magic_eq(raw, 0, "DSIF"):
		return {}
	var d_off: int = raw.decode_u32(12)
	var nof0_off: int = raw.decode_u32(20)
	if d_off + 12 > nof0_off or nof0_off > raw.size():
		return {}
	var root_off: int = raw.decode_u32(d_off + 8)
	if d_off + root_off + 8 > nof0_off:
		return {}
	var door_tbl_rel: int = raw.decode_u32(d_off + root_off + 4)
	if door_tbl_rel == 0 or d_off + door_tbl_rel + 32 > nof0_off:
		return {}
	var dirs := ["N", "E", "S", "W"]
	var out: Dictionary = {}
	for i in range(4):
		var sp_rel: int = raw.decode_u32(d_off + door_tbl_rel + i * 4)
		var wp_rel: int = raw.decode_u32(d_off + door_tbl_rel + (4 + i) * 4)
		if sp_rel != 0 and d_off + sp_rel + 8 <= nof0_off:
			var sx: float = float(raw.decode_s32(d_off + sp_rel)) / 4096.0
			var sz: float = float(raw.decode_s32(d_off + sp_rel + 4)) / 4096.0
			var wx: float = sx
			var wz: float = sz
			if wp_rel != 0 and d_off + wp_rel + 8 <= nof0_off:
				wx = float(raw.decode_s32(d_off + wp_rel)) / 4096.0
				wz = float(raw.decode_s32(d_off + wp_rel + 4)) / 4096.0
			out[dirs[i]] = {
				"spawn": [snappedf(sx, 0.001), snappedf(sz, 0.001)],
				"waypoint": [snappedf(wx, 0.001), snappedf(wz, 0.001)],
			}
	return out


static func parse_set_rel(raw: PackedByteArray) -> Dictionary:
	var b := decompress_zpr(raw)
	if b.size() < 0x30 or not _magic_eq(b, 0, "DSIF"):
		return {}
	var doff: int = b.decode_u32(12)
	var nof0_off: int = b.decode_u32(20)
	if doff + 12 > nof0_off or nof0_off > b.size():
		return {}
	var root_off: int = b.decode_u32(doff + 8)
	if doff + root_off + 8 > nof0_off:
		return {}
	var group_cnt: int = b.decode_u32(doff + root_off)
	var group_rel: int = b.decode_u32(doff + root_off + 4)
	if group_cnt == 0 or group_cnt > 16 or doff + group_rel + group_cnt * 8 > nof0_off:
		return {}

	var groups: Array = []
	var flat_objects: Array = []
	var group_sizes: Array = []
	for g in range(group_cnt):
		var cnt: int = b.decode_u32(doff + group_rel + g * 8)
		var arr_ptr: int = b.decode_u32(doff + group_rel + g * 8 + 4)
		var g_list: Array = []
		if cnt > 0 and doff + arr_ptr + cnt * 24 <= nof0_off:
			for i in range(cnt):
				var off: int = doff + arr_ptr + i * 24
				var param_off: int = b.decode_u32(off + 0)
				var x_fx: int = b.decode_s32(off + 4)
				var y_fx: int = b.decode_s32(off + 8)
				var z_fx: int = b.decode_s32(off + 12)
				var rot_sub: int = b.decode_u32(off + 16)
				var meta: int = b.decode_u32(off + 20)
				var type_id: int = meta & 0xFF
				var param_sz: int = (meta >> 8) & 0xFF
				var rec_idx: int = (meta >> 16) & 0xFFFF
				var rot_u16: int = rot_sub & 0xFFFF
				var sub_raw: int = (rot_sub >> 16) & 0xFFFF
				var sub_id: int = sub_raw & 0xFF

				var link_set: Dictionary = {}
				var params_u16: Array = []
				var fse_extra: Dictionary = {}
				var p_start: int = doff + param_off
				if param_sz >= 2 and p_start + param_sz <= nof0_off:
					var pb := b.slice(p_start, p_start + param_sz)
					var u16_cnt: int = int(pb.size() / 2)
					var u16s: Array[int] = []
					u16s.resize(u16_cnt)
					for k in range(u16_cnt):
						u16s[k] = pb.decode_u16(k * 2)
					for k in range(mini(18, u16_cnt)):
						params_u16.append(u16s[k])
					if type_id == 0x0B:
						if u16_cnt >= 1 and u16s[0] != 0xFFFF:
							link_set[u16s[0]] = true
					elif type_id == 0x0C:
						for k in range(mini(8, u16_cnt)):
							var v: int = u16s[k]
							if v != 0xFFFF and v != 0:
								link_set[v] = true
					elif type_id == 0x17:
						for k in range(2, mini(12, u16_cnt)):
							var v: int = u16s[k]
							if v != 0xFFFF and v != 0:
								link_set[v] = true
					elif type_id == 0x26:
						for k in range(mini(10, u16_cnt)):
							var v: int = u16s[k]
							if v != 0xFFFF and v != 0:
								link_set[v] = true
					elif type_id == 0x10:
						if u16_cnt > 4 and u16s[4] != 0xFFFF and u16s[4] != 0:
							link_set[u16s[4]] = true
					elif type_id == 0x25:
						if u16_cnt > 8 and u16s[8] != 0xFFFF and u16s[8] != 0:
							link_set[u16s[8]] = true
					elif type_id == 0x1B:
						if u16_cnt > 8 and u16s[8] != 0xFFFF and u16s[8] != 0:
							link_set[u16s[8]] = true
					elif type_id == 0x03:
						for k in range(4, mini(8, u16_cnt)):
							var v: int = u16s[k]
							if v >= 50 and v < 0xFFFF:
								link_set[v] = true
					elif type_id == 0x0A:
						if u16_cnt > 4 and u16s[4] != 0xFFFF:
							link_set[u16s[4]] = true
					elif type_id == 0x1D:
						var on_set: Dictionary = {}
						var off_set: Dictionary = {}
						for k in range(mini(8, u16_cnt)):
							if u16s[k] >= 50 and u16s[k] < 0xFFFF:
								on_set[u16s[k]] = true
						for k in range(8, mini(16, u16_cnt)):
							if u16s[k] >= 50 and u16s[k] < 0xFFFF:
								off_set[u16s[k]] = true
								link_set[u16s[k]] = true
						var on_links: Array = on_set.keys()
						on_links.sort()
						var off_links: Array = off_set.keys()
						off_links.sort()
						if pb.size() >= 34:
							var sel: int = pb[32]
							var strength: int = pb[33]
							var kind := "shadow_0"
							if sel == 1: kind = "poison_0"
							elif sel == 2: kind = "slow_0"
							elif sel == 3: kind = "mist_0"
							fse_extra = {
								"fse_selector": sel,
								"fse_strength": strength,
								"fse_kind": kind,
								"activate_links": on_links,
								"deactivate_links": off_links,
							}

				var links: Array = link_set.keys()
				links.sort()
				var entry: Dictionary = {
					"index": rec_idx,
					"group": g,
					"type_id": type_id,
					"sub_id": sub_id,
					"sub_raw": sub_raw,
					"x": snappedf(float(x_fx) / 4096.0, 0.001),
					"y": snappedf(float(y_fx) / 4096.0, 0.001),
					"z": snappedf(float(z_fx) / 4096.0, 0.001),
					"rot": snappedf(float(rot_u16) * TAU / 65536.0, 0.0001),
					"links": links,
					"params_u16": params_u16,
				}
				if not fse_extra.is_empty():
					entry.merge(fse_extra, true)
				g_list.append(entry)
				if g == 0:
					flat_objects.append(entry)
		groups.append(g_list)
		group_sizes.append(g_list.size())
	return {"group_sizes": group_sizes, "groups": groups, "objects": flat_objects}


static func parse_deploy_rel(raw: PackedByteArray, mode: String, stem: String) -> Dictionary:
	var d := parse_dsif(raw)
	if d.is_empty():
		return {}
	var b: PackedByteArray = d["raw"]
	var doff: int = int(d["data_off"])
	var roff: int = int(d["root_off"])
	if roff + 8 > b.size():
		return {}
	var arr_rel: int = b.decode_u32(roff)
	var zone_cnt: int = b.decode_u32(roff + 4)
	var zones: Array = []
	var base: int = doff + arr_rel
	for zi in range(mini(zone_cnt, 16)):
		var zoff: int = base + zi * 112
		if zoff + 96 > roff:
			break
		var slots: Array = []
		var radii: Array = []
		for si in range(8):
			var vx: int = b.decode_s32(zoff + si * 12)
			var vz: int = b.decode_s32(zoff + si * 12 + 4)
			var vr: int = b.decode_s32(zoff + si * 12 + 8)
			slots.append([snappedf(float(vx) / 4096.0, 0.001), snappedf(float(vz) / 4096.0, 0.001)])
			radii.append(snappedf(float(vr) / 4096.0, 0.001))
		zones.append({"slots": slots, "radii": radii})
	var flat_points: Array = zones[0]["slots"] if not zones.is_empty() else []
	return {
		"room": stem,
		"mode": mode,
		"waves": zones.size(),
		"spawn_points": flat_points,
		"zones": zones,
	}


static func _ascii_cstr(buf: PackedByteArray) -> String:
	var idx := buf.find(0)
	if idx >= 0:
		buf = buf.slice(0, idx)
	return _ascii_raw(buf)


static func _ascii_raw(buf: PackedByteArray) -> String:
	var clean := PackedByteArray()
	clean.resize(buf.size())
	for i in range(buf.size()):
		var b: int = buf[i]
		clean[i] = b if (b >= 0x20 and b < 0x7F) or b == 0x09 or b == 0x0A or b == 0x0D else 0x3F
	return clean.get_string_from_ascii()


static func _clean_utf8(buf: PackedByteArray) -> String:
	var clean := PackedByteArray()
	var i := 0
	var n := buf.size()
	while i < n:
		var b0: int = buf[i]
		if b0 < 0x20:
			if b0 == 0x09 or b0 == 0x0A or b0 == 0x0D:
				clean.append(b0)
			i += 1
		elif b0 < 0x7F:
			clean.append(b0)
			i += 1
		elif b0 == 0x7F:
			i += 1
		elif b0 >= 0xC2 and b0 <= 0xDF and i + 1 < n and (buf[i + 1] & 0xC0) == 0x80:
			clean.append(b0)
			clean.append(buf[i + 1])
			i += 2
		elif b0 >= 0xE0 and b0 <= 0xEF and i + 2 < n:
			var b1: int = buf[i + 1]
			var b2: int = buf[i + 2]
			if (b1 & 0xC0) == 0x80 and (b2 & 0xC0) == 0x80 and not (b0 == 0xE0 and b1 < 0xA0) and not (b0 == 0xED and b1 >= 0xA0):
				clean.append(b0)
				clean.append(b1)
				clean.append(b2)
				i += 3
			else:
				clean.append(0xEF); clean.append(0xBF); clean.append(0xBD)
				i += 1
		elif b0 >= 0xF0 and b0 <= 0xF4 and i + 3 < n:
			var b1: int = buf[i + 1]
			var b2: int = buf[i + 2]
			var b3: int = buf[i + 3]
			if (b1 & 0xC0) == 0x80 and (b2 & 0xC0) == 0x80 and (b3 & 0xC0) == 0x80 and not (b0 == 0xF0 and b1 < 0x90) and not (b0 == 0xF4 and b1 > 0x8F):
				clean.append(b0)
				clean.append(b1)
				clean.append(b2)
				clean.append(b3)
				i += 4
			else:
				clean.append(0xEF); clean.append(0xBF); clean.append(0xBD)
				i += 1
		else:
			clean.append(0xEF); clean.append(0xBF); clean.append(0xBD)
			i += 1
	return clean.get_string_from_utf8()


static func _find_bytes(haystack: PackedByteArray, needle: PackedByteArray) -> int:
	var nlen: int = needle.size()
	var limit: int = haystack.size() - nlen + 1
	if nlen == 0 or limit <= 0:
		return -1
	var first: int = needle[0]
	for i in range(limit):
		if haystack[i] == first:
			var ok := true
			for j in range(1, nlen):
				if haystack[i + j] != needle[j]:
					ok = false
					break
			if ok:
				return i
	return -1


static func _magic_eq(buf: PackedByteArray, off: int, expected: String) -> bool:
	var n: int = expected.length()
	if off < 0 or off + n > buf.size():
		return false
	for i in range(n):
		if buf[off + i] != expected.unicode_at(i):
			return false
	return true
