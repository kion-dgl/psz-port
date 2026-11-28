extends Node
## Offline Quest & Story Progression Manager (1:1 from quest_counter_single.rel & ov012).
## Flow matches retail Phantasy Star Zero:
##   1. Accept an unlocked quest at the Guild Quest Counter -> stays in Dairon City ("accepted").
##   2. Walk to the Planetary Teleporter Gate in Main Gate (s00e_sa2) -> triggers quest intro VN (if any) & deploys ("in_progress").
##   3. Clear field rooms & boss -> marks quest "completed" (pending report) and returns to Dairon City.
##   4. Report at the Guild Quest Counter -> awards Meseta/EXP, sets area-clear flag (43..49), advances
##      story_progress to the next chapter, unlocks the next Story Quest + Area Free Field + Sub-Quests,
##      and updates Dairon City NPCs & dialogue!

signal quest_accepted(quest: Dictionary)
signal quest_updated(status_text: String)
signal quest_completed(quest: Dictionary, reward_meseta: int, reward_exp: int)
signal quest_reported(quest: Dictionary, reward_meseta: int, reward_exp: int)

const AREA_CLEAR_FLAGS: Dictionary = {
	"01": 43,
	"02": 44,
	"03": 45,
	"04": 46,
	"05": 47,
	"06": 48,
	"07": 49,
	"08": 49,
}

const FLAG_SEWER_UNLOCKED: int = 52  # Retail ROM FUN_02078a3c (bit 52, set by st04s_ev00 after Nicolas's manhole tip)
const FLAG_PARTY_KAI: int = 36           # Retail flag 36 (set by st02*_ev02)
const FLAG_PARTY_SARISA: int = 37        # Retail flag 37 (set by st02*_ev02, cleared by st05s_ev05, restored by st07*_ev05)
const FLAG_PARTY_OGI: int = 38           # Retail flag 38 (set by st04s_ev05 Paru clear, cleared by st06s_ev03)
const FLAG_PARTY_REVE: int = 39          # Retail flag 39 (set by st06s_ev03 Arca clear)
const FLAG_SARISA_OCTO_RESCUE: int = 140 # Stage event flag 140 (set by st03h_ev05: 1=Rescue Sarisa, 0=Hold)

const STORY_FLAG_LABELS: Dictionary = {
	36: "Kai Story Companion Active",
	37: "Sarisa Story Companion Active",
	38: "Ogi New Body Installed (Paru)",
	39: "Reve Story Ally Active (Arca)",
	40: "Shrine Ending Witnessed",
	41: "Campaign Finale Cleared",
	43: "Gurhacia Valley Cleared",
	44: "Ozette Wetlands Cleared",
	45: "Rioh Snowfield Cleared",
	46: "Makara Ruins Cleared",
	47: "Oblivion City Paru Cleared",
	48: "Arca Plant Cleared",
	49: "The Dark Shrine Cleared",
	52: "Sewer Manhole Unlocked (Nicolas)",
	140: "Octo Diablo: Rescued Sarisa",
}

const FLAG_AREA_NAMES: Dictionary = {
	43: "Gurhacia Valley",
	44: "Ozette Wetlands",
	45: "Rioh Snowfield",
	46: "Makara Ruins",
	47: "Paru",
	48: "Arca Plant",
	49: "The Dark Shrine",
}

var active_quest: Dictionary = {}
var quest_state: String = ""  # "", "accepted", "in_progress", "completed"
var rooms_cleared: int = 0
var enemies_defeated: int = 0
var boss_defeated: bool = false
var _pending_stage_arrival: Dictionary = {}


func accept_quest(quest_id: String) -> bool:
	var q := GameState.db.get_quest(quest_id)
	if q.is_empty():
		return false
	active_quest = q.duplicate(true)
	quest_state = "accepted"
	rooms_cleared = 0
	enemies_defeated = 0
	boss_defeated = false
	quest_accepted.emit(active_quest)
	return true


func has_active_quest() -> bool:
	return not active_quest.is_empty()


func has_accepted_quest() -> bool:
	return not active_quest.is_empty() and quest_state == "accepted"


func has_completed_quest() -> bool:
	return not active_quest.is_empty() and quest_state == "completed"


func begin_deployed_quest() -> void:
	if not active_quest.is_empty() and quest_state == "accepted":
		quest_state = "in_progress"


func reset_deployed_to_accepted() -> void:
	if not active_quest.is_empty() and quest_state == "in_progress":
		quest_state = "accepted"
		rooms_cleared = 0
		enemies_defeated = 0
		boss_defeated = false
	clear_stage_arrival_event()


func abandon_quest() -> void:
	active_quest = {}
	quest_state = ""
	rooms_cleared = 0
	enemies_defeated = 0
	boss_defeated = false
	clear_stage_arrival_event()


func queue_stage_arrival_event(quest_id: String, script_key: String, title: String = "") -> void:
	## Queues a VN script to auto-play when entering the chained stage (e.g. Ch.5 -> Ch.6 st06s_ev00 on Moon arrival).
	_pending_stage_arrival = {
		"quest_id": quest_id,
		"script": script_key,
		"title": title,
	}


func consume_stage_arrival_event(quest_id: String = "") -> Dictionary:
	if _pending_stage_arrival.is_empty():
		return {}
	var expected_qid := str(_pending_stage_arrival.get("quest_id", ""))
	if not quest_id.is_empty() and not expected_qid.is_empty() and expected_qid != quest_id:
		return {}
	var ev := _pending_stage_arrival.duplicate(true)
	_pending_stage_arrival.clear()
	return ev


func clear_stage_arrival_event() -> void:
	_pending_stage_arrival.clear()


func force_complete_active_quest() -> void:
	## Ensures an active quest is marked completed before seamless story-chain reporting.
	if active_quest.is_empty() or quest_state == "completed":
		return
	boss_defeated = true
	rooms_cleared = maxi(rooms_cleared, int(active_quest.get("target_rooms", 3)))
	quest_state = "completed"


func notify_enemy_killed(is_boss: bool) -> void:
	if active_quest.is_empty() or quest_state == "completed":
		return
	enemies_defeated += 1
	if is_boss:
		boss_defeated = true
	quest_updated.emit(get_objective_text())
	_check_completion()


func notify_room_cleared() -> void:
	if active_quest.is_empty() or quest_state == "completed":
		return
	rooms_cleared += 1
	quest_updated.emit(get_objective_text())
	_check_completion()


func get_quest_reward_meseta(quest: Dictionary) -> int:
	var rbd: Dictionary = quest.get("rewards_by_diff", {})
	if not rbd.is_empty():
		var dkey := "normal"
		match GameState.selected_difficulty:
			"Hard": dkey = "hard"
			"Super Hard": dkey = "super_hard"
		var row: Dictionary = rbd.get(dkey, rbd.get("normal", {}))
		if row.has("meseta"):
			return int(row["meseta"])
	return int(quest.get("reward_meseta", 500))


