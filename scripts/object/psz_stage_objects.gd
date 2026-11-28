class_name PSZStageObjects
extends Node3D
## 1:1 Retail Phantasy Star Zero Stage Object & Gimmick Controller.
## Driven directly by extracted DSIF NDR0 6-group set/*.rel data (data/stages/setdata/*.set.json)
## and verified 1:1 against retail DS C reference FUN_02050250.c & object/*_prm.rel tables:
##   0x03 sub=0: oXX_cont (Breakable Box)       | 0x03 sub=1: oXX_wall (Breakable Wall)
##   0x03 sub=2: o0c_recont (Rare Gold Box)     | 0x04: o0s_warpm / o0s_warpb (Area/Boss Warp)
##   0x07: o0s_warps / o0c_warparena1 (Start)   | 0x0a: o0c_trebox (Treasure Chest w/ `huta` lid)
##   0x0b: o0c_switchs (Strike Switch)          | 0x0c: o0c_fence / o0c_fence4 (Laser Fence)
##   0x0d: o0c_key (Room Key)                   | 0x10: o0c_gun01 / o0c_gun02 (Auto-Turret)
##   0x13: Concealed Photon Trap (Trap Vision)  | 0x14: o0c_bombcont (Bomb Container)
##   0x15: o0c_clay1 (Claymore Mine)            | 0x16: Boss Arena Event Marker
##   0x17: o0c_switchf (Floor Step Switch)      | 0x18: o0c_healhp (Heal Pod Crystal — ga1!)
##   0x1a: o0c_return (Return Marker Y=1.5m)    | 0x1c: o0c_mspack (Message Pack Terminal)
##   0x1d: FSE Ambient Effect (scene/fse/*.glb) | 0x23: Boss Arena Entrance Spawn (s05z_na1)
##   0x25: o0c_shfence / o0c_dgfance (Shock)    | 0x26: o0c_remswitch (Remote Switch)
##   0x27: o0c_torabasami (Bear Snare Trap)     | 0x28: o0c_needle / o0c_poisonm (Spikes/Poison)
##   0x2c: o0c_butterfly / o0c_dragonfly        | 0x2d: o0c_bird (Ambient Birds)

signal container_broken(pos: Vector3)
signal treasure_chest_opened(pos: Vector3, is_boss_chest: bool, is_rare_room: bool)
signal switch_activated(link_ids: Array)
signal recovery_pod_used()
signal trap_triggered(damage: int, status_name: String)
signal heal_trap_triggered(pos: Vector3, heal_ratio: float)
signal player_trap_detonated(pos: Vector3, elem_idx: int, radius: float, status_name: String, damage: int)
signal bear_trap_captured(pos: Vector3, trap_node: Node3D)
signal bear_trap_released(pos: Vector3, dealt_damage: int)
signal turret_fired(from_pos: Vector3, damage: int)
signal bomb_exploded(pos: Vector3, radius: float, damage: int)
signal key_collected(pos: Vector3)
signal message_pack_read(text: String)
signal trap_disarmed(pos: Vector3, label: String)
signal sensor_triggered(turrets_woken: int)
signal dark_room_changed(darkness: float, lit: bool)

const MIRROR_EFFECT_SHADER := preload("res://scripts/shaders/mirror_repeat_effect.gdshader")

const BURST01_GLB := "res://assets/objects/traps/o0c_burst01.glb"
const BURST02_GLB := "res://assets/objects/traps/o0c_burst02.glb"
const BURST03_GLB := "res://assets/objects/traps/o0c_burst03.glb"
const BURST04_GLB := "res://assets/objects/traps/o0c_burst04.glb"
const TRAPBALL_MODELS: Array[String] = [BURST01_GLB, BURST02_GLB, BURST03_GLB, BURST04_GLB]

## Exact retail ARM9 constants verified from retail DS C reference & live retail DS hardware RAM:
##   DAT_020ec288 (layout masks over groups 0..5, bit 5 = 0x20 always included)
##   DAT_020ec270 (group 5 count weights [0, 1, 2, 3])
const RETAIL_LAYOUT_MASKS: Array[int] = [0x21, 0x23, 0x25, 0x28, 0x30]
const RETAIL_GROUP5_WEIGHTS: Array[int] = [40, 20, 20, 20]
const MAX_RETAIL_GROUP_OBJECTS := 20
const MAX_RETAIL_ROOM_OBJECTS := 20

## Retail 0x13 Elemental TrapBall constants (FUN_0209b100 / FUN_0209b358 / FUN_0209b8c4 / FUN_0209bb5c)
const TRAPBALL_FUSE_FPS := 30.0
const TRAPBALL_FIELD_FUSE_FRAMES: Array[int] = [45, 30, 15]
const TRAPBALL_PLAYER_FUSE_FRAMES := {0: 150, 1: 75, 2: 75, 3: 75}
const TRAPBALL_RISE_FRAMES := 11
const TRAPBALL_RISE_Q12: Array[int] = [4096, 4916, 5727, 6512, 7257, 7951, 8588, 9166, 9687, 10155, 10240]
const TRAPBALL_TRIGGER_RADIUS := 4.0
const TRAPBALL_BLAST_RADIUS := 4.0
const TRAPBALL_REST_HEIGHT := 2.5
const TRAPBALL_DROP_SETTLE := 0.25

## Retail 0x15 Needler Trap constants (FUN_0209d7c8: 0x5555 = 120 deg cone, 12m sweep)
const NEEDLER_TRIGGER_RANGE := 3.0
const NEEDLER_RANGE := 12.0
const NEEDLER_HALF_ANGLE := PI / 3.0
const NEEDLER_WARNING := 0.75
const NEEDLER_SWEEP := 0.6
const NEEDLER_COOLDOWN := 12.0
const NEEDLER_DAMAGE := 25

## Retail 0x14 Bomb Container constants (FUN_0209d0b4 / FUN_0209d38c)
const BOMB_WARNING := 0.6
const BOMB_RADIUS := 4.0
const BOMB_DAMAGE := 50

## Retail 0x27 Capture/Bear Trap constants (FUN_020a29b0 / FUN_020a2d2c)
const BEAR_ESCAPE_DURATION := 0.6
const BEAR_HOLD_DURATION := 2.5
const BEAR_DAMAGE := 20
const BEAR_SCROLL_SPEED := 0.5
const BEAR_HALF_EXTENT := 1.0

## Retail 0x28 Floor Spike & Poison Floor Trap constants (FUN_020a3384 / FUN_020a360c)
const FLOOR_TRAP_EXTENDED_TIME := 1.0
const FLOOR_TRAP_RETRACTED_TIME := 3.0
const FLOOR_TRAP_DAMAGE := 8
const NEEDLE_HALF_EXTENT := 1.5
const POISON_HALF_EXTENT := 3.05

## Retail 0x10 Auto-Turret constants
const TURRET_RANGE := 14.0
const TURRET_HALF_ANGLE := PI / 3.0
const TURRET_WARNING := 0.6
const TURRET_COOLDOWN := 2.0
const FSE_DARK_FADE_SECONDS := 1.0  # Exact FUN_0209e8a0.c W(324) 0..30 at 30 Hz = 1.0s
const TURRET_SPIN_TIME := 0.9
const TURRET_DAMAGE := 16

const TREBOX_GLB := "res://assets/objects/o00a/o0c_trebox.glb"
const RECONT_GLB := "res://assets/objects/o00a/o0c_recont.glb"
const HEALPOD_GLB := "res://assets/objects/special_n/o0c_healhp.glb"
const WARPS_GLB := "res://assets/objects/special_e/o0s_warps.glb"
const WARPM_GLB := "res://assets/objects/special_n/o0s_warpm.glb"
const WARPB_GLB := "res://assets/objects/special_e/o0s_warpb.glb"
const WARPARENA_GLB := "res://assets/objects/special_e/o0c_warparena1.glb"
const RETURN_GLB := "res://assets/objects/special_e/o0c_return.glb"
const MSPACK_GLB := "res://assets/objects/o00a/o0c_mspack.glb"
const SWITCHS_GLB := "res://assets/objects/o01a/o0c_switchs.glb"
const SWITCHF_GLB := "res://assets/objects/o01a/o0c_switchf.glb"
const REMSWITCH_GLB := "res://assets/objects/o01a/o0c_remswitch.glb"
const FENCE_GLB := "res://assets/objects/o01a/o0c_fence.glb"
const FENCE4_GLB := "res://assets/objects/o01a/o0c_fence4.glb"
const SHFENCE_GLB := "res://assets/objects/o01a/o0c_shfence.glb"
const DGFENCE_GLB := "res://assets/objects/o01a/o0c_dgfance.glb"
const KEY_GLB := "res://assets/objects/o01a/o0c_key.glb"
const GUN01_GLB := "res://assets/objects/o01a/o0c_gun01.glb"
const GUN02_GLB := "res://assets/objects/o01a/o0c_gun02.glb"
const BOMBCONT_GLB := "res://assets/objects/o01a/o0c_bombcont.glb"
const CLAY_GLB := "res://assets/objects/o01a/o0c_clay1.glb"
const BEARTRAP_GLB := "res://assets/objects/o01a/o0c_torabasami.glb"
const NEEDLE_GLB := "res://assets/objects/o01a/o0c_needle.glb"
const POISONM_GLB := "res://assets/objects/o01a/o0c_poisonm.glb"
const BUTTERFLY_GLB := "res://assets/objects/special_sg/o0c_butterfly.glb"
const DRAGONFLY_GLB := "res://assets/objects/special_sg/o0c_dragonfly.glb"
const BIRD_GLB := "res://assets/objects/special_e/o0c_bird.glb"
const TURRET_BULLET_GLB := "res://assets/objects/o01a/o0c_bullet01.glb"
const FSE_DIR := "res://assets/models/effects/fse/"

const MSPACK_LOGS: Array[String] = [
	"HUNTER LOG: Watch for strike switches & floor pads — they shut down laser fences!",
	"HUNTER LOG: Red Explosive Boxes can blast hostiles if you lure them close!",
	"HUNTER LOG: Clear every enemy wave in a sector to spawn the Room-Clear Treasure Chest.",
	"HUNTER LOG: Recovery Pods in Gate Rooms restore full HP & PP before the next warp.",
	"HUNTER LOG: Cracked stone walls block secret supply stashes — smash right through them!",
]

var containers: Array[Node3D] = []
var breakable_walls: Array[Node3D] = []
var bomb_containers: Array[Node3D] = []
var treasure_chests: Array[Node3D] = []
var switches: Array[Node3D] = []
var fences: Array[Node3D] = []
var shock_fences: Array[Node3D] = []
var turrets: Array[Node3D] = []
var keys: Array[Node3D] = []
var message_packs: Array[Node3D] = []
var recovery_pods: Array[Node3D] = []
var traps: Array[Node3D] = []
var ambient_critters: Array[Node3D] = []
var fse_effects: Array[Node3D] = []
var decorative_warps: Array[Node3D] = []
var doorway_gates: Array[Node3D] = []  # Active locked doorway gates (gate / key_gate / double_key_gate) registered by PSZAreaStage
var warp_barriers: Array[Node3D] = []  # Active locked Area/Intermission warp gates (o0s_warpm) while room is locked
var chest_spawn_points: Array[Vector3] = []  # Retail 0x0a pre-determined treasure chest coordinates for this room
var boss_event_markers: Array[Vector3] = []
var boss_telepipe_point: Vector3 = Vector3.ZERO
var has_boss_telepipe: bool = false
var player_spawn_point: Vector3 = Vector3.ZERO
var player_spawn_rot: float = 0.0
var has_player_spawn: bool = false
var trap_vision_active: bool = false

var _activated_links: Dictionary = {}  # switch_link_id: int -> true (player switches: 0x0b, 0x17, 0x26)
var _trigger_links: Dictionary = {}    # sensor_link_id: int -> true (tripwires/sensors: 0x1b, 0x25 sub=0)
var _keys_held: int = 0
var _pod_cd: float = 0.0
var _shock_phase: float = 0.0
var _area_code: String = "01"
var _collision: PSZCollision = null
var _difficulty_idx: int = 0
var _dark_room_active: bool = false
var _dark_room_level: float = 0.0
var _fse_controllers: Array[Dictionary] = []
var _ambient_poison_cd: float = 0.0


func is_room_dark() -> bool:
	return _dark_room_level > 0.05 or _dark_room_active


func get_room_darkness() -> float:
	return _dark_room_level


func get_active_fse_kinds() -> Array[String]:
	var kinds: Array[String] = []
	for ctrl in _fse_controllers:
		if bool(ctrl.get("active", false)):
			var k := str(ctrl.get("kind", ""))
			if not k.is_empty() and not kinds.has(k):
				kinds.append(k)
	return kinds


static func get_area_box_glb(area_code: String) -> String:
	var p := "res://assets/objects/o%sa/o%s_cont.glb" % [area_code, area_code]
	if PSZAssetLoader.exists(p):
		return p
	return "res://assets/objects/o01a/o01_cont.glb"


static func get_area_wall_glb(area_code: String) -> String:
	var p := "res://assets/objects/o%sa/o%s_wall.glb" % [area_code, area_code]
	if PSZAssetLoader.exists(p):
		return p
	return "res://assets/objects/o01a/o01_wall.glb"


static func get_area_wall_ptcl_glb(area_code: String) -> String:
	var p := "res://assets/objects/o%sa/o%s_wallptcl.glb" % [area_code, area_code]
	if PSZAssetLoader.exists(p):
		return p
	return "res://assets/objects/o01a/o01_wallptcl.glb"


func clear_all() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	containers.clear()
	breakable_walls.clear()
	bomb_containers.clear()
	treasure_chests.clear()
	switches.clear()
	fences.clear()
	shock_fences.clear()
	turrets.clear()
	keys.clear()
	message_packs.clear()
	recovery_pods.clear()
	traps.clear()
	ambient_critters.clear()
	fse_effects.clear()
	decorative_warps.clear()
	doorway_gates.clear()
	warp_barriers.clear()
	chest_spawn_points.clear()
	boss_event_markers.clear()
	boss_telepipe_point = Vector3.ZERO
	has_boss_telepipe = false
	player_spawn_point = Vector3.ZERO
	player_spawn_rot = 0.0
	has_player_spawn = false
	_activated_links.clear()
	_trigger_links.clear()
	_keys_held = 0
	_collision = null
	var was_dark := _dark_room_level > 0.001 or _dark_room_active
	_dark_room_active = false
	_dark_room_level = 0.0
	_fse_controllers.clear()
	_ambient_poison_cd = 0.0
	if was_dark:
		dark_room_changed.emit(0.0, true)


static func get_fse_glb_for_area(area_code: String) -> String:
	var fname := "mist_0.glb"
	match area_code:
		"01": fname = "light_0.glb"
		"02": fname = "rain_0.glb"
		"03": fname = "snow_0.glb"
		"04": fname = "mist_0.glb"
		"05": fname = "smoke_0.glb"
		"06": fname = "slow_0.glb"
		"07": fname = "dark_0.glb"
		"08": fname = "shadow_0.glb"
	var p := FSE_DIR + fname
	if PSZAssetLoader.exists(p):
		return p
	return BUTTERFLY_GLB


func set_trap_vision_active(enabled: bool) -> void:
	trap_vision_active = enabled
	for tr in traps:
		if not is_instance_valid(tr) or bool(tr.get_meta("spent", false)):
			continue
		var tkind := str(tr.get_meta("trap_kind", ""))
		var st := str(tr.get_meta("trap_state", "on"))
		if tkind == "trap_ball" and st == "dormant":
			tr.visible = enabled
		elif tkind == "bear" and st == "off":
			tr.visible = enabled
		elif bool(tr.get_meta("concealed", false)):
			tr.visible = enabled


func set_difficulty_index(idx: int) -> void:
	_difficulty_idx = clampi(idx, 0, 2)


static func _resolve_difficulty_index(explicit_idx: int = -1) -> int:
	if explicit_idx >= 0:
		return clampi(explicit_idx, 0, 2)
	var ml := Engine.get_main_loop()
	var gs = ml.root.get_node_or_null("GameState") if (ml is SceneTree and ml.root != null) else null
	if gs != null:
		var d := str(gs.get("selected_difficulty")).to_upper()
		if d.begins_with("SUPER") or d.begins_with("V"):
			return 2
		if d.begins_with("HARD"):
			return 1
	return 0


