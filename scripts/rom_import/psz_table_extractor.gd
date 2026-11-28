class_name PSZTableExtractor
extends RefCounted
## Pure-GDScript extractor for all Phantasy Star Zero gameplay/stage/enemy/item/quest tables.
## Writes core config JSONs to user://rom_data/ and extracts stage collision/setdata/deploy lazily.

const _Formats := preload("res://scripts/rom_import/psz_rom_formats.gd")
const _Builder := preload("res://scripts/rom_import/psz_nsbmd_builder.gd")

const FORMAT_VERSION := 1
const ARM9_BASE := 0x02000000
const OV12_BASE := 0x0211E640

const CATEGORY_NAMES := {
	0: "Unarmed", 1: "Saber", 2: "Sword", 3: "Dagger", 4: "Spear",
	5: "Claw", 6: "Shield", 7: "Double Saber", 8: "Handgun", 9: "Rifle",
	10: "Gunblade", 11: "Mech Gun", 12: "Bazooka", 13: "Laser Cannon",
	14: "Rod", 15: "Wand", 16: "Slicer",
}

const PLAYER_WPN_PREFIXES := {
	0: "00_common", 1: "01_saver", 2: "02_sword", 3: "03_dagger",
	4: "04_spear", 5: "05_claw", 6: "06_shield", 7: "07_d",
	8: "08_handgun", 9: "09_a", 10: "10_shotgun", 11: "11_machinegun",
	12: "12_grenade", 13: "13_l", 14: "14_rod", 15: "15_wand", 16: "16_slicer",
}

const CLASS_NAMES_14 := [
	["HUmar", "Human", "Male", "Hunter"],
	["HUmarl", "Human", "Female", "Hunter"],
	["HUnewm", "Newman", "Male", "Hunter"],
	["HUnewearl", "Newman", "Female", "Hunter"],
	["HUcast", "CAST", "Male", "Hunter"],
	["HUcaseal", "CAST", "Female", "Hunter"],
	["RAmar", "Human", "Male", "Ranger"],
	["RAmarl", "Human", "Female", "Ranger"],
	["RAcast", "CAST", "Male", "Ranger"],
	["RAcaseal", "CAST", "Female", "Ranger"],
	["FOmar", "Human", "Male", "Force"],
	["FOmarl", "Human", "Female", "Force"],
	["FOnewm", "Newman", "Male", "Force"],
	["FOnewearl", "Newman", "Female", "Force"],
]

const STAT_NAMES := {
	0: "none", 1: "atp", 2: "dfp", 3: "ata", 4: "evp", 5: "mst",
	6: "tech_fire", 7: "tech_ice", 8: "tech_lightning", 9: "tech_light",
	10: "tech_dark", 11: "hp_regen", 12: "tech_resta", 13: "pp_regen",
	14: "max_hp", 15: "max_pp", 16: "res_fire", 17: "res_ice",
	18: "res_lightning", 19: "res_light", 20: "res_dark", 21: "res_all",
	24: "res_burn", 25: "res_freeze", 26: "res_stun", 27: "res_poison",
	28: "element_lv", 29: "tech_resta", 45: "pa_save", 46: "crit",
	47: "tech_save", 48: "hp_recovery", 49: "pp_recovery", 50: "exp_boost", 51: "meseta_boost",
}

const UNIT_STAT_NAMES := {
	0: "none", 1: "atp", 2: "dfp", 3: "evp", 4: "ata", 5: "mst",
	15: "max_hp", 16: "max_pp", 17: "hp_recovery", 18: "pp_recovery",
	21: "res_fire", 22: "res_ice", 23: "res_lightning", 24: "res_light",
	25: "res_dark", 26: "res_all", 28: "element_lv", 29: "tech_lv_boost",
	31: "protect_burn", 32: "protect_freeze", 33: "protect_stun",
	34: "protect_confuse", 35: "protect_poison", 36: "protect_slow",
	40: "compress_pa", 41: "pa_save", 43: "tech_save",
}

const TECH_IDS := [
	["tech_foie", "Foie", "Fire", "projectile", "#ff6a2b"],
	["tech_barta", "Barta", "Ice", "line", "#45d8ff"],
	["tech_zonde", "Zonde", "Lightning", "strike", "#ffe84d"],
	["tech_grants", "Grants", "Light", "strike", "#fff4b8"],
	["tech_megid", "Megid", "Dark", "projectile", "#b44dff"],
	["tech_resta", "Resta", "Light", "heal", "#4dff9e"],
	["tech_anti", "Anti", "Light", "cure", "#88ffdd"],
	["tech_shifta", "Shifta", "Fire", "buff_atp", "#ff4d6d"],
	["tech_deband", "Deband", "Ice", "buff_dfp", "#4d9eff"],
	["tech_jellen", "Jellen", "Dark", "debuff_atp", "#d96bff"],
	["tech_zalure", "Zalure", "Dark", "debuff_dfp", "#9f78ff"],
]

const GEN_CONSUMABLE_IDS := [
	"itm_monomate", "itm_dimate", "itm_trimate",
	"itm_monofluid", "itm_difluid", "itm_trifluid",
	"itm_sol_atomizer", "itm_moon_atomizer", "itm_star_atomizer",
	"itm_trap_vision", "itm_scape_doll", "itm_telepipe",
]
const GEN_TRAP_IDS := ["itm_heat_trap", "itm_ice_trap", "itm_light_trap", "itm_heal_trap"]
const GEN_GRINDER_IDS := ["itm_monogrinder", "itm_digrinder", "itm_trigrinder"]
const GEN_MAT_IDS := [
	"itm_hp_material", "itm_pp_material", "itm_power_material",
	"itm_guard_material", "itm_hit_material", "itm_swift_material",
	"itm_mind_material", "itm_mat_unused", "itm_reset_material",
]
const GEN3_SPECIAL_IDS := {
	19: "part_broken_horn", 20: "part_dragon_horn", 21: "part_black_drill", 22: "part_white_drill",
	23: "part_garapython_fang", 24: "part_garahadan_fang", 25: "part_helion_mane", 26: "part_burning_mane",
	27: "part_rohjade_scales", 28: "part_rohcrysta_scales", 29: "part_phobos_shard", 30: "part_black_shard",
	31: "part_slimy_tentacle", 32: "part_squirmy_tentacle", 33: "part_black_barrel", 34: "part_white_barrel",
	36: "part_small_scrap", 37: "part_large_scrap", 38: "part_shining_scrap", 39: "itm_photon_drop",
	40: "itm_soniti_soul", 41: "itm_rappy_soul", 42: "itm_puyo_soul", 43: "itm_femini_soul",
	44: "itm_radam_soul", 45: "itm_arkharz_soul", 46: "itm_lassi_soul", 47: "itm_toppi_soul",
}

const KNOWN_PASSWORD_CODES := {
	1: "57038252", 4: "42942273", 6: "78393594", 9: "51396877",
	10: "71625792", 11: "91856189", 12: "55310215", 14: "31710109",
	17: "34701424", 18: "47757197", 19: "94756843",
}

const RETAIL_SPECIES_IDS := [
	"sample", "lizard", "vulture", "snake", "snake_rare", "lion", "lion_rare",
	"hyena", "hyena_rare", "frog", "frog_rare", "seal", "seal_rare", "roc", "roc_rare",
	"rabbit", "rabbit_rare", "deer", "wolf", "gorilla", "gorilla_rare", "gorilla_female",
	"mole", "bat", "bat_blue", "tiger", "armadillo", "armadillo_rare",
	"shrimp", "shrimp_rare", "frog_bomb", "quad", "quad_rare", "orangutan", "orangutan_rare",
	"shooter", "shooter_leader", "board", "board_green", "board_blue", "tank", "tank_rare",
	"circle", "circle_black", "leg", "leg_black", "lower", "lower_black",
	"swordman", "swordman_b", "swordman_rare", "swordman_rare_b",
	"rappy", "rappy_blue", "rappy_red", "booma", "jigobooma",
	"mother", "mother_sword", "mother_gun", "mother_tech",
	"boss_dragon", "boss_octopus", "boss_robot", "", "boss_robot_cmb",
	"boss_mother", "boss_mother_piece", "boss_darkfalz",
]

const ROM_ENEMY_META := {
	"lizard": ["01", "Ghowl"], "vulture": ["01", "Vulkure"],
	"snake": ["01", "Garapython"], "snake_rare": ["01", "Garahadan"],
	"lion": ["01", "Helion"], "lion_rare": ["01", "Blaze Helion"],
	"hyena": ["01", "Korse"], "hyena_rare": ["01", "Akorse"],
	"boss_dragon": ["01", "Reyburn"],
	"frog": ["02", "Porel"], "frog_rare": ["02", "Pomarr"],
	"seal": ["02", "Tormatible"], "seal_rare": ["02", "Girtablulu"],
	"roc": ["02", "Pelcatobur"], "roc_rare": ["02", "Pelcatraz"],
	"boss_octopus": ["02", "Octo Diablo"],
	"rabbit": ["03", "Usanny"], "rabbit_rare": ["03", "Usanimere"],
	"deer": ["03", "Reyhound"], "wolf": ["03", "Stagg"],
	"gorilla": ["03", "Hildegigas"], "gorilla_female": ["03", "Hildeghana"],
	"gorilla_rare": ["03", "Hildegigas R"],
	"mole": ["04", "Rumole"], "bat": ["04", "Batt"], "bat_blue": ["04", "Bullbatt"],
	"tiger": ["04", "Zaphobos"], "armadillo": ["04", "Rohjade"], "armadillo_rare": ["04", "Rohcrysta"],
	"shrimp": ["05", "Bolix"], "shrimp_rare": ["05", "Goldix"],
	"frog_bomb": ["05", "Hypao"], "quad": ["05", "Korze"], "quad_rare": ["05", "Akorze"],
	"orangutan": ["05", "Froutang"], "orangutan_rare": ["05", "Frunaked"],
	"boss_robot": ["05", "Chaos & Mobius"],
	"shooter": ["06", "Kapantha"], "shooter_leader": ["06", "Kapantha Leader"],
	"board": ["06", "Finjer R"], "board_green": ["06", "Finjer G"], "board_blue": ["06", "Finjer B"],
	"tank": ["06", "Arkzein"], "tank_rare": ["06", "Arkzein R"],
	"boss_robot_cmb": ["06", "Humilias"],
	"circle": ["07", "Eulid"], "circle_black": ["07", "Eulidveil"],
	"leg": ["07", "Eulad"], "leg_black": ["07", "Euladveil"],
	"lower": ["07", "Zelen"], "lower_black": ["07", "Zelenveil"],
	"swordman": ["07", "Phobos"], "swordman_b": ["07", "Phobos B"],
	"swordman_rare": ["07", "Phobos Dyna"], "swordman_rare_b": ["07", "Phobos Dyna B"],
	"boss_mother": ["07", "Mother Trinity"], "boss_mother_piece": ["07", "Trinity Bit"],
	"boss_darkfalz": ["07", "Dark Falz"],
	"rappy": ["08", "Rappy"], "rappy_blue": ["08", "Al Rappy"], "rappy_red": ["08", "Rab Rappy"],
	"booma": ["08", "Booma Origin"], "jigobooma": ["08", "Gigobooma"],
	"mother": ["08", "Heaven's Mother"], "mother_sword": ["08", "Blade Mother"],
	"mother_gun": ["08", "Shot Mother"], "mother_tech": ["08", "Force Mother"],
}


static func extract_core_tables(rom, progress_cb: Callable = Callable()) -> Dictionary:
	var arm9: PackedByteArray = rom.read_arm9()
	var ov12: PackedByteArray = rom.read_overlay(12)
	var nsec: Array = _Formats.decode_bin21(rom.read_file("item/text/name.bin"))
	var esec: Array = _Formats.decode_bin21(rom.read_file("item/text/expl.bin"))

	_report(progress_cb, 0.08, "Extracting Photon Arts, Weapons, Armors & Items...")
	var desc_to_id: Dictionary = _extract_items_combat_and_sets(rom, arm9, nsec, esec)

	_report(progress_cb, 0.20, "Extracting Weapon Timing & PA Effects...")
	_extract_weapon_timing_and_effects(rom)

	_report(progress_cb, 0.34, "Extracting 67 Enemies & Animation Hitbox Windows...")
	var enemies := _extract_enemies_and_events(rom, arm9)

	_report(progress_cb, 0.50, "Extracting Drop & Shop Tables...")
	_extract_drops_and_shops(rom, desc_to_id, nsec, arm9, ov12)

	_report(progress_cb, 0.62, "Extracting Classes, Mags, Tower & APC Partners...")
	_extract_mag_tower_classes_apc_passwords(rom, desc_to_id, nsec, arm9, ov12)

	_report(progress_cb, 0.74, "Extracting Quests, Area Registry, Enemy Groups & UI Text...")
	_extract_quests_areas_groups_ui(rom, enemies)

	write_manifest(rom)
	return {"enemies": enemies.size(), "items_mapped": desc_to_id.size()}


static func write_manifest(rom) -> void:
	var sha: String = rom.sha256
	if sha.is_empty():
		sha = rom.compute_sha256()
		rom.sha256 = sha
	var manifest := {
		"format_version": FORMAT_VERSION,
		"game_code": rom.game_code,
		"title": rom.title,
		"sha256": sha,
		"imported_at": Time.get_datetime_string_from_system(true),
	}
	_write_json("user://rom_data/import_manifest.json", manifest)


static func _report(cb: Callable, pct: float, msg: String) -> void:
	if cb.is_valid():
		cb.call(pct, msg)


static func _s8(v: int) -> int:
	return (v - 256) if v >= 128 else v


static func _s7(v: int) -> int:
	var x: int = v & 0x7F
	return (x - 128) if (x & 0x40) != 0 else x


