class_name PSZDataDB
extends RefCounted
## Central 1:1 data loader for all extracted Phantasy Star Zero ROM tables (data/config/*.json).

var classes: Array = []
var class_db_list: Array = []
var weapons_by_id: Dictionary = {}
var weapons_list: Array = []
var armors_by_id: Dictionary = {}
var armors_list: Array = []
var valid_armors_list: Array = []
var units_by_id: Dictionary = {}
var units_list: Array = []
var consumables_by_id: Dictionary = {}
var consumables_list: Array = []
var traps_list: Array = []
var elements_list: Array = []
var grinders_list: Array = []
var materials_list: Array = []
var parts_and_souls_list: Array = []
var techniques_by_id: Dictionary = {}
var techniques_list: Array = []
var enemies_by_id: Dictionary = {}
var areas_by_code: Dictionary = {}
var areas_list: Array = []
var quests_list: Array = []
var quests_by_id: Dictionary = {}
var ui_text: Dictionary = {}
var player_textures: Dictionary = {}
var photon_arts: Dictionary = {}
var photon_arts_by_category: Dictionary = {}
var unarmed_pa: Dictionary = {}
var weapon_timing: Dictionary = {}
var pa_effects: Dictionary = {}
var effect_db: Array = []
var set_bonuses_by_id: Dictionary = {}
var drop_tables: Dictionary = {}
var shop_tables: Dictionary = {}
var mag_tables: Dictionary = {}
var tower_scaling: Dictionary = {}
var apc_partners_by_id: Dictionary = {}
var apc_partners_list: Array = []
var passwords_list: Array = []
var item_aliases: Dictionary = {}
var max_tech_levels: Array = []
var class_archetype_map: Array = []
var force_tech_multipliers: Array = []
var element_names: Array = []
var items_by_desc: Dictionary = {}
var _loaded: bool = false


func _desc_key(b0: int, b1: int, b2: int, b3: int) -> String:
	return "%d_%d_%d_%d" % [b0, b1, b2, b3]


func _register_desc(entry: Dictionary, item_type: String) -> void:
	var db_arr = entry.get("desc_bytes", [])
	if db_arr is Array and db_arr.size() >= 4:
		var k := _desc_key(int(db_arr[0]), int(db_arr[1]), int(db_arr[2]), int(db_arr[3]))
		items_by_desc[k] = {
			"id": str(entry.get("id", "")),
			"type": item_type,
			"data": entry,
		}


func reload() -> void:
	_loaded = false
	classes.clear()
	class_db_list.clear()
	weapons_by_id.clear()
	weapons_list.clear()
	armors_by_id.clear()
	armors_list.clear()
	valid_armors_list.clear()
	units_by_id.clear()
	units_list.clear()
	consumables_by_id.clear()
	consumables_list.clear()
	traps_list.clear()
	elements_list.clear()
	grinders_list.clear()
	materials_list.clear()
	parts_and_souls_list.clear()
	techniques_by_id.clear()
	techniques_list.clear()
	enemies_by_id.clear()
	areas_by_code.clear()
	areas_list.clear()
	quests_list.clear()
	quests_by_id.clear()
	ui_text.clear()
	player_textures.clear()
	photon_arts.clear()
	photon_arts_by_category.clear()
	unarmed_pa.clear()
	weapon_timing.clear()
	pa_effects.clear()
	effect_db.clear()
	set_bonuses_by_id.clear()
	drop_tables.clear()
	shop_tables.clear()
	mag_tables.clear()
	tower_scaling.clear()
	apc_partners_by_id.clear()
	apc_partners_list.clear()
	passwords_list.clear()
	item_aliases.clear()
	max_tech_levels.clear()
	class_archetype_map.clear()
	force_tech_multipliers.clear()
	element_names.clear()
	items_by_desc.clear()
	ensure_loaded()


