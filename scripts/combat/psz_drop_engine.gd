class_name PSZDropEngine
extends Node
## 1:1 Phantasy Star Zero Drop Engine: ARM9 64-bit LCG (FUN_020c1450 / FUN_0209ad1c),
## retail 24-table enemy & box resolution (FUN_0209aba8 / FUN_0209ad88 / FUN_0209adfc),
## and per-instance equipment rolling (FUN_0209c034 / FUN_0209c28c).

# ARM9 DAT_0211c844 64-bit LCG parameters: n = 0x5d588b656c078965 * state + 0x269ec3 (mod 2^64)
const LCG_MUL_HI: int = 0x5d588b65
const LCG_MUL_LO: int = 0x6c078965
const LCG_INC: int = 0x269ec3

const DROP_MODELS := {
	"meseta": "res://assets/objects/o00a/o0c_meseta.glb",
	"consumable": "res://assets/objects/o00a/o0c_dropit.glb",
	"disk": "res://assets/objects/o00a/o0c_droppr.glb",
	"weapon": "res://assets/objects/o00a/o0c_dropwe.glb",
	"armor": "res://assets/objects/o00a/o0c_droppr.glb",
	"unit": "res://assets/objects/o00a/o0c_droppr.glb",
	"rare": "res://assets/objects/o00a/o0c_dropra.glb",
}

const ENEMY_PART_DROPS := {
	"helion": "part_helion_mane",
	"blaze_helion": "part_burning_mane",
	"rohjade": "part_rohjade_scales",
	"rohcrysta": "part_rohcrysta_scales",
	"arkzein": "part_black_barrel",
	"arkzein_r": "part_white_barrel",
	"finjer_r": "part_black_drill",
	"finjer_b": "part_white_drill",
	"octo_diablo": "part_slimy_tentacle",
	"boss_octo": "part_slimy_tentacle",
	"boss_octopus": "part_slimy_tentacle",
	"reyburn": "part_dragon_horn",
	"boss_dragon": "part_dragon_horn",
	"garapython": "part_garapython_fang",
	"garahadan": "part_garahadan_fang",
	"phobos": "part_phobos_shard",
	"zaphobos": "part_black_shard",
	"chaos_mobius": "part_broken_horn",
	"boss_robot": "part_broken_horn",
}

static var _lcg_hi: int = 0
static var _lcg_lo: int = 0x12345678


static func seed_lcg(seed_val: int) -> void:
	# FUN_020c1450: initializes DAT_0211c844[0] = seed (unsigned 64-bit split into 32-bit limbs)
	_lcg_lo = seed_val & 0xFFFFFFFF
	_lcg_hi = (seed_val >> 32) & 0xFFFFFFFF


static func lcg_next(limit: int) -> int:
	# Exact 64-bit unsigned LCG without signed 64-bit overflow:
	# next = ((_lcg_hi:lo) * (MUL_HI:MUL_LO) + LCG_INC) mod 2^64; returns (u32(next >> 32) * limit) >> 32
	var a_lo: int = _lcg_lo & 0xFFFFFFFF
	var a_hi: int = _lcg_hi & 0xFFFFFFFF
	var p_ll: int = a_lo * LCG_MUL_LO + LCG_INC
	var new_lo: int = p_ll & 0xFFFFFFFF
	var carry: int = (p_ll >> 32) & 0xFFFFFFFF
	var p_mid: int = a_lo * LCG_MUL_HI + a_hi * LCG_MUL_LO + carry
	var new_hi: int = p_mid & 0xFFFFFFFF
	_lcg_lo = new_lo
	_lcg_hi = new_hi
	if limit <= 0:
		return new_hi
	return ((new_hi * (limit & 0xFFFFFFFF)) >> 32) & 0xFFFFFFFF


static func _get_table_key(zone_code: String, difficulty: String = "") -> String:
	var d := (difficulty if not difficulty.is_empty() else GameState.selected_difficulty).to_upper()
	var prefix := "normal"
	if d == "HARD":
		prefix = "hard"
	elif d.begins_with("SUPER"):
		prefix = "v_hard"
	var zone_num := clampi(int(zone_code), 1, 8)
	return "%s%d" % [prefix, zone_num]


