class_name PSZFieldGenerator
extends RefCounted
## Exact 1:1 Bit-for-Bit Nintendo DS ARM9 Procedural Field Grid Generator.
## Clean-room field generator ported from retail DS logic:
##   - PSZRetailPRNG (FUN_020c1478 + FUN_02030d20: 64-bit Nitro SDK LCG)
##   - FUN_02081e40 / FUN_02081ea8 / FUN_02081f98 / FUN_02082050 / FUN_0208209c (7x10 grid room-tree builder)
##   - FUN_020821d0 / FUN_02082228 / FUN_020822ac (branch budget & Gate/End room selector)
##   - FUN_02081f4c / FUN_020b24f0..FUN_020b2bf4 (key_gate, double_key_gate, key placement, special rooms, combat gates)
##   - FUN_02082364 / FUN_020826ec / FUN_02082628 / FUN_02082814 (tile variant, rotation, key slots, deploy & per-room seed)
##
## Given the same 16-bit/64-bit seed and 32-byte Settings struct from live DS RAM, this generates
## BIT-FOR-BIT IDENTICAL room grids, tile IDs, rotations, gates, keys, deploy modes, and per-room seeds!

const DIR_N := 1
const DIR_E := 2
const DIR_S := 4
const DIR_W := 8

const DIR_NAMES := {DIR_N: "N", DIR_E: "E", DIR_S: "S", DIR_W: "W"}
const DIR_DELTAS := {
	DIR_N: Vector2i(0, -1),
	DIR_E: Vector2i(1, 0),
	DIR_S: Vector2i(0, 1),
	DIR_W: Vector2i(-1, 0),
}
const DIR_OPPOSITE := {DIR_N: DIR_S, DIR_S: DIR_N, DIR_E: DIR_W, DIR_W: DIR_E}

# Retail direction index order (DAT_020f2ef8 & DAT_020f2ee8): 0=N, 1=E, 2=S, 3=W
const RETAIL_DIR_NAMES: Array[String] = ["N", "E", "S", "W"]
const RETAIL_DX: Array[int] = [0, 1, 0, -1]
const RETAIL_DY: Array[int] = [-1, 0, 1, 0]
const RETAIL_OPP: Array[int] = [2, 3, 0, 1]
const RETAIL_DIR_BIT: Array[int] = [DIR_N, DIR_E, DIR_S, DIR_W]

# Exact arm9 data_020f5978 tile-variant candidate table (kind 0..6 = i, l, t, x, n, s, g)
const RETAIL_KIND_CHARS := "iltxnsg"
const RETAIL_VAR_CHARS := "abcdr"
const RETAIL_CANDIDATES := [
	[[1, 1], [1, 2], [2, 1], [2, 3]],  # 0: i -> ib1, ib2, ic1, ic3
	[[1, 1], [1, 3], [2, 1], [2, 2]],  # 1: l -> lb1, lb3, lc1, lc2
	[[1, 3], [2, 3], [3, 1], [3, 2]],  # 2: t -> tb3, tc3, td1, td2
	[[1, 2]],                          # 3: x -> xb2
	[[0, 1], [1, 2], [2, 2]],          # 4: n -> na1, nb2, nc2
	[[0, 1]],                          # 5: s -> sa1
	[[0, 1]],                          # 6: g -> ga1
]

# Exact arm9 DAT_020f2e70 deploy probability table (3 depth bands x 4 outcomes)
const RETAIL_DEPLOY_TABLE := [
	[50, 20, 20, 10],  # depth <= 3
	[40, 20, 20, 20],  # depth <= 6
	[25, 25, 25, 25],  # depth >= 7
]

# Exact arm9 UNK_020f5798 special room area bitmasks (8 special room kinds)
const RETAIL_SPECIAL_MASKS: Array[int] = [0x0E, 0x20, 0x10, 0x08, 0xC0, 0x00, 0xFE, 0xFE]

const DEPLOY_MODES: Array[String] = ["d", "f2", "f3", "f4", "s"]

const NATIVE_MASKS := {
	"s": DIR_S,
	"g": DIR_S,
	"n": DIR_S,
	"i": DIR_N | DIR_S,
	"l": DIR_N | DIR_E,
	"t": DIR_W | DIR_E | DIR_S,
	"x": DIR_N | DIR_E | DIR_S | DIR_W,
}

# Verified live DS ARM9 Settings presets (captured directly from 0x02108c60 in DeSmuME!)
const DEFAULT_FREE_FIELD_SETTINGS := {
	"rooms_min": 10, "rooms_max": 13,
	"branch_min": 1, "branch_max": 3,
	"deadend_keygate_pct": 50,
	"keygate_density_pct": 25,
	"deadend_double_key_pct": 50,
	"branch_double_key_pct": 10,
	"combat_gate_pct": 75,
	"start_mode": 3,
	"end_shuffle": 0,
	"deadend_sub_chance": 500,
	"special_tiers": [0, 1, 3, 4, 2, 4, 1, 1],
	"special_weights": [50, 100, 200, 400, 800],
}

const DEFAULT_STORY_QUEST_SETTINGS := {
	"rooms_min": 8, "rooms_max": 10,
	"branch_min": 2, "branch_max": 2,
	"deadend_keygate_pct": 50,
	"keygate_density_pct": 25,
	"deadend_double_key_pct": 50,
	"branch_double_key_pct": 30,
	"combat_gate_pct": 85,
	"start_mode": 0,
	"end_shuffle": 1,
	"deadend_sub_chance": 500,
	"special_tiers": [-1, -1, -1, -1, -1, -1, -1, -1],
	"special_weights": [50, 100, 200, 400, 800],
}