func ensure_loaded() -> void:
	if _loaded:
		return
	if PSZAssetLoader.resolve_data_path("res://data/config/item_db.json").is_empty():
		return
	_loaded = true

	var pc := _load_json("res://data/config/player_catalog.json")
	classes = pc.get("classes", [])
	var cdb := _load_json("res://data/config/class_db.json")
	class_db_list = cdb.get("classes", [])
	for i in range(mini(classes.size(), class_db_list.size())):
		var cd_entry: Dictionary = class_db_list[i]
		if classes[i] is Dictionary:
			classes[i]["material_cap"] = int(cd_entry.get("material_cap", 80))
			classes[i]["param_id"] = int(cd_entry.get("param_id", i))

	var idb := _load_json("res://data/config/item_db.json")
	item_aliases = idb.get("aliases", {})
	if not item_aliases.has("uni_power"):
		item_aliases["uni_power"] = "uni_000"
	max_tech_levels = idb.get("max_tech_levels", [])
	class_archetype_map = idb.get("class_archetype_map", [0, 3, 5, 1, 0, 6, 2, 4, 0])
	force_tech_multipliers = idb.get("force_tech_multipliers", [])
	element_names = idb.get("element_names", [])

	weapons_list = idb.get("weapons", [])
	for w in weapons_list:
		var wid := str(w.get("id", ""))
		weapons_by_id[wid] = w
		_register_desc(w, "weapon")

	armors_list = idb.get("armors", [])
	valid_armors_list = []
	for a in armors_list:
		var aid := str(a.get("id", ""))
		armors_by_id[aid] = a
		if not bool(a.get("placeholder", false)):
			valid_armors_list.append(a)
			_register_desc(a, "armor")

	units_list = idb.get("units", [])
	for u in units_list:
		var uid := str(u.get("id", ""))
		units_by_id[uid] = u
		if not bool(u.get("placeholder", false)):
			_register_desc(u, "unit")

	consumables_list = idb.get("consumables", [])
	traps_list = idb.get("traps", [])
	elements_list = idb.get("elements", [])
	grinders_list = idb.get("grinders", [])
	materials_list = idb.get("materials", [])
	parts_and_souls_list = idb.get("parts_and_souls", [])
	for gen_arr in [consumables_list, traps_list, elements_list, grinders_list, materials_list, parts_and_souls_list]:
		for c in gen_arr:
			var cid := str(c.get("id", ""))
			if not cid.is_empty():
				consumables_by_id[cid] = c
				_register_desc(c, "consumable")

	techniques_list = idb.get("techniques", [])
	for t in techniques_list:
		var tid := str(t.get("id", ""))
		techniques_by_id[tid] = t
		var tech_idx := int(t.get("tech_id", -1))
		if tech_idx >= 0:
			var disk_key := _desc_key(3, 1, tech_idx, 0)
			if not items_by_desc.has(disk_key):
				items_by_desc[disk_key] = {"id": "disk_%02d" % tech_idx, "type": "disk", "data": t}

	var sb_raw := _load_json("res://data/config/set_bonuses.json")
	for sb in sb_raw.get("sets", []):
		set_bonuses_by_id[int(sb.get("set_id", 0))] = sb

	var edb := _load_json("res://data/config/enemy_db.json")
	for e in edb.get("enemies", []):
		enemies_by_id[str(e.get("id", ""))] = e

	var adb := _load_json("res://data/config/area_registry.json")
	areas_list = adb.get("areas", [])
	for ar in areas_list:
		areas_by_code[str(ar.get("code", ""))] = ar

	var qdb := _load_json("res://data/config/quest_db.json")
	quests_list = qdb.get("quests", [])
	for q in quests_list:
		quests_by_id[str(q.get("id", ""))] = q

	ui_text = _load_json("res://data/config/ui_text.json")
	player_textures = _load_json("res://data/config/player_textures.json")

	var pa_raw := _load_json("res://data/config/photon_arts.json")
	unarmed_pa = pa_raw.get("unarmed", {})
	for cat in pa_raw.get("categories", []):
		var cname := str(cat.get("category", ""))
		photon_arts[cname] = cat
		photon_arts_by_category[cname] = cat

	weapon_timing = _load_json("res://data/config/weapon_timing.json").get("categories", {})
	pa_effects = _load_json("res://data/config/pa_effects.json").get("categories", {})
	effect_db = _load_json("res://data/config/effect_db.json").get("effect_id_rows", [])
	drop_tables = _load_json("res://data/config/drop_tables.json").get("tables", {})
	shop_tables = _load_json("res://data/config/shop_tables.json")
	mag_tables = _load_json("res://data/config/mag_tables.json")
	tower_scaling = _load_json("res://data/config/tower_scaling.json")

	apc_partners_list = _load_json("res://data/config/apc_db.json").get("partners", [])
	for apc in apc_partners_list:
		apc_partners_by_id[str(apc.get("id", ""))] = apc

	passwords_list = _load_json("res://data/config/passwords.json").get("entries", [])