static func _difficulty_multiplier(difficulty: String = "") -> int:
	var d := (difficulty if not difficulty.is_empty() else GameState.selected_difficulty).to_upper()
	if d == "HARD":
		return 150
	if d.begins_with("SUPER"):
		return 225
	return 100


static func roll_equipment_instance(item_id: String, item_type: String, db: PSZDataDB, difficulty: String = "") -> Dictionary:
	var d := (difficulty if not difficulty.is_empty() else GameState.selected_difficulty).to_upper()
	var diff_tier := 0 if d == "NORMAL" else (1 if d == "HARD" else 2)
	if item_type == "weapon":
		var w := db.get_weapon(item_id)
		var elem := str(w.get("fixed_element_name", "None"))
		var max_lv := clampi(int(w.get("max_element_lv", 3)), 0, 5)
		var rolled_lv := 0
		if elem == "Random":
			var el_names: Array = db.element_names
			if lcg_next(100) < (35 + diff_tier * 15) and not el_names.is_empty():
				var cand := str(el_names[lcg_next(mini(18, el_names.size()))])
				if cand != "0":
					elem = cand
					rolled_lv = 1 + lcg_next(maxi(1, max_lv))
				else:
					elem = "None"
			else:
				elem = "None"
		elif not elem.is_empty() and elem != "None" and elem != "0":
			rolled_lv = maxi(1, max_lv)
		else:
			elem = "None"

		# Attribute percentages on [Native, Beast, Machine, Dark, Hit]
		var attrs := {"native": 0, "beast": 0, "machine": 0, "dark": 0, "hit": 0}
		var attr_chance := 25 + diff_tier * 15
		var attr_max := 25 + diff_tier * 15
		for ak in ["native", "beast", "machine", "dark", "hit"]:
			if lcg_next(100) < attr_chance:
				var pct := (1 + lcg_next(maxi(1, attr_max / 5))) * 5
				attrs[ak] = clampi(pct, 5, 65)

		return {
			"id": item_id,
			"type": "weapon",
			"qty": 1,
			"grind": 0,
			"element": elem,
			"element_lv": rolled_lv,
			"pa": str(w.get("pa", "")),
			"pa_variant": int(w.get("pa_variant", 0)),
			"attrs": attrs,
		}
	elif item_type == "armor":
		var a := db.get_armor(item_id)
		var cap_slots := clampi(int(a.get("slots", 4)), 0, 4)
		var slots := lcg_next(cap_slots + 1)
		return {
			"id": item_id,
			"type": "armor",
			"qty": 1,
			"grind": 0,
			"slots": slots,
		}
	return {"id": item_id, "type": item_type, "qty": 1}