# Exact Retail ROM FUN_020320c8 Story-Quest stat scaling ratios extracted from quest_0030*.rel:
#   { "normal": {hp, atp, dfp}, "boss": {hp, atp, dfp} }
const STORY_QUEST_ROM_SCALES: Dictionary = {
	"quest_0030100": {"normal": {"hp": 0.50, "atp": 0.60, "dfp": 0.50}, "boss": {"hp": 0.70, "atp": 0.70, "dfp": 0.80}},
	"quest_0030101": {"normal": {"hp": 0.60, "atp": 0.60, "dfp": 0.50}, "boss": {"hp": 0.70, "atp": 0.70, "dfp": 0.90}},
	"quest_0030102": {"normal": {"hp": 0.55, "atp": 0.65, "dfp": 0.50}, "boss": {"hp": 0.55, "atp": 0.65, "dfp": 0.50}},
	"quest_0030200": {"normal": {"hp": 0.80, "atp": 0.85, "dfp": 0.90}, "boss": {"hp": 0.80, "atp": 0.85, "dfp": 0.90}},
	"quest_0030201": {"normal": {"hp": 0.80, "atp": 0.85, "dfp": 0.90}, "boss": {"hp": 0.80, "atp": 0.85, "dfp": 0.90}},
	"quest_0030202": {"normal": {"hp": 0.80, "atp": 1.00, "dfp": 1.00}, "boss": {"hp": 0.80, "atp": 1.00, "dfp": 1.00}},
	"quest_0030300": {"normal": {"hp": 0.95, "atp": 0.90, "dfp": 0.95}, "boss": {"hp": 0.95, "atp": 0.90, "dfp": 0.95}},
	"quest_0030301": {"normal": {"hp": 0.95, "atp": 0.90, "dfp": 0.95}, "boss": {"hp": 0.95, "atp": 0.90, "dfp": 0.95}},
	"quest_0030302": {"normal": {"hp": 0.95, "atp": 0.90, "dfp": 0.95}, "boss": {"hp": 0.95, "atp": 0.90, "dfp": 0.95}},
	"quest_0030400": {"normal": {"hp": 0.90, "atp": 0.82, "dfp": 1.00}, "boss": {"hp": 0.90, "atp": 0.82, "dfp": 1.00}},
	"quest_0030500": {"normal": {"hp": 0.90, "atp": 0.85, "dfp": 1.00}, "boss": {"hp": 0.90, "atp": 0.85, "dfp": 1.00}},
	"quest_0030600": {"normal": {"hp": 0.85, "atp": 0.90, "dfp": 1.00}, "boss": {"hp": 0.85, "atp": 0.90, "dfp": 1.00}},
	"quest_0030700": {"normal": {"hp": 0.90, "atp": 0.90, "dfp": 1.00}, "boss": {"hp": 0.90, "atp": 0.90, "dfp": 1.00}},
}


func get_active_quest_stat_scale(is_boss: bool) -> Dictionary:
	var fallback := {"hp": 1.0, "atp": 1.0, "dfp": 1.0}
	if GameState.is_multi_play() or GameState.selected_difficulty.to_lower() != "normal":
		return fallback
	if active_quest.is_empty():
		return fallback
	if str(active_quest.get("category", "")) != "story":
		return fallback
	var qid := str(active_quest.get("id", ""))
	if STORY_QUEST_ROM_SCALES.has(qid):
		var entry: Dictionary = STORY_QUEST_ROM_SCALES[qid]
		return (entry.get("boss" if is_boss else "normal", fallback) as Dictionary).duplicate()
	return {"hp": 0.75, "atp": 0.72, "dfp": 1.0}


func _check_completion() -> void:
	if active_quest.is_empty() or quest_state == "completed":
		return
	var target_rooms := int(active_quest.get("target_rooms", 3))
	var needs_boss := bool(active_quest.get("has_boss", false))
	var done := (rooms_cleared >= target_rooms) and (not needs_boss or boss_defeated)
	if done:
		quest_state = "completed"
		var rm := get_quest_reward_meseta(active_quest)
		var re := int(active_quest.get("reward_exp", 200))
		quest_completed.emit(active_quest.duplicate(true), rm, re)


func report_completed_quest() -> Dictionary:
	if not has_completed_quest():
		return {}
	var finished := active_quest.duplicate(true)
	var rm := get_quest_reward_meseta(finished)
	var re := int(finished.get("reward_exp", 200))
	var ch := GameState.get_active_character()
	if ch != null:
		ch.meseta += rm
		ch.add_exp(re, GameState.db)
		var qid := str(finished.get("id", ""))
		if not qid.is_empty() and not ch.cleared_quests.has(qid):
			ch.cleared_quests.append(qid)
		var gflag := int(finished.get("grant_flag", 0))
		if gflag > 0:
			ch.set_flag(gflag, 1)
		var next_p := int(finished.get("next_progress", 0))
		if next_p > ch.story_progress:
			ch.story_progress = next_p
			ch.story_chapter = maxi(ch.story_chapter, clampi(next_p / 1000 - 1, 0, 7))
		GameState.save_characters()
	active_quest = {}
	quest_state = ""
	rooms_cleared = 0
	enemies_defeated = 0
	boss_defeated = false
	quest_reported.emit(finished, rm, re)
	return finished


# ==============================================================================
# 1:1 RETAIL PROGRESSION GATING (Visible Catalog + Strict Story Unlock Order)
# ==============================================================================

func get_story_chain_for_race(race_idx: int) -> Array[String]:
	match race_idx:
		1:  # Newman
			return ["quest_0030101", "quest_0030201", "quest_0030301", "quest_0030400", "quest_0030500", "quest_0030600", "quest_0030700"]
		2:  # CAST
			return ["quest_0030102", "quest_0030202", "quest_0030302", "quest_0030400", "quest_0030500", "quest_0030600", "quest_0030700"]
		_:  # Human
			return ["quest_0030100", "quest_0030200", "quest_0030300", "quest_0030400", "quest_0030500", "quest_0030600", "quest_0030700"]


