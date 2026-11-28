class_name PSZNsbmdBuilder
extends RefCounted
## Pure-GDScript Nintendo DS NITRO G3D (NSBMD + NSBTX + NSBCA) -> Godot 4 Node3D & AnimationLibrary builder.
## Ports GX display lists, SBC hierarchy, EVP0 weighted skinning, reflected-bone canonicalization,
## 2x mirror tile baking, and JNT0 skeletal animation decoding directly in memory without GLTF serialization.

const _FormatsScript := preload("res://scripts/rom_import/psz_rom_formats.gd")

const GX_PARAM_COUNT := {
	0x00: 0, 0x10: 1, 0x11: 0, 0x12: 1, 0x13: 1, 0x14: 1,
	0x15: 0, 0x16: 16, 0x17: 12, 0x18: 16, 0x19: 12, 0x1A: 9,
	0x1B: 3, 0x1C: 3,
	0x20: 1, 0x21: 1, 0x22: 1, 0x23: 2, 0x24: 1, 0x25: 1,
	0x26: 1, 0x27: 1, 0x28: 1, 0x29: 1, 0x2A: 1, 0x2B: 1,
	0x30: 1, 0x31: 1, 0x32: 1, 0x33: 1, 0x34: 32,
	0x40: 1, 0x41: 0,
	0x50: 1, 0x60: 1, 0x70: 3, 0x71: 2, 0x72: 1,
}

const WEAPON_STEMS := {
	"unarmed": "00_common",
	"saber": "01_saver",
	"sword": "02_sword",
	"dagger": "03_dagger",
	"spear": "04_spear",
	"claw": "05_claw",
	"shield": "06_shield",
	"double_saber": "07_d_saver",
	"handgun": "08_handgun",
	"rifle": "09_a_rifle",
	"gunblade": "10_shotgun",
	"mech_gun": "11_machinegun",
	"bazooka": "12_grenade",
	"laser_cannon": "13_l_cannon",
	"rod": "14_rod",
	"wand": "15_wand",
	"slicer": "16_slicer",
}

const COMBAT_SLOTS := [
	[0, "wait", true],
	[2, "run", true],
	[3, "esc_f", false],
	[4, "chg", false],
	[5, "guard", false],
	[6, "guard_hit", false],
	[7, "dam_n", false],
	[8, "dam_h", false],
	[9, "down", false],
	[10, "rise", false],
	[11, "die", false],
	[14, "atk1", false],
	[15, "atk2", false],
	[16, "atk3", false],
	[17, "pa1", false],
	[18, "tec", false],
	[19, "pb", false],
]

const BOSS_EFFECT_NARC_MAP := {
	"o0b_dradmg": "enemy/boss_dragon.narc",
	"ef_e_m_br": "enemy/boss_dragon.narc",
	"ef_e_m_kaze": "enemy/boss_dragon.narc",
	"o0c_bsef01": "enemy/boss_robot.narc",
	"floor_red": "enemy/boss_robot_cmb.narc",
	"floor_orange": "enemy/boss_robot_cmb.narc",
	"floor_yellow": "enemy/boss_robot_cmb.narc",
	"floor_blue": "enemy/boss_robot_cmb.narc",
	"floor_lazer": "enemy/boss_robot_cmb.narc",
	"s07z_obj": "enemy/boss_mother.narc",
	"ef_e_d_bit": "enemy/boss_darkfalz.narc",
	"ef_e_d_bhole": "enemy/boss_darkfalz.narc",
	"ef_e_d_spread": "enemy/boss_darkfalz.narc",
	"ef_e_d_emit": "enemy/boss_darkfalz.narc",
}

static var _archive_cache: Dictionary = {}  # nitro_path -> Dictionary(name -> PackedByteArray)
static var _player_bones_cache: Dictionary = {}  # names + bones


static func clear_caches() -> void:
	_archive_cache.clear()
	_player_bones_cache.clear()


static func _get_zarc_map(rom, nitro_path: String) -> Dictionary:
	if _archive_cache.has(nitro_path):
		return _archive_cache[nitro_path] as Dictionary
	var raw: PackedByteArray = rom.read_file(nitro_path)
	if raw.is_empty():
		return {}
	var ents: Array[Dictionary] = _FormatsScript.parse_zarc(raw)
	var out: Dictionary = {}
	for ent in ents:
		out[str(ent["name"])] = ent["data"]
	_archive_cache[nitro_path] = out
	return out


static func _get_narc_entries(rom, nitro_path: String) -> Array[Dictionary]:
	if _archive_cache.has(nitro_path):
		return _archive_cache[nitro_path] as Array[Dictionary]
	var raw: PackedByteArray = rom.read_file(nitro_path)
	if raw.is_empty():
		return []
	var ents: Array[Dictionary] = _FormatsScript.parse_narc(raw)
	if nitro_path.begins_with("item/") or nitro_path.begins_with("object/special/"):
		_archive_cache[nitro_path] = ents
	return ents


# =============================================================================
# 1. Res Path -> NitroFS ROM Model & Animation Resolution
# =============================================================================

static func build_scene_for_res_path(rom, res_path: String) -> Node3D:
	if rom == null or not rom.is_open():
		return null
	var p := res_path
	var stem := p.get_file().get_basename()

	if p == "res://assets/models/title/dstitle.glb":
		var bmd: PackedByteArray = rom.read_file("titleseq/titletop/model/dstitle.nsbmd")
		var btx: PackedByteArray = rom.read_file("titleseq/titletop/model/dstitle.nsbtx")
		return _build_first_model(bmd, btx, {}, {}, {}, false, "dstitle")

	if p.begins_with("res://assets/stages/"):
		var rel := p.trim_prefix("res://assets/stages/").replace(".glb", "")
		var narc_path := "scene/" + rel + ".narc"
		var btx_path := "scene/" + rel + ".nsbtx"
		var ents := _get_narc_entries(rom, narc_path)
		var bmd := _find_first_bmd(ents)
		if bmd.is_empty():
			return null
		var btx: PackedByteArray = rom.read_file(btx_path)
		return _build_first_model(bmd, btx, {}, {}, {}, false, stem)

	if p.begins_with("res://assets/players/"):
		var pm := _get_zarc_map(rom, "player/player_model.zarc")
		var bmd: PackedByteArray = pm.get(stem + ".nsbmd", PackedByteArray())
		if bmd.is_empty():
			return null
		var parts := stem.split("_")
		var code: String = parts[1] if parts.size() >= 2 else "000"
		var tmap := _get_zarc_map(rom, "player/player_%s_tex.zarc" % code)
		var btx: PackedByteArray = tmap.get("pc_%s_000.nsbtx" % code, PackedByteArray())
		if btx.is_empty() and not tmap.is_empty():
			btx = tmap[tmap.keys()[0]]
		return _build_first_model(bmd, btx, {}, {}, {}, true, stem)

	if p.begins_with("res://assets/weapons/"):
		var wmap := _get_zarc_map(rom, "item/weapon.zarc")
		var bmd: PackedByteArray = wmap.get(stem + ".nsbmd", PackedByteArray())
		if bmd.is_empty():
			return null
		var btx: PackedByteArray = wmap.get(stem + ".nsbtx", PackedByteArray())
		if btx.is_empty():
			var base_parts := stem.split("_")
			if base_parts.size() >= 2:
				var pref: String = "_".join(base_parts.slice(0, maxi(1, base_parts.size() - 2)))
				for k in wmap.keys():
					var ks := str(k)
					if ks.ends_with(".nsbtx") and ks.begins_with(pref):
						btx = wmap[ks]
						break
		return _build_first_model(bmd, btx, {}, {}, {}, false, stem)

	if p.begins_with("res://assets/enemies/"):
		return _build_enemy_model(rom, stem)

	if p.begins_with("res://assets/effects/boss/"):
		var narc_path: String = str(BOSS_EFFECT_NARC_MAP.get(stem, "enemy/boss_octopus.narc"))
		var bmd_name := stem + ".nsbmd"
		var ents := _get_narc_entries(rom, narc_path)
		var merged := _collect_narc_textures(ents)
		var bmd := _find_named_entry(ents, bmd_name)
		if bmd.is_empty() and stem == "ef_e_w_shibuki":
			bmd = _find_named_entry(ents, "ef_e_w_sbk.nsbmd")
		if bmd.is_empty():
			return null
		return _build_first_model(bmd, PackedByteArray(), merged["ts"], merged["ps"], merged["po"], false, stem)

	if p.begins_with("res://assets/objects/traps/"):
		var ents := _get_narc_entries(rom, "item/effect_dat.narc")
		var tents := _get_narc_entries(rom, "item/effect_tex.narc")
		var merged := _collect_narc_textures(tents)
		var bmd := _find_named_entry(ents, stem + ".nsbmd")
		return _build_first_model(bmd, PackedByteArray(), merged["ts"], merged["ps"], merged["po"], false, stem)

	if p.begins_with("res://assets/objects/"):
		var parts := p.trim_prefix("res://assets/objects/").split("/")
		if parts.size() >= 2:
			var pref: String = parts[0]
			var narc_dir: String = "special" if pref.begins_with("special_") else pref.substr(1, 2)
			var mdl_ents := _get_narc_entries(rom, "object/%s/%s_mdl.narc" % [narc_dir, pref])
			var tex_ents := _get_narc_entries(rom, "object/%s/%s_tex.narc" % [narc_dir, pref])
			var merged := _collect_narc_textures(tex_ents)
			var bmd := _find_named_entry(mdl_ents, stem + ".imd.nsbmd")
			if bmd.is_empty():
				bmd = _find_named_entry(mdl_ents, stem + ".nsbmd")
			if bmd.is_empty():
				return null
			var ms := decode_nsbmd(bmd, PackedByteArray(), merged["ts"], merged["ps"], merged["po"])
			if ms.is_empty() or (ms[0]["primitives"] as Array).is_empty():
				return null
			var m0: Dictionary = ms[0]
			var is_rigged: bool = (m0["bones"] as Array).size() > 1
			return build_node_from_model(m0, is_rigged, stem)

	if p.begins_with("res://assets/models/pb/"):
		var ents := _get_narc_entries(rom, "player/%s.narc" % stem)
		return _build_first_model(_find_first_bmd(ents), PackedByteArray(), {}, {}, {}, true, stem)

	if p.begins_with("res://assets/models/ending/"):
		var bmd: PackedByteArray = rom.read_file("ending/model/%s.nsbmd" % stem)
		var btx: PackedByteArray = rom.read_file("ending/model/%s.nsbtx" % stem)
		return _build_first_model(bmd, btx, {}, {}, {}, false, stem)

	if p.begins_with("res://assets/models/effects/fse/"):
		var ents := _get_narc_entries(rom, "scene/fse/%s.narc" % stem)
		var btx: PackedByteArray = rom.read_file("scene/fse/%s.nsbtx" % stem)
		return _build_first_model(_find_first_bmd(ents), btx, {}, {}, {}, false, stem)

	if p.begins_with("res://assets/models/effects/global/"):
		return _build_effect_from_pack(rom, "item/global_dat.narc", "item/global_tex.narc", stem)

	if p.begins_with("res://assets/models/effects/middle/"):
		return _build_effect_from_pack(rom, "item/middle_dat.narc", "item/middle_tex.narc", stem)

	if p.begins_with("res://assets/models/effects/"):
		var n := _build_effect_from_pack(rom, "item/effect_dat.narc", "item/effect_tex.narc", stem)
		if n != null:
			return n
		return _build_effect_from_pack(rom, "item/global_dat.narc", "item/global_tex.narc", stem)

	return null