static func rotate_mask_ccw(mask: int, rot_steps: int) -> int:
	# Matches Godot rotation.y = +rot_steps * PI/2: S -> E -> N -> W -> S
	var m := mask
	for _i in range(posmod(rot_steps, 4)):
		var nm := 0
		if m & DIR_S: nm |= DIR_E
		if m & DIR_E: nm |= DIR_N
		if m & DIR_N: nm |= DIR_W
		if m & DIR_W: nm |= DIR_S
		m = nm
	return m


static func find_shape_and_rotation(exit_mask: int, force_kind: String = "") -> Dictionary:
	if not force_kind.is_empty():
		var nm := int(NATIVE_MASKS.get(force_kind, DIR_S))
		for r in range(4):
			if rotate_mask_ccw(nm, r) == exit_mask:
				return {"kind": force_kind, "rot": r}
		for r in range(4):
			if (rotate_mask_ccw(nm, r) & exit_mask) != 0:
				return {"kind": force_kind, "rot": r}
		return {"kind": force_kind, "rot": 0}
	for kind in ["n", "i", "l", "t", "x"]:
		var nm := int(NATIVE_MASKS[kind])
		for r in range(4):
			if rotate_mask_ccw(nm, r) == exit_mask:
				return {"kind": kind, "rot": r}
	return {"kind": "x", "rot": 0}


static func _room_by_id(area_info: Dictionary) -> Dictionary:
	var out := {}
	for r in area_info.get("all_rooms", []):
		if r is Dictionary:
			out[str(r.get("id", ""))] = r
	return out


# ==============================================================================
# EXACT 1:1 RETAIL ARM9 MAP GENERATOR CORE (FUN_02082a98)
# ==============================================================================

static func _make_cell(is_sentinel: bool = false) -> Dictionary:
	# Exact 28-byte cell struct (FUN_020832c4)
	return {
		"flags": 1 if is_sentinel else 0,
		"id": -1,
		"deg": 0,
		"depth": -1,
		"ngates": 0,
		"nkeys": 0,
		"bal_gate": 0,
		"bal_key": 0,
		"pdir": -1,
		"gx": -1,
		"gy": -1,
		"bfs_depth": -1,
		"bfs_from": -1,
		"links": [-1, -1, -1, -1],
		"gate_flags": [0, 0, 0, 0],
		"sub_link": -1,
		"special_kind": -1,
	}


static func _retail_shuffle(arr: Array, prng: PSZRetailPRNG) -> void:
	# Exact FUN_02083590: if count > 1: for i in 0..count-1: j = rand(count); swap(arr[i], arr[j])
	var cnt := arr.size()
	if cnt > 1:
		for i in range(cnt):
			var j := prng.next_u32(cnt)
			var tmp = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp


static func _retail_branch_roll(budget: Dictionary, limit: int, prng: PSZRetailPRNG) -> int:
	# Exact FUN_020833ac
	var count := int(budget["avail"])
	var total := int(budget["rem"]) + count
	var selected := false
	if total != 0:
		var value := prng.next_u32(total)
		count = int(budget["avail"])
		selected = (count > value)
	if selected:
		if count * 2 >= limit:
			if count > 2:
				count = 2
		elif count >= 2:
			if prng.next_u32(100) < 30:
				count = 2
			else:
				count = 1
		else:
			count = 1
	else:
		count = 0
	return count


static func _retail_consume_budget(budget: Dictionary, amount: int) -> void:
	# Exact FUN_0208340c
	if amount != 0:
		if int(budget["avail"]) >= amount:
			budget["avail"] = int(budget["avail"]) - amount
			budget["used"] = int(budget["used"]) + amount
	elif int(budget["rem"]) != 0:
		budget["rem"] = int(budget["rem"]) - 1


static func _retail_grid_get(grid: Array, sentinel: Dictionary, x: int, y: int) -> Dictionary:
	# Exact FUN_02083350 (7x10 grid)
	if x >= 0 and x < 7 and y >= 0 and y < 10:
		return grid[y * 7 + x]
	return sentinel


static func _retail_try_add_neighbor(st: Dictionary, from_c: Dictionary, direction: int) -> bool:
	# Exact FUN_0208209c
	if int(from_c["gx"]) < 0 or int(from_c["gy"]) < 0:
		return false
	if direction < 0 or direction >= 4:
		return false
	var x := int(from_c["gx"]) + RETAIL_DX[direction]
	var y := int(from_c["gy"]) + RETAIL_DY[direction]
	var cell: Dictionary = _retail_grid_get(st["grid"], st["sentinel"], x, y)
	if (int(cell["flags"]) & 1) != 0 or (int(cell["flags"]) & 2) != 0:
		return false
	var opp := RETAIL_OPP[direction]
	cell["flags"] = int(cell["flags"]) | 2
	cell["deg"] = 1
	cell["pdir"] = opp
	cell["depth"] = int(from_c["depth"]) + 1
	cell["id"] = int(st["room_cnt"])
	cell["links"][opp] = int(from_c["id"])
	st["room_cnt"] = int(st["room_cnt"]) + 1
	from_c["deg"] = int(from_c["deg"]) + 1
	from_c["links"][direction] = int(cell["id"])
	cell["gx"] = x
	cell["gy"] = y
	if (st["open_list"] as Array).size() < 20:
		(st["open_list"] as Array).append(cell)
	if (st["all_list"] as Array).size() < 20:
		(st["all_list"] as Array).append(cell)
	if int(st["min_x"]) > x: st["min_x"] = x
	if int(st["max_x"]) < x: st["max_x"] = x
	if int(st["min_y"]) > y: st["min_y"] = y
	if int(st["max_y"]) < y: st["max_y"] = y
	return true


