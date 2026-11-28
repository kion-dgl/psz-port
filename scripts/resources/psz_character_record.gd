class_name PSZCharacterRecord
extends Resource
## Authentic Phantasy Star Zero save character record with per-instance gear, Mag, Tech caps, Materials & Personal Trunk.

@export var slot_index: int = 0
@export var char_name: String = "HUNTER"
@export var class_id: int = 0
@export var variant_index: int = 0
@export var texture_index: int = 0
@export var voice_index: int = 0
@export var level: int = 1
@export var exp_points: int = 0
@export var meseta: int = 500
@export var current_hp: int = 82
@export var current_pp: int = 67
@export var equipped_weapon_id: String = "wpn_saber"
@export var equipped_armor_id: String = "arm_frame"
@export var equipped_units: Array = []
@export var weapon_grind: int = 0
@export var weapon_element: String = "None"
@export var weapon_element_lv: int = 0
@export var mag_name: String = "Mag"
@export var mag_level: int = 5
@export var mag_pow: int = 5
@export var mag_guard: int = 0
@export var mag_hit: int = 0
@export var mag_mind: int = 0
@export var photon_blast: String = "Flozir"
@export var photon_gauge: float = 0.0
@export var mag_equipped: bool = true
@export var story_chapter: int = 0
@export var story_progress: int = 0  # Retail PSZ progress: 0=unseen intro, 1000..1999 Ch.1, ..., 8000=Story Cleared
@export var story_flags: Dictionary = {}  # Retail flags: 43..49=Area Clears, 52..131=NPC first-talk states
@export var story_work_vars: Dictionary = {}  # Retail charasavework.dnr W_FavSarisa(0)..W_SelectMemory04(11)
@export var tower_best_floor: int = 1
@export var inventory: Array = []
@export var action_palette: Array = ["attack", "dodge", "heavy", "tech_foie", "tech_resta", "itm_monomate"]
@export var cleared_quests: Array = []
@export var play_time_seconds: float = 0.0

# Per-instance & progression data (Ov012/ARM9 1:1)
@export var equipped_weapon_uid: String = ""
@export var equipped_armor_uid: String = ""
@export var equipped_weapon_instance: Dictionary = {}
@export var equipped_armor_instance: Dictionary = {}
@export var materials_used: Dictionary = {"hp": 0, "pp": 0, "pow": 0, "guard": 0, "hit": 0, "swift": 0, "mind": 0}
@export var tech_levels: Dictionary = {}
@export var personal_trunk_items: Array = []  # 100-slot personal character trunk
@export var mag_nature: String = "Healing"
@export var mag_feed_gauge: Dictionary = {"pow": 0, "guard": 0, "hit": 0, "mind": 0}
@export var next_item_uid: int = 1

const PERSONAL_TRUNK_CAP := 100


static func create_new(slot: int, p_name: String, p_class_id: int, p_variant: int, db: PSZDataDB) -> PSZCharacterRecord:
	db.ensure_loaded()
	var rec := PSZCharacterRecord.new()
	rec.slot_index = slot
	rec.char_name = p_name.strip_edges().substr(0, 12)
	if rec.char_name.is_empty():
		rec.char_name = "HUNTER"
	rec.class_id = clampi(p_class_id, 0, 13)
	rec.variant_index = maxi(0, p_variant)
	rec.level = 1
	rec.exp_points = 0
	rec.meseta = 500

	var stats := db.get_class_stats(rec.class_id, 1)
	rec.current_hp = int(stats.get("hp", 82))
	rec.current_pp = int(stats.get("pp", 67))

	var cls := db.get_class_info(rec.class_id)
	var arch: String = str(cls.get("archetype", "Hunter"))
	if arch == "Ranger":
		rec.equipped_weapon_id = "wpn_handgun"
	elif arch == "Force":
		rec.equipped_weapon_id = "wpn_rod"
	else:
		rec.equipped_weapon_id = "wpn_saber"
	rec.equipped_armor_id = "arm_frame"

	var w_inst := rec._build_default_instance(rec.equipped_weapon_id, "weapon", db)
	var a_inst := rec._build_default_instance(rec.equipped_armor_id, "armor", db)
	a_inst["slots"] = maxi(1, int(db.get_armor(rec.equipped_armor_id).get("slots", 1)))
	rec.equipped_weapon_instance = w_inst
	rec.equipped_weapon_uid = str(w_inst.get("uid", ""))
	rec.equipped_armor_instance = a_inst
	rec.equipped_armor_uid = str(a_inst.get("uid", ""))

	rec.inventory = [
		w_inst,
		a_inst,
		{"id": "itm_monomate", "type": "consumable", "qty": 5},
		{"id": "itm_monofluid", "type": "consumable", "qty": 5},
		{"id": "itm_telepipe", "type": "consumable", "qty": 1},
	]
	rec.materials_used = {"hp": 0, "pp": 0, "pow": 0, "guard": 0, "hit": 0, "swift": 0, "mind": 0}
	rec.mag_feed_gauge = {"pow": 0, "guard": 0, "hit": 0, "mind": 0}
	rec.tech_levels = {}
	for t in db.techniques_list:
		var tid := str(t.get("id", ""))
		var cap := db.get_class_max_tech_lv(rec.class_id, tid)
		if cap > 0 and tid in ["tech_foie", "tech_resta"]:
			rec.tech_levels[tid] = 1
		else:
			rec.tech_levels[tid] = 0

	var can_tech := db.get_class_max_tech_lv(rec.class_id, "tech_foie") > 0 or bool(cls.get("can_use_techs", true))
	if can_tech and db.get_class_max_tech_lv(rec.class_id, "tech_resta") > 0:
		rec.action_palette = ["attack", "dodge", "heavy", "tech_foie", "tech_resta", "itm_monomate"]
	else:
		rec.action_palette = ["attack", "dodge", "heavy", "photon_art", "itm_monomate", "itm_dimate"]
	return rec