static func _write_json(path: String, data: Variant) -> void:
	var dir_path := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var fa := FileAccess.open(path, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(data))
		fa.close()


static func _resolve_text_desc(desc: Array, nsec: Array, unk_bc: Array, unk_b8: Array) -> String:
	var b0: int = int(desc[0]); var b1: int = int(desc[1])
	var b2: int = int(desc[2]); var b3: int = int(desc[3])
	if b0 == 0:
		if b1 == 17:
			return str(nsec[87][b3]) if (87 < nsec.size() and b3 < nsec[87].size()) else ("Mag_%d" % b3)
		if b1 >= 1 and b1 <= 16 and b3 < unk_bc.size():
			var sk: int = int(unk_bc[b3]) + b1 - 1
			if sk < nsec.size() and b2 < nsec[sk].size():
				return str(nsec[sk][b2])
	elif b0 == 1:
		if b3 < unk_b8.size():
			var sk: int = int(unk_b8[b3]) + b1
			if sk < nsec.size() and b2 < nsec[sk].size():
				return str(nsec[sk][b2])
	elif b0 == 2:
		if 80 < nsec.size() and b2 < nsec[80].size():
			return str(nsec[80][b2])
	elif b0 == 3:
		var sk: int = 81 + b1
		if sk < nsec.size() and b2 < nsec[sk].size():
			return str(nsec[sk][b2])
	return "Item_%d_%d_%d_%d" % [b0, b1, b2, b3]


static func _parse_value_rel(raw: PackedByteArray) -> Dictionary:
	var ds: Dictionary = _Formats.parse_dsif(raw)
	if ds.is_empty():
		return {}
	var doff: int = int(ds["data_off"])
	var roff: int = int(ds["root_off"])
	var noff: int = int(ds["nof0_off"])
	var prices: Dictionary = {}
	for cat in range(4):
		var rows: int = raw.decode_u32(roff + cat * 12)
		var cols: int = raw.decode_u32(roff + cat * 12 + 4)
		var ptr: int = raw.decode_u32(roff + cat * 12 + 8)
		for r in range(rows):
			for c in range(cols):
				var goff: int = doff + ptr + (r * cols + c) * 8
				if goff + 8 > noff:
					continue
				var buy: int = raw.decode_u32(goff)
				var off_items: int = raw.decode_u32(goff + 4)
				var cnt: int = buy & 0xFFFF
				if off_items != 0 and off_items < noff - doff:
					for sub in range(cnt):
						var pos: int = doff + off_items + sub * 8
						if pos + 8 <= noff:
							var bp: int = raw.decode_s32(pos)
							var sp: int = raw.decode_s32(pos + 4)
							var key: String
							if cat == 0: key = "0:%d:%d:%d" % [c, sub, r]
							elif cat == 1: key = "1:%d:%d:%d" % [c, sub, r]
							elif cat == 2: key = "2:0:%d:0" % sub
							else: key = "3:%d:%d:0" % [c, sub]
							prices[key] = [bp, sp]
	return prices


static func _narc_to_dict(rom, nitro_path: String) -> Dictionary:
	var ents: Array[Dictionary] = _Formats.parse_narc(rom.read_file(nitro_path))
	var out: Dictionary = {}
	for e in ents:
		out[str(e["name"])] = e["data"]
	return out


static func _zarc_to_dict(rom, nitro_path: String) -> Dictionary:
	var ents: Array[Dictionary] = _Formats.parse_zarc(rom.read_file(nitro_path))
	var out: Dictionary = {}
	for e in ents:
		out[str(e["name"])] = e["data"]
	return out


static func _desc_key(b0: int, b1: int, b2: int, b3: int) -> String:
	return "%d:%d:%d:%d" % [b0, b1, b2, b3]


# =============================================================================
# 1. Photon Arts, Items, Equipment, Techniques & Set Bonuses
# =============================================================================

