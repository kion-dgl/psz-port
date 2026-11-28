class_name PSZEnemyGenerator
extends RefCounted
## 1:1 Retail Phantasy Star Zero (NTR-C24E-USA) Enemy Wave & Slot Generator.
##
## Exact pure-GDScript port of:
##   - FUN_0209cc0c (stage entry orchestration: mapgen -> FUN_02050ed0 -> FUN_02050f8c)
##   - FUN_0206d60c (event-group / wave / enemy construction + Fisher-Yates 0..7 slot shuffle + quota)
##   - FUN_0206da04 (wave count selection in [min_w, max_w])
##   - FUN_0206da1c (weighted pack selection filtered by half mode)
##   - FUN_02037584 (enemy species kind classification 0..3)
##
## Driven by data/stages/enemy_groups.json (extracted 1:1 from enemy/group_*.rel)
## and PSZRetailPRNG (64-bit NITRO-SDK LCG) so every room's waves, enemy species IDs,
## deploy slot indices (0..7), and global enemy_keys (0..total-1) match retail DS ARM9
## bit-for-bit!

const GROUPS_JSON_PATH := "res://data/stages/enemy_groups.json"

static var _cache: Dictionary = {}


static func _load_groups_db() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var parsed: Variant = PSZAssetLoader.load_json(GROUPS_JSON_PATH)
	if parsed is Dictionary:
		_cache = parsed as Dictionary
	return _cache


static func get_species_slug(species_id: int) -> String:
	var db := _load_groups_db()
	var sids: Array = db.get("species_ids", [])
	if species_id >= 0 and species_id < sids.size():
		return str(sids[species_id])
	return ""


## Exact port of FUN_02037584 @ 0x02037584 (classifies enemy species ID into tier 0..3).
static func classify_species_kind(kind: int) -> int:
	if kind == 0x3d or kind == 0x3e or kind == 0x3f or kind == 0x41 or kind == 0x42 or kind == 0x44:
		return 3
	if kind == 0x10 or (kind >= 0x34 and kind <= 0x38):
		return 2
	if kind == 6 or kind == 0x0e or kind == 0x14 or kind == 0x1b or kind == 0x20 or kind == 0x22 or (kind >= 0x32 and kind <= 0x33):
		return 1
	return 0