func _alloc_uid() -> String:
	var u := "uid_%06d" % next_item_uid
	next_item_uid += 1
	return u


func _build_default_instance(item_id: String, item_type: String, db: PSZDataDB) -> Dictionary:
	var uid := _alloc_uid()
	if item_type == "weapon":
		var w := db.get_weapon(item_id)
		var elem := str(w.get("fixed_element_name", "None"))
		if elem == "Random" or elem.is_empty() or elem == "0":
			elem = "None"
		var elem_lv := int(w.get("max_element_lv", 0)) if elem != "None" else 0
		return {
			"uid": uid,
			"id": item_id,
			"type": "weapon",
			"qty": 1,
			"grind": 0,
			"element": elem,
			"element_lv": elem_lv,
			"pa": str(w.get("pa", "")),
			"pa_variant": int(w.get("pa_variant", 0)),
			"attrs": {"native": 0, "beast": 0, "machine": 0, "dark": 0, "hit": 0},
		}
	if item_type == "armor":
		var a := db.get_armor(item_id)
		return {
			"uid": uid,
			"id": item_id,
			"type": "armor",
			"qty": 1,
			"grind": 0,
			"slots": clampi(int(a.get("slots", 1)), 0, 4),
		}
	return {"uid": uid, "id": item_id, "type": item_type, "qty": 1}


func _sync_weapon_instance_with_legacy(db: PSZDataDB) -> void:
	var res_eq := db.resolve_item_id(equipped_weapon_id)
	var inst_id := db.resolve_item_id(str(equipped_weapon_instance.get("id", "")))
	if equipped_weapon_instance.is_empty() or inst_id != res_eq:
		equipped_weapon_instance = _build_default_instance(equipped_weapon_id, "weapon", db)
		equipped_weapon_instance["grind"] = weapon_grind
		if weapon_element != "None" and not weapon_element.is_empty():
			equipped_weapon_instance["element"] = weapon_element
			equipped_weapon_instance["element_lv"] = weapon_element_lv
		equipped_weapon_uid = str(equipped_weapon_instance.get("uid", ""))
	else:
		# Respect external legacy mutations like `ch.weapon_grind = 15`
		equipped_weapon_instance["grind"] = weapon_grind
		if weapon_element != "None" and not weapon_element.is_empty():
			equipped_weapon_instance["element"] = weapon_element
			equipped_weapon_instance["element_lv"] = weapon_element_lv


func _sync_armor_instance_with_legacy(db: PSZDataDB) -> void:
	var res_arm := db.resolve_item_id(equipped_armor_id)
	var inst_id := db.resolve_item_id(str(equipped_armor_instance.get("id", "")))
	if equipped_armor_instance.is_empty() or inst_id != res_arm:
		equipped_armor_instance = _build_default_instance(equipped_armor_id, "armor", db)
		equipped_armor_uid = str(equipped_armor_instance.get("uid", ""))


func can_equip_weapon(weapon_id: String, db: PSZDataDB) -> Dictionary:
	return db.check_equip_weapon(class_id, level, weapon_id)


func can_equip_armor(armor_id: String, db: PSZDataDB) -> Dictionary:
	return db.check_equip_armor(class_id, level, armor_id)


func equip_weapon_instance(inst_or_id: Variant, db: PSZDataDB, force: bool = false) -> Dictionary:
	if inst_or_id is Dictionary:
		var inst: Dictionary = inst_or_id
		var wid := str(inst.get("id", "wpn_saber"))
		if not force:
			var chk := can_equip_weapon(wid, db)
			if not bool(chk.get("ok", true)):
				return {"ok": false, "msg": str(chk.get("reason", "Cannot equip."))}
		equipped_weapon_instance = inst.duplicate(true)
		if str(equipped_weapon_instance.get("uid", "")).is_empty():
			equipped_weapon_instance["uid"] = _alloc_uid()
		equipped_weapon_uid = str(equipped_weapon_instance["uid"])
		equipped_weapon_id = wid
		weapon_grind = int(equipped_weapon_instance.get("grind", 0))
		weapon_element = str(equipped_weapon_instance.get("element", "None"))
		weapon_element_lv = int(equipped_weapon_instance.get("element_lv", 0))
		return {"ok": true, "msg": "Equipped"}
	var key := str(inst_or_id)
	for entry in inventory:
		if str(entry.get("type", "")) == "weapon" and (str(entry.get("uid", "")) == key or str(entry.get("id", "")) == key):
			return equip_weapon_instance(entry, db, force)
	if not force:
		var chk_s := can_equip_weapon(key, db)
		if not bool(chk_s.get("ok", true)):
			return {"ok": false, "msg": str(chk_s.get("reason", "Cannot equip."))}
	equipped_weapon_id = key
	equipped_weapon_instance = _build_default_instance(key, "weapon", db)
	equipped_weapon_uid = str(equipped_weapon_instance.get("uid", ""))
	weapon_grind = int(equipped_weapon_instance.get("grind", 0))
	weapon_element = str(equipped_weapon_instance.get("element", "None"))
	weapon_element_lv = int(equipped_weapon_instance.get("element_lv", 0))
	return {"ok": true, "msg": "Equipped"}