func _load_json(path: String) -> Dictionary:
	var parsed: Variant = PSZAssetLoader.load_json(path)
	return parsed as Dictionary if parsed is Dictionary else {}


func resolve_item_id(item_id: String) -> String:
	ensure_loaded()
	var rid := item_id
	for _hop in range(3):
		if item_aliases.has(rid):
			rid = str(item_aliases[rid])
		else:
			break
	return rid


func get_class_info(class_id: int) -> Dictionary:
	ensure_loaded()
	if class_id >= 0 and class_id < classes.size():
		return classes[class_id]
	return {}


func get_material_cap(class_id: int) -> int:
	var cls := get_class_info(class_id)
	if cls.has("material_cap"):
		return int(cls["material_cap"])
	return 100 if str(cls.get("race", "Human")) == "Human" else 80


func get_class_stats(class_id: int, level: int) -> Dictionary:
	var cls := get_class_info(class_id)
	var lvls: Array = cls.get("levels", [])
	if not lvls.is_empty():
		return lvls[clampi(level - 1, 0, lvls.size() - 1)]
	if class_id >= 0 and class_id < class_db_list.size():
		var cd_lvls: Array = (class_db_list[class_id] as Dictionary).get("levels", [])
		if not cd_lvls.is_empty():
			return cd_lvls[clampi(level - 1, 0, cd_lvls.size() - 1)]
	return {"lv": level, "hp": 80 + level * 8, "pp": 60 + level * 5, "atp": 50 + level * 4, "dfp": 12 + level * 2, "ata": 100 + level * 2, "evp": 14 + level * 2, "mst": 30 + level * 3, "exp": level * 70}


func get_weapon(weapon_id: String) -> Dictionary:
	ensure_loaded()
	var rid := resolve_item_id(weapon_id)
	if weapons_by_id.has(rid):
		return weapons_by_id[rid]
	return weapons_by_id.get("wpn_000", {})


func get_armor(armor_id: String) -> Dictionary:
	ensure_loaded()
	var rid := resolve_item_id(armor_id)
	if armors_by_id.has(rid):
		return armors_by_id[rid]
	return armors_by_id.get("arm_000", {})


func get_unit(unit_id: String) -> Dictionary:
	ensure_loaded()
	var rid := resolve_item_id(unit_id)
	return units_by_id.get(rid, {})


func get_consumable(item_id: String) -> Dictionary:
	ensure_loaded()
	var rid := resolve_item_id(item_id)
	return consumables_by_id.get(rid, {})


func get_technique(tech_id: String) -> Dictionary:
	ensure_loaded()
	return techniques_by_id.get(tech_id, {})


func get_set_bonus(set_id: int) -> Dictionary:
	ensure_loaded()
	if set_id <= 0:
		return {}
	return set_bonuses_by_id.get(set_id, {})


func get_item_by_desc(b0: int, b1: int, b2: int, b3: int) -> Dictionary:
	ensure_loaded()
	return items_by_desc.get(_desc_key(b0, b1, b2, b3), {})


func get_weapon_timing(category: String, pa_variant: int = 0) -> Dictionary:
	ensure_loaded()
	var cat_dict: Dictionary = weapon_timing.get(category, weapon_timing.get("Saber", {}))
	var pa_key := "pa%02d" % clampi(pa_variant, 0, 2)
	if cat_dict.has(pa_key):
		return cat_dict[pa_key]
	return cat_dict.get("pa00", {})


func get_photon_art(category: String, pa_variant: int) -> Dictionary:
	ensure_loaded()
	if category == "Unarmed":
		return {
			"variant": 1,
			"name": str(unarmed_pa.get("name", "Unarmed PA")),
			"power_pct": int(unarmed_pa.get("power_pct", 180)),
			"mult": float(int(unarmed_pa.get("power_pct", 180))) / 100.0,
			"ata_pct": int(unarmed_pa.get("ata_pct", 180)),
			"pp_cost": int(unarmed_pa.get("pp_cost", 10)),
		}
	var cat_entry: Dictionary = photon_arts_by_category.get(category, {})
	var arts: Array = cat_entry.get("arts", [])
	for art in arts:
		if int(art.get("variant", 0)) == pa_variant:
			return art
	return arts[0] if not arts.is_empty() else {}