static func _extract_items_combat_and_sets(rom, arm9: PackedByteArray, nsec: Array, esec: Array) -> Dictionary:
	var unk_b8 := [arm9[0x0FB4B8], arm9[0x0FB4B9], arm9[0x0FB4BA], arm9[0x0FB4BB]]
	var unk_bc := [arm9[0x0FB4BC], arm9[0x0FB4BD], arm9[0x0FB4BE], arm9[0x0FB4BF]]
	var sh1 := _narc_to_dict(rom, "item/shop/shop1.narc")
	var val_prices := _parse_value_rel(sh1.get("value.rel", PackedByteArray()))

	# Photon Arts
	var pa_cats: Array = []
	var pa_by_cat_var: Dictionary = {}
	for cat in range(1, 17):
		var cat_name: String = CATEGORY_NAMES[cat]
		var pa_names: Array = nsec[88 + cat] if (88 + cat) < nsec.size() else ["PA1", "PA2", "PA3"]
		var arts: Array = []
		for v in range(1, 4):
			var idx: int = (v - 1) + 3 * (cat - 1)
			var off: int = 0x0F3250 + idx * 7
			var pwr: int = arm9[off]
			var ata: int = arm9[off + 1]
			var pp: int = arm9[off + 2]
			var tgt_d: int = _s8(arm9[off + 3])
			var chg: int = arm9[off + 4]
			var rng8: int = arm9[off + 5]
			var arc: int = arm9[off + 6]
			var nm: String = str(pa_names[v - 1]) if (v - 1) < pa_names.size() else ("%s PA %d" % [cat_name, v])
			var art_rec := {
				"variant": v, "name": nm, "power_pct": pwr, "mult": snappedf(float(pwr) / 100.0, 0.0001),
				"ata_pct": ata, "pp_cost": pp, "target_delta": tgt_d,
				"charge_units": chg, "charge_frames": 10 * chg,
				"range_m": snappedf(float(rng8) / 8.0, 0.001), "arc_deg": arc,
				"hits": clampi(1 + int(maxi(0, tgt_d) / 2), 1, 6) if pwr > 0 else 1,
			}
			arts.append(art_rec)
			pa_by_cat_var["%d:%d" % [cat, v]] = art_rec
		pa_cats.append({"id": cat - 1, "cat_id": cat, "category": cat_name, "arts": arts})

	var u_off: int = 0x0F33A0
	var unarmed_pa := {
		"name": "Unarmed PA",
		"power_pct": arm9[u_off], "ata_pct": arm9[u_off + 1], "pp_cost": arm9[u_off + 2],
		"target_delta": _s8(arm9[u_off + 3]), "charge_units": arm9[u_off + 4],
		"charge_frames": 10 * arm9[u_off + 4],
		"range_m": snappedf(float(arm9[u_off + 5]) / 8.0, 0.001), "arc_deg": arm9[u_off + 6],
	}
	_write_json("user://rom_data/config/photon_arts.json", {"categories": pa_cats, "unarmed": unarmed_pa})

	# Weapon model index from weapon.zarc & weapon_id.narc
	var wz: Array[Dictionary] = _Formats.parse_zarc(rom.read_file("item/weapon.zarc"))
	var available_glbs: Dictionary = {}
	var sorted_glbs: Array[String] = []
	for went in wz:
		var wn := str(went["name"])
		if _Formats._magic_eq(went["data"], 0, "BMD0"):
			var st := wn.get_basename()
			available_glbs[st] = true
			sorted_glbs.append(st)
	sorted_glbs.sort()

	var wid_arc := _narc_to_dict(rom, "item/weapon_id.narc")
	var wid_files := {
		1: "weapon_id_01saber.rel", 2: "weapon_id_02sword.rel", 3: "weapon_id_03dagger.rel", 4: "weapon_id_04spear.rel",
		5: "weapon_id_05craw.rel", 6: "weapon_id_06shield.rel", 7: "weapon_id_07wsaber.rel", 8: "weapon_id_08handgun.rel",
		9: "weapon_id_09rifle.rel", 10: "weapon_id_10gunbrade.rel", 11: "weapon_id_11machinegun.rel", 12: "weapon_id_12bazooka.rel",
		13: "weapon_id_13launcher.rel", 14: "weapon_id_14rod.rel", 15: "weapon_id_15wand.rel", 16: "weapon_id_16slicer.rel",
	}
	var wpn_model_map: Dictionary = {}
	var cat_fallback_glb: Dictionary = {}
	for cat: int in wid_files.keys():
		var b: PackedByteArray = wid_arc.get(wid_files[cat], PackedByteArray())
		if b.is_empty():
			continue
		var ds: Dictionary = _Formats.parse_dsif(b)
		var ro: int = int(ds["root_off"])
		var noff: int = int(ds["nof0_off"])
		var slot: int = 0
		for t in range(4):
			var t_cnt: int = b[ro + t]
			for sub in range(t_cnt):
				var pos: int = ro + 4 + slot * 8
				if pos + 8 <= noff:
					var w0: int = b.decode_u32(pos)
					var m_idx: int = w0 & 0x3FF
					if m_idx < wz.size():
						var st: String = str(wz[m_idx]["name"]).get_basename()
						var path := ""
						if available_glbs.has(st):
							path = "res://assets/weapons/%s.glb" % st
						else:
							var pref: String = st.substr(0, mini(3, st.length()))
							for g in sorted_glbs:
								if g.begins_with(pref):
									path = "res://assets/weapons/%s.glb" % g
									break
						if not path.is_empty():
							wpn_model_map["%d:%d:%d" % [cat, t, sub]] = path
							if not cat_fallback_glb.has(cat):
								cat_fallback_glb[cat] = path
				slot += 1

	# Weapons: wpnprm.rel + wpneqprm.zarc
	var wb: PackedByteArray = _Formats.decompress_zpr(rom.read_file("item/wpnprm.rel"))
	var wds: Dictionary = _Formats.parse_dsif(wb)
	var wdo: int = int(wds["data_off"])
	var wro: int = int(wds["root_off"])
	var tiers: Array[int] = []
	for i in range(68):
		tiers.append(wb.decode_u16(wro + 4 + i * 2))
	var nibs: PackedByteArray = wb.slice(wdo + 0x1048, wdo + 0x10F8)

	var weq_arc := _zarc_to_dict(rom, "item/wpneqprm.zarc")
	var weq_tables: Dictionary = {}
	for cat in range(17):
		var eb: PackedByteArray = weq_arc.get("wpnprm%02d.rel" % cat, PackedByteArray())
		if eb.is_empty():
			continue
		var eds: Dictionary = _Formats.parse_dsif(eb)
		var edo: int = int(eds["data_off"])
		var ero: int = int(eds["root_off"])
		var e_p: int = eb.decode_u32(ero)
		var pa_p: int = eb.decode_u32(ero + 4)
		var cnt: int = int((pa_p - e_p) / 18)
		var recs: Array[PackedByteArray] = []
		for i in range(cnt):
			recs.append(eb.slice(edo + e_p + i * 18, edo + e_p + (i + 1) * 18))
		var n_ang: int = int((ero - edo - pa_p) / 2)
		var angles: Array[float] = []
		for i in range(n_ang):
			angles.append(snappedf(float(eb.decode_u16(edo + pa_p + i * 2)) * 360.0 / 65536.0, 0.01))
		weq_tables[cat] = [recs, angles]

	var elem_names: Array = nsec[88] if 88 < nsec.size() else []
	var weapons: Array = []
	var desc_to_id: Dictionary = {}
	var flat: int = 0
	for cat in range(1, 17):
		var cat_name: String = CATEGORY_NAMES[cat]
		var eq_tbl: Array = weq_tables[cat]
		var eq_recs: Array = eq_tbl[0]
		var eq_angles: Array = eq_tbl[1]
		var cat_local_idx: int = 0
		for t in range(4):
			var idx: int = t + cat * 4
			var s_off: int = tiers[idx]
			var e_off: int = tiers[idx + 1] if idx + 1 < 68 else 346
			var sec_idx: int = int(unk_bc[t]) + cat - 1
			var nm_sec: Array = nsec[sec_idx] if sec_idx < nsec.size() else []
			var ex_sec: Array = esec[sec_idx] if sec_idx < esec.size() else []
			for sub in range(e_off - s_off):
				var roff12: int = wdo + 16 + flat * 12
				var w0: int = wb.decode_u32(roff12)
				var max_grind: int = wb[roff12 + 4]
				var b5: int = wb[roff12 + 5]
				var req_lv: int = wb[roff12 + 7]
				var u8_v: int = wb.decode_u16(roff12 + 8)
				var u10_v: int = wb.decode_u16(roff12 + 10)
				var prim_max_12: int = w0 & 0xFFF
				var flag12: int = (w0 >> 12) & 1
				var model_selector: int = (w0 >> 13) & 0x1F
				var class_mask: int = (w0 >> 20) & 0x7F
				var fixed_elem: int = b5 & 31
				var max_elem_lv: int = (b5 >> 5) & 7
				var pa_var_cfg: int = (u8_v >> 6) & 0xF
				var set_id: int = (u8_v >> 10) & 0x3F
				var ata_w: int = u10_v & 0x7FF
				var rarity: int = ((u10_v >> 11) & 7) + 1
				var nibble: int = (nibs[int(flat / 2)] >> (4 * (flat % 2))) & 0xF

				var eq18: PackedByteArray = eq_recs[cat_local_idx]
				var p_min: int = eq18.decode_s16(0)
				var p_max: int = eq18.decode_s16(2)
				var eq_ata: int = eq18.decode_u16(4)
				var ang_bits: int = eq18.decode_u16(6)
				var rng_8: int = eq18[8]
				var max_tgt: int = eq18[9]
				var elem_proc: int = _s8(eq18[11])
				var s_vals := [_s8(eq18[13]), _s8(eq18[14]), _s8(eq18[15])]
				var u_sids: int = eq18.decode_u16(16)
				var stat_bonuses: Dictionary = {}
				var tech_boosts: Dictionary = {}
				for k in range(3):
					var sid: int = (u_sids >> (5 * k)) & 31
					if k == 2 and sid != 0:
						sid += 44
					if sid != 0 and s_vals[k] != 0:
						var snm: String = str(STAT_NAMES.get(sid, "stat_%d" % sid))
						if snm.begins_with("tech_"):
							tech_boosts[snm] = int(tech_boosts.get(snm, 0)) + int(s_vals[k])
						else:
							stat_bonuses[snm] = int(stat_bonuses.get(snm, 0)) + int(s_vals[k])

				var a_idxs := [ang_bits & 31, (ang_bits >> 5) & 31, (ang_bits >> 10) & 31]
				var hit_angles := [
					eq_angles[a_idxs[2]] if a_idxs[2] < eq_angles.size() else 45.0,
					eq_angles[a_idxs[1]] if a_idxs[1] < eq_angles.size() else 45.0,
					eq_angles[a_idxs[0]] if a_idxs[0] < eq_angles.size() else 45.0,
				]

				var is_tech_wpn: bool = (cat >= 14 and cat <= 16)
				var atp_min: int = 0 if is_tech_wpn else p_min
				var atp_max: int = 0 if is_tech_wpn else p_max
				var mst_min: int = p_min if is_tech_wpn else 0
				var mst_max: int = p_max if is_tech_wpn else 0
				if stat_bonuses.has("mst"):
					mst_min += int(stat_bonuses["mst"])
					mst_max += int(stat_bonuses["mst"])

				var nm: String = str(nm_sec[sub]) if sub < nm_sec.size() else ("%s_%d_%d" % [cat_name, t, sub])
				var dtxt: String = str(ex_sec[sub]) if sub < ex_sec.size() else ""
				var dkey := _desc_key(0, cat, sub, t)
				var vp: Array = val_prices.get(dkey, [0, -1])
				var buy_p: int = int(vp[0]); var sell_ov: int = int(vp[1])
				var wid := "wpn_%03d" % flat
				desc_to_id[dkey] = wid

				var pa_nm := ""
				if pa_var_cfg >= 1 and pa_var_cfg <= 3 and pa_by_cat_var.has("%d:%d" % [cat, pa_var_cfg]):
					pa_nm = str(pa_by_cat_var["%d:%d" % [cat, pa_var_cfg]]["name"])
				elif pa_var_cfg == 4:
					pa_nm = "Random"

				var fixed_elem_name := ""
				if fixed_elem != 0 and fixed_elem != 21 and fixed_elem >= 1 and fixed_elem <= elem_names.size():
					fixed_elem_name = str(elem_names[fixed_elem - 1])
				elif fixed_elem == 21:
					fixed_elem_name = "Random"

				var model_path: String = str(wpn_model_map.get("%d:%d:%d" % [cat, t, model_selector],
					wpn_model_map.get("%d:%d:%d" % [cat, t, sub], cat_fallback_glb.get(cat, "res://assets/weapons/wsac01_1_o.glb"))))

				weapons.append({
					"id": wid, "rom_index": flat, "desc_bytes": [0, cat, sub, t],
					"name": nm, "description": dtxt, "category": cat_name, "cat_id": cat,
					"tier": t, "sub_id": sub, "rarity": rarity,
					"atp_min": atp_min, "atp_max": atp_max, "atp": atp_max if not is_tech_wpn else p_max,
					"mst_min": mst_min, "mst_max": mst_max, "mst": mst_max,
					"ata": eq_ata if eq_ata != 0 else ata_w,
					"dfp": int(stat_bonuses.get("dfp", 0)), "evp": int(stat_bonuses.get("evp", 0)),
					"crit_bonus": int(stat_bonuses.get("crit", 0)),
					"stat_bonuses": stat_bonuses, "tech_boosts": tech_boosts,
					"range_m": snappedf(float(rng_8) / 8.0, 0.001), "max_targets": maxi(1, max_tgt),
					"hit_angles_deg": hit_angles, "max_grind": max_grind,
					"fixed_element": fixed_elem, "fixed_element_name": fixed_elem_name,
					"max_element_lv": max_elem_lv, "element_proc_rate": elem_proc,
					"class_mask": class_mask, "req_lv": req_lv, "set_id": set_id,
					"pa_variant": pa_var_cfg, "pa": pa_nm, "nibble": nibble,
					"flag12": flag12, "model_selector": model_selector, "prim_max_raw": prim_max_12,
					"model": model_path, "price": buy_p,
					"sell_price": sell_ov if sell_ov > 0 else maxi(1, int(buy_p / 10)),
				})
				flat += 1
				cat_local_idx += 1

	# Armors: proprm.rel (58 x 16B)
	var pb: PackedByteArray = _Formats.decompress_zpr(rom.read_file("item/proprm.rel"))
	var pds: Dictionary = _Formats.parse_dsif(pb)
	var pdo: int = int(pds["data_off"])
	var pro: int = int(pds["root_off"])
	var armors: Array = []
	for a in range(4):
		for b in range(4):
			var s_i: int = pb[pro + 4 + b + 4 * a]
			var e_i: int = pb[pro + 4 + b + 4 * a + 1]
			var sk: int = int(unk_b8[b]) + a
			var nm_sec: Array = nsec[sk] if sk < nsec.size() else []
			var ex_sec: Array = esec[sk] if sk < esec.size() else []
			for sub in range(e_i - s_i):
				var flat_i: int = s_i + sub
				var ao: int = pdo + 16 + flat_i * 16
				var u0: int = pb.decode_u16(ao)
				var u1: int = pb.decode_u16(ao + 2)
				# 5-byte LE bitfield (40 bits, avoids overflow)
				var lo32: int = pb.decode_u32(ao + 4)
				var hi8: int = pb[ao + 8]
				var max_g: int = pb[ao + 9]
				var set_id: int = pb[ao + 10]
				var sv0: int = _s8(pb[ao + 11])
				var sv1: int = _s8(pb[ao + 12])
				var min_lv: int = pb[ao + 13]
				var u7: int = pb.decode_u16(ao + 14)

				var rarity: int = (u0 & 7) + 1
				var dfp: int = (u0 >> 6) & 0x3FF
				var evp: int = u1 & 0x3FF
				var slots: int = mini(4, (u1 >> 10) & 7)
				var sid1_raw: int = (u1 >> 13) & 7
				var sid1: int = (sid1_raw + 44) if sid1_raw != 0 else 0
				var sid0: int = lo32 & 0xF
				var res_vals: Array[int] = []
				for k in range(5):
					var bit_pos: int = 4 + 7 * k
					var v7: int = 0
					if bit_pos + 7 <= 32:
						v7 = (lo32 >> bit_pos) & 0x7F
					elif bit_pos < 32:
						var take_lo: int = 32 - bit_pos
						v7 = ((lo32 >> bit_pos) | ((hi8 & ((1 << (7 - take_lo)) - 1)) << take_lo)) & 0x7F
					else:
						v7 = (hi8 >> (bit_pos - 32)) & 0x7F
					res_vals.append(_s7(v7))
				var stat_b: Dictionary = {}
				for pair in [[sid0, sv0], [sid1, sv1]]:
					var s_id: int = int(pair[0]); var s_val: int = int(pair[1])
					if s_id != 0 and s_val != 0:
						var snm: String = str(STAT_NAMES.get(s_id, "stat_%d" % s_id))
						stat_b[snm] = int(stat_b.get(snm, 0)) + s_val
				var nm: String = str(nm_sec[sub]) if sub < nm_sec.size() else ("Armor_%d_%d_%d" % [a, b, sub])
				var dtxt: String = str(ex_sec[sub]) if sub < ex_sec.size() else ""
				var dkey := _desc_key(1, a, sub, b)
				var vp: Array = val_prices.get(dkey, [0, -1])
				var buy_p: int = int(vp[0]); var sell_ov: int = int(vp[1])
				var aid := "arm_%03d" % flat_i
				if nm != "0" and a < 3:
					desc_to_id[dkey] = aid
				armors.append({
					"id": aid, "rom_index": flat_i, "desc_bytes": [1, a, sub, b],
					"name": nm, "description": dtxt, "subtype": a, "tier": b,
					"rarity": rarity, "min_lv": min_lv, "dfp": dfp, "evp": evp,
					"max_grind": max_g, "slots": slots,
					"resists": {
						"fire": res_vals[0], "ice": res_vals[1], "lightning": res_vals[2],
						"light": res_vals[3], "dark": res_vals[4],
					},
					"set_id": set_id, "class_mask": (u7 >> 2) & 0x7F, "stat_bonuses": stat_b,
					"placeholder": (nm == "0" or a == 3), "price": buy_p,
					"sell_price": sell_ov if sell_ov > 0 else maxi(1, int(buy_p / 10)),
				})

	# Units: uniprm.rel (94 x 9B)
	var ub: PackedByteArray = _Formats.decompress_zpr(rom.read_file("item/uniprm.rel"))
	var uds: Dictionary = _Formats.parse_dsif(ub)
	var udo: int = int(uds["data_off"])
	var uro: int = int(uds["root_off"])
	var u_cnt: int = ub.decode_u32(uro + 4)
	var units: Array = []
	for i in range(u_cnt):
		var uo: int = udo + 16 + i * 9
		var b0: int = ub[uo]
		var sv2: int = _s8(ub[uo + 1])
		var s0: int = ub[uo + 2]
		var s1: int = ub[uo + 3]
		var sv0: int = _s8(ub[uo + 5])
		var sv1: int = _s8(ub[uo + 6])
		var sid2_raw: int = (b0 >> 5) & 7
		var s2: int = (sid2_raw + 44) if sid2_raw != 0 else 0
		var rarity: int = mini(7, (b0 & 0x1F) + 1)
		var effects: Array = []
		for pair in [[s0, sv0], [s1, sv1], [s2, sv2]]:
			var sid: int = int(pair[0]); var sv: int = int(pair[1])
			if sid == 0:
				continue
			if sv != 0 or (sid >= 31 and sid <= 36):
				effects.append({"stat_id": sid, "stat": str(UNIT_STAT_NAMES.get(sid, "stat_%d" % sid)), "value": sv if sv != 0 else 1})
		var nm: String = str(nsec[80][i]) if i < nsec[80].size() else ("Unit_%d" % i)
		var dtxt: String = str(esec[80][i]) if (80 < esec.size() and i < esec[80].size()) else ""
		var dkey := _desc_key(2, 0, i, 0)
		var vp: Array = val_prices.get(dkey, [0, -1])
		var buy_p: int = int(vp[0]); var sell_ov: int = int(vp[1])
		var uid := "uni_%03d" % i
		if nm != "0":
			desc_to_id[dkey] = uid
		units.append({
			"id": uid, "rom_index": i, "desc_bytes": [2, 0, i, 0],
			"name": nm, "description": dtxt, "rarity": rarity, "effects": effects,
			"stat": effects[0]["stat"] if not effects.is_empty() else "none",
			"bonus": effects[0]["value"] if not effects.is_empty() else 0,
			"placeholder": (nm == "0"), "price": buy_p,
			"sell_price": sell_ov if sell_ov > 0 else maxi(1, int((buy_p * 20) / 100)),
		})

	# General items: genprm.rel (87 x 4B across 6 sub-categories)
	var gb: PackedByteArray = _Formats.decompress_zpr(rom.read_file("item/genprm.rel"))
	var gds: Dictionary = _Formats.parse_dsif(gb)
	var gdo: int = int(gds["data_off"])
	var gro: int = int(gds["root_off"])
	var consumables: Array = []
	var traps: Array = []
	var elements_list: Array = []
	var grinders: Array = []
	var materials: Array = []
	var parts_souls: Array = []
	for cat in range(6):
		var s_i: int = gb[gro + 4 + cat]
		var e_i: int = gb[gro + 4 + cat + 1]
		for sub in range(e_i - s_i):
			var go: int = gdo + 16 + (s_i + sub) * 4
			var nm: String = str(nsec[81 + cat][sub]) if (81 + cat < nsec.size() and sub < nsec[81 + cat].size()) else ("Gen_%d_%d" % [cat, sub])
			var dkey := _desc_key(3, cat, sub, 0)
			var vp: Array = val_prices.get(dkey, [0, -1])
			var buy_p: int = int(vp[0]); var sell_ov: int = int(vp[1])
			var gid := "gen_%d_%02d" % [cat, sub]
			if cat == 0 and sub < GEN_CONSUMABLE_IDS.size(): gid = GEN_CONSUMABLE_IDS[sub]
			elif cat == 1: gid = "disk_%02d" % sub
			elif cat == 2 and sub < GEN_TRAP_IDS.size(): gid = GEN_TRAP_IDS[sub]
			elif cat == 3: gid = str(GEN3_SPECIAL_IDS.get(sub, "elm_%02d" % sub))
			elif cat == 4 and sub < GEN_GRINDER_IDS.size(): gid = GEN_GRINDER_IDS[sub]
			elif cat == 5 and sub < GEN_MAT_IDS.size(): gid = GEN_MAT_IDS[sub]
			desc_to_id[dkey] = gid
			var dtxt: String = str(esec[82 + cat][sub]) if (82 + cat < esec.size() and sub < esec[82 + cat].size()) else ""
			var entry := {
				"id": gid, "rom_index": s_i + sub, "sub_category": cat, "sub_id": sub,
				"desc_bytes": [3, cat, sub, 0], "name": nm, "description": dtxt,
				"raw_bytes": [gb[go], gb[go + 1], gb[go + 2], gb[go + 3]],
				"max_stack": 10 if (cat in [0, 2, 4, 5] or sub == 39) else 99,
				"price": buy_p, "sell_price": sell_ov if sell_ov > 0 else maxi(1, int(buy_p / 10)),
			}
			if cat == 0:
				if sub in [0, 1, 2]:
					entry["effect"] = "heal_hp_pct"; entry["power"] = [30, 60, 100][sub]
				elif sub in [3, 4, 5]:
					entry["effect"] = "heal_pp_pct"; entry["power"] = [30, 60, 100][sub - 3]
				elif sub == 6: entry["effect"] = "cure_status"
				elif sub == 7: entry["effect"] = "revive_ally"
				elif sub == 8:
					entry["effect"] = "heal_party_hp_pct"; entry["power"] = 100
				elif sub == 9: entry["effect"] = "reveal_traps"
				elif sub == 10: entry["effect"] = "auto_revive"
				elif sub == 11: entry["effect"] = "return_city"
				consumables.append(entry)
			elif cat == 2:
				entry["effect"] = "trap"
				traps.append(entry); consumables.append(entry)
			elif cat == 3:
				if sub < 19:
					entry["effect"] = "element_unit"; elements_list.append(entry)
				else:
					entry["effect"] = "special_material"; parts_souls.append(entry)
				consumables.append(entry)
			elif cat == 4:
				entry["effect"] = "grind"; entry["power"] = sub + 1
				grinders.append(entry); consumables.append(entry)
			elif cat == 5:
				entry["effect"] = "material"; entry["power"] = 2 if (sub == 0 or sub == 1) else 1
				materials.append(entry); consumables.append(entry)

	# Techniques: 11 x 15 x 14B at 0x0F33B0
	var techniques: Array = []
	for t_idx in range(TECH_IDS.size()):
		var tmeta: Array = TECH_IDS[t_idx]
		var levels: Array = []
		for lv in range(1, 16):
			var loff: int = 0x0F33B0 + (t_idx * 15 + lv - 1) * 14
			levels.append({
				"level": lv,
				"normal": {
					"power": arm9[loff + 0], "pp_cost": arm9[loff + 1], "targets_or_val": arm9[loff + 2],
					"range_m": snappedf(float(arm9[loff + 3]) / 8.0, 0.001), "se_lv": arm9[loff + 4], "se_chance": arm9[loff + 5],
				},
				"charged": {
					"power": arm9[loff + 6], "pp_cost": arm9[loff + 7], "targets_or_val": arm9[loff + 8],
					"range_m": snappedf(float(arm9[loff + 9]) / 8.0, 0.001), "se_lv": arm9[loff + 10], "se_chance": arm9[loff + 11],
				},
				"charge_param": arm9[loff + 12], "effect_delay": arm9[loff + 13],
			})
		var lv1: Dictionary = levels[0]["normal"]
		techniques.append({
			"id": tmeta[0], "tech_id": t_idx, "name": tmeta[1], "element": tmeta[2],
			"type": tmeta[3], "color": tmeta[4], "pp_cost": lv1["pp_cost"],
			"power": maxf(1.0, snappedf(float(lv1["power"]) / 100.0, 0.01)), "levels": levels,
		})

	var max_tech_levels: Array = []
	for t in range(11):
		var row: Array = []
		for c in range(7):
			row.append(arm9[0x0F3010 + t * 7 + c])
		max_tech_levels.append(row)
	var class_archetype_map: Array = []
	for i in range(9):
		class_archetype_map.append(_s8(arm9[0x0F2FD8 + i]))
	var force_mults: Array = []
	for r in range(4):
		var row: Array = []
		for c in range(6):
			row.append(snappedf(float(arm9.decode_s16(0x0F5914 + r * 12 + c * 2)) / 4096.0, 0.0001))
		force_mults.append(row)

	var set_bonuses: Array = []
	for i in range(32):
		var so: int = 0x0F3110 + i * 10
		set_bonuses.append({
			"set_id": i + 1, "atp": arm9.decode_s16(so), "dfp": arm9.decode_s16(so + 2),
			"ata": arm9.decode_s16(so + 4), "evp": arm9.decode_s16(so + 6), "mst": arm9.decode_s16(so + 8),
		})
	_write_json("user://rom_data/config/set_bonuses.json", {"sets": set_bonuses})

	var aliases := {
		"wpn_saber": "wpn_000", "wpn_sword": "wpn_027", "wpn_dagger": "wpn_048", "wpn_spear": "wpn_066",
		"wpn_claw": "wpn_087", "wpn_shield": "wpn_106", "wpn_double_saber": "wpn_129", "wpn_handgun": "wpn_152",
		"wpn_rifle": "wpn_175", "wpn_gunblade": "wpn_203", "wpn_mechgun": "wpn_223", "wpn_bazooka": "wpn_242",
		"wpn_laser": "wpn_260", "wpn_rod": "wpn_278", "wpn_wand": "wpn_300", "wpn_slicer": "wpn_324",
		"arm_frame": "arm_013", "uni_power": "uni_000",
	}
	var total_names: int = 0
	for s in nsec:
		total_names += (s as Array).size()

	_write_json("user://rom_data/config/item_db.json", {
		"weapons": weapons, "armors": armors, "units": units, "consumables": consumables,
		"traps": traps, "elements": elements_list, "grinders": grinders,
		"materials": materials, "parts_and_souls": parts_souls, "techniques": techniques,
		"max_tech_levels": max_tech_levels, "class_archetype_map": class_archetype_map,
		"force_tech_multipliers": force_mults, "element_names": elem_names, "aliases": aliases,
		"rom_item_names_count": total_names, "weapon_models_count": available_glbs.size(),
	})
	return desc_to_id