static func _retail_expand_node(st: Dictionary, entry: Dictionary, limit: int, prng: PSZRetailPRNG) -> int:
	# Exact FUN_02082050 + FUN_02083430 + FUN_0208346c
	var slots: Array[int] = [0, 1, 2, 3]
	for i in range(4):
		var j := prng.next_u32(4)
		var v := slots[j]
		slots[j] = slots[i]
		slots[i] = v
	var count := 0
	while not slots.is_empty():
		if int(st["room_cnt"]) >= int(st["target_rooms"]):
			break
		var d: int = slots.pop_back()
		if _retail_try_add_neighbor(st, entry, d):
			count += 1
			if count >= limit:
				break
	return count


static func _retail_grow_open(st: Dictionary, prng: PSZRetailPRNG) -> void:
	# Exact FUN_020821d0
	var open_list: Array = st["open_list"]
	while not open_list.is_empty():
		_retail_shuffle(open_list, prng)
		var p: Dictionary = open_list.pop_back()
		if int(st["room_cnt"]) >= int(st["target_rooms"]):
			break
		var n := _retail_expand_node(st, p, _retail_branch_roll(st["budget"], int(st["target_rooms"]) - int(st["room_cnt"]), prng) + 1, prng)
		if n > 0:
			_retail_consume_budget(st["budget"], n - 1)


static func _retail_grow_fallback(st: Dictionary, prng: PSZRetailPRNG) -> void:
	# Exact FUN_02082228
	var all_list: Array = st["all_list"]
	_retail_shuffle(all_list, prng)
	for i in range(all_list.size()):
		var p: Dictionary = all_list[i]
		if (int(p["flags"]) & 4) == 0 and int(p["deg"]) < 4:
			var amount := _retail_branch_roll(st["budget"], int(st["target_rooms"]) - int(st["room_cnt"]), prng)
			if amount == 0:
				amount = 1
			var used := _retail_expand_node(st, p, amount, prng)
			if used > 0:
				_retail_consume_budget(st["budget"], used)
				p["flags"] = int(p["flags"]) | 0x10
				return


static func _retail_select_gate_room(st: Dictionary, end_shuffle: int, prng: PSZRetailPRNG) -> void:
	# Exact FUN_020822ac + FUN_02083564 + FUN_02083544
	var cands: Array = []
	var best := 0
	var selected = null
	for entry in st["all_list"]:
		if (int(entry["flags"]) & 4) == 0 and int(entry["deg"]) == 1:
			var dep := int(entry["depth"])
			if dep >= 4:
				cands.append(entry)
			if dep > best:
				best = dep
				selected = entry
	if not cands.is_empty():
		if end_shuffle != 0:
			_retail_shuffle(cands, prng)
			var best_y := 10
			var best_c = null
			for c in cands:
				if int(c["gy"]) < best_y:
					best_y = int(c["gy"])
					best_c = c
			selected = best_c
		else:
			selected = cands[prng.next_u32(cands.size())]
	if selected != null:
		selected["flags"] = int(selected["flags"]) | 8
		st["gate_gx"] = int(selected["gx"])
		st["gate_gy"] = int(selected["gy"])


static func _retail_update_balance(by_id: Array, p: Dictionary, dx: int, dy: int) -> void:
	# Exact FUN_020b2a14
	var cur = p
	while cur != null and (int(cur["flags"]) & 4) == 0:
		cur["bal_gate"] = (int(cur["bal_gate"]) + dx) & 0xFF
		cur["bal_key"] = (int(cur["bal_key"]) + dy) & 0xFF
		var pdir := int(cur["pdir"])
		var pidx := int(cur["links"][pdir]) if (pdir >= 0 and pdir < 4) else -1
		cur = by_id[pidx] if (pidx >= 0 and pidx < 20) else null


static func _retail_collect_key_pool(by_id: Array, initial: Dictionary, exclude_dir: int) -> Array:
	# Exact FUN_020b2868 (3 buckets for depth 0, 1, 2; max 7 entries per bucket)
	var buckets: Array = [[], [], []]
	var stack: Array = []
	initial["bfs_depth"] = 0
	initial["bfs_from"] = exclude_dir
	stack.append(initial)
	while not stack.is_empty():
		var entry: Dictionary = stack.pop_back()
		if (int(entry["flags"]) & 12) != 0:
			continue
		var dep := int(entry["bfs_depth"])
		if dep > 0 and int(entry["nkeys"]) < 2:
			if dep >= 0 and dep <= 2 and (buckets[dep] as Array).size() < 7:
				(buckets[dep] as Array).append(int(entry["id"]))
		if dep >= 2:
			continue
		var next_dep := dep + 1
		for i in range(4):
			var nidx := int(entry["links"][i])
			if nidx >= 0 and i != int(entry["bfs_from"]) and (int(entry["gate_flags"][i]) & 7) == 0:
				var nxt = by_id[nidx] if nidx < 20 else null
				if nxt != null:
					nxt["bfs_depth"] = next_dep
					nxt["bfs_from"] = RETAIL_OPP[i]
					if stack.size() < 20:
						stack.append(nxt)
	return buckets


static func _retail_pool_capacity(buckets: Array, by_id: Array) -> int:
	# Exact FUN_020b245c + FUN_020b23a0
	var total := 0
	for bi in range(3):
		for rid in buckets[bi]:
			var p = by_id[rid] if (rid >= 0 and rid < 20) else null
			if p != null and int(p["nkeys"]) < 2:
				total += 2 - int(p["nkeys"])
	return total