static func _make_drop_from_entry(entry: Dictionary, db: PSZDataDB, difficulty: String = "") -> Dictionary:
	var iid := str(entry.get("item_id", ""))
	if iid.is_empty():
		var desc: Array = entry.get("desc", [])
		if desc.size() >= 4:
			var resolved := db.get_item_by_desc(int(desc[0]), int(desc[1]), int(desc[2]), int(desc[3]))
			iid = str(resolved.get("id", ""))
	if iid.is_empty():
		return {}

	var kind := "consumable"
	var itype := "consumable"
	var label := str(entry.get("name", iid))
	var inst := {}
	var desc_arr: Array = entry.get("desc", []) as Array if entry.get("desc") is Array else []
	var is_disk_drop := iid.begins_with("disk_") or str(entry.get("type", "")) == "disk" or (desc_arr.size() >= 3 and int(desc_arr[0]) == 3 and int(desc_arr[1]) == 1)
	if is_disk_drop:
		var tech_idx := int(iid.substr(5)) if iid.begins_with("disk_") else int(desc_arr[2])
		var tid := ""
		var tname := label
		for t_raw in db.techniques_list:
			var t: Dictionary = t_raw
			if int(t.get("tech_id", -1)) == tech_idx:
				tid = str(t.get("id", ""))
				tname = str(t.get("name", tname))
				break
		if tid.is_empty():
			var fallback_info := PSZCharacterRecord.resolve_tech_disk_info("disk_%02d" % tech_idx, db)
			tid = str(fallback_info["tech_id"])
			tname = str(fallback_info["name"])
		var d_up := (difficulty if not difficulty.is_empty() else GameState.selected_difficulty).to_upper()
		var min_lv := 1
		var max_lv := 7
		if d_up.begins_with("SUPER") or d_up == "V_HARD" or d_up == "VERY HARD":
			min_lv = 9
			max_lv = 15
		elif d_up == "HARD":
			min_lv = 5
			max_lv = 11
		var rolled_lv := min_lv + lcg_next(max_lv - min_lv + 1)
		iid = "disk_%02d" % tech_idx
		itype = "disk"
		kind = "disk"
		label = "%s Lv.%d Disk" % [tname, rolled_lv]
		inst = {
			"id": iid,
			"type": "disk",
			"tech_id": tid,
			"level": rolled_lv,
			"qty": 1,
		}
		return {
			"kind": kind,
			"item_type": itype,
			"item_id": iid,
			"tech_id": tid,
			"level": rolled_lv,
			"label": label,
			"amount": 1,
			"instance": inst,
		}
	elif db.weapons_by_id.has(db.resolve_item_id(iid)):
		itype = "weapon"
		var w := db.get_weapon(iid)
		kind = "rare" if int(w.get("rarity", 1)) >= 4 else "weapon"
		label = "%s (%d*)" % [str(w.get("name", label)), int(w.get("rarity", 1))]
		inst = roll_equipment_instance(str(w.get("id", iid)), "weapon", db, difficulty)
	elif db.armors_by_id.has(db.resolve_item_id(iid)):
		var a := db.get_armor(iid)
		if bool(a.get("placeholder", false)):
			return {}
		itype = "armor"
		kind = "armor"
		label = str(a.get("name", label))
		inst = roll_equipment_instance(str(a.get("id", iid)), "armor", db, difficulty)
	elif db.units_by_id.has(db.resolve_item_id(iid)):
		var u := db.get_unit(iid)
		itype = "unit"
		kind = "rare" if int(u.get("rarity", 1)) >= 5 else "unit"
		label = str(u.get("name", label))
	else:
		var c := db.get_consumable(iid)
		itype = "consumable"
		kind = "rare" if (iid == "itm_photon_drop" or iid.begins_with("part_") or iid.ends_with("_soul")) else "consumable"
		if not c.is_empty():
			label = str(c.get("name", label))

	return {
		"kind": kind,
		"item_type": itype,
		"item_id": iid,
		"label": label,
		"amount": 1,
		"instance": inst,
	}


static func _make_meseta_drop(low: int, high: int) -> Dictionary:
	var lo := maxi(1, low)
	var hi := maxi(lo, high)
	var meseta := lo + lcg_next(hi - lo + 1)
	return {
		"kind": "meseta",
		"item_type": "meseta",
		"item_id": "meseta",
		"label": "%d Meseta" % meseta,
		"amount": meseta,
	}