func get_class_max_tech_lv(class_id: int, tech_id: String) -> int:
	ensure_loaded()
	var tech := get_technique(tech_id)
	var tech_idx := int(tech.get("tech_id", -1))
	if tech_idx < 0 or tech_idx >= max_tech_levels.size():
		return 0
	var cls := get_class_info(class_id)
	var r := 0
	var race := str(cls.get("race", "Human"))
	if race == "Newman":
		r = 1
	elif race == "CAST":
		r = 2
	var j := 0
	var arch := str(cls.get("archetype", "Hunter"))
	if arch == "Ranger":
		j = 1
	elif arch == "Force":
		j = 2
	var map_idx := r * 3 + j
	if map_idx < 0 or map_idx >= class_archetype_map.size():
		return 0
	var col := int(class_archetype_map[map_idx])
	var row: Array = max_tech_levels[tech_idx]
	if col < 0 or col >= row.size():
		return 0
	return int(row[col])


func get_force_tech_mult(class_id: int, tech_id_or_element: String) -> float:
	ensure_loaded()
	var cls := get_class_info(class_id)
	if str(cls.get("archetype", "")) != "Force":
		return 1.0
	var r := 1 if str(cls.get("race", "Human")) == "Newman" else 0
	var g := 1 if str(cls.get("gender", "Male")) == "Female" else 0
	var row_idx := r * 2 + g
	if row_idx < 0 or row_idx >= force_tech_multipliers.size():
		return 1.0
	var key := tech_id_or_element.to_lower()
	var col_idx := -1
	if key in ["fire", "tech_foie"]:
		col_idx = 0
	elif key in ["ice", "tech_barta"]:
		col_idx = 1
	elif key in ["lightning", "tech_zonde"]:
		col_idx = 2
	elif key in ["light", "tech_grants"]:
		col_idx = 3
	elif key in ["dark", "tech_megid"]:
		col_idx = 4
	elif key in ["resta", "tech_resta", "anti", "tech_anti", "heal"]:
		col_idx = 5
	if col_idx < 0:
		return 1.0
	var row: Array = force_tech_multipliers[row_idx]
	if col_idx >= row.size():
		return 1.0
	return float(row[col_idx])


func get_valid_armors() -> Array:
	ensure_loaded()
	return valid_armors_list


func get_enemy(enemy_id: String) -> Dictionary:
	ensure_loaded()
	return enemies_by_id.get(enemy_id, {})


func get_area(code: String) -> Dictionary:
	ensure_loaded()
	return areas_by_code.get(code, {})


func get_quest(quest_id: String) -> Dictionary:
	ensure_loaded()
	return quests_by_id.get(quest_id, {})


func get_player_texture_variants(model_code: String) -> Array:
	ensure_loaded()
	var arr = player_textures.get(model_code, [])
	return arr if arr is Array else []


func get_body_anim_group(class_id: int) -> String:
	# Exact 1:1 retail PSZ body-motion rule from arm9/FUN_0203eb5c.c & FUN_0203ee1c.c:
	#   Human Force Male (FOmar) -> "sm", Human Force Female (FOmarl) -> "sw",
	#   All other Males -> "m", All other Females -> "w".
	var cls := get_class_info(class_id)
	var is_female := str(cls.get("gender", "Male")) == "Female"
	var is_human_force := str(cls.get("race", "Human")) == "Human" and str(cls.get("archetype", "Hunter")) == "Force"
	if is_human_force:
		return "sw" if is_female else "sm"
	return "w" if is_female else "m"


func get_city_anim_lib_path(class_id: int) -> String:
	var grp := get_body_anim_group(class_id)
	var p := "res://data/animations/player/city_%s.tres" % grp
	if PSZAssetLoader.exists(p):
		return p
	return "res://data/animations/player/city_m.tres"


func get_weapon_anim_lib_path(category: String, body_group: String = "m") -> String:
	var key := category.to_lower().replace(" ", "_")
	var gp := "res://data/animations/weapons/%s/%s.tres" % [body_group, key]
	if PSZAssetLoader.exists(gp):
		return gp
	var p := "res://data/animations/weapons/%s.tres" % key
	if PSZAssetLoader.exists(p):
		return p
	return "res://data/animations/weapons/m/saber.tres"


