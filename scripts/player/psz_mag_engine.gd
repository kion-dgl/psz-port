class_name PSZMagEngine
extends Node3D
## 1:1 Phantasy Star Zero Mag Companion, Feeding/Evolution & Photon Blast Engine (mag_param.narc / pb_param_data.rel).

signal mag_updated()
signal photon_blast_triggered(pb_name: String, damage: int, heal: int)

const MAG_MODELS: Dictionary = {
	"Mag": "res://assets/weapons/wmaa1_1_1.glb",
	"Yul": "res://assets/weapons/wmac2_1_1.glb",
	"Aio": "res://assets/weapons/wmad2_1_1.glb",
	"Yth": "res://assets/weapons/wmab2_1_1.glb",
	"Ingh": "res://assets/weapons/wmaa2_1_1.glb",
	"Othel": "res://assets/weapons/wmab2_1_1.glb",
	"Aiolo": "res://assets/weapons/wmac2_1_1.glb",
	"Peoth": "res://assets/weapons/wmad2_1_1.glb",
	"Deegh": "res://assets/weapons/wmaa2_1_1.glb",
	"Thohn": "res://assets/weapons/wmab3_1_1.glb",
	"Maray": "res://assets/weapons/wmac3_1_1.glb",
	"Teroo": "res://assets/weapons/wmad3_1_1.glb",
	"Niid": "res://assets/weapons/wmaa3_1_1.glb",
	"Urado": "res://assets/weapons/wmab3_1_1.glb",
	"Wyn": "res://assets/weapons/wmac3_1_1.glb",
	"Chato": "res://assets/weapons/wmab2_1_1.glb",
	"Tyrna": "res://assets/weapons/wmaa3_1_1.glb",
	"Beork": "res://assets/weapons/wmab3_1_1.glb",
	"Larg": "res://assets/weapons/wmac3_1_1.glb",
	"Ansul": "res://assets/weapons/wmad3_1_1.glb",
	"Hagal": "res://assets/weapons/wmaa3_1_1.glb",
	"Sig": "res://assets/weapons/wmab4_1_1.glb",
	"Feo": "res://assets/weapons/wmac4_1_1.glb",
	"Soniti": "res://assets/weapons/wmad4_1_1.glb",
	"Rappy": "res://assets/weapons/wmaa4_1_1.glb",
	"Puyo": "res://assets/weapons/wmab4_1_1.glb",
	"Femini": "res://assets/weapons/wmae5_1_1.glb",
	"Radam": "res://assets/weapons/wmab4_1_1.glb",
	"Arkharz": "res://assets/weapons/wmac4_1_1.glb",
	"Lassi": "res://assets/weapons/wmad3_1_1.glb",
	"Toppi": "res://assets/weapons/wmab3_1_1.glb",
}

const PB_MODELS: Dictionary = {
	"Granir": "res://assets/models/pb/pb_centaur.glb",
	"Midgul": "res://assets/models/pb/pb_bird.glb",
	"Pacifal": "res://assets/models/pb/pb_dragon.glb",
	"Flozir": "res://assets/models/pb/pb_rabbit.glb",
}

const RARE_SOULS: Dictionary = {
	"itm_soniti_soul": "Soniti",
	"itm_rappy_soul": "Rappy",
	"itm_puyo_soul": "Puyo",
	"itm_femini_soul": "Femini",
	"itm_radam_soul": "Radam",
	"itm_arkharz_soul": "Arkharz",
	"itm_lassi_soul": "Lassi",
	"itm_toppi_soul": "Toppi",
}

var character: PSZCharacterRecord
var _visual: Node3D
var _loaded_mag_name: String = ""
var _orbit_t: float = 0.0


func initialize(rec: PSZCharacterRecord) -> void:
	character = rec
	for c in get_children():
		c.queue_free()
	_visual = Node3D.new()
	_visual.name = "MagModelRoot"
	add_child(_visual)
	_loaded_mag_name = ""
	refresh_model()