func equip_armor_instance(inst_or_id: Variant, db: PSZDataDB, force: bool = false) -> Dictionary:
	if inst_or_id is Dictionary:
		var inst: Dictionary = inst_or_id
		var aid := str(inst.get("id", "arm_frame"))
		if not force:
			var chk := can_equip_armor(aid, db)
			if not bool(chk.get("ok", true)):
				return {"ok": false, "msg": str(chk.get("reason", "Cannot equip."))}
		equipped_armor_instance = inst.duplicate(true)
		if str(equipped_armor_instance.get("uid", "")).is_empty():
			equipped_armor_instance["uid"] = _alloc_uid()
		equipped_armor_uid = str(equipped_armor_instance["uid"])
		equipped_armor_id = aid
		return {"ok": true, "msg": "Equipped"}
	var key := str(inst_or_id)
	for entry in inventory:
		if str(entry.get("type", "")) == "armor" and (str(entry.get("uid", "")) == key or str(entry.get("id", "")) == key):
			return equip_armor_instance(entry, db, force)
	if not force:
		var chk_s := can_equip_armor(key, db)
		if not bool(chk_s.get("ok", true)):
			return {"ok": false, "msg": str(chk_s.get("reason", "Cannot equip."))}
	equipped_armor_id = key
	equipped_armor_instance = _build_default_instance(key, "armor", db)
	equipped_armor_uid = str(equipped_armor_instance.get("uid", ""))
	return {"ok": true, "msg": "Equipped"}


func get_total_materials_used() -> int:
	var tot := 0
	for k in ["hp", "pp", "pow", "guard", "hit", "swift", "mind"]:
		tot += int(materials_used.get(k, 0))
	return tot


func get_material_cap(db: PSZDataDB) -> int:
	return db.get_material_cap(class_id)


func use_material(mat_id: String, db: PSZDataDB) -> Dictionary:
	var rid := db.resolve_item_id(mat_id)
	if rid == "itm_reset_material":
		if get_total_materials_used() <= 0:
			return {"ok": false, "msg": "No Materials used to reset."}
		if not consume_item(mat_id):
			return {"ok": false, "msg": "Reset Material not in inventory."}
		materials_used = {"hp": 0, "pp": 0, "pow": 0, "guard": 0, "hit": 0, "swift": 0, "mind": 0}
		return {"ok": true, "msg": "All used Materials were reset to 0."}

	var key := ""
	match rid:
		"itm_hp_material": key = "hp"
		"itm_pp_material": key = "pp"
		"itm_power_material": key = "pow"
		"itm_guard_material": key = "guard"
		"itm_hit_material": key = "hit"
		"itm_swift_material": key = "swift"
		"itm_mind_material": key = "mind"
		_:
			return {"ok": false, "msg": "Not a valid Material."}

	var cap := get_material_cap(db)
	var used := get_total_materials_used()
	if used >= cap:
		return {"ok": false, "msg": "Material limit reached (%d / %d)." % [used, cap]}
	if not consume_item(mat_id):
		return {"ok": false, "msg": "Material not in inventory."}
	materials_used[key] = int(materials_used.get(key, 0)) + 1
	return {"ok": true, "msg": "Used %s (%d / %d)." % [key.to_upper(), used + 1, cap]}


const TECH_INDEX_TO_ID: Array[String] = [
	"tech_foie", "tech_barta", "tech_zonde", "tech_grants", "tech_megid",
	"tech_resta", "tech_anti", "tech_shifta", "tech_deband", "tech_jellen", "tech_zalure",
]