static func _retail_pool_pick(buckets: Array, prng: PSZRetailPRNG) -> int:
	# Exact FUN_020b247c + FUN_020b23e8
	var choices: Array[int] = []
	for i in range(3):
		if not (buckets[i] as Array).is_empty():
			choices.append(i)
	if choices.is_empty():
		return -1
	var bidx := choices[prng.next_u32(choices.size())]
	var b: Array = buckets[bidx]
	if b.is_empty():
		return -1
	return int(b[prng.next_u32(b.size())])


static func _retail_pool_remove(buckets: Array, rid: int) -> void:
	# Exact FUN_020b24c8 + FUN_020b2404
	for i in range(3):
		var b: Array = buckets[i]
		for k in range(b.size()):
			if int(b[k]) == rid:
				b[k] = b[b.size() - 1]
				b.pop_back()
				return


static func _retail_place_gates_and_keys(st: Dictionary, settings: Dictionary, area_num: int, prng: PSZRetailPRNG) -> void:
	# Exact FUN_02081f4c -> FUN_020b2698 .. FUN_020b2bf4
	var all_list: Array = st["all_list"]
	var key_gate_budget := 0
	if all_list.size() >= 2:
		key_gate_budget = ((all_list.size() - 2) * int(settings["keygate_density_pct"])) / 100
	var placed_keygates := 0

	_retail_shuffle(all_list, prng)

	# by_id map (FUN_020835c0)
	var by_id: Array = []
	by_id.resize(20)
	var map_cnt := mini(all_list.size(), 19)
	for k in range(map_cnt):
		var p: Dictionary = all_list[k]
		var pid := int(p["id"])
		if pid >= 0 and pid < 20:
			by_id[pid] = p

	# Leaf frontier (FUN_020b24f0)
	var limit := clampi(all_list.size(), 2, 19)
	var leaves_rem := limit - 2
	var leaves: Array[int] = []
	for j in range(limit):
		var p: Dictionary = all_list[j]
		if (int(p["flags"]) & 4) != 0:
			p["flags"] = int(p["flags"]) | 64
		elif int(p["deg"]) == 1 and leaves.size() < 20:
			p["flags"] = int(p["flags"]) | 32
			leaves.append(int(p["id"]))

	# Key-gate & key placement pass (FUN_020b2718 + FUN_020b2740 + FUN_020b2648)
	while true:
		var cont := true
		var cur_cnt := leaves.size()
		for i in range(cur_cnt):
			if placed_keygates >= key_gate_budget:
				cont = false
				break
			var lid := leaves[i]
			var n = by_id[lid] if (lid >= 0 and lid < 20) else null
			if n == null:
				cont = false
				break
			var pdir := int(n["pdir"])
			var pidx := int(n["links"][pdir]) if (pdir >= 0 and pdir < 4) else -1
			if pidx >= 0 and pidx < 20:
				var n2 = by_id[pidx]
				if n2 != null:
					# Exact FUN_020b2978(n, n2)
					var can_place := true
					if int(n2["ngates"]) >= 2:
						can_place = false
					if can_place:
						for ci in range(4):
							var adj_id := int(n2["links"][ci])
							if adj_id >= 0 and adj_id < 20 and by_id[adj_id] != null and int(by_id[adj_id]["ngates"]) != 0:
								can_place = false
								break
					if can_place and int(n["bal_gate"]) != int(n["bal_key"]):
						can_place = false
					if can_place:
						if (int(n["flags"]) & 32) != 0:
							can_place = prng.next_u32(100) < int(settings["deadend_keygate_pct"])
						else:
							if leaves_rem <= 0 or key_gate_budget < placed_keygates:
								can_place = false
							else:
								can_place = prng.next_u32(leaves_rem) < (key_gate_budget - placed_keygates)
					if can_place:
						var v7 := RETAIL_OPP[pdir]
						var pool := _retail_collect_key_pool(by_id, n2, v7)
						var cap := _retail_pool_capacity(pool, by_id)
						if cap > 0:
							# Exact FUN_020b27ec
							var thresh := int(settings["deadend_double_key_pct"]) if ((int(n2["flags"]) & 32) != 0) else int(settings["branch_double_key_pct"])
							var rval := prng.next_u32(100)
							var amount := 2 if (cap >= 2 and rval < thresh) else 1
							n2["gate_flags"][v7] = int(n2["gate_flags"][v7]) | amount
							n2["ngates"] = int(n2["ngates"]) + 1
							placed_keygates += 1
							_retail_update_balance(by_id, n2, amount, 0)
							# Exact FUN_020b2920
							for _ki in range(amount):
								var krid := _retail_pool_pick(pool, prng)
								if krid >= 0 and krid < 20 and by_id[krid] != null:
									var kp: Dictionary = by_id[krid]
									if int(kp["nkeys"]) < 2:
										kp["nkeys"] = int(kp["nkeys"]) + 1
										if int(kp["nkeys"]) >= 2:
											_retail_pool_remove(pool, krid)
										_retail_update_balance(by_id, kp, 0, 1)
			# Exact FUN_020b257c(leaves, i)
			var cur_e = by_id[leaves[i]] if (leaves[i] >= 0 and leaves[i] < 20) else null
			var step_ok := false
			if cur_e != null:
				cur_e["flags"] = int(cur_e["flags"]) | 64
				var c_pdir := int(cur_e["pdir"])
				var nxt_id := int(cur_e["links"][c_pdir]) if (c_pdir >= 0 and c_pdir < 4) else -1
				if nxt_id >= 0 and nxt_id < 20:
					var seen := false
					for si in range(leaves.size()):
						if leaves[si] == nxt_id:
							seen = true
							break
					var nxt_e = by_id[nxt_id]
					if nxt_e != null:
						if seen or (int(nxt_e["flags"]) & 64) != 0:
							leaves[i] = -1
						else:
							leaves[i] = nxt_id
						if (int(nxt_e["flags"]) & 4) == 0 and leaves_rem > 0:
							leaves_rem -= 1
						step_ok = true
			if not step_ok:
				leaves[i] = -1
				cont = false
				break
		if not cont:
			break
		# Compact leaves (FUN_020b2648)
		var next_leaves: Array[int] = []
		for lv in leaves:
			if lv >= 0:
				next_leaves.append(lv)
		leaves = next_leaves
		if leaves.is_empty():
			break

	# Special room roll (FUN_020b2a54 + FUN_020b2afc)
	var area_mask := 1 << area_num
	var spec_tiers: Array = settings["special_tiers"]
	var spec_weights: Array = settings["special_weights"]
	var weights: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
	for si in range(8):
		if (RETAIL_SPECIAL_MASKS[si] & area_mask) != 0:
			var tk := int(spec_tiers[si])
			if tk >= 0 and tk < 5:
				weights[si] = int(spec_weights[tk])
	var r_spec := prng.next_u32(10000)
	var w_sum := 0
	var spec_tag := -1
	for si in range(8):
		w_sum += weights[si]
		if r_spec < w_sum:
			spec_tag = si
			break
	if spec_tag != -1:
		for p in all_list:
			if (int(p["flags"]) & 32) != 0 and (int(p["flags"]) & 8) == 0 and int(p["nkeys"]) == 0:
				p["special_kind"] = spec_tag
				break

	# Dead-end sub-links (FUN_020b2b50 + FUN_020b2ba4)
	var sub_chance := int(settings["deadend_sub_chance"])
	for p in all_list:
		if (int(p["flags"]) & 32) != 0 and (int(p["flags"]) & 8) == 0 and int(p["special_kind"]) == -1:
			var pdir := int(p["pdir"])
			var idx := int(p["links"][pdir]) if (pdir >= 0 and pdir < 4) else -1
			while idx >= 0 and idx < 20:
				var q = by_id[idx]
				if q == null or int(q["deg"]) != 2:
					break
				if prng.next_u32(10000) < sub_chance:
					q["sub_link"] = int(p["id"])
				var qpdir := int(q["pdir"])
				idx = int(q["links"][qpdir]) if (qpdir >= 0 and qpdir < 4) else -1

	# Standard combat gates (FUN_020b2bf4)
	var gate_chance := clampi(int(settings["combat_gate_pct"]), 0, 100)
	for p in all_list:
		if (int(p["flags"]) & 4) == 0 and (int(p["flags"]) & 8) == 0 and prng.next_u32(100) < gate_chance:
			var pdir := int(p["pdir"])
			for j in range(4):
				if int(p["links"][j]) >= 0 and (int(p["gate_flags"][j]) & 7) == 0 and pdir != j:
					p["gate_flags"][j] = int(p["gate_flags"][j]) | 4