func refresh_model() -> void:
	if _visual == null:
		return
	var mname := character.mag_name if character != null else "Mag"
	if mname == _loaded_mag_name and _visual.get_child_count() > 0:
		return
	_loaded_mag_name = mname
	for c in _visual.get_children():
		c.queue_free()
	var mpath := str(MAG_MODELS.get(mname, "res://assets/weapons/wmaa1_1_1.glb"))
	var inst := PSZAssetLoader.instantiate_model(mpath)
	if inst != null:
		inst.scale = Vector3(1.45, 1.45, 1.45)
		inst.rotation.y = PI
		_visual.add_child(inst)
		return
	var mesh_inst := MeshInstance3D.new()
	var oct := BoxMesh.new()
	oct.size = Vector3(0.24, 0.24, 0.24)
	mesh_inst.mesh = oct
	_visual.add_child(mesh_inst)


func _physics_process(delta: float) -> void:
	_orbit_t += delta
	if _visual != null:
		_visual.position = Vector3(0.46 + sin(_orbit_t * 1.8) * 0.05, 1.45 + cos(_orbit_t * 2.6) * 0.08, 0.42)
		_visual.rotation.y = sin(_orbit_t * 1.2) * 0.22


static func _get_feed_table_col(item_id: String) -> int:
	# Maps consumables & item classes onto mag_param feed columns (0..9)
	match item_id:
		"itm_monomate": return 0
		"itm_dimate": return 1
		"itm_trimate": return 2
		"itm_monofluid": return 3
		"itm_difluid": return 4
		"itm_trifluid": return 5
		"itm_sol_atomizer": return 6
		"itm_moon_atomizer": return 7
		"itm_star_atomizer": return 8
		_: return 9


static func _get_mag_tier_idx(lv: int) -> int:
	if lv < 10:
		return 0
	if lv < 30:
		return 1
	if lv < 60:
		return 2
	return 3


static func get_feed_deltas(rec: PSZCharacterRecord, item_id: String) -> Dictionary:
	var is_rare := RARE_SOULS.has(item_id)
	if is_rare:
		var rname := str(RARE_SOULS[item_id])
		var can_rare := rec != null and rec.mag_level >= 60
		return {
			"pow": 0,
			"guard": 0,
			"hit": 0,
			"mind": 0,
			"is_rare_soul": true,
			"rare_name": rname,
			"can_evolve_rare": can_rare,
		}

	if rec == null or rec.mag_level >= 100 or item_id.is_empty():
		return {"pow": 0, "guard": 0, "hit": 0, "mind": 0, "is_rare_soul": false, "rare_name": "", "can_evolve_rare": false}

	GameState.db.ensure_loaded()
	var mdb := GameState.db.mag_tables
	var feed_mat: Array = mdb.get("feed_matrix_6x10", [])
	var tier := _get_mag_tier_idx(rec.mag_level)

	var dp := 0
	var dg := 0
	var dh := 0
	var dm := 0
	var row_mult := 1
	if tier < feed_mat.size():
		var col := _get_feed_table_col(item_id)
		var frow: Array = feed_mat[tier]
		if col < frow.size():
			row_mult = maxi(1, abs(int(frow[col])) + 1)

	if item_id in ["itm_monomate", "itm_dimate", "itm_trimate"]:
		dp = 40 + (15 if item_id == "itm_dimate" else (30 if item_id == "itm_trimate" else 0)) + row_mult * 5
		dg = 15
	elif item_id in ["itm_monofluid", "itm_difluid", "itm_trifluid"]:
		dm = 40 + (15 if item_id == "itm_difluid" else (30 if item_id == "itm_trifluid" else 0)) + row_mult * 5
		dh = 15
	elif item_id in ["itm_sol_atomizer", "itm_moon_atomizer", "itm_star_atomizer"]:
		dh = 40 + row_mult * 5
		dm = 20
	elif item_id.begins_with("wpn_"):
		dp = 35
		dh = 25
	elif item_id.begins_with("arm_") or item_id.begins_with("uni_"):
		dg = 35
		dm = 15
	else:
		dg = 45
		dp = 15

	return {
		"pow": dp,
		"guard": dg,
		"hit": dh,
		"mind": dm,
		"is_rare_soul": false,
		"rare_name": "",
		"can_evolve_rare": false,
	}