static func resolve_tech_disk_info(tech_or_disk_id: String, db: PSZDataDB = null) -> Dictionary:
	var tid := tech_or_disk_id
	var idx := -1
	if tech_or_disk_id.begins_with("disk_"):
		idx = int(tech_or_disk_id.substr(5))
		if db != null:
			db.ensure_loaded()
			for t in db.techniques_list:
				if int(t.get("tech_id", -1)) == idx:
					tid = str(t.get("id", ""))
					break
		if not tid.begins_with("tech_") and idx >= 0 and idx < TECH_INDEX_TO_ID.size():
			tid = TECH_INDEX_TO_ID[idx]
	elif db != null:
		db.ensure_loaded()
		var t := db.get_technique(tech_or_disk_id)
		idx = int(t.get("tech_id", TECH_INDEX_TO_ID.find(tech_or_disk_id)))
	else:
		idx = TECH_INDEX_TO_ID.find(tech_or_disk_id)
	if idx < 0:
		idx = 0
		tid = "tech_foie"
	var tname := tid.substr(5).capitalize() if tid.begins_with("tech_") else tid
	if db != null:
		var t_rec := db.get_technique(tid)
		if not t_rec.is_empty():
			tname = str(t_rec.get("name", tname))
	return {
		"tech_idx": idx,
		"disk_id": "disk_%02d" % idx,
		"tech_id": tid,
		"name": tname,
	}


func get_tech_level(tech_id: String, db: PSZDataDB) -> int:
	var cap := db.get_class_max_tech_lv(class_id, tech_id)
	if cap <= 0:
		return 0
	return clampi(int(tech_levels.get(tech_id, 0)), 0, cap)


func learn_tech_disk(tech_id: String, disk_lv: int, db: PSZDataDB) -> Dictionary:
	var cap := db.get_class_max_tech_lv(class_id, tech_id)
	var t_rec := db.get_technique(tech_id) if db != null else {}
	var tname := str(t_rec.get("name", tech_id))
	if cap <= 0:
		return {"ok": false, "msg": "This class cannot learn %s." % tname, "tech_id": tech_id, "old_lv": 0, "new_lv": 0}
	if disk_lv > cap:
		return {"ok": false, "msg": "%s Lv.%d exceeds class cap (%d)." % [tname, disk_lv, cap], "tech_id": tech_id, "old_lv": get_tech_level(tech_id, db), "new_lv": get_tech_level(tech_id, db)}
	var cur := int(tech_levels.get(tech_id, 0))
	if disk_lv <= cur:
		return {"ok": false, "msg": "Already know %s at Lv.%d or higher." % [tname, cur], "tech_id": tech_id, "old_lv": cur, "new_lv": cur}
	tech_levels[tech_id] = disk_lv
	return {"ok": true, "msg": "Learned %s Lv.%d!" % [tname, disk_lv], "tech_id": tech_id, "old_lv": cur, "new_lv": disk_lv}


func add_tech_disk(tech_or_disk_id: String, disk_lv: int = 1, db: PSZDataDB = null) -> Dictionary:
	if inventory.size() >= 40:
		return {"ok": false, "msg": "Item Pack is full (40/40)."}
	var info := resolve_tech_disk_info(tech_or_disk_id, db)
	var lv := clampi(disk_lv, 1, 15)
	var inst := {
		"uid": _alloc_uid(),
		"id": str(info["disk_id"]),
		"type": "disk",
		"tech_id": str(info["tech_id"]),
		"level": lv,
		"qty": 1,
	}
	inventory.append(inst)
	return {"ok": true, "entry": inst, "msg": "Added %s Lv.%d Disk" % [str(info["name"]), lv]}


func consume_disk_at(inv_idx: int, db: PSZDataDB) -> Dictionary:
	if inv_idx < 0 or inv_idx >= inventory.size():
		return {"ok": false, "msg": "Disk slot not found."}
	var entry: Dictionary = inventory[inv_idx]
	var iid := str(entry.get("id", ""))
	if str(entry.get("type", "")) != "disk" and not iid.begins_with("disk_"):
		return {"ok": false, "msg": "Not a Technique Disk."}
	var info := resolve_tech_disk_info(str(entry.get("tech_id", iid)), db)
	var tid := str(info["tech_id"])
	var lv := clampi(int(entry.get("level", entry.get("lv", 1))), 1, 15)
	var res := learn_tech_disk(tid, lv, db)
	if bool(res.get("ok", false)):
		inventory.remove_at(inv_idx)
	return res