static func _extract_weapon_timing_and_effects(rom) -> void:
	var timing_by_cat: Dictionary = {}
	var slot_names := {0: "wait", 2: "run", 3: "dodge", 7: "damage", 14: "atk1", 15: "atk2", 16: "atk3", 17: "pa", 18: "tech", 19: "pb"}
	var player_files: PackedStringArray = rom.list_files("player/")
	for cat in range(17):
		var pref: String = PLAYER_WPN_PREFIXES[cat]
		var cat_name: String = CATEGORY_NAMES[cat]
		var pa_data: Dictionary = {}
		for pa_idx in range(3):
			var target := ""
			var suf_m := "_m_pa%02d.narc" % pa_idx
			var suf_w := "_w_pa%02d.narc" % pa_idx
			for pf_p: String in player_files:
				var fn := pf_p.get_file()
				if fn.begins_with(pref) and fn.ends_with(suf_m):
					target = pf_p; break
			if target.is_empty():
				for pf_p: String in player_files:
					var fn := pf_p.get_file()
					if fn.begins_with(pref) and fn.ends_with(suf_w):
						target = pf_p; break
			if target.is_empty():
				continue
			var ents: Array[Dictionary] = _Formats.parse_narc(rom.read_file(target))
			if ents.size() < 23:
				continue
			var f22: PackedByteArray = _Formats.decompress_zpr(ents[22]["data"])
			var ds: Dictionary = _Formats.parse_dsif(f22)
			if ds.is_empty():
				continue
			var ro: int = int(ds["root_off"])
			var slots_map: Dictionary = {}
			for s_idx: int in slot_names.keys():
				var roff: int = ro + s_idx * 0x98
				if roff + 17 <= f22.size():
					slots_map[slot_names[s_idx]] = {
						"duration_frames": f22[roff], "cancel_start": f22[roff + 4],
						"cancel_end": f22[roff + 5], "hit_start": f22[roff + 7],
						"hit_end": f22[roff + 8], "sub_mode": f22[roff + 16],
					}
			pa_data["pa%02d" % pa_idx] = slots_map
		timing_by_cat[cat_name] = pa_data
	_write_json("user://rom_data/config/weapon_timing.json", {"categories": timing_by_cat})

	var pa_effs: Dictionary = {}
	for cat in range(17):
		var raw: PackedByteArray = _Formats.decompress_zpr(rom.read_file("item/paeff%02d.rel" % cat))
		var ds: Dictionary = _Formats.parse_dsif(raw)
		if ds.is_empty():
			continue
		var doff: int = int(ds["data_off"]); var roff: int = int(ds["root_off"])
		var cnt: int = maxi(0, int((roff - doff - 16) / 8))
		var events: Array = []
		for i in range(cnt):
			var row: Array = []
			var eoff: int = doff + 16 + i * 8
			for b_i in range(8):
				row.append(raw[eoff + b_i])
			events.append(row)
		pa_effs[CATEGORY_NAMES[cat]] = {"count": events.size(), "events": events}
	_write_json("user://rom_data/config/pa_effects.json", {"categories": pa_effs})

	var eid_arc := _narc_to_dict(rom, "item/effect_id.narc")
	var eb: PackedByteArray = eid_arc.get("effect_id.rel", PackedByteArray())
	var eds: Dictionary = _Formats.parse_dsif(eb)
	var edo: int = int(eds.get("data_off", 0))
	var eff_rows: Array = []
	for i in range(149):
		var row: Array = []
		var off: int = edo + 16 + i * 14
		if off + 14 <= eb.size():
			for j in range(7):
				row.append(eb.decode_s16(off + j * 2))
		eff_rows.append(row)
	_write_json("user://rom_data/config/effect_db.json", {"effect_count": eff_rows.size(), "effect_id_rows": eff_rows})


# =============================================================================
# 2. Enemies + Enemy Animation Hitbox Windows (67 Archives, Pure ROM)
# =============================================================================

static func _extract_enemies_and_events(rom, arm9: PackedByteArray) -> Array:
	var enb_secs: Array = _Formats.parse_text_bin(rom.read_file("enemy/names.bin"))
	var enb: Array = enb_secs[0] if not enb_secs.is_empty() else []
	var stems_69: Array = []
	for i in range(69):
		var p: int = arm9.decode_u32(0x0F9E6C + i * 4)
		var off: int = p - ARM9_BASE
		var end_i: int = off
		while end_i < arm9.size() and arm9[end_i] != 0:
			end_i += 1
		stems_69.append(_Formats._ascii_raw(arm9.slice(off, end_i)))

	var elem_names := ["Fire", "Ice", "Lightning", "Light", "Dark"]
	var zone_elem_weak := {"01": "Fire", "02": "Lightning", "03": "Fire", "04": "Ice", "05": "Lightning", "06": "Lightning", "07": "Light", "08": "Light"}
	var ranged_keys := ["shooter", "tank", "bat", "vulture", "roc", "board", "circle", "mother_gun", "mother_tech"]
	var leaper_keys := ["frog", "mole", "armadillo", "rabbit", "deer", "wolf", "hyena", "lizard", "tiger"]

	var enemies: Array = []
	var anim_events_enemies: Dictionary = {}
	var total_seqs: int = 0
	var total_c0: int = 0

	for eid in range(1, 69):
		var stem: String = str(stems_69[eid])
		if stem.is_empty():
			continue
		var narc_rel := "enemy/%s.narc" % stem
		if not rom.has_file(narc_rel):
			continue
		var ents: Array[Dictionary] = _Formats.parse_narc(rom.read_file(narc_rel))
		if ents.is_empty():
			continue
		var rel_b: PackedByteArray = ents[0]["data"]
		var ds: Dictionary = _Formats.parse_dsif(rel_b)
		if ds.is_empty():
			continue
		var doff: int = int(ds["data_off"]); var ro: int = int(ds["root_off"])
		var ptr10: int = rel_b.decode_u32(ro + 0x10)
		var cnt14: int = rel_b.decode_u32(ro + 0x14)
		var ptr30: int = rel_b.decode_u32(ro + 0x30)
		var ptr34: int = rel_b.decode_u32(ro + 0x34)

		var diffs: Dictionary = {}
		var diff_names := ["normal", "hard", "super_hard"]
		for d_i in range(3):
			var d_nm: String = str(diff_names[d_i])
			var soff: int = doff + ptr30 + d_i * 28
			var r_off: int = doff + ptr34 + d_i * 40
			var spd_q12: int = rel_b.decode_u32(soff + 24)
			diffs[d_nm] = {
				"hp": maxi(1, rel_b.decode_s16(soff)),
				"atp_min": maxi(1, rel_b.decode_s16(soff + 4) if rel_b.decode_s16(soff + 4) != 0 else rel_b.decode_s16(soff + 2)),
				"atp_max": maxi(1, rel_b.decode_s16(soff + 2)),
				"dfp": maxi(0, rel_b.decode_s16(soff + 6)),
				"mst_min": maxi(0, rel_b.decode_s16(soff + 10)),
				"mst_max": maxi(0, rel_b.decode_s16(soff + 8)),
				"ata": rel_b.decode_s16(soff + 12), "evp": rel_b.decode_s16(soff + 14),
				"level": rel_b.decode_s16(soff + 16), "crit": rel_b.decode_s16(soff + 18),
				"exp": rel_b.decode_s16(soff + 20),
				"speed": snappedf(float(spd_q12) / 4096.0, 0.001),
				"melee_res": _s8(rel_b[r_off + 8]), "ranged_res": _s8(rel_b[r_off + 9]),
				"resists": {
					"fire": _s8(rel_b[r_off + 10]), "ice": _s8(rel_b[r_off + 11]),
					"lightning": _s8(rel_b[r_off + 12]), "light": _s8(rel_b[r_off + 13]), "dark": _s8(rel_b[r_off + 14]),
				},
			}

		var parts: Array = []
		for pi in range(cnt14):
			var po: int = doff + ptr10 + pi * 24
			var shape: int = rel_b[po]; var bone_idx: int = rel_b[po + 1]
			var node_b: int = rel_b[po + 2]; var part_kind: int = rel_b[po + 3]
			var eptr: int = rel_b.decode_u32(po + 20)
			var r: float = 1.0
			if eptr != 0 and eptr < rel_b.size() - doff:
				if shape == 0:
					r = float(rel_b.decode_s32(doff + eptr)) / 4096.0
				elif shape == 1 and doff + eptr + 12 <= rel_b.size():
					r = float(rel_b.decode_s32(doff + eptr + 4)) / 4096.0
			parts.append({
				"part_index": pi, "shape": "capsule" if shape == 1 else "sphere",
				"bone": bone_idx, "node": node_b, "kind": part_kind,
				"offset": [
					snappedf(float(rel_b.decode_s32(po + 8)) / 4096.0, 0.001),
					snappedf(float(rel_b.decode_s32(po + 12)) / 4096.0, 0.001),
					snappedf(float(rel_b.decode_s32(po + 16)) / 4096.0, 0.001),
				],
				"radius": snappedf(maxf(0.25, r), 0.001),
			})

		var anims: Array[String] = []
		var nsbca_frames: Dictionary = {}
		for ent in ents:
			var fn := str(ent["name"])
			if fn.ends_with(".nsbca"):
				var cstem := fn.replace(".nsbca", "")
				anims.append(cstem)
				if _Formats._magic_eq(ent["data"], 0, "BCA0"):
					var cs: Array = _Builder.decode_nsbca(ent["data"])
					if not cs.is_empty():
						nsbca_frames[cstem] = maxi(1, int(cs[0]["frames"]))

		var meta_arr: Array = ROM_ENEMY_META.get(stem, ["01", str(enb[eid]) if eid < enb.size() else stem])
		var zc: String = str(meta_arr[0])
		var real_name: String = str(meta_arr[1])
		var is_boss := stem.begins_with("boss_")
		var is_rare := ("_rare" in stem) or (stem in ["rappy_blue", "rappy_red", "jigobooma", "gorilla_female", "bat_blue", "shooter_leader", "frog_bomb"])
		var arch := "melee"
		if is_boss: arch = "boss"
		elif stem.begins_with("rappy"): arch = "rappy"
		else:
			for rk in ranged_keys:
				if rk in stem: arch = "ranged"; break
			if arch == "melee":
				for lk in leaper_keys:
					if lk in stem: arch = "leaper"; break

		var norm: Dictionary = diffs["normal"]
		enemies.append({
			"id": stem, "enemy_id": eid, "name": real_name, "zone": zc,
			"is_boss": is_boss, "is_rare": is_rare,
			"model_path": "res://assets/enemies/%s.glb" % stem,
			"hp": norm["hp"], "atp": norm["atp_max"], "atp_min": norm["atp_min"],
			"dfp": norm["dfp"], "mst": norm["mst_max"], "ata": norm["ata"], "evp": norm["evp"],
			"exp": norm["exp"], "meseta": maxi(10, int(norm["exp"]) * 2),
			"radius": parts[0]["radius"] if not parts.is_empty() else 0.85,
			"move_speed": maxf(1.8, snappedf(2.6 * float(norm["speed"]), 0.01)),
			"weakness": str(zone_elem_weak.get(zc, elem_names[0])),
			"difficulties": diffs, "parts": parts, "animations": anims,
			"archetype": arch,
			"clip_idle": _pick_clip(anims, ["wait", "idl", "stt", "w"]),
			"clip_walk": _pick_clip(anims, ["walk", "run", "move", "mv"]),
			"clip_attack": _pick_clip(anims, ["atk", "att", "br", "shot"]),
			"clip_damage": _pick_clip(anims, ["dam", "hit", "dm"]),
			"clip_death": _pick_clip(anims, ["ded", "die", "dd"]),
		})

		# Pure-ROM Pair-5 animation sequence events (verified 67/67 match)
		var ev_parsed := _parse_enemy_anim_events(stem, ents, rel_b, ro, nsbca_frames)
		anim_events_enemies[stem] = ev_parsed
		var seqs: Array = ev_parsed["sequences"]
		total_seqs += seqs.size()
		for sq in seqs:
			total_c0 += (sq["hit_windows"] as Array).size()

	_write_json("user://rom_data/config/enemy_db.json", {"enemies": enemies, "g_enemy_names": stems_69})
	_write_json("user://rom_data/fixtures/enemy_anim_events.json", {
		"schema": "psz-parity/enemy-anim-events/1",
		"fps": 30.0,
		"archive_count": anim_events_enemies.size(),
		"total_sequences": total_seqs,
		"total_c0_hit_windows": total_c0,
		"enemies": anim_events_enemies,
	})
	return enemies