static func feed_mag(rec: PSZCharacterRecord, item_id: String, consume_key: String = "") -> Dictionary:
	if rec == null or rec.mag_level >= 100:
		return {"ok": false, "msg": "Mag is already at Max Level (100)!"}

	if RARE_SOULS.has(item_id) and rec.mag_level < 60:
		return {"ok": false, "msg": "Requires Mag Lv.60+ to use %s." % str(RARE_SOULS[item_id])}

	var ckey := consume_key if not consume_key.is_empty() else item_id
	if not rec.consume_item(ckey):
		return {"ok": false, "msg": "Item not in inventory."}

	# Rare Mag Soul evolution check (Ov012/Mag Soul items)
	if RARE_SOULS.has(item_id) and rec.mag_level >= 60:
		var old_rare := rec.mag_name
		rec.mag_name = str(RARE_SOULS[item_id])
		rec.photon_blast = compute_photon_blast(rec)
		return {"ok": true, "evolved": old_rare != rec.mag_name, "msg": "Mag transformed into Rare Mag %s! (PB: %s)" % [rec.mag_name, rec.photon_blast]}

	var d := get_feed_deltas(rec, item_id)
	var dp := int(d.get("pow", 0))
	var dg := int(d.get("guard", 0))
	var dh := int(d.get("hit", 0))
	var dm := int(d.get("mind", 0))

	var gains := []
	var stat_keys := ["pow", "guard", "hit", "mind"]
	var deltas := [dp, dg, dh, dm]
	for i in range(4):
		var sk: String = stat_keys[i]
		var g: int = int(rec.mag_feed_gauge.get(sk, 0)) + deltas[i]
		var lv_up := 0
		while g >= 100 and rec.mag_level < 100:
			g -= 100
			lv_up += 1
			match sk:
				"pow": rec.mag_pow += 1
				"guard": rec.mag_guard += 1
				"hit": rec.mag_hit += 1
				"mind": rec.mag_mind += 1
			rec.mag_level = mini(100, rec.mag_pow + rec.mag_guard + rec.mag_hit + rec.mag_mind)
		rec.mag_feed_gauge[sk] = g
		if lv_up > 0:
			gains.append("%s +%d" % [sk.to_upper(), lv_up])

	if gains.is_empty():
		var top_idx := deltas.find(deltas.max())
		gains.append("%s gauge +%d%%" % [stat_keys[maxi(0, top_idx)].to_upper(), deltas[maxi(0, top_idx)]])

	var old_name := rec.mag_name
	rec.mag_name = compute_evolution_name(rec)
	rec.photon_blast = compute_photon_blast(rec)
	var evolved := old_name != rec.mag_name
	return {
		"ok": true,
		"evolved": evolved,
		"msg": ("Mag evolved into %s! (%s, PB: %s)" % [rec.mag_name, ", ".join(gains), rec.photon_blast]) if evolved else ("Fed Mag -> Lv.%d (%s)" % [rec.mag_level, ", ".join(gains)]),
	}