func get_derived_stats(db: PSZDataDB) -> Dictionary:
	db.ensure_loaded()
	_sync_weapon_instance_with_legacy(db)
	_sync_armor_instance_with_legacy(db)

	var base := db.get_class_stats(class_id, level)
	var wpn := db.get_weapon(equipped_weapon_id)
	var arm := db.get_armor(equipped_armor_id)
	var w_attrs: Dictionary = equipped_weapon_instance.get("attrs", {})

	var mat_hp := int(materials_used.get("hp", 0)) * 2
	var mat_pp := int(materials_used.get("pp", 0)) * 2
	var mat_pow := int(materials_used.get("pow", 0))
	var mat_guard := int(materials_used.get("guard", 0))
	var mat_hit := int(materials_used.get("hit", 0))
	var mat_swift := int(materials_used.get("swift", 0))
	var mat_mind := int(materials_used.get("mind", 0))

	var max_hp := int(base.get("hp", 80)) + mat_hp
	var max_pp := int(base.get("pp", 60)) + mat_pp
	var grind_bonus := maxi(0, weapon_grind) * 2
	var arm_grind_bonus := maxi(0, int(equipped_armor_instance.get("grind", 0))) * 2

	var cat_id := int(wpn.get("cat_id", 1))
	var cat_name := str(wpn.get("category", "Saber"))
	var is_tech_wpn := (cat_id >= 14 and cat_id <= 16) or (cat_name in ["Rod", "Wand", "Slicer"])
	var is_gun_wpn := (cat_id >= 8 and cat_id <= 13) or (cat_name in ["Handgun", "Rifle", "Gunblade", "Mechgun", "Bazooka", "Laser Cannon"])

	var m_pow := mag_pow if mag_equipped else 0
	var m_guard := mag_guard if mag_equipped else 0
	var m_hit := mag_hit if mag_equipped else 0
	var m_mind := mag_mind if mag_equipped else 0

	var base_atp := int(base.get("atp", 50)) + mat_pow + m_pow
	var base_mst := int(base.get("mst", 30)) + mat_mind + m_mind
	var wpn_atp_min := (int(wpn.get("atp_min", wpn.get("atp", 0))) + grind_bonus) if not is_tech_wpn else 0
	var wpn_atp_max := (int(wpn.get("atp_max", wpn.get("atp", 0))) + grind_bonus) if not is_tech_wpn else 0
	var wpn_mst_min := (int(wpn.get("mst_min", wpn.get("mst", 0))) + grind_bonus) if is_tech_wpn else 0
	var wpn_mst_max := (int(wpn.get("mst_max", wpn.get("mst", 0))) + grind_bonus) if is_tech_wpn else 0

	var w_bonuses: Dictionary = wpn.get("stat_bonuses", {})
	var a_bonuses: Dictionary = arm.get("stat_bonuses", {})

	var atp := base_atp + wpn_atp_max + int(w_bonuses.get("atp", 0)) + int(a_bonuses.get("atp", 0))
	var dfp := int(base.get("dfp", 10)) + mat_guard + m_guard + int(arm.get("dfp", 0)) + arm_grind_bonus + int(w_bonuses.get("dfp", 0)) + int(a_bonuses.get("dfp", 0))
	var ata := int(base.get("ata", 100)) + mat_hit + m_hit + int(wpn.get("ata", 0)) + int(w_attrs.get("hit", 0)) + int(w_bonuses.get("ata", 0)) + int(a_bonuses.get("ata", 0))
	var evp := int(base.get("evp", 15)) + mat_swift + int(arm.get("evp", 0)) + int(w_bonuses.get("evp", 0)) + int(a_bonuses.get("evp", 0))
	var mst := base_mst + wpn_mst_max + int(w_bonuses.get("mst", 0)) + int(a_bonuses.get("mst", 0))
	var crit_bonus := int(wpn.get("crit_bonus", 0))

	var raw_res: Dictionary = arm.get("resists", {})
	var resists := {
		"fire": int(raw_res.get("fire", 0)),
		"ice": int(raw_res.get("ice", 0)),
		"lightning": int(raw_res.get("lightning", 0)),
		"light": int(raw_res.get("light", 0)),
		"dark": int(raw_res.get("dark", 0)),
	}

	# Apply equipped Armor Units (1:1 exact values from uniprm.rel `effects`, no bogus x2!)
	var inst_slots := int(equipped_armor_instance.get("slots", arm.get("slots", 1)))
	var max_slots := maxi(0, mini(int(arm.get("slots", 4)), inst_slots))
	if not equipped_units.is_empty() and max_slots == 0:
		# Legacy character or unit test setting equipped_units directly
		max_slots = mini(int(arm.get("slots", 1)), equipped_units.size())

	var tech_unit_boosts := {}
	var status_immunities: Array[String] = []
	var hp_recovery := 0
	var pp_recovery := 0
	var element_lv_bonus := 0
	var tech_lv_bonus := 0
	var compress_pa := false
	var pa_save_pct := 0
	var tech_save_pct := 0
	for i in range(mini(max_slots, equipped_units.size())):
		var u_entry = equipped_units[i]
		var uid_str := str(u_entry.get("id", "")) if u_entry is Dictionary else str(u_entry)
		var u := db.get_unit(uid_str)
		if u.is_empty():
			continue
		var effects: Array = u.get("effects", [])
		if effects.is_empty():
			var bonus := int(u.get("bonus", 0))
			effects = [{"stat": str(u.get("stat", "")), "value": bonus}]
		for eff in effects:
			var st_k := str(eff.get("stat", ""))
			var val := int(eff.get("value", 0))
			match st_k:
				"atp": atp += val
				"dfp": dfp += val
				"ata": ata += val
				"evp": evp += val
				"mst": mst += val
				"hp", "max_hp": max_hp += val
				"pp", "max_pp": max_pp += val
				"crit": crit_bonus += val
				"hp_recovery": hp_recovery = maxi(hp_recovery, val)
				"pp_recovery": pp_recovery = maxi(pp_recovery, val)
				"element_lv": element_lv_bonus = maxi(element_lv_bonus, mini(1, val))
				"tech_lv_boost": tech_lv_bonus = maxi(tech_lv_bonus, mini(1, val))
				"compress_pa": compress_pa = true
				"pa_save": pa_save_pct = maxi(pa_save_pct, val)
				"tech_save": tech_save_pct = maxi(tech_save_pct, val)
				"protect_burn":
					if not ("Burn" in status_immunities): status_immunities.append("Burn")
				"protect_freeze":
					if not ("Freeze" in status_immunities): status_immunities.append("Freeze")
				"protect_stun":
					if not ("Stun" in status_immunities): status_immunities.append("Stun")
					if not ("Paralyze" in status_immunities): status_immunities.append("Paralyze")
				"protect_confuse":
					if not ("Confuse" in status_immunities): status_immunities.append("Confuse")
				"protect_poison":
					if not ("Poison" in status_immunities): status_immunities.append("Poison")
				"protect_slow":
					if not ("Slow" in status_immunities): status_immunities.append("Slow")
				"res_fire": resists["fire"] += val
				"res_ice": resists["ice"] += val
				"res_lightning": resists["lightning"] += val
				"res_light": resists["light"] += val
				"res_dark": resists["dark"] += val
				"res_all":
					resists["fire"] += val
					resists["ice"] += val
					resists["lightning"] += val
					resists["light"] += val
					resists["dark"] += val
				"tech_fire", "tech_ice", "tech_lightning", "tech_light", "tech_dark", "tech_resta":
					tech_unit_boosts[st_k] = int(tech_unit_boosts.get(st_k, 0)) + val
				"all":
					atp += val; dfp += val; ata += val; evp += val; mst += val

	# Apply Armor + Weapon Set Bonus (FUN_02084ad0 -> DAT_020f3110)
	var w_set := int(wpn.get("set_id", 0))
	var a_set := int(arm.get("set_id", 0))
	var active_set_id := 0
	var set_bonus := {}
	if w_set > 0 and w_set == a_set:
		set_bonus = db.get_set_bonus(w_set)
		if not set_bonus.is_empty():
			active_set_id = w_set
			atp += int(set_bonus.get("atp", 0))
			dfp += int(set_bonus.get("dfp", 0))
			ata += int(set_bonus.get("ata", 0))
			evp += int(set_bonus.get("evp", 0))
			mst += int(set_bonus.get("mst", 0))

	var next_exp := int(base.get("exp", base.get("exp_req", 70)))
	return {
		"max_hp": max_hp,
		"max_pp": max_pp,
		"atp": atp,
		"dfp": dfp,
		"ata": ata,
		"evp": evp,
		"mst": mst,
		"next_exp": next_exp,
		"base_atp": base_atp,
		"base_mst": base_mst,
		"weapon_atp_min": wpn_atp_min,
		"weapon_atp_max": wpn_atp_max,
		"weapon_mst_min": wpn_mst_min,
		"weapon_mst_max": wpn_mst_max,
		"is_tech_weapon": is_tech_wpn,
		"is_gun_weapon": is_gun_wpn,
		"weapon_attrs": w_attrs,
		"weapon_range_m": float(wpn.get("range_m", 2.5)),
		"weapon_max_targets": int(wpn.get("max_targets", 1)),
		"weapon_hit_angles": wpn.get("hit_angles_deg", [50.0, 50.0, 50.0]),
		"resists": resists,
		"crit_bonus": crit_bonus,
		"active_set_id": active_set_id,
		"set_bonus": set_bonus,
		"tech_unit_boosts": tech_unit_boosts,
		"max_slots": max_slots,
		"status_immunities": status_immunities,
		"hp_recovery": hp_recovery,
		"pp_recovery": pp_recovery,
		"element_lv_bonus": element_lv_bonus,
		"tech_lv_bonus": tech_lv_bonus,
		"compress_pa": compress_pa,
		"pa_save_pct": pa_save_pct,
		"tech_save_pct": tech_save_pct,
	}