static func generate_retail_half_raw(
	seed_u32: int,
	area_num: int,
	half_mode: int,
	settings: Dictionary = DEFAULT_FREE_FIELD_SETTINGS,
	prng_in: PSZRetailPRNG = null,
) -> Dictionary:
	## Exact 1:1 port of FUN_02082a98(s, [area_num, half_mode])!
	##   half_mode: 0 = Half A ('a'), 2 = Half B ('b')
	var prng := prng_in if prng_in != null else PSZRetailPRNG.new(seed_u32)

	# FUN_02081e40: 7x10 grid + sentinel + open_list + all_list
	var grid: Array = []
	grid.resize(70)
	for gi in range(70):
		grid[gi] = _make_cell(false)
	var sentinel := _make_cell(true)

	# FUN_02081ea8: target_rooms + branch budget
	var v0 := int(settings["rooms_min"])
	var v1 := int(settings["rooms_max"])
	var target_rooms := 10
	if v0 >= 2 and v0 <= v1 and v1 < 20:
		var d := v1 - v0
		target_rooms = v0 + (prng.next_u32(d) if d != 0 else 0)
	var v2 := int(settings["branch_min"])
	var v3 := int(settings["branch_max"])
	var inset := 0
	if v2 >= 0 and v2 <= v3 and v3 < 9:
		var d := v3 - v2
		inset = v2 + (prng.next_u32(d) if d != 0 else 0)

	# FUN_02083378
	var sz := target_rooms
	if sz < 2 or sz > 20:
		sz = 10
	if inset < 0 or (sz - 1) / 2 < inset:
		inset = 0
	var rem := maxi(0, sz - 2 * inset - 1)

	var st := {
		"grid": grid,
		"sentinel": sentinel,
		"open_list": [],
		"all_list": [],
		"room_cnt": 0,
		"target_rooms": target_rooms,
		"budget": {"avail": inset, "rem": rem, "used": 0},
		"min_x": 0, "max_x": 0, "min_y": 0, "max_y": 0,
		"gate_gx": -1, "gate_gy": -1,
	}

	# FUN_02081f98: Start room + North room 1
	var smode := int(settings["start_mode"])
	if smode >= 9:
		smode = 0
	var sx := 3
	var sy := 9 - smode
	if smode < 0:
		sx = prng.next_u32(7)
		sy = prng.next_u32(9) + 1
	st["min_x"] = sx; st["max_x"] = sx
	st["min_y"] = sy; st["max_y"] = sy
	var start_c: Dictionary = _retail_grid_get(grid, sentinel, sx, sy)
	start_c["flags"] = int(start_c["flags"]) | 6
	start_c["depth"] = 0
	start_c["id"] = 0
	st["room_cnt"] = 1
	start_c["gx"] = sx
	start_c["gy"] = sy
	(st["all_list"] as Array).append(start_c)
	_retail_try_add_neighbor(st, start_c, 0)  # dir 0 = North

	# FUN_020821d0 + fallback FUN_02082228 + FUN_020822ac
	_retail_grow_open(st, prng)
	if int(st["room_cnt"]) < target_rooms:
		_retail_grow_fallback(st, prng)
		_retail_grow_open(st, prng)
	_retail_select_gate_room(st, int(settings["end_shuffle"]), prng)

	# FUN_02081f4c: Key gates, keys, special room, dead-end sub-links, combat gates
	_retail_place_gates_and_keys(st, settings, area_num, prng)

	# FUN_02082364: Build 20 x 52-byte records!
	var count := int(st["room_cnt"])
	var records: Array = []
	records.resize(count)
	for ri in range(count):
		records[ri] = {
			"area": -1, "half": -1, "kind": -1, "var_d": -1, "var_e": -1,
			"rseed": 0,
			"links": [-1, -1, -1, -1],
			"gate_flags": [0, 0, 0, 0],
			"key_slots": [-1, -1],
			"rot": -1, "pdir": -1,
			"nkeys": 0, "ngates": 0,
			"gx": -1, "gy": -1,
			"spec": -1, "deploy": 0, "sub": -1, "flags51": 0,
			"room_id": "",
		}

	var gate_idx := -1
	var half_char := "a" if half_mode == 0 else ("e" if half_mode == 1 else "b")
	for cell in st["all_list"]:
		var idx := int(cell["id"])
		if idx < 0 or idx >= count:
			continue
		var entry: Dictionary = records[idx]

		# Exact FUN_020826ec: choose tile kind (0..6) & retail_rot (0..3)
		var links: Array = cell["links"]
		var deg := int(cell["deg"])
		var kind := -1
		var rot := -1
		if deg == 4:
			kind = 3
			rot = prng.next_u32(4)
		elif deg == 3:
			kind = 2
			for di in range(4):
				if int(links[di]) < 0:
					rot = di
					break
		elif deg == 2:
			if (int(links[0]) >= 0 and int(links[2]) >= 0) or (int(links[0]) < 0 and int(links[2]) < 0):
				kind = 0
				if int(links[0]) >= 0:
					rot = 2 * prng.next_u32(2)
				else:
					rot = 2 * prng.next_u32(2) + 1
			else:
				kind = 1
				for di in range(4):
					if int(links[di]) >= 0 and int(links[(di + 1) % 4]) >= 0:
						rot = di
						break
		elif deg == 1:
			if (int(cell["flags"]) & 4) != 0:
				kind = 5
			elif (int(cell["flags"]) & 8) != 0:
				kind = 6
			else:
				kind = 4
			for di in range(4):
				if int(links[di]) >= 0:
					rot = (di + 2) % 4
					break
		entry["rot"] = rot
		entry["spec"] = int(cell["special_kind"])

		var spec_v := int(entry["spec"])
		if spec_v != -1:
			# Exact FUN_0206d4bc
			var valid_area := (area_num >= 1 and area_num < 8)
			var allowed_half := (half_mode == 0 or half_mode == 2)
			if valid_area and (allowed_half or spec_v == 5):
				entry["area"] = area_num
				entry["half"] = 1 if spec_v == 5 else half_mode
				entry["kind"] = 4
				match spec_v:
					0: entry["var_d"] = 4; entry["var_e"] = 1
					1: entry["var_d"] = 4; entry["var_e"] = 3
					2: entry["var_d"] = 4; entry["var_e"] = 4
					3: entry["var_d"] = 4; entry["var_e"] = 5
					4: entry["var_d"] = 4; entry["var_e"] = 6
					5: entry["var_d"] = 4; entry["var_e"] = 2
					6: entry["var_d"] = 0; entry["var_e"] = 1
					7: entry["var_d"] = 2; entry["var_e"] = 2
			if spec_v == 6 or spec_v == 7:
				entry["flags51"] = int(entry["flags51"]) | 2
		else:
			# Exact FUN_02082628: non-repeating neighbor variant pick!
			var cands: Array = RETAIL_CANDIDATES[kind]
			var chosen_idx := 0
			if cands.size() > 1:
				var choices: Array[int] = []
				for ci in range(cands.size()):
					var pair: Array = cands[ci]
					var ok := true
					for ni in range(4):
						var nb_id := int(links[ni])
						if nb_id >= 0 and nb_id < count:
							var nb_e: Dictionary = records[nb_id]
							if int(nb_e["kind"]) == kind and int(nb_e["var_d"]) == int(pair[0]) and int(nb_e["var_e"]) == int(pair[1]):
								ok = false
								break
					if ok and choices.size() < 4:
						choices.append(ci)
				if choices.is_empty():
					chosen_idx = prng.next_u32(cands.size())
				else:
					chosen_idx = choices[prng.next_u32(choices.size())]
			var cpair: Array = cands[chosen_idx]
			entry["area"] = area_num
			entry["half"] = half_mode
			entry["kind"] = kind
			entry["var_d"] = int(cpair[0])
			entry["var_e"] = int(cpair[1])

		# Copy neighbor links & gate flags
		for j in range(4):
			entry["links"][j] = int(links[j])
			var gf := int(cell["gate_flags"][j])
			entry["gate_flags"][j] = gf & 7

		# Key spawn slots (FUN_02082364: shuffle [0,1] via 2x rand(2))
		var nk := mini(int(cell["nkeys"]), 2)
		if nk > 0:
			var order: Array[int] = [0, 1]
			for j in range(2):
				var rj := prng.next_u32(2)
				var tmp := order[rj]
				order[rj] = order[j]
				order[j] = tmp
			for j in range(nk):
				entry["key_slots"][j] = order[j]

		entry["nkeys"] = int(cell["nkeys"])
		entry["ngates"] = int(cell["ngates"])
		entry["gx"] = int(cell["gx"]) - int(st["min_x"])
		entry["gy"] = int(cell["gy"]) - int(st["min_y"])
		entry["rseed"] = prng.next_u32(-1)  # FUN_020832b4(-1) = 0xFFFFFFFF!
		entry["sub"] = int(cell["sub_link"])

		# Exact FUN_02082814(depth): deploy table index 0..3
		var dep := int(cell["depth"])
		var row_i := 0 if dep <= 3 else (1 if dep <= 6 else 2)
		var drow: Array = RETAIL_DEPLOY_TABLE[row_i]
		var rdep := prng.next_u32(100)
		var dsum := 0
		var deploy_v := 0
		for di in range(4):
			dsum += int(drow[di])
			if rdep < dsum:
				deploy_v = di
				break
		entry["deploy"] = deploy_v
		entry["pdir"] = int(cell["pdir"])

		var ek := int(entry["kind"])
		var ed := int(entry["var_d"])
		var ee := int(entry["var_e"])
		var eh := "a" if int(entry["half"]) == 0 else ("e" if int(entry["half"]) == 1 else "b")
		if ek >= 0 and ek < 7 and ed >= 0 and ed < 5:
			entry["room_id"] = "s%02d%s_%s%s%d" % [int(entry["area"]), eh, RETAIL_KIND_CHARS[ek], RETAIL_VAR_CHARS[ed], ee]
		else:
			entry["room_id"] = "s%02d%s_ib1" % [area_num, half_char]
		if kind == 6:
			gate_idx = idx

	return {
		"seed": seed_u32,
		"end_prng_hex": prng.get_state_hex(),
		"count": count,
		"gate_idx": gate_idx,
		"records": records,
	}