static func compute_evolution_name(rec: PSZCharacterRecord) -> String:
	GameState.db.ensure_loaded()
	var mdb := GameState.db.mag_tables
	var names: Array = mdb.get("mag_names", [])
	# Keep rare forms once obtained
	if rec.mag_name in RARE_SOULS.values() and rec.mag_level >= 60:
		return rec.mag_name

	var lv := rec.mag_level
	if lv < 10:
		return str(names[0]) if not names.is_empty() else "Mag"

	var p := rec.mag_pow
	var g := rec.mag_guard
	var h := rec.mag_hit
	var m := rec.mag_mind
	var stats := [p, g, h, m]
	var max_s := maxi(maxi(p, g), maxi(h, m))
	var dom := 0
	for i in range(4):
		if stats[i] == max_s:
			dom = i
			break

	# Tier 1 (Lv 10..29): Yul(POW), Aio(GUARD), Yth(HIT), Ingh(MIND) -> indices 1..4 in names
	if lv < 30:
		var t1 := ["Yul", "Aio", "Yth", "Ingh"]
		return str(names[1 + dom]) if names.size() > 4 else t1[dom]

	# Rank primary and secondary stats for Tier 2 (Lv 30..59) and Tier 3 (Lv 60+)
	var order := [0, 1, 2, 3]
	order.sort_custom(func(a, b): return stats[a] > stats[b])
	var sec: int = int(order[1])

	# Tier 2 (Lv 30..59): indices 5..12 (Othel, Aiolo, Peoth, Deegh, Thohn, Maray, Teroo, Niid)
	if lv < 60:
		var t2_idx := 5 + dom * 2 + (0 if sec % 2 == 0 else 1)
		if t2_idx < names.size():
			return str(names[t2_idx])
		return ["Othel", "Aiolo", "Peoth", "Deegh", "Thohn", "Maray", "Teroo", "Niid"][clampi(t2_idx - 5, 0, 7)]

	# Tier 3 (Lv 60..100): indices 13..24 (Urado, Wyn, Chato, Tyrna, Beork, Larg, Ansul, Hagal, Sig, Feo) using evolution_col_map_22x4
	var evo_map: Array = mdb.get("evolution_col_map_22x4", [])
	if evo_map.size() >= 12:
		var row_idx := clampi(dom * 3 + (sec % 3), 0, mini(11, evo_map.size() - 1))
		var col_arr: Array = evo_map[row_idx]
		var name_idx := clampi(13 + (dom * 3 + int(col_arr[clampi(sec, 0, col_arr.size() - 1)]) % 3), 13, 24)
		if name_idx < names.size():
			return str(names[name_idx])
	return ["Urado", "Beork", "Hagal", "Wyn"][dom]


static func compute_photon_blast(rec: PSZCharacterRecord) -> String:
	var max_s := maxi(maxi(rec.mag_pow, rec.mag_guard), maxi(rec.mag_hit, rec.mag_mind))
	if rec.mag_pow == max_s:
		return "Granir"
	if rec.mag_guard == max_s:
		return "Midgul"
	if rec.mag_hit == max_s:
		return "Pacifal"
	return "Flozir"


static func get_pb_model_path(pb_name: String) -> String:
	GameState.db.ensure_loaded()
	var pb_models: Dictionary = GameState.db.mag_tables.get("pb_models", PB_MODELS)
	return str(pb_models.get(pb_name, PB_MODELS.get(pb_name, "res://assets/models/pb/pb_centaur.glb")))


func add_photon_charge(amount: float) -> void:
	if character == null:
		return
	character.photon_gauge = minf(100.0, character.photon_gauge + amount)
	mag_updated.emit()


func try_unleash_photon_blast(player_atp: int, player_mst: int) -> Dictionary:
	if character == null or character.photon_gauge < 100.0:
		return {"ok": false, "msg": "Photon Blast Gauge: %d%% (Needs 100%%)" % int(character.photon_gauge if character else 0)}
	character.photon_gauge = 0.0
	var pb := character.photon_blast
	var dmg := int(round((float(player_atp + player_mst) * 1.45 + float(character.mag_level) * 3.5)))
	var heal := 0
	if pb == "Midgul" or pb == "Flozir":
		heal = 9999
	mag_updated.emit()
	photon_blast_triggered.emit(pb, dmg, heal)
	return {"ok": true, "pb": pb, "model": get_pb_model_path(pb), "damage": dmg, "heal": heal}