static func build_anim_library_for_res_path(rom, res_path: String) -> AnimationLibrary:
	if rom == null or not rom.is_open():
		return null
	var p := res_path
	var pb := _get_canonical_player_bones(rom)
	var pnames: PackedStringArray = pb["names"]

	if p == "res://data/animations/chara_create_anims.tres":
		var clips: Array = []
		var ents: Array[Dictionary] = _FormatsScript.parse_zarc(rom.read_file("titleseq/chara_create/chara_create_motion.zarc"))
		for ent in ents:
			var raw: PackedByteArray = ent["data"]
			if _FormatsScript._magic_eq(raw, 0, "BCA0"):
				var cname := str(ent["name"]).replace(".nsbca", "")
				for c in decode_nsbca(raw):
					clips.append({"name": cname, "clip": c, "loop": true})
		return build_animation_library(clips, pnames)

	if p == "res://data/animations/player_common_anims.tres":
		var clips: Array = []
		var packs := [
			["player/00_common_w.narc", "common"],
			["player/01_saver_m_pa00.narc", "saber"],
			["player/08_handgun_m_pa00.narc", "handgun"],
			["player/14_rod_m_pa00.narc", "rod"],
		]
		for item in packs:
			var ents := _get_narc_entries(rom, str(item[0]))
			for idx in range(ents.size()):
				var fb: PackedByteArray = ents[idx]["data"]
				if _FormatsScript._magic_eq(fb, 0, "BCA0"):
					for c in decode_nsbca(fb):
						clips.append({"name": "%s_%02d" % [str(item[1]), idx], "clip": c, "loop": true})
		return build_animation_library(clips, pnames)

	if p.begins_with("res://data/animations/player/city_"):
		var grp := p.get_file().get_basename().trim_prefix("city_")
		var c_narc := _get_narc_entries(rom, "player/99_city_%s.narc" % grp)
		var u_narc := _get_narc_entries(rom, "player/00_common_%s_pa00.narc" % grp)
		var clips: Array = []
		for spec in [
			[0, "wait", true],
			[2, "run", true],
			[5, "emote_yes", false],
			[6, "emote_no", false],
			[7, "emote_hello", false],
			[8, "emote_dance", false],
		]:
			var c := _decode_narc_slot(c_narc, int(spec[0]))
			if not c.is_empty():
				clips.append({"name": str(spec[1]), "clip": c, "loop": bool(spec[2])})
		var esc := _decode_narc_slot(u_narc, 3)
		if not esc.is_empty():
			clips.append({"name": "esc_f", "clip": esc, "loop": false})
		return build_animation_library(clips, pnames)

	if p.begins_with("res://data/animations/weapons/"):
		var rel := p.trim_prefix("res://data/animations/weapons/")
		var parts := rel.split("/")
		if parts.size() == 2:
			var grp: String = parts[0]
			var cat: String = parts[1].get_basename()
			var stem: String = str(WEAPON_STEMS.get(cat, ""))
			if stem.is_empty():
				return null
			var ents := _get_narc_entries(rom, "player/%s_%s_pa00.narc" % [stem, grp])
			if ents.is_empty():
				return null
			var clips: Array = []
			for spec in COMBAT_SLOTS:
				var c := _decode_narc_slot(ents, int(spec[0]))
				if not c.is_empty():
					clips.append({"name": str(spec[1]), "clip": c, "loop": bool(spec[2])})
			for pa_pair in [[1, "pa2"], [2, "pa3"]]:
				var extra_ents := _get_narc_entries(rom, "player/%s_%s_pa%02d.narc" % [stem, grp, int(pa_pair[0])])
				var c_extra := _decode_narc_slot(extra_ents, 17)
				if not c_extra.is_empty():
					clips.append({"name": str(pa_pair[1]), "clip": c_extra, "loop": false})
			return build_animation_library(clips, pnames)
		elif parts.size() == 1:
			var cat: String = parts[0].get_basename()
			var stem: String = str(WEAPON_STEMS.get(cat, ""))
			if stem.is_empty():
				return null
			var ents := _get_narc_entries(rom, "player/%s_m_pa00.narc" % stem)
			var clips: Array = []
			for idx in range(ents.size()):
				var fb: PackedByteArray = ents[idx]["data"]
				if _FormatsScript._magic_eq(fb, 0, "BCA0"):
					for c in decode_nsbca(fb):
						clips.append({"name": "%s_%02d" % [cat, idx], "clip": c, "loop": true})
			return build_animation_library(clips, pnames)

	if p.begins_with("res://data/animations/pb/"):
		var stem := p.get_file().get_basename()
		var ents := _get_narc_entries(rom, "player/%s.narc" % stem)
		var bmd := _find_first_bmd(ents)
		if bmd.is_empty():
			return null
		var ms := decode_nsbmd(bmd)
		if ms.is_empty():
			return null
		var bnames := _bone_names(ms[0]["bones"])
		var clips: Array = []
		for idx in range(ents.size()):
			var fb: PackedByteArray = ents[idx]["data"]
			if _FormatsScript._magic_eq(fb, 0, "BCA0"):
				for c in decode_nsbca(fb):
					clips.append({"name": "%s_%02d" % [stem, idx], "clip": c, "loop": true})
		return build_animation_library(clips, bnames)

	if p.begins_with("res://data/animations/npcs/"):
		return _build_npc_anim_library(rom, p.get_file().get_basename())

	if p.begins_with("res://data/animations/enemies/"):
		return _build_enemy_anim_library(rom, p.get_file().get_basename())

	return null


static func _build_enemy_model(rom, stem: String) -> Node3D:
	if stem == "boss_dragon_horn":
		var ents := _get_narc_entries(rom, "enemy/boss_dragon.narc")
		var merged := _collect_narc_textures(ents)
		return _build_first_model(_find_named_entry(ents, "z_001_horn.nsbmd"), PackedByteArray(), merged["ts"], merged["ps"], merged["po"], true, stem)
	if stem == "boss_octopus_st" or stem == "boss_octopus_tt" or stem == "o0b_kaeru":
		var ents := _get_narc_entries(rom, "enemy/boss_octopus.narc")
		var merged := _collect_narc_textures(ents)
		var target := "o0b_kaeru.nsbmd" if stem == "o0b_kaeru" else ("z_002_st.nsbmd" if stem == "boss_octopus_st" else "z_002_tt.nsbmd")
		return _build_first_model(_find_named_entry(ents, target), PackedByteArray(), merged["ts"], merged["ps"], merged["po"], stem != "o0b_kaeru", stem)
	if stem == "boss_robot_chaos" or stem == "boss_robot_mobius":
		var ents := _get_narc_entries(rom, "enemy/boss_robot.narc")
		var merged := _collect_narc_textures(ents)
		var target := "z_003n.nsbmd" if stem == "boss_robot_chaos" else "z_003u.nsbmd"
		return _build_first_model(_find_named_entry(ents, target), PackedByteArray(), merged["ts"], merged["ps"], merged["po"], true, stem)
	if stem == "boss_mother_kao_a" or stem == "boss_mother_kao_b":
		var ents := _get_narc_entries(rom, "enemy/boss_mother.narc")
		var merged := _collect_narc_textures(ents)
		var target := "z_004_kao_a.nsbmd" if stem == "boss_mother_kao_a" else "z_004_kao_b.nsbmd"
		return _build_first_model(_find_named_entry(ents, target), PackedByteArray(), merged["ts"], merged["ps"], merged["po"], true, stem)
	if stem.begins_with("boss_mother_piece_"):
		var sfx := stem.substr(stem.length() - 1, 1)
		var ents := _get_narc_entries(rom, "enemy/boss_mother_piece.narc")
		var merged := _collect_narc_textures(ents)
		return _build_first_model(_find_named_entry(ents, "z_004_koma_%s.nsbmd" % sfx), PackedByteArray(), merged["ts"], merged["ps"], merged["po"], true, stem)

	var ents := _get_narc_entries(rom, "enemy/%s.narc" % stem)
	if ents.is_empty():
		return null
	var merged := _collect_narc_textures(ents)
	var bmd := _pick_largest_bmd(ents)
	if bmd.is_empty():
		return null
	return _build_first_model(bmd, PackedByteArray(), merged["ts"], merged["ps"], merged["po"], true, stem)


static func _build_npc_anim_library(rom, stem: String) -> AnimationLibrary:
	for pref in ["special_c1", "special_c2", "special_c4", "special_r1", "special_r3"]:
		var ents := _get_narc_entries(rom, "object/special/%s_mdl.narc" % pref)
		var bca := _find_named_entry(ents, stem + ".ica.nsbca")
		if bca.is_empty():
			bca = _find_named_entry(ents, stem + ".nsbca")
		if bca.is_empty():
			continue
		var bmd := _find_named_entry(ents, stem + "_0.imd.nsbmd")
		if bmd.is_empty():
			bmd = _find_named_entry(ents, stem + "_0.nsbmd")
		if bmd.is_empty():
			bmd = _find_named_entry(ents, stem + ".imd.nsbmd")
		if bmd.is_empty():
			bmd = _find_named_entry(ents, stem + ".nsbmd")
		var raw_bones: Array = []
		var bnames := PackedStringArray()
		if not bmd.is_empty():
			var ms := decode_nsbmd(bmd)
			if not ms.is_empty():
				raw_bones = ms[0]["bones"]
				bnames = _bone_names(raw_bones)
		var clips: Array = []
		for c in decode_nsbca(bca):
			clips.append({"name": stem, "clip": c, "loop": true})
		return build_animation_library(clips, bnames, raw_bones)
	return null