static func get_trapball_fuse_seconds(field_placed: bool, difficulty_idx: int = 0, element_idx: int = 1) -> float:
	## Exact FUN_0209b8c4.c countdown limits (strict `counter > limit` at 30 Hz = (limit + 1) / 30.0s).
	if field_placed:
		var lim: int = TRAPBALL_FIELD_FUSE_FRAMES[clampi(difficulty_idx, 0, TRAPBALL_FIELD_FUSE_FRAMES.size() - 1)]
		return float(lim + 1) / TRAPBALL_FUSE_FPS
	var plim: int = int(TRAPBALL_PLAYER_FUSE_FRAMES.get(element_idx, 75))
	return float(plim + 1) / TRAPBALL_FUSE_FPS


static func select_retail_layout_index(groups: Array, preferred_deploy: int, force_layout_4: bool = false) -> int:
	## Exact 1:1 port of FUN_02031164.c (DAT_020ec288 layout mask eligibility).
	var count := mini(groups.size(), 6)
	var occupied := 0
	for i in range(count):
		if groups[i] is Array and not (groups[i] as Array).is_empty():
			occupied |= 1 << i
	occupied |= 0x20  # Bit 5 (Group 5 trap pool) is always forced into occupied mask.

	var allowed: Array[bool] = [false, false, false, false, false]
	for k in range(RETAIL_LAYOUT_MASKS.size()):
		var req := int(RETAIL_LAYOUT_MASKS[k])
		allowed[k] = (req & occupied) == req

	if force_layout_4 and allowed[4]:
		return 4
	if preferred_deploy >= 0 and preferred_deploy < 5 and allowed[preferred_deploy]:
		return preferred_deploy
	for j in range(3, -1, -1):
		if allowed[j]:
			return j
	return 0


static func roll_retail_group5_indices(group5_count: int, room_seed: int) -> Array[int]:
	## Exact 1:1 port of FUN_02030b6c.c (Group 5 trap count roll [40,20,20,20] + forward swap shuffle).
	var limit := mini(group5_count, MAX_RETAIL_GROUP_OBJECTS)
	if limit <= 0:
		return []
	var prng := PSZRetailPRNG.new(room_seed & 0xFFFFFFFF)
	var pick := prng.next_u32(100)
	var total := 0
	var sel_count := 0
	for wi in range(RETAIL_GROUP5_WEIGHTS.size()):
		total += int(RETAIL_GROUP5_WEIGHTS[wi])
		if total > pick:
			sel_count = wi
			break
	if sel_count <= 0:
		return []

	var shuffle: Array[int] = []
	shuffle.resize(limit)
	for u in range(limit):
		shuffle[u] = u
	for u in range(limit):
		var j := prng.next_u32(limit)
		var tmp := shuffle[j]
		shuffle[j] = shuffle[u]
		shuffle[u] = tmp

	var chosen: Dictionary = {}
	for u in range(mini(sel_count, limit)):
		chosen[shuffle[u]] = true

	var ordered: Array[int] = []
	for i in range(limit):
		if chosen.has(i):
			ordered.append(i)
	return ordered


static func select_retail_room_entries(
	groups: Array,
	preferred_deploy: int,
	room_seed: int,
	force_layout_4: bool = false,
) -> Dictionary:
	## Exact 1:1 port of FUN_02031014.c (groups 0..4 verbatim by mask + group 5 rolled, capped at 20).
	if groups.is_empty():
		return {"layout_index": 0, "layout_mask": 0x21, "group5_indices": [], "entries": []}
	var layout_idx := select_retail_layout_index(groups, preferred_deploy, force_layout_4)
	var layout_mask := int(RETAIL_LAYOUT_MASKS[layout_idx])
	var selected: Array = []
	var g5_indices: Array[int] = []
	var counter := 0
	var num_groups := mini(groups.size(), 6)

	for i in range(num_groups):
		if (layout_mask & (1 << i)) == 0:
			continue
		if not (groups[i] is Array):
			continue
		var g_arr: Array = groups[i]
		if g_arr.is_empty():
			continue
		if i == 5:
			g5_indices = roll_retail_group5_indices(g_arr.size(), room_seed)
			var used5 := 0
			for idx5 in g5_indices:
				if used5 >= MAX_RETAIL_GROUP_OBJECTS or counter >= MAX_RETAIL_ROOM_OBJECTS:
					break
				selected.append(g_arr[idx5])
				used5 += 1
				counter += 1
		else:
			var limit := mini(g_arr.size(), MAX_RETAIL_GROUP_OBJECTS)
			for j in range(limit):
				if counter >= MAX_RETAIL_ROOM_OBJECTS:
					break
				selected.append(g_arr[j])
				counter += 1

	# Preserve critical structural markers (player spawn 0x01, key slots 0x0d, warps 0x04/0x07, heal pod 0x18)
	# if the selected mask chose g3 while g0 carried an un-duplicated marker or cap trimmed a key slot.
	var has_spawn := false
	var has_key := false
	for item in selected:
		if item is Dictionary:
			var tid_i := int((item as Dictionary).get("type_id", -1))
			if tid_i == 0x01 or tid_i == 0x23:
				has_spawn = true
			elif tid_i == 0x0d:
				has_key = true
	if groups[0] is Array:
		for g0_item in groups[0]:
			if not (g0_item is Dictionary):
				continue
			var g0_tid := int((g0_item as Dictionary).get("type_id", -1))
			if not has_spawn and g0_tid == 0x01:
				selected.append(g0_item)
				has_spawn = true
			elif not has_key and g0_tid == 0x0d:
				selected.append(g0_item)

	# Drop any linked LaserFence whose switch link(s) were omitted by the layout mask so rooms never softlock.
	var present_switches: Dictionary = {}
	for item in selected:
		if not (item is Dictionary):
			continue
		var ed: Dictionary = item
		var tid_s := int(ed.get("type_id", -1))
		var p16: Array = ed.get("params_u16", [])
		var sw_lids: Array[int] = []
		if tid_s == 0x0b or tid_s == 0x26:
			sw_lids = _extract_u16_links(p16, 0, 1)
		elif tid_s == 0x17:
			sw_lids = _extract_u16_links(p16, 2, 6)
		if sw_lids.is_empty():
			for lid in ed.get("links", []):
				if int(lid) >= 50:
					sw_lids.append(int(lid))
		for lid in sw_lids:
			present_switches[lid] = true

	var filtered: Array = []
	for item in selected:
		if item is Dictionary and int((item as Dictionary).get("type_id", -1)) == 0x0c:
			var fn_ed: Dictionary = item
			var fn_p16: Array = fn_ed.get("params_u16", [])
			var req_lids := _extract_u16_links(fn_p16, 0, 4)
			if req_lids.is_empty():
				for lid in fn_ed.get("links", []):
					if int(lid) >= 50:
						req_lids.append(int(lid))
			if not req_lids.is_empty():
				var all_ok := true
				for lid in req_lids:
					if not present_switches.has(lid):
						all_ok = false
						break
				if not all_ok:
					continue
		filtered.append(item)

	return {
		"layout_index": layout_idx,
		"layout_mask": layout_mask,
		"group5_indices": g5_indices,
		"entries": filtered,
	}


func get_radar_visible_traps() -> Array[Node3D]:
	## Returns non-spent traps that are currently visible (for HUD radar when Trap Vision active or trap revealed).
	var out: Array[Node3D] = []
	for raw_tr in traps:
		var tr := raw_tr as Node3D
		if tr == null or not is_instance_valid(tr) or bool(tr.get_meta("spent", false)):
			continue
		var tkind := str(tr.get_meta("trap_kind", ""))
		var st := str(tr.get_meta("trap_state", "on"))
		var is_vis := true
		if tkind == "trap_ball" and st == "dormant":
			is_vis = trap_vision_active
		elif tkind == "bear" and st == "off":
			is_vis = trap_vision_active
		elif bool(tr.get_meta("concealed", false)) and st == "dormant":
			is_vis = trap_vision_active
		if is_vis:
			out.append(tr)
	return out


func get_chest_spawn_pos(fallback: Vector3, room_seed: int = 0) -> Vector3:
	if chest_spawn_points.is_empty():
		return fallback
	var idx := posmod(room_seed, chest_spawn_points.size())
	return chest_spawn_points[idx]


func get_boss_telepipe_pos(fallback: Vector3) -> Vector3:
	if has_boss_telepipe:
		return boss_telepipe_point
	return fallback


static func _extract_u16_links(params_u16: Array, start_idx: int, end_idx: int) -> Array[int]:
	var out: Array[int] = []
	for i in range(start_idx, mini(end_idx, params_u16.size())):
		var v := int(params_u16[i])
		if v >= 50 and v < 65535 and not out.has(v):
			out.append(v)
	return out