static func roll_enemy_drop(enemy_info: Dictionary, db: PSZDataDB) -> Dictionary:
	db.ensure_loaded()
	var is_boss := bool(enemy_info.get("is_boss", false))
	var is_rare := bool(enemy_info.get("is_rare", false))
	var eid := str(enemy_info.get("id", "")).to_lower()
	var zone_code := str(enemy_info.get("zone", "01"))
	var tkey := _get_table_key(zone_code)
	var tbl: Dictionary = db.drop_tables.get(tkey, {})

	# Authentic retail Enemy Part rare drop check
	if ENEMY_PART_DROPS.has(eid) and lcg_next(100) < (28 if is_boss else 8):
		var pid := str(ENEMY_PART_DROPS[eid])
		var pinfo := db.get_consumable(pid)
		return {
			"kind": "rare",
			"item_type": "consumable",
			"item_id": pid,
			"label": str(pinfo.get("name", pid)),
			"amount": 1,
		}

	# FUN_0209aba8 retail lookup via enemy_id -> enemy_records
	var rec_id := str(int(enemy_info.get("enemy_id", 0)))
	var erecs: Dictionary = tbl.get("enemy_records", {})
	var rec_arr: Array = erecs.get(rec_id, [])
	if not rec_arr.is_empty():
		var rec: Dictionary = rec_arr[0]
		if int(rec.get("enabled", 0)) != 0:
			var mul := _difficulty_multiplier()
			if is_rare:
				var srate := int(rec.get("special_rate", 0))
				if srate > 0 and lcg_next(5000000) < srate * mul:
					var sd := _make_drop_from_entry(rec.get("special_item", {}), db)
					if not sd.is_empty():
						return sd

			var ditems: Array = rec.get("direct_items", [])
			var drates: Array = rec.get("direct_rates", [])
			for i in range(mini(3, ditems.size())):
				var dr := int(drates[i]) if i < drates.size() else 0
				if dr > 0 and lcg_next(5000000) < dr * mul:
					var dd := _make_drop_from_entry(ditems[i], db)
					if not dd.is_empty():
						return dd

			var t1_rate := int(rec.get("table1_rate", 0))
			if t1_rate > 0 and lcg_next(50000) < t1_rate:
				var t1_rows: Array = tbl.get("table1_rows", [])
				var r_idx := int(rec.get("table1_row", 0))
				if r_idx >= 0 and r_idx < t1_rows.size():
					var row: Dictionary = t1_rows[r_idx]
					var items: Array = row.get("items", [])
					var rates: Array = row.get("rates", [])
					for j in range(mini(5, items.size())):
						var rr := int(rates[j]) if j < rates.size() else 0
						if rr > 0 and lcg_next(50000) < rr:
							var td := _make_drop_from_entry(items[j], db)
							if not td.is_empty():
								return td

			var t2_rate := int(rec.get("table2_rate", 0))
			if t2_rate > 0 and lcg_next(50000) < t2_rate:
				var t2: Dictionary = tbl.get("table2", {})
				var t2_thresh: Array = t2.get("thresholds", [])
				var t2_items: Array = t2.get("items", [])
				var t2_offs: Array = t2.get("offsets", [])
				var z_idx := clampi(int(zone_code) - 1, 0, maxi(0, t2_offs.size() - 1))
				if not t2_offs.is_empty() and not t2_thresh.is_empty():
					var start_off := int(t2_offs[z_idx])
					var roll := lcg_next(50000)
					var limit := 9 if t2_rate > 50000 else 255
					for k in range(limit):
						var ti := start_off + k
						if ti >= t2_thresh.size() or ti >= t2_items.size():
							break
						if roll < int(t2_thresh[ti]):
							var d2 := _make_drop_from_entry(t2_items[ti], db)
							if not d2.is_empty():
								return d2
							break

			return _make_meseta_drop(int(rec.get("fallback_a", 10)), int(rec.get("fallback_b", 40)))

	# Fallback when mock enemy_info lacks ROM enemy_id
	var base_m := int(enemy_info.get("meseta", 25)) * maxi(1, int(_difficulty_multiplier() / 100))
	return _make_meseta_drop(base_m + 5, base_m + 35)


static func _roll_obj_packed(oz: Dictionary, packed: int, db: PSZDataDB) -> Dictionary:
	var weights: Array = oz.get("weights", [])
	var items: Array = oz.get("items", [])
	if weights.is_empty() or items.is_empty():
		return {}
	var base_idx := packed & 0x7ff
	var count := (packed >> 11) & 0xf
	var is_rare_flag := (packed >> 15) != 0
	var factor := (_difficulty_multiplier() * 100) if is_rare_flag else 100
	for k in range(count):
		var idx := base_idx + k
		if idx >= weights.size() or idx >= items.size():
			break
		if lcg_next(5000000) < int(weights[idx]) * factor:
			return _make_drop_from_entry(items[idx], db)
	return {}