func add_exp(amount: int, db: PSZDataDB) -> bool:
	exp_points += maxi(0, amount)
	var leveled := false
	while level < 100:
		var st := db.get_class_stats(class_id, level)
		var req := int(st.get("exp", st.get("exp_req", 70)))
		if req <= 0 or exp_points < req:
			break
		level += 1
		leveled = true
		var nst := db.get_class_stats(class_id, level)
		current_hp = int(nst.get("hp", current_hp))
		current_pp = int(nst.get("pp", current_pp))
	return leveled


func add_item_instance(inst: Dictionary) -> Dictionary:
	var item := inst.duplicate(true)
	if str(item.get("uid", "")).is_empty():
		item["uid"] = _alloc_uid()
	if not item.has("qty"):
		item["qty"] = 1
	inventory.append(item)
	return item


func add_item(item_id: String, item_type: String, qty: int = 1) -> void:
	if item_type in ["consumable", "material", "trap", "element", "grinder"] or item_type in ["Monomate", "Dimate", "Trimate"]:
		var max_stack := 99 if (item_id == "itm_photon_drop" or item_id.begins_with("part_") or item_id.ends_with("_material") or item_id.ends_with("_soul") or item_id.ends_with("grinder") or item_id.begins_with("elm_")) else 10
		for entry in inventory:
			if str(entry.get("id", "")) == item_id:
				entry["qty"] = mini(max_stack, int(entry.get("qty", 1)) + qty)
				return
		inventory.append({"id": item_id, "type": item_type, "qty": qty})
		return

	var count := maxi(1, qty)
	for _i in range(count):
		var inst := {"uid": _alloc_uid(), "id": item_id, "type": item_type, "qty": 1}
		if item_type == "weapon":
			inst["grind"] = 0
			inst["element"] = "None"
			inst["element_lv"] = 0
			inst["attrs"] = {"native": 0, "beast": 0, "machine": 0, "dark": 0, "hit": 0}
		elif item_type == "armor":
			inst["grind"] = 0
			inst["slots"] = 1
		elif item_type == "disk" or item_id.begins_with("disk_"):
			var dinfo := resolve_tech_disk_info(item_id, null)
			inst["id"] = str(dinfo["disk_id"])
			inst["type"] = "disk"
			inst["tech_id"] = str(dinfo["tech_id"])
			inst["level"] = 1
		inventory.append(inst)