static func _build_enemy_anim_library(rom, stem: String) -> AnimationLibrary:
	if stem == "boss_octopus_st" or stem == "boss_octopus_tt":
		var ents := _get_narc_entries(rom, "enemy/boss_octopus.narc")
		var bmd_nm := "z_002_st.nsbmd" if stem == "boss_octopus_st" else "z_002_tt.nsbmd"
		var bca_pref := "z_002_st" if stem == "boss_octopus_st" else "z_002_tt"
		var ms := decode_nsbmd(_find_named_entry(ents, bmd_nm))
		if ms.is_empty():
			return null
		var raw_bones: Array = ms[0]["bones"]
		var clips: Array = []
		for ent in ents:
			var fb: PackedByteArray = ent["data"]
			var fn := str(ent["name"])
			if _FormatsScript._magic_eq(fb, 0, "BCA0") and fn.begins_with(bca_pref):
				for c in decode_nsbca(fb):
					clips.append({"name": fn.replace(".nsbca", ""), "clip": c, "loop": true})
		return build_animation_library(clips, _bone_names(raw_bones), raw_bones)

	if stem == "boss_robot_chaos" or stem == "boss_robot_mobius":
		var ents := _get_narc_entries(rom, "enemy/boss_robot.narc")
		var bmd_nm := "z_003n.nsbmd" if stem == "boss_robot_chaos" else "z_003u.nsbmd"
		var ms := decode_nsbmd(_find_named_entry(ents, bmd_nm))
		if ms.is_empty():
			return null
		var raw_bones: Array = ms[0]["bones"]
		var clips: Array = []
		for ent in ents:
			var fb: PackedByteArray = ent["data"]
			var fn := str(ent["name"])
			if _FormatsScript._magic_eq(fb, 0, "BCA0") and not fn.begins_with("ef_"):
				for c in decode_nsbca(fb):
					var max_nid: int = _max_track_node_id(c["tracks"])
					if max_nid < raw_bones.size():
						clips.append({"name": fn.replace(".nsbca", ""), "clip": c, "loop": true})
		return build_animation_library(clips, _bone_names(raw_bones), raw_bones)

	if stem.begins_with("boss_mother_piece_"):
		var sfx := stem.substr(stem.length() - 1, 1)
		var ents := _get_narc_entries(rom, "enemy/boss_mother_piece.narc")
		var ms := decode_nsbmd(_find_named_entry(ents, "z_004_koma_%s.nsbmd" % sfx))
		if ms.is_empty():
			return null
		var raw_bones: Array = ms[0]["bones"]
		var clips: Array = []
		for ent in ents:
			var fb: PackedByteArray = ent["data"]
			var fn := str(ent["name"])
			if _FormatsScript._magic_eq(fb, 0, "BCA0") and not fn.begins_with("ef_"):
				for c in decode_nsbca(fb):
					var max_nid: int = _max_track_node_id(c["tracks"])
					if max_nid < raw_bones.size():
						clips.append({"name": fn.replace(".nsbca", ""), "clip": c, "loop": true})
		return build_animation_library(clips, _bone_names(raw_bones), raw_bones)

	var ents := _get_narc_entries(rom, "enemy/%s.narc" % stem)
	var bmd := _pick_largest_bmd(ents)
	if bmd.is_empty():
		return null
	var ms := decode_nsbmd(bmd)
	if ms.is_empty() or (ms[0]["bones"] as Array).is_empty():
		return null
	var raw_bones: Array = ms[0]["bones"]
	var ebones := _bone_names(raw_bones)
	var min_nodes: int = maxi(1, ebones.size() - 1)
	var clips: Array = []
	for ent in ents:
		var fb: PackedByteArray = ent["data"]
		var fn := str(ent["name"])
		if not _FormatsScript._magic_eq(fb, 0, "BCA0"):
			continue
		if fn.begins_with("ef_") or fn.begins_with("ff_") or fn.begins_with("floor_") or "dummy" in fn.to_lower():
			continue
		for c in decode_nsbca(fb):
			var cn: int = int(c.get("nodes", 0))
			if cn >= min_nodes and cn <= ebones.size():
				clips.append({"name": fn.replace(".nsbca", ""), "clip": c, "loop": true})
	return build_animation_library(clips, ebones, raw_bones)


static func _build_effect_from_pack(rom, dat_narc: String, tex_narc: String, stem: String) -> Node3D:
	var dat_ents := _get_narc_entries(rom, dat_narc)
	var tex_ents := _get_narc_entries(rom, tex_narc)
	var bmd := _find_named_entry(dat_ents, stem + ".nsbmd")
	if bmd.is_empty():
		return null
	var merged := _collect_narc_textures(tex_ents)
	var ms := decode_nsbmd(bmd, PackedByteArray(), merged["ts"], merged["ps"], merged["po"])
	if ms.is_empty() or (ms[0]["primitives"] as Array).is_empty():
		return null
	return build_node_from_model(ms[0], bool(ms[0].get("skinned", false)), stem)


static func _build_first_model(
	bmd: PackedByteArray,
	ext_btx: PackedByteArray,
	ext_ts: Dictionary,
	ext_ps: Dictionary,
	ext_po: Dictionary,
	skinned: bool,
	model_name: String,
) -> Node3D:
	if bmd.is_empty():
		return null
	var ms := decode_nsbmd(bmd, ext_btx, ext_ts, ext_ps, ext_po)
	if ms.is_empty() or (ms[0]["primitives"] as Array).is_empty():
		return null
	return build_node_from_model(ms[0], skinned, model_name)


static func _collect_narc_textures(ents: Array[Dictionary]) -> Dictionary:
	var ts: Dictionary = {}
	var ps: Dictionary = {}
	var po: Dictionary = {}
	for ent in ents:
		var tb: PackedByteArray = ent["data"]
		if _FormatsScript._magic_eq(tb, 0, "BTX0"):
			var dec: Dictionary = _FormatsScript.decode_nsbtx(tb)
			ts.merge(dec["tex_specs"], true)
			ps.merge(dec["palettes"], true)
			po.merge(dec["pal_offsets"], true)
	return {"ts": ts, "ps": ps, "po": po}


static func _find_first_bmd(ents: Array[Dictionary]) -> PackedByteArray:
	for ent in ents:
		if _FormatsScript._magic_eq(ent["data"], 0, "BMD0"):
			return ent["data"]
	return PackedByteArray()


static func _pick_largest_bmd(ents: Array[Dictionary]) -> PackedByteArray:
	var best := PackedByteArray()
	for ent in ents:
		var b: PackedByteArray = ent["data"]
		var n := str(ent["name"])
		if _FormatsScript._magic_eq(b, 0, "BMD0") and not n.begins_with("ef_"):
			if b.size() > best.size():
				best = b
	if best.is_empty():
		for ent in ents:
			var b: PackedByteArray = ent["data"]
			if _FormatsScript._magic_eq(b, 0, "BMD0") and b.size() > best.size():
				best = b
	return best


static func _find_named_entry(ents: Array[Dictionary], target_name: String) -> PackedByteArray:
	for ent in ents:
		if str(ent["name"]) == target_name:
			return ent["data"]
	return PackedByteArray()


static func _get_canonical_player_bones(rom) -> Dictionary:
	if not _player_bones_cache.is_empty():
		return _player_bones_cache
	var pm := _get_zarc_map(rom, "player/player_model.zarc")
	var bmd: PackedByteArray = pm.get("pc_000_000.nsbmd", PackedByteArray())
	if bmd.is_empty() and not pm.is_empty():
		bmd = pm[pm.keys()[0]]
	var names := PackedStringArray()
	var bones: Array = []
	if not bmd.is_empty():
		var ms := decode_nsbmd(bmd)
		if not ms.is_empty():
			bones = ms[0]["bones"]
			names = _bone_names(bones)
	_player_bones_cache = {"names": names, "bones": bones}
	return _player_bones_cache


static func _bone_names(bones: Array) -> PackedStringArray:
	var arr := PackedStringArray()
	arr.resize(bones.size())
	for i in range(bones.size()):
		arr[i] = str(bones[i].get("name", "bone_%d" % i))
	return arr


static func _max_track_node_id(tracks: Dictionary) -> int:
	var mx: int = 0
	for nid in tracks.keys():
		mx = maxi(mx, int(nid))
	return mx


static func _decode_narc_slot(ents: Array[Dictionary], slot: int) -> Dictionary:
	if slot < 0 or slot >= ents.size():
		return {}
	var fb: PackedByteArray = ents[slot]["data"]
	if not _FormatsScript._magic_eq(fb, 0, "BCA0"):
		return {}
	var cs := decode_nsbca(fb)
	return cs[0] if not cs.is_empty() else {}


# =============================================================================
# 2. NSBMD Decoder + GX3D Display List + SBC Matrix Stack
# =============================================================================