static func roll_box_drop(zone_code: String, db: PSZDataDB, box_slot: int = 0) -> Dictionary:
	db.ensure_loaded()
	var tkey := _get_table_key(zone_code)
	var tbl: Dictionary = db.drop_tables.get(tkey, {})
	var oz: Dictionary = tbl.get("obj_zone", {})
	if not oz.is_empty():
		var slots: Array = oz.get("slot_packed", [])
		if box_slot >= 0 and box_slot < slots.size() and int(slots[box_slot]) > 0:
			var d_slot := _roll_obj_packed(oz, int(slots[box_slot]), db)
			if not d_slot.is_empty():
				return d_slot
		var roll := lcg_next(50000)
		var entries: Array = oz.get("entries", [])
		for pair in entries:
			if pair is Array and pair.size() >= 2 and roll < int(pair[0]):
				var d_ent := _roll_obj_packed(oz, int(pair[1]), db)
				if not d_ent.is_empty():
					return d_ent
				break
		var fb := int(oz.get("fallback_packed", 0))
		if fb > 0:
			var d_fb := _roll_obj_packed(oz, fb, db)
			if not d_fb.is_empty():
				return d_fb
		return _make_meseta_drop(int(oz.get("meseta_min", 10)), int(oz.get("meseta_max", 50)))

	return _make_meseta_drop(15, 45)


static func roll_chest_drops(zone_code: String, db: PSZDataDB, is_boss_chest: bool = false, is_rare_room: bool = false) -> Array[Dictionary]:
	db.ensure_loaded()
	var drops: Array[Dictionary] = []
	var zone_num := clampi(int(zone_code), 1, 8)
	var d := GameState.selected_difficulty.to_upper()
	var diff_boost := 0 if d == "NORMAL" else (2 if d == "HARD" else 4)
	var max_rar := clampi(1 + int(zone_num / 2) + diff_boost + (1 if (is_boss_chest or is_rare_room) else 0), 1, 7)

	# 1. Guaranteed Equipment/Rare chest slot from zone drop pool + valid retail items
	var eq_roll := lcg_next(100)
	if is_boss_chest or eq_roll < 55:
		var wpool := []
		for w in db.weapons_list:
			var r := int(w.get("rarity", 1))
			if r <= max_rar and (not is_boss_chest or r >= maxi(1, max_rar - 2)):
				wpool.append(w)
		if not wpool.is_empty():
			var w: Dictionary = wpool[lcg_next(wpool.size())]
			var rar := int(w.get("rarity", 1))
			var wid := str(w.get("id", "wpn_000"))
			drops.append({
				"kind": "rare" if rar >= 4 else "weapon",
				"item_type": "weapon",
				"item_id": wid,
				"label": "%s (%d*)" % [str(w.get("name", "Saber")), rar],
				"amount": 1,
				"instance": roll_equipment_instance(wid, "weapon", db),
			})
	elif eq_roll < 80:
		var apool := []
		for a in db.get_valid_armors():
			if int(a.get("rarity", 1)) <= max_rar:
				apool.append(a)
		if not apool.is_empty():
			var a: Dictionary = apool[lcg_next(apool.size())]
			var aid := str(a.get("id", "arm_000"))
			drops.append({
				"kind": "armor",
				"item_type": "armor",
				"item_id": aid,
				"label": str(a.get("name", "Armor")),
				"amount": 1,
				"instance": roll_equipment_instance(aid, "armor", db),
			})
	else:
		var upool := []
		for u in db.units_list:
			if not bool(u.get("placeholder", false)) and int(u.get("rarity", 1)) <= max_rar:
				upool.append(u)
		if not upool.is_empty():
			var u: Dictionary = upool[lcg_next(upool.size())]
			drops.append({
				"kind": "rare" if int(u.get("rarity", 1)) >= 5 else "unit",
				"item_type": "unit",
				"item_id": str(u.get("id", "uni_000")),
				"label": str(u.get("name", "Unit")),
				"amount": 1,
			})

	# 2. Guaranteed Meseta pile
	var m_base := (45 + zone_num * 25) * maxi(1, diff_boost + 1) * (2 if is_boss_chest else 1)
	drops.append(_make_meseta_drop(m_base + 15, m_base + 75))

	# 3. Bonus object-table loot
	var extra_cnt := 2 if (is_boss_chest or is_rare_room) else (1 if lcg_next(100) < 75 else 0)
	for i in range(extra_cnt):
		var bd := roll_box_drop(zone_code, db, i)
		if str(bd.get("item_type", "")) == "meseta":
			var cpool := ["itm_monomate", "itm_monofluid", "itm_dimate", "itm_monogrinder", "itm_photon_drop"]
			var cid: String = str(cpool[lcg_next(cpool.size() if (max_rar >= 2 or is_boss_chest) else 4)])
			var c := db.get_consumable(cid)
			bd = {
				"kind": "rare" if cid == "itm_photon_drop" else "consumable",
				"item_type": "consumable",
				"item_id": cid,
				"label": str(c.get("name", "Monomate")),
				"amount": 1,
			}
		drops.append(bd)
	return drops