func get_quest_status(quest: Dictionary, ch: PSZCharacterRecord) -> Dictionary:
	var qid := str(quest.get("id", ""))
	var cat := str(quest.get("category", "free"))
	var cleared := ch != null and ch.cleared_quests.has(qid)
	if ch == null:
		return {"unlocked": false, "cleared": false, "reason": "No active character"}

	var race_idx := ch.get_race_index(GameState.db)
	var prog := ch.get_effective_progress(GameState.db)

	if cat == "story":
		var rf := int(quest.get("race_filter", -1))
		if rf >= 0 and rf != race_idx:
			if prog >= 8000:
				return {"unlocked": true, "cleared": cleared, "reason": "Post-game bonus route"}
			var rnames := ["Human", "Newman", "CAST"]
			return {"unlocked": false, "cleared": cleared, "reason": "Locked (%s Route — unlocks after Story Clear)" % rnames[clampi(rf, 0, 2)]}
		var chain := get_story_chain_for_race(race_idx)
		var pos := chain.find(qid)
		if pos == 0:
			# Exact 1:1 racial Chapter 1 unlock gate from quest_counter_single.rel:
			#   Human (1004): must meet Kai in Main Gate & visit Mayor Dairon's Office first!
			#   Newman (1102) / CAST (1202): must walk into Main Gate with Sarisa first!
			var req_p := int(quest.get("min_progress", 1004))
			if prog < req_p and not cleared:
				if race_idx == 0:
					if prog < 1002:
						return {"unlocked": false, "cleared": false, "reason": "Walk into Main Gate to meet Kai first"}
					return {"unlocked": false, "cleared": false, "reason": "Visit Mayor Dairon's Office (East of Main Gate) first"}
				return {"unlocked": false, "cleared": false, "reason": "Enter Main Gate with Sarisa first"}
			return {"unlocked": true, "cleared": cleared, "reason": "✓ Cleared" if cleared else "✓ Current Story Quest"}
		var prev_id := chain[pos - 1]
		var prev_done := ch.cleared_quests.has(prev_id) or prog >= int(quest.get("chapter", 1)) * 1000
		if not prev_done:
			var prev_q := GameState.db.get_quest(prev_id)
			var prev_title := str(prev_q.get("title", "Previous Chapter"))
			return {"unlocked": false, "cleared": false, "reason": "Requires: Ch.%d — %s" % [pos, prev_title]}
		# Enforce authentic Mayor Dairon briefing gate (Ch.2..Ch.5) from quest_counter_single.rel & npc20.zbb!
		var req_p := int(quest.get("min_progress", 0))
		if req_p > 0 and prog < req_p and not cleared:
			return {"unlocked": false, "cleared": false, "reason": "Visit Mayor Dairon's Office (NE Door in Main Gate) for Ch.%d briefing" % int(quest.get("chapter", 2))}
		return {"unlocked": true, "cleared": cleared, "reason": "✓ Cleared" if cleared else "✓ Current Story Quest"}

	# Multi-Play Lobby Mode: Free Field Dives & Eternal Tower are open right away!
	if GameState.is_multi_play():
		if cat == "free" or qid == "quest_0021100":
			return {"unlocked": true, "cleared": cleared, "reason": "✓ Cleared" if cleared else "✓ Multi-Play Open"}

	# Free Field Dives (10100..10700) & Sub-Quests (20100..21500)
	var min_p := int(quest.get("min_progress", 0))
	var req_flag := int(quest.get("req_flag", 0))
	if min_p > 0 and prog < min_p:
		var req_ch := min_p / 1000
		if req_ch >= 8:
			return {"unlocked": false, "cleared": cleared, "reason": "Requires: Clear Main Story (Ch.7)"}
		return {"unlocked": false, "cleared": cleared, "reason": "Requires: Reach Story Chapter %d" % req_ch}
	if req_flag > 0 and ch.get_flag(req_flag) <= 0:
		var aname := str(FLAG_AREA_NAMES.get(req_flag, "Story Area"))
		return {"unlocked": false, "cleared": cleared, "reason": "Requires: Clear %s Story Quest" % aname}
	return {"unlocked": true, "cleared": cleared, "reason": "✓ Cleared" if cleared else "✓ Available"}


func is_area_unlocked(area_code: String, ch: PSZCharacterRecord) -> bool:
	if ch == null:
		return false
	if area_code == "08":
		return ch.get_effective_progress(GameState.db) >= 8000
	var fl := int(AREA_CLEAR_FLAGS.get(area_code, 0))
	return fl > 0 and ch.get_flag(fl) > 0


func is_sewer_unlocked(ch: PSZCharacterRecord) -> bool:
	if ch == null:
		return false
	# 1:1 ROM FUN_02078a3c: Story Flag 52 (set by st04s_ev00 after Nicolas gives his tip about the manhole).
	# Also allow effective progress >= 4001 so existing saves that skipped st04s_ev00 before this fix still unlock.
	return ch.get_flag(FLAG_SEWER_UNLOCKED) > 0 or ch.get_effective_progress(GameState.db) >= 4001


func has_ogi_head(ch: PSZCharacterRecord) -> bool:
	if ch == null:
		return false
	if has_ogi_body(ch):
		return true
	var prog := ch.get_effective_progress(GameState.db)
	var r := ch.get_race_index(GameState.db)
	if prog >= 4000:
		return true
	if ch.cleared_quests.has("quest_0030300") or ch.cleared_quests.has("quest_0030301") or ch.cleared_quests.has("quest_0030302"):
		return true
	return (r == 0 and prog >= 3005) or (r == 1 and prog >= 3105) or (r == 2 and prog >= 3204)


func has_ogi_body(ch: PSZCharacterRecord) -> bool:
	if ch == null:
		return false
	return ch.get_flag(FLAG_PARTY_OGI) > 0 or ch.cleared_quests.has("quest_0030400") or ch.get_effective_progress(GameState.db) >= 4006


func get_ogi_status(ch: PSZCharacterRecord) -> String:
	if ch == null:
		return "not_met"
	if not has_ogi_body(ch):
		return "head_only" if has_ogi_head(ch) else "not_met"
	var prog := ch.get_effective_progress(GameState.db)
	if prog >= 6004 and prog < 8000 and ch.get_flag(FLAG_PARTY_OGI) == 0 and ch.cleared_quests.has("quest_0030600"):
		return "recovering"
	return "full_body"


func is_ogi_in_city(ch: PSZCharacterRecord) -> bool:
	# Ogi only appears standing in full body in Dairon City Plaza after receiving his new body in Ch.4 Paru!
	return get_ogi_status(ch) == "full_body"


func get_sarisa_status(ch: PSZCharacterRecord) -> String:
	if ch == null:
		return "not_joined"
	var prog := ch.get_effective_progress(GameState.db)
	var ch1_done := ch.cleared_quests.has("quest_0030100") or ch.cleared_quests.has("quest_0030101") or ch.cleared_quests.has("quest_0030102")
	if prog < 2000 and not ch1_done and ch.get_flag(FLAG_PARTY_SARISA) <= 0:
		return "not_joined"
	if prog >= 5006 and prog < 8000 and ch.get_flag(FLAG_PARTY_SARISA) <= 0 and (ch.cleared_quests.has("quest_0030500") or prog >= 6000):
		return "away_moon"
	return "in_city"


func is_sarisa_in_city(ch: PSZCharacterRecord) -> bool:
	return get_sarisa_status(ch) == "in_city"


func is_reve_in_city(ch: PSZCharacterRecord) -> bool:
	if ch == null:
		return false
	return ch.get_flag(FLAG_PARTY_REVE) > 0 or ch.cleared_quests.has("quest_0030600") or ch.get_effective_progress(GameState.db) >= 6004