func get_shop_entries(shop_key: String, max_tier: int = 8) -> Array[Dictionary]:
	ensure_loaded()
	var shop: Dictionary = shop_tables.get(shop_key, {})
	var tiers: Array = shop.get("tiers", [])
	var seen := {}
	var out: Array[Dictionary] = []
	for ti in range(mini(tiers.size(), maxi(0, max_tier) + 1)):
		var tier_list: Array = tiers[ti]
		for row in tier_list:
			var iid := str(row.get("item_id", ""))
			if iid.is_empty():
				var desc: Array = row.get("desc", [])
				if desc.size() >= 4:
					var resolved := get_item_by_desc(int(desc[0]), int(desc[1]), int(desc[2]), int(desc[3]))
					iid = str(resolved.get("id", ""))
			if iid.is_empty() or seen.has(iid):
				continue
			seen[iid] = true
			out.append({"item_id": iid, "name": str(row.get("name", "")), "tier": ti, "desc": row.get("desc", [])})
	return out


func get_shop_weapons(max_tier: int = 3, limit: int = 24) -> Array:
	ensure_loaded()
	var out: Array = []
	for entry in get_shop_entries("weapon_shop", clampi(max_tier, 0, 8)):
		var w := get_weapon(str(entry["item_id"]))
		if not w.is_empty() and not bool(w.get("placeholder", false)):
			out.append(w)
			if out.size() >= limit:
				return out
	for w in weapons_list:
		if int(w.get("tier", 0)) <= max_tier and int(w.get("rarity", 1)) <= max_tier + 2:
			if not out.has(w):
				out.append(w)
				if out.size() >= limit:
					break
	return out


func get_shop_armors(max_tier: int = 3, limit: int = 12) -> Array:
	ensure_loaded()
	var out: Array = []
	for entry in get_shop_entries("armor_shop", clampi(max_tier, 0, 8)):
		var a := get_armor(str(entry["item_id"]))
		if not a.is_empty() and not bool(a.get("placeholder", false)):
			out.append(a)
			if out.size() >= limit:
				return out
	for a in valid_armors_list:
		if int(a.get("tier", 0)) <= max_tier:
			if not out.has(a):
				out.append(a)
				if out.size() >= limit:
					break
	return out


func get_shop_units(max_tier: int = 3, limit: int = 16) -> Array:
	ensure_loaded()
	var out: Array = []
	for entry in get_shop_entries("unit_shop", clampi(max_tier, 0, 8)):
		var u := get_unit(str(entry["item_id"]))
		if not u.is_empty() and not bool(u.get("placeholder", false)):
			out.append(u)
			if out.size() >= limit:
				return out
	for u in units_list:
		if not bool(u.get("placeholder", false)) and int(u.get("rarity", 1)) <= max_tier + 2:
			if not out.has(u):
				out.append(u)
				if out.size() >= limit:
					break
	return out


func get_deploy_data(room_id: String, mode: String = "d") -> Dictionary:
	var path := "res://data/stages/deploy/%s/%s.deploy.json" % [mode, room_id]
	if not PSZAssetLoader.resolve_data_path(path).is_empty():
		return _load_json(path)
	for fallback in ["s", "f2", "f3", "f4"]:
		var fp := "res://data/stages/deploy/%s/%s.deploy.json" % [fallback, room_id]
		if not PSZAssetLoader.resolve_data_path(fp).is_empty():
			return _load_json(fp)
	return {}


func get_class_equip_bit(class_id: int) -> int:
	ensure_loaded()
	var cls := get_class_info(class_id)
	var r := 0
	var race := str(cls.get("race", "Human"))
	if race == "Newman":
		r = 1
	elif race == "CAST":
		r = 2
	var j := 0
	var arch := str(cls.get("archetype", "Hunter"))
	if arch == "Ranger":
		j = 1
	elif arch == "Force":
		j = 2
	var map_idx := r * 3 + j
	if map_idx >= 0 and map_idx < class_archetype_map.size():
		return clampi(int(class_archetype_map[map_idx]), 0, 6)
	return 0


func can_class_equip_mask(class_id: int, class_mask: int) -> bool:
	if class_mask <= 0:
		return false
	var bit := get_class_equip_bit(class_id)
	return (class_mask & (1 << bit)) != 0