static func _pick_clip(anims: Array[String], keys: Array[String]) -> String:
	for a in anims:
		var lo := a.to_lower()
		for k in keys:
			if k in lo:
				return a
	return anims[0] if not anims.is_empty() else ""


static func _parse_enemy_anim_events(
	eid: String, ents: Array[Dictionary], rel: PackedByteArray, ro: int, nsbca_frames: Dictionary
) -> Dictionary:
	var REGION_A := 0x20
	var FPS := 30.0
	var names: Array[String] = []
	var non_ef_bcas: Dictionary = {}
	var any_bcas: Dictionary = {}
	for i in range(ents.size()):
		var fn := str(ents[i]["name"])
		names.append(fn)
		if fn.ends_with(".nsbca"):
			any_bcas[i] = true
			if not fn.begins_with("ef_"):
				non_ef_bcas[i] = true
	var bca_set: Dictionary = non_ef_bcas if not non_ef_bcas.is_empty() else any_bcas

	var pairs: Array = []
	var hdr_limit: int = 1 << 30
	for i in range(1, 6):
		var p_ptr: int = rel.decode_u32(ro + i * 8)
		var p_cnt: int = rel.decode_u32(ro + i * 8 + 4)
		pairs.append([p_ptr, p_cnt])
		hdr_limit = mini(hdr_limit, p_ptr)
	var p4_ptr: int = int(pairs[4][0])
	var p4_cnt: int = int(pairs[4][1])

	var max_slot: int = -1
	for ai in range(p4_cnt):
		var ao: int = REGION_A + p4_ptr + ai * 16
		var ptrA: int = rel.decode_u32(ao)
		var cntA: int = rel.decode_u32(ao + 4)
		for j in range(cntA):
			var offA: int = REGION_A + ptrA + j * 20
			if offA + 2 <= rel.size():
				var b0: int = rel[offA]; var b1: int = rel[offA + 1]
				if b1 == 0xFF and b0 < 64:
					max_slot = maxi(max_slot, b0)

	var best_table: Array[int] = []
	var limit_stop: int = maxi(0x24, hdr_limit - (max_slot + 1) * 4 + 1)
	var scan_off := 0x20
	while scan_off < limit_stop:
		var run: Array[int] = []
		var p_cur := scan_off
		while p_cur + 4 <= hdr_limit and REGION_A + p_cur + 4 <= rel.size():
			var v: int = rel.decode_u32(REGION_A + p_cur)
			if bca_set.has(v):
				run.append(v)
				p_cur += 4
			else:
				break
		if run.size() > max_slot and run.size() > best_table.size():
			best_table = run
		scan_off += 4

	var slot_names: Array[String] = []
	for si in best_table:
		slot_names.append(names[si].replace(".nsbca", "") if si < names.size() else "")

	var sequences: Array = []
	var by_clip: Dictionary = {}
	for ai in range(p4_cnt):
		var ao: int = REGION_A + p4_ptr + ai * 16
		var ptrA: int = rel.decode_u32(ao); var cntA: int = rel.decode_u32(ao + 4)
		var ptrB: int = rel.decode_u32(ao + 8); var cntB: int = rel.decode_u32(ao + 12)
		var seq_clips: Array[String] = []
		var seq_clip_frames: Array[int] = []
		for j in range(cntA):
			var offA: int = REGION_A + ptrA + j * 20
			if offA + 2 <= rel.size():
				var b0: int = rel[offA]; var b1: int = rel[offA + 1]
				if b1 == 0xFF and b0 < slot_names.size():
					var cn: String = slot_names[b0]
					seq_clips.append(cn)
					seq_clip_frames.append(int(nsbca_frames.get(cn, 30)))

		var total_frames: int = 0
		for cf in seq_clip_frames:
			total_frames += cf
		total_frames = maxi(1, total_frames if not seq_clip_frames.is_empty() else 30)

		var evs: Array = []; var hit_windows: Array = []; var c1_events: Array = []; var c4_windows: Array = []
		for ei in range(cntB):
			var eoff: int = REGION_A + ptrB + ei * 16
			if eoff + 16 > rel.size():
				break
			var etype: int = rel.decode_u32(eoff)
			var f1_q12: int = rel.decode_u32(eoff + 4)
			var f2_q12: int = rel.decode_u32(eoff + 8)
			var pay_ptr: int = rel.decode_u32(eoff + 12)
			var tclass: int = (etype >> 16) & 0xFF
			var has_second: bool = ((etype >> 24) & 1) != 0
			var f1: int = int(f1_q12 / 4096)
			var f2: int = int(f2_q12 / 4096)
			var end_f: int = (f2 if f2 >= f1 else (f1 + f2)) if has_second else f1
			var ev_d := {
				"type_hex": "0x%08x" % etype, "class": tclass, "has_second": has_second,
				"start_frame": f1, "end_frame": end_f, "raw_f2": f2,
				"start_s": snappedf(float(f1) / FPS, 0.0001), "end_s": snappedf(float(end_f) / FPS, 0.0001),
			}
			if tclass == 1 and REGION_A + pay_ptr + 28 <= rel.size():
				var scalars: Array = []
				for si in range(4):
					scalars.append(snappedf(float(rel.decode_s32(REGION_A + pay_ptr + 12 + si * 4)) / 4096.0, 0.0001))
				ev_d["scalars"] = scalars
				c1_events.append({
					"frame": f1, "time_s": snappedf(float(f1) / FPS, 0.0001),
					"frac": snappedf(minf(0.95, float(f1) / float(maxi(1, total_frames))), 0.0001),
					"scalars": scalars,
				})
			elif tclass == 0:
				var s_frac: float = clampf(float(f1) / float(maxi(1, total_frames)), 0.0, 0.95)
				var e_frac: float = clampf(float(maxi(end_f, f1 + 1)) / float(maxi(1, total_frames)), s_frac + 0.03, 1.0)
				hit_windows.append({
					"start_frame": f1, "end_frame": maxi(end_f, f1 + 1),
					"start_s": snappedf(float(f1) / FPS, 0.0001),
					"end_s": snappedf(float(maxi(end_f, f1 + 1)) / FPS, 0.0001),
					"start_frac": snappedf(s_frac, 0.0001), "end_frac": snappedf(e_frac, 0.0001),
				})
			elif tclass == 4 and has_second:
				c4_windows.append({
					"start_frame": f1, "end_frame": end_f,
					"start_s": snappedf(float(f1) / FPS, 0.0001), "end_s": snappedf(float(end_f) / FPS, 0.0001),
				})
			evs.append(ev_d)

		sequences.append({
			"seq_idx": ai, "clips": seq_clips, "total_frames": total_frames,
			"duration_s": snappedf(float(total_frames) / FPS, 0.0001),
			"hit_windows": hit_windows, "c1_events": c1_events, "c4_windows": c4_windows, "events": evs,
		})
		for cn in seq_clips:
			var clip_f: int = int(nsbca_frames.get(cn, 30))
			if by_clip.has(cn) and (by_clip[cn]["hit_windows"] as Array).size() > hit_windows.size():
				continue
			by_clip[cn] = {
				"frames": clip_f, "duration_s": snappedf(float(clip_f) / FPS, 0.0001),
				"seq_clips": seq_clips, "hit_windows": hit_windows, "c1_events": c1_events, "c4_windows": c4_windows,
			}

	for cn_v in nsbca_frames.keys():
		var cn := str(cn_v)
		if not by_clip.has(cn) and not cn.begins_with("ef_"):
			var fcnt: int = int(nsbca_frames[cn_v])
			by_clip[cn] = {
				"frames": fcnt, "duration_s": snappedf(float(fcnt) / FPS, 0.0001),
				"seq_clips": [cn], "hit_windows": [], "c1_events": [], "c4_windows": [],
			}

	return {"id": eid, "archive": "enemy/%s.narc" % eid, "slots": slot_names, "sequences": sequences, "by_clip": by_clip}


# =============================================================================
# 3. Drop Tables & Shops
# =============================================================================