func is_ana_in_city(ch: PSZCharacterRecord) -> bool:
	return ch != null and ch.get_effective_progress(GameState.db) >= 8000


func get_event_state_snapshot(ch: PSZCharacterRecord) -> Dictionary:
	GameState.db.ensure_loaded()
	if ch == null:
		return {
			"story_progress": 1000,
			"effective_progress": 1000,
			"chapter": 1,
			"race_name": "Human",
			"pending_briefing": {},
			"city_objective": "",
			"chapter_nodes": [],
			"party_states": [],
			"area_clears": [],
			"story_flags": [],
			"cleared_quests": [],
			"summary_bar": "No character loaded",
		}

	var race_idx := ch.get_race_index(GameState.db)
	var race_names: Array[String] = ["Human", "Newman", "CAST"]
	var race_name: String = race_names[clampi(race_idx, 0, 2)]
	var prog := ch.get_effective_progress(GameState.db)
	var chap := clampi(prog / 1000, 1, 8)
	var chain := get_story_chain_for_race(race_idx)
	var pending_b := get_pending_mayor_briefing(ch)
	var city_obj := get_city_story_objective(ch)

	# 1. Visual 8-node Campaign Timeline (Ch.1 .. Ch.7 + Post-Game)
	var chapter_nodes: Array = []
	for i in range(chain.size()):
		var qid := chain[i]
		var q := GameState.db.get_quest(qid)
		var st := get_quest_status(q, ch)
		var is_done := bool(st.get("cleared", false))
		var is_unl := bool(st.get("unlocked", false))
		var qtitle := str(q.get("title", qid))
		var status_str := "done" if is_done else ("active" if is_unl or chap == (i + 1) else "locked")
		chapter_nodes.append({
			"num": i + 1,
			"short_label": "Ch.%d" % (i + 1),
			"title": qtitle,
			"status": status_str,
			"quest_id": qid,
		})
	chapter_nodes.append({
		"num": 8,
		"short_label": "END",
		"title": "Post-Game & Eternal Tower",
		"status": "done" if prog >= 8000 else "locked",
		"quest_id": "",
	})

	# 2. Party, NPC & Town World State Matrix
	var kai_active := prog >= (1002 + race_idx * 100) or ch.get_flag(FLAG_PARTY_KAI) > 0
	var sarisa_st := get_sarisa_status(ch)
	var sarisa_badge := "IN PLAZA"
	var sarisa_kind := "active"
	var sarisa_det := "Available in Dairon City Plaza & story parties (Ch.2+)."
	if sarisa_st == "away_moon":
		sarisa_badge = "AWAY (MOON)"
		sarisa_kind = "away"
		sarisa_det = "Taken to the Moon during Ch.5 Makara Ruins (st05s_ev05) until Ch.7 finale."
	elif sarisa_st == "not_joined":
		sarisa_badge = "CH.1 INTRO"
		sarisa_kind = "locked"
		sarisa_det = "Clear Chapter 1 to welcome Sarisa into Dairon City Plaza."

	var ogi_st := get_ogi_status(ch)
	var ogi_badge := "NOT MET"
	var ogi_kind := "locked"
	var ogi_det := "Meet Ogi during Chapter 3 (Clockworks) before he joins."
	var ogi_short := "Not Met"
	if ogi_st == "full_body":
		ogi_badge = "FULL BODY"
		ogi_kind = "active"
		ogi_det = "Rebuilt and joined after clearing Ch.4 Paru (st04s_ev05 / Flag 38 / prog >= 4006). Stands in Dairon City Plaza."
		ogi_short = "Full Body"
	elif ogi_st == "head_only":
		ogi_badge = "HEAD ONLY"
		ogi_kind = "partial"
		ogi_det = "Recovered as head only in Ch.3 — NOT spawned in Dairon Plaza until Ch.4 Paru is cleared (Flag 38 / prog >= 4006)."
		ogi_short = "Head Only"
	elif ogi_st == "recovering":
		ogi_badge = "RECOVERING"
		ogi_kind = "away"
		ogi_det = "Chassis heavily damaged after Ch.6 Arca Plant (st06s_ev03); recovering for Ch.7."
		ogi_short = "Recovering"

	var reve_in := is_reve_in_city(ch)
	var ana_in := is_ana_in_city(ch)
	var sewer_open := is_sewer_unlocked(ch)

	var party_states: Array = [
		{
			"id": "kai",
			"name": "Kai",
			"badge": "IN PARTY" if kai_active else "MAIN GATE",
			"status_kind": "active" if kai_active else "partial",
			"in_city": kai_active,
			"detail": "Active teammate in story expeditions (Human Ch.1 start / all routes Ch.2+)." if kai_active else "Waiting ahead in Main Gate (Human Ch.1).",
		},
		{
			"id": "sarisa",
			"name": "Sarisa",
			"badge": sarisa_badge,
			"status_kind": sarisa_kind,
			"in_city": sarisa_st == "in_city",
			"detail": sarisa_det,
		},
		{
			"id": "ogi",
			"name": "Ogi",
			"badge": ogi_badge,
			"status_kind": ogi_kind,
			"in_city": ogi_st == "full_body",
			"detail": ogi_det,
		},
		{
			"id": "reve",
			"name": "Reve",
			"badge": "ALLY (CH.6+)" if reve_in else "RIVAL / UNMET",
			"status_kind": "active" if reve_in else "locked",
			"in_city": reve_in,
			"detail": "Joins your party after clearing Ch.6 Arca Plant (Flag 39 / prog >= 6004)." if reve_in else "Uncovered later in the campaign (Ch.6 Arca Plant).",
		},
		{
			"id": "ana",
			"name": "Ana",
			"badge": "MAIN GATE" if ana_in else "LOCKED (CH.8)",
			"status_kind": "active" if ana_in else "locked",
			"in_city": ana_in,
			"detail": "Standing on the East side of Main Gate (s00e_sa2) after clearing Ch.7 (prog >= 8000)." if ana_in else "Appears in Main Gate only after clearing Chapter 7 (prog >= 8000).",
		},
		{
			"id": "sewer",
			"name": "Underground Sewer",
			"badge": "UNLOCKED" if sewer_open else "LOCKED",
			"status_kind": "active" if sewer_open else "locked",
			"in_city": sewer_open,
			"detail": "SW Main Plaza manhole open (Flag 52 set by Nicolas in st04s_ev00)." if sewer_open else "Hidden until Nicolas's manhole tip in Mayor Dairon's Office (start of Ch.4).",
		},
	]

	# 3. Planetary Area Clear Flags (43..49) + Eternal Tower
	var area_clears: Array = []
	for ac in ["01", "02", "03", "04", "05", "06", "07"]:
		var fl := int(AREA_CLEAR_FLAGS[ac])
		var short_names := {
			"01": "Gurhacia",
			"02": "Ozette",
			"03": "Rioh",
			"04": "Makara",
			"05": "Paru",
			"06": "Arca",
			"07": "Shrine",
		}
		area_clears.append({
			"code": ac,
			"name": str(short_names[ac]),
			"flag_id": fl,
			"cleared": ch.get_flag(fl) > 0,
		})
	area_clears.append({
		"code": "08",
		"name": "Tower",
		"flag_id": 8000,
		"cleared": prog >= 8000,
	})

	# 4. Canonical + Active Story Flags
	var story_flags: Array = []
	var seen_fkeys := {}
	var sorted_ids := STORY_FLAG_LABELS.keys()
	sorted_ids.sort()
	for fid in sorted_ids:
		var k := str(fid)
		seen_fkeys[k] = true
		var val := ch.get_flag(int(fid))
		story_flags.append({
			"key": "Flag %s" % k,
			"label": str(STORY_FLAG_LABELS[fid]),
			"value": val,
			"is_set": val > 0,
		})
	var extra_keys := []
	for fk in ch.story_flags.keys():
		var ks := str(fk)
		if ks.begins_with("pt_") or seen_fkeys.has(ks):
			continue
		extra_keys.append(ks)
	extra_keys.sort()
	for ks in extra_keys:
		var val := int(ch.story_flags[ks])
		story_flags.append({
			"key": "Flag %s" % ks,
			"label": "Custom / Script Flag %s" % ks,
			"value": val,
			"is_set": val > 0,
		})

	var summary_bar := "Prog %d (Ch.%d)  |  Ogi: %s  |  Sewer: %s" % [
		prog, chap, ogi_short, "Open" if sewer_open else "Locked",
	]

	return {
		"story_progress": ch.story_progress,
		"effective_progress": prog,
		"chapter": chap,
		"race_name": race_name,
		"pending_briefing": pending_b,
		"city_objective": city_obj,
		"chapter_nodes": chapter_nodes,
		"party_states": party_states,
		"area_clears": area_clears,
		"story_flags": story_flags,
		"cleared_quests": ch.cleared_quests.duplicate(),
		"summary_bar": summary_bar,
	}