# ==============================================================================
# GODOT RUN PLAN BUILDER (Wraps Exact Retail Generator for PSZAreaStage!)
# ==============================================================================

static func generate_run(
	area_code: String,
	area_info: Dictionary,
	seed_val: int = 0,
	settings_override: Dictionary = {},
	is_story_quest: bool = false,
) -> Dictionary:
	var base_seed := seed_val
	if base_seed == 0:
		base_seed = int(Time.get_ticks_usec() ^ randi()) & 0xFFFF
		if base_seed == 0:
			base_seed = 0x8164

	var area_num := clampi(int(area_code.to_int()), 1, 7)
	var rooms_map := _room_by_id(area_info)
	var use_settings := settings_override if not settings_override.is_empty() else (
		DEFAULT_STORY_QUEST_SETTINGS if is_story_quest else DEFAULT_FREE_FIELD_SETTINGS
	)

	var prng_a := PSZRetailPRNG.new(base_seed)
	var raw_a := generate_retail_half_raw(base_seed, area_num, 0, use_settings, prng_a)
	var enemy_tbl_key := "s" if is_story_quest else "d"
	var enemies_a := PSZEnemyGenerator.generate_retail_enemies(raw_a["records"], prng_a, enemy_tbl_key, 0, true, 0)
	var half_a := _raw_to_godot_half(area_code, "a", raw_a, rooms_map, enemies_a)

	var seed_b := (base_seed + 1337) & 0xFFFF
	var prng_b := PSZRetailPRNG.new(seed_b)
	var raw_b := generate_retail_half_raw(seed_b, area_num, 2, use_settings, prng_b)
	var enemies_b := PSZEnemyGenerator.generate_retail_enemies(raw_b["records"], prng_b, enemy_tbl_key, 0, true, 0)
	var half_b := _raw_to_godot_half(area_code, "b", raw_b, rooms_map, enemies_b)

	var mid_id := "s%se_ia1" % area_code
	var mid_room: Dictionary = (rooms_map.get(mid_id, {}) as Dictionary).duplicate(true)
	if mid_room.is_empty():
		mid_room = {"id": mid_id}
	# Authentic retail PSZ: Transition Area (s0*e_ia1) has a combat wave (8 deploy spawn points) before Area B!
	mid_room["role"] = "mid"
	mid_room["wave_count"] = 1
	mid_room["waves_remaining"] = 1
	mid_room["cleared"] = false
	mid_room["chest_spawned"] = false
	mid_room["chest_opened"] = false
	mid_room["deploy_mode"] = enemy_tbl_key
	mid_room["room_seed"] = (base_seed + 777) & 0xFFFF
	var boss_room: Dictionary = area_info.get("boss_room", {}) if area_info.get("boss_room", null) is Dictionary else {}
	if boss_room.is_empty():
		boss_room = rooms_map.get("s%sz_na1" % area_code, {})

	return {
		"seed": base_seed,
		"area_code": area_code,
		"half_a": half_a,
		"mid_room": mid_room,
		"half_b": half_b,
		"boss_room": boss_room,
	}