static func decode_nsbmd(
	bmd_data: PackedByteArray,
	ext_nsbtx: PackedByteArray = PackedByteArray(),
	ext_tex_specs: Dictionary = {},
	ext_palettes: Dictionary = {},
	ext_pal_offs: Dictionary = {},
) -> Array[Dictionary]:
	var dec: PackedByteArray = _FormatsScript.decompress_zpr(bmd_data)
	if dec.size() < 20 or not _FormatsScript._magic_eq(dec, 0, "BMD0"):
		return []
	var nblk: int = dec.decode_u16(14)
	var mdl0_off: int = -1
	var tex0_off: int = -1
	for i in range(nblk):
		var boff: int = dec.decode_u32(16 + i * 4)
		if _FormatsScript._magic_eq(dec, boff, "MDL0"):
			mdl0_off = boff
		elif _FormatsScript._magic_eq(dec, boff, "TEX0"):
			tex0_off = boff
	if mdl0_off < 0:
		return []

	var tex_specs: Dictionary = {}
	var palettes: Dictionary = {}
	var pal_offs: Dictionary = {}
	if tex0_off >= 0:
		var tblk: Dictionary = _FormatsScript.decode_tex0_block(dec, tex0_off)
		tex_specs.merge(tblk["tex_specs"], true)
		palettes.merge(tblk["palettes"], true)
		pal_offs.merge(tblk["pal_offsets"], true)
	if not ext_nsbtx.is_empty():
		var eblk: Dictionary = _FormatsScript.decode_nsbtx(ext_nsbtx)
		tex_specs.merge(eblk["tex_specs"], true)
		palettes.merge(eblk["palettes"], true)
		pal_offs.merge(eblk["pal_offsets"], true)
	if not ext_tex_specs.is_empty():
		tex_specs.merge(ext_tex_specs, true)
	if not ext_palettes.is_empty():
		palettes.merge(ext_palettes, true)
	if not ext_pal_offs.is_empty():
		pal_offs.merge(ext_pal_offs, true)

	var model_dict: Array[Dictionary] = _FormatsScript.read_nitro_dict(dec, mdl0_off + 8)
	var models_out: Array[Dictionary] = []

	for ment in model_dict:
		var mname: String = ment["name"]
		var mval: PackedByteArray = ment["val"]
		var moff: int = mdl0_off + mval.decode_u32(0)
		if moff + 64 > dec.size():
			continue
		var sbc_off: int = dec.decode_u32(moff + 4)
		var mat_off: int = dec.decode_u32(moff + 8)
		var shp_off: int = dec.decode_u32(moff + 12)
		var evp_off: int = dec.decode_u32(moff + 16)
		var tex_mtx_mode: int = dec[moff + 22]
		var pos_scale: float = float(dec.decode_s32(moff + 28)) / 4096.0
		if absf(pos_scale) < 1e-6:
			pos_scale = 1.0

		# Nodes (bones)
		var node_dict: Array[Dictionary] = _FormatsScript.read_nitro_dict(dec, moff + 64)
		var bones: Array = []
		for idx in range(node_dict.size()):
			var bname: String = node_dict[idx]["name"]
			var bval: PackedByteArray = node_dict[idx]["val"]
			var noff: int = moff + 64 + bval.decode_u32(0)
			var lm: Transform3D = _FormatsScript.decode_node_matrix(dec, noff)
			bones.append({"index": idx, "name": bname, "parent": -1, "local_matrix": lm})

		# Materials
		var mat_base: int = moff + mat_off
		var tex_to_mat_off: int = dec.decode_u16(mat_base)
		var pal_to_mat_off: int = dec.decode_u16(mat_base + 2)
		var mat_dict: Array[Dictionary] = _FormatsScript.read_nitro_dict(dec, mat_base + 4)
		var mat_tex_names: Dictionary = {}
		var mat_pal_names: Dictionary = {}
		if tex_to_mat_off != 0:
			for item in _FormatsScript.read_nitro_dict(dec, mat_base + tex_to_mat_off):
				var list_off: int = item["val"].decode_u16(0)
				var cnt: int = item["val"][2]
				for k in range(cnt):
					var mid_x: int = dec[mat_base + list_off + k]
					mat_tex_names[mid_x] = item["name"]
		if pal_to_mat_off != 0:
			for item in _FormatsScript.read_nitro_dict(dec, mat_base + pal_to_mat_off):
				var list_off: int = item["val"].decode_u16(0)
				var cnt: int = item["val"][2]
				for k in range(cnt):
					var mid_x: int = dec[mat_base + list_off + k]
					mat_pal_names[mid_x] = item["name"]

		var materials: Array = []
		var decoded_textures: Dictionary = {}
		for mid in range(mat_dict.size()):
			var mat_name: String = mat_dict[mid]["name"]
			var md_off: int = mat_base + mat_dict[mid]["val"].decode_u32(0)
			var dif_amb: int = dec.decode_u32(md_off + 4)
			var poly_attr: int = dec.decode_u32(md_off + 12)
			var tex_param: int = dec.decode_u32(md_off + 20)
			var flag: int = dec.decode_u16(md_off + 36)
			var orig_w: int = dec.decode_u16(md_off + 38)
			var orig_h: int = dec.decode_u16(md_off + 40)

			var alpha_5: int = (poly_attr >> 16) & 31
			var alpha: float = 1.0 if alpha_5 == 0 else (float(alpha_5) / 31.0)
			var double_sided: bool = true
			var repeat_s: bool = ((tex_param >> 16) & 1) != 0
			var repeat_t: bool = ((tex_param >> 17) & 1) != 0
			var flip_s: bool = ((tex_param >> 18) & 1) != 0
			var flip_t: bool = ((tex_param >> 19) & 1) != 0

			var use_tex_mtx: bool = (flag & 0x0001) != 0
			var uv_sx: float = 1.0
			var uv_sy: float = 1.0
			var uv_tx: float = 0.0
			var uv_ty: float = 0.0
			var tcur: int = md_off + 44
			if use_tex_mtx:
				if (flag & 0x0002) == 0:
					if tcur + 8 <= dec.size():
						uv_sx = float(dec.decode_s32(tcur)) / 4096.0
						uv_sy = float(dec.decode_s32(tcur + 4)) / 4096.0
					tcur += 8
				if (flag & 0x0004) == 0:
					tcur += 4
				if (flag & 0x0008) == 0:
					if tcur + 8 <= dec.size():
						uv_tx = float(dec.decode_s32(tcur)) / 4096.0
						uv_ty = float(dec.decode_s32(tcur + 4)) / 4096.0

			var tname: String = str(mat_tex_names.get(mid, ""))
			var pname: String = str(mat_pal_names.get(mid, ""))
			var tex_key := ""
			var tw: int = orig_w if orig_w > 0 else 64
			var th: int = orig_h if orig_h > 0 else 64
			if not tname.is_empty() and tex_specs.has(tname):
				var spec: Dictionary = tex_specs[tname]
				tw = int(spec["width"])
				th = int(spec["height"])
				tex_key = (tname + "__" + pname) if not pname.is_empty() else tname
				if not decoded_textures.has(tex_key):
					if int(spec["fmt"]) == 5:
						var poff: int = 0
						if pal_offs.has(pname):
							poff = int(pal_offs[pname])
						elif not pal_offs.is_empty():
							if pal_offs.has(tname):
								poff = int(pal_offs[tname])
							elif pal_offs.has(tname + "_pl"):
								poff = int(pal_offs[tname + "_pl"])
							else:
								poff = int(pal_offs[pal_offs.keys()[0]])
						decoded_textures[tex_key] = _FormatsScript.decode_ds_texture(spec, PackedInt32Array(), poff)
					else:
						var pal: PackedInt32Array = palettes.get(pname, PackedInt32Array())
						if pal.is_empty() and not palettes.is_empty():
							if palettes.has(tname):
								pal = palettes[tname]
							elif palettes.has(tname + "_pl"):
								pal = palettes[tname + "_pl"]
							else:
								pal = palettes[palettes.keys()[0]]
						decoded_textures[tex_key] = _FormatsScript.decode_ds_texture(spec, pal, 0)

			var dif_r: float = float((dif_amb >> 0) & 31) / 31.0
			var dif_g: float = float((dif_amb >> 5) & 31) / 31.0
			var dif_b: float = float((dif_amb >> 10) & 31) / 31.0
			var use_dif: bool = (dif_amb & 0x8000) != 0
			materials.append({
				"name": mat_name,
				"tex_name": tex_key,
				"tex_w": tw,
				"tex_h": th,
				"alpha": alpha,
				"double_sided": double_sided,
				"repeat_s": repeat_s,
				"repeat_t": repeat_t,
				"flip_s": flip_s,
				"flip_t": flip_t,
				"uv_scale": Vector2(uv_sx, uv_sy),
				"uv_trans": Vector2(uv_tx, uv_ty),
				"use_tex_mtx": use_tex_mtx,
				"tex_mtx_mode": tex_mtx_mode,
				"default_color": Color(dif_r, dif_g, dif_b, 1.0) if use_dif else Color.WHITE,
			})

		# Shapes
		var shp_base: int = moff + shp_off
		var shp_dict: Array[Dictionary] = _FormatsScript.read_nitro_dict(dec, shp_base)
		var shapes: Array[PackedByteArray] = []
		for item in shp_dict:
			var sd_off: int = shp_base + item["val"].decode_u32(0)
			var dl_off: int = dec.decode_u32(sd_off + 8)
			var dl_sz: int = dec.decode_u32(sd_off + 12)
			shapes.append(dec.slice(sd_off + dl_off, mini(dec.size(), sd_off + dl_off + dl_sz)))

		# Inverse bind matrices (EVP0)
		var inv_bind_mats: Array[Transform3D] = []
		if evp_off != 0 and moff + evp_off < dec.size():
			var evp_base: int = moff + evp_off
			for i in range(bones.size()):
				var eoff: int = evp_base + i * 48
				if eoff + 48 <= dec.size():
					var bx := Vector3(float(dec.decode_s32(eoff)) / 4096.0, float(dec.decode_s32(eoff + 4)) / 4096.0, float(dec.decode_s32(eoff + 8)) / 4096.0)
					var by := Vector3(float(dec.decode_s32(eoff + 12)) / 4096.0, float(dec.decode_s32(eoff + 16)) / 4096.0, float(dec.decode_s32(eoff + 20)) / 4096.0)
					var bz := Vector3(float(dec.decode_s32(eoff + 24)) / 4096.0, float(dec.decode_s32(eoff + 28)) / 4096.0, float(dec.decode_s32(eoff + 32)) / 4096.0)
					var org := Vector3(float(dec.decode_s32(eoff + 36)) / 4096.0, float(dec.decode_s32(eoff + 40)) / 4096.0, float(dec.decode_s32(eoff + 44)) / 4096.0)
					inv_bind_mats.append(Transform3D(Basis(bx, by, bz), org))

		# SBC bytecode execution
		var mtx_stack: Array[Transform3D] = []
		var mtx_joints: Array = []
		for _s in range(32):
			mtx_stack.append(Transform3D.IDENTITY)
			mtx_joints.append([[0, 1.0]])
		var cur_mtx := Transform3D.IDENTITY
		var cur_joint_list: Array = [[0, 1.0]]
		var cur_mat_id: int = 0
		var primitives: Array = []
		var used_skinning := false
		var node_world: Dictionary = {}

		var p: int = moff + sbc_off
		var sbc_end: int = mini(dec.size(), moff + mat_off) if mat_off > sbc_off else dec.size()
		while p < sbc_end:
			var cmd: int = dec[p]
			p += 1
			var op: int = cmd & 0x1F
			var opt: int = (cmd >> 5) & 7
			if op == 0x00:
				continue
			elif op == 0x01:
				break
			elif op == 0x02:
				p += 2
			elif op == 0x03:
				var slot: int = dec[p] & 31
				p += 1
				cur_mtx = mtx_stack[slot]
				cur_joint_list = (mtx_joints[slot] as Array).duplicate()
			elif op == 0x04:
				cur_mat_id = dec[p]
				p += 1
			elif op == 0x05:
				var sid: int = dec[p]
				p += 1
				if sid >= 0 and sid < shapes.size():
					var md: Dictionary = materials[cur_mat_id] if (cur_mat_id >= 0 and cur_mat_id < materials.size()) else {}
					var geom := _decode_gx_display_list(
						shapes[sid],
						pos_scale,
						int(md.get("tex_w", 64)),
						int(md.get("tex_h", 64)),
						mtx_stack,
						mtx_joints,
						cur_mtx,
						cur_joint_list,
						md.get("uv_scale", Vector2.ONE),
						md.get("uv_trans", Vector2.ZERO),
						int(md.get("tex_mtx_mode", 0)),
						bool(md.get("use_tex_mtx", false)),
						md.get("default_color", Color.WHITE)
					)
					if not (geom["indices"] as PackedInt32Array).is_empty():
						geom["mat_id"] = cur_mat_id
						primitives.append(geom)
			elif op == 0x06:
				var node_id: int = dec[p]
				var parent_id: int = dec[p + 1]
				p += 3
				var dest_idx: int = -1
				var src_idx: int = -1
				if opt == 1:
					dest_idx = dec[p] & 31
					p += 1
				elif opt == 2:
					src_idx = dec[p] & 31
					p += 1
				elif opt == 3:
					dest_idx = dec[p] & 31
					src_idx = dec[p + 1] & 31
					p += 2
				if src_idx >= 0:
					cur_mtx = mtx_stack[src_idx]
				elif node_world.has(parent_id) and parent_id != node_id:
					cur_mtx = node_world[parent_id]
				if node_id >= 0 and node_id < bones.size():
					if node_id != parent_id and parent_id < bones.size():
						bones[node_id]["parent"] = parent_id
					var lm: Transform3D = bones[node_id]["local_matrix"]
					var min_col: float = minf(lm.basis.x.length(), minf(lm.basis.y.length(), lm.basis.z.length()))
					if min_col < 1e-6:
						lm = Transform3D(Basis.IDENTITY, lm.origin)
						bones[node_id]["local_matrix"] = lm
					cur_mtx = cur_mtx * lm
					node_world[node_id] = cur_mtx
					cur_joint_list = [[node_id, 1.0]]
				if dest_idx >= 0:
					mtx_stack[dest_idx] = cur_mtx
					mtx_joints[dest_idx] = [[node_id, 1.0]]
			elif op == 0x07 or op == 0x08:
				p += 1
				if opt == 1 or opt == 2:
					p += 1
				elif opt == 3:
					p += 2
			elif op == 0x09:
				var dest_idx: int = dec[p] & 31
				var num_mix: int = dec[p + 1]
				p += 2
				var b0 := Vector3.ZERO
				var b1 := Vector3.ZERO
				var b2 := Vector3.ZERO
				var org := Vector3.ZERO
				var jlist: Array = []
				for _m in range(num_mix):
					var src_slot: int = dec[p] & 31
					var node_id: int = dec[p + 1]
					var ratio: float = float(dec[p + 2]) / 256.0
					p += 3
					var m_part: Transform3D = mtx_stack[src_slot]
					var xf: Transform3D = (m_part * inv_bind_mats[node_id]) if (node_id >= 0 and node_id < inv_bind_mats.size()) else m_part
					b0 += xf.basis.x * ratio
					b1 += xf.basis.y * ratio
					b2 += xf.basis.z * ratio
					org += xf.origin * ratio
					jlist.append([node_id, ratio])
				mtx_stack[dest_idx] = Transform3D(Basis(b0, b1, b2), org)
				mtx_joints[dest_idx] = jlist
				used_skinning = true
			elif op == 0x0A:
				p += 8
			elif op == 0x0B:
				continue
			elif op == 0x0C or op == 0x0D:
				p += 2
			else:
				break

		models_out.append({
			"name": mname,
			"primitives": primitives,
			"materials": materials,
			"textures": decoded_textures,
			"bones": bones,
			"skinned": used_skinning or bones.size() > 1,
		})
	return models_out