static func _extract_drops_and_shops(rom, desc_to_id: Dictionary, nsec: Array, arm9: PackedByteArray, ov12: PackedByteArray) -> void:
	var unk_b8 := [arm9[0x0FB4B8], arm9[0x0FB4B9], arm9[0x0FB4BA], arm9[0x0FB4BB]]
	var unk_bc := [arm9[0x0FB4BC], arm9[0x0FB4BD], arm9[0x0FB4BE], arm9[0x0FB4BF]]
	var drop_tables: Dictionary = {}

	for diff: String in ["normal", "hard", "v_hard"]:
		for zone in range(1, 9):
			var key := "%s%d" % [diff, zone]
			var narc := _narc_to_dict(rom, "item/drop/%s.narc" % key)
			var en_b := PackedByteArray(); var ez_b := PackedByteArray(); var oz_b := PackedByteArray()
			for nk: String in narc.keys():
				if nk.begins_with("enemy_") and not ("zone" in nk): en_b = narc[nk]
				elif nk.begins_with("enemy_zone"): ez_b = narc[nk]
				elif nk.begins_with("obj_zone"): oz_b = narc[nk]

			var eds: Dictionary = _Formats.parse_dsif(en_b)
			var edo: int = int(eds["data_off"]); var ero: int = int(eds["root_off"])
			var cnt: int = en_b.decode_u16(ero); var t1_cnt: int = en_b.decode_u16(ero + 2)
			var recs_off: int = en_b.decode_u32(ero + 4); var t1_off: int = en_b.decode_u32(ero + 8)
			var t1_rows: Array = []
			for ri in range(t1_cnt):
				var roff := edo + t1_off + ri * 32
				var items: Array = []; var rates: Array = []
				for k in range(5):
					items.append(_u32_to_desc(en_b.decode_u32(roff + k * 4), desc_to_id, nsec, unk_bc, unk_b8))
					rates.append(en_b.decode_u16(roff + 20 + k * 2))
				t1_rows.append({"items": items, "rates": rates})

			var enemy_recs: Dictionary = {}
			for ri in range(cnt):
				var roff := edo + recs_off + ri * 36
				var eid := str(en_b.decode_u16(roff + 34))
				if not enemy_recs.has(eid):
					enemy_recs[eid] = []
				var d_items: Array = []; var d_rates: Array = []
				for k in range(3):
					d_items.append(_u32_to_desc(en_b.decode_u32(roff + 8 + k * 4), desc_to_id, nsec, unk_bc, unk_b8))
					d_rates.append(en_b.decode_u16(roff + 20 + k * 2))
				(enemy_recs[eid] as Array).append({
					"enabled": en_b[roff], "table1_row": en_b[roff + 1],
					"special_rate": en_b.decode_u16(roff + 2),
					"special_item": _u32_to_desc(en_b.decode_u32(roff + 4), desc_to_id, nsec, unk_bc, unk_b8),
					"direct_items": d_items, "direct_rates": d_rates,
					"table1_rate": en_b.decode_u16(roff + 26), "table2_rate": en_b.decode_u16(roff + 28),
					"meseta_min": en_b.decode_u16(roff + 30), "meseta_max": en_b.decode_u16(roff + 32),
				})

			var ezds: Dictionary = _Formats.parse_dsif(ez_b)
			var ezdo: int = int(ezds["data_off"]); var ezro: int = int(ezds["root_off"])
			var t2_items_p: int = ez_b.decode_u32(ezro); var t2_thresh_p: int = ez_b.decode_u32(ezro + 4)
			var t2_offs8: Array = []
			for k in range(8):
				t2_offs8.append(ez_b[ezro + 8 + k])
			var n_t2: int = int((ezro - ezdo - t2_thresh_p) / 2)
			var t2_thresh: Array = []; var t2_items: Array = []
			for k in range(n_t2):
				t2_thresh.append(ez_b.decode_u16(ezdo + t2_thresh_p + k * 2))
				t2_items.append(_u32_to_desc(ez_b.decode_u32(ezdo + t2_items_p + k * 4), desc_to_id, nsec, unk_bc, unk_b8))

			var ozds: Dictionary = _Formats.parse_dsif(oz_b)
			var ozdo: int = int(ozds["data_off"]); var ozro: int = int(ozds["root_off"])
			var it_p: int = oz_b.decode_u32(ozro); var rt_p: int = oz_b.decode_u32(ozro + 4)
			var ix_p: int = oz_b.decode_u32(ozro + 8); var ent_p: int = oz_b.decode_u32(ozro + 12)
			var fb_id: int = oz_b.decode_u16(ozro + 16); var fb_lo: int = oz_b.decode_u16(ozro + 18); var fb_hi: int = oz_b.decode_u16(ozro + 20)
			var n_it := int((rt_p - it_p) / 4); var n_rt := int((ix_p - rt_p) / 2)
			var n_ix := int((ent_p - ix_p) / 2); var n_ent := int((ozro - ozdo - ent_p) / 4)
			var oz_items: Array = []; var oz_weights: Array = []; var oz_idx: Array = []; var oz_ents: Array = []
			for k in range(n_it): oz_items.append(_u32_to_desc(oz_b.decode_u32(ozdo + it_p + k * 4), desc_to_id, nsec, unk_bc, unk_b8))
			for k in range(n_rt): oz_weights.append(oz_b.decode_u16(ozdo + rt_p + k * 2))
			for k in range(n_ix): oz_idx.append(oz_b.decode_u16(ozdo + ix_p + k * 2))
			for k in range(n_ent): oz_ents.append([oz_b.decode_u16(ozdo + ent_p + k * 4), oz_b.decode_u16(ozdo + ent_p + k * 4 + 2)])

			drop_tables[key] = {
				"table1_rows": t1_rows, "enemy_records": enemy_recs,
				"table2": {"offsets": t2_offs8, "thresholds": t2_thresh, "items": t2_items},
				"obj_zone": {
					"items": oz_items, "weights": oz_weights, "slot_packed": oz_idx,
					"entries": oz_ents, "fallback_packed": fb_id, "meseta_min": fb_lo, "meseta_max": fb_hi,
				},
			}
	_write_json("user://rom_data/config/drop_tables.json", {"tables": drop_tables})

	var shop_names := {
		1: "weapon_shop", 2: "armor_shop", 3: "unit_shop", 4: "item_shop",
		5: "photon_collector", 6: "sewer_shop", 7: "bakery_pizza_shop",
	}
	var shops: Dictionary = {}
	for idx in range(1, 8):
		var arc := _narc_to_dict(rom, "item/shop/shop%d.narc" % idx)
		var sb := PackedByteArray()
		for sk: String in arc.keys():
			if "sales" in sk: sb = arc[sk]; break
		var ds: Dictionary = _Formats.parse_dsif(sb)
		if ds.is_empty():
			continue
		var sraw: PackedByteArray = ds["raw"]
		var ro: int = int(ds["root_off"]); var doff: int = int(ds["data_off"])
		var tiers: Array = []
		for g in range(9):
			var c1: int = sraw.decode_u16(ro + g * 12)
			var ptr: int = sraw.decode_u32(ro + g * 12 + 8)
			var rows: Array = []
			for k in range(c1):
				var o4 := doff + ptr + k * 4
				if o4 + 4 > sraw.size():
					break
				var b0 := sraw[o4]; var b1 := sraw[o4 + 1]; var b2 := sraw[o4 + 2]; var b3 := sraw[o4 + 3]
				var dkey := _desc_key(b0, b1, b2, b3)
				var iid := str(desc_to_id.get(dkey, ""))
				if iid.is_empty() and b0 == 0 and b1 == 17:
					iid = "mag_00"
				rows.append({"desc": [b0, b1, b2, b3], "item_id": iid, "name": _resolve_text_desc([b0, b1, b2, b3], nsec, unk_bc, unk_b8)})
			tiers.append(rows)
		shops[shop_names[idx]] = {"shop_id": idx, "tiers": tiers}

	var costs: Array = []
	for i in range(7):
		costs.append(ov12.decode_u32(0x021383E4 - OV12_BASE + i * 4))
	shops["custom_shop_pricing"] = {
		"sell_percent_by_category": {"weapon": 10, "armor": 10, "unit": 20, "general": 10},
		"sell_cap": 10000000, "fortify_costs": costs, "grind_fee": 200, "element_change_fee": 1000,
	}
	_write_json("user://rom_data/config/shop_tables.json", shops)


static func _u32_to_desc(w: int, desc_to_id: Dictionary, nsec: Array, unk_bc: Array, unk_b8: Array) -> Dictionary:
	var b0 := w & 0xFF; var b1 := (w >> 8) & 0xFF; var b2 := (w >> 16) & 0xFF; var b3 := (w >> 24) & 0xFF
	var iid := str(desc_to_id.get(_desc_key(b0, b1, b2, b3), ""))
	if iid.is_empty() and b0 == 0 and b1 == 17:
		iid = "mag_00"
	return {
		"desc": [b0, b1, b2, b3],
		"item_id": iid,
		"name": _resolve_text_desc([b0, b1, b2, b3], nsec, unk_bc, unk_b8) if w != 0 else "",
	}


# =============================================================================
# 4. Mags, Tower, Classes, Player Catalog/Textures, APCs & Passwords
# =============================================================================