func get_pending_mayor_briefing(ch: PSZCharacterRecord) -> Dictionary:
	if ch == null:
		return {}
	GameState.db.ensure_loaded()
	var race_idx := ch.get_race_index(GameState.db)
	var prog := ch.get_effective_progress(GameState.db)
	var chain := get_story_chain_for_race(race_idx)
	if race_idx == 0 and prog >= 1002 and prog < 1004 and not ch.cleared_quests.has("quest_0030100"):
		return {
			"chapter": 1,
			"quest_id": "story_mayor_ch1",
			"quest_title": "The Valley King",
			"script": "st01h_ev03" if prog == 1003 else "st01h_ev02",
		}
	for pos in range(1, chain.size()):
		var qid := chain[pos]
		var q := GameState.db.get_quest(qid)
		var qchap := int(q.get("chapter", pos + 1))
		if ch.cleared_quests.has(qid) or prog >= (qchap + 1) * 1000:
			continue
		var prev_id := chain[pos - 1]
		var prev_done := ch.cleared_quests.has(prev_id) or prog >= qchap * 1000
		var req_p := int(q.get("min_progress", 0))
		if prev_done and req_p > 0 and prog < req_p:
			var sk := "npc20"
			match qchap:
				2:
					if race_idx == 0:
						sk = "st02h_ev03" if prog == 2003 else "st02h_ev02"
					elif race_idx == 1:
						sk = "st02n_ev03" if prog == 2103 else "st02n_ev02"
					else:
						sk = "st02c_ev03" if prog == 2203 else "st02c_ev02"
				3:
					if race_idx == 0:
						sk = "st03h_ev02" if prog == 3002 else "st03h_ev01"
					elif race_idx == 1:
						sk = "st03n_ev02" if prog == 3102 else "st03n_ev01"
					else:
						sk = "st03c_ev01" if prog == 3201 else "st03c_ev00"
				4:
					sk = "st04s_ev00"
				5:
					sk = "st05s_ev00"
			return {
				"chapter": qchap,
				"quest_id": qid,
				"quest_title": str(q.get("title", qid)),
				"script": sk,
			}
		break
	return {}


func get_city_story_objective(ch: PSZCharacterRecord) -> String:
	if ch == null:
		return ""
	var r := ch.get_race_index(GameState.db)
	var prog := ch.get_effective_progress(GameState.db)
	if r == 0:
		if prog < 1002:
			return "HEAD NORTH TO MAIN GATE"
		if prog < 1004:
			return "VISIT MAYOR DAIRON'S OFFICE"
		if not ch.cleared_quests.has("quest_0030100"):
			return "ACCEPT CH.1 AT GUILD COUNTER"
	elif r == 1:
		if prog < 1102:
			return "HEAD NORTH TO MAIN GATE WITH SARISA"
		if not ch.cleared_quests.has("quest_0030101"):
			return "ACCEPT CH.1 AT GUILD COUNTER"
	elif r == 2:
		if prog < 1202:
			return "HEAD NORTH TO MAIN GATE WITH SARISA"
		if not ch.cleared_quests.has("quest_0030102"):
			return "ACCEPT CH.1 AT GUILD COUNTER"
	var pending_b := get_pending_mayor_briefing(ch)
	if not pending_b.is_empty():
		return "VISIT MAYOR DAIRON'S OFFICE (CH.%d BRIEFING)" % int(pending_b["chapter"])
	var chain := get_story_chain_for_race(r)
	for qid in chain:
		if not ch.cleared_quests.has(qid) and prog < 8000:
			return "ACCEPT NEXT STORY QUEST AT GUILD COUNTER"
	return ""


func get_objective_text() -> String:
	if active_quest.is_empty():
		return ""
	var title := str(active_quest.get("title", "Mission"))
	if quest_state == "accepted":
		return "%s — Enter Teleporter Room (North Gate)!" % title
	if quest_state == "completed":
		return "%s — COMPLETE! Report at Guild Counter!" % title
	var target_rooms := int(active_quest.get("target_rooms", 3))
	var needs_boss := bool(active_quest.get("has_boss", false))
	if rooms_cleared < target_rooms:
		return "%s — Clear Blocks (%d/%d)" % [title, rooms_cleared, target_rooms]
	if needs_boss and not boss_defeated:
		return "%s — Defeat Area Boss!" % title
	return "%s — Enter the Telepipe!" % title


# ==============================================================================
# MAIN STORY CAMPAIGN TRACKER & ACTIVITY LOG / COMPLETION STAMPS
# ==============================================================================