static func _decode_gx_display_list(
	dl: PackedByteArray,
	pos_scale: float,
	tex_w: int,
	tex_h: int,
	mtx_stack: Array[Transform3D],
	mtx_joints: Array,
	cur_mtx: Transform3D,
	cur_joint_list: Array,
	uv_scale: Vector2,
	uv_trans: Vector2,
	tex_mtx_mode: int,
	use_tex_mtx: bool,
	default_color: Color,
) -> Dictionary:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()

	var vx: float = 0.0
	var vy: float = 0.0
	var vz: float = 0.0
	var nx: float = 0.0
	var ny: float = 1.0
	var nz: float = 0.0
	var u: float = 0.0
	var v: float = 0.0
	var cur_col: Color = default_color
	var prim_type: int = -1
	var prim_verts: Array[int] = []
	var inv_w: float = (1.0 / float(tex_w)) if tex_w > 0 else 1.0
	var inv_h: float = (1.0 / float(tex_h)) if tex_h > 0 else 1.0

	var pos: int = 0
	var end: int = dl.size()
	while pos + 4 <= end:
		var c0: int = dl[pos]
		var c1: int = dl[pos + 1]
		var c2: int = dl[pos + 2]
		var c3: int = dl[pos + 3]
		pos += 4
		for op: int in [c0, c1, c2, c3]:
			if op == 0x00:
				continue
			if not GX_PARAM_COUNT.has(op):
				pos = end
				break
			var pc: int = GX_PARAM_COUNT[op]
			if pos + pc * 4 > end:
				pos = end
				break
			var p_off: int = pos
			pos += pc * 4

			if op == 0x14:
				var slot: int = dl.decode_u32(p_off) & 31
				if slot < mtx_stack.size():
					cur_mtx = mtx_stack[slot]
					cur_joint_list = (mtx_joints[slot] as Array).duplicate()
			elif op == 0x1B:
				var sx: float = float(dl.decode_s32(p_off)) / 4096.0
				var sy: float = float(dl.decode_s32(p_off + 4)) / 4096.0
				var sz: float = float(dl.decode_s32(p_off + 8)) / 4096.0
				cur_mtx = cur_mtx * Transform3D(Basis.from_scale(Vector3(sx, sy, sz)), Vector3.ZERO)
			elif op == 0x20:
				var c: int = dl.decode_u32(p_off)
				cur_col = Color(float((c >> 0) & 31) / 31.0, float((c >> 5) & 31) / 31.0, float((c >> 10) & 31) / 31.0, 1.0)
			elif op == 0x21:
				var p0: int = dl.decode_u32(p_off)
				nx = _sign10(p0) / 512.0
				ny = _sign10(p0 >> 10) / 512.0
				nz = _sign10(p0 >> 20) / 512.0
			elif op == 0x22:
				u = float(dl.decode_s16(p_off)) / 16.0
				v = float(dl.decode_s16(p_off + 2)) / 16.0
			elif op == 0x23:
				vx = float(dl.decode_s16(p_off)) / 4096.0
				vy = float(dl.decode_s16(p_off + 2)) / 4096.0
				vz = float(dl.decode_s16(p_off + 4)) / 4096.0
				_emit_gx_vertex(vx, vy, vz, nx, ny, nz, u, v, inv_w, inv_h, pos_scale, cur_mtx, cur_joint_list, uv_scale, uv_trans, tex_mtx_mode, use_tex_mtx, cur_col, positions, normals, uvs, colors, joints, weights, prim_verts)
			elif op == 0x24:
				var p0: int = dl.decode_u32(p_off)
				vx = _sign10(p0) / 64.0
				vy = _sign10(p0 >> 10) / 64.0
				vz = _sign10(p0 >> 20) / 64.0
				_emit_gx_vertex(vx, vy, vz, nx, ny, nz, u, v, inv_w, inv_h, pos_scale, cur_mtx, cur_joint_list, uv_scale, uv_trans, tex_mtx_mode, use_tex_mtx, cur_col, positions, normals, uvs, colors, joints, weights, prim_verts)
			elif op == 0x25:
				vx = float(dl.decode_s16(p_off)) / 4096.0
				vy = float(dl.decode_s16(p_off + 2)) / 4096.0
				_emit_gx_vertex(vx, vy, vz, nx, ny, nz, u, v, inv_w, inv_h, pos_scale, cur_mtx, cur_joint_list, uv_scale, uv_trans, tex_mtx_mode, use_tex_mtx, cur_col, positions, normals, uvs, colors, joints, weights, prim_verts)
			elif op == 0x26:
				vx = float(dl.decode_s16(p_off)) / 4096.0
				vz = float(dl.decode_s16(p_off + 2)) / 4096.0
				_emit_gx_vertex(vx, vy, vz, nx, ny, nz, u, v, inv_w, inv_h, pos_scale, cur_mtx, cur_joint_list, uv_scale, uv_trans, tex_mtx_mode, use_tex_mtx, cur_col, positions, normals, uvs, colors, joints, weights, prim_verts)
			elif op == 0x27:
				vy = float(dl.decode_s16(p_off)) / 4096.0
				vz = float(dl.decode_s16(p_off + 2)) / 4096.0
				_emit_gx_vertex(vx, vy, vz, nx, ny, nz, u, v, inv_w, inv_h, pos_scale, cur_mtx, cur_joint_list, uv_scale, uv_trans, tex_mtx_mode, use_tex_mtx, cur_col, positions, normals, uvs, colors, joints, weights, prim_verts)
			elif op == 0x28:
				var p0: int = dl.decode_u32(p_off)
				vx += _sign10(p0) / 4096.0
				vy += _sign10(p0 >> 10) / 4096.0
				vz += _sign10(p0 >> 20) / 4096.0
				_emit_gx_vertex(vx, vy, vz, nx, ny, nz, u, v, inv_w, inv_h, pos_scale, cur_mtx, cur_joint_list, uv_scale, uv_trans, tex_mtx_mode, use_tex_mtx, cur_col, positions, normals, uvs, colors, joints, weights, prim_verts)
			elif op == 0x40:
				_flush_gx_prim(prim_type, prim_verts, indices)
				prim_type = dl.decode_u32(p_off) & 3
			elif op == 0x41:
				_flush_gx_prim(prim_type, prim_verts, indices)
				prim_type = -1

	_flush_gx_prim(prim_type, prim_verts, indices)
	return {
		"positions": positions,
		"normals": normals,
		"uvs": uvs,
		"colors": colors,
		"joints": joints,
		"weights": weights,
		"indices": indices,
	}


static func _sign10(x: int) -> float:
	var v: int = x & 0x3FF
	if (v & 0x200) != 0:
		v -= 0x400
	return float(v)


static func _emit_gx_vertex(
	vx: float, vy: float, vz: float,
	nx: float, ny: float, nz: float,
	u: float, v: float, inv_w: float, inv_h: float, pos_scale: float,
	cur_mtx: Transform3D, cur_joint_list: Array,
	uv_scale: Vector2, uv_trans: Vector2, tex_mtx_mode: int, use_tex_mtx: bool,
	cur_col: Color,
	positions: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array,
	colors: PackedColorArray, joints: PackedInt32Array, weights: PackedFloat32Array,
	prim_verts: Array[int],
) -> void:
	var wp: Vector3 = cur_mtx * (Vector3(vx, vy, vz) * pos_scale)
	var wn: Vector3 = cur_mtx.basis * Vector3(nx, ny, nz)
	var nlen := wn.length()
	wn = (wn / nlen) if nlen > 1e-6 else Vector3.UP

	var u_n: float = u * inv_w
	var v_n: float = v * inv_h
	var u_out: float = u_n
	var v_out: float = v_n
	if use_tex_mtx:
		if tex_mtx_mode == 2:
			u_out = uv_scale.x * (u_n - 0.5 - uv_trans.x) + 0.5
			v_out = uv_scale.y * (v_n - 0.5 + uv_trans.y) + 0.5
		else:
			u_out = u_n * uv_scale.x + uv_trans.x
			v_out = v_n * uv_scale.y + uv_trans.y

	var vidx: int = positions.size()
	positions.append(wp)
	normals.append(wn)
	uvs.append(Vector2(u_out, v_out))
	colors.append(cur_col)

	var jl := cur_joint_list if not cur_joint_list.is_empty() else [[0, 1.0]]
	var wsum: float = 0.0
	for k in range(mini(4, jl.size())):
		wsum += float(jl[k][1])
	if wsum <= 0.0:
		wsum = 1.0
	for k in range(4):
		if k < jl.size():
			joints.append(int(jl[k][0]))
			weights.append(float(jl[k][1]) / wsum)
		else:
			joints.append(0)
			weights.append(0.0)
	prim_verts.append(vidx)