class _DropArcMotion extends Node:
	var target: Node3D
	var start_pos: Vector3
	var end_pos: Vector3
	var peak_h: float = 2.0
	var duration: float = 0.5
	var delay: float = 0.0
	var elapsed: float = 0.0

	func _process(delta: float) -> void:
		if target == null or not is_instance_valid(target):
			queue_free()
			return
		if delay > 0.0:
			delay -= delta
			return
		elapsed += delta
		var t := clampf(elapsed / maxf(0.05, duration), 0.0, 1.0)
		var p := start_pos.lerp(end_pos, t)
		p.y += 4.0 * peak_h * t * (1.0 - t)
		target.position = p
		target.rotation.y += delta * 6.5
		if t >= 1.0:
			target.position = end_pos
			target.set_meta("in_flight", false)
			var lbl := target.get_node_or_null("DropLabel") as Label3D
			if lbl != null:
				lbl.visible = true
			queue_free()


static func spawn_drop_node(
	parent: Node3D,
	pos: Vector3,
	drop_data: Dictionary,
	launch_from: Vector3 = Vector3.INF,
	peak_h: float = 1.6,
	flight_dur: float = 0.48,
	launch_delay: float = 0.0,
) -> Node3D:
	var root := Node3D.new()
	root.name = "PSZDrop"
	var land_pos := Vector3(pos.x, 0.22, pos.z)
	var has_arc := launch_from.is_finite()
	root.position = Vector3(launch_from.x, 0.45, launch_from.z) if has_arc else land_pos
	root.set_meta("drop_data", drop_data)
	root.set_meta("in_flight", has_arc)

	var kind := str(drop_data.get("kind", "consumable"))
	var mdl_path := str(DROP_MODELS.get(kind, DROP_MODELS["consumable"]))
	var minst := PSZAssetLoader.instantiate_model(mdl_path)
	if minst != null:
		_apply_drop_tint(minst, kind)
		root.add_child(minst)

	var lbl := Label3D.new()
	lbl.name = "DropLabel"
	lbl.text = str(drop_data.get("label", "Item"))
	lbl.position = Vector3(0.0, 0.85, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 21
	lbl.modulate = Color(1.0, 0.35, 0.45) if kind == "rare" else (Color(1.0, 0.9, 0.35) if kind == "meseta" else Color(0.55, 0.92, 1.0))
	lbl.visible = not has_arc
	root.add_child(lbl)

	if has_arc:
		var arc := _DropArcMotion.new()
		arc.target = root
		arc.start_pos = root.position
		arc.end_pos = land_pos
		arc.peak_h = peak_h
		arc.duration = flight_dur
		arc.delay = launch_delay
		root.add_child(arc)

	parent.add_child(root)
	return root


static func _apply_drop_tint(node: Node, kind: String) -> void:
	var col := Color(0.14, 0.88, 0.22)
	match kind:
		"weapon": col = Color(1.0, 0.48, 0.04)
		"armor", "unit": col = Color(0.08, 0.58, 1.0)
		"disk": col = Color(0.72, 0.34, 1.0)
		"rare": col = Color(1.0, 0.14, 0.18)
		"meseta": col = Color(1.0, 0.82, 0.06)
	var q: Array[Node] = [node]
	while not q.is_empty():
		var cur: Node = q.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var src := mi.mesh.surface_get_material(s)
					var mat := (src.duplicate() as StandardMaterial3D) if (src is StandardMaterial3D) else StandardMaterial3D.new()
					mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					mat.albedo_color = col
					mat.emission_enabled = false
					mi.set_surface_override_material(s, mat)
		for c in cur.get_children():
			q.append(c)