func get_story_tracker(ch: PSZCharacterRecord) -> Dictionary:
	GameState.db.ensure_loaded()
	if ch == null:
		return {
			"chapter": 1,
			"chapters_done": 0,
			"chapters_total": 7,
			"done_count": 0,
			"total_count": 7,
			"pct": 0.0,
			"next_objective": "Create a character in Single Play",
			"next_detail": "Start Story / Single Play from Mode Select and create a save slot.",
			"next_id": "",
			"steps": [],
		}

	var race_idx := ch.get_race_index(GameState.db)
	var race_names: Array[String] = ["Human", "Newman", "CAST"]
	var race_name: String = race_names[clampi(race_idx, 0, 2)]
	var prog := ch.get_effective_progress(GameState.db)
	var chap := clampi(prog / 1000, 1, 8)
	var chain := get_story_chain_for_race(race_idx)

	var intro_done := prog >= (1001 + race_idx * 100)
	var gate_done := prog >= (1002 + race_idx * 100)
	var steps: Array = [
		{
			"id": "story_intro",
			"label": "%s Opening Cutscene" % race_name,
			"detail": "Watch the %s opening sequence in Dairon City Plaza." % race_name,
			"done": intro_done,
			"unlocked": true,
			"is_chapter": false,
		},
		{
			"id": "story_gate",
			"label": "Enter Main Gate & Hunters' Guild",
			"detail": "Walk through the North Gate in Main Plaza to enter Main Gate (s00e_sa2).",
			"done": gate_done,
			"unlocked": intro_done,
			"is_chapter": false,
		},
	]
	if race_idx == 0:
		steps.append({
			"id": "story_mayor_ch1",
			"label": "Visit Mayor Dairon's Office (Ch.1 Briefing)",
			"detail": "Enter the NE corridor in Main Gate (s00e_sa2) to receive your Chapter 1 briefing from Mayor Dairon.",
			"done": prog >= 1004,
			"unlocked": gate_done,
			"is_chapter": false,
		})

	var chapters_done := 0
	for i in range(chain.size()):
		var qid := chain[i]
		var q := GameState.db.get_quest(qid)
		var st := get_quest_status(q, ch)
		var qtitle := str(q.get("title", qid))
		var is_done := bool(st.get("cleared", false))
		var is_unl := bool(st.get("unlocked", false))
		if is_done:
			chapters_done += 1
		var detail := ("Chapter %d complete!" % (i + 1)) if is_done else (
			("Accept '%s' at the Guild Quest Counter in Main Gate, then deploy via the Teleporter Room (s00e_sa3)." % qtitle) if is_unl else str(st.get("reason", "Locked"))
		)
		steps.append({
			"id": qid,
			"label": "Ch.%d — %s" % [i + 1, qtitle],
			"detail": detail,
			"done": is_done,
			"unlocked": is_unl,
			"is_chapter": true,
		})

	var done_count := 0
	var total_count := steps.size()
	var first_open: Dictionary = {}
	var first_undone: Dictionary = {}
	for it in steps:
		if bool(it["done"]):
			done_count += 1
		else:
			if first_undone.is_empty():
				first_undone = it
			if bool(it["unlocked"]) and first_open.is_empty():
				first_open = it

	var pending_b := get_pending_mayor_briefing(ch)
	var next_obj := ""
	var next_det := ""
	var next_id := ""
	if has_completed_quest():
		var qt := str(active_quest.get("title", "Quest"))
		next_obj = "Report '%s' at Guild Counter" % qt
		next_det = "Speak to the Guild Quest Counter clerk in Main Gate (s00e_sa2) to claim rewards and advance the story."
		next_id = str(active_quest.get("id", ""))
	elif has_accepted_quest():
		var qt := str(active_quest.get("title", "Quest"))
		next_obj = "Deploy on '%s' in Teleporter Room" % qt
		next_det = "Walk straight north through Main Gate into the Teleporter Room (s00e_sa3) and interact with the Teleporter Pad."
		next_id = str(active_quest.get("id", ""))
	elif has_active_quest():
		next_obj = get_objective_text()
		next_det = "Complete the active mission rooms and boss, then enter the Telepipe."
		next_id = str(active_quest.get("id", ""))
	elif not pending_b.is_empty():
		var bch := int(pending_b["chapter"])
		var btitle := str(pending_b["quest_title"])
		if GameState.is_multi_play():
			next_obj = "Visit Mayor Dairon's Office (Ch.%d Briefing — Single Play)" % bch
			next_det = "Switch to Single Play and walk into the NE corridor of Main Gate (s00e_sa2) for Mayor Dairon's Chapter %d briefing to unlock '%s'." % [bch, btitle]
		else:
			next_obj = "Visit Mayor Dairon's Office (Ch.%d Briefing)" % bch
			if bch == 4:
				next_det = "Walk into the NE corridor of Main Gate (s00e_sa2) for Mayor Dairon's Chapter 4 briefing (and Nicolas's tip about town)."
			else:
				next_det = "Walk into the NE corridor of Main Gate (s00e_sa2) to hear Mayor Dairon's Chapter %d briefing and unlock '%s'." % [bch, btitle]
		next_id = str(pending_b["quest_id"])
	elif not first_open.is_empty():
		next_obj = str(first_open["label"])
		next_det = str(first_open["detail"])
		next_id = str(first_open["id"])
	elif not first_undone.is_empty():
		next_obj = str(first_undone["label"])
		next_det = str(first_undone["detail"])
		next_id = str(first_undone["id"])
	else:
		next_obj = "Main Story Complete!"
		next_det = "All 7 chapters cleared! Speak with Ana in Main Gate, challenge the Eternal Tower, or fill out your Achievements Stamp Notebook."

	for it in steps:
		it["is_next"] = (not next_id.is_empty() and str(it["id"]) == next_id)

	var pct := (float(done_count) / float(maxi(1, total_count))) * 100.0
	return {
		"chapter": chap,
		"chapters_done": chapters_done,
		"chapters_total": chain.size(),
		"done_count": done_count,
		"total_count": total_count,
		"pct": pct,
		"next_objective": next_obj,
		"next_detail": next_det,
		"next_id": next_id,
		"steps": steps,
	}