static func _flush_gx_prim(prim_type: int, prim_verts: Array[int], indices: PackedInt32Array) -> void:
	var n: int = prim_verts.size()
	if prim_type == 0:
		var i := 0
		while i + 2 < n:
			indices.append(prim_verts[i])
			indices.append(prim_verts[i + 1])
			indices.append(prim_verts[i + 2])
			i += 3
	elif prim_type == 1:
		var i := 0
		while i + 3 < n:
			var a := prim_verts[i]; var b := prim_verts[i + 1]; var c := prim_verts[i + 2]; var d := prim_verts[i + 3]
			indices.append(a); indices.append(b); indices.append(c)
			indices.append(a); indices.append(c); indices.append(d)
			i += 4
	elif prim_type == 2:
		for i in range(n - 2):
			if (i & 1) != 0:
				indices.append(prim_verts[i + 1]); indices.append(prim_verts[i]); indices.append(prim_verts[i + 2])
			else:
				indices.append(prim_verts[i]); indices.append(prim_verts[i + 1]); indices.append(prim_verts[i + 2])
	elif prim_type == 3:
		var i := 0
		while i + 3 < n:
			var a := prim_verts[i]; var b := prim_verts[i + 1]; var c := prim_verts[i + 2]; var d := prim_verts[i + 3]
			indices.append(a); indices.append(b); indices.append(d)
			indices.append(a); indices.append(d); indices.append(c)
			i += 2
	prim_verts.clear()


# =============================================================================
# 3. Direct Godot Node3D + ArrayMesh + Skeleton3D + Skin Assembly
# =============================================================================

static func build_node_from_model(model: Dictionary, skinned: bool = false, model_name: String = "psz_model") -> Node3D:
	var primitives: Array = model.get("primitives", [])
	var materials: Array = model.get("materials", [])
	var decoded_textures: Dictionary = model.get("textures", {})
	var bones: Array = model.get("bones", [])

	var valid_prims: Array = []
	for pr in primitives:
		if not (pr["positions"] as PackedVector3Array).is_empty() and not (pr["indices"] as PackedInt32Array).is_empty():
			valid_prims.append(pr)
	if valid_prims.is_empty():
		return null

	var has_skin: bool = skinned and not bones.is_empty()
	var tex_cache: Dictionary = {}  # [tex_name, mx, my] -> ImageTexture
	var by_mat: Dictionary = {}
	for pr in valid_prims:
		var mid: int = int(pr.get("mat_id", 0))
		if not by_mat.has(mid):
			by_mat[mid] = []
		(by_mat[mid] as Array).append(pr)

	var mesh := ArrayMesh.new()
	mesh.resource_name = model_name
	var mat_ids: Array = by_mat.keys()
	mat_ids.sort()

	for mid in mat_ids:
		var md: Dictionary = materials[mid] if (mid >= 0 and mid < materials.size()) else {}
		var tex_name: String = str(md.get("tex_name", ""))
		var rep_s: bool = bool(md.get("repeat_s", true))
		var rep_t: bool = bool(md.get("repeat_t", true))
		var mx: bool = rep_s and bool(md.get("flip_s", false))
		var my: bool = rep_t and bool(md.get("flip_t", false))
		var msx: float = 0.5 if mx else 1.0
		var msy: float = 0.5 if my else 1.0

		var all_pos := PackedVector3Array()
		var all_nrm := PackedVector3Array()
		var all_uv := PackedVector2Array()
		var all_col := PackedColorArray()
		var all_jnt := PackedInt32Array()
		var all_wgt := PackedFloat32Array()
		var all_idx := PackedInt32Array()
		var v_offset: int = 0

		for pr in by_mat[mid]:
			var pos: PackedVector3Array = pr["positions"]
			var nrm: PackedVector3Array = pr["normals"]
			var uv: PackedVector2Array = pr["uvs"]
			var col: PackedColorArray = pr["colors"]
			var idx: PackedInt32Array = pr["indices"]
			all_pos.append_array(pos)
			all_nrm.append_array(nrm)
			if mx or my:
				var scaled_uv := PackedVector2Array()
				scaled_uv.resize(uv.size())
				for ui in range(uv.size()):
					scaled_uv[ui] = Vector2(uv[ui].x * msx, uv[ui].y * msy)
				all_uv.append_array(scaled_uv)
			else:
				all_uv.append_array(uv)
			all_col.append_array(col)
			for ii in range(idx.size()):
				all_idx.append(idx[ii] + v_offset)
			if has_skin:
				all_jnt.append_array(pr["joints"])
				all_wgt.append_array(pr["weights"])
			v_offset += pos.size()

		if all_pos.is_empty():
			continue

		# Match glb_writer vertex-color rule: uniform tint -> albedo_color; varied tint -> vertex_color_use_as_albedo
		var mat := StandardMaterial3D.new()
		mat.resource_name = str(md.get("name", "mat_%d" % mid))
		var alpha_val: float = float(md.get("alpha", 1.0))
		var col_mean := Vector3.ZERO
		var col_min := Vector3(1, 1, 1)
		var col_max := Vector3.ZERO
		for ci in range(all_col.size()):
			var c := all_col[ci]
			var cr := clampf(c.r, 0.0, 1.0)
			var cg := clampf(c.g, 0.0, 1.0)
			var cb := clampf(c.b, 0.0, 1.0)
			col_mean += Vector3(cr, cg, cb)
			col_min = Vector3(minf(col_min.x, cr), minf(col_min.y, cg), minf(col_min.z, cb))
			col_max = Vector3(maxf(col_max.x, cr), maxf(col_max.y, cg), maxf(col_max.z, cb))
		col_mean /= float(all_col.size())
		var spread: float = maxf(col_max.x - col_min.x, maxf(col_max.y - col_min.y, col_max.z - col_min.z))
		var min_mean: float = minf(col_mean.x, minf(col_mean.y, col_mean.z))
		var use_vcol := false
		if spread < 0.08 and min_mean < 0.94:
			mat.albedo_color = Color(col_mean.x, col_mean.y, col_mean.z, alpha_val)
		else:
			mat.albedo_color = Color(1.0, 1.0, 1.0, alpha_val)
			if spread >= 0.01 or min_mean < 0.99:
				use_vcol = true
				mat.vertex_color_use_as_albedo = true

		mat.metallic = 0.0
		mat.roughness = 1.0
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.set_flag(BaseMaterial3D.FLAG_USE_TEXTURE_REPEAT, rep_s or rep_t)
		if bool(md.get("double_sided", true)):
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED

		var has_tex_alpha := false
		var has_translucent := false
		if not tex_name.is_empty() and decoded_textures.has(tex_name):
			var td: Dictionary = decoded_textures[tex_name]
			has_tex_alpha = bool(td.get("has_alpha", false))
			has_translucent = bool(td.get("has_translucent", false))
			mat.albedo_texture = _get_or_make_texture(tex_cache, tex_name, td, mx, my)

		if alpha_val < 0.99 or has_translucent:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		elif has_tex_alpha:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.5
		else:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED

		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = all_pos
		arrays[Mesh.ARRAY_NORMAL] = all_nrm
		arrays[Mesh.ARRAY_TEX_UV] = all_uv
		if use_vcol:
			arrays[Mesh.ARRAY_COLOR] = all_col
		arrays[Mesh.ARRAY_INDEX] = all_idx
		if has_skin and not all_jnt.is_empty():
			arrays[Mesh.ARRAY_BONES] = all_jnt
			arrays[Mesh.ARRAY_WEIGHTS] = all_wgt

		var surf_idx := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(surf_idx, mat)

	if mesh.get_surface_count() == 0:
		return null

	var root := Node3D.new()
	root.name = model_name
	if has_skin:
		var skel := Skeleton3D.new()
		skel.name = "Skeleton3D"
		root.add_child(skel)
		skel.owner = root
		var skin := _populate_skeleton_and_skin(skel, bones)
		var mi := MeshInstance3D.new()
		mi.name = model_name + "_mesh"
		mi.mesh = mesh
		mi.skin = skin
		skel.add_child(mi)
		mi.owner = root
		mi.skeleton = NodePath("..")
	else:
		var mi := MeshInstance3D.new()
		mi.name = model_name + "_mesh"
		mi.mesh = mesh
		root.add_child(mi)
		mi.owner = root
	return root


static func _get_or_make_texture(tex_cache: Dictionary, tex_name: String, td: Dictionary, mx: bool, my: bool) -> ImageTexture:
	var key := "%s|%d|%d" % [tex_name, 1 if mx else 0, 1 if my else 0]
	if tex_cache.has(key):
		return tex_cache[key] as ImageTexture
	var w: int = int(td["width"])
	var h: int = int(td["height"])
	var img: Image = td.get("image")
	if img == null:
		img = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, td["rgba"])
	if mx or my:
		img = _bake_mirror_image(img, mx, my)
	var tex := ImageTexture.create_from_image(img)
	tex.resource_name = tex_name
	tex_cache[key] = tex
	return tex


static func _bake_mirror_image(src: Image, mx: bool, my: bool) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var out_w := (w * 2) if mx else w
	var out_h := (h * 2) if my else h
	var out := Image.create(out_w, out_h, false, Image.FORMAT_RGBA8)
	out.blit_rect(src, Rect2i(0, 0, w, h), Vector2i(0, 0))
	if mx:
		var fx := src.duplicate()
		fx.flip_x()
		out.blit_rect(fx, Rect2i(0, 0, w, h), Vector2i(w, 0))
	if my:
		var top_strip := out.get_region(Rect2i(0, 0, out_w, h))
		top_strip.flip_y()
		out.blit_rect(top_strip, Rect2i(0, 0, out_w, h), Vector2i(0, h))
	return out


static func _compute_bone_flips(bones: Array) -> Array[Transform3D]:
	var n: int = bones.size()
	var flip_sign: Array[int] = []
	flip_sign.resize(n)
	flip_sign.fill(0)
	for i in range(n):
		_resolve_flip_sign(i, bones, flip_sign)
	var flips: Array[Transform3D] = []
	for i in range(n):
		var f := Transform3D.IDENTITY
		if flip_sign[i] < 0:
			f.basis.x = Vector3(-1, 0, 0)
		flips.append(f)
	return flips


