class_name PSZPaletteRules
extends RefCounted
## Authentic Retail Phantasy Star Zero Action Palette Catalog, Icons, Assignment Rules & Live Disabled States.
## Matches sprite/game_menu_text.bin section 1 (29 actions + Remove + Remove All) & obs_btlap2a/2b/obs_menuapc.

const ICON_DIR := "res://assets/textures/ui/palette/"

const RETAIL_ACTION_ORDER: Array[String] = [
	"attack",
	"heavy",
	"dodge",
	"tech_foie",
	"tech_barta",
	"tech_zonde",
	"tech_grants",
	"tech_megid",
	"tech_resta",
	"tech_anti",
	"tech_shifta",
	"tech_deband",
	"tech_jellen",
	"tech_zalure",
	"itm_monomate",
	"itm_dimate",
	"itm_trimate",
	"itm_monofluid",
	"itm_difluid",
	"itm_trifluid",
	"itm_sol_atomizer",
	"itm_star_atomizer",
	"itm_moon_atomizer",
	"itm_telepipe",
	"itm_trap_vision",
	"itm_heat_trap",
	"itm_ice_trap",
	"itm_light_trap",
	"itm_heal_trap",
]

const CITY_ALLOWED_TECHS: Array[String] = [
	"tech_resta",
	"tech_anti",
	"tech_shifta",
	"tech_deband",
]


static func get_icon_path(aid: String, is_charged: bool = false) -> String:
	if aid.is_empty():
		return ICON_DIR + "slot_empty.png"
	if is_charged:
		var cp := ICON_DIR + aid + "_charged.png"
		if PSZAssetLoader.exists(cp):
			return cp
	var direct := ICON_DIR + aid + ".png"
	if PSZAssetLoader.exists(direct):
		return direct
	match aid:
		"photon_blast":
			var pbp := ICON_DIR + "photon_blast.png"
			if PSZAssetLoader.exists(pbp):
				return pbp
			return "res://assets/textures/ui/hud_hex_pb.png"
		"interact":
			return ICON_DIR + "interact.png"
		"photon_art":
			return ICON_DIR + "photon_art.png"
		"remove":
			return ICON_DIR + "remove.png"
		"remove_all":
			return ICON_DIR + "remove_all.png"
	return ICON_DIR + "attack.png"


static func get_slot_frame_path(active: bool = false, selected: bool = false) -> String:
	if selected:
		return ICON_DIR + "slot_frame_selected.png"
	if active:
		return ICON_DIR + "slot_frame_active.png"
	return ICON_DIR + "slot_empty.png"


static func get_tech_effective_pp_cost(tech_id: String, ch: PSZCharacterRecord, db: PSZDataDB, is_charged: bool = false) -> int:
	if ch == null or db == null:
		return 0
	var tech := db.get_technique(tech_id)
	if tech.is_empty():
		return 0
	var u_st := ch.get_derived_stats(db)
	var base_lv := ch.get_tech_level(tech_id, db)
	var lv := maxi(1, base_lv + (int(u_st.get("tech_lv_bonus", 0)) if base_lv > 0 else 0))
	var lvls: Array = tech.get("levels", [])
	var lv_entry: Dictionary = lvls[clampi(lv - 1, 0, lvls.size() - 1)] if not lvls.is_empty() else {}
	var mode_dict: Dictionary = lv_entry.get("charged" if is_charged else "normal", {})
	var raw_cost := int(mode_dict.get("pp_cost", tech.get("pp_cost", 10)))
	var tech_save := clampi(int(u_st.get("tech_save_pct", 0)), 0, 50)
	return maxi(1 if raw_cost > 0 else 0, int(round(float(raw_cost) * float(100 - tech_save) / 100.0)))


static func can_assign_action(aid: String, ch: PSZCharacterRecord, db: PSZDataDB) -> Dictionary:
	if aid.is_empty() or aid == "remove" or aid == "remove_all":
		return {"ok": true, "reason": ""}
	if aid == "itm_scape_doll":
		return {"ok": false, "reason": "Scape Doll triggers automatically on defeat."}
	if ch == null or db == null:
		return {"ok": false, "reason": "No character loaded."}
	if aid.begins_with("tech_"):
		var cap := db.get_class_max_tech_lv(ch.class_id, aid)
		if cap <= 0:
			return {"ok": false, "reason": "Class cannot use Techniques."}
		var cur_lv := ch.get_tech_level(aid, db)
		if cur_lv <= 0:
			return {"ok": false, "reason": "Technique unlearned (Lv.0)."}
		return {"ok": true, "reason": ""}
	if aid.begins_with("itm_") and aid.ends_with("_trap"):
		if ch.get_race_index(db) != 2:
			return {"ok": false, "reason": "Only CASTs can use Traps."}
		return {"ok": true, "reason": ""}
	return {"ok": true, "reason": ""}