## Exact port of FUN_0206d60c + the 1 PRNG draw from FUN_02050ed0.
## `records`: Array of retail room record dicts from PSZFieldGenerator.generate_retail_half_raw().
## `prng`: PSZRetailPRNG right after FUN_02082a98 finishes!
## `table_key`: "s" (story/single), "d" (free/dive), "f1".."f4" (multiplayer 1..4 players).
## `half_mode`: 0 for Half A (mode=0), 1 for Half B (mode=1).
## `advance_50ed0`: true when starting directly from end of FUN_02082a98 (matches FUN_0209cc0c).
static func generate_retail_enemies(
	records: Array,
	prng: PSZRetailPRNG,
	table_key: String = "s",
	half_mode: int = 0,
	advance_50ed0: bool = true,
	rare_quota: int = 0,
) -> Dictionary:
	var db := _load_groups_db()
	var tables: Dictionary = db.get("tables", {})
	var tbl: Dictionary = tables.get(table_key, tables.get("s", {}))
	var packs: Array = tbl.get("packs", [])
	var rooms_tbl: Dictionary = tbl.get("rooms", {})

	# FUN_0209cc0c calls FUN_02050ed0 between mapgen and FUN_02050f8c, consuming 1 PRNG step!
	if advance_50ed0:
		prng.next_u32(1)

	var entry_prng_hex := prng.get_state_hex()
	var room_descriptors: Array = []   # Matches 0x0210e25c (1 per room)
	var spawns: Array = []             # Matches 0x0210f2fc (1 per wave)
	var members: Array = []            # Matches 0x0210e2fc (1 per enemy instance, global key = index!)

	for ridx in range(records.size()):
		var rec: Dictionary = records[ridx]
		var rname := str(rec.get("room_id", ""))
		var rtbl: Dictionary = rooms_tbl.get(rname, {})
		var r_first := spawns.size()
		var r_flags := 0
		var total_waves := 0

		if not rtbl.is_empty():
			var min_w := int(rtbl.get("min_w", 1))
			var max_w := int(rtbl.get("max_w", 1))
			# FUN_0206da04: min_w + PRNG(max_w - min_w + 1)
			total_waves = min_w + prng.next_u32(maxi(1, max_w - min_w + 1))

		var entries: Array = rtbl.get("entries", [])
		var room_mode := 1 if ((int(rec.get("flags51", 0)) & 2) != 0 or half_mode != 0) else 0
		for wi in range(total_waves):
			# FUN_0206da1c: filter entries by per-room mode (flags51 & 2 from FUN_02032e78) & weighted draw
			var cands: Array = []
			var total_weight := 0
			for e in entries:
				var emode := int(e[2])
				if emode == 0 or (emode == 1 and room_mode == 0) or (emode == 2 and room_mode != 0):
					cands.append(e)
					total_weight += int(e[1])
			if total_weight <= 0 and not entries.is_empty():
				cands.clear()
				for e in entries:
					cands.append(e)
					total_weight += int(e[1])
			var chosen_pack_id := 0
			if total_weight > 0 and not cands.is_empty():
				var draw := prng.next_u32(total_weight)
				var cum := 0
				for e in cands:
					cum += int(e[1])
					if draw < cum:
						chosen_pack_id = int(e[0])
						break

			var pack: Dictionary = packs[chosen_pack_id] if chosen_pack_id >= 0 and chosen_pack_id < packs.size() else {"ids": []}
			var ids: Array = pack.get("ids", [])
			var sp_idx := spawns.size()
			var mem_first := members.size()
			var max_kind := 0
			for mi in range(ids.size()):
				var sp_id := int(ids[mi])
				var k := classify_species_kind(sp_id)
				if k > max_kind:
					max_kind = k
				if k == 3:
					r_flags |= 4
				members.append({
					"enemy_key": members.size(),
					"species_id": sp_id,
					"species_slug": get_species_slug(sp_id),
					"slot": mi,
					"flags": 0,
					"wave_idx": sp_idx,
					"room_idx": ridx,
				})
			spawns.append({
				"wave_idx": sp_idx,
				"room_idx": ridx,
				"room_id": rname,
				"first": mem_first,
				"count": ids.size(),
				"pack_id": chosen_pack_id,
				"max_kind": max_kind,
				"flags": 0,
			})

		room_descriptors.append({
			"room_idx": ridx,
			"room_id": rname,
			"first_wave": r_first if total_waves > 0 else 0,
			"wave_count": total_waves,
			"flags": r_flags,
		})

	# Pass 2 (FUN_0206d60c lines 111..127): Fisher-Yates shuffle 0..7 spawn slots for every wave!
	for rdesc in room_descriptors:
		if (int(rdesc["flags"]) & 4) != 0:
			continue
		var fw := int(rdesc["first_wave"])
		var wc := int(rdesc["wave_count"])
		for w_off in range(wc):
			var sp: Dictionary = spawns[fw + w_off]
			var shuf: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7]
			for i in range(8):
				var n := prng.next_u32(8)
				var tmp := shuf[i]
				shuf[i] = shuf[n]
				shuf[n] = tmp
			var mfirst := int(sp["first"])
			var mcnt := int(sp["count"])
			for i in range(mcnt):
				members[mfirst + i]["slot"] = shuf[i]

	# Pass 3 (FUN_0206d60c lines 128..155): Shuffle room order & flag `rare_quota` members with flags|=2
	var gcnt := room_descriptors.size()
	var order: Array[int] = []
	for i in range(gcnt):
		order.append(i)
	for i in range(gcnt):
		var n := prng.next_u32(maxi(1, gcnt))
		var tmp := order[i]
		order[i] = order[n]
		order[n] = tmp
	var selected := 0
	for i in range(gcnt):
		if selected >= rare_quota:
			break
		var rdesc: Dictionary = room_descriptors[order[i]]
		var wc := int(rdesc["wave_count"])
		if wc > 0 and (int(rdesc["flags"]) & 4) == 0:
			var fw := int(rdesc["first_wave"])
			var first_m := int(spawns[fw]["first"])
			var total_m := 0
			for w_off in range(wc):
				total_m += int(spawns[fw + w_off]["count"])
			if total_m > 0:
				var pick := prng.next_u32(total_m)
				members[first_m + pick]["flags"] = int(members[first_m + pick]["flags"]) | 2
				var sp_ref: Dictionary = spawns[int(members[first_m + pick]["wave_idx"])]
				sp_ref["flags"] = int(sp_ref["flags"]) | 2
				rdesc["flags"] = int(rdesc["flags"]) | 2
				selected += 1

	# Build per-room wave lists for easy consumption by PSZAreaStage!
	var per_room_waves: Dictionary = {}  # room_idx -> Array of wave dicts
	for rdesc in room_descriptors:
		var ridx := int(rdesc["room_idx"])
		var wlist: Array = []
		var fw := int(rdesc["first_wave"])
		var wc := int(rdesc["wave_count"])
		for w_off in range(wc):
			var sp: Dictionary = spawns[fw + w_off]
			var mfirst := int(sp["first"])
			var mcnt := int(sp["count"])
			var ids_arr: Array[int] = []
			var slugs_arr: Array[String] = []
			var slots_arr: Array[int] = []
			var keys_arr: Array[int] = []
			var flags_arr: Array[int] = []
			for mi in range(mcnt):
				var mem: Dictionary = members[mfirst + mi]
				ids_arr.append(int(mem["species_id"]))
				slugs_arr.append(str(mem["species_slug"]))
				slots_arr.append(int(mem["slot"]))
				keys_arr.append(int(mem["enemy_key"]))
				flags_arr.append(int(mem.get("flags", 0)))
			wlist.append({
				"wave_global_idx": int(sp["wave_idx"]),
				"species_ids": ids_arr,
				"species_slugs": slugs_arr,
				"slots": slots_arr,
				"enemy_keys": keys_arr,
				"flags": flags_arr,
			})
		per_room_waves[ridx] = wlist

	return {
		"entry_prng_hex": entry_prng_hex,
		"end_prng_hex": prng.get_state_hex(),
		"room_descriptors": room_descriptors,
		"spawns": spawns,
		"members": members,
		"per_room_waves": per_room_waves,
	}