static func _resolve_flip_sign(idx: int, bones: Array, flip_sign: Array[int]) -> int:
	if flip_sign[idx] != 0:
		return flip_sign[idx]
	flip_sign[idx] = 1
	var lm: Transform3D = bones[idx]["local_matrix"]
	var local_sign: int = -1 if lm.basis.determinant() < 0.0 else 1
	var p: int = int(bones[idx].get("parent", -1))
	if p >= 0 and p < bones.size() and p != idx:
		flip_sign[idx] = _resolve_flip_sign(p, bones, flip_sign) * local_sign
	else:
		flip_sign[idx] = local_sign
	return flip_sign[idx]


static func _safe_xform_to_trs(m: Transform3D) -> Dictionary:
	var sx: float = m.basis.x.length()
	var sy: float = m.basis.y.length()
	var sz: float = m.basis.z.length()
	var rx: Vector3 = (m.basis.x / sx) if sx >= 1e-8 else Vector3.RIGHT
	var ry: Vector3 = (m.basis.y / sy) if sy >= 1e-8 else Vector3.UP
	var rz: Vector3 = (m.basis.z / sz) if sz >= 1e-8 else Vector3.BACK
	var b := Basis(rx, ry, rz)
	if b.determinant() < 0.0:
		sx = -sx
		b.x = -b.x
	var q: Quaternion = b.orthonormalized().get_rotation_quaternion()
	var sc_out := Vector3(sx if sx >= 1e-8 else (sx if absf(sx) > 0.0 else 0.0), sy, sz)
	return {"pos": m.origin, "rot": q, "scale": sc_out}


static func _populate_skeleton_and_skin(skel: Skeleton3D, bones: Array) -> Skin:
	var num_bones: int = bones.size()
	var flips := _compute_bone_flips(bones)
	var children_map: Array = []
	for _i in range(num_bones):
		children_map.append([])
	var root_bones: Array[int] = []
	var local_mats: Array[Transform3D] = []
	for i in range(num_bones):
		var p: int = int(bones[i].get("parent", -1))
		if p >= 0 and p < num_bones and p != i:
			(children_map[p] as Array).append(i)
		else:
			root_bones.append(i)
		var f_p: Transform3D = flips[p] if (p >= 0 and p < num_bones and p != i) else Transform3D.IDENTITY
		local_mats.append(f_p * (bones[i]["local_matrix"] as Transform3D) * flips[i])

	for i in range(num_bones):
		skel.add_bone(str(bones[i].get("name", "bone_%d" % i)))
	for i in range(num_bones):
		var p: int = int(bones[i].get("parent", -1))
		if p >= 0 and p < num_bones and p != i:
			skel.set_bone_parent(i, p)
		var trs := _safe_xform_to_trs(local_mats[i])
		var clean_local := Transform3D(Basis(trs["rot"] as Quaternion).scaled(trs["scale"] as Vector3), trs["pos"] as Vector3)
		skel.set_bone_rest(i, clean_local)
		skel.reset_bone_pose(i)

	var world_mats: Array[Transform3D] = []
	world_mats.resize(num_bones)
	world_mats.fill(Transform3D.IDENTITY)
	var visited: Array[bool] = []
	visited.resize(num_bones)
	visited.fill(false)
	for rb in root_bones:
		_dfs_world(rb, Transform3D.IDENTITY, local_mats, children_map, world_mats, visited)
	for i in range(num_bones):
		if not visited[i]:
			_dfs_world(i, Transform3D.IDENTITY, local_mats, children_map, world_mats, visited)

	var skin := Skin.new()
	for i in range(num_bones):
		var wm: Transform3D = world_mats[i]
		var inv: Transform3D = wm.affine_inverse() if absf(wm.basis.determinant()) > 1e-8 else Transform3D.IDENTITY
		skin.add_bind(i, inv)
	return skin


static func _dfs_world(
	bi: int,
	parent_world: Transform3D,
	local_mats: Array[Transform3D],
	children_map: Array,
	world_mats: Array[Transform3D],
	visited: Array[bool],
) -> void:
	if visited[bi]:
		return
	visited[bi] = true
	var wm: Transform3D = parent_world * local_mats[bi]
	world_mats[bi] = wm
	for ch in children_map[bi]:
		_dfs_world(int(ch), wm, local_mats, children_map, world_mats, visited)


# =============================================================================
# 4. NSBCA (BCA0 / JNT0) Skeletal Animation Decoder -> Godot AnimationLibrary
# =============================================================================

static func decode_nsbca(data: PackedByteArray) -> Array[Dictionary]:
	var dec: PackedByteArray = _FormatsScript.decompress_zpr(data)
	if dec.size() < 20 or not _FormatsScript._magic_eq(dec, 0, "BCA0"):
		return []
	var jnt0: int = dec.decode_u32(16)
	if jnt0 + 12 > dec.size() or not _FormatsScript._magic_eq(dec, jnt0, "JNT0"):
		return []
	var anm_dict: Array[Dictionary] = _FormatsScript.read_nitro_dict(dec, jnt0 + 8)
	var out: Array[Dictionary] = []

	for ent in anm_dict:
		var aname: String = ent["name"]
		var aoff: int = jnt0 + ent["val"].decode_u32(0)
		if aoff + 20 > dec.size():
			continue
		var n_frames: int = dec.decode_u16(aoff + 4)
		var n_nodes: int = dec.decode_u16(aoff + 6)
		var off_piv: int = dec.decode_u32(aoff + 12)
		var off_rot: int = dec.decode_u32(aoff + 16)
		if n_frames == 0 or n_nodes == 0:
			continue
		var node_offs: Array[int] = []
		for ni in range(n_nodes):
			node_offs.append(dec.decode_u16(aoff + 20 + ni * 2))

		var tracks: Dictionary = {}
		for ni in range(n_nodes):
			var p: int = aoff + node_offs[ni]
			if p + 4 > dec.size():
				continue
			var nf: int = dec.decode_u32(p)
			p += 4
			var node_id: int = (nf >> 24) & 0xFF
			if (nf & 0x0001) != 0:
				continue

			var tr: Dictionary = {}
			if (nf & 0x0002) != 0:
				tr["pos"] = [Vector3.ZERO]
			elif (nf & 0x0004) == 0:
				var rx := _read_scalar_channel(dec, aoff, p, n_frames, (nf & 0x0008) != 0, false)
				p = int(rx[1])
				var ry := _read_scalar_channel(dec, aoff, p, n_frames, (nf & 0x0010) != 0, false)
				p = int(ry[1])
				var rz := _read_scalar_channel(dec, aoff, p, n_frames, (nf & 0x0020) != 0, false)
				p = int(rz[1])
				var tx: PackedFloat32Array = rx[0]
				var ty: PackedFloat32Array = ry[0]
				var tz: PackedFloat32Array = rz[0]
				var poss: Array[Vector3] = []
				poss.resize(n_frames)
				for f in range(n_frames):
					poss[f] = Vector3(tx[mini(f, tx.size() - 1)], ty[mini(f, ty.size() - 1)], tz[mini(f, tz.size() - 1)])
				tr["pos"] = poss

			if (nf & 0x0040) != 0:
				tr["rot"] = [Quaternion.IDENTITY]
			elif (nf & 0x0080) == 0:
				if (nf & 0x0100) != 0:
					var code: int = dec.decode_u16(p)
					p += 4
					tr["rot"] = [_decode_rot_entry(dec, aoff, off_piv, off_rot, code)]
				else:
					var info: int = dec.decode_u32(p)
					var doff: int = dec.decode_u32(p + 4)
					p += 8
					var step: int = 1 << ((info >> 30) & 3)
					var arr_off: int = aoff + doff
					var qs: Array[Quaternion] = []
					qs.resize(n_frames)
					var prev_q := Quaternion.IDENTITY
					var has_prev := false
					for fi in range(n_frames):
						var ko: int = arr_off + int(fi / step) * 2
						var code: int = dec.decode_u16(ko) if ko + 2 <= dec.size() else 0
						var q := _decode_rot_entry(dec, aoff, off_piv, off_rot, code)
						if has_prev and prev_q.dot(q) < 0.0:
							q = -q
						prev_q = q
						has_prev = true
						qs[fi] = q
					tr["rot"] = qs

			if (nf & 0x0200) == 0 and (nf & 0x0400) == 0:
				var rsx := _read_scalar_channel(dec, aoff, p, n_frames, (nf & 0x0800) != 0, true)
				p = int(rsx[1])
				var rsy := _read_scalar_channel(dec, aoff, p, n_frames, (nf & 0x1000) != 0, true)
				p = int(rsy[1])
				var rsz := _read_scalar_channel(dec, aoff, p, n_frames, (nf & 0x2000) != 0, true)
				p = int(rsz[1])
				var sx: PackedFloat32Array = rsx[0]
				var sy: PackedFloat32Array = rsy[0]
				var sz: PackedFloat32Array = rsz[0]
				var scs: Array[Vector3] = []
				scs.resize(n_frames)
				for f in range(n_frames):
					scs[f] = Vector3(sx[mini(f, sx.size() - 1)], sy[mini(f, sy.size() - 1)], sz[mini(f, sz.size() - 1)])
				tr["scale"] = scs

			if not tr.is_empty():
				tracks[node_id] = tr

		out.append({"name": aname, "frames": n_frames, "nodes": n_nodes, "tracks": tracks})
	return out


static func _read_scalar_channel(dec: PackedByteArray, aoff: int, p: int, n_frames: int, is_const: bool, is_scale: bool) -> Array:
	if is_const:
		var val: float = float(dec.decode_s32(p)) / 4096.0
		var arr := PackedFloat32Array([val])
		return [arr, p + (8 if is_scale else 4)]
	var info: int = dec.decode_u32(p)
	var doff: int = dec.decode_u32(p + 4)
	p += 8
	var is_fx16: bool = ((info >> 29) & 1) != 0
	var step: int = 1 << ((info >> 30) & 3)
	var end_f: int = (info >> 16) & 0x0FFF
	var n_keys: int = maxi(1, int((maxi(n_frames, end_f) + step - 1) / step))
	var arr_off: int = aoff + doff
	var elem_sz: int = (2 if is_fx16 else 4) * (2 if is_scale else 1)
	var vals := PackedFloat32Array()
	vals.resize(n_frames)
	for fi in range(n_frames):
		var ki: int = mini(n_keys - 1, int(fi / step))
		var ko: int = arr_off + ki * elem_sz
		if is_fx16:
			vals[fi] = (float(dec.decode_s16(ko)) / 4096.0) if ko + 2 <= dec.size() else 0.0
		else:
			vals[fi] = (float(dec.decode_s32(ko)) / 4096.0) if ko + 4 <= dec.size() else 0.0
	return [vals, p]