func get_activity_log(ch: PSZCharacterRecord) -> Dictionary:
	GameState.db.ensure_loaded()
	if ch == null:
		return {
			"done_count": 0,
			"total_count": 0,
			"pct": 0.0,
			"next_stamp": "",
			"next_hint": "Create a character save slot to start earning Completion Stamps.",
			"categories": [],
			"stamps": [],
		}

	var race_idx := ch.get_race_index(GameState.db)
	var race_names: Array[String] = ["Human", "Newman", "CAST"]
	var prog := ch.get_effective_progress(GameState.db)
	var flags := ch.story_flags
	var gate_done := prog >= (1002 + race_idx * 100) or int(flags.get("pt_s00e_sa2", 0)) > 0
	var sewer_unlocked := is_sewer_unlocked(ch)

	# 1. Side Quests & Eternal Tower
	var side_stamps: Array = []
	for q in GameState.db.quests_list:
		if str(q.get("category", "")) != "sub":
			continue
		var qid := str(q.get("id", ""))
		var qtitle := str(q.get("title", qid))
		var st := get_quest_status(q, ch)
		var is_done := bool(st.get("cleared", false))
		var is_unl := bool(st.get("unlocked", false))
		var desc := str(q.get("description", "")).strip_edges()
		var hint := ""
		if is_done:
			hint = "Stamped! Side mission cleared."
		elif is_unl:
			hint = ("%s — Accept at Guild Quest Counter (Sub-Quests tab) in Main Gate." % desc) if not desc.is_empty() else "Accept at Guild Quest Counter (Sub-Quests tab) in Main Gate."
		else:
			hint = "Locked — %s." % str(st.get("reason", "Advance Main Story"))
		side_stamps.append({
			"id": qid,
			"category": "Side Quests",
			"title": qtitle,
			"hint": hint,
			"done": is_done,
			"unlocked": is_unl,
		})

	# 2. Planetary Free Fields
	var free_stamps: Array = []
	for q in GameState.db.quests_list:
		if str(q.get("category", "")) != "free":
			continue
		var qid := str(q.get("id", ""))
		var qtitle := str(q.get("title", qid))
		var st := get_quest_status(q, ch)
		var is_done := bool(st.get("cleared", false))
		var is_unl := bool(st.get("unlocked", false))
		var hint := ""
		if is_done:
			hint = "Stamped! Free Field dive completed."
		elif is_unl:
			hint = "Accept '%s' at the Guild Quest Counter (Free Field tab) or deploy via the Planetary Teleporter." % qtitle
		else:
			hint = "Locked — %s." % str(st.get("reason", "Clear Story Quest"))
		free_stamps.append({
			"id": qid,
			"category": "Free Fields",
			"title": qtitle,
			"hint": hint,
			"done": is_done,
			"unlocked": is_unl,
		})

	# 3. Dairon City & Hunter Craft
	var town_npcs := [
		{"k": "pt_npc10", "n": "Ohyo"},
		{"k": "pt_npc11", "n": "Natsume"},
		{"k": "pt_npc12", "n": "Millio"},
		{"k": "pt_npc13", "n": "Cyan"},
		{"k": "pt_npc21", "n": "Lindow"},
		{"k": "pt_npc22", "n": "Gray"},
	]
	var talked_cnt := 0
	var missing_npcs: Array[String] = []
	for tn in town_npcs:
		if int(flags.get(tn["k"], 0)) > 0:
			talked_cnt += 1
		else:
			missing_npcs.append(str(tn["n"]))

	var sewer_terminals := [
		{"k": "pt_photon_collector", "n": "Photon Collector"},
		{"k": "pt_enemy_collector", "n": "Weapon Collector"},
		{"k": "pt_password_machine", "n": "Password Machine"},
	]
	var sewer_shop_cnt := 0
	var missing_sewer_shops: Array[String] = []
	for sterm in sewer_terminals:
		if int(flags.get(sterm["k"], 0)) > 0:
			sewer_shop_cnt += 1
		else:
			missing_sewer_shops.append(str(sterm["n"]))

	var city_stamps: Array = [
		{
			"id": "city_weapon_shop",
			"category": "City & Gear",
			"title": "Weapon & Armor Browser",
			"hint": "Stamped! Visited the Weapon & Armor Shop." if int(flags.get("pt_weapon_shop", 0)) > 0 else "Visit the NW Weapon & Armor Shop counter in Main Plaza.",
			"done": int(flags.get("pt_weapon_shop", 0)) > 0,
			"unlocked": true,
		},
		{
			"id": "city_item_shop",
			"category": "City & Gear",
			"title": "Field Provisioner",
			"hint": "Stamped! Visited the Item Shop." if int(flags.get("pt_item_shop", 0)) > 0 else "Visit the West Item Shop counter in Main Plaza.",
			"done": int(flags.get("pt_item_shop", 0)) > 0,
			"unlocked": true,
		},
		{
			"id": "city_custom_shop",
			"category": "City & Gear",
			"title": "Tekker's Apprentice",
			"hint": "Stamped! Visited the Custom / Tekker Shop." if int(flags.get("pt_custom_shop", 0)) > 0 else "Visit the East Custom / Tekker Shop counter in Main Plaza.",
			"done": int(flags.get("pt_custom_shop", 0)) > 0,
			"unlocked": true,
		},
		{
			"id": "city_trunk",
			"category": "City & Gear",
			"title": "Joint Trunk Organizer",
			"hint": "Stamped! Opened the Joint Trunk." if int(flags.get("pt_joint_trunk", 0)) > 0 else "Open the Joint Trunk at the left NW Personnel Counter in Main Gate.",
			"done": int(flags.get("pt_joint_trunk", 0)) > 0,
			"unlocked": true,
		},
		{
			"id": "city_teleporter",
			"category": "City & Gear",
			"title": "Teleporter Certified",
			"hint": "Stamped! Entered the Teleporter Room." if int(flags.get("pt_s00e_sa3", 0)) > 0 else "Walk straight north through Main Gate into the Teleporter Room (s00e_sa3).",
			"done": int(flags.get("pt_s00e_sa3", 0)) > 0,
			"unlocked": gate_done,
		},
		{
			"id": "city_grind",
			"category": "City & Gear",
			"title": "First Weapon Grind",
			"hint": "Stamped! Upgraded a weapon at the Custom Shop." if ch.weapon_grind > 0 else "Grind your equipped weapon to +1 or higher at the Custom Shop in Main Plaza.",
			"done": ch.weapon_grind > 0,
			"unlocked": true,
		},
		{
			"id": "city_mag",
			"category": "City & Gear",
			"title": "Mag Caretaker (Lv.6+)",
			"hint": "Stamped! Raised your Mag to Lv.%d." % ch.mag_level if ch.mag_level > 5 else "Feed consumables to your Mag to reach Lv.6+ (START -> Mags or Custom Shop).",
			"done": ch.mag_level > 5,
			"unlocked": true,
		},
		{
			"id": "city_npcs",
			"category": "City & Gear",
			"title": "Dairon Socialite (%d/6)" % talked_cnt,
			"hint": "Stamped! All 6 Dairon townspeople met." if missing_npcs.is_empty() else ("Speak with remaining townspeople: " + ", ".join(missing_npcs)),
			"done": talked_cnt >= 6,
			"unlocked": true,
		},
		{
			"id": "city_sewer",
			"category": "City & Gear",
			"title": "Underground Sewer Insider",
			"hint": "Stamped! Explored the Underground Sewer." if int(flags.get("pt_s00e_sa4", 0)) > 0 else ("Climb down the Sewer Manhole in SW Main Plaza." if sewer_unlocked else "Locked — Hear Nicolas's tip at Mayor Dairon's Office (start of Ch.4)."),
			"done": int(flags.get("pt_s00e_sa4", 0)) > 0,
			"unlocked": sewer_unlocked,
		},
		{
			"id": "city_sewer_shops",
			"category": "City & Gear",
			"title": "Black Market Regular (%d/3)" % sewer_shop_cnt,
			"hint": "Stamped! Visited all 3 Underground Sewer terminals." if missing_sewer_shops.is_empty() else (("Visit remaining Underground Sewer terminals: " + ", ".join(missing_sewer_shops)) if sewer_unlocked else "Locked — Hear Nicolas's tip at Mayor Dairon's Office (start of Ch.4), then inspect the 3 Sewer terminals."),
			"done": sewer_shop_cnt >= 3,
			"unlocked": sewer_unlocked,
		},
	]

	# 4. Story Mastery & Records
	var seen_races := {}
	seen_races[race_idx] = true
	for slot_rec in GameState.character_slots:
		if slot_rec is PSZCharacterRecord:
			seen_races[(slot_rec as PSZCharacterRecord).get_race_index(GameState.db)] = true
	var missing_races: Array[String] = []
	for ri in range(3):
		if not seen_races.has(ri):
			missing_races.append(race_names[ri])

	var mastery_stamps: Array = [
		{
			"id": "mastery_story",
			"category": "Mastery",
			"title": "Champion of Coral (Clear Ch.7)",
			"hint": "Stamped! Completed the Main Story campaign." if prog >= 8000 else "Complete all 7 chapters of the Main Story campaign.",
			"done": prog >= 8000,
			"unlocked": true,
		},
		{
			"id": "post_ana",
			"category": "Mastery",
			"title": "Epilogue: Ana's Gratitude",
			"hint": "Stamped! Spoke to Ana in Main Gate." if (prog >= 8000 and int(flags.get("pt_npc23", 0)) > 0) else ("Speak to Ana on the east side of Main Gate after clearing Ch.7." if prog >= 8000 else "Locked — Clear Main Story (Ch.7) to meet Ana in Main Gate."),
			"done": prog >= 8000 and int(flags.get("pt_npc23", 0)) > 0,
			"unlocked": prog >= 8000,
		},
		{
			"id": "mastery_tower_10",
			"category": "Mastery",
			"title": "Eternal Tower Climber (10F+)",
			"hint": "Stamped! Reached Floor %dF in the Eternal Tower." % ch.tower_best_floor if ch.tower_best_floor >= 10 else ("Accept 'Eternal Tower' at the Guild Counter and climb to Floor 10F+." if prog >= 8000 else "Locked — Clear Main Story (Ch.7) to unlock Eternal Tower."),
			"done": ch.tower_best_floor >= 10,
			"unlocked": prog >= 8000,
		},
		{
			"id": "post_races",
			"category": "Mastery",
			"title": "Tri-Race Pioneer (%d/3)" % seen_races.size(),
			"hint": "Stamped! All 3 races (Human, Newman, CAST) created across save slots." if missing_races.is_empty() else ("Create characters for remaining race(s): " + ", ".join(missing_races)),
			"done": seen_races.size() >= 3,
			"unlocked": true,
		},
	]

	var categories: Array = [
		{"key": "Side Quests", "title": "SIDE MISSIONS & ETERNAL TOWER", "items": side_stamps},
		{"key": "Free Fields", "title": "PLANETARY FREE FIELDS", "items": free_stamps},
		{"key": "City & Gear", "title": "DAIRON CITY & HUNTER CRAFT", "items": city_stamps},
		{"key": "Mastery", "title": "STORY MASTERY & RECORDS", "items": mastery_stamps},
	]

	var done_count := 0
	var total_count := 0
	var next_stamp := ""
	var next_hint := ""
	var all_stamps: Array = []
	for cat in categories:
		var cd := 0
		var ctot := 0
		for it in cat["items"]:
			ctot += 1
			total_count += 1
			all_stamps.append(it)
			if bool(it["done"]):
				cd += 1
				done_count += 1
			elif bool(it["unlocked"]) and next_stamp.is_empty():
				next_stamp = str(it["title"])
				next_hint = str(it["hint"])
		cat["done"] = cd
		cat["total"] = ctot

	if next_stamp.is_empty():
		next_stamp = "All Completion Stamps Collected!"
		next_hint = "Every Side Quest, Free Field, City Activity, and Record Stamp is complete!"

	var pct := (float(done_count) / float(maxi(1, total_count))) * 100.0
	return {
		"done_count": done_count,
		"total_count": total_count,
		"pct": pct,
		"next_stamp": next_stamp,
		"next_hint": next_hint,
		"categories": categories,
		"stamps": all_stamps,
	}