static func _extract_mag_tower_classes_apc_passwords(rom, desc_to_id: Dictionary, nsec: Array, arm9: PackedByteArray, ov12: PackedByteArray) -> void:
	var mp: Array[Dictionary] = _Formats.parse_narc(rom.read_file("item/mag_param.narc"))
	var b: PackedByteArray = mp[0]["data"]
	var ds: Dictionary = _Formats.parse_dsif(b)
	var po: int = int(ds["data_off"]) + 16
	var feed_matrix: Array = []
	for i in range(6):
		var row: Array = []
		for j in range(10): row.append(_s8(b[po + i * 10 + j]))
		feed_matrix.append(row)
	var evo_cols: Array = []
	for i in range(22):
		var row: Array = []
		for j in range(4): row.append(_s8(b[po + 60 + i * 4 + j]))
		evo_cols.append(row)
	var growth: Array = []
	for a in range(12):
		var mid_arr: Array = []
		for c in range(6):
			var row: Array = []
			for m in range(5): row.append(_s8(b[po + 148 + (a * 6 + c) * 5 + m]))
			mid_arr.append(row)
		growth.append(mid_arr)

	var pb_raw: PackedByteArray = _Formats.decompress_zpr(rom.read_file("player/pb_param_data.rel"))
	var pbds: Dictionary = _Formats.parse_dsif(pb_raw)
	var pb_do: int = int(pbds["data_off"])
	var pb_params: Array = []
	for i in range(36):
		pb_params.append(pb_raw.decode_u32(pb_do + 16 + i * 4))

	_write_json("user://rom_data/config/mag_tables.json", {
		"mag_names": nsec[87] if 87 < nsec.size() else [],
		"feed_matrix_6x10": feed_matrix, "evolution_col_map_22x4": evo_cols,
		"growth_12x6x5": growth, "pb_param_raw": pb_params,
		"pb_models": {
			"Granir": "res://assets/models/pb/pb_centaur.glb",
			"Midgul": "res://assets/models/pb/pb_bird.glb",
			"Pacifal": "res://assets/models/pb/pb_dragon.glb",
			"Flozir": "res://assets/models/pb/pb_rabbit.glb",
		},
	})

	var tr: PackedByteArray = _Formats.decompress_zpr(rom.read_file("quest/tower.rel"))
	var tds: Dictionary = _Formats.parse_dsif(tr)
	var tdo: int = int(tds["data_off"]); var tro: int = int(tds["root_off"])
	var off1: int = tr.decode_u32(tro); var off2: int = tr.decode_u32(tro + 8)
	var norm_rows: Array = []; var boss_rows: Array = []
	for i in range(11):
		var nr: Array = []; var br: Array = []
		for k in range(10):
			nr.append(tr.decode_u16(tdo + off1 + i * 20 + k * 2))
			br.append(tr.decode_u16(tdo + off2 + i * 20 + k * 2))
		norm_rows.append(nr); boss_rows.append(br)
	var rd: PackedByteArray = _Formats.decompress_zpr(rom.read_file("quest/random_dungeon.rel"))
	var rds: Dictionary = _Formats.parse_dsif(rd)
	var rd_bytes: Array = []
	for i in range(int(rds["data_off"]) + 16, mini(rd.size(), int(rds["root_off"]) + 32)):
		rd_bytes.append(rd[i])
	_write_json("user://rom_data/config/tower_scaling.json", {
		"normal_rows": norm_rows, "boss_rows": boss_rows,
		"floor_divisor": 10, "max_floor": 101, "rooms_per_floor": 7, "random_dungeon_raw": rd_bytes,
	})

	# class_db.json + player_catalog.json + player_textures.json
	var plv := _zarc_to_dict(rom, "player/player_lv_param.zarc")
	var classes_db: Array = []
	for cid in range(CLASS_NAMES_14.size()):
		var cmeta: Array = CLASS_NAMES_14[cid]
		var cb: PackedByteArray = plv.get("player_param_%02d.rel" % cid, PackedByteArray())
		var cds: Dictionary = _Formats.parse_dsif(cb)
		var cdo: int = int(cds["data_off"])
		var levels: Array = []
		for lv in range(100):
			var loff := cdo + 16 + lv * 24
			levels.append({
				"level": lv + 1, "hp": cb.decode_u16(loff), "pp": cb.decode_u16(loff + 2),
				"atp": cb.decode_u16(loff + 4), "dfp": cb.decode_u16(loff + 6),
				"mst": cb.decode_u16(loff + 12), "ata": cb.decode_u16(loff + 8),
				"evp": cb.decode_u16(loff + 10), "exp_req": cb.decode_u16(loff + 20),
			})
		classes_db.append({
			"id": "class:%s" % str(cmeta[0]).to_lower(), "param_id": cid, "name": cmeta[0],
			"race": cmeta[1], "gender": cmeta[2], "archetype": cmeta[3],
			"material_cap": 100 if str(cmeta[1]) == "Human" else 80, "levels": levels,
		})
	_write_json("user://rom_data/config/class_db.json", {"classes": classes_db})

	var pm_ents := _Formats.parse_zarc(rom.read_file("player/player_model.zarc"))
	var pm_names: Array[String] = []
	for ent in pm_ents:
		pm_names.append(str(ent["name"]).get_basename())
	var rom_param_idx := {"HUmar": 0, "HUmarl": 1, "RAmar": 2, "RAmarl": 3, "FOmar": 4, "FOmarl": 5, "HUnewm": 6, "HUnewearl": 7, "FOnewm": 8, "FOnewearl": 9, "HUcast": 10, "HUcaseal": 11, "RAcast": 12, "RAcaseal": 13}
	var rom_model_pref := {0: "00", 1: "01", 2: "06", 3: "07", 4: "10", 5: "11", 6: "02", 7: "03", 8: "12", 9: "13", 10: "04", 11: "05", 12: "08", 13: "09"}
	var wpref_by_cid := ["wsab", "wsab", "wdag", "wdag", "wswd", "wclw", "whgn", "whgn", "wrfl", "wmgn", "wrod", "wwnd", "wrod", "wwnd"]
	var catalog_classes: Array = []
	for cid in range(14):
		var cmeta: Array = CLASS_NAMES_14[cid]
		var cname: String = str(cmeta[0])
		var pidx: int = int(rom_param_idx[cname])
		var cb: PackedByteArray = plv.get("player_param_%02d.rel" % pidx, PackedByteArray())
		var cds: Dictionary = _Formats.parse_dsif(cb)
		var lv_list: Array = []
		if not cds.is_empty():
			var base: int = int(cds["data_off"]) + 0x10
			for lv in range(100):
				var lo := base + lv * 24
				if lo + 24 > cb.size(): break
				lv_list.append({
					"lv": lv + 1, "hp": cb.decode_u16(lo), "pp": cb.decode_u16(lo + 2),
					"atp": cb.decode_u16(lo + 4), "dfp": cb.decode_u16(lo + 6),
					"ata": cb.decode_u16(lo + 8), "evp": cb.decode_u16(lo + 10),
					"mst": cb.decode_u16(lo + 12), "exp": cb.decode_u32(lo + 20),
				})
		var cpref: String = rom_model_pref[cid]
		var variants: Array[String] = []
		for mn in pm_names:
			if mn.begins_with("pc_%s" % cpref) and mn.ends_with("_000"):
				variants.append("res://assets/players/%s.glb" % mn)
		variants.sort()
		catalog_classes.append({
			"id": cid, "name": cname, "race": cmeta[1], "gender": cmeta[2], "archetype": cmeta[3],
			"default_model": variants[0] if not variants.is_empty() else ("res://assets/players/pc_%s0_000.glb" % cpref),
			"model_variants": variants, "starting_weapon_prefix": wpref_by_cid[cid],
			"can_use_techs": str(cmeta[1]) != "CAST",
			"max_tech_lv": 15 if str(cmeta[3]) == "Force" else (10 if str(cmeta[1]) != "CAST" else 0),
			"levels": lv_list,
		})
	_write_json("user://rom_data/config/player_catalog.json", {"classes": catalog_classes})

	var ptex_manifest: Dictionary = {}
	for pfn: String in rom.list_files("player/"):
		var fn := pfn.get_file()
		if fn.begins_with("player_") and fn.ends_with("_tex.zarc"):
			var code := fn.split("_")[1]
			var zents := _Formats.parse_zarc(rom.read_file(pfn))
			var tpaths: Array[String] = []
			for zent in zents:
				if _Formats._magic_eq(zent["data"], 0, "BTX0"):
					tpaths.append("res://assets/textures/players/%s/%s.png" % [code, str(zent["name"]).replace(".nsbtx", "")])
			tpaths.sort()
			if not tpaths.is_empty():
				ptex_manifest[code] = tpaths
	_write_json("user://rom_data/config/player_textures.json", ptex_manifest)

	# APC Partners
	var apcs := _zarc_to_dict(rom, "apc/apc_param.zarc")
	var eq_w: PackedByteArray = apcs["apc_equip_wpn.rel"]; var eq_w_ds := _Formats.parse_dsif(eq_w)
	var eq_a: PackedByteArray = apcs["apc_equip_arm.rel"]; var eq_a_ds := _Formats.parse_dsif(eq_a)
	var tac: PackedByteArray = apcs["apc_tactics_info.rel"]; var tac_ds := _Formats.parse_dsif(tac)
	var sp: PackedByteArray = apcs["apc_sp_action.rel"]; var sp_ds := _Formats.parse_dsif(sp)
	var apc_partners: Array = []
	for pspec in [
		["sarisa", "Sarisa", 0, "res://data/animations/weapons/w/wand.tres"],
		["kai", "Kai", 1, "res://data/animations/weapons/m/gunblade.tres"],
		["ogi", "Ogi", 2, "res://data/animations/weapons/m/rifle.tres"],
		["reve", "Reve", 4, "res://data/animations/weapons/m/double_saber.tres"],
	]:
		var pid := str(pspec[0]); var pnm := str(pspec[1]); var slot_i := int(pspec[2]); var wlib := str(pspec[3])
		var w_off: int = eq_w.decode_u32(int(eq_w_ds["root_off"]) + slot_i * 8)
		var tier_wpns: Array = []
		for t in range(20):
			var base: int = int(eq_w_ds["data_off"]) + w_off + t * 8
			var row_wpns: Array = []
			for j in range(3):
				var b3 := eq_w[base + j * 2]; var b2 := eq_w[base + j * 2 + 1]
				var kind := eq_w[int(eq_w_ds["root_off"]) + slot_i * 8 + 4 + j]
				row_wpns.append({"cat": kind, "sub": b2, "tier": b3, "item_id": str(desc_to_id.get(_desc_key(0, kind, b2, b3), ""))})
			tier_wpns.append({"tier": t, "weapons": row_wpns, "count": eq_w.decode_u16(base + 6)})
		var a_off: int = eq_a.decode_u32(int(eq_a_ds["root_off"]) + slot_i * 12)
		var arm_k: int = eq_a[int(eq_a_ds["root_off"]) + slot_i * 12 + 4]
		var tier_arms: Array = []
		for t in range(20):
			var base: int = int(eq_a_ds["data_off"]) + a_off + t * 10
			tier_arms.append({"tier": t, "armor_id": str(desc_to_id.get(_desc_key(1, arm_k, eq_a[base + 1], eq_a[base]), ""))})
		var tac_recs: Array = []
		for k in range(5):
			var to := int(tac_ds["root_off"]) + (slot_i * 5 + k) * 8
			var row: Array = []
			for b_i in range(8): row.append(tac[to + b_i])
			tac_recs.append(row)
		var sp_cnt: int = sp.decode_u32(int(sp_ds["root_off"]) + slot_i * 8)
		var sp_off: int = sp.decode_u32(int(sp_ds["root_off"]) + slot_i * 8 + 4)
		var sp_recs: Array = []
		for k in range(mini(32, sp_cnt)):
			var so := int(sp_ds["data_off"]) + sp_off + k * 12
			var row: Array = []
			for b_i in range(12): row.append(sp[so + b_i])
			sp_recs.append(row)
		apc_partners.append({"id": pid, "name": pnm, "slot": slot_i, "wpn_lib": wlib, "equip_weapons_by_tier": tier_wpns, "equip_armors_by_tier": tier_arms, "tactics": tac_recs, "sp_actions": sp_recs})
	_write_json("user://rom_data/config/apc_db.json", {"partners": apc_partners})

	# Passwords (ov012)
	var unk_b8 := [arm9[0x0FB4B8], arm9[0x0FB4B9], arm9[0x0FB4BA], arm9[0x0FB4BB]]
	var unk_bc := [arm9[0x0FB4BC], arm9[0x0FB4BD], arm9[0x0FB4BE], arm9[0x0FB4BF]]
	var pw_entries: Array = []
	for i in range(20):
		var en_flag: int = ov12[0x02137E20 - OV12_BASE + i]
		var off_it: int = 0x02137E74 - OV12_BASE + i * 16
		var b0 := ov12[off_it]; var b1 := ov12[off_it + 1]; var b2 := ov12[off_it + 2]; var b3 := ov12[off_it + 3]
		var w1: int = ov12.decode_u32(off_it + 4)
		var md5_hex: String = ov12.slice(0x02137FB4 - OV12_BASE + i * 16, 0x02137FB4 - OV12_BASE + (i + 1) * 16).hex_encode()
		var qty: int = maxi(1, int((w1 >> 20) / 4)) if (b0 == 3 and w1 != 0) else 1
		var iid := str(desc_to_id.get(_desc_key(b0, b1, b2, b3), ""))
		var nm := _resolve_text_desc([b0, b1, b2, b3], nsec, unk_bc, unk_b8)
		var itype := "consumable"
		if b0 == 0: itype = "weapon"
		elif b0 == 1: itype = "armor"
		elif b0 == 2: itype = "unit"
		pw_entries.append({
			"slot": i, "enabled_flag": en_flag, "md5_utf16le_fw": md5_hex,
			"known_code": str(KNOWN_PASSWORD_CODES.get(i, "")),
			"item_id": iid, "item_type": itype,
			"label": nm if qty == 1 else ("%s x%d" % [nm, qty]), "qty": qty, "desc_bytes": [b0, b1, b2, b3],
		})
	_write_json("user://rom_data/config/passwords.json", {"entries": pw_entries})


# =============================================================================
# 5. Area Registry, Quests, Enemy Groups, UI Text & NPC Dialog
# =============================================================================