static func _raw_to_godot_half(area_code: String, half: String, raw: Dictionary, rooms_map: Dictionary, retail_enemies: Dictionary = {}) -> Dictionary:
	var records: Array = raw["records"]
	var count := int(raw["count"])
	var grid := {}
	var id_to_pos := {}
	var per_room_waves: Dictionary = retail_enemies.get("per_room_waves", {})
	for i in range(count):
		var rec: Dictionary = records[i]
		id_to_pos[i] = Vector2i(int(rec["gx"]), int(rec["gy"]))

	var start_pos: Vector2i = id_to_pos.get(0, Vector2i.ZERO)
	var gate_idx := int(raw["gate_idx"])
	var end_pos: Vector2i = id_to_pos.get(gate_idx if gate_idx >= 0 else count - 1, start_pos)
	var total_keys := 0

	for i in range(count):
		var rec: Dictionary = records[i]
		var pos: Vector2i = id_to_pos[i]
		var kind_idx := int(rec["kind"])
		var kind_ch := RETAIL_KIND_CHARS[kind_idx] if (kind_idx >= 0 and kind_idx < 7) else "i"
		var role := "start" if i == 0 else ("gate" if i == gate_idx else ("treasure" if kind_ch == "n" else "combat"))
		var room_id := str(rec["room_id"])
		if not rooms_map.has(room_id):
			# Rare special rooms (ne1..ne6) fallback to matching deadend na1/nb2 if absent in area
			var fb := "s%s%s_na1" % [area_code, half]
			if rooms_map.has(fb):
				room_id = fb
			else:
				for k in rooms_map.keys():
					if str(k).begins_with("s%s%s_" % [area_code, half]):
						room_id = str(k)
						break
		var rdata: Dictionary = rooms_map.get(room_id, {})

		var neighbors := {}
		var mask := 0
		var gates := {}
		var gates_unlocked := {}
		var links: Array = rec["links"]
		var gflags: Array = rec["gate_flags"]
		for di in range(4):
			var nb_id := int(links[di])
			if nb_id >= 0 and id_to_pos.has(nb_id):
				var dname := RETAIL_DIR_NAMES[di]
				neighbors[dname] = id_to_pos[nb_id]
				mask |= RETAIL_DIR_BIT[di]
				var gf := int(gflags[di])
				var gtype := "none"
				if (gf & 2) != 0:
					gtype = "double_key_gate"
				elif (gf & 1) != 0:
					gtype = "key_gate"
				elif (gf & 4) != 0:
					gtype = "gate"
				gates[dname] = gtype
				gates_unlocked[dname] = (gtype == "none")

		var retail_rot := int(rec["rot"])
		# Exact coordinate conversion: retail UNK_020f2edc [0, -90, 180, +90] -> Godot CCW steps (4 - rot) % 4!
		var godot_rot_steps := posmod(4 - retail_rot, 4)
		var nkeys := int(rec["nkeys"])
		total_keys += nkeys
		var dep_idx := clampi(int(rec["deploy"]), 0, DEPLOY_MODES.size() - 1)
		var room_waves: Array = per_room_waves.get(i, [])
		var wave_cnt := room_waves.size() if not per_room_waves.is_empty() else (0 if role == "start" else 1)

		grid[pos] = {
			"room_index": i,
			"pos": pos,
			"mask": mask,
			"role": role,
			"neighbors": neighbors,
			"room_id": room_id,
			"half": half,
			"tile_kind": kind_ch,
			"retail_rot": retail_rot,
			"rot_steps": godot_rot_steps,
			"glb": str(rdata.get("glb", "")),
			"collision": str(rdata.get("collision", "")),
			"deploy_mode": "s" if not per_room_waves.is_empty() else DEPLOY_MODES[dep_idx],
			"retail_deploy": int(rec["deploy"]),
			"cleared": (role == "start" or wave_cnt == 0),
			"chest_spawned": false,
			"chest_opened": false,
			"visited": (role == "start"),
			"wave_count": wave_cnt,
			"waves_remaining": wave_cnt,
			"retail_waves": room_waves,
			"room_seed": int(rec["rseed"]),
			"has_key": nkeys > 0,
			"key_count": nkeys,
			"key_slots": rec["key_slots"],
			"key_collected": false,
			"gates": gates,
			"gates_unlocked": gates_unlocked,
			"retail_record": rec,
		}

	return {
		"half": half,
		"seed": int(raw["seed"]),
		"end_prng_hex": str(raw["end_prng_hex"]),
		"cells": grid,
		"start_pos": start_pos,
		"end_pos": end_pos,
		"combat_room_count": maxi(0, count - 1),
		"keys_held": 0,
		"keys_required": total_keys,
		"retail_raw": raw,
		"retail_enemies": retail_enemies,
	}