func consume_items(item_id: String, count: int) -> bool:
	if count <= 0:
		return true
	if get_item_qty(item_id) < count:
		return false
	var rem := count
	var i := 0
	while i < inventory.size() and rem > 0:
		var entry: Dictionary = inventory[i]
		if str(entry.get("id", "")) == item_id or str(entry.get("uid", "")) == item_id:
			var q := int(entry.get("qty", 1))
			if q <= rem:
				rem -= q
				inventory.remove_at(i)
				continue
			else:
				entry["qty"] = q - rem
				rem = 0
		i += 1
	return true


func consume_item(item_id: String) -> bool:
	for i in range(inventory.size()):
		var entry: Dictionary = inventory[i]
		if str(entry.get("id", "")) == item_id or str(entry.get("uid", "")) == item_id:
			var q := int(entry.get("qty", 1)) - 1
			if q <= 0:
				inventory.remove_at(i)
			else:
				entry["qty"] = q
			return true
	return false


func get_item_qty(item_id: String) -> int:
	var total := 0
	for entry in inventory:
		if str(entry.get("id", "")) == item_id or str(entry.get("uid", "")) == item_id:
			total += int(entry.get("qty", 1))
	return total


func get_race_index(db: PSZDataDB) -> int:
	var cls := db.get_class_info(class_id)
	var r := str(cls.get("race", "Human"))
	if r == "Newman":
		return 1
	if r == "CAST":
		return 2
	return 0


func get_gender_index(db: PSZDataDB) -> int:
	var cls := db.get_class_info(class_id)
	var g := str(cls.get("gender", "Male"))
	return 1 if g == "Female" else 0


func get_job_index(db: PSZDataDB) -> int:
	var cls := db.get_class_info(class_id)
	var a := str(cls.get("archetype", "Hunter"))
	if a == "Ranger":
		return 1
	if a == "Force":
		return 2
	return 0


func get_flag(flag_id: int) -> int:
	return int(story_flags.get(str(flag_id), 0))


func set_flag(flag_id: int, val: int) -> void:
	story_flags[str(flag_id)] = val


func get_work_var(idx: int) -> int:
	return int(story_work_vars.get(str(idx), 0))


func set_work_var(idx: int, val: int) -> void:
	story_work_vars[str(idx)] = val


func get_effective_progress(db: PSZDataDB) -> int:
	if story_progress >= 1000:
		return story_progress
	var r := get_race_index(db)
	return 1000 + r * 100


func to_dict() -> Dictionary:
	return {
		"occupied": true,
		"slot_index": slot_index,
		"char_name": char_name,
		"class_id": class_id,
		"variant_index": variant_index,
		"texture_index": texture_index,
		"voice_index": voice_index,
		"level": level,
		"exp_points": exp_points,
		"meseta": meseta,
		"current_hp": current_hp,
		"current_pp": current_pp,
		"equipped_weapon_id": equipped_weapon_id,
		"equipped_armor_id": equipped_armor_id,
		"equipped_weapon_uid": equipped_weapon_uid,
		"equipped_armor_uid": equipped_armor_uid,
		"equipped_weapon_instance": equipped_weapon_instance,
		"equipped_armor_instance": equipped_armor_instance,
		"equipped_units": equipped_units,
		"weapon_grind": weapon_grind,
		"weapon_element": weapon_element,
		"weapon_element_lv": weapon_element_lv,
		"mag_name": mag_name,
		"mag_level": mag_level,
		"mag_pow": mag_pow,
		"mag_guard": mag_guard,
		"mag_hit": mag_hit,
		"mag_mind": mag_mind,
		"mag_nature": mag_nature,
		"mag_feed_gauge": mag_feed_gauge,
		"mag_equipped": mag_equipped,
		"photon_blast": photon_blast,
		"materials_used": materials_used,
		"tech_levels": tech_levels,
		"personal_trunk_items": personal_trunk_items,
		"next_item_uid": next_item_uid,
		"story_chapter": story_chapter,
		"story_progress": story_progress,
		"story_flags": story_flags,
		"story_work_vars": story_work_vars,
		"tower_best_floor": tower_best_floor,
		"inventory": inventory,
		"action_palette": action_palette,
		"cleared_quests": cleared_quests,
		"play_time_seconds": play_time_seconds,
	}