static func _extract_quests_areas_groups_ui(rom, enemies: Array) -> void:
	# Area Registry across all scene/00..08/*.narc
	var rooms_by_zone: Dictionary = {}
	for p: String in rom.list_files("scene/"):
		if not p.ends_with(".narc"):
			continue
		var rel := p.trim_prefix("scene/")
		var parts := rel.split("/")
		if parts.size() < 3:
			continue
		var zc := parts[0]
		if not (zc in ["00", "01", "02", "03", "04", "05", "06", "07", "08"]):
			continue
		var sub := parts[1]
		var stem := parts[2].get_basename()
		if not rooms_by_zone.has(zc):
			rooms_by_zone[zc] = []
		(rooms_by_zone[zc] as Array).append({
			"id": stem, "sub": sub,
			"glb": "res://assets/stages/%s/%s/%s.glb" % [zc, sub, stem],
			"collision": "res://data/stages/collision/%s.collision.json" % stem,
			"setdata": "res://data/stages/setdata/%s.set.json" % stem,
		})

	var pools_by_zone: Dictionary = {}
	for e_v in enemies:
		var e: Dictionary = e_v
		var eid := str(e["id"])
		if not bool(e["is_boss"]) and not eid.ends_with("_rare") and not eid.ends_with("_rare_b") and not eid.begins_with("mother"):
			var zc := str(e["zone"])
			if not pools_by_zone.has(zc):
				pools_by_zone[zc] = []
			(pools_by_zone[zc] as Array).append(eid)

	var zone_meta := [
		["00", "dairon_city", "Dairon City", "Hub", null, [0.55, 0.72, 0.92], "res://scenes/stages/dairon_city.tscn"],
		["01", "gurhacia_valley", "Gurhacia Valley", "Earth Field", "boss_dragon", [0.68, 0.80, 0.95], "res://scenes/stages/gurhacia_valley.tscn"],
		["02", "ozette_wetlands", "Ozette Wetlands", "Earth Field", "boss_octopus", [0.52, 0.68, 0.65], "res://scenes/stages/ozette_wetlands.tscn"],
		["03", "rioh_snowfield", "Rioh Snowfield", "Earth Field", "boss_dragon", [0.78, 0.88, 0.98], "res://scenes/stages/rioh_snowfield.tscn"],
		["04", "makara_ruins", "Makara Ruins", "Earth Field", "boss_octopus", [0.62, 0.48, 0.36], "res://scenes/stages/makara_ruins.tscn"],
		["05", "oblivion_paru", "Oblivion City Paru", "Earth Field", "boss_robot", [0.46, 0.56, 0.68], "res://scenes/stages/oblivion_paru.tscn"],
		["06", "arca_plant", "Arca Plant", "Moon Facility", "boss_robot_cmb", [0.35, 0.42, 0.54], "res://scenes/stages/arca_plant.tscn"],
		["07", "dark_shrine", "Dark Shrine", "Moon Core", "boss_darkfalz", [0.22, 0.14, 0.32], "res://scenes/stages/dark_shrine.tscn"],
		["08", "eternal_tower", "Eternal Tower", "101-Floor Spire", "mother", [0.40, 0.55, 0.72], "res://scenes/stages/eternal_tower.tscn"],
	]
	var areas_out: Array = []
	for zm in zone_meta:
		var code := str(zm[0])
		var rooms: Array = rooms_by_zone.get(code, [])
		var gate_rooms: Array = []; var field_rooms: Array = []; var boss_rooms: Array = []
		for r in rooms:
			var rid := str(r["id"]); var rsub := str(r["sub"])
			if ("_ga" in rid) or ("_nr1" in rid) or ("_sa0" in rid):
				gate_rooms.append(r)
			elif rsub in ["a", "b", "1", "2"]:
				field_rooms.append(r)
			if rsub in ["z", "7"]:
				boss_rooms.append(r)
		areas_out.append({
			"code": code, "slug": zm[1], "name": zm[2], "region": zm[3],
			"scene_path": zm[6], "boss_id": zm[4], "sky_color": zm[5],
			"enemy_pool": pools_by_zone.get(code, []),
			"room_count": rooms.size(),
			"gate_room": gate_rooms[0] if not gate_rooms.is_empty() else (rooms[0] if not rooms.is_empty() else null),
			"field_rooms": field_rooms.slice(0, 6),
			"boss_room": boss_rooms[0] if not boss_rooms.is_empty() else null,
			"all_rooms": rooms,
		})
	_write_json("user://rom_data/config/area_registry.json", {"areas": areas_out})

	# Quests (exact 13 story + 15 sub/tower + 7 free)
	var stage_secs: Array = _Formats.parse_text_bin(rom.read_file("quest/quest_text_stage.bin"))
	var stage_names: Array = []
	for sec in stage_secs:
		for s in sec:
			if not str(s).strip_edges().is_empty():
				stage_names.append(s)
	var qts_all: Array = _Formats.parse_text_bin(rom.read_file("quest/single/quest_text_single.bin"))
	var qtexts: Array = qts_all[0] if not qts_all.is_empty() else []
	var titles: Array = qtexts.slice(0, 35)
	var descs: Array = qtexts.slice(35, 70)
	var qdec: PackedByteArray = _Formats.decompress_zpr(rom.read_file("quest/single/quest_counter_single.rel"))

	var area_flag_by_zone := {"01": 43, "02": 44, "03": 45, "04": 46, "05": 47, "06": 48, "07": 49, "08": 49}
	var story_specs := [
		[30100, 7, "01", 0, 1, 2002, "st01h_ev04", "st01h_ev08"],
		[30101, 8, "02", 1, 1, 2102, "st01n_ev02", "st01n_ev07"],
		[30102, 9, "03", 2, 1, 2202, "st01c_ev02", "st01c_ev07"],
		[30200, 10, "03", 0, 2, 3001, "st02h_ev04", "st02h_ev09"],
		[30201, 11, "01", 1, 2, 3101, "st02n_ev04", "st02n_ev08"],
		[30202, 12, "02", 2, 2, 3200, "st02c_ev04", "st02c_ev09"],
		[30300, 13, "02", 0, 3, 4000, "st03h_ev03", "st03h_ev07"],
		[30301, 14, "03", 1, 3, 4000, "st03n_ev03", "st03n_ev07"],
		[30302, 15, "01", 2, 3, 4000, "st03c_ev02", "st03c_ev06"],
		[30400, 16, "05", -1, 4, 5000, "st04s_ev02", "st04s_ev06"],
		[30500, 17, "04", -1, 5, 6000, "st05s_ev02", "st05s_ev06"],
		[30600, 18, "06", -1, 6, 7000, "st06s_ev02", "st06s_ev04"],
		[30700, 19, "07", -1, 7, 8000, "st07h_ev02", "st07h_ev05"],
	]
	var free_specs := [
		[10100, 0, "01", 43], [10200, 1, "02", 44], [10300, 2, "03", 45], [10400, 3, "04", 46],
		[10500, 4, "05", 47], [10600, 5, "06", 48], [10700, 6, "07", 49],
	]
	var sub_specs := [
		[20100, 20, 1], [20200, 21, 2], [20300, 22, 3], [20400, 23, 4], [20500, 24, 5],
		[20600, 25, 6], [20700, 26, 7], [20800, 27, 8], [20900, 28, 9], [21000, 29, 10],
		[21100, 30, 11], [21200, 31, 12], [21300, 32, 13], [21400, 33, 14], [21500, 34, 15],
	]
	var quests_out: Array = []
	for sp in story_specs:
		var qid := int(sp[0]); var tidx := int(sp[1]); var zc := str(sp[2])
		var chap := int(sp[4])
		var meta := _read_quest_rel_meta(qdec, qid)
		quests_out.append({
			"id": "quest_00%d" % qid, "quest_num": qid, "category": "story",
			"title": str(titles[tidx]) if tidx < titles.size() else ("Story %d" % qid),
			"description": str(descs[tidx]).replace("\n", " ") if tidx < descs.size() else "",
			"zone_code": zc, "race_filter": int(sp[3]), "chapter": chap,
			"min_progress": int(meta.get("min_progress", chap * 1000)), "next_progress": int(sp[5]),
			"grant_flag": int(area_flag_by_zone.get(zc, 0)), "req_flag": 0,
			"target_rooms": 3, "has_boss": true, "reward_meseta": 600 + chap * 350, "reward_exp": 180 + chap * 120,
			"intro_event": sp[6], "outro_event": sp[7], "source_rel": "quest/single/story/quest_00%d.rel" % qid,
		})
	for sp in sub_specs:
		var qid := int(sp[0]); var tidx := int(sp[1]); var sq_num := int(sp[2])
		var meta := _read_quest_rel_meta(qdec, qid)
		var znum: int = clampi(int(meta.get("zone_num", 1)), 1, 8)
		var zc := "%02d" % znum
		var min_p := int(meta.get("min_progress", 0))
		var req_f := int(meta.get("req_flag", 0))
		if req_f == 51: req_f = 45
		elif req_f == 9: req_f = 44
		var is_tower := (qid == 21100)
		var sq_entry := {
			"id": "quest_00%d" % qid, "quest_num": qid, "category": "tower" if is_tower else "sub",
			"title": str(titles[tidx]) if tidx < titles.size() else ("Sub %d" % qid),
			"description": str(descs[tidx]).replace("\n", " ") if tidx < descs.size() else "",
			"zone_code": zc, "race_filter": -1, "chapter": maxi(1, int(min_p / 1000)) if min_p > 0 else 2,
			"min_progress": min_p, "next_progress": 0, "grant_flag": 0, "req_flag": req_f,
			"target_rooms": 101 if is_tower else 3, "target_floors": 101 if is_tower else 3,
			"has_boss": (zc != "08") or is_tower,
			"reward_meseta": int(meta.get("reward_meseta", 2000)) if int(meta.get("reward_meseta", 0)) > 0 else 2000,
			"reward_exp": 240 + znum * 110,
			"intro_event": "sq%02d_ev00" % sq_num, "outro_event": "sq%02d_ev04" % sq_num,
			"source_rel": "quest/single/free/quest_00%d.rel" % qid,
		}
		var sq_rbd: Dictionary = meta.get("rewards_by_diff", {})
		if not sq_rbd.is_empty():
			sq_entry["rewards_by_diff"] = sq_rbd
		quests_out.append(sq_entry)
	for sp in free_specs:
		var qid := int(sp[0]); var tidx := int(sp[1]); var zc := str(sp[2]); var znum := int(zc)
		var fmeta := _read_quest_rel_meta(qdec, qid)
		var f_entry := {
			"id": "quest_00%d" % qid, "quest_num": qid, "category": "free",
			"title": str(titles[tidx]) if tidx < titles.size() else ("Free %d" % qid),
			"description": str(descs[tidx]).replace("\n", " ") if tidx < descs.size() else "",
			"zone_code": zc, "race_filter": -1, "chapter": znum,
			"min_progress": 0, "next_progress": 0, "grant_flag": 0, "req_flag": int(sp[3]),
			"target_rooms": 4, "target_floors": 4, "has_boss": true,
			"reward_meseta": int(fmeta.get("reward_meseta", 500 + znum * 250)) if int(fmeta.get("reward_meseta", 0)) > 0 else (500 + znum * 250),
			"reward_exp": 200 + znum * 100,
			"intro_event": "", "outro_event": "", "source_rel": "quest/single/dive/quest_00%d.rel" % qid,
		}
		var f_rbd: Dictionary = fmeta.get("rewards_by_diff", {})
		if not f_rbd.is_empty():
			f_entry["rewards_by_diff"] = f_rbd
		quests_out.append(f_entry)
	_write_json("user://rom_data/config/quest_db.json", {"stage_names": stage_names, "quests": quests_out})

	# Enemy Groups
	var gtables: Dictionary = {}
	for gf: String in rom.list_files("enemy/group_"):
		if not gf.ends_with(".rel"): continue
		var key := gf.get_file().get_basename().trim_prefix("group_")
		var d: Dictionary = _Formats.parse_dsif(rom.read_file(gf))
		if d.is_empty(): continue
		var b: PackedByteArray = d["raw"]; var doff := int(d["data_off"]); var ro := int(d["root_off"])
		var p1 := b.decode_u32(ro); var c1 := b.decode_u32(ro + 4)
		var p2 := b.decode_u32(ro + 8); var c2 := b.decode_u32(ro + 12)
		var packs: Array = []
		for i in range(c1):
			var ptr_ids := b.decode_u32(doff + p1 + i * 12); var cnt := b.decode_u32(doff + p1 + i * 12 + 4)
			var opts := b.decode_u32(doff + p1 + i * 12 + 8)
			var ids: Array = []
			for k in range(cnt): ids.append(b.decode_u32(doff + ptr_ids + k * 4))
			packs.append({"ids": ids, "opt0": opts & 0xFFFF, "opt1": (opts >> 16) & 0xFFFF})
		var rooms: Dictionary = {}
		for i in range(c2):
			var nptr := b.decode_u32(doff + p2 + i * 20); var wptr := b.decode_u32(doff + p2 + i * 20 + 4)
			var wcnt := b.decode_u32(doff + p2 + i * 20 + 8)
			var min_w := b.decode_u32(doff + p2 + i * 20 + 12); var max_w := b.decode_u32(doff + p2 + i * 20 + 16)
			var n_end := doff + nptr
			while n_end < b.size() and b[n_end] != 0: n_end += 1
			var rname := _Formats._ascii_raw(b.slice(doff + nptr, n_end))
			var entries: Array = []
			for wi in range(wcnt):
				var wo := doff + wptr + wi * 12
				entries.append([b.decode_u32(wo), b.decode_u32(wo + 4), _s8(b[wo + 8])])
			rooms[rname] = {"min_w": min_w, "max_w": max_w, "entries": entries}
		gtables[key] = {"packs": packs, "rooms": rooms}
	_write_json("user://rom_data/stages/enemy_groups.json", {"species_ids": RETAIL_SPECIES_IDS, "tables": gtables})

	# UI Text & NPC Chat Words
	_write_json("user://rom_data/config/ui_text.json", {
		"titleseq": _Formats.parse_text_bin(rom.read_file("titleseq/text/text_titleseq.bin")),
		"common": _Formats.parse_text_bin(rom.read_file("common/text/common_text.bin")),
		"shop": _Formats.parse_text_bin(rom.read_file("counter/shop.bin")),
		"storehouse": _Formats.parse_text_bin(rom.read_file("counter/item_storehouse.bin")),
		"quest_counter": _Formats.parse_text_bin(rom.read_file("quest/counter/quest_counter_text.bin")),
	})
	var npc_lines: Dictionary = {}
	for cp: String in rom.list_files("apc/chat_words/"):
		if cp.ends_with(".dat"):
			var secs: Array = _Formats.parse_text_bin(rom.read_file(cp))
			var lines: Array = []
			for sec in secs:
				for s in sec:
					var st := str(s).strip_edges()
					if not st.is_empty(): lines.append(st)
			if not lines.is_empty():
				npc_lines[cp.get_file().get_basename()] = lines
	_write_json("user://rom_data/config/npc_dialog.json", npc_lines)


static func _read_quest_rel_meta(dec: PackedByteArray, qid_int: int) -> Dictionary:
	var target := PackedByteArray()
	target.resize(4)
	target.encode_u32(0, qid_int)
	var pos := _Formats._find_bytes(dec, target)
	if pos < 12 or pos + 20 > dec.size():
		return {}
	var reward_m: int = dec.decode_u32(pos - 12)
	var min_p: int = dec.decode_u16(pos + 4)
	var max_p: int = dec.decode_u16(pos + 6)
	var req_flag: int = dec.decode_u16(pos + 8)
	var zone_b: int = dec[pos + 16]
	var rbd := {}
	if pos >= 36:
		var rs := pos - 36
		rbd = {
			"normal": {"meseta": dec.decode_u32(rs + 0), "progress_req": dec.decode_u32(rs + 8)},
			"hard": {"meseta": dec.decode_u32(rs + 12), "progress_req": dec.decode_u32(rs + 20)},
			"super_hard": {"meseta": dec.decode_u32(rs + 24), "progress_req": dec.decode_u32(rs + 32)},
		}
	return {
		"reward_meseta": reward_m if reward_m >= 1 else 0,
		"rewards_by_diff": rbd,
		"min_progress": 0 if min_p == 65535 else min_p,
		"max_progress": 9999 if max_p == 65535 else max_p,
		"req_flag": 0 if (req_flag == 255 or req_flag == 65535) else req_flag,
		"zone_num": zone_b,
	}


# =============================================================================
# 6. Lazy Stage Extractors (Collision, Setdata, Deploy)
# =============================================================================

static func extract_collision_json(rom, room_stem: String) -> Dictionary:
	var zc := room_stem.substr(1, 2) if room_stem.length() >= 3 and room_stem.begins_with("s") else ""
	var sub := room_stem.substr(3, 1) if room_stem.length() >= 4 else ""
	var cand_path := "scene/%s/%s/%s.narc" % [zc, sub, room_stem]
	if not rom.has_file(cand_path):
		cand_path = ""
		for p: String in rom.list_files("scene/"):
			if p.get_file() == room_stem + ".narc":
				cand_path = p; break
	if cand_path.is_empty():
		return {}
	var ents: Array[Dictionary] = _Formats.parse_narc(rom.read_file(cand_path))
	var room_doors: Dictionary = {}
	for ent in ents:
		if str(ent["name"]) == "file_002" and _Formats._magic_eq(ent["data"], 0, "DSIF"):
			room_doors = _Formats.parse_room_doors_dsif(ent["data"])
			break
	for ent in ents:
		if _Formats._magic_eq(ent["data"], 0, "DSIF"):
			var col: Dictionary = _Formats.parse_stage_collision_dsif(ent["data"])
			if not col.is_empty():
				if not room_doors.is_empty():
					col["doors"] = room_doors
				_write_json("user://rom_data/stages/collision/%s.collision.json" % room_stem, col)
				return col
	return {}


static func extract_setdata_json(rom, set_filename: String) -> Dictionary:
	var base := set_filename.replace(".set.json", "")
	var parts := base.split(".")
	var stem := parts[0]
	var tag := parts[1] if parts.size() >= 2 else ""
	var zc := stem.substr(1, 2) if stem.length() >= 3 and stem.begins_with("s") else ""
	var sub := stem.substr(3, 1) if stem.length() >= 4 else ""
	var room_code := stem.split("_")[-1] if "_" in stem else stem
	var cand_dir := "set/%s/%s/%s" % [zc, sub, room_code]

	var suffixes: Array = ["_" + tag] if not tag.is_empty() else ["_d", "_c", "_s", "_r"]
	for suf in suffixes:
		var rp := "%s/%s%s.rel" % [cand_dir, stem, suf]
		if rom.has_file(rp):
			var parsed: Dictionary = _Formats.parse_set_rel(rom.read_file(rp))
			if not parsed.is_empty() and not (parsed["groups"] as Array).is_empty():
				var out := {
					"room": stem, "source": rp.get_file(),
					"group_sizes": parsed["group_sizes"], "groups": parsed["groups"], "objects": parsed["objects"],
				}
				_write_json("user://rom_data/stages/setdata/%s" % set_filename, out)
				return out
	return {}


static func extract_deploy_json(rom, mode: String, room_stem: String) -> Dictionary:
	var rp := "enemy/deploy/%s/%s.rel" % [mode, room_stem]
	if not rom.has_file(rp):
		return {}
	var dep: Dictionary = _Formats.parse_deploy_rel(rom.read_file(rp), mode, room_stem)
	if not dep.is_empty():
		_write_json("user://rom_data/stages/deploy/%s/%s.deploy.json" % [mode, room_stem], dep)
	return dep