func format_class_mask(class_mask: int) -> String:
	if class_mask <= 0:
		return "None"
	match class_mask:
		127: return "All Classes"
		7: return "Hunters"
		24: return "Rangers"
		96: return "Forces"
		41: return "Humans"
		66: return "Newmans"
		20: return "CASTs"
		107: return "Human / Newman"
		21: return "HUmar / HUcast / RAcast"
		106: return "HUnewm / RAmar / Forces"
	var labels: Array[String] = ["HUmar", "HUnewm", "HUcast", "RAmar", "RAcast", "FOmar", "FOnewm"]
	var parts: Array[String] = []
	for i in range(labels.size()):
		if (class_mask & (1 << i)) != 0:
			parts.append(labels[i])
	return "None" if parts.is_empty() else " / ".join(parts)


func check_equip_weapon(class_id: int, level: int, weapon_id: String) -> Dictionary:
	ensure_loaded()
	var w := get_weapon(weapon_id)
	var class_mask := int(w.get("class_mask", 127))
	var req_lv := maxi(1, int(w.get("req_lv", 1)))
	var class_ok := can_class_equip_mask(class_id, class_mask)
	var level_ok := level >= req_lv
	var classes_label := format_class_mask(class_mask)
	var reasons: Array[String] = []
	if not class_ok:
		reasons.append("Class locked (%s)" % classes_label)
	if not level_ok:
		reasons.append("Requires Lv.%d" % req_lv)
	return {
		"ok": class_ok and level_ok,
		"class_ok": class_ok,
		"level_ok": level_ok,
		"req_lv": req_lv,
		"class_mask": class_mask,
		"classes_label": classes_label,
		"reason": " & ".join(reasons),
	}


func check_equip_armor(class_id: int, level: int, armor_id: String) -> Dictionary:
	ensure_loaded()
	var a := get_armor(armor_id)
	var class_mask := int(a.get("class_mask", 127))
	var min_lv := maxi(1, int(a.get("min_lv", 1)))
	var class_ok := can_class_equip_mask(class_id, class_mask)
	var level_ok := level >= min_lv
	var classes_label := format_class_mask(class_mask)
	var reasons: Array[String] = []
	if not class_ok:
		reasons.append("Class locked (%s)" % classes_label)
	if not level_ok:
		reasons.append("Requires Lv.%d" % min_lv)
	return {
		"ok": class_ok and level_ok,
		"class_ok": class_ok,
		"level_ok": level_ok,
		"req_lv": min_lv,
		"class_mask": class_mask,
		"classes_label": classes_label,
		"reason": " & ".join(reasons),
	}


func format_unit_effect_short(unit: Dictionary) -> String:
	var effs: Array = unit.get("effects", [])
	if effs.is_empty():
		var st_fb := str(unit.get("stat", ""))
		var bv := int(unit.get("bonus", 0))
		if not st_fb.is_empty() and st_fb != "none" and bv != 0:
			return "%s +%d" % [st_fb.to_upper(), bv]
		return str(unit.get("description", "Special Unit")).strip_edges()
	var parts: Array[String] = []
	for e in effs:
		var st_k := str(e.get("stat", ""))
		var val := int(e.get("value", 0))
		match st_k:
			"protect_burn": parts.append("Immune: Burn")
			"protect_freeze": parts.append("Immune: Freeze")
			"protect_stun": parts.append("Immune: Stun/Paralyze")
			"protect_confuse": parts.append("Immune: Confuse")
			"protect_poison": parts.append("Immune: Poison")
			"protect_slow": parts.append("Immune: Slow")
			"hp_recovery": parts.append("HP Regen +%d" % val)
			"pp_recovery": parts.append("PP Regen +%d" % val)
			"res_fire": parts.append("Fire Res +%d" % val)
			"res_ice": parts.append("Ice Res +%d" % val)
			"res_lightning": parts.append("Thun Res +%d" % val)
			"res_light": parts.append("Light Res +%d" % val)
			"res_dark": parts.append("Dark Res +%d" % val)
			"res_all": parts.append("All Res +%d" % val)
			"element_lv": parts.append("Elem Lv +%d" % val)
			"tech_lv_boost": parts.append("Tech Lv +%d" % val)
			"compress_pa": parts.append("Charge Speed+")
			"pa_save": parts.append("PA PP -%d%%" % val)
			"tech_save": parts.append("Tech PP -%d%%" % val)
			"max_hp": parts.append("Max HP +%d" % val)
			"max_pp": parts.append("Max PP +%d" % val)
			_: parts.append("%s +%d" % [st_k.to_upper(), val])
	return ", ".join(parts)