func populate_room(
	room_id: String,
	area_code: String,
	collision: PSZCollision,
	rot_steps: int = 0,
	spawn_traps: bool = true,
	spawn_boxes: bool = true,
	is_rare_room: bool = false,
	room_seed: int = 0,
	key_count_or_slots = 0,
	is_boss_room: bool = false,
	prefer_story_set: bool = false,
	deploy_layout: int = -1,
	difficulty_idx: int = -1,
	set_variant: String = "",
) -> void:
	clear_all()
	_area_code = area_code
	_collision = collision
	_difficulty_idx = _resolve_difficulty_index(difficulty_idx)

	var candidates_set: Array[String] = []
	if not set_variant.is_empty():
		candidates_set.append("res://data/stages/setdata/%s.%s.set.json" % [room_id, set_variant])
	if prefer_story_set:
		candidates_set.append("res://data/stages/setdata/%s.s.set.json" % room_id)
	candidates_set.append("res://data/stages/setdata/%s.set.json" % room_id)
	candidates_set.append("res://data/stages/setdata/%s.f1.set.json" % room_id)
	var set_path := ""
	for cand_sp in candidates_set:
		if not PSZAssetLoader.resolve_data_path(cand_sp).is_empty():
			set_path = cand_sp
			break
	var groups: Array = []
	if not set_path.is_empty():
		var parsed: Variant = PSZAssetLoader.load_json(set_path)
		if parsed is Dictionary:
			groups = (parsed as Dictionary).get("groups", [])

	var eff_seed := room_seed if room_seed != 0 else hash(room_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = eff_seed
	var rot_offset := float(posmod(rot_steps, 4)) * PI * 0.5

	# Exact 1:1 retail set-group selection (FUN_02031014 + FUN_02031164 + FUN_02030b6c)
	var eff_deploy := deploy_layout
	if eff_deploy < 0:
		var lprng := PSZRetailPRNG.new(eff_seed & 0xFFFFFFFF)
		eff_deploy = lprng.next_u32(4)
	var sel_res := select_retail_room_entries(groups, eff_deploy, eff_seed, prefer_story_set)
	var active_entries: Array = sel_res.get("entries", [])

	var box_glb := get_area_box_glb(area_code)
	var wall_glb := get_area_wall_glb(area_code)
	var spawned_heal_pod := false
	var spawned_area_warp := false
	var spawned_start_warp := false
	var spawned_return_warp := false
	var key_candidates: Array[Vector3] = []

	for raw_e in active_entries:
		if not (raw_e is Dictionary):
			continue
		var e: Dictionary = raw_e
		var tid := int(e.get("type_id", -1))
		var sub_id := int(e.get("sub_id", 0))
		var pt2 := PSZCollision.rotate_xz(Vector2(float(e.get("x", 0.0)), float(e.get("z", 0.0))), rot_steps)
		var y_val := float(e.get("y", 0.0))
		var rot_y := float(e.get("rot", 0.0)) + rot_offset
		var links: Array = e.get("links", [])

		# Snap floor-placed objects safely onto walkable mesh if slightly outside edge
		var pos := Vector3(pt2.x, y_val, pt2.y)
		var params_u16: Array = e.get("params_u16", [])
		if collision != null and collision.valid and tid in [0x03, 0x0b, 0x0d, 0x10, 0x13, 0x14, 0x15, 0x17, 0x18, 0x1c, 0x26, 0x27, 0x28]:
			var wp := collision.find_nearest_walkable(pt2)
			if wp.distance_to(pt2) < 4.5:
				pos = Vector3(wp.x, y_val, wp.y)

		match tid:
			0x01:  # Authentic retail player spawn point (e.g. s0*e_ia1 Transition Area, Start s0*sa1, and Boss Arenas!)
				var spp := pos
				if collision != null and collision.valid:
					var swp := collision.find_nearest_walkable(Vector2(pos.x, pos.z))
					spp = Vector3(swp.x, y_val, swp.y)
				player_spawn_point = spp
				player_spawn_rot = rot_y
				has_player_spawn = true
			0x03:  # Breakable Container / Breakable Wall / Rare Gold Container
				if sub_id == 1:
					_spawn_breakable_wall(pos, rot_y, wall_glb, links, params_u16)
				elif spawn_boxes:
					var use_rare := (sub_id == 2) or (is_rare_room and containers.is_empty())
					_spawn_container(pos, rot_y, RECONT_GLB if use_rare else box_glb)
			0x04:  # Area / Boss Warp Pad (sub_id == 1: Boss Warp o0s_warpb.glb; sub_id == 0: Area/Mid Warp o0s_warpm.glb)
				if spawned_area_warp:
					continue
				spawned_area_warp = true
				var aw := Node3D.new()
				aw.name = "AREAWARP"
				aw.set_meta("warp_kind", "AREAWARP")
				aw.position = pos
				aw.rotation.y = rot_y
				aw.set_meta("sub_id", sub_id)
				var warp_glb := WARPB_GLB if sub_id == 1 else WARPM_GLB
				_load_glb_child(aw, warp_glb)
				# Exact retail NSBTA channels:
				#   special_e/o0s_warpb (sub_id==1): 1_mat3 scrolls trans_t (-0.9032/s, 31f -> energy rings expand & rise vertically UP!)
				#   special_n/o0s_warpm (sub_id==0): 1_mat6 scrolls trans_s (-1.4286/s, 21f -> uv1_offset.x increases so horizontal beams scroll vertically DOWN along -Y!),
				#                                    constant trans_t=0.5 (CYAN unlocked) / 0.25 (RED locked)
				if sub_id == 1:
					var uv_b := PSZStageUVAnimator.attach_custom(aw, {
						"1_mat3": {"trans_t": {"linear": [0.0, -0.9032]}},
					}, 31.0, 30.0, "warpb")
					if uv_b != null:
						uv_b.configure_beam_material("1_mat3", false)
				else:
					aw.set_meta("half_w", 3.2)
					aw.set_meta("half_d", 0.65)
					aw.set_meta("active", false)
					var uv_m := PSZStageUVAnimator.attach_custom(aw, {
						"1_mat6": {"trans_s": {"linear": [0.0, -1.4286]}, "trans_t": {"keys": [0.5]}},
					}, 21.0, 30.0, "warpm")
					if uv_m != null:
						uv_m.set_material_unshaded("1_mat6")
				add_child(aw)
				decorative_warps.append(aw)
			0x07:  # Start Warp Pad (sa1: o0s_warps) / Rare Arena Coliseum Warp (ia1/ib1: sub_id == 2 -> o0c_warparena1) / Boss Telepipe Anchor (is_boss_room & sub_id == 1)
				if is_boss_room and sub_id == 1:
					var bt := pos
					if collision != null and collision.valid:
						var btw := collision.find_nearest_walkable(Vector2(pos.x, pos.z))
						bt = Vector3(btw.x, y_val, btw.y)
					boss_telepipe_point = bt
					has_boss_telepipe = true
				elif sub_id == 2:
					if is_rare_room:
						_spawn_decorative_warp(pos, rot_y, WARPARENA_GLB, "ARENA WARP")
				else:
					if spawned_start_warp:
						continue
					spawned_start_warp = true
					var sw := _spawn_decorative_warp(pos, rot_y, WARPS_GLB, "START WARP")
					var uv_s := PSZStageUVAnimator.attach_custom(sw, {
						"1_aaaa": {"trans_t": {"linear": [0.0, -0.9032]}},
					}, 31.0, 30.0, "warps")
					if uv_s != null:
						uv_s.configure_beam_material("1_aaaa", false)
			0x0a:  # Retail pre-determined Treasure Chest spawn point (spawned ONLY after defeating enemies in the room!)
				var cpos := pos
				if collision != null and collision.valid:
					var cwp := collision.find_nearest_walkable(Vector2(pos.x, pos.z))
					cpos = Vector3(cwp.x, y_val, cwp.y)
				chest_spawn_points.append(cpos)
			0x0b:  # Strike Switch (o0c_switchs) — own output link at params_u16[0]
				var sw_links: Array[int] = _extract_u16_links(params_u16, 0, 1)
				if sw_links.is_empty() and not links.is_empty():
					sw_links.append(int(links[0]))
				_spawn_switch(pos, rot_y, SWITCHS_GLB, "strike", sw_links)
			0x0c:  # Laser Fence / 4-Wall Cage (o0c_fence / o0c_fence4) — ALL required links in params_u16[0..3]
				var fn_links: Array[int] = _extract_u16_links(params_u16, 0, 4)
				if fn_links.is_empty() and not links.is_empty():
					for lid in links:
						var lv := int(lid)
						if lv >= 50 and not fn_links.has(lv):
							fn_links.append(lv)
				_spawn_fence(pos, rot_y, FENCE4_GLB if sub_id == 1 else FENCE_GLB, sub_id == 1, fn_links)
			0x0d:  # Room Key candidate drop marker (level generator chooses AT MOST ONE room & ONE spot!)
				key_candidates.append(pos)
			0x10:  # Auto-Turret Trap (o0c_gun01 / o0c_gun02): params_u16[0..3]=disable links, params_u16[4..7]=sensor wake links
				if spawn_traps:
					var tu_disable := _extract_u16_links(params_u16, 0, 4)
					var tu_wake := _extract_u16_links(params_u16, 4, 8)
					_spawn_turret(pos, rot_y, GUN02_GLB if sub_id == 1 else GUN01_GLB, tu_disable, tu_wake)
			0x13:  # Retail Elemental TrapBall (Class 17 / 0x1c13: 0=Heal, 1=Heat, 2=Light, 3=Ice)
				if spawn_traps:
					_spawn_trap_ball(pos, rot_y, sub_id, params_u16)
			0x14:  # Explosive Burn/Bomb Container (Class 18 / 0x2414: o0c_bombcont)
				if spawn_boxes or spawn_traps:
					_spawn_bomb_container(pos, rot_y, params_u16)
			0x15:  # Retail Needler Sweep Trap (Class 19 / 0x1415: o0c_clay1, 120 deg 12m cone sweep)
				if spawn_traps:
					_spawn_needler_trap(pos, rot_y, params_u16)
			0x16:  # Boss Arena Event Marker (s01z_na1 / s02z_na1 params_u16)
				boss_event_markers.append(pos)
			0x17:  # Floor Step Switch (o0c_switchf) — own output link at params_u16[2] (NOT partner list [6..9]!)
				var fsw_links: Array[int] = _extract_u16_links(params_u16, 2, 6)
				if fsw_links.is_empty() and not links.is_empty():
					fsw_links.append(int(links[0]))
				_spawn_switch(pos, rot_y, SWITCHF_GLB, "floor", fsw_links)
			0x18:  # Authentic Retail Heal Pod (o0c_healhp — ga1 Gate Rooms!)
				if spawned_heal_pod:
					continue
				_spawn_recovery_pod(pos)
				spawned_heal_pod = true
			0x1a:  # Return Teleporter Marker (o0c_return, hovers at Y=1.50m!)
				if spawned_return_warp:
					continue
				spawned_return_warp = true
				_spawn_decorative_warp(Vector3(pos.x, maxf(1.2, pos.y), pos.z), rot_y, RETURN_GLB, "RETURN")
			0x1b:  # Proximity Tripwire / Sensor Switch — invisible zone emitting sensor link params_u16[8..9] to wake turrets!
				var sens_links: Array[int] = _extract_u16_links(params_u16, 8, 10)
				if sens_links.is_empty() and not links.is_empty():
					sens_links.append(int(links[0]))
				_spawn_switch(pos, rot_y, "", "sensor", sens_links)
			0x1c:  # Message Pack Lore Terminal (o0c_mspack)
				_spawn_message_pack(pos, rot_y, rng.randi() % MSPACK_LOGS.size())
			0x1d:  # Ambient FSE Environmental Effect / Dark Room Controller (FUN_0209e424 / FUN_0209e8a0)
				_spawn_fse_ambient(pos, rot_y, area_code, params_u16, e)
			0x23:  # Paru Boss Arena (s05z_na1) Chaos & Mobius Event/Entrance Marker
				boss_event_markers.append(pos)
				if not has_player_spawn:
					var bsp := pos
					if collision != null and collision.valid:
						var bwp := collision.find_nearest_walkable(Vector2(pos.x, pos.z))
						bsp = Vector3(bwp.x, y_val, bwp.y)
					player_spawn_point = bsp
					has_player_spawn = true
			0x25:  # Shock / Tripwire Fence (o0c_shfence sub=0 tripwire, o0c_dgfance sub=1 pulsing damage barrier)
				if spawn_traps:
					var sf_disable := _extract_u16_links(params_u16, 0, 8)
					var sf_trip := _extract_u16_links(params_u16, 8, 10)
					_spawn_shock_fence(pos, rot_y, DGFENCE_GLB if sub_id == 1 else SHFENCE_GLB, sf_disable, sf_trip, sub_id == 0)
			0x26:  # Remote Switch (o0c_remswitch) — own output link strictly at params_u16[0]
				var rsw_links: Array[int] = _extract_u16_links(params_u16, 0, 1)
				if rsw_links.is_empty() and not links.is_empty():
					rsw_links.append(int(links[0]))
				_spawn_switch(pos, rot_y, REMSWITCH_GLB, "strike", rsw_links)
			0x27:  # Retail Capture/Bear Trap (Class 33 / 0x1427: o0c_torabasami — concealed -> 0.6s warning -> 2.5s hold)
				if spawn_traps:
					_spawn_bear_trap(pos, rot_y, params_u16)
			0x28:  # Retail Cycling Floor Spike (sub=0: o0c_needle 3x3m) & Poison Floor Trap (sub=1: o0c_poisonm 6.1x6.1m)
				if spawn_traps:
					_spawn_floor_plate_trap(pos, rot_y, sub_id, params_u16)
			0x2a:  # Out-of-bounds Ambient Vista / Sky Emitter (s01b/s02b/etc.)
				pass
			0x2c:  # Ambient Butterflies / Dragonflies
				_spawn_critter(pos, DRAGONFLY_GLB if sub_id == 1 else BUTTERFLY_GLB)
			0x2d:  # Ambient Flying Birds (o0c_bird)
				_spawn_critter(pos, BIRD_GLB)
			0x06, 0x08, 0x09, 0x19, 0x24, 0x29:
				# City / Rare-Room Hub-only NPC, Counter, Sewer & Teleporter metadata (handled by DaironCityStage)
				pass

	# Spawn exact retail Room Key(s) matching FUN_0208c048 (entry[32..33] key_slots: 0, 1, or 2 keys per room!)
	var slots_to_spawn: Array[int] = []
	if key_count_or_slots is Array:
		for sv in key_count_or_slots:
			if int(sv) >= 0:
				slots_to_spawn.append(int(sv))
	elif key_count_or_slots is bool and key_count_or_slots:
		slots_to_spawn.append(0)
	elif key_count_or_slots is int and int(key_count_or_slots) > 0:
		for ki in range(int(key_count_or_slots)):
			slots_to_spawn.append(ki)
	for ki in range(slots_to_spawn.size()):
		var slot_idx := slots_to_spawn[ki]
		var kpos: Vector3
		if not key_candidates.is_empty():
			kpos = key_candidates[slot_idx % key_candidates.size()]
		else:
			var ctr := collision.get_spawn_center() if collision != null and collision.valid else Vector3.ZERO
			kpos = ctr + Vector3(float(ki) * 1.4, 0.0, 0.0)
		_spawn_key(kpos)

	# Activate turrets immediately unless this room actually has a matching sensor/tripwire/switch emitter for wake_links
	var emit_ids: Dictionary = {}
	for raw_sw in switches:
		var sw := raw_sw as Node3D
		if sw != null:
			for lid in sw.get_meta("links", []):
				emit_ids[int(lid)] = true
	for raw_sf in shock_fences:
		var sf := raw_sf as Node3D
		if sf != null:
			for lid in sf.get_meta("trip_links", []):
				emit_ids[int(lid)] = true
	for raw_tu in turrets:
		var tu := raw_tu as Node3D
		if tu == null:
			continue
		var wlinks: Array = tu.get_meta("wake_links", [])
		var has_emitter := false
		for lid in wlinks:
			if emit_ids.has(int(lid)):
				has_emitter = true
				break
		if not has_emitter:
			tu.set_meta("awake", true)
			var tlbl := tu.get_node_or_null("TurretLabel") as Label3D
			if tlbl != null:
				tlbl.text = "TURRET"
				tlbl.modulate = Color(1.0, 0.5, 0.25)

	# In Mid-Stage Intermission (e_ia1), ensure a Heal Pod is always available for resting between Half A & Half B!
	if room_id.contains("_ia1") and not spawned_heal_pod:
		var center := collision.get_spawn_center() if collision != null and collision.valid else Vector3.ZERO
		var pod_p := Vector2(center.x + 2.8, center.z + 2.4)
		if collision != null and collision.valid:
			pod_p = collision.find_nearest_walkable(pod_p)
		_spawn_recovery_pod(Vector3(pod_p.x, 0.0, pod_p.y))

	_sync_dark_room_state(true)


func _load_glb_child(parent: Node3D, glb_path: String) -> Node3D:
	if not glb_path.is_empty():
		var inst := PSZAssetLoader.instantiate_model(glb_path)
		if inst != null:
			parent.add_child(inst)
			PSZModManager.apply_3d_overrides(inst, glb_path)
			return inst
	return null


func _spawn_container(pos: Vector3, rot_y: float, glb_path: String) -> void:
	var n := Node3D.new()
	n.name = "FieldBox"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("hp", 1)
	_load_glb_child(n, glb_path)
	add_child(n)
	containers.append(n)


func _spawn_breakable_wall(pos: Vector3, rot_y: float, glb_path: String, links: Array = [], params_u16: Array = []) -> void:
	var n := Node3D.new()
	n.name = "BreakableWall"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("hp", 2)
	n.set_meta("half_w", 3.0)
	n.set_meta("half_d", 0.55)
	if not links.is_empty():
		n.set_meta("links", links)
	if not params_u16.is_empty():
		n.set_meta("params_u16", params_u16)
	_load_glb_child(n, glb_path)
	var lbl := Label3D.new()
	lbl.text = "CRACKED WALL [ATK]"
	lbl.position = Vector3(0.0, 2.0, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 16
	lbl.modulate = Color(1.0, 0.85, 0.45)
	n.add_child(lbl)
	add_child(n)
	breakable_walls.append(n)


func _add_warning_label(parent: Node3D, y_off: float = 2.0) -> Label3D:
	var lbl := Label3D.new()
	lbl.name = "WarningLabel"
	lbl.text = "!"
	lbl.position = Vector3(0.0, y_off, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 56
	lbl.pixel_size = 0.012
	lbl.modulate = Color(1.0, 0.42, 0.06)
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.0, 0.0, 0.0)
	lbl.visible = false
	parent.add_child(lbl)
	return lbl


func _apply_trap_shader_materials(root: Node, profiles: Dictionary, feature_tok: String = "") -> Dictionary:
	## Swap matching trap surfaces onto MIRROR_EFFECT_SHADER while preserving imported textures/tints.
	var all_mats: Array[ShaderMaterial] = []
	var feature_mats: Array[ShaderMaterial] = []
	if root == null:
		return {"all": all_mats, "feature": feature_mats}
	var queue: Array[Node] = [root]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var src := mi.mesh.surface_get_material(s) as StandardMaterial3D
					if src == null or src.albedo_texture == null:
						continue
					var tex_path := str(src.albedo_texture.resource_path).get_file().get_basename().to_lower()
					var mat_name := str(src.resource_name).to_lower()
					var matched_key := ""
					var matched_prof: Dictionary = {}
					for pk in profiles.keys():
						var pk_l := str(pk).to_lower()
						if tex_path.contains(pk_l) or mat_name.contains(pk_l):
							# Prefer longest key match (e.g. o0c_1_needle2 over o0c_1_needle)
							if pk_l.length() > matched_key.length():
								matched_key = pk_l
								matched_prof = profiles[pk]
					var smat := ShaderMaterial.new()
					smat.shader = MIRROR_EFFECT_SHADER
					smat.set_shader_parameter("albedo_texture", src.albedo_texture)
					smat.set_shader_parameter("albedo_tint", src.albedo_color)
					smat.set_shader_parameter("alpha_scissor", src.alpha_scissor_threshold if src.alpha_scissor_threshold > 0.0 else 0.5)
					smat.set_shader_parameter("uv_scale", matched_prof.get("uv_scale", Vector2.ONE))
					smat.set_shader_parameter("uv_offset", matched_prof.get("uv_offset", Vector2.ZERO))
					smat.set_shader_parameter("mirror_x", bool(matched_prof.get("mirror_x", false)))
					smat.set_shader_parameter("mirror_y", bool(matched_prof.get("mirror_y", false)))
					smat.set_shader_parameter("visibility_alpha", float(matched_prof.get("visibility_alpha", 1.0)))
					smat.set_shader_parameter("reveal_radius", float(matched_prof.get("reveal_radius", -1.0)))
					smat.set_shader_parameter("preserve_horizontal_faces", bool(matched_prof.get("preserve_horizontal_faces", false)))
					smat.set_shader_parameter("needle_spike_v_offset", float(matched_prof.get("needle_spike_v_offset", 0.0)))
					mi.set_surface_override_material(s, smat)
					all_mats.append(smat)
					if not feature_tok.is_empty():
						var ft_l := feature_tok.to_lower()
						if tex_path.contains(ft_l) or mat_name.contains(ft_l) or matched_key == ft_l:
							feature_mats.append(smat)
		for ch in cur.get_children():
			queue.append(ch)
	return {"all": all_mats, "feature": feature_mats}


func _spawn_bomb_container(pos: Vector3, rot_y: float, params_u16: Array = []) -> void:
	var n := Node3D.new()
	n.name = "BombBox"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("trap_state", "on")
	n.set_meta("timer", 0.0)
	n.set_meta("radius", BOMB_RADIUS)
	n.set_meta("dmg", BOMB_DAMAGE)
	if not params_u16.is_empty():
		n.set_meta("params_u16", params_u16)
	var vis := _load_glb_child(n, BOMBCONT_GLB)
	if vis != null:
		vis.name = "TrapVisual"
		_apply_trap_shader_materials(vis, {
			"o0c_0_bcont": {"uv_scale": Vector2.ONE, "uv_offset": Vector2.ZERO, "mirror_x": false, "mirror_y": false},
		})
	_add_warning_label(n, 1.8)
	add_child(n)
	bomb_containers.append(n)


func _spawn_switch(pos: Vector3, rot_y: float, glb_path: String, kind: String, links: Array) -> void:
	var n := Node3D.new()
	n.name = "SensorZone" if kind == "sensor" else "Switch"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("switch_kind", kind)
	n.set_meta("links", links)
	n.set_meta("activated", false)
	if kind == "sensor":
		n.set_meta("trigger_radius", 2.8)
	if not glb_path.is_empty():
		_load_glb_child(n, glb_path)
		var lbl := Label3D.new()
		lbl.name = "SwitchLabel"
		lbl.text = "SWITCH [STEP]" if kind == "floor" else "SWITCH [ATK]"
		lbl.position = Vector3(0.0, 1.55 if kind == "strike" else 0.95, 0.0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 16
		lbl.modulate = Color(1.0, 0.42, 0.35)
		n.add_child(lbl)
	add_child(n)
	switches.append(n)


static func _apply_switch_active_tint(sw: Node3D) -> void:
	var q: Array[Node] = [sw]
	while not q.is_empty():
		var cur: Node = q.pop_front()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var sm := mi.get_active_material(s)
					if sm is BaseMaterial3D:
						var dup := (sm as BaseMaterial3D).duplicate() as BaseMaterial3D
						dup.albedo_color = Color(0.45, 1.0, 0.65)
						if dup is StandardMaterial3D:
							(dup as StandardMaterial3D).emission_enabled = true
							(dup as StandardMaterial3D).emission = Color(0.18, 0.85, 0.42)
							(dup as StandardMaterial3D).emission_energy_multiplier = 0.75
						mi.set_surface_override_material(s, dup)
		for ch in cur.get_children():
			q.append(ch)


const GATE_LASER_MAT := "1_gatet2"
const GATE_LASER_V_OFFSET := -0.40  # Exact o0c_gate_0.ita.nsbta / o0c_gatet_0.ita.nsbta (0.0 - 0.3999)
const FENCE_LASER_MAT := "1_fence2"
const FENCE_LASER_V_OFFSET := -0.50  # Exact o0c_fence_0.ita.nsbta (-0.25 - 0.25)
const MSPACK_HOLO_MAT := "1_mspack1"
const MSPACK_ACTIVE_U_OFFSET := -0.25  # Exact o0c_mspack_1.ita.nsbta (tS: 0.0 - 0.25)

var _laser_scroll_phase: float = 0.0
var _mspack_scroll_phase: float = 0.0


static func apply_laser_uv_state(
	root: Node3D,
	target_mat_name: String,
	active: bool,
	active_v_offset: float,
	scroll_u: float = 0.0,
) -> StandardMaterial3D:
	## 1:1 Retail PSZ NSBTA UV-shift driver for laser barriers (o0c_gate, o0c_gatet, o0c_fence, o0c_fence4).
	## In the bind-pose .nsbmd, `1_gatet2` (V=[0.45,0.71]) and `1_fence2` (V=[0.25,0.75]) sit inside the
	## 100% transparent alpha=0 band of their textures (the OFF/unlocked pose). Applying the exact retail
	## .ita.nsbta V-offset (-0.40 for gates, -0.50 for fences) reveals the authentic red/purple laser bars!
	if root == null or not is_instance_valid(root):
		return null
	var meta_key := "laser_mat_" + target_mat_name
	if root.has_meta(meta_key):
		var cached := root.get_meta(meta_key) as StandardMaterial3D
		if cached != null:
			cached.uv1_offset = Vector3(scroll_u if active else 0.0, active_v_offset if active else 0.0, 0.0)
			return cached

	var found_mat: StandardMaterial3D = null
	var queue: Array[Node] = [root]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var base_mat := mi.mesh.surface_get_material(s)
					var mname := base_mat.resource_name if base_mat != null else ""
					if mname == target_mat_name or (target_mat_name == GATE_LASER_MAT and s == 0 and mname.contains("gate")) or (target_mat_name == FENCE_LASER_MAT and s == 0 and mname.contains("fence")):
						if found_mat == null:
							found_mat = StandardMaterial3D.new()
							found_mat.resource_name = target_mat_name
							if base_mat is BaseMaterial3D:
								found_mat.albedo_texture = (base_mat as BaseMaterial3D).albedo_texture
							found_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
							found_mat.albedo_color = Color.WHITE
							found_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
							found_mat.alpha_scissor_threshold = 0.5
							found_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
							found_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
							found_mat.uv1_offset = Vector3(scroll_u if active else 0.0, active_v_offset if active else 0.0, 0.0)
						mi.set_surface_override_material(s, found_mat)
		for ch in cur.get_children():
			queue.append(ch)
	if found_mat != null:
		root.set_meta("laser_mat_" + target_mat_name, found_mat)
	return found_mat


func _spawn_fence(pos: Vector3, rot_y: float, glb_path: String, is_box4: bool, links: Array) -> void:
	var n := Node3D.new()
	n.name = "LaserFence"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("links", links)
	n.set_meta("is_box4", is_box4)
	n.set_meta("half_w", 3.0)
	n.set_meta("half_d", 3.0 if is_box4 else 0.55)
	n.set_meta("active", true)
	_load_glb_child(n, glb_path)
	# Apply exact o0c_fence_0.ita.nsbta UV shift (-0.50 on 1_fence2) so purple laser beams render!
	apply_laser_uv_state(n, FENCE_LASER_MAT, true, FENCE_LASER_V_OFFSET, 0.0)
	add_child(n)
	fences.append(n)


static func apply_shock_fence_visual(sf: Node3D, is_on: bool, is_disabled: bool) -> void:
	## Keep physical posts visible at all times; toggle only the energy beam / tint!
	if sf == null or not is_instance_valid(sf):
		return
	var active := is_on and not is_disabled
	sf.visible = true
	var q: Array[Node] = [sf]
	while not q.is_empty():
		var cur: Node = q.pop_front()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var base_mat := mi.mesh.surface_get_material(s)
					var mname := base_mat.resource_name if base_mat != null else ""
					var is_beam := (mname == "1_dgfence2") or (s == 1 and mname.contains("dgf"))
					var dup := mi.get_surface_override_material(s) as StandardMaterial3D
					if dup == null:
						dup = StandardMaterial3D.new()
						if base_mat is BaseMaterial3D:
							dup.albedo_texture = (base_mat as BaseMaterial3D).albedo_texture
						dup.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if is_beam else BaseMaterial3D.SHADING_MODE_PER_PIXEL
						dup.cull_mode = BaseMaterial3D.CULL_DISABLED if is_beam else BaseMaterial3D.CULL_BACK
						dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						mi.set_surface_override_material(s, dup)
					if is_beam:
						dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						dup.albedo_color = Color(1.0, 0.92, 0.35, 0.92) if active else Color(0.25, 0.30, 0.38, 0.0)
					else:
						dup.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
						if is_disabled:
							dup.albedo_color = Color(0.35, 0.38, 0.44, 1.0)
						elif is_on:
							dup.albedo_color = Color(1.0, 0.65, 0.42, 1.0)
						else:
							dup.albedo_color = Color(0.58, 0.62, 0.68, 1.0)
		for ch in cur.get_children():
			q.append(ch)


func _spawn_shock_fence(pos: Vector3, rot_y: float, glb_path: String, disable_links: Array, trip_links: Array = [], is_tripwire: bool = false) -> void:
	var n := Node3D.new()
	n.name = "TripwireFence" if is_tripwire else "ShockFence"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("links", disable_links)
	n.set_meta("trip_links", trip_links)
	n.set_meta("is_tripwire", is_tripwire)
	n.set_meta("is_on", true)
	n.set_meta("disabled", false)
	n.set_meta("tripped", false)
	n.set_meta("zap_cd", 0.0)
	n.set_meta("half_w", 3.0)
	n.set_meta("half_d", 0.48)
	n.set_meta("phase_off", float(shock_fences.size()) * 1.4)
	_load_glb_child(n, glb_path)
	apply_shock_fence_visual(n, true, false)
	add_child(n)
	shock_fences.append(n)


func _spawn_turret(pos: Vector3, rot_y: float, glb_path: String, disable_links: Array, wake_links: Array = []) -> void:
	var n := Node3D.new()
	n.name = "AutoTurret"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("hp", 3)
	n.set_meta("links", disable_links)
	n.set_meta("wake_links", wake_links)
	var starts_awake := wake_links.is_empty()
	n.set_meta("awake", starts_awake)
	n.set_meta("disabled", false)
	n.set_meta("turret_state", "on")
	n.set_meta("state_timer", 0.0)
	n.set_meta("spin_remaining", 0.0)
	n.set_meta("fire_cd", 0.0)
	var vis := _load_glb_child(n, glb_path)
	if vis != null:
		vis.name = "TrapVisual"
	_add_warning_label(n, 2.0)
	var lbl := Label3D.new()
	lbl.name = "TurretLabel"
	lbl.text = "TURRET" if starts_awake else "TURRET [STANDBY]"
	lbl.position = Vector3(0.0, 1.65, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 15
	lbl.modulate = Color(1.0, 0.5, 0.25) if starts_awake else Color(0.68, 0.72, 0.78)
	n.add_child(lbl)
	add_child(n)
	turrets.append(n)


func _spawn_key(pos: Vector3) -> void:
	var n := Node3D.new()
	n.name = "RoomKey"
	n.position = pos
	_load_glb_child(n, KEY_GLB)
	var lbl := Label3D.new()
	lbl.text = "KEY"
	lbl.position = Vector3(0.0, 1.55, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 18
	lbl.modulate = Color(1.0, 0.92, 0.35)
	n.add_child(lbl)
	add_child(n)
	keys.append(n)


static func apply_mspack_visual(mp: Node3D, is_active: bool, scroll_v: float = 0.0) -> StandardMaterial3D:
	## 1:1 Retail PSZ Message Pack (KIND 24 @ 0x020ecb48, o0c_mspack.imd.nsbmd + o0c_mspack_1.ita.nsbta):
	##   - Inactive (enemies alive, state[0]): static dimmed standby hologram (u_offset=0.0, no scroll)
	##   - Active (room cleared, state[1]): o0c_mspack_1.ita.nsbta (u_offset=-0.25, continuous vertical tT scroll!)
	if mp == null or not is_instance_valid(mp):
		return null
	var meta_key := "mspack_holo_mat"
	var holo_mat: StandardMaterial3D = null
	if mp.has_meta(meta_key):
		holo_mat = mp.get_meta(meta_key) as StandardMaterial3D
	if holo_mat == null:
		var queue: Array[Node] = [mp]
		while not queue.is_empty():
			var cur: Node = queue.pop_front()
			if cur is MeshInstance3D:
				var mi := cur as MeshInstance3D
				if mi.mesh != null:
					for s in range(mi.mesh.get_surface_count()):
						var base_mat := mi.mesh.surface_get_material(s)
						var mname := base_mat.resource_name if base_mat != null else ""
						if mname == MSPACK_HOLO_MAT or (s == 1 and mname.contains("mspack")):
							if holo_mat == null:
								holo_mat = StandardMaterial3D.new()
								holo_mat.resource_name = MSPACK_HOLO_MAT
								if base_mat is BaseMaterial3D:
									holo_mat.albedo_texture = (base_mat as BaseMaterial3D).albedo_texture
								holo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
								holo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
								holo_mat.alpha_scissor_threshold = 0.5
								holo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
								holo_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
							mi.set_surface_override_material(s, holo_mat)
			for ch in cur.get_children():
				queue.append(ch)
		if holo_mat != null:
			mp.set_meta(meta_key, holo_mat)
	if holo_mat != null:
		if is_active:
			holo_mat.albedo_color = Color(0.62, 0.96, 1.0)
			holo_mat.uv1_offset = Vector3(MSPACK_ACTIVE_U_OFFSET, scroll_v, 0.0)
		else:
			holo_mat.albedo_color = Color(0.28, 0.36, 0.45)
			holo_mat.uv1_offset = Vector3(0.0, 0.0, 0.0)
	var lbl := mp.get_node_or_null("MessagePackLabel") as Label3D
	if lbl != null:
		lbl.text = "MESSAGE PACK [A]" if is_active else "MESSAGE PACK [CLEAR ROOM]"
		lbl.modulate = Color(0.45, 0.92, 1.0) if is_active else Color(0.55, 0.60, 0.68)
	return holo_mat


func _spawn_message_pack(pos: Vector3, rot_y: float, log_idx: int) -> void:
	var n := Node3D.new()
	n.name = "MessagePack"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("log_text", MSPACK_LOGS[log_idx % MSPACK_LOGS.size()])
	n.set_meta("active", false)
	_load_glb_child(n, MSPACK_GLB)
	var lbl := Label3D.new()
	lbl.name = "MessagePackLabel"
	lbl.text = "MESSAGE PACK [CLEAR ROOM]"
	lbl.position = Vector3(0.0, 2.3, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 16
	lbl.modulate = Color(0.55, 0.60, 0.68)
	n.add_child(lbl)
	apply_mspack_visual(n, false, 0.0)
	add_child(n)
	message_packs.append(n)


func _spawn_decorative_warp(pos: Vector3, rot_y: float, glb_path: String, tag: String) -> Node3D:
	var n := Node3D.new()
	var clean_tag := tag.replace(" ", "")
	n.name = clean_tag
	n.set_meta("warp_kind", clean_tag)
	n.position = pos
	n.rotation.y = rot_y
	_load_glb_child(n, glb_path)
	add_child(n)
	decorative_warps.append(n)
	return n


func _spawn_critter(pos: Vector3, glb_path: String) -> void:
	var n := Node3D.new()
	n.name = "Critter"
	n.position = Vector3(pos.x, maxf(1.2, pos.y + 1.4), pos.z)
	n.set_meta("home", n.position)
	n.set_meta("phase", randf() * TAU)
	_load_glb_child(n, glb_path)
	add_child(n)
	ambient_critters.append(n)


static func _resolve_fse_kind(area_code: String, params_u16: Array = [], entry: Dictionary = {}) -> String:
	var ek := str(entry.get("fse_kind", ""))
	if not ek.is_empty():
		return ek
	if params_u16.size() >= 17:
		var sel := int(params_u16[16]) & 0xFF
		match sel:
			0, 4: return "shadow_0"
			1: return "poison_0"
			2: return "slow_0"
			3: return "mist_0"
	var p := get_fse_glb_for_area(area_code)
	return p.get_file().get_basename()


func _spawn_fse_ambient(pos: Vector3, rot_y: float, area_code: String, params_u16: Array = [], entry: Dictionary = {}) -> void:
	var fse_kind := _resolve_fse_kind(area_code, params_u16, entry)
	var act_links: Array[int] = []
	var deact_links: Array[int] = []
	if entry.has("activate_links"):
		for lid in entry.get("activate_links", []):
			var iv := int(lid)
			if iv >= 50 and iv < 65535 and not act_links.has(iv):
				act_links.append(iv)
	else:
		act_links = _extract_u16_links(params_u16, 0, 8)
	if entry.has("deactivate_links"):
		for lid in entry.get("deactivate_links", []):
			var iv := int(lid)
			if iv >= 50 and iv < 65535 and not deact_links.has(iv):
				deact_links.append(iv)
	else:
		deact_links = _extract_u16_links(params_u16, 8, 16)
	var strength := int(entry.get("fse_strength", (int(params_u16[16]) >> 8) & 0xFF if params_u16.size() >= 17 else 0))
	var starts_active := act_links.is_empty()

	var n := Node3D.new()
	n.name = "StageFSE_%s" % fse_kind
	n.position = Vector3(pos.x, maxf(0.2, pos.y), pos.z)
	n.rotation.y = rot_y
	n.set_meta("fse_kind", fse_kind)
	n.set_meta("fse_strength", strength)
	n.set_meta("activate_links", act_links)
	n.set_meta("deactivate_links", deact_links)
	n.set_meta("active", starts_active)
	if not params_u16.is_empty():
		n.set_meta("params_u16", params_u16)
	var fse_glb := FSE_DIR + fse_kind + ".glb"
	if not PSZAssetLoader.exists(fse_glb):
		fse_glb = get_fse_glb_for_area(area_code)
	var inst := _load_glb_child(n, fse_glb)
	if (fse_kind == "snow_0" or area_code == "03") and inst != null:
		var uvanim := PSZStageUVAnimator.attach_effect(inst, "snow_0")
		if uvanim != null:
			uvanim.configure_beam_material("defaultMat2", false)
	n.visible = starts_active or fse_kind != "shadow_0"
	add_child(n)
	fse_effects.append(n)
	_fse_controllers.append({
		"node": n,
		"kind": fse_kind,
		"strength": strength,
		"activate_links": act_links,
		"deactivate_links": deact_links,
		"active": starts_active,
		"level": 1.0 if starts_active else 0.0,
	})


func _spawn_trap_ball(pos: Vector3, rot_y: float, sub_id: int, params_u16: Array = []) -> Node3D:
	## Retail 0x13 Elemental TrapBall (Class 17 / 0x1c13):
	##   elem_idx 0=Heal (50% max HP, never disarmable), 1=Heat (Burn), 2=Light (Confuse), 3=Ice (Freeze).
	var elem_idx := clampi(sub_id & 3, 0, 3)
	var labels: Array[String] = ["HEAL TRAP", "HEAT TRAP", "LIGHT TRAP", "ICE TRAP"]
	var statuses: Array[String] = ["", "Burn", "Confuse", "Freeze"]
	var n := Node3D.new()
	n.name = "TrapBall_%d" % elem_idx
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("trap_kind", "trap_ball")
	n.set_meta("trap_label", labels[elem_idx])
	n.set_meta("elem_idx", elem_idx)
	n.set_meta("trap_dmg", 0 if elem_idx == 0 else (15 + _difficulty_idx * 10))
	n.set_meta("trap_status", statuses[elem_idx])
	n.set_meta("trap_radius", TRAPBALL_TRIGGER_RADIUS)
	n.set_meta("blast_radius", TRAPBALL_BLAST_RADIUS)
	n.set_meta("concealed", true)
	n.set_meta("one_shot", true)
	n.set_meta("breakable", elem_idx != 0)
	n.set_meta("trap_state", "dormant")
	n.set_meta("state_timer", 0.0)
	n.set_meta("fuse_timer", get_trapball_fuse_seconds(true, _difficulty_idx, elem_idx))
	n.set_meta("spent", false)
	n.set_meta("phase_off", float(traps.size()) * 1.15)
	n.set_meta("links", _extract_u16_links(params_u16, 0, 4))
	if not params_u16.is_empty():
		n.set_meta("params_u16", params_u16)
	n.visible = trap_vision_active
	var vis := _load_glb_child(n, TRAPBALL_MODELS[elem_idx])
	if vis != null:
		vis.name = "TrapVisual"
		vis.position.y = TRAPBALL_REST_HEIGHT
		_apply_trap_shader_materials(vis, {
			"o0s_1_trapb": {"uv_scale": Vector2.ONE, "uv_offset": Vector2.ZERO, "mirror_x": false, "mirror_y": false},
		})
	if elem_idx != 0:
		_add_warning_label(n, 3.0)
	add_child(n)
	traps.append(n)
	return n


func spawn_player_trap(pos: Vector3, elem_idx: int, damage: int = 40) -> Node3D:
	## Player-deployed CAST Trap Item (elem_idx 0=Heal, 1=Heat, 2=Light, 3=Ice).
	var eidx := clampi(elem_idx, 0, 3)
	var labels: Array[String] = ["HEAL TRAP", "HEAT TRAP", "LIGHT TRAP", "ICE TRAP"]
	var statuses: Array[String] = ["", "Burn", "Confuse", "Freeze"]
	var n := Node3D.new()
	n.name = "PlayerTrap_%d" % eidx
	n.position = pos
	n.set_meta("trap_kind", "player_trap")
	n.set_meta("trap_label", labels[eidx])
	n.set_meta("elem_idx", eidx)
	n.set_meta("trap_dmg", 0 if eidx == 0 else damage)
	n.set_meta("trap_status", statuses[eidx])
	n.set_meta("blast_radius", 4.2)
	n.set_meta("concealed", false)
	n.set_meta("one_shot", true)
	n.set_meta("breakable", false)
	n.set_meta("arm_timer", 0.35)
	n.set_meta("fuse_timer", get_trapball_fuse_seconds(false, _difficulty_idx, eidx))
	n.set_meta("spent", false)
	n.visible = true
	var vis := _load_glb_child(n, TRAPBALL_MODELS[eidx])
	if vis != null:
		vis.name = "TrapVisual"
		vis.position.y = 0.55
		_apply_trap_shader_materials(vis, {
			"o0s_1_trapb": {"uv_scale": Vector2.ONE, "uv_offset": Vector2.ZERO, "mirror_x": false, "mirror_y": false},
		})
	add_child(n)
	traps.append(n)
	return n


func _spawn_needler_trap(pos: Vector3, rot_y: float, params_u16: Array = []) -> Node3D:
	## Retail 0x15 Needler Sweep Trap (Class 19 / 0x1415: o0c_clay1, 120 deg / 12m directional sweep).
	var n := Node3D.new()
	n.name = "NeedlerTrap"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("trap_kind", "needler")
	n.set_meta("trap_label", "NEEDLER TRAP")
	n.set_meta("trap_dmg", NEEDLER_DAMAGE)
	n.set_meta("trap_status", "Needler")
	n.set_meta("trap_radius", NEEDLER_TRIGGER_RANGE)
	n.set_meta("concealed", false)
	n.set_meta("one_shot", false)
	n.set_meta("breakable", false)
	n.set_meta("trap_state", "on")
	n.set_meta("state_timer", 0.0)
	n.set_meta("hit_this_cycle", false)
	n.set_meta("spent", false)
	n.set_meta("links", _extract_u16_links(params_u16, 0, 4))
	if not params_u16.is_empty():
		n.set_meta("params_u16", params_u16)
	var vis := _load_glb_child(n, CLAY_GLB)
	if vis != null:
		vis.name = "TrapVisual"
		var res := _apply_trap_shader_materials(vis, {
			"o0s_1_trapc01": {"uv_scale": Vector2.ONE, "uv_offset": Vector2.ZERO, "mirror_x": false, "mirror_y": false},
			"o0s_0_trapc02": {"uv_scale": Vector2.ONE, "uv_offset": Vector2(0.0, -0.92), "mirror_x": false, "mirror_y": false, "visibility_alpha": 0.0, "reveal_radius": 0.0},
		}, "o0s_0_trapc02")
		n.set_meta("all_mats", res["all"])
		n.set_meta("fan_mats", res["feature"])
	_add_warning_label(n, 2.0)
	add_child(n)
	traps.append(n)
	return n


func _spawn_bear_trap(pos: Vector3, rot_y: float, params_u16: Array = []) -> Node3D:
	## Retail 0x27 Capture/Bear Trap (Class 33 / 0x1427: o0c_torabasami).
	var n := Node3D.new()
	n.name = "BearTrap"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("trap_kind", "bear")
	n.set_meta("trap_label", "CAPTURE TRAP")
	n.set_meta("trap_dmg", BEAR_DAMAGE)
	n.set_meta("trap_status", "")
	n.set_meta("half_extent", BEAR_HALF_EXTENT)
	n.set_meta("concealed", true)
	n.set_meta("one_shot", true)
	n.set_meta("breakable", true)
	n.set_meta("trap_state", "off")
	n.set_meta("state_timer", 0.0)
	n.set_meta("spent", false)
	n.set_meta("links", _extract_u16_links(params_u16, 0, 4))
	if not params_u16.is_empty():
		n.set_meta("params_u16", params_u16)
	n.visible = trap_vision_active
	var vis := _load_glb_child(n, BEARTRAP_GLB)
	if vis != null:
		vis.name = "TrapVisual"
		var res := _apply_trap_shader_materials(vis, {
			"o0c_1_tora1": {"uv_scale": Vector2.ONE, "uv_offset": Vector2.ZERO, "mirror_x": false, "mirror_y": false, "visibility_alpha": 0.0},
			"o0c_1_tora2": {"uv_scale": Vector2.ONE, "uv_offset": Vector2.ZERO, "mirror_x": false, "mirror_y": false},
		}, "o0c_1_tora1")
		n.set_meta("prong_mats", res["feature"])
	_add_warning_label(n, 1.8)
	add_child(n)
	traps.append(n)
	return n


func _spawn_floor_plate_trap(pos: Vector3, rot_y: float, sub_id: int, params_u16: Array = []) -> Node3D:
	## Retail 0x28 Floor Spike (sub=0: o0c_needle, 3.0m) & Poison Floor Trap (sub=1: o0c_poisonm, 6.1m).
	var is_poison := (sub_id == 1)
	var n := Node3D.new()
	n.name = "PoisonTrap" if is_poison else "NeedleTrap"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("trap_kind", "poison" if is_poison else "spikes")
	n.set_meta("trap_label", "POISON TRAP" if is_poison else "SPIKE TRAP")
	n.set_meta("trap_dmg", FLOOR_TRAP_DAMAGE)
	n.set_meta("trap_status", "Poison" if is_poison else "")
	n.set_meta("half_extent", POISON_HALF_EXTENT if is_poison else NEEDLE_HALF_EXTENT)
	n.set_meta("concealed", false)
	n.set_meta("one_shot", false)
	n.set_meta("breakable", false)
	n.set_meta("trap_state", "on")
	n.set_meta("spikes_up", true)
	n.set_meta("phase_left", FLOOR_TRAP_EXTENDED_TIME)
	n.set_meta("hit_this_cycle", false)
	n.set_meta("spent", false)
	n.set_meta("links", _extract_u16_links(params_u16, 0, 4))
	if not params_u16.is_empty():
		n.set_meta("params_u16", params_u16)
	var vis := _load_glb_child(n, POISONM_GLB if is_poison else NEEDLE_GLB)
	if vis != null:
		vis.name = "TrapVisual"
		var profiles := {
			"o0c_1_poisonm": {"uv_scale": Vector2.ONE, "uv_offset": Vector2.ZERO, "mirror_x": false, "mirror_y": false},
			"o0c_1_poisonm2": {"uv_scale": Vector2.ONE, "uv_offset": Vector2.ZERO, "mirror_x": false, "mirror_y": false, "preserve_horizontal_faces": true, "needle_spike_v_offset": 0.0, "visibility_alpha": 1.0},
		} if is_poison else {
			"o0c_1_needle": {"uv_scale": Vector2.ONE, "uv_offset": Vector2.ZERO, "mirror_x": false, "mirror_y": false},
			"o0c_1_needle2": {"uv_scale": Vector2.ONE, "uv_offset": Vector2.ZERO, "mirror_x": false, "mirror_y": false, "preserve_horizontal_faces": true, "needle_spike_v_offset": -0.5, "visibility_alpha": 1.0},
		}
		var feature_tex := "o0c_1_poisonm2" if is_poison else "o0c_1_needle2"
		var res := _apply_trap_shader_materials(vis, profiles, feature_tex)
		n.set_meta("spike_mats", res["feature"])
	add_child(n)
	traps.append(n)
	return n


func _spawn_trap_glb(pos: Vector3, rot_y: float, glb_path: String, label_txt: String, dmg: int, status: String, radius: float, concealed: bool = false, params_u16: Array = [], one_shot: bool = true, breakable: bool = true, trap_kind: String = "mine") -> void:
	## Backwards-compatible generic trap spawner (used by direct legacy unit tests).
	var n := Node3D.new()
	n.name = "StageTrap"
	n.position = pos
	n.rotation.y = rot_y
	n.set_meta("trap_label", label_txt)
	n.set_meta("trap_dmg", dmg)
	n.set_meta("trap_status", status)
	n.set_meta("trap_radius", radius)
	n.set_meta("concealed", concealed)
	n.set_meta("one_shot", one_shot)
	n.set_meta("breakable", breakable)
	n.set_meta("trap_kind", trap_kind)
	n.set_meta("trap_state", "on")
	n.set_meta("spent", false)
	n.set_meta("cd", 0.0)
	n.set_meta("phase_off", float(traps.size()) * 1.15)
	n.set_meta("spikes_up", true)
	var disable_links := _extract_u16_links(params_u16, 0, 4)
	n.set_meta("links", disable_links)
	if not params_u16.is_empty():
		n.set_meta("params_u16", params_u16)
	n.visible = trap_vision_active if concealed else true
	var vis := _load_glb_child(n, glb_path)
	if vis != null:
		vis.name = "TrapVisual"
	add_child(n)
	traps.append(n)


func spawn_treasure_chest(pos: Vector3, is_boss_chest: bool = false, is_rare_room: bool = false) -> Node3D:
	# Authentic PSZ Room-Clear / Boss Treasure Chest (o0c_trebox.glb)
	# Spawns CLOSED with its rigged `huta` lid bone intact (`Y=0..1.04m`);
	# when hit/opened, `huta` scales to 0 (o0c_trebox_1.ica.nsbca) leaving the open chest base on the floor!
	var n := Node3D.new()
	n.name = "TreasureChest"
	n.position = pos
	n.set_meta("is_boss_chest", is_boss_chest)
	n.set_meta("is_rare_room", is_rare_room)
	n.set_meta("opened", false)
	var inst := _load_glb_child(n, TREBOX_GLB)
	if inst != null:
		if is_boss_chest or is_rare_room:
			inst.scale = Vector3(1.18, 1.18, 1.18)
		var skel := _find_skel(inst)
		if skel != null:
			var huta_idx := skel.find_bone("huta")
			if huta_idx >= 0:
				skel.set_bone_pose_scale(huta_idx, Vector3.ONE)
	var lbl := Label3D.new()
	lbl.name = "ChestLabel"
	lbl.text = "★ BOSS CHEST [ATK / A]" if is_boss_chest else ("★ RARE CHEST [ATK / A]" if is_rare_room else "★ CLEAR CHEST [ATK / A]")
	lbl.position = Vector3(0.0, 1.55, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 20
	lbl.modulate = Color(1.0, 0.86, 0.25) if (is_boss_chest or is_rare_room) else Color(0.45, 1.0, 0.85)
	n.add_child(lbl)
	add_child(n)
	treasure_chests.append(n)
	return n


func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f := _find_skel(c)
		if f != null:
			return f
	return null


func apply_healpod_visual(pod: Node3D, is_active: bool, scroll_v: float = 0.0) -> BaseMaterial3D:
	# Mirror-baked o0c_healhp.glb (`0_h`) has vertex U in [-0.2344..+0.1172] over [0..0.25 GREY | 0.25..0.75 BLUE | 0.75..1.0 GREY]:
	#   Active (unused): uv1_offset.x = 0.5 -> U shifts to [0.2656..0.6172] strictly inside vivid BLUE band!
	#   Used (depleted): uv1_offset.x = 0.0 -> U remains [-0.2344..+0.1172] strictly inside GREY band!
	var meta_key := "_healpod_mat"
	var mat: BaseMaterial3D = (pod.get_meta(meta_key) as BaseMaterial3D) if pod.has_meta(meta_key) else null
	if mat == null:
		var queue: Array[Node] = [pod]
		while not queue.is_empty():
			var cur: Node = queue.pop_front()
			if cur is MeshInstance3D:
				var mi := cur as MeshInstance3D
				if mi.mesh != null:
					for s in range(mi.mesh.get_surface_count()):
						var sm := mi.get_active_material(s)
						if sm is BaseMaterial3D:
							if mat == null:
								mat = (sm as BaseMaterial3D).duplicate() as BaseMaterial3D
								mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
								mat.cull_mode = BaseMaterial3D.CULL_DISABLED
								mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
							mi.set_surface_override_material(s, mat)
			for ch in cur.get_children():
				queue.append(ch)
		if mat != null:
			pod.set_meta(meta_key, mat)
	if mat != null:
		if is_active:
			mat.uv1_offset = Vector3(0.5, fposmod(scroll_v, 1.0), 0.0)
			mat.albedo_color = Color.WHITE
		else:
			mat.uv1_offset = Vector3(0.0, 0.0, 0.0)
			mat.albedo_color = Color(0.82, 0.85, 0.88)
	var lbl := pod.get_node_or_null("HealPodLabel") as Label3D
	if lbl != null:
		lbl.text = "HEAL POD" if is_active else "HEAL POD (USED)"
		lbl.modulate = Color(0.32, 0.95, 1.0) if is_active else Color(0.58, 0.62, 0.66)
	return mat


func _spawn_recovery_pod(pos: Vector3) -> void:
	# Pure authentic retail PSZ Heal Pod (type=0x18 -> o0c_healhp.glb, glowing blue -> grey once used!)
	var n := Node3D.new()
	n.name = "HealPod"
	n.position = pos
	n.set_meta("used", false)
	var crystal := Node3D.new()
	crystal.name = "HealCrystal"
	_load_glb_child(crystal, HEALPOD_GLB)
	n.add_child(crystal)
	var lbl := Label3D.new()
	lbl.name = "HealPodLabel"
	lbl.text = "HEAL POD"
	lbl.position = Vector3(0.0, 1.55, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 18
	lbl.modulate = Color(0.32, 0.95, 1.0)
	n.add_child(lbl)
	apply_healpod_visual(n, true, 0.0)
	add_child(n)
	recovery_pods.append(n)


func has_nearby_chest(origin: Vector3, max_dist: float = 2.4) -> bool:
	for raw_t in treasure_chests:
		var t := raw_t as Node3D
		if t != null and is_instance_valid(t) and not bool(t.get_meta("opened", false)) and origin.distance_to(t.position) <= max_dist:
			return true
	return false


func has_nearby_mspack(origin: Vector3, max_dist: float = 2.2) -> bool:
	for raw_m in message_packs:
		var m := raw_m as Node3D
		if m != null and is_instance_valid(m) and bool(m.get_meta("active", false)) and origin.distance_to(m.position) <= max_dist:
			return true
	return false


func try_read_nearby_mspack(origin: Vector3, max_dist: float = 2.2) -> bool:
	for raw_m in message_packs:
		var m := raw_m as Node3D
		if m != null and is_instance_valid(m) and bool(m.get_meta("active", false)) and origin.distance_to(m.position) <= max_dist:
			message_pack_read.emit(str(m.get_meta("log_text", MSPACK_LOGS[0])))
			return true
	return false


func try_open_nearby_chest(origin: Vector3, max_dist: float = 2.4) -> bool:
	for raw_t in treasure_chests.duplicate():
		var t := raw_t as Node3D
		if t == null or not is_instance_valid(t):
			treasure_chests.erase(raw_t)
			continue
		if bool(t.get_meta("opened", false)):
			continue
		if origin.distance_to(t.position) <= max_dist:
			_break_chest(t)
			return true
	return false


func _break_chest(t: Node3D) -> void:
	if bool(t.get_meta("opened", false)):
		return
	var bpos: Vector3 = t.position
	var is_boss := bool(t.get_meta("is_boss_chest", false))
	var is_rare := bool(t.get_meta("is_rare_room", false))
	t.set_meta("opened", true)
	treasure_chests.erase(t)
	# Exact retail o0c_trebox_1.ica.nsbca: scale `huta` lid bone to 0 while keeping open chest base on floor!
	var skel := _find_skel(t)
	if skel != null:
		var huta_idx := skel.find_bone("huta")
		if huta_idx >= 0:
			skel.set_bone_pose_scale(huta_idx, Vector3.ZERO)
	var lbl := t.get_node_or_null("ChestLabel") as Label3D
	if lbl != null:
		lbl.visible = false
	treasure_chest_opened.emit(bpos, is_boss, is_rare)


func _activate_switch(sw: Node3D) -> void:
	if bool(sw.get_meta("activated", false)):
		return
	sw.set_meta("activated", true)
	var kind := str(sw.get_meta("switch_kind", "strike"))
	var links: Array = sw.get_meta("links", [])
	if kind == "sensor":
		# 0x1b Proximity Sensor / Tripwire: fires sensor signal (wakes linked turrets, never disables fences or destroys turrets)
		for lid in links:
			_trigger_links[int(lid)] = true
		var woken := _refresh_linked_objects()
		if woken > 0:
			sensor_triggered.emit(woken)
		return
	var lbl := sw.get_node_or_null("SwitchLabel") as Label3D
	if lbl != null:
		lbl.text = "SWITCH [ON]"
		lbl.modulate = Color(0.32, 1.0, 0.55)
	_apply_switch_active_tint(sw)
	for lid in links:
		_activated_links[int(lid)] = true
	_refresh_linked_objects()
	switch_activated.emit(links)


static func _all_links_in_map(req_links: Array, link_map: Dictionary) -> bool:
	if req_links.is_empty():
		return false
	for lid in req_links:
		if not link_map.has(int(lid)):
			return false
	return true


func _refresh_linked_fences() -> int:
	return _refresh_linked_objects()


func _refresh_linked_objects() -> int:
	var turrets_woken := 0
	for raw_f in fences.duplicate():
		var f := raw_f as Node3D
		if f == null or not is_instance_valid(f):
			fences.erase(raw_f)
			continue
		var flinks: Array = f.get_meta("links", [])
		# Strict AND logic: ALL required link IDs on a laser fence must be activated before dropping lasers!
		if _all_links_in_map(flinks, _activated_links):
			f.set_meta("active", false)
			# Keep physical fence posts visible; toggle OFF only the purple laser beams (1_fence2 -> alpha=0 band)!
			f.visible = true
			apply_laser_uv_state(f, FENCE_LASER_MAT, false, FENCE_LASER_V_OFFSET, 0.0)
			fences.erase(f)

	for raw_sf in shock_fences.duplicate():
		var sf := raw_sf as Node3D
		if sf == null or not is_instance_valid(sf):
			shock_fences.erase(raw_sf)
			continue
		var sflinks: Array = sf.get_meta("links", [])
		if _all_links_in_map(sflinks, _activated_links):
			sf.set_meta("disabled", true)
			sf.set_meta("is_on", false)
			apply_shock_fence_visual(sf, false, true)
			shock_fences.erase(sf)

	for raw_tu in turrets.duplicate():
		var tu := raw_tu as Node3D
		if tu == null or not is_instance_valid(tu):
			turrets.erase(raw_tu)
			continue
		var dlinks: Array = tu.get_meta("links", [])
		if _all_links_in_map(dlinks, _activated_links):
			tu.set_meta("disabled", true)
			tu.set_meta("awake", false)
			var tlbl := tu.get_node_or_null("TurretLabel") as Label3D
			if tlbl != null:
				tlbl.text = "TURRET [OFF]"
				tlbl.modulate = Color(0.52, 0.56, 0.62)
			turrets.erase(tu)
			continue
		if not bool(tu.get_meta("awake", true)):
			var wlinks: Array = tu.get_meta("wake_links", [])
			for wl in wlinks:
				var wlid := int(wl)
				if _trigger_links.has(wlid) or _activated_links.has(wlid):
					tu.set_meta("awake", true)
					turrets_woken += 1
					var tlbl := tu.get_node_or_null("TurretLabel") as Label3D
					if tlbl != null:
						tlbl.text = "TURRET"
						tlbl.modulate = Color(1.0, 0.5, 0.25)
					break

	for raw_tr in traps.duplicate():
		var tr := raw_tr as Node3D
		if tr == null or not is_instance_valid(tr):
			traps.erase(raw_tr)
			continue
		var tr_links: Array = tr.get_meta("links", [])
		if _all_links_in_map(tr_links, _activated_links):
			var tpos := tr.position
			var tlbl := str(tr.get_meta("trap_label", "Trap"))
			traps.erase(tr)
			tr.queue_free()
			trap_disarmed.emit(tpos, tlbl)

	# Update 0x1D Field Scene Effect / Dark Room controllers (activate_links & deactivate_links)
	if not _fse_controllers.is_empty():
		var combined_links: Dictionary = _activated_links.duplicate()
		for k in _trigger_links.keys():
			combined_links[int(k)] = true
		for ctrl in _fse_controllers:
			var act_links: Array = ctrl.get("activate_links", [])
			var deact_links: Array = ctrl.get("deactivate_links", [])
			if not deact_links.is_empty() and _all_links_in_map(deact_links, combined_links):
				ctrl["active"] = false
			elif not act_links.is_empty() and _all_links_in_map(act_links, combined_links):
				ctrl["active"] = true
			var fn: Node3D = ctrl.get("node", null) as Node3D
			if fn != null and is_instance_valid(fn):
				fn.set_meta("active", bool(ctrl.get("active", false)))
	return turrets_woken


func _sync_dark_room_state(force_emit: bool = false, delta: float = -1.0) -> void:
	var any_active := false
	var max_lvl := 0.0
	for ctrl in _fse_controllers:
		if str(ctrl.get("kind", "")) != "shadow_0":
			continue
		var act := bool(ctrl.get("active", false))
		var target := 1.0 if act else 0.0
		var lvl := float(ctrl.get("level", target))
		if delta >= 0.0:
			var step := delta / maxf(0.05, FSE_DARK_FADE_SECONDS)
			if lvl < target:
				lvl = minf(target, lvl + step)
			elif lvl > target:
				lvl = maxf(target, lvl - step)
		else:
			lvl = target
		ctrl["level"] = lvl
		var fn: Node3D = ctrl.get("node", null) as Node3D
		if fn != null and is_instance_valid(fn):
			fn.visible = lvl > 0.01
		if act:
			any_active = true
		if lvl > max_lvl:
			max_lvl = lvl
	var changed := force_emit or any_active != _dark_room_active or absf(max_lvl - _dark_room_level) > 0.0001
	_dark_room_active = any_active
	_dark_room_level = max_lvl
	if changed:
		dark_room_changed.emit(_dark_room_level, _dark_room_level <= 0.01)


func unlock_room_clear_barriers() -> void:
	# Drop laser beams on any unlinked room-clear fences while keeping physical posts standing!
	for raw_f in fences.duplicate():
		var f := raw_f as Node3D
		if f == null or not is_instance_valid(f):
			fences.erase(raw_f)
			continue
		var flinks: Array = f.get_meta("links", [])
		if flinks.is_empty():
			f.set_meta("active", false)
			f.visible = true
			apply_laser_uv_state(f, FENCE_LASER_MAT, false, FENCE_LASER_V_OFFSET, 0.0)
			fences.erase(f)

	# Activate all Message Packs (KIND 24 @ 0x020ecb48 state[0] -> state[1]: o0c_mspack_1.ita.nsbta!)
	for raw_m in message_packs:
		var m := raw_m as Node3D
		if m != null and is_instance_valid(m):
			m.set_meta("active", true)
			apply_mspack_visual(m, true, _mspack_scroll_phase)


func register_doorway_gate(gate_node: Node3D, half_w: float = 3.2, half_d: float = 0.65) -> void:
	if gate_node == null or not is_instance_valid(gate_node):
		return
	gate_node.set_meta("half_w", half_w)
	gate_node.set_meta("half_d", half_d)
	gate_node.set_meta("active", true)
	apply_laser_uv_state(gate_node, GATE_LASER_MAT, true, GATE_LASER_V_OFFSET, 0.0)
	if not doorway_gates.has(gate_node):
		doorway_gates.append(gate_node)


func set_doorway_gate_active(gate_node: Node3D, is_active: bool) -> void:
	if gate_node == null or not is_instance_valid(gate_node):
		return
	gate_node.set_meta("active", is_active)
	# Authentic retail PSZ (KIND 0 @ 0x020ec8b0 state[2]):
	# Keep the physical gate posts standing in the doorway and switch `1_gatet2` from
	# o0c_gate_0.ita.nsbta (active_v_offset=-0.40, red laser bars ON) to o0c_gate_1.ita.nsbta (0.0, lasers OFF)!
	gate_node.visible = true
	apply_laser_uv_state(gate_node, GATE_LASER_MAT, is_active, GATE_LASER_V_OFFSET, _laser_scroll_phase)
	if not is_active:
		doorway_gates.erase(gate_node)
	elif not doorway_gates.has(gate_node):
		doorway_gates.append(gate_node)


func set_area_warp_state(aw: Node3D, unlocked: bool, is_victory_warp: bool = false) -> void:
	if aw == null or not is_instance_valid(aw):
		return
	var sub_id := int(aw.get_meta("sub_id", 0))
	var uvanim := aw.get_node_or_null("StageUVAnimator") as PSZStageUVAnimator
	if sub_id == 0:
		# o0s_warpm (Area/Mid Warp Gate): CYAN (0.50) & walkable when unlocked; RED (0.25) & solid barrier when locked!
		if uvanim != null:
			uvanim.set_channel_const("1_mat6", "trans_t", 0.5 if unlocked else 0.25)
		aw.set_meta("active", not unlocked)
		if not unlocked:
			if not warp_barriers.has(aw):
				warp_barriers.append(aw)
		else:
			warp_barriers.erase(aw)
	elif sub_id == 1:
		# Half B Boss Warp (special_e/o0s_warpb): bright cyan/white when unlocked, crimson tint when locked
		if uvanim != null:
			uvanim.set_material_albedo_color("1_mat3", Color(1.0, 1.0, 1.0, 1.0) if unlocked else Color(1.0, 0.28, 0.24, 1.0))


func resolve_barrier_collision(from_pos: Vector3, to_pos: Vector3) -> Vector3:
	# Physically block & smoothly wall-slide across active Laser Fences (0x0c), active Damage Shock Fences (0x25 sub=1),
	# unbroken Cracked Walls (0x03 sub=1), locked Doorway Gates (o0c_gate / o0c_gatet), and locked Area/Mid Warp Gates!
	var blockers: Array[Node3D] = []
	for f in fences:
		if is_instance_valid(f) and bool(f.get_meta("active", true)):
			blockers.append(f)
	for sf in shock_fences:
		if is_instance_valid(sf) and not bool(sf.get_meta("disabled", false)) and not bool(sf.get_meta("is_tripwire", false)) and bool(sf.get_meta("is_on", true)):
			blockers.append(sf)
	for w in breakable_walls:
		if is_instance_valid(w):
			blockers.append(w)
	for g in doorway_gates:
		if is_instance_valid(g) and bool(g.get_meta("active", true)):
			blockers.append(g)
	for wb in warp_barriers:
		if is_instance_valid(wb) and bool(wb.get_meta("active", true)):
			blockers.append(wb)
	var cur_to := to_pos
	for b in blockers:
		var local_from := (from_pos - b.global_position).rotated(Vector3.UP, -b.global_rotation.y)
		var local_to := (cur_to - b.global_position).rotated(Vector3.UP, -b.global_rotation.y)
		var hw := float(b.get_meta("half_w", 3.0))
		var hd := float(b.get_meta("half_d", 0.55))
		var is_box4 := bool(b.get_meta("is_box4", false))
		if is_box4:
			var pad := 0.35
			var was_inside := absf(local_from.x) < hw and absf(local_from.z) < hd
			if was_inside:
				local_to.x = clampf(local_to.x, -(hw - pad), hw - pad)
				local_to.z = clampf(local_to.z, -(hd - pad), hd - pad)
				cur_to = Vector3(local_to.x, cur_to.y, local_to.z).rotated(Vector3.UP, b.global_rotation.y) + Vector3(b.global_position.x, 0.0, b.global_position.z)
			elif absf(local_to.x) < hw + pad and absf(local_to.z) < hd + pad:
				if absf(local_from.z) >= hd + pad:
					local_to.z = (hd + pad) if local_from.z >= 0.0 else -(hd + pad)
				elif absf(local_from.x) >= hw + pad:
					local_to.x = (hw + pad) if local_from.x >= 0.0 else -(hw + pad)
				else:
					local_to.z = local_from.z
					local_to.x = local_from.x
				cur_to = Vector3(local_to.x, cur_to.y, local_to.z).rotated(Vector3.UP, b.global_rotation.y) + Vector3(b.global_position.x, 0.0, b.global_position.z)
		else:
			var mx := hw + 0.25
			var mz := hd + 0.36
			if absf(local_to.x) < mx and absf(local_to.z) < mz:
				if absf(local_from.z) >= mz:
					# Wall-slide along the barrier face instead of halting lateral velocity!
					local_to.z = mz if local_from.z >= 0.0 else -mz
				elif absf(local_from.x) >= mx:
					local_to.x = mx if local_from.x >= 0.0 else -mx
				else:
					continue  # Already overlapping -> never trap player
				cur_to = Vector3(local_to.x, cur_to.y, local_to.z).rotated(Vector3.UP, b.global_rotation.y) + Vector3(b.global_position.x, 0.0, b.global_position.z)
	return cur_to


func _pos_in_cone(origin: Vector3, obj_pos: Vector3, reach: float, pad: float, forward: Vector3, min_dot: float, use_cone: bool) -> bool:
	var diff := obj_pos - origin
	diff.y = 0.0
	var dist := diff.length()
	if dist > reach + pad:
		return false
	if use_cone and dist > 0.25:
		return forward.dot(diff / dist) >= min_dot
	return true


func check_attack_hits(origin: Vector3, reach: float) -> int:
	return _check_attack_hits_impl(origin, reach, Vector3.FORWARD, -1.0, false)


func check_point_hits(pos: Vector3, radius: float = 2.2) -> int:
	return _check_attack_hits_impl(pos, radius, Vector3.FORWARD, -1.0, false)


func check_attack_hits_cone(origin: Vector3, reach: float, forward: Vector3, min_dot: float = 0.25) -> int:
	var f := Vector3(forward.x, 0.0, forward.z)
	if f.length_squared() < 0.0001:
		return check_attack_hits(origin, reach)
	return _check_attack_hits_impl(origin, reach, f.normalized(), min_dot, true)


func check_line_corridor(origin: Vector3, forward: Vector3, length_m: float, half_width: float = 1.25) -> int:
	var f := Vector3(forward.x, 0.0, forward.z)
	if f.length_squared() < 0.0001:
		return check_attack_hits(origin, length_m)
	f = f.normalized()
	var total := 0
	var steps := maxi(2, int(ceil(length_m / maxf(1.2, half_width * 1.4))))
	for i in range(steps + 1):
		var frac := float(i) / float(steps)
		var sample_pos := origin + f * (length_m * frac)
		total += check_point_hits(sample_pos, half_width)
	return total


static func _has_clear_sight_with_col(col: PSZCollision, from_pos: Vector3, to_pos: Vector3) -> bool:
	if col == null or not col.valid:
		return true
	var p0 := from_pos + Vector3.UP * 0.7
	var p1 := to_pos + Vector3.UP * 0.7
	return not bool(col.raycast_wall(p0, p1).get("blocked", false))


static func is_in_forward_cone(origin: Vector3, yaw: float, target_pos: Vector3, max_range: float, half_angle: float = PI / 3.0) -> bool:
	var local_p := (target_pos - origin).rotated(Vector3.UP, -yaw)
	if absf(local_p.y) > 2.2:
		return false
	var flat := Vector2(local_p.x, local_p.z)
	var d2 := flat.length_squared()
	if d2 > max_range * max_range:
		return false
	if flat.is_zero_approx():
		return true
	return (flat.y / sqrt(d2)) >= cos(half_angle)


func has_clear_sight(from_pos: Vector3, to_pos: Vector3) -> bool:
	return _has_clear_sight_with_col(_collision, from_pos, to_pos)


func is_trap_targetable(tr: Node3D) -> bool:
	if tr == null or not is_instance_valid(tr) or bool(tr.get_meta("spent", false)):
		return false
	var tkind := str(tr.get_meta("trap_kind", "mine"))
	var st := str(tr.get_meta("trap_state", "on"))
	match tkind:
		"trap_ball":
			if int(tr.get_meta("elem_idx", 1)) == 0:
				return false  # Heal Trap is never targetable/disarmable!
			return trap_vision_active or st in ["rising", "counting"]
		"player_trap":
			return false
		"bear":
			return st in ["warning", "on"]
		"needler", "spikes", "poison":
			return false
		_:
			return bool(tr.get_meta("breakable", false))


func release_captured_bear_trap(trap_node: Node3D = null, deal_damage: bool = false) -> void:
	var dmg := BEAR_DAMAGE if deal_damage else 0
	for raw_tr in traps.duplicate():
		var tr := raw_tr as Node3D
		if tr == null or not is_instance_valid(tr):
			continue
		if trap_node != null and tr != trap_node:
			continue
		if str(tr.get_meta("trap_kind", "")) == "bear" and str(tr.get_meta("trap_state", "")) in ["warning", "on"]:
			_finish_bear_trap(tr, dmg)
			return


func _finish_bear_trap(tr: Node3D, dealt_damage: int) -> void:
	if tr == null or not is_instance_valid(tr) or bool(tr.get_meta("spent", false)):
		return
	var was_capturing := (str(tr.get_meta("trap_state", "")) == "on")
	var tpos := tr.position
	tr.set_meta("trap_state", "spent")
	tr.set_meta("spent", true)
	tr.set_meta("breakable", false)
	for mat in tr.get_meta("prong_mats", []):
		if mat is ShaderMaterial:
			(mat as ShaderMaterial).set_shader_parameter("visibility_alpha", 0.0)
	tr.visible = false
	traps.erase(tr)
	tr.queue_free()
	if was_capturing or dealt_damage > 0:
		bear_trap_released.emit(tpos, dealt_damage)


func _apply_hit_to_stage_object(kind: String, obj: Node3D) -> int:
	if obj == null or not is_instance_valid(obj):
		return 0
	match kind:
		"container":
			var bpos: Vector3 = obj.position
			containers.erase(obj)
			obj.queue_free()
			container_broken.emit(bpos)
			return 1
		"wall":
			var whp := int(obj.get_meta("hp", 2)) - 1
			obj.set_meta("hp", whp)
			if whp <= 0:
				var wpos := obj.position
				var wlinks: Array = obj.get_meta("links", [])
				breakable_walls.erase(obj)
				obj.queue_free()
				PSZVFX.spawn_glb_burst(self, wpos, get_area_wall_ptcl_glb(_area_code), 1.0, 1.1)
				if not wlinks.is_empty():
					for lid in wlinks:
						if int(lid) >= 50:
							_activated_links[int(lid)] = true
					_refresh_linked_objects()
				container_broken.emit(wpos)
			return 1
		"bomb":
			obj.set_meta("trap_state", "warning")
			obj.set_meta("timer", BOMB_WARNING)
			var wlbl := obj.get_node_or_null("WarningLabel") as Label3D
			if wlbl != null:
				wlbl.visible = true
			return 1
		"switch":
			_activate_switch(obj)
			return 1
		"needler":
			_arm_needler_warning(obj)
			return 1
		"trap":
			var tpos := obj.position
			var tlbl := str(obj.get_meta("trap_label", "Trap"))
			if str(obj.get_meta("trap_kind", "mine")) == "bear":
				_finish_bear_trap(obj, 0)
			else:
				obj.set_meta("spent", true)
				traps.erase(obj)
				obj.queue_free()
			trap_disarmed.emit(tpos, tlbl)
			return 1
		"turret":
			var thp := int(obj.get_meta("hp", 3)) - 1
			obj.set_meta("hp", thp)
			if thp <= 0:
				obj.set_meta("disabled", true)
				obj.set_meta("turret_state", "spent")
				obj.set_meta("spin_remaining", TURRET_SPIN_TIME)
				var wlbl_t := obj.get_node_or_null("WarningLabel") as Label3D
				if wlbl_t != null:
					wlbl_t.visible = false
				var tlbl_t := obj.get_node_or_null("TurretLabel") as Label3D
				if tlbl_t != null:
					tlbl_t.visible = false
			return 1
		"chest":
			_break_chest(obj)
			return 1
	return 0


func check_ray_hit(origin: Vector3, forward: Vector3, reach: float, max_hits: int = 1, half_width: float = 0.95) -> int:
	var f := Vector3(forward.x, 0.0, forward.z)
	if f.length_squared() < 0.0001:
		return 0
	f = f.normalized()
	var cands: Array = []
	var add_if_ray := func(kind: String, node: Node3D, hw: float):
		var rel := Vector3(node.position.x - origin.x, 0.0, node.position.z - origin.z)
		var along := rel.dot(f)
		if along < -0.25 or along > reach + hw:
			return
		var lat := (rel - f * along).length()
		if lat <= hw:
			cands.append({"kind": kind, "node": node, "along": along})

	for raw_c in containers.duplicate():
		var c := raw_c as Node3D
		if c != null and is_instance_valid(c): add_if_ray.call("container", c, half_width)
	for raw_w in breakable_walls.duplicate():
		var w := raw_w as Node3D
		if w != null and is_instance_valid(w): add_if_ray.call("wall", w, maxf(half_width, 2.2))
	for raw_b in bomb_containers.duplicate():
		var b := raw_b as Node3D
		if b != null and is_instance_valid(b) and str(b.get_meta("trap_state", "on")) == "on":
			add_if_ray.call("bomb", b, half_width)
	for raw_sw in switches:
		var sw := raw_sw as Node3D
		if sw != null and is_instance_valid(sw) and str(sw.get_meta("switch_kind", "")) == "strike" and not bool(sw.get_meta("activated", false)):
			add_if_ray.call("switch", sw, half_width)
	for raw_tr in traps.duplicate():
		var tr := raw_tr as Node3D
		if tr == null or not is_instance_valid(tr) or bool(tr.get_meta("spent", false)):
			continue
		if str(tr.get_meta("trap_kind", "")) == "needler" and str(tr.get_meta("trap_state", "on")) == "on":
			add_if_ray.call("needler", tr, half_width)
		elif is_trap_targetable(tr):
			add_if_ray.call("trap", tr, half_width)
	for raw_tu in turrets.duplicate():
		var tu := raw_tu as Node3D
		if tu != null and is_instance_valid(tu) and not bool(tu.get_meta("disabled", false)):
			add_if_ray.call("turret", tu, half_width)
	for raw_t in treasure_chests.duplicate():
		var t := raw_t as Node3D
		if t != null and is_instance_valid(t): add_if_ray.call("chest", t, half_width + 0.15)

	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["along"]) < float(b["along"])
	)
	var hits := 0
	for item in cands:
		if hits >= max_hits:
			break
		hits += _apply_hit_to_stage_object(str(item["kind"]), item["node"] as Node3D)
	return hits


func _check_attack_hits_impl(origin: Vector3, reach: float, forward: Vector3, min_dot: float, use_cone: bool) -> int:
	var broken := 0
	for raw_c in containers.duplicate():
		var c := raw_c as Node3D
		if c == null or not is_instance_valid(c):
			containers.erase(raw_c)
			continue
		if _pos_in_cone(origin, c.position, reach, 0.9, forward, min_dot, use_cone):
			broken += _apply_hit_to_stage_object("container", c)

	for raw_w in breakable_walls.duplicate():
		var w := raw_w as Node3D
		if w == null or not is_instance_valid(w):
			breakable_walls.erase(raw_w)
			continue
		var local_o := (origin - w.position).rotated(Vector3.UP, -w.rotation.y)
		if absf(local_o.x) <= 3.3 and absf(local_o.z) <= reach + 1.1:
			broken += _apply_hit_to_stage_object("wall", w)

	for raw_b in bomb_containers.duplicate():
		var b := raw_b as Node3D
		if b == null or not is_instance_valid(b):
			bomb_containers.erase(raw_b)
			continue
		if str(b.get_meta("trap_state", "on")) == "on" and _pos_in_cone(origin, b.position, reach, 1.0, forward, min_dot, use_cone):
			broken += _apply_hit_to_stage_object("bomb", b)

	for raw_sw in switches:
		var sw := raw_sw as Node3D
		# Only Strike / Remote Switches (0x0b / 0x26) respond to weapon & technique hits — NEVER Floor Pads (0x17) or Sensors (0x1b)!
		if sw != null and is_instance_valid(sw) and str(sw.get_meta("switch_kind", "")) == "strike" and not bool(sw.get_meta("activated", false)):
			if _pos_in_cone(origin, sw.position, reach, 1.0, forward, min_dot, use_cone):
				broken += _apply_hit_to_stage_object("switch", sw)

	for raw_tr in traps.duplicate():
		var tr := raw_tr as Node3D
		if tr == null or not is_instance_valid(tr) or bool(tr.get_meta("spent", false)):
			continue
		var tkind := str(tr.get_meta("trap_kind", "mine"))
		if tkind == "needler":
			if str(tr.get_meta("trap_state", "on")) == "on" and _pos_in_cone(origin, tr.position, reach, 1.0, forward, min_dot, use_cone):
				broken += _apply_hit_to_stage_object("needler", tr)
			continue
		if not is_trap_targetable(tr):
			continue
		if _pos_in_cone(origin, tr.position, reach, 0.9, forward, min_dot, use_cone):
			broken += _apply_hit_to_stage_object("trap", tr)

	for raw_tu in turrets.duplicate():
		var tu := raw_tu as Node3D
		if tu == null or not is_instance_valid(tu) or bool(tu.get_meta("disabled", false)):
			continue
		if _pos_in_cone(origin, tu.position, reach, 1.0, forward, min_dot, use_cone):
			broken += _apply_hit_to_stage_object("turret", tu)

	for raw_t in treasure_chests.duplicate():
		var t := raw_t as Node3D
		if t == null or not is_instance_valid(t):
			treasure_chests.erase(raw_t)
			continue
		if _pos_in_cone(origin, t.position, reach, 1.1, forward, min_dot, use_cone):
			broken += _apply_hit_to_stage_object("chest", t)
	return broken


func _arm_needler_warning(tr: Node3D) -> void:
	tr.set_meta("trap_state", "warning")
	tr.set_meta("state_timer", NEEDLER_WARNING)
	var wlbl := tr.get_node_or_null("WarningLabel") as Label3D
	if wlbl != null:
		wlbl.visible = true


func _tick_bomb_containers(delta: float, t_now: float) -> void:
	for raw_b in bomb_containers.duplicate():
		var b := raw_b as Node3D
		if b == null or not is_instance_valid(b):
			bomb_containers.erase(raw_b)
			continue
		if str(b.get_meta("trap_state", "on")) != "warning":
			continue
		var vis := b.get_node_or_null("TrapVisual") as Node3D
		if vis != null:
			vis.scale = Vector3.ONE * (1.0 + 0.04 * sin(t_now * 22.0))
		var tm := float(b.get_meta("timer", 0.0)) - delta
		b.set_meta("timer", tm)
		if tm <= 0.0:
			var bpos := b.position
			var rad := float(b.get_meta("radius", BOMB_RADIUS))
			var dmg := int(b.get_meta("dmg", BOMB_DAMAGE))
			b.set_meta("trap_state", "spent")
			bomb_containers.erase(b)
			b.queue_free()
			bomb_exploded.emit(bpos, rad, dmg)


func _tick_turrets(delta: float, player_pos: Vector3, t_now: float) -> void:
	for raw_tu in turrets.duplicate():
		var tu := raw_tu as Node3D
		if tu == null or not is_instance_valid(tu):
			turrets.erase(raw_tu)
			continue
		var spin_rem := float(tu.get_meta("spin_remaining", 0.0))
		if spin_rem > 0.0:
			spin_rem = maxf(0.0, spin_rem - delta)
			tu.set_meta("spin_remaining", spin_rem)
			var elapsed := TURRET_SPIN_TIME - spin_rem
			var vis := tu.get_node_or_null("TrapVisual") as Node3D
			if vis != null:
				vis.rotation.y += delta * (12.0 + elapsed * 18.0)
				vis.rotation.x = sin(elapsed * 24.0) * 0.35
				vis.rotation.z = cos(elapsed * 19.0) * 0.35
			if spin_rem <= 0.0:
				var tpos := tu.position
				turrets.erase(tu)
				tu.queue_free()
				bomb_exploded.emit(tpos, 2.2, 20)
			continue
		if bool(tu.get_meta("disabled", false)) or not bool(tu.get_meta("awake", true)):
			continue
		var vis_t := tu.get_node_or_null("TrapVisual") as Node3D
		var wlbl := tu.get_node_or_null("WarningLabel") as Label3D
		var tst := str(tu.get_meta("turret_state", "on"))
		var st_t := maxf(0.0, float(tu.get_meta("state_timer", 0.0)) - delta)
		tu.set_meta("state_timer", st_t)
		if tst == "warning":
			if vis_t != null:
				vis_t.scale = Vector3.ONE * (1.0 + 0.04 * sin(t_now * 22.0))
			if st_t <= 0.0:
				if vis_t != null:
					vis_t.scale = Vector3.ONE
				if wlbl != null:
					wlbl.visible = false
				tu.set_meta("turret_state", "cooldown")
				tu.set_meta("state_timer", TURRET_COOLDOWN)
				if is_in_forward_cone(tu.position, tu.rotation.y, player_pos, TURRET_RANGE, TURRET_HALF_ANGLE) and has_clear_sight(tu.position, player_pos):
					turret_fired.emit(tu.position + Vector3(0.0, 0.85, 0.0), TURRET_DAMAGE)
		elif st_t <= 0.0:
			if is_in_forward_cone(tu.position, tu.rotation.y, player_pos, TURRET_RANGE, TURRET_HALF_ANGLE) and has_clear_sight(tu.position, player_pos):
				var to_p := player_pos - tu.position
				to_p.y = 0.0
				if to_p.length_squared() > 0.04:
					tu.rotation.y = atan2(to_p.x, to_p.z)
				tu.set_meta("turret_state", "warning")
				tu.set_meta("state_timer", TURRET_WARNING)
				if wlbl != null:
					wlbl.visible = true


func _tick_traps(delta: float, player_pos: Vector3, t_now: float, enemy_positions: Array = []) -> void:
	for raw_tr in traps.duplicate():
		var tr := raw_tr as Node3D
		if tr == null or not is_instance_valid(tr) or bool(tr.get_meta("spent", false)):
			traps.erase(raw_tr)
			continue
		var tkind := str(tr.get_meta("trap_kind", "mine"))
		match tkind:
			"player_trap":
				_tick_player_trap(tr, delta, enemy_positions, t_now)
			"trap_ball":
				_tick_trap_ball(tr, delta, player_pos, t_now)
			"needler":
				_tick_needler_trap(tr, delta, player_pos, t_now)
			"bear":
				_tick_bear_trap(tr, delta, player_pos)
			"spikes", "poison":
				_tick_floor_plate_trap(tr, delta, player_pos)
			_:
				_tick_legacy_trap(tr, delta, player_pos)


func _tick_player_trap(tr: Node3D, delta: float, enemy_positions: Array, t_now: float) -> void:
	var vis := tr.get_node_or_null("TrapVisual") as Node3D
	var elem_idx := int(tr.get_meta("elem_idx", 1))
	var arm := maxf(0.0, float(tr.get_meta("arm_timer", 0.0)) - delta)
	tr.set_meta("arm_timer", arm)
	var fuse := float(tr.get_meta("fuse_timer", 2.5)) - delta
	tr.set_meta("fuse_timer", fuse)
	if vis != null:
		vis.position.y = 0.55 + sin(t_now * 6.0) * 0.05
		vis.scale = Vector3.ONE * (1.0 + 0.08 * absf(sin(t_now * 14.0)))
	var triggered := fuse <= 0.0
	if not triggered and elem_idx != 0 and arm <= 0.0:
		for raw_ep in enemy_positions:
			if raw_ep is Vector3:
				var epos: Vector3 = raw_ep
				if Vector2(epos.x - tr.position.x, epos.z - tr.position.z).length() <= 2.2 and absf(epos.y - tr.position.y) <= 2.5:
					triggered = true
					break
	if triggered:
		var tpos := tr.position
		var blast_r := float(tr.get_meta("blast_radius", 4.2))
		var dmg := int(tr.get_meta("trap_dmg", 40))
		var st_name := str(tr.get_meta("trap_status", ""))
		tr.set_meta("trap_state", "spent")
		tr.set_meta("spent", true)
		tr.visible = false
		traps.erase(tr)
		tr.queue_free()
		player_trap_detonated.emit(tpos, elem_idx, blast_r, st_name, dmg)


func _tick_trap_ball(tr: Node3D, delta: float, player_pos: Vector3, t_now: float) -> void:
	var vis := tr.get_node_or_null("TrapVisual") as Node3D
	var wlbl := tr.get_node_or_null("WarningLabel") as Label3D
	var elem_idx := int(tr.get_meta("elem_idx", 1))
	var st := str(tr.get_meta("trap_state", "dormant"))
	var hdist := Vector2(player_pos.x - tr.position.x, player_pos.z - tr.position.z).length()
	var ph := float(tr.get_meta("phase_off", 0.0))

	if st == "dormant":
		tr.visible = trap_vision_active
		if vis != null:
			vis.position.y = TRAPBALL_REST_HEIGHT + sin(t_now * 3.0 + ph) * 0.06
		if hdist <= TRAPBALL_TRIGGER_RADIUS and absf(player_pos.y - tr.position.y) <= 2.5:
			tr.set_meta("trap_state", "rising")
			tr.set_meta("state_timer", float(TRAPBALL_RISE_FRAMES) / TRAPBALL_FUSE_FPS)
			tr.set_meta("fuse_timer", get_trapball_fuse_seconds(true, _difficulty_idx, elem_idx))
			tr.visible = true
			if wlbl != null:
				wlbl.visible = true
	elif st == "rising":
		tr.visible = true
		var rem := maxf(0.0, float(tr.get_meta("state_timer", 0.0)) - delta)
		tr.set_meta("state_timer", rem)
		var total_rise := float(TRAPBALL_RISE_FRAMES) / TRAPBALL_FUSE_FPS
		var frac := clampf(1.0 - rem / maxf(total_rise, 0.001), 0.0, 1.0)
		var q_idx := clampi(int(round(frac * float(TRAPBALL_RISE_Q12.size() - 1))), 0, TRAPBALL_RISE_Q12.size() - 1)
		var q_norm := float(TRAPBALL_RISE_Q12[q_idx] - TRAPBALL_RISE_Q12[0]) / float(TRAPBALL_RISE_Q12[TRAPBALL_RISE_Q12.size() - 1] - TRAPBALL_RISE_Q12[0])
		if vis != null:
			vis.position.y = TRAPBALL_REST_HEIGHT - TRAPBALL_DROP_SETTLE * q_norm + sin(t_now * 3.0 + ph) * 0.04
		if rem <= 0.0:
			tr.set_meta("trap_state", "counting")
			if vis != null:
				vis.position.y = TRAPBALL_REST_HEIGHT - TRAPBALL_DROP_SETTLE
	elif st == "counting":
		tr.visible = true
		var fuse := float(tr.get_meta("fuse_timer", 0.0)) - delta
		tr.set_meta("fuse_timer", fuse)
		if vis != null:
			vis.scale = Vector3.ONE * (1.0 + 0.08 * absf(sin(t_now * 16.0)))
		if fuse <= 0.0:
			var tpos := tr.position
			var blast_r := float(tr.get_meta("blast_radius", TRAPBALL_BLAST_RADIUS))
			var dmg := int(tr.get_meta("trap_dmg", 15))
			var st_name := str(tr.get_meta("trap_status", ""))
			tr.set_meta("trap_state", "spent")
			tr.set_meta("spent", true)
			tr.visible = false
			traps.erase(tr)
			tr.queue_free()
			if hdist <= blast_r and absf(player_pos.y - tpos.y) <= 2.5:
				if elem_idx == 0:
					heal_trap_triggered.emit(tpos, 0.5)
				else:
					trap_triggered.emit(dmg, st_name)


func _tick_needler_trap(tr: Node3D, delta: float, player_pos: Vector3, t_now: float) -> void:
	var vis := tr.get_node_or_null("TrapVisual") as Node3D
	var wlbl := tr.get_node_or_null("WarningLabel") as Label3D
	var st := str(tr.get_meta("trap_state", "on"))
	var all_mats: Array = tr.get_meta("all_mats", [])
	var fan_mats: Array = tr.get_meta("fan_mats", [])

	if st == "on":
		if is_in_forward_cone(tr.position, tr.rotation.y, player_pos, NEEDLER_TRIGGER_RANGE, NEEDLER_HALF_ANGLE) and has_clear_sight(tr.position, player_pos):
			_arm_needler_warning(tr)
		return

	var rem := maxf(0.0, float(tr.get_meta("state_timer", 0.0)) - delta)
	tr.set_meta("state_timer", rem)
	if st == "warning":
		if vis != null:
			vis.scale = Vector3.ONE * (1.0 + 0.04 * sin(t_now * 22.0))
		if rem <= 0.0:
			if vis != null:
				vis.scale = Vector3.ONE
			if wlbl != null:
				wlbl.visible = false
			tr.set_meta("trap_state", "active")
			tr.set_meta("state_timer", NEEDLER_SWEEP)
			tr.set_meta("hit_this_cycle", false)
	elif st == "active":
		var frac := clampf(1.0 - rem / NEEDLER_SWEEP, 0.0, 1.0)
		var cur_r := NEEDLER_RANGE * frac
		for mat in all_mats:
			if mat is ShaderMaterial:
				(mat as ShaderMaterial).set_shader_parameter("reveal_radius", maxf(1.5, cur_r))
		for mat in fan_mats:
			if mat is ShaderMaterial:
				var fmat := mat as ShaderMaterial
				fmat.set_shader_parameter("visibility_alpha", 1.0 if frac > 0.0 else 0.0)
				fmat.set_shader_parameter("uv_offset", Vector2(0.0, -0.92 + 0.835 * frac))
		if not bool(tr.get_meta("hit_this_cycle", false)):
			if is_in_forward_cone(tr.position, tr.rotation.y, player_pos, cur_r, NEEDLER_HALF_ANGLE) and has_clear_sight(tr.position, player_pos):
				tr.set_meta("hit_this_cycle", true)
				trap_triggered.emit(NEEDLER_DAMAGE, "Needler")
		if rem <= 0.0:
			tr.set_meta("trap_state", "cooldown")
			tr.set_meta("state_timer", NEEDLER_COOLDOWN)
			for mat in all_mats:
				if mat is ShaderMaterial:
					(mat as ShaderMaterial).set_shader_parameter("reveal_radius", 0.0)
			for mat in fan_mats:
				if mat is ShaderMaterial:
					(mat as ShaderMaterial).set_shader_parameter("visibility_alpha", 0.0)
	elif st == "cooldown":
		if rem <= 0.0:
			tr.set_meta("trap_state", "on")


func _tick_bear_trap(tr: Node3D, delta: float, player_pos: Vector3) -> void:
	var wlbl := tr.get_node_or_null("WarningLabel") as Label3D
	var prong_mats: Array = tr.get_meta("prong_mats", [])
	var st := str(tr.get_meta("trap_state", "off"))
	var half_ext := float(tr.get_meta("half_extent", BEAR_HALF_EXTENT))
	var local_p := (player_pos - tr.position).rotated(Vector3.UP, -tr.rotation.y)
	var in_box := absf(local_p.x) <= half_ext and absf(local_p.z) <= half_ext and absf(local_p.y) <= 1.6

	if st == "off":
		tr.visible = trap_vision_active
		if in_box:
			tr.set_meta("trap_state", "warning")
			tr.set_meta("state_timer", BEAR_ESCAPE_DURATION)
			tr.set_meta("breakable", true)
			tr.visible = true
			if wlbl != null:
				wlbl.visible = true
			for mat in prong_mats:
				if mat is ShaderMaterial:
					(mat as ShaderMaterial).set_shader_parameter("visibility_alpha", 1.0)
		return

	for mat in prong_mats:
		if mat is ShaderMaterial:
			var smat := mat as ShaderMaterial
			var off: Vector2 = smat.get_shader_parameter("uv_offset")
			off.y -= BEAR_SCROLL_SPEED * delta
			smat.set_shader_parameter("uv_offset", off)

	var rem := maxf(0.0, float(tr.get_meta("state_timer", 0.0)) - delta)
	tr.set_meta("state_timer", rem)
	if st == "warning":
		if rem <= 0.0:
			if wlbl != null:
				wlbl.visible = false
			if in_box:
				tr.set_meta("trap_state", "on")
				tr.set_meta("state_timer", BEAR_HOLD_DURATION)
				bear_trap_captured.emit(tr.position, tr)
			else:
				_finish_bear_trap(tr, 0)
	elif st == "on":
		if rem <= 0.0:
			_finish_bear_trap(tr, BEAR_DAMAGE)


func _tick_floor_plate_trap(tr: Node3D, delta: float, player_pos: Vector3) -> void:
	var phase_left := float(tr.get_meta("phase_left", FLOOR_TRAP_EXTENDED_TIME)) - delta
	var spikes_up := bool(tr.get_meta("spikes_up", true))
	while phase_left <= 0.0:
		spikes_up = not spikes_up
		phase_left += FLOOR_TRAP_EXTENDED_TIME if spikes_up else FLOOR_TRAP_RETRACTED_TIME
		tr.set_meta("hit_this_cycle", false)
		tr.set_meta("spikes_up", spikes_up)
		for mat in tr.get_meta("spike_mats", []):
			if mat is ShaderMaterial:
				(mat as ShaderMaterial).set_shader_parameter("visibility_alpha", 1.0 if spikes_up else 0.0)
	tr.set_meta("phase_left", phase_left)

	if spikes_up and not bool(tr.get_meta("hit_this_cycle", false)):
		var half_ext := float(tr.get_meta("half_extent", NEEDLE_HALF_EXTENT))
		var local_p := (player_pos - tr.position).rotated(Vector3.UP, -tr.rotation.y)
		if absf(local_p.x) <= half_ext and absf(local_p.z) <= half_ext and absf(local_p.y) <= 1.6:
			tr.set_meta("hit_this_cycle", true)
			trap_triggered.emit(int(tr.get_meta("trap_dmg", FLOOR_TRAP_DAMAGE)), str(tr.get_meta("trap_status", "")))


func _tick_legacy_trap(tr: Node3D, delta: float, player_pos: Vector3) -> void:
	var tcd := maxf(0.0, float(tr.get_meta("cd", 0.0)) - delta)
	tr.set_meta("cd", tcd)
	if tcd <= 0.0 and player_pos.distance_to(tr.position) < float(tr.get_meta("trap_radius", 1.25)):
		var dmg := int(tr.get_meta("trap_dmg", 16))
		var st_name := str(tr.get_meta("trap_status", "Stun"))
		tr.visible = true
		if bool(tr.get_meta("one_shot", true)):
			tr.set_meta("spent", true)
			traps.erase(tr)
			tr.queue_free()
		else:
			tr.set_meta("cd", 1.8)
		trap_triggered.emit(dmg, st_name)


func tick_player_interactions(delta: float, player_pos: Vector3, enemy_positions: Array = []) -> void:
	_pod_cd = maxf(0.0, _pod_cd - delta)
	_shock_phase += delta
	_laser_scroll_phase = fposmod(_laser_scroll_phase + delta * 1.1, 1.0)
	_mspack_scroll_phase = fposmod(_mspack_scroll_phase + delta * 1.0, 1.0)

	# Scroll retail NSBTA laser beam UVs on active doorway gates (o0c_gate_0 / o0c_gatet_0) & room fences (o0c_fence_0)!
	for g in doorway_gates:
		if is_instance_valid(g) and bool(g.get_meta("active", true)):
			apply_laser_uv_state(g, GATE_LASER_MAT, true, GATE_LASER_V_OFFSET, _laser_scroll_phase)
	for f in fences:
		if is_instance_valid(f) and bool(f.get_meta("active", true)):
			apply_laser_uv_state(f, FENCE_LASER_MAT, true, FENCE_LASER_V_OFFSET, fposmod(_laser_scroll_phase * 0.5, 1.0))
	# Scroll retail o0c_mspack_1.ita.nsbta hologram screen (tT 0->1 over 61 frames = 1.0 cycle/sec) when active!
	for m in message_packs:
		if is_instance_valid(m) and bool(m.get_meta("active", false)):
			apply_mspack_visual(m, true, _mspack_scroll_phase)

	var t_now := float(Time.get_ticks_msec()) * 0.001
	for pod in recovery_pods:
		if not is_instance_valid(pod):
			continue
		var used := bool(pod.get_meta("used", false))
		var crys := pod.get_node_or_null("HealCrystal") as Node3D
		if not used:
			if crys != null:
				crys.rotation.y += delta * 1.8
				crys.position.y = sin(t_now * 2.4) * 0.10
			apply_healpod_visual(pod, true, t_now * 0.3704)
		elif crys != null:
			crys.position.y = lerpf(crys.position.y, 0.0, minf(1.0, delta * 6.0))

	# Spin keys & collect on walk-over (Room Keys belong strictly to key_gate / double_key_gate, NEVER laser fences!)
	for raw_k in keys.duplicate():
		var k := raw_k as Node3D
		if k == null or not is_instance_valid(k):
			keys.erase(raw_k)
			continue
		k.rotation.y += delta * 2.4
		if player_pos.distance_to(k.position) < 1.35:
			var kpos := k.position
			_keys_held += 1
			keys.erase(k)
			k.queue_free()
			key_collected.emit(kpos)

	# Flutter ambient butterflies & dragonflies
	for cr in ambient_critters:
		if not is_instance_valid(cr):
			continue
		var home: Vector3 = cr.get_meta("home", cr.position)
		var ph: float = float(cr.get_meta("phase", 0.0)) + t_now * 1.6
		cr.position = home + Vector3(cos(ph) * 1.6, sin(ph * 2.3) * 0.35, sin(ph * 0.8) * 1.6)
		cr.rotation.y = -ph

	# Floor Step Switches (o0c_switchf) & Proximity Sensors (0x1b)
	for sw in switches:
		if not is_instance_valid(sw) or bool(sw.get_meta("activated", false)):
			continue
		var kind := str(sw.get_meta("switch_kind", ""))
		if kind == "floor":
			if player_pos.distance_to(sw.position) < 1.25:
				_activate_switch(sw)
		elif kind == "sensor":
			var sr := float(sw.get_meta("trigger_radius", 2.8))
			if player_pos.distance_to(sw.position) < sr:
				_activate_switch(sw)

	# Shock / Tripwire Fences (0x25): keep posts standing at all times; cycle o0c_dgfance beams & fire o0c_shfence tripwires
	for sf in shock_fences:
		if not is_instance_valid(sf) or bool(sf.get_meta("disabled", false)):
			continue
		var zcd := maxf(0.0, float(sf.get_meta("zap_cd", 0.0)) - delta)
		sf.set_meta("zap_cd", zcd)
		var is_trip := bool(sf.get_meta("is_tripwire", false))
		var is_on := true
		if not is_trip:
			var ph := fmod(_shock_phase + float(sf.get_meta("phase_off", 0.0)), 4.4)
			is_on = ph < 2.2
		sf.set_meta("is_on", is_on)
		apply_shock_fence_visual(sf, is_on, false)
		var local_p := (player_pos - sf.position).rotated(Vector3.UP, -sf.rotation.y)
		if is_on and absf(local_p.x) < 3.1 and absf(local_p.z) < 0.72:
			if is_trip and not bool(sf.get_meta("tripped", false)):
				sf.set_meta("tripped", true)
				for lid in sf.get_meta("trip_links", []):
					_trigger_links[int(lid)] = true
				var woken := _refresh_linked_objects()
				if woken > 0:
					sensor_triggered.emit(woken)
			if zcd <= 0.0:
				sf.set_meta("zap_cd", 1.6)
				trap_triggered.emit(14 if is_trip else 18, "Stun" if is_trip else "Paralyze")

	_tick_bomb_containers(delta, t_now)
	_tick_turrets(delta, player_pos, t_now)
	_sync_dark_room_state(false, delta)

	if _pod_cd <= 0.0:
		for pod in recovery_pods:
			if is_instance_valid(pod) and not bool(pod.get_meta("used", false)) and player_pos.distance_to(pod.position) < 1.35:
				pod.set_meta("used", true)
				apply_healpod_visual(pod, false, 0.0)
				_pod_cd = 0.5
				recovery_pod_used.emit()
				break

	_tick_traps(delta, player_pos, t_now, enemy_positions)