static func get_live_action_state(aid: String, player: PSZPlayer, in_city: bool = false, in_boss_room: bool = false) -> Dictionary:
	if aid.is_empty():
		return {"enabled": false, "reason": "empty", "msg": "", "qty": 0}
	if aid == "interact":
		return {"enabled": true, "reason": "", "msg": "", "qty": -1}

	var ch: PSZCharacterRecord = player.character if player != null else GameState.get_active_character()
	var db: PSZDataDB = GameState.db
	if aid in ["attack", "heavy", "photon_art"]:
		if in_city:
			return {"enabled": false, "reason": "city", "msg": "Cannot attack in Dairon City!", "qty": -1}
		return {"enabled": true, "reason": "", "msg": "", "qty": -1}

	if aid == "dodge":
		return {"enabled": true, "reason": "", "msg": "", "qty": -1}

	if aid == "photon_blast":
		if in_city:
			return {"enabled": false, "reason": "city", "msg": "Cannot unleash Photon Blast in Dairon City!", "qty": -1}
		if ch == null or not ch.mag_equipped:
			return {"enabled": false, "reason": "no_mag", "msg": "No Mag equipped!", "qty": -1}
		if ch.photon_gauge < 100.0:
			return {"enabled": false, "reason": "pb_low", "msg": "Photon Blast gauge below 100%!", "qty": -1}
		return {"enabled": true, "reason": "", "msg": "", "qty": -1}

	if aid.begins_with("tech_"):
		if ch == null or db == null:
			return {"enabled": false, "reason": "no_char", "msg": "No character loaded.", "qty": -1}
		var cap := db.get_class_max_tech_lv(ch.class_id, aid)
		var cls := db.get_class_info(ch.class_id)
		if cap <= 0 or not bool(cls.get("can_use_techs", true)):
			return {"enabled": false, "reason": "cast_class_blocked", "msg": "%s cannot cast Techniques!" % str(cls.get("name", "Unit")), "qty": -1}
		var base_lv := ch.get_tech_level(aid, db)
		if base_lv <= 0:
			var t := db.get_technique(aid)
			return {"enabled": false, "reason": "tech_unlearned", "msg": "%s not learned yet!" % str(t.get("name", aid)), "qty": -1}
		if in_city and not (aid in CITY_ALLOWED_TECHS):
			var t2 := db.get_technique(aid)
			return {"enabled": false, "reason": "city", "msg": "Cannot cast %s in Dairon City!" % str(t2.get("name", aid)), "qty": -1}
		var cost := get_tech_effective_pp_cost(aid, ch, db, false)
		var cur_pp := player.pp if player != null else ch.current_pp
		if cur_pp < cost:
			return {"enabled": false, "reason": "pp_insufficient", "msg": "Insufficient PP (%d/%d needed)!" % [cur_pp, cost], "qty": -1}
		return {"enabled": true, "reason": "", "msg": "", "qty": -1}

	if aid.begins_with("itm_"):
		var qty := ch.get_item_qty(aid) if ch != null else 0
		if aid.ends_with("_trap"):
			if ch == null or db == null or ch.get_race_index(db) != 2:
				return {"enabled": false, "reason": "non_cast_blocked", "msg": "Only CASTs can deploy Traps!", "qty": qty}
			if in_city:
				return {"enabled": false, "reason": "city", "msg": "Cannot deploy Traps in Dairon City!", "qty": qty}
		elif aid == "itm_telepipe":
			if in_city:
				return {"enabled": false, "reason": "city", "msg": "Already in Dairon City!", "qty": qty}
			if in_boss_room:
				return {"enabled": false, "reason": "boss_room", "msg": "Cannot use Telepipe inside a Boss Room!", "qty": qty}
		elif aid == "itm_trap_vision":
			if in_city:
				return {"enabled": false, "reason": "city", "msg": "No traps inside Dairon City!", "qty": qty}
		if qty <= 0:
			var it := db.get_consumable(aid) if db != null else {}
			return {"enabled": false, "reason": "qty_zero", "msg": "Out of %s!" % str(it.get("name", aid)), "qty": 0}
		return {"enabled": true, "reason": "", "msg": "", "qty": qty}

	return {"enabled": true, "reason": "", "msg": "", "qty": -1}