func get_playtest_tracker(ch: PSZCharacterRecord) -> Dictionary:
	GameState.db.ensure_loaded()
	if ch == null:
		return {
			"done_count": 0,
			"total_count": 1,
			"pct": 0.0,
			"next_objective": "Create a character in Single Play",
			"next_detail": "Start Story / Single Play from Mode Select and create a save slot.",
			"next_id": "",
			"sections": [],
		}

	var race_idx := ch.get_race_index(GameState.db)
	var race_names: Array[String] = ["Human", "Newman", "CAST"]
	var race_name: String = race_names[clampi(race_idx, 0, 2)]
	var st := get_story_tracker(ch)
	var log_d := get_activity_log(ch)

	var sections: Array = [
		{
			"title": "MAIN STORY (%s ROUTE)" % race_name.to_upper(),
			"items": st.get("steps", []),
			"done": int(st.get("done_count", 0)),
			"total": int(st.get("total_count", 0)),
		},
	]
	for cat in log_d.get("categories", []):
		var mapped_items: Array = []
		for stamp in cat.get("items", []):
			mapped_items.append({
				"id": str(stamp.get("id", "")),
				"label": str(stamp.get("title", "")),
				"detail": str(stamp.get("hint", "")),
				"done": bool(stamp.get("done", false)),
				"unlocked": bool(stamp.get("unlocked", false)),
				"is_next": false,
			})
		sections.append({
			"title": str(cat.get("title", "")),
			"items": mapped_items,
			"done": int(cat.get("done", 0)),
			"total": int(cat.get("total", 0)),
		})

	var done_count := int(st.get("done_count", 0)) + int(log_d.get("done_count", 0))
	var total_count := int(st.get("total_count", 0)) + int(log_d.get("total_count", 0))
	var next_obj := str(st.get("next_objective", ""))
	var next_det := str(st.get("next_detail", ""))
	var next_id := str(st.get("next_id", ""))
	if int(st.get("chapters_done", 0)) >= int(st.get("chapters_total", 7)) and not str(log_d.get("next_stamp", "")).is_empty():
		if int(log_d.get("done_count", 0)) >= int(log_d.get("total_count", 1)):
			next_obj = "100% PLAYTEST COMPLETE!"
			next_det = "All Main Story Chapters, Side Quests, Free Fields & Completion Stamps verified!"

	var pct := (float(done_count) / float(maxi(1, total_count))) * 100.0
	return {
		"done_count": done_count,
		"total_count": total_count,
		"pct": pct,
		"next_objective": next_obj,
		"next_detail": next_det,
		"next_id": next_id,
		"sections": sections,
	}