static func _decode_rot_entry(bca: PackedByteArray, aoff: int, off_piv: int, off_rot: int, code: int) -> Quaternion:
	var idx: int = code & 0x7FFF
	var is_piv: bool = (code & 0x8000) != 0
	if is_piv:
		var poff: int = aoff + off_piv + idx * 6
		if poff + 6 > bca.size():
			return Quaternion.IDENTITY
		var param: int = bca.decode_u16(poff)
		var a: float = float(bca.decode_s16(poff + 2)) / 4096.0
		var b: float = float(bca.decode_s16(poff + 4)) / 4096.0
		var piv_idx: int = param & 0xF
		var neg: bool = ((param >> 4) & 1) != 0
		var sign_c: float = -1.0 if ((param >> 5) & 1) != 0 else 1.0
		var sign_d: float = -1.0 if ((param >> 6) & 1) != 0 else 1.0
		var rot := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		var pr: int = int(piv_idx / 3)
		var pc: int = piv_idx % 3
		if pr < 3 and pc < 3:
			rot[pr * 3 + pc] = -1.0 if neg else 1.0
			var rows: Array[int] = []
			var cols: Array[int] = []
			for k in range(3):
				if k != pr: rows.append(k)
				if k != pc: cols.append(k)
			rot[rows[0] * 3 + cols[0]] = a
			rot[rows[0] * 3 + cols[1]] = b
			rot[rows[1] * 3 + cols[0]] = sign_c * b
			rot[rows[1] * 3 + cols[1]] = sign_d * a
			var bx := Vector3(rot[0], rot[1], rot[2])
			var by := Vector3(rot[3], rot[4], rot[5])
			var bz := Vector3(rot[6], rot[7], rot[8])
			return Basis(bx, by, bz).orthonormalized().get_rotation_quaternion()
		return Quaternion.IDENTITY
	else:
		var roff: int = aoff + off_rot + idx * 10
		if roff + 10 > bca.size():
			return Quaternion.IDENTITY
		var v0: int = bca.decode_s16(roff)
		var v1: int = bca.decode_s16(roff + 2)
		var v2: int = bca.decode_s16(roff + 4)
		var v3: int = bca.decode_s16(roff + 6)
		var v4: int = bca.decode_s16(roff + 8)
		var m00: float = float(v0 >> 3) / 4096.0
		var m01: float = float(v1 >> 3) / 4096.0
		var m02: float = float(v2 >> 3) / 4096.0
		var m10: float = float(v3 >> 3) / 4096.0
		var m11: float = float(v4 >> 3) / 4096.0
		var raw13: int = (((v4 & 1) << 12) | ((v0 & 7) << 9) | ((v1 & 7) << 6) | ((v2 & 7) << 3) | (v3 & 7)) & 0x1FFF
		if (raw13 & 0x1000) != 0:
			raw13 -= 0x2000
		var m12: float = float(raw13) / 4096.0
		var r0 := Vector3(m00, m01, m02)
		var r1 := Vector3(m10, m11, m12)
		var r2 := r0.cross(r1)
		return Basis(r0, r1, r2).orthonormalized().get_rotation_quaternion()


static func _conjugate_clip_tracks(tracks: Dictionary, bones: Array) -> Dictionary:
	if bones.is_empty():
		return tracks
	var n: int = bones.size()
	var flips := _compute_bone_flips(bones)
	var bind_trs: Array = []
	for b in bones:
		bind_trs.append(_safe_xform_to_trs(b["local_matrix"] as Transform3D))

	var out: Dictionary = {}
	for nid_v in tracks.keys():
		var nid: int = int(nid_v)
		if nid < 0 or nid >= n:
			continue
		var tr: Dictionary = tracks[nid_v]
		var f_self: Transform3D = flips[nid]
		var p: int = int(bones[nid].get("parent", -1))
		var f_parent: Transform3D = flips[p] if (p >= 0 and p < n and p != nid) else Transform3D.IDENTITY
		var has_refl: bool = (f_self.basis.x.x < 0.0) or (f_parent.basis.x.x < 0.0)
		var has_neg_scale := false
		if tr.has("scale"):
			for sv: Vector3 in tr["scale"]:
				if sv.x < 0.0 or sv.y < 0.0 or sv.z < 0.0:
					has_neg_scale = true
					break
		if not has_refl and not has_neg_scale:
			out[nid] = tr
			continue

		var b_pos: Vector3 = bind_trs[nid]["pos"]
		var b_rot: Quaternion = bind_trs[nid]["rot"]
		var b_sc: Vector3 = bind_trs[nid]["scale"]
		var poss: Array = tr.get("pos", [])
		var rots: Array = tr.get("rot", [])
		var scs: Array = tr.get("scale", [])
		var n_f: int = maxi(1, maxi(poss.size(), maxi(rots.size(), scs.size())))
		var pos_c: Array[Vector3] = []
		var rot_c: Array[Quaternion] = []
		var sc_c: Array[Vector3] = []
		var prev_q := Quaternion.IDENTITY
		var has_prev := false
		for fi in range(n_f):
			var pv: Vector3 = poss[mini(fi, poss.size() - 1)] if not poss.is_empty() else b_pos
			var rv: Quaternion = rots[mini(fi, rots.size() - 1)] if not rots.is_empty() else b_rot
			var sv: Vector3 = scs[mini(fi, scs.size() - 1)] if not scs.is_empty() else b_sc
			var m := Transform3D(Basis(rv).scaled(sv), pv)
			var mc := f_parent * m * f_self
			var trs := _safe_xform_to_trs(mc)
			var sc_v: Vector3 = trs["scale"]
			sc_v = Vector3(absf(sc_v.x), absf(sc_v.y), absf(sc_v.z))
			var q: Quaternion = trs["rot"]
			if has_prev and prev_q.dot(q) < 0.0:
				q = -q
			prev_q = q
			has_prev = true
			pos_c.append(trs["pos"])
			rot_c.append(q)
			sc_c.append(sc_v)

		var ntr: Dictionary = {}
		if not poss.is_empty():
			ntr["pos"] = pos_c.slice(0, poss.size()) if (poss.size() == 1 and n_f == 1) else pos_c
		if not rots.is_empty() or has_refl:
			ntr["rot"] = rot_c.slice(0, rots.size()) if (rots.size() == 1 and n_f == 1 and not has_refl) else rot_c
		if not scs.is_empty():
			ntr["scale"] = sc_c.slice(0, scs.size()) if (scs.size() == 1 and n_f == 1) else sc_c
		out[nid] = ntr
	return out


static func build_animation_library(
	clips: Array,
	bone_names: PackedStringArray,
	bones: Array = [],
	fps: float = 30.0,
) -> AnimationLibrary:
	if clips.is_empty() or bone_names.is_empty():
		return null
	var lib := AnimationLibrary.new()
	var used_names: Dictionary = {}

	for idx in range(clips.size()):
		var item: Dictionary = clips[idx]
		var clip_name: String = str(item.get("name", "anim_%d" % idx))
		var clip: Dictionary = item.get("clip", {})
		var do_loop: bool = bool(item.get("loop", true))
		var safe := _sanitize_anim_name(clip_name, idx)
		while used_names.has(safe):
			safe = "%s_%d" % [safe, idx]
		used_names[safe] = true
		var is_dodge := (safe == "esc_f")

		var n_frames: int = maxi(1, int(clip.get("frames", 1)))
		var anim := Animation.new()
		anim.resource_name = safe
		anim.length = float(n_frames) / fps
		anim.loop_mode = Animation.LOOP_LINEAR if do_loop else Animation.LOOP_NONE
		anim.step = 1.0 / fps

		var raw_tracks: Dictionary = clip.get("tracks", {})
		var tracks: Dictionary = _conjugate_clip_tracks(raw_tracks, bones) if not bones.is_empty() else raw_tracks
		var nids: Array = tracks.keys()
		nids.sort()
		var track_count: int = 0

		for nid_v in nids:
			var nid: int = int(nid_v)
			if nid < 0 or nid >= bone_names.size():
				continue
			var bname: String = bone_names[nid]
			var tr: Dictionary = tracks[nid_v]
			var path_str := "Skeleton3D:%s" % bname

			if tr.has("pos"):
				var pts: Array = tr["pos"]
				if not pts.is_empty():
					var t_idx := anim.add_track(Animation.TYPE_POSITION_3D)
					anim.track_set_path(t_idx, NodePath(path_str))
					anim.track_set_interpolation_type(t_idx, Animation.INTERPOLATION_LINEAR)
					anim.track_set_interpolation_loop_wrap(t_idx, true)
					var stride: int = 1 if is_dodge else (2 if pts.size() > 24 else 1)
					var f := 0
					while f < pts.size():
						var pv: Vector3 = pts[f]
						if is_dodge and bname == "000_Root":
							pv.x = 0.0
							pv.z = 0.0
						anim.position_track_insert_key(t_idx, float(f) / fps, pv)
						f += stride
					track_count += 1

			if tr.has("rot"):
				var qs: Array = tr["rot"]
				if not qs.is_empty():
					var t_idx := anim.add_track(Animation.TYPE_ROTATION_3D)
					anim.track_set_path(t_idx, NodePath(path_str))
					anim.track_set_interpolation_type(t_idx, Animation.INTERPOLATION_LINEAR)
					anim.track_set_interpolation_loop_wrap(t_idx, true)
					var stride: int = 1 if is_dodge else (2 if qs.size() > 24 else 1)
					var f := 0
					while f < qs.size():
						anim.rotation_track_insert_key(t_idx, float(f) / fps, qs[f] as Quaternion)
						f += stride
					track_count += 1

			if tr.has("scale"):
				var scs: Array = tr["scale"]
				if not scs.is_empty():
					var t_idx := anim.add_track(Animation.TYPE_SCALE_3D)
					anim.track_set_path(t_idx, NodePath(path_str))
					anim.track_set_interpolation_type(t_idx, Animation.INTERPOLATION_LINEAR)
					anim.track_set_interpolation_loop_wrap(t_idx, true)
					var stride: int = 2 if scs.size() > 24 else 1
					var f := 0
					while f < scs.size():
						anim.scale_track_insert_key(t_idx, float(f) / fps, scs[f] as Vector3)
						f += stride
					track_count += 1

		if track_count > 0:
			lib.add_animation(StringName(safe), anim)

	return lib if not lib.get_animation_list().is_empty() else null


static func _sanitize_anim_name(clip_name: String, idx: int) -> String:
	var out := ""
	for i in range(clip_name.length()):
		var ch := clip_name[i]
		var ok := (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_"
		out += ch if ok else "_"
	return out if not out.is_empty() else ("anim_%d" % idx)