static func roll_wave_enemies(area_info: Dictionary, wave_idx: int, room_role: String, room_seed: int) -> Array[String]:
	var prng := PSZRetailPRNG.new((room_seed + wave_idx * 7919 + 137) & 0xFFFFFFFF)
	var pool: Array = area_info.get("enemy_pool", [])
	if pool.is_empty():
		pool = ["booma", "wolf", "rappy"]

	var ml := Engine.get_main_loop()
	var gs = ml.root.get_node_or_null("GameState") if (ml is SceneTree and ml.root != null) else null
	var sel_diff := str(gs.selected_difficulty) if gs != null else "NORMAL"

	var pack_types: Array[String] = []
	var primary := str(pool[prng.next_u32(pool.size())])
	pack_types.append(primary)
	if pool.size() > 1 and prng.next_u32(100) < 72:
		var secondary := str(pool[prng.next_u32(pool.size())])
		pack_types.append(secondary)

	var base_cnt := 3 if room_role == "combat" else 4
	var count := clampi(base_cnt + prng.next_u32(3), 3, 5)
	var out: Array[String] = []
	for i in range(count):
		var eid: String = pack_types[0] if (i < count - 1 or pack_types.size() == 1) else pack_types[1]
		if pack_types.size() > 1 and prng.next_u32(100) < 35:
			eid = pack_types[prng.next_u32(pack_types.size())]
		var rare_pct := 5 if sel_diff == "NORMAL" else (14 if sel_diff == "HARD" else 22)
		if prng.next_u32(100) < rare_pct:
			var rare_cand := eid + "_rare"
			if gs != null and not gs.db.get_enemy(rare_cand).is_empty():
				eid = rare_cand
		out.append(eid)
	return out


static func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