static func from_dict(d: Dictionary) -> PSZCharacterRecord:
	var r := PSZCharacterRecord.new()
	r.slot_index = int(d.get("slot_index", 0))
	r.char_name = str(d.get("char_name", "HUNTER"))
	r.class_id = clampi(int(d.get("class_id", 0)), 0, 13)
	r.variant_index = int(d.get("variant_index", 0))
	r.texture_index = int(d.get("texture_index", 0))
	r.voice_index = int(d.get("voice_index", 0))
	r.level = clampi(int(d.get("level", 1)), 1, 100)
	r.exp_points = int(d.get("exp_points", 0))
	r.meseta = int(d.get("meseta", 500))
	r.current_hp = int(d.get("current_hp", 82))
	r.current_pp = int(d.get("current_pp", 67))
	r.equipped_weapon_id = str(d.get("equipped_weapon_id", "wpn_saber"))
	r.equipped_armor_id = str(d.get("equipped_armor_id", "arm_frame"))
	r.equipped_weapon_uid = str(d.get("equipped_weapon_uid", ""))
	r.equipped_armor_uid = str(d.get("equipped_armor_uid", ""))
	var winst = d.get("equipped_weapon_instance", {})
	r.equipped_weapon_instance = winst if winst is Dictionary else {}
	var ainst = d.get("equipped_armor_instance", {})
	r.equipped_armor_instance = ainst if ainst is Dictionary else {}
	r.equipped_units = d.get("equipped_units", [])
	r.weapon_grind = int(d.get("weapon_grind", 0))
	r.weapon_element = str(d.get("weapon_element", "None"))
	r.weapon_element_lv = int(d.get("weapon_element_lv", 0))
	r.mag_name = str(d.get("mag_name", "Mag"))
	r.mag_level = int(d.get("mag_level", 5))
	r.mag_pow = int(d.get("mag_pow", 5))
	r.mag_guard = int(d.get("mag_guard", 0))
	r.mag_hit = int(d.get("mag_hit", 0))
	r.mag_mind = int(d.get("mag_mind", 0))
	r.mag_nature = str(d.get("mag_nature", "Healing"))
	var mfg = d.get("mag_feed_gauge", {"pow": 0, "guard": 0, "hit": 0, "mind": 0})
	r.mag_feed_gauge = mfg if mfg is Dictionary else {"pow": 0, "guard": 0, "hit": 0, "mind": 0}
	r.mag_equipped = bool(d.get("mag_equipped", true))
	r.photon_blast = str(d.get("photon_blast", "Flozir"))
	var mu = d.get("materials_used", {"hp": 0, "pp": 0, "pow": 0, "guard": 0, "hit": 0, "swift": 0, "mind": 0})
	r.materials_used = mu if mu is Dictionary else {"hp": 0, "pp": 0, "pow": 0, "guard": 0, "hit": 0, "swift": 0, "mind": 0}
	var tl = d.get("tech_levels", {})
	r.tech_levels = tl if tl is Dictionary else {}
	var pt = d.get("personal_trunk_items", [])
	r.personal_trunk_items = pt if pt is Array else []
	r.next_item_uid = maxi(1, int(d.get("next_item_uid", 1)))
	r.story_chapter = int(d.get("story_chapter", 0))
	r.story_progress = int(d.get("story_progress", 0))
	var sf = d.get("story_flags", {})
	r.story_flags = sf if sf is Dictionary else {}
	var sw = d.get("story_work_vars", {})
	r.story_work_vars = sw if sw is Dictionary else {}
	r.tower_best_floor = int(d.get("tower_best_floor", 1))
	r.inventory = d.get("inventory", [])
	# Migrate legacy non-stackable items lacking UIDs
	for entry in r.inventory:
		if entry is Dictionary:
			var t := str(entry.get("type", ""))
			if t in ["weapon", "armor", "unit"] and str(entry.get("uid", "")).is_empty():
				entry["uid"] = "uid_%06d" % r.next_item_uid
				r.next_item_uid += 1
				if t == "weapon" and not entry.has("attrs"):
					entry["grind"] = int(entry.get("grind", 0))
					entry["element"] = str(entry.get("element", "None"))
					entry["element_lv"] = int(entry.get("element_lv", 0))
					entry["attrs"] = {"native": 0, "beast": 0, "machine": 0, "dark": 0, "hit": 0}
				elif t == "armor" and not entry.has("slots"):
					entry["grind"] = int(entry.get("grind", 0))
					entry["slots"] = 1
	r.action_palette = d.get("action_palette", ["attack", "dodge", "heavy", "tech_foie", "tech_resta", "itm_monomate"])
	r.cleared_quests = d.get("cleared_quests", [])
	r.play_time_seconds = float(d.get("play_time_seconds", 0.0))
	return r
