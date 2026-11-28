class_name PSZAreaStage
extends Control
## Dual-Screen Reusable 1:1 Data-Driven Phantasy Star Zero Field & Boss Stage Controller (Loops 4 & 5).
## Supports ALL planetary zones (01 Gurhacia Valley .. 07 Dark Shrine) with:
##   - Authentic DSIF floor collision & room .glb
##   - PSZStageObjects (set/*.rel breakable crates, Recovery Pods, Zone-specific Traps)
##   - Authentic enemy/deploy/*.rel FX32 wave placement + Rare enemies on Hard / Super Hard
##   - PSZBoss multi-phase Boss AI (ov024..ov029) + Top-Screen Boss HP Bar
##   - Mag Photon Blast AoE detonation + Live DSIF Minimap Radar + Touch Action Palette

@export var area_code: String = "01"

const PORTAL_GLB := "res://assets/objects/o01a/o0c_point.glb"
const RETURN_PORTAL_GLB := "res://assets/objects/special_e/o0c_return.glb"
const DOOR_GATE_GLB := "res://assets/objects/o01a/o0c_gate.glb"
const DOOR_KEY_GATE_GLB := "res://assets/objects/o01a/o0c_gatet.glb"

# Authentic Retail Phantasy Star Zero per-weapon-category hit target caps & forward hit arcs!
# Sabers, Daggers, Claws, Wands, Handguns, Rifles, Mech Guns & Gunblades strike strictly ONE target per swing.
const WEAPON_MAX_TARGETS := {
	"Saber": 1,
	"Dagger": 1,
	"Claw": 1,
	"Wand": 1,
	"Handgun": 1,
	"Rifle": 1,
	"Mech Gun": 1,
	"Mechgun": 1,
	"Gunblade": 1,
	"Double Saber": 2,
	"Shield": 2,
	"Rod": 2,
	"Sword": 3,
	"Spear": 3,
	"Slicer": 3,
	"Bazooka": 3,
	"Laser Cannon": 4,
}
const WEAPON_HIT_ARC := {
	"Saber": 0.30,
	"Dagger": 0.32,
	"Claw": 0.30,
	"Wand": 0.25,
	"Handgun": 0.45,
	"Rifle": 0.50,
	"Mech Gun": 0.40,
	"Mechgun": 0.40,
	"Gunblade": 0.35,
	"Double Saber": 0.12,
	"Shield": 0.15,
	"Rod": 0.12,
	"Sword": -0.05,
	"Spear": 0.22,
	"Slicer": 0.25,
	"Bazooka": 0.25,
	"Laser Cannon": 0.42,
}

var shell: PSZDualScreen
var area_info: Dictionary = {}
var room_sequence: Array = []
var current_room_idx: int = 0
var in_boss_room: bool = false

var collision: PSZCollision = PSZCollision.new()
var player: PSZPlayer
var camera: PSZCamera
var hud: PSZHUD
var pause_menu: PSZPauseMenu
var bgm_player: AudioStreamPlayer
var stage_objects: PSZStageObjects

var _room_root: Node3D
var _entities_root: Node3D
var _active_enemies: Array[PSZEnemy] = []
var _partners: Array[PSZPartnerNPC] = []
var _drops: Array[Node3D] = []
var _exit_portal: Node3D
var _portal_unlocked: bool = false
var _boss_bar_panel: PanelContainer
var _boss_bar: ProgressBar
var _boss_bar_lbl: Label
var _stage_vn_overlay: PSZVNOverlay
var _fired_stage_events: Dictionary = {}
var _story_party_override: Array[String] = []
var _story_party_override_set: bool = false
var _pending_event_party: Variant = null
var _pending_event_toast: String = ""
var _last_stage_vn_script: String = ""
var _last_stage_vn_flags: Dictionary = {}
var _pending_chain_exit_spec: Dictionary = {}
var defer_scene_transition_in_test: bool = false
var _last_chained_area_code: String = ""
var _stage_env: Environment
var _stage_sun: DirectionalLight3D
var _base_ambient_color: Color = Color(0.82, 0.86, 0.95)
var _base_ambient_energy: float = 1.0
var _base_fog_enabled: bool = false
var _base_fog_mode: int = Environment.FOG_MODE_DEPTH
var _base_fog_begin: float = 28.0
var _base_fog_end: float = 120.0
var _base_fog_curve: float = 1.25
var _base_fog_density: float = 0.0
var _base_fog_light_color: Color = Color(0.68, 0.78, 0.90)
var _base_fog_light_energy: float = 1.0
var _base_sun_energy: float = 1.2
var _snow_mmi: MultiMeshInstance3D
var _snow_particles: Array[Dictionary] = []
var _snow_time: float = 0.0
var _boss_zsky_node: Node3D = null
var _shrine_boss_stage: int = 1
var _boss_climax_waves: Array = []
var _boss_climax_wave_idx: int = 0
var _boss_climax_total_waves: int = 0
var _defeat_sequence_active: bool = false
var _partner_revives_remaining: int = 3
var _partner_revives_used: int = 0

## Authentic 1:1 Retail In-Stage Story Event & Party Triggers (Chapter 1 — All 3 Races):
##   trigger -> { "script": zbb_key, "title": banner, "set_party": Array[String] (optional), "toast": msg (optional) }
const STORY_QUEST_EVENTS: Dictionary = {
	"quest_0030100": { # Human Ch.1 — The Valley King (Gurhacia Valley)
		"mid_enter": {
			"script": "st01h_ev05",
			"title": "CHAPTER 1 (HUMAN)  //  HALFWAY POINT",
			"set_party": [],
			"toast": "Kai left the party! Continue solo into Area B.",
		},
		"half_b_enter": {
			"script": "st01h_ev06",
			"title": "CHAPTER 1 (HUMAN)  //  CRASH LANDING",
		},
		"boss_enter": {
			"script": "st01h_ev07",
			"title": "CHAPTER 1 (HUMAN)  //  DRAGON'S DEN",
			"set_party": ["sarisa"],
			"toast": "Sarisa joined the party!",
		},
		"boss_clear": {
			"script": "st01h_ev08",
			"title": "CHAPTER 1 (HUMAN)  //  THE VALLEY KING CLEARED",
		},
	},
	"quest_0030101": { # Newman Ch.1 — Swamp Devil (Ozette Wetlands)
		"half_a_room1_clear": {
			"script": "st01n_ev03",
			"title": "CHAPTER 1 (NEWMAN)  //  OZETTE WETLANDS",
		},
		"mid_enter": {
			"script": "st01n_ev04",
			"title": "CHAPTER 1 (NEWMAN)  //  RAINBOW COPSE",
		},
		"half_b_enter": {
			"script": "st01n_ev05",
			"title": "CHAPTER 1 (NEWMAN)  //  CLEAR FOOTPATH",
		},
		"boss_enter": {
			"script": "st01n_ev06",
			"title": "CHAPTER 1 (NEWMAN)  //  MASTER'S LAIR",
			"set_party": ["sarisa", "kai"],
			"toast": "Kai joined the party!",
		},
		"boss_clear": {
			"script": "st01n_ev07",
			"title": "CHAPTER 1 (NEWMAN)  //  SWAMP DEVIL CLEARED",
		},
	},
	"quest_0030102": { # CAST Ch.1 — Memories Opened (Rioh Snowfield)
		"mid_enter": {
			"script": "st01c_ev03",
			"title": "CHAPTER 1 (CAST)  //  STARLIT WATERS",
		},
		"half_b_enter": {
			"script": "st01c_ev04",
			"title": "CHAPTER 1 (CAST)  //  ICE WALL",
		},
		"half_b_gate_enter": {
			"script": "st01c_ev05",
			"title": "CHAPTER 1 (CAST)  //  DEEP SNOWFIELD",
		},
		"boss_enter": {
			"script": "st01c_ev06",
			"title": "CHAPTER 1 (CAST)  //  BEAST TERRITORY",
		},
		"boss_clear": {
			"script": "st01c_ev07",
			"title": "CHAPTER 1 (CAST)  //  MEMORIES OPENED CLEARED",
		},
	},
	"quest_0030200": { # Human Ch.2 — Snowbound Rescue (Rioh Snowfield)
		"mid_enter": {
			"script": "st02h_ev05",
			"title": "CHAPTER 2 (HUMAN)  //  EXPEDITION SURVIVOR",
		},
		"half_b_enter": {
			"script": "st02h_ev06",
			"title": "CHAPTER 2 (HUMAN)  //  ICE WALL",
		},
		"half_b_gate_enter": {
			"script": "st02h_ev07",
			"title": "CHAPTER 2 (HUMAN)  //  DEEP SNOWFIELD",
		},
		"boss_enter": {
			"script": "st02h_ev08",
			"title": "CHAPTER 2 (HUMAN)  //  BEAST TERRITORY",
		},
		"boss_clear": {
			"script": "st02h_ev09",
			"title": "CHAPTER 2 (HUMAN)  //  SNOWBOUND RESCUE CLEARED",
		},
	},
	"quest_0030201": { # Newman Ch.2 — Fighting Fear (Gurhacia Valley)
		"mid_enter": {
			"script": "st02n_ev05",
			"title": "CHAPTER 2 (NEWMAN)  //  HEALING MEADOW",
		},
		"boss_enter": {
			"script": "st02n_ev06",
			"title": "CHAPTER 2 (NEWMAN)  //  DRAGON'S DEN",
		},
		"boss_clear": {
			"script": "st02n_ev07",
			"title": "CHAPTER 2 (NEWMAN)  //  FIGHTING FEAR CLEARED",
		},
	},
	"quest_0030202": { # CAST Ch.2 — United in Power (Ozette Wetlands)
		"mid_enter": {
			"script": "st02c_ev05",
			"title": "CHAPTER 2 (CAST)  //  RAINBOW COPSE",
		},
		"half_b_enter": {
			"script": "st02c_ev06",
			"title": "CHAPTER 2 (CAST)  //  CLEAR FOOTPATH",
		},
		"half_b_gate_enter": {
			"script": "st02c_ev07",
			"title": "CHAPTER 2 (CAST)  //  DEEP WETLANDS",
		},
		"boss_enter": {
			"script": "st02c_ev08",
			"title": "CHAPTER 2 (CAST)  //  MASTER'S LAIR",
		},
		"boss_clear": {
			"script": "st02c_ev09",
			"title": "CHAPTER 2 (CAST)  //  UNITED IN POWER CLEARED",
		},
	},
	# Chapter 3 — Clockworks (Final Race-Split Chapter -> Converges at 4000!)
	"quest_0030300": { # Human Ch.3 — Ozette Wetlands
		"mid_enter": {
			"script": "st03h_ev04",
			"title": "CHAPTER 3 (HUMAN)  //  FINDING OGI",
		},
		"boss_enter": {
			"script": "st03h_ev05",
			"title": "CHAPTER 3 (HUMAN)  //  MASTER'S LAIR",
		},
		"boss_clear": {
			"script": "st03h_ev06",
			"title": "CHAPTER 3 (HUMAN)  //  CLOCKWORKS CLEARED",
		},
	},
	"quest_0030301": { # Newman Ch.3 — Rioh Snowfield
		"mid_enter": {
			"script": "st03n_ev04",
			"title": "CHAPTER 3 (NEWMAN)  //  FINDING OGI",
		},
		"boss_enter": {
			"script": "st03n_ev05",
			"title": "CHAPTER 3 (NEWMAN)  //  BEAST TERRITORY",
		},
		"boss_clear": {
			"script": "st03n_ev06",
			"title": "CHAPTER 3 (NEWMAN)  //  CLOCKWORKS CLEARED",
		},
	},
	"quest_0030302": { # CAST Ch.3 — Gurhacia Valley
		"mid_enter": {
			"script": "st03c_ev03",
			"title": "CHAPTER 3 (CAST)  //  FINDING OGI",
		},
		"boss_enter": {
			"script": "st03c_ev04",
			"title": "CHAPTER 3 (CAST)  //  DRAGON'S DEN",
		},
		"boss_clear": {
			"script": "st03c_ev05",
			"title": "CHAPTER 3 (CAST)  //  CLOCKWORKS CLEARED",
		},
	},
	# Chapter 4 — Artifacts (Converged Route — Paru)
	"quest_0030400": {
		"mid_enter": {
			"script": "st04s_ev02",
			"title": "CHAPTER 4  //  OBLIVIATED CITY PARU",
			"set_party": ["kai", "sarisa", "ogi"],
			"toast": "Ogi joined the party in his new body!",
		},
		"half_b_enter": {
			"script": "st04s_ev03",
			"title": "CHAPTER 4  //  ABANDONED PATH",
		},
		"boss_enter": {
			"script": "st04s_ev04",
			"title": "CHAPTER 4  //  CITY CENTER",
		},
		"boss_clear": {
			"script": "st04s_ev05",
			"title": "CHAPTER 4  //  ARTIFACTS CLEARED",
		},
	},
	# Chapter 5 — A Far Journey (Converged Route — Makara Ruins)
	# Note: Retail quest_0030500.rel has NO boss_clear (0xff05); st05s_ev05 plays on the Makara Moon Teleporter
	# and immediately chains directly into Chapter 6 (Arca Plant) + st06s_ev00!
	"quest_0030500": {
		"mid_enter": {
			"script": "st05s_ev02",
			"title": "CHAPTER 5  //  SOLACE HILL",
		},
		"half_b_enter": {
			"script": "st05s_ev03",
			"title": "CHAPTER 5  //  FORGOTTEN RUINS",
		},
		"boss_enter": {
			"script": "st05s_ev04",
			"title": "CHAPTER 5  //  HALL OF LIGHT",
		},
	},
	# Chapter 6 — Truth Revealed (Converged Route — Arca Plant)
	"quest_0030600": {
		"mid_enter": {
			"script": "st06s_ev01",
			"title": "CHAPTER 6  //  MAIN PLANT",
		},
		"boss_enter": {
			"script": "st06s_ev02",
			"title": "CHAPTER 6  //  CENTRAL CORE",
		},
		"boss_clear": {
			"script": "st06s_ev03",
			"title": "CHAPTER 6  //  TRUTH REVEALED CLEARED",
		},
	},
	# Chapter 7 — Curtain Call (Converged Finale — The Dark Shrine; auto-swaps st07h -> st07nc for Newman/CAST)
	"quest_0030700": {
		"mid_enter": {
			"script": "st07h_ev02",
			"title": "CHAPTER 7  //  GRAY CROSSROADS",
		},
		"boss_enter": {
			"script": "st07h_ev03",
			"title": "CHAPTER 7  //  LIVING DARKNESS",
		},
		"boss_stage2_enter": {
			"script": "st07h_ev04",
			"title": "CHAPTER 7  //  DARK FALZ AWAKES!",
		},
		"boss_clear": {
			"script": "st07h_ev05",
			"title": "CHAPTER 7  //  CURTAIN CALL CLEARED",
		},
	},
}
var _active_boss: PSZBoss

# Procedural Multi-Half Grid Run State (PSZFieldGenerator)
var _run_plan: Dictionary = {}
var _stage_phase: String = "half_a"  # "half_a", "mid", "half_b", "boss"
var _field_bgm_mode: String = "normal"  # "normal", "battle", "rare", "boss", "clear"
var _combat_calm_timer: float = 0.0
var _cur_grid_pos: Vector2i = Vector2i(2, 2)
var _cur_rot_steps: int = 0
var _cur_cell: Dictionary = {}
var _room_portals: Array = []  # [{node: Node3D, kind: "door"/"warp"/"return", dir: "N", target: Vector2i, waypoint_state: String, ...}]
var _came_from_dir: String = ""  # Exact retail FUN_0209f498 s+68 = opposite(entered_dir)
var _portal_grace_timer: float = 0.0
var _rooms_cleared_in_run: int = 0

# Retail DS <-> Godot Cross-Play Multiplayer Sync (PSZNetClient)
var net_client: PSZNetClient = null
var _remote_peers: Dictionary = {}        # slot: int -> PSZRemotePlayer
var _remote_peer_rooms: Dictionary = {}   # slot: int -> int (room_index)
var _remote_killed_keys: Dictionary = {}  # enemy_key: int -> true
var _net_pos_accum: float = 0.0
var _co_op_stage_cleared: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	GameState.db.ensure_loaded()
	var ch := GameState.ensure_default_character()
	area_info = GameState.db.get_area(area_code)
	if area_info.is_empty():
		area_info = GameState.db.get_area("01")

	shell = PSZDualScreen.new()
	add_child(shell)
	shell.build(true)

	_build_room_sequence()
	_setup_environment()

	_room_root = Node3D.new()
	_room_root.name = "RoomGeometry"
	shell.top_viewport.add_child(_room_root)

	stage_objects = PSZStageObjects.new()
	stage_objects.name = "StageObjects"
	shell.top_viewport.add_child(stage_objects)
	_refresh_trap_vision()
	stage_objects.container_broken.connect(_on_container_broken)
	stage_objects.treasure_chest_opened.connect(_on_treasure_chest_opened)
	stage_objects.recovery_pod_used.connect(_on_recovery_pod_used)
	stage_objects.trap_triggered.connect(_on_trap_triggered)
	stage_objects.heal_trap_triggered.connect(_on_heal_trap_triggered)
	stage_objects.player_trap_detonated.connect(_on_player_trap_detonated)
	stage_objects.bear_trap_captured.connect(_on_bear_trap_captured)
	stage_objects.bear_trap_released.connect(_on_bear_trap_released)
	stage_objects.trap_disarmed.connect(_on_trap_disarmed)
	stage_objects.sensor_triggered.connect(_on_sensor_triggered)
	stage_objects.switch_activated.connect(_on_switch_activated)
	stage_objects.turret_fired.connect(_on_turret_fired)
	stage_objects.bomb_exploded.connect(_on_bomb_exploded)
	stage_objects.key_collected.connect(_on_key_collected)
	stage_objects.message_pack_read.connect(func(txt: String): hud.show_message(txt, 4.2))
	stage_objects.dark_room_changed.connect(_on_dark_room_changed)

	_entities_root = Node3D.new()
	_entities_root.name = "Entities"
	shell.top_viewport.add_child(_entities_root)

	player = PSZPlayer.new()
	player.name = "Player"
	shell.top_viewport.add_child(player)
	player.initialize(ch, collision, self)
	player.player_defeated.connect(_on_player_defeated)

	camera = PSZCamera.new()
	camera.name = "PSZCamera"
	shell.top_viewport.add_child(camera)
	camera.current = true
	camera.attach_target(player)

	hud = PSZHUD.new()
	add_child(hud)
	hud.mount(shell)
	hud.update_player(player)
	player.stats_changed.connect(func(): hud.update_player(player))
	player.status_message.connect(func(m: String): hud.show_message(m))
	hud.palette_action_pressed.connect(_on_palette_action)
	hud.interact_button_pressed.connect(_trigger_interact)
	hud.menu_button_pressed.connect(_open_pause)
	hud.radar_clicked.connect(_open_pause_map)

	_create_boss_bar()

	pause_menu = PSZPauseMenu.new()
	shell.bottom_root.add_child(pause_menu)
	pause_menu.closed.connect(func():
		player.controls_enabled = true
		hud.update_player(player)
	)

	QuestManager.begin_deployed_quest()
	QuestManager.quest_completed.connect(func(q: Dictionary, _rm: int, _re: int):
		var cspec := _get_chained_story_exit_spec()
		if not cspec.is_empty():
			hud.show_message("OBJECTIVE COMPLETE: %s! Enter the %s!" % [str(q.get("title", "")), str(cspec.get("portal_label", "Teleporter"))], 5.0)
		else:
			hud.show_message("OBJECTIVE COMPLETE: %s! Enter the Telepipe -> Report at Guild!" % str(q.get("title", "")), 5.0)
		hud.update_player(player)
	)

	_field_bgm_mode = "normal"
	_combat_calm_timer = 0.0
	bgm_player = PSZAudioFX.create_bgm_player(self, PSZAudioFX.get_stage_bgm(area_code, "normal"), GameState.bgm_volume)
	PSZAudioFX.preload_bgm(PSZAudioFX.get_stage_bgm(area_code, "battle"))
	PSZAudioFX.preload_bgm(PSZAudioFX.get_stage_bgm(area_code, "rare"))
	_remote_root = Node3D.new()
	_remote_root.name = "RemotePeers"
	shell.top_viewport.add_child(_remote_root)
	_setup_net_from_args()
	_load_room(0)


# ==============================================================================
# CROSS-PLAY (DS <-> Godot) — see tools/ds_crossplay_bridge.py
# ==============================================================================
var _remote_root: Node3D


func _cmd_arg(key: String) -> String:
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	if OS.has_feature("web"):
		var v = JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s')" % key)
		if v != null:
			return str(v)
	return ""


func _setup_net_from_args() -> void:
	var url := _cmd_arg("net")
	if url.is_empty():
		return
	net_client = PSZNetClient.new()
	net_client.name = "PSZNetClient"
	add_child(net_client)
	net_client.connected_to_bridge.connect(func(_s: int):
		var ch := GameState.get_active_character()
		net_client.send_join(ch.char_name if ch else "Godot", "HUmar", player.hp, player.max_hp, player.pp, player.max_pp)
		_send_room_change()
		hud.show_message("Cross-play: connected to bridge (slot %d)" % net_client.local_slot, 2.5)
	)
	net_client.stage_seed_received.connect(_on_net_seed)
	net_client.peer_joined.connect(func(slot: int, pname: String, _c: String, _h: int, _mh: int):
		_ensure_remote_peer(slot, pname)
		hud.show_message("%s joined the party!" % pname, 2.5)
	)
	net_client.peer_room_changed.connect(func(slot: int, ridx: int):
		_remote_peer_rooms[slot] = ridx
		_refresh_remote_visibility()
	)
	net_client.peer_pos_updated.connect(_on_net_peer_pos)
	net_client.peer_attacked.connect(func(slot: int, step: int):
		if _remote_peers.has(slot):
			(_remote_peers[slot] as PSZRemotePlayer).trigger_attack(step)
	)
	net_client.remote_enemy_damaged.connect(_on_net_enemy_damaged)
	net_client.remote_enemy_killed.connect(_on_net_enemy_killed)
	net_client.remote_gate_unlocked.connect(_on_net_gate_unlocked)
	net_client.remote_stage_cleared.connect(func(_s: int): _co_op_stage_cleared = true)
	var seed_s := _cmd_arg("seed")
	if not seed_s.is_empty():
		var sv := seed_s.hex_to_int() if seed_s.begins_with("0x") else seed_s.to_int()
		_build_room_sequence(sv)
	net_client.connect_to_bridge(url)


func _on_net_seed(seed_u32: int, _area: String, _story: bool) -> void:
	if int(_run_plan.get("seed", -1)) == seed_u32:
		return
	# Only re-roll while still in the start room so both clients share the retail map.
	if _stage_phase == "half_a" and str(_cur_cell.get("role", "")) == "start":
		_build_room_sequence(seed_u32)
		_remote_killed_keys.clear()
		_load_room(0)
		hud.show_message("Synced retail stage seed 0x%04x from host" % seed_u32, 2.5)


func _send_room_change() -> void:
	if net_client == null or not net_client.is_connected_bridge:
		return
	net_client.send_room_change(int(area_code.to_int()), int(_cur_cell.get("room_index", -1)), str(_cur_cell.get("room_id", "")))


func _ensure_remote_peer(slot: int, pname: String = "") -> PSZRemotePlayer:
	if _remote_peers.has(slot):
		return _remote_peers[slot]
	var rp := PSZRemotePlayer.new()
	_remote_root.add_child(rp)
	rp.setup(slot, pname if not pname.is_empty() else "P%d" % (slot + 1))
	_remote_peers[slot] = rp
	_refresh_remote_visibility()
	return rp


func _refresh_remote_visibility() -> void:
	var my_room := int(_cur_cell.get("room_index", -1))
	for slot in _remote_peers.keys():
		var rp := _remote_peers[slot] as PSZRemotePlayer
		rp.visible = int(_remote_peer_rooms.get(slot, -2)) == my_room


func _on_net_peer_pos(slot: int, lx: float, lz: float, yaw_u16: int, _flag: int) -> void:
	if net_client != null and slot == net_client.local_slot:
		return
	var rp := _ensure_remote_peer(slot)
	# Exact DS local room coords -> Godot world coords for all 4 rotations (0/1/2/3):
	# Matches PSZCollision.load_from_json & PSZStageObjects (rotate_xz by _cur_rot_steps).
	var gp2 := PSZCollision.rotate_xz(Vector2(lx, lz), _cur_rot_steps)
	var gp := Vector3(gp2.x, 0.0, gp2.y)
	var yaw := rp.target_yaw
	var mv := gp - rp.target_pos
	if mv.length() > 0.02:
		yaw = atan2(-mv.x, -mv.z)
	rp.apply_net_pos(gp, yaw, not rp.visible)


func _find_enemy_by_key(ekey: int) -> PSZEnemy:
	for e in _active_enemies:
		if is_instance_valid(e) and e.enemy_key == ekey:
			return e
	return null


func _on_net_enemy_damaged(ekey: int, dmg: int, hp_after: int, _slot: int) -> void:
	var e := _find_enemy_by_key(ekey)
	if e == null:
		return
	if hp_after <= 0:
		e.force_remote_kill()
	else:
		e.apply_damage(maxi(1, e.hp - hp_after) if e.hp > hp_after else dmg, Vector3.ZERO, false, Color(0.35, 0.95, 1.0), true)


func _on_net_enemy_killed(ekey: int, _slot: int) -> void:
	_remote_killed_keys[ekey] = true
	var e := _find_enemy_by_key(ekey)
	if e != null:
		e.force_remote_kill()


func _on_net_gate_unlocked(ridx: int, dname: String) -> void:
	var half_d: Dictionary = _run_plan.get(_stage_phase, {})
	for c in half_d.get("cells", {}).values():
		if int(c.get("room_index", -1)) == ridx and c.has("gates_unlocked"):
			(c["gates_unlocked"] as Dictionary)[dname] = true
	if int(_cur_cell.get("room_index", -1)) == ridx:
		for pinfo in _room_portals:
			if str(pinfo.get("dir", "")) == dname:
				pinfo["unlocked"] = true
				_update_portal_visual(pinfo)


func _tick_net(delta: float) -> void:
	if net_client == null or not net_client.is_connected_bridge or player == null:
		return
	_net_pos_accum += delta
	if _net_pos_accum >= 0.1:
		_net_pos_accum = 0.0
		# Convert Godot world coords -> DS local room coords via inverse rotation (4 - _cur_rot_steps) % 4
		var lp2 := PSZCollision.rotate_xz(Vector2(player.position.x, player.position.z), posmod(4 - _cur_rot_steps, 4))
		net_client.send_player_pos(lp2.x, lp2.y, player.rotation.y)


func _create_boss_bar() -> void:
	_boss_bar_panel = PanelContainer.new()
	_boss_bar_panel.anchor_left = 0.5
	_boss_bar_panel.anchor_right = 0.5
	_boss_bar_panel.offset_left = -240
	_boss_bar_panel.offset_right = 240
	_boss_bar_panel.offset_top = 86
	_boss_bar_panel.offset_bottom = 132
	_boss_bar_panel.visible = false
	var boss_sb := StyleBoxFlat.new()
	boss_sb.bg_color = Color(0.06, 0.10, 0.19, 0.92)
	boss_sb.border_color = Color(0.92, 0.32, 0.26, 0.95)
	boss_sb.set_border_width_all(2)
	boss_sb.set_corner_radius_all(6)
	boss_sb.content_margin_left = 10
	boss_sb.content_margin_right = 10
	boss_sb.content_margin_top = 4
	boss_sb.content_margin_bottom = 6
	_boss_bar_panel.add_theme_stylebox_override("panel", boss_sb)
	shell.top_overlay.add_child(_boss_bar_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_boss_bar_panel.add_child(vb)
	_boss_bar_lbl = Label.new()
	_boss_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_bar_lbl.add_theme_font_size_override("font_size", 13)
	_boss_bar_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.85))
	_boss_bar_lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.03, 0.03, 0.95))
	_boss_bar_lbl.add_theme_constant_override("outline_size", 3)
	vb.add_child(_boss_bar_lbl)
	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size = Vector2(0, 14)
	_boss_bar.modulate = Color(1.0, 0.25, 0.25)
	vb.add_child(_boss_bar)


func _build_room_sequence(seed_override: int = 0, settings_override: Dictionary = {}) -> void:
	room_sequence.clear()
	_run_plan = PSZFieldGenerator.generate_run(area_code, area_info, seed_override, settings_override, QuestManager.has_active_quest())
	_stage_phase = "half_a"
	_rooms_cleared_in_run = 0
	_remote_killed_keys.clear()
	_shrine_boss_stage = 1
	_boss_climax_waves.clear()
	_boss_climax_wave_idx = 0
	_boss_climax_total_waves = 0
	var ha: Dictionary = _run_plan.get("half_a", {})
	_cur_grid_pos = ha.get("start_pos", Vector2i(2, 2))
	# Keep room_sequence populated for any code inspecting room_sequence.size()
	for c in ha.get("cells", {}).values():
		room_sequence.append(c)
	var hb: Dictionary = _run_plan.get("half_b", {})
	for c in hb.get("cells", {}).values():
		room_sequence.append(c)
	var br: Dictionary = _run_plan.get("boss_room", {})
	if not br.is_empty():
		room_sequence.append(br)


func _setup_environment() -> void:
	var sky: Array = area_info.get("sky_color", [0.55, 0.72, 0.90])
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(float(sky[0]), float(sky[1]), float(sky[2]))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.86, 0.95)
	env.ambient_light_energy = 1.0
	if area_code == "03":
		# Rioh Snowfield: crisp mid-range visibility with subtle winter horizon haze (no whiteout!)
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 28.0
		env.fog_depth_end = 120.0
		env.fog_depth_curve = 1.25
		env.fog_density = 0.45
		env.fog_light_color = Color(0.68, 0.78, 0.90)
		env.fog_light_energy = 0.85
	elif area_code == "02":
		# Ozette Wetlands: crisp fog-free visibility with warm overcast daylight (matches retail DS)
		env.ambient_light_color = Color(0.86, 0.85, 0.80)
		env.fog_enabled = false
	elif area_code == "07":
		env.fog_enabled = true
		env.fog_light_color = env.background_color
		env.fog_density = 0.015
	_stage_env = env
	we.environment = env
	shell.top_viewport.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45.0, 28.0, 0.0)
	sun.light_energy = 1.2
	shell.top_viewport.add_child(sun)
	_stage_sun = sun

	_base_ambient_color = env.ambient_light_color
	_base_ambient_energy = env.ambient_light_energy
	_base_fog_enabled = env.fog_enabled
	_base_fog_mode = env.fog_mode
	_base_fog_begin = env.fog_depth_begin
	_base_fog_end = env.fog_depth_end
	_base_fog_curve = env.fog_depth_curve
	_base_fog_density = env.fog_density
	_base_fog_light_color = env.fog_light_color
	_base_fog_light_energy = env.fog_light_energy
	_base_sun_energy = sun.light_energy

	if area_code == "03":
		_setup_rioh_snow()


func _on_dark_room_changed(darkness: float, _lit: bool) -> void:
	if _stage_env == null:
		return
	var d := clampf(darkness, 0.0, 1.0)
	if d <= 0.001:
		_stage_env.ambient_light_color = _base_ambient_color
		_stage_env.ambient_light_energy = _base_ambient_energy
		_stage_env.fog_enabled = _base_fog_enabled
		_stage_env.fog_mode = _base_fog_mode as Environment.FogMode
		_stage_env.fog_depth_begin = _base_fog_begin
		_stage_env.fog_depth_end = _base_fog_end
		_stage_env.fog_depth_curve = _base_fog_curve
		_stage_env.fog_density = _base_fog_density
		_stage_env.fog_light_color = _base_fog_light_color
		_stage_env.fog_light_energy = _base_fog_light_energy
		if _stage_sun != null and is_instance_valid(_stage_sun):
			_stage_sun.light_energy = _base_sun_energy
		return
	_stage_env.ambient_light_color = _base_ambient_color.lerp(Color(0.06, 0.06, 0.10), d)
	_stage_env.ambient_light_energy = lerpf(_base_ambient_energy, 0.08, d)
	_stage_env.fog_enabled = true
	_stage_env.fog_mode = Environment.FOG_MODE_DEPTH
	var base_b := _base_fog_begin if _base_fog_enabled else 45.0
	var base_e := _base_fog_end if _base_fog_enabled else 90.0
	_stage_env.fog_depth_begin = lerpf(base_b, 2.5, d)
	_stage_env.fog_depth_end = lerpf(base_e, 11.0, d)
	_stage_env.fog_depth_curve = 1.0
	_stage_env.fog_density = lerpf(_base_fog_density if _base_fog_enabled else 0.0, 0.96, d)
	_stage_env.fog_light_color = (_base_fog_light_color if _base_fog_enabled else Color(0.05, 0.05, 0.08)).lerp(Color(0.01, 0.01, 0.02), d)
	_stage_env.fog_light_energy = lerpf(_base_fog_light_energy, 0.15, d)
	if _stage_sun != null and is_instance_valid(_stage_sun):
		_stage_sun.light_energy = lerpf(_base_sun_energy, 0.12, d)


func _setup_rioh_snow() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.095, 0.095)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0)])
	var rtex := GradientTexture2D.new()
	rtex.gradient = grad
	rtex.fill = GradientTexture2D.FILL_RADIAL
	rtex.fill_from = Vector2(0.5, 0.5)
	rtex.fill_to = Vector2(0.5, 0.0)
	rtex.width = 32
	rtex.height = 32

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = Color(0.96, 0.99, 1.0, 0.76)
	mat.albedo_texture = rtex
	quad.material = mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = 130

	_snow_particles.clear()
	_snow_time = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 30303
	for i in range(130):
		var p := {
			"dx": rng.randf_range(-14.0, 14.0),
			"dy": rng.randf_range(0.2, 13.5),
			"dz": rng.randf_range(-14.0, 14.0),
			"vy": rng.randf_range(1.3, 2.3),
			"vx": rng.randf_range(0.20, 0.55),
			"vz": rng.randf_range(-0.15, 0.25),
			"scale": rng.randf_range(0.65, 1.25),
			"phase": rng.randf_range(0.0, TAU),
			"freq": rng.randf_range(0.9, 2.2),
		}
		_snow_particles.append(p)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(p["scale"])), Vector3(float(p["dx"]), float(p["dy"]), float(p["dz"]))))

	_snow_mmi = MultiMeshInstance3D.new()
	_snow_mmi.name = "RiohSnowParticles"
	_snow_mmi.multimesh = mm
	_snow_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.top_viewport.add_child(_snow_mmi)


func _update_rioh_snow(delta: float) -> void:
	if _snow_mmi == null or not is_instance_valid(_snow_mmi) or _snow_mmi.multimesh == null:
		return
	var mm := _snow_mmi.multimesh
	_snow_time += delta
	var center := player.global_position if (player != null and is_instance_valid(player)) else Vector3.ZERO
	for i in range(_snow_particles.size()):
		var p: Dictionary = _snow_particles[i]
		var dy := float(p["dy"]) - float(p["vy"]) * delta
		if dy < 0.2:
			dy += 13.3
		var flutter := sin(_snow_time * float(p["freq"]) + float(p["phase"])) * 0.35 * delta
		var dx := wrapf(float(p["dx"]) + float(p["vx"]) * delta + flutter - center.x, -14.0, 14.0) + center.x
		var dz := wrapf(float(p["dz"]) + float(p["vz"]) * delta - center.z, -14.0, 14.0) + center.z
		p["dx"] = dx
		p["dy"] = dy
		p["dz"] = dz
		var sc := float(p["scale"])
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), Vector3(dx, center.y + dy, dz)))


func _load_room(_idx: int, entry_dir: String = "") -> void:
	for c in _room_root.get_children():
		_room_root.remove_child(c)
		c.queue_free()
	for c in _entities_root.get_children():
		_entities_root.remove_child(c)
		c.queue_free()
	_active_enemies.clear()
	_partners.clear()
	_drops.clear()
	_room_portals.clear()
	_exit_portal = null
	_portal_unlocked = false
	_active_boss = null
	_boss_zsky_node = null
	_boss_bar_panel.visible = false
	_portal_grace_timer = 0.85
	_partner_revives_remaining = 3
	_defeat_sequence_active = false
	_came_from_dir = entry_dir  # Retail FUN_0209f498: opposite of travel dir = exact doorway we came from!

	var room_id := ""
	var glb_path := ""
	var col_path := ""
	_cur_rot_steps = 0
	_cur_cell = {}
	in_boss_room = (_stage_phase == "boss")

	if _stage_phase == "half_a" or _stage_phase == "half_b":
		var half_d: Dictionary = _run_plan.get(_stage_phase, {})
		var cells: Dictionary = half_d.get("cells", {})
		if not cells.has(_cur_grid_pos):
			_cur_grid_pos = half_d.get("start_pos", Vector2i(2, 2))
		_cur_cell = cells.get(_cur_grid_pos, {})
		_cur_cell["visited"] = true
		room_id = str(_cur_cell.get("room_id", ""))
		glb_path = str(_cur_cell.get("glb", ""))
		col_path = str(_cur_cell.get("collision", ""))
		_cur_rot_steps = int(_cur_cell.get("rot_steps", 0))
	elif _stage_phase == "mid":
		var mr: Dictionary = _run_plan.get("mid_room", {})
		_cur_cell = mr
		room_id = str(mr.get("id", "s%se_ia1" % area_code))
		glb_path = str(mr.get("glb", ""))
		col_path = str(mr.get("collision", ""))
	else:
		var br: Dictionary = _run_plan.get("boss_room", {})
		if area_code == "07":
			var want_id := "s07z_na1" if _shrine_boss_stage == 1 else "s07z_na2"
			for ar in area_info.get("all_rooms", []):
				if str((ar as Dictionary).get("id", "")) == want_id:
					br = ar as Dictionary
					break
		room_id = str(br.get("id", "s%sz_na1" % area_code))
		glb_path = str(br.get("glb", ""))
		col_path = str(br.get("collision", ""))

	_send_room_change()
	if _remote_root != null:
		_refresh_remote_visibility()
	collision.load_from_json(col_path, _cur_rot_steps)
	_room_root.rotation.y = float(_cur_rot_steps) * PI * 0.5
	if not glb_path.is_empty():
		var room_inst := PSZAssetLoader.instantiate_model(glb_path)
		if room_inst != null:
			_room_root.add_child(room_inst)
			PSZModManager.apply_3d_overrides(room_inst, glb_path)
	PSZStageUVAnimator.attach_to_room(_room_root, room_id)
	if in_boss_room:
		var zsky_path := "res://assets/objects/special_%sz/o0s_zsky.glb" % area_code
		var zsky := PSZAssetLoader.instantiate_model(zsky_path)
		if zsky != null:
			zsky.name = "BossZSky"
			_room_root.add_child(zsky)
			PSZModManager.apply_3d_overrides(zsky, zsky_path)
			_boss_zsky_node = zsky

	# Position player cleanly at the EXACT retail file_002 entrance spawn coordinate facing into the room!
	var center := collision.get_spawn_center() if collision.valid else Vector3.ZERO
	if not entry_dir.is_empty() and collision.valid:
		var dp := collision.get_door_spawn(entry_dir)
		player.position = Vector3(dp.x, 0.0, dp.y)
		match entry_dir:
			"N": player.rotation.y = PI       # Entered from North -> face South
			"S": player.rotation.y = 0.0      # Entered from South -> face North
			"E": player.rotation.y = PI * 0.5 # Entered from East  -> face West
			"W": player.rotation.y = -PI * 0.5
	elif collision.valid:
		if _stage_phase == "half_a" or _stage_phase == "half_b":
			player.position = Vector3(center.x, 0.0, center.z)
			var nbs: Dictionary = _cur_cell.get("neighbors", {})
			if not nbs.is_empty():
				var exit_dir := str(nbs.keys()[0])
				match exit_dir:
					"N": player.rotation.y = 0.0
					"S": player.rotation.y = PI
					"E": player.rotation.y = -PI * 0.5
					"W": player.rotation.y = PI * 0.5
			else:
				player.rotation.y = 0.0
		else:
			var edge := collision.get_door_spawn("S")
			player.position = Vector3(edge.x, 0.0, edge.y)
			player.rotation.y = 0.0
	else:
		player.position = Vector3(0.0, 0.0, 6.0)
		player.rotation.y = 0.0
	camera.attach_target(player)

	var area_name := str(area_info.get("name", "Field"))
	var phase_tag := ""
	match _stage_phase:
		"half_a": phase_tag = "[A] (%d,%d) %s" % [_cur_grid_pos.x, _cur_grid_pos.y, room_id.get_slice("_", 1).to_upper()]
		"mid": phase_tag = "[INTERMISSION]"
		"half_b": phase_tag = "[B] (%d,%d) %s" % [_cur_grid_pos.x, _cur_grid_pos.y, room_id.get_slice("_", 1).to_upper()]
		"boss": phase_tag = "[BOSS ARENA]"
	hud.set_area_header("%s  %s" % [area_name.to_upper(), phase_tag])

	if not in_boss_room:
		var role := str(_cur_cell.get("role", ""))
		var is_start := (role == "start")
		var is_safe_room := is_start or (role == "gate")
		# Retail PSZ: ZERO breakable boxes in starting area (sa1)!
		var rseed := int(_cur_cell.get("room_seed", hash(room_id)))
		var rem_slots: Array = []
		var collected_k := int(_cur_cell.get("keys_collected", 0))
		var raw_slots: Array = _cur_cell.get("key_slots", [])
		var kcnt := int(_cur_cell.get("key_count", 1 if bool(_cur_cell.get("has_key", false)) else 0))
		if not bool(_cur_cell.get("key_collected", false)) and collected_k < kcnt:
			for si in range(collected_k, kcnt):
				rem_slots.append(int(raw_slots[si]) if si < raw_slots.size() and int(raw_slots[si]) >= 0 else si)
		_refresh_trap_vision()
		stage_objects.populate_room(room_id, area_code, collision, _cur_rot_steps, not is_safe_room, not is_start, role == "treasure", rseed, rem_slots, false, false, int(_cur_cell.get("retail_deploy", -1)))
		# Place player at exact retail tid=0x01 spawn point in Transition Areas (s0*e_ia1) & Start Rooms (s0*a/b_sa1)!
		if stage_objects.has_player_spawn and (_stage_phase == "mid" or (entry_dir.is_empty() and is_start)):
			player.position = stage_objects.player_spawn_point
			if _stage_phase == "mid":
				player.rotation.y = 0.0
			camera.attach_target(player)
	else:
		var prefer_s := QuestManager.has_active_quest() and str(QuestManager.active_quest.get("category", "")) == "story"
		_refresh_trap_vision()
		stage_objects.populate_room(room_id, area_code, collision, 0, false, true, false, hash(room_id), 0, true, prefer_s)
		if stage_objects.has_player_spawn:
			player.position = stage_objects.player_spawn_point
			player.rotation.y = 0.0
			camera.attach_target(player)

	if in_boss_room and bgm_player != null:
		var bgm_key := str(area_info.get("boss_id", ""))
		if area_code == "07":
			bgm_key = "boss_mother" if _shrine_boss_stage == 1 else "boss_darkfalz"
		var bpath := PSZAudioFX.get_boss_bgm(bgm_key, area_code)
		_field_bgm_mode = "boss"
		_combat_calm_timer = 0.0
		PSZAudioFX.switch_bgm(bgm_player, bpath, GameState.bgm_volume, 0.55, false)

	_spawn_story_partners()
	_spawn_room_enemies(center, room_id)
	_spawn_grid_portals(center)
	_sync_hud_keys()
	_evaluate_field_bgm(1.0)

	# If returning to an already-cleared combat room whose chest wasn't opened yet, respawn the chest at its retail 0x0a spot!
	if not in_boss_room and bool(_cur_cell.get("cleared", false)) and bool(_cur_cell.get("chest_spawned", false)) and not bool(_cur_cell.get("chest_opened", false)):
		var saved_cpos: Vector3 = _cur_cell.get("chest_pos", stage_objects.get_chest_spawn_pos(center, int(_cur_cell.get("room_seed", 0))))
		stage_objects.spawn_treasure_chest(saved_cpos, false, str(_cur_cell.get("role", "")) == "treasure")

	# Trigger authentic retail in-stage Story VN Events for room/phase transitions!
	if _stage_phase == "half_a" and str(_cur_cell.get("role", "")) == "start":
		_try_trigger_pending_arrival_event()
	elif _stage_phase == "mid":
		_try_trigger_story_event("mid_enter")
	elif _stage_phase == "half_b":
		var role_b := str(_cur_cell.get("role", ""))
		if role_b == "start":
			_try_trigger_story_event("half_b_enter")
		elif role_b == "gate":
			_try_trigger_story_event("half_b_gate_enter")
	elif in_boss_room:
		var boss_ev_key := "boss_stage2_enter" if (area_code == "07" and _shrine_boss_stage == 2) else "boss_enter"
		var fired_vn := _try_trigger_story_event(boss_ev_key)
		if fired_vn:
			set_meta("_pending_boss_intro", true)
		else:
			_play_boss_intro_cutscene()


func _get_active_half() -> Dictionary:
	if _stage_phase == "half_a" or _stage_phase == "half_b":
		return _run_plan.get(_stage_phase, {})
	return {}


func _get_keys_held() -> int:
	var hd := _get_active_half()
	return int(hd.get("keys_held", 0))


func _set_keys_held(val: int) -> void:
	var hd := _get_active_half()
	if not hd.is_empty():
		hd["keys_held"] = maxi(0, val)
	_sync_hud_keys()


func _sync_hud_keys() -> void:
	if hud != null:
		hud.set_keys(_get_keys_held())


func get_active_enemies() -> Array[PSZEnemy]:
	return _active_enemies


func _spawn_story_partners() -> void:
	# Clear any existing partner nodes before spawning current roster
	for p in _partners:
		if is_instance_valid(p):
			p.queue_free()
	_partners.clear()
	# Authentic PSZ Story Party Companions by active quest / race route!
	#   Human Ch.1 (The Valley King): Kai
	#   Newman Ch.1 (Swamp Devil) & CAST Ch.1 (Memories Opened): Sarisa
	#   Ch.2-3: Kai + Sarisa | Ch.4-5: Kai + Sarisa + Ogi | Ch.6-7: Sarisa + Ogi + Reve
	var partner_ids: Array[String] = []
	var aq_id := str(QuestManager.active_quest.get("id", "")) if QuestManager.has_active_quest() else ""
	var ch := GameState.get_active_character()
	var race_idx := ch.get_race_index(GameState.db) if ch != null else 0
	var chap := clampi(ch.get_effective_progress(GameState.db) / 1000, 1, 8) if ch != null else 1

	if _story_party_override_set:
		partner_ids.assign(_story_party_override)
	elif aq_id == "quest_0030100" or (aq_id.is_empty() and area_code == "01" and chap == 1 and race_idx == 0):
		partner_ids = ["kai"]
	elif aq_id in ["quest_0030101", "quest_0030102"] or (chap == 1 and race_idx != 0 and area_code in ["02", "03"]):
		partner_ids = ["sarisa"]
	else:
		match area_code:
			"01":
				if chap == 1:
					partner_ids = ["kai"]
				else:
					partner_ids = ["kai", "sarisa"]
			"02": partner_ids = ["kai", "sarisa"]
			"03": partner_ids = ["kai", "sarisa"]
			"04": partner_ids = ["kai", "sarisa", "ogi"]
			"05":
				if aq_id == "quest_0030400" or not QuestManager.has_ogi_body(ch):
					partner_ids = ["kai", "sarisa"]  # Ogi is still a head only until st04s_ev02 (mid_enter) installs his new body!
				else:
					partner_ids = ["kai", "sarisa", "ogi"]
			"06": partner_ids = ["sarisa", "ogi", "reve"]
			"07": partner_ids = ["kai", "sarisa", "ogi"]
	for i in range(partner_ids.size()):
		var pnpc := PSZPartnerNPC.new()
		var off := Vector2(1.6 if (i % 2 == 0) else -1.6, 1.4 + float(i) * 0.5)
		var wp := collision.find_nearest_walkable(Vector2(player.position.x + off.x, player.position.z + off.y)) if collision.valid else Vector2(player.position.x + off.x, player.position.z + off.y)
		pnpc.position = Vector3(wp.x, 0.0, wp.y)
		_entities_root.add_child(pnpc)
		pnpc.setup(partner_ids[i], collision, player, self, i)
		_partners.append(pnpc)
	if current_room_idx == 0 and not _partners.is_empty():
		hud.show_message("%s joined your party! Let's clear %s!" % [_partners[0].display_name, str(area_info.get("name", "the area"))], 3.2)


func _spawn_room_enemies(center: Vector3, room_id: String) -> void:
	var diff_m := GameState.get_difficulty_multiplier()
	if in_boss_room:
		_boss_climax_waves.clear()
		_boss_climax_wave_idx = 0
		_boss_climax_total_waves = 0
		if area_code == "03" or area_code == "04":
			# Authentic Retail Climax Rooms (s03z_na1 / s04z_na1): roll multi-wave elite packs from group_*.rel!
			var tbl_k := "s" if QuestManager.has_active_quest() else "d"
			var rseed := int(_run_plan.get("seed", randi())) + int(area_code) * 97
			var prng := PSZRetailPRNG.new(rseed)
			var gen := PSZEnemyGenerator.generate_retail_enemies([{"room_id": room_id, "flags51": 0}], prng, tbl_k, 1, false, 0)
			_boss_climax_waves = (gen.get("per_room_waves", {}).get(0, []) as Array).duplicate()
			if _boss_climax_waves.is_empty():
				var fb_slugs := ["gorilla_rare", "gorilla", "gorilla_female"] if area_code == "03" else ["armadillo_rare", "armadillo", "armadillo"]
				_boss_climax_waves = [{"species_slugs": fb_slugs, "slots": [0, 1, 2], "enemy_keys": [0, 1, 2], "flags": [0, 0, 0]}]
			_boss_climax_total_waves = _boss_climax_waves.size()
			_spawn_climax_pack_wave(center, room_id, 0)
			return

		var bid := str(area_info.get("boss_id", ""))
		if area_code == "07":
			bid = "boss_mother" if _shrine_boss_stage == 1 else "boss_darkfalz"
		elif bid.is_empty() or bid == "<null>":
			bid = "boss_dragon"
		var raw_binfo := GameState.db.get_enemy(bid)
		if not raw_binfo.is_empty():
			var binfo := raw_binfo.duplicate(true)
			binfo["is_boss"] = true
			var boss := PSZBoss.new()
			if bid == "boss_octopus":
				boss.position = Vector3.ZERO
			else:
				var bp := collision.find_nearest_walkable(Vector2(center.x, center.z - 4.0)) if collision.valid else Vector2(0.0, -4.0)
				boss.position = Vector3(bp.x, 0.0, bp.y)
			_entities_root.add_child(boss)
			boss.setup(binfo, collision, player, diff_m)
			boss.defeated.connect(_on_enemy_defeated)
			boss.boss_announcement.connect(func(msg: String): hud.show_message(msg, 2.5))
			boss.minion_spawn_requested.connect(_on_boss_minion_spawn)
			_active_enemies.append(boss)
			_active_boss = boss
			_boss_bar_panel.visible = true
			_boss_bar_lbl.text = str(binfo.get("name", "BOSS")).to_upper()
			_boss_bar.max_value = boss.max_hp
			_boss_bar.value = boss.hp

			if bid == "boss_mother" and _shrine_boss_stage == 1:
				var p_info := GameState.db.get_enemy("boss_mother_piece")
				if not p_info.is_empty():
					var piece_coords := [Vector3(-4.2, 0.0, -1.0), Vector3(4.2, 0.0, -1.0), Vector3(0.0, 0.0, 2.2)]
					var linked_pieces: Array[PSZEnemy] = []
					for pi in range(piece_coords.size()):
						var d_p := p_info.duplicate(true)
						d_p["piece_variant"] = pi
						d_p["is_boss"] = false
						d_p["name"] = "Mother Piece %s" % ["Alpha", "Beta", "Gamma"][pi]
						var piece := PSZBoss.new()
						var pw := collision.find_nearest_walkable(Vector2(piece_coords[pi].x, piece_coords[pi].z)) if collision.valid else Vector2(piece_coords[pi].x, piece_coords[pi].z)
						piece.position = Vector3(pw.x, 0.0, pw.y)
						_entities_root.add_child(piece)
						piece.setup(d_p, collision, player, diff_m)
						piece.defeated.connect(_on_enemy_defeated)
						_active_enemies.append(piece)
						linked_pieces.append(piece)
					boss.register_mother_pieces_and_pillars(linked_pieces, _entities_root)

			hud.show_message("WARNING: %s!" % str(binfo.get("name", "BOSS")).to_upper(), 3.2)
			return

	# Safe rooms (Start sa1, Goal ga1 with 0 waves) or already-cleared rooms spawn 0 enemies!
	# Transition Area (mid / s0*e_ia1) DOES have retail combat waves (deploy/s/s0*e_ia1.deploy.json).
	if bool(_cur_cell.get("cleared", false)) or int(_cur_cell.get("waves_remaining", 0)) <= 0:
		return

	_spawn_current_wave(center, room_id)


func _spawn_climax_pack_wave(center: Vector3, room_id: String, widx: int) -> void:
	if widx < 0 or widx >= _boss_climax_waves.size():
		return
	var diff_m := GameState.get_difficulty_multiplier()
	var rw: Dictionary = _boss_climax_waves[widx]
	var slugs: Array = rw.get("species_slugs", [])
	var slots: Array = rw.get("slots", [])
	var ekeys: Array = rw.get("enemy_keys", [])
	var eflags: Array = rw.get("flags", [])
	var dmode := "s" if QuestManager.has_active_quest() else "d"
	var deploy := GameState.db.get_deploy_data(room_id, dmode)
	var raw_pts: Array = deploy.get("spawn_points", [])
	var total_hp := 0
	for i in range(slugs.size()):
		var einfo := GameState.db.get_enemy(str(slugs[i]))
		if einfo.is_empty():
			continue
		var slot_idx := int(slots[i]) if i < slots.size() else i
		var target_2d: Vector2
		if slot_idx >= 0 and slot_idx < raw_pts.size() and raw_pts[slot_idx] is Array and raw_pts[slot_idx].size() >= 2:
			target_2d = Vector2(float(raw_pts[slot_idx][0]), float(raw_pts[slot_idx][1]))
		else:
			var ang := float(i) * TAU / float(maxi(1, slugs.size()))
			target_2d = Vector2(center.x + cos(ang) * 5.0, center.z + sin(ang) * 5.0)
		var sp := collision.find_nearest_walkable(target_2d) if collision.valid else target_2d
		var en := PSZEnemy.new()
		en.enemy_key = int(ekeys[i]) if i < ekeys.size() else i
		en.retail_slot = slot_idx
		en.position = Vector3(sp.x, 0.0, sp.y)
		_entities_root.add_child(en)
		var mflags := int(eflags[i]) if i < eflags.size() else 0
		en.setup(einfo, collision, player, diff_m, (mflags & 2) != 0)
		var qsc_c := QuestManager.get_active_quest_stat_scale(false)
		var chp_s := float(qsc_c.get("hp", 1.0))
		var catp_s := float(qsc_c.get("atp", 1.0))
		var cdfp_s := float(qsc_c.get("dfp", 1.0))
		if not is_equal_approx(chp_s, 1.0) or not is_equal_approx(catp_s, 1.0) or not is_equal_approx(cdfp_s, 1.0):
			en.max_hp = maxi(40, int(round(float(en.max_hp) * chp_s)))
			en.hp = en.max_hp
			en.atp = maxi(10, int(round(float(en.atp) * catp_s)))
			en.atp_min = maxi(8, int(round(float(en.atp_min) * catp_s)))
			en.dfp = maxi(1, int(round(float(en.dfp) * cdfp_s)))
			en._refresh_label()
		en.defeated.connect(_on_enemy_defeated)
		_active_enemies.append(en)
		total_hp += en.max_hp
	_active_boss = null
	_boss_bar_panel.visible = true
	var pack_title := "RIOH CLIMAX PACK" if area_code == "03" else "MAKARA CLIMAX PACK"
	_boss_bar_lbl.text = "%s — WAVE %d/%d" % [pack_title, widx + 1, _boss_climax_total_waves]
	_boss_bar.max_value = maxi(1, total_hp)
	_boss_bar.value = total_hp
	hud.show_message("AMBUSH: %s (Wave %d/%d)!" % [pack_title, widx + 1, _boss_climax_total_waves], 2.8)


func _spawn_current_wave(center: Vector3, room_id: String) -> void:
	var diff_m := GameState.get_difficulty_multiplier()
	var total_w := int(_cur_cell.get("wave_count", 1))
	var rem_w := int(_cur_cell.get("waves_remaining", 1))
	var wave_idx := maxi(0, total_w - rem_w)
	var role := str(_cur_cell.get("role", "combat"))
	var rseed := int(_cur_cell.get("room_seed", randi()))
	var retail_waves: Array = _cur_cell.get("retail_waves", [])

	var dmode := str(_cur_cell.get("deploy_mode", "s"))
	var deploy := GameState.db.get_deploy_data(room_id, dmode)
	var raw_pts: Array = deploy.get("spawn_points", []).duplicate()

	if wave_idx < retail_waves.size() and retail_waves[wave_idx] is Dictionary:
		# Exact 1:1 Retail FUN_0206d60c wave species, deploy slots (0..7), and global enemy_keys!
		var rw: Dictionary = retail_waves[wave_idx]
		var slugs: Array = rw.get("species_slugs", [])
		var slots: Array = rw.get("slots", [])
		var ekeys: Array = rw.get("enemy_keys", [])
		var eflags: Array = rw.get("flags", [])
		for i in range(slugs.size()):
			var ekey := int(ekeys[i]) if i < ekeys.size() else -1
			if ekey >= 0 and _remote_killed_keys.has(ekey):
				continue
			var einfo := GameState.db.get_enemy(str(slugs[i]))
			if einfo.is_empty():
				continue
			var mflags := int(eflags[i]) if i < eflags.size() else 0
			var slot_idx := int(slots[i]) if i < slots.size() else i
			var target_2d: Vector2
			if slot_idx >= 0 and slot_idx < raw_pts.size() and raw_pts[slot_idx] is Array and raw_pts[slot_idx].size() >= 2:
				target_2d = PSZCollision.rotate_xz(Vector2(float(raw_pts[slot_idx][0]), float(raw_pts[slot_idx][1])), _cur_rot_steps)
			else:
				var angle := float(i) * TAU / float(maxi(1, slugs.size()))
				target_2d = Vector2(center.x + cos(angle) * 4.5, center.z + sin(angle) * 4.5)
			var sp := collision.find_nearest_walkable(target_2d) if collision.valid else target_2d
			var en := PSZEnemy.new()
			en.enemy_key = ekey
			en.retail_slot = slot_idx
			en.position = Vector3(sp.x, 0.0, sp.y)
			_entities_root.add_child(en)
			en.setup(einfo, collision, player, diff_m, (mflags & 2) != 0)
			en.damaged.connect(_on_enemy_damaged)
			en.defeated.connect(_on_enemy_defeated)
			_active_enemies.append(en)
	else:
		var wave_ids := PSZFieldGenerator.roll_wave_enemies(area_info, wave_idx, role, rseed)
		var rng := RandomNumberGenerator.new()
		rng.seed = rseed + wave_idx * 1013
		PSZFieldGenerator._shuffle_array(raw_pts, rng)
		for i in range(wave_ids.size()):
			var einfo := GameState.db.get_enemy(wave_ids[i])
			if einfo.is_empty():
				continue
			var target_2d: Vector2
			if i < raw_pts.size() and raw_pts[i] is Array and raw_pts[i].size() >= 2:
				target_2d = PSZCollision.rotate_xz(Vector2(float(raw_pts[i][0]), float(raw_pts[i][1])), _cur_rot_steps)
			else:
				var angle := float(i) * TAU / float(maxi(1, wave_ids.size())) + rng.randf_range(-0.35, 0.35)
				var rad := rng.randf_range(3.5, 6.2)
				target_2d = Vector2(center.x + cos(angle) * rad, center.z + sin(angle) * rad)
			var sp := collision.find_nearest_walkable(target_2d) if collision.valid else target_2d
			var en := PSZEnemy.new()
			en.position = Vector3(sp.x, 0.0, sp.y)
			_entities_root.add_child(en)
			en.setup(einfo, collision, player, diff_m)
			en.damaged.connect(_on_enemy_damaged)
			en.defeated.connect(_on_enemy_defeated)
			_active_enemies.append(en)

	if wave_idx > 0 and not _active_enemies.is_empty():
		hud.show_message("Wave %d/%d — Hostiles ambushing!" % [wave_idx + 1, total_w], 2.2)
	elif _active_enemies.is_empty() and rem_w > 0:
		# Entire wave was already cleared remotely by co-op teammate! Advance cleanly!
		_cur_cell["waves_remaining"] = maxi(0, rem_w - 1)
		if int(_cur_cell["waves_remaining"]) > 0:
			_spawn_current_wave(center, room_id)
		else:
			_unlock_portal(true)


func _spawn_grid_portals(center: Vector3) -> void:
	if _stage_phase == "half_a" or _stage_phase == "half_b":
		var neighbors: Dictionary = _cur_cell.get("neighbors", {})
		var cell_gates: Dictionary = _cur_cell.get("gates", {})
		var cell_unlocked: Dictionary = _cur_cell.get("gates_unlocked", {})
		if not _cur_cell.has("gates_keys_inserted"):
			_cur_cell["gates_keys_inserted"] = {}
		var cell_inserted: Dictionary = _cur_cell["gates_keys_inserted"]
		var half_cells: Dictionary = _run_plan.get(_stage_phase, {}).get("cells", {})
		for dir_key in neighbors.keys():
			var dname := str(dir_key)
			var target_pos: Vector2i = neighbors[dir_key]
			var dp := collision.get_door_waypoint(dname)
			var sp := collision.get_door_spawn(dname)
			var gate_2d := sp.lerp(dp, 0.35)
			var tgt_cell: Dictionary = half_cells.get(target_pos, {})
			var t_role := str(tgt_cell.get("role", "combat"))
			var t_visited := bool(tgt_cell.get("visited", false))
			var gtype := str(cell_gates.get(dname, "gate"))
			var gunlocked := bool(cell_unlocked.get(dname, gtype == "none"))
			var kinserted := int(cell_inserted.get(dname, 0))
			# Authentic 4-State Retail Waypoint Classification (FUN_0209f498 + FUN_0209f5a0 + FUN_020a03ac):
			#   1. "return_home" -> Doorway leading back to Start/Return room (o0c_return.glb, Cyan)
			#   2. "coming_from" -> Doorway player just entered through (_came_from_dir, o0c_point_0)
			#   3. "visited"     -> Previously visited neighbor room (FUN_02032ee4, o0c_point_0 Green)
			#   4. "unvisited"   -> Unexplored room ahead (FUN_0209f5a0 mode 2, o0c_point_1 White)
			var wp_state := "unvisited"
			if t_role == "start":
				wp_state = "return_home"
			elif dname == _came_from_dir:
				wp_state = "coming_from"
			elif t_visited:
				wp_state = "visited"
			var tag := "GATE ROOM" if t_role == "gate" else ("TREASURE ROOM" if t_role == "treasure" else ("START / HOME" if t_role == "start" else "NEXT ROOM"))
			_add_portal_node(
				Vector3(dp.x, 0.0, dp.y),
				"door",
				dname,
				target_pos,
				"%s (%s)" % [dname, tag],
				gtype,
				gunlocked,
				t_visited,
				Vector3(gate_2d.x, 0.0, gate_2d.y),
				wp_state,
				kinserted,
			)

		# Start Room (sa1) mounts the interactive Return marker at exact ROM 0x07 (Area A STARTWARP) or 0x1a (Area B RETURN)!
		if str(_cur_cell.get("role", "")) == "start":
			var fallback_off := PSZCollision.rotate_xz(Vector2(0.0, -3.2), _cur_rot_steps)
			var ret_pos := center + Vector3(fallback_off.x, 0.0, fallback_off.y)
			if stage_objects != null:
				for dw in stage_objects.decorative_warps:
					if is_instance_valid(dw):
						var wkind := str(dw.get_meta("warp_kind", dw.name))
						if wkind == "STARTWARP" or wkind == "RETURN":
							ret_pos = Vector3(dw.position.x, 0.0, dw.position.z)
							if wkind == "RETURN":
								dw.visible = false  # Avoid double-rendering decorative o0c_return under interactive portal marker
							break
			_add_portal_node(
				ret_pos,
				"return",
				"N",
				Vector2i(-1, -1),
				"RETURN TO DAIRON CITY",
				"none",
				true,
				true,
				ret_pos,
				"return_home",
				0,
			)

		# End room ("gate") ALSO gets the Area Warp Gate (Half A -> Mid Intermission, Half B -> Boss Arena)!
		if str(_cur_cell.get("role", "")) == "gate":
			var warp_dir := "N"
			for cand in ["N", "E", "W", "S"]:
				if not neighbors.has(cand):
					warp_dir = cand
					break
			var wp_pos := Vector3.ZERO
			var aw_node: Node3D = null
			if stage_objects != null:
				for dw in stage_objects.decorative_warps:
					if is_instance_valid(dw) and str(dw.get_meta("warp_kind", dw.name)) == "AREAWARP":
						aw_node = dw
						wp_pos = dw.position
						break
			if aw_node == null:
				var wp := collision.get_door_point(warp_dir, 2.6)
				wp_pos = Vector3(wp.x, 0.0, wp.y)
			var wlabel := "WARP -> AREA B (INTERMISSION)" if _stage_phase == "half_a" else "WARP -> BOSS ARENA"
			var wnode := _add_portal_node(wp_pos, "warp", warp_dir, Vector2i(-1, -1), wlabel, "gate", false, false, wp_pos, "unvisited", 0)
			if not _room_portals.is_empty():
				var w_pinfo: Dictionary = _room_portals[_room_portals.size() - 1]
				if aw_node != null:
					wnode.rotation.y = aw_node.rotation.y
					w_pinfo["warp_node"] = aw_node
					w_pinfo["warp_sub_id"] = int(aw_node.get_meta("sub_id", 0))
				else:
					w_pinfo["warp_node"] = wnode
					w_pinfo["warp_sub_id"] = 1 if _stage_phase == "half_b" else 0
				w_pinfo["is_victory_warp"] = false
				_update_portal_visual(w_pinfo)
			_exit_portal = wnode
	elif _stage_phase == "mid":
		var wp_pos := Vector3.ZERO
		var aw_node: Node3D = null
		if stage_objects != null:
			for dw in stage_objects.decorative_warps:
				if is_instance_valid(dw) and str(dw.get_meta("warp_kind", dw.name)) == "AREAWARP":
					aw_node = dw
					wp_pos = dw.position
					break
		if aw_node == null:
			var wp := collision.get_door_point("N", 2.4)
			wp_pos = Vector3(wp.x, 0.0, wp.y)
		var mid_cleared := bool(_cur_cell.get("cleared", false))
		_exit_portal = _add_portal_node(wp_pos, "warp", "N", Vector2i(-1, -1), "WARP -> AREA B", "gate", mid_cleared, false, wp_pos, "unvisited", 0)
		if _exit_portal != null and not _room_portals.is_empty():
			var m_pinfo: Dictionary = _room_portals[_room_portals.size() - 1]
			if aw_node != null:
				_exit_portal.rotation.y = aw_node.rotation.y
				m_pinfo["warp_node"] = aw_node
				m_pinfo["warp_sub_id"] = int(aw_node.get_meta("sub_id", 0))
			else:
				m_pinfo["warp_node"] = _exit_portal
				m_pinfo["warp_sub_id"] = 0
			m_pinfo["is_victory_warp"] = false
			_update_portal_visual(m_pinfo)
	else:
		# Boss Arena: no warp pad during fight — Telepipe spawns only after boss defeat!
		_exit_portal = null

	if _active_enemies.is_empty():
		_unlock_portal(false)
	else:
		_refresh_all_portal_visuals()


func _spawn_boss_telepipe(center: Vector3) -> void:
	if _exit_portal != null and is_instance_valid(_exit_portal):
		return
	var p2 := Vector2(player.position.x, player.position.z) if (player != null and is_instance_valid(player)) else Vector2(0.0, 12.0)
	var tp_2d := Vector2(center.x, center.z - 4.8)
	var picked := false
	if stage_objects != null and stage_objects.has_boss_telepipe:
		var raw_tp := Vector2(stage_objects.boss_telepipe_point.x, stage_objects.boss_telepipe_point.z)
		tp_2d = collision.find_nearest_walkable(raw_tp) if (collision != null and collision.valid) else raw_tp
		if tp_2d.distance_to(p2) >= 3.2:
			picked = true
		else:
			var push_dir := (tp_2d - p2).normalized() if tp_2d.distance_to(p2) > 0.05 else Vector2(0.0, -1.0)
			var shifted := raw_tp + push_dir * 4.2
			tp_2d = collision.find_nearest_walkable(shifted) if (collision != null and collision.valid) else shifted
			if tp_2d.distance_to(p2) >= 3.1:
				picked = true
	if not picked:
		var candidates: Array[Vector2] = [
			Vector2(0.0, -4.8), Vector2(0.0, 5.2), Vector2(5.2, 0.0), Vector2(-5.2, 0.0),
			Vector2(4.5, -4.5), Vector2(-4.5, 4.5), Vector2(-4.5, -4.5), Vector2(4.5, 4.5),
		]
		var best_dist := -1.0
		for off in candidates:
			var raw := Vector2(center.x + off.x, center.z + off.y)
			var w := collision.find_nearest_walkable(raw) if collision != null and collision.valid else raw
			var d := w.distance_to(p2)
			if d >= 3.2:
				tp_2d = w
				picked = true
				break
			if d > best_dist:
				best_dist = d
				tp_2d = w
		if not picked and best_dist < 0.0:
			tp_2d = collision.find_nearest_walkable(tp_2d) if collision != null and collision.valid else tp_2d
	var tpos := Vector3(tp_2d.x, 0.0, tp_2d.y)
	var cspec := _get_chained_story_exit_spec()
	var tp_label := str(cspec.get("portal_label", "TELEPIPE -> DAIRON CITY"))
	_exit_portal = _add_portal_node(tpos, "warp", "N", Vector2i(-1, -1), tp_label, "gate", true, false, tpos, "return_home", 0)
	if _exit_portal == null:
		return
	_exit_portal.set_meta("sub_id", 2)
	_exit_portal.set_meta("is_telepipe", true)
	var tp_beam := PSZAssetLoader.instantiate_model(PSZVFX.FX_GLOBAL_TLP)
	if tp_beam != null:
		tp_beam.name = "TelepipeBeam"
		tp_beam.scale = Vector3(1.15, 1.85, 1.15)
		var q_tp: Array[Node] = [tp_beam]
				while not q_tp.is_empty():
					var cur_tp: Node = q_tp.pop_front()
					if cur_tp is MeshInstance3D:
						var mi_tp := cur_tp as MeshInstance3D
						mi_tp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						if mi_tp.mesh != null:
							for s_tp in range(mi_tp.mesh.get_surface_count()):
								var bmat := mi_tp.get_active_material(s_tp)
								if bmat is BaseMaterial3D:
									var tmat := (bmat as BaseMaterial3D).duplicate() as BaseMaterial3D
									tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
									tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
									tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
									tmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
									tmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
									tmat.albedo_color = Color(0.55, 0.95, 1.0, 0.92)
									mi_tp.set_surface_override_material(s_tp, tmat)
					for ch_tp in cur_tp.get_children():
						q_tp.append(ch_tp)
				_exit_portal.add_child(tp_beam)
				var tp_uv := PSZStageUVAnimator.attach_effect(tp_beam, "ef_com_tlp")
				if tp_uv != null:
					tp_uv.configure_beam_material("0001", true)
	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "TelepipeFloorRing"
	ring_mi.position = Vector3(0.0, 0.04, 0.0)
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.15
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	rmat.albedo_color = Color(0.35, 0.92, 1.0, 0.85)
	torus.material = rmat
	ring_mi.mesh = torus
	_exit_portal.add_child(ring_mi)
	if not _room_portals.is_empty():
		var b_pinfo: Dictionary = _room_portals[_room_portals.size() - 1]
		b_pinfo["warp_node"] = _exit_portal
		b_pinfo["warp_sub_id"] = 2
		b_pinfo["is_telepipe"] = true
		b_pinfo["is_victory_warp"] = true
		b_pinfo["unlocked"] = true
		_update_portal_visual(b_pinfo)
	if _entities_root != null:
		PSZVFX.spawn_telepipe_fx(_entities_root, tpos)


func _add_portal_node(
	pos: Vector3,
	kind: String,
	dir_name: String,
	target_pos: Vector2i,
	unlocked_text: String,
	gate_type: String = "gate",
	gate_unlocked: bool = false,
	target_visited: bool = false,
	gate_world_pos: Vector3 = Vector3.ZERO,
	waypoint_state: String = "unvisited",
	keys_inserted: int = 0,
) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	# Orient every stage waypoint/gate to face its exact cardinal exit direction (N/S/E/W)!
	var dir_yaw := 0.0
	match dir_name:
		"N": dir_yaw = 0.0
		"S": dir_yaw = PI
		"E": dir_yaw = -PI * 0.5
		"W": dir_yaw = PI * 0.5
	n.rotation.y = dir_yaw

	# Authentic Retail PSZ Floating Waypoint Marker (FUN_0209f498 + FUN_020a03ac):
	# Only for doorway & return portals — 3D Warp Pads (o0s_warpm / o0s_warpb) do NOT show a floating warp point on top!
	var marker: Node3D = null
	var use_return_glb := (kind != "warp") and (waypoint_state == "return_home") and PSZAssetLoader.exists(RETURN_PORTAL_GLB)
	if kind != "warp":
		marker = Node3D.new()
		marker.name = "WaypointMarker"
		marker.position = Vector3(0.0, 1.75, 0.0)
		var mk_glb := RETURN_PORTAL_GLB if use_return_glb else PORTAL_GLB
		var mk_inst := PSZAssetLoader.instantiate_model(mk_glb)
		if mk_inst != null:
			marker.add_child(mk_inst)
			PSZModManager.apply_3d_overrides(mk_inst, mk_glb)
		n.add_child(marker)

	# Authentic PSZ 4-Type Doorway Gate Mesh & Solid Barrier (KIND 0 @ 0x020ec8b0 + FUN_0208e79c/e8f4):
	#   "none"            -> No gate mesh, open doorway!
	#   "gate"            -> o0c_gate.glb (combat red laser fence via o0c_gate_0.ita.nsbta uv1_offset.y = -0.40)
	#   "key_gate"        -> 1x o0c_gatet.glb (tall 1-key red laser gate via o0c_gatet_0.ita.nsbta)
	#   "double_key_gate" -> 2x o0c_gatet.glb placed one behind the other along the doorway axis (unlock sequentially)
	var gate_nodes: Array[Node3D] = []
	var keys_req := 2 if gate_type == "double_key_gate" else (1 if gate_type == "key_gate" else 0)
	var keys_ins := mini(keys_req, keys_inserted)
	if kind == "door" and gate_type != "none":
		var g_glb := DOOR_KEY_GATE_GLB if keys_req > 0 else DOOR_GATE_GLB
		var gpack := PSZAssetLoader.load_model_packed(g_glb)
		if gpack != null:
				var base_gate_pos := gate_world_pos if gate_world_pos != Vector3.ZERO else pos
				var out_2d := Vector2(pos.x - base_gate_pos.x, pos.z - base_gate_pos.z)
				var out_dir := out_2d.normalized() if out_2d.length() > 0.05 else Vector2(-sin(dir_yaw), -cos(dir_yaw))
				var gate_count := 2 if gate_type == "double_key_gate" else 1
				for gi in range(gate_count):
					var gnode := Node3D.new()
					gnode.name = "DoorGate_%s_%s%s" % [dir_name, gate_type, "" if gi == 0 else ("_%d" % gi)]
					gnode.position = base_gate_pos + Vector3(out_dir.x, 0.0, out_dir.y) * (float(gi) * 1.15)
					gnode.rotation.y = dir_yaw
					var ginst := gpack.instantiate() as Node3D
					gnode.add_child(ginst)
					PSZModManager.apply_3d_overrides(ginst, g_glb)
					_entities_root.add_child(gnode)
					if stage_objects != null:
						stage_objects.register_doorway_gate(gnode, 3.2, 0.65)
						var layer_unlocked := gate_unlocked or (keys_req > 0 and keys_ins > gi)
						if layer_unlocked:
							stage_objects.set_doorway_gate_active(gnode, false)
					gate_nodes.append(gnode)

	var lbl := Label3D.new()
	lbl.name = "PortalLabel"
	lbl.position = Vector3(0.0, 2.85, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 20
	n.add_child(lbl)
	_entities_root.add_child(n)

	var pinfo := {
		"node": n,
		"marker": marker,
		"gate": (gate_nodes[0] if not gate_nodes.is_empty() else null),
		"gates": gate_nodes,
		"lock_icons": [],
		"kind": kind,
		"dir": dir_name,
		"target": target_pos,
		"label": lbl,
		"unlocked_text": unlocked_text,
		"gate_type": gate_type,
		"keys_required": keys_req,
		"keys_inserted": keys_ins,
		"unlocked": (gate_type == "none") or gate_unlocked,
		"target_visited": target_visited,
		"waypoint_state": waypoint_state,
		"uses_return_model": use_return_glb,
	}
	_room_portals.append(pinfo)
	_update_portal_visual(pinfo)
	return n


func _apply_waypoint_uv_state(marker: Node3D, u_offset: float, tint: Color = Color.WHITE) -> void:
	## 1:1 Retail o0c_point.imd.nsbmd + o0c_point_{0,1}.ita.nsbta UV selector:
	##   u_offset = +0.5 (o0c_point_0.ita.nsbta) -> Left texture half: BRIGHT GREEN (#52FF8B)
	##   u_offset =  0.0 (o0c_point_1.ita.nsbta) -> Right texture half: CRISP WHITE/SILVER (#FFFFFF)
	##   For o0c_return.glb (Return Home): u_offset = 0.0 -> Authentic Cyan/Teal-Blue (#4AC5EE)
	if marker == null or not is_instance_valid(marker):
		return
	var queue: Array[Node] = [marker]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var base_mat := mi.mesh.surface_get_material(s)
					var smat := StandardMaterial3D.new()
					if base_mat is BaseMaterial3D:
						smat.albedo_texture = (base_mat as BaseMaterial3D).albedo_texture
					smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					smat.albedo_color = tint
					smat.cull_mode = BaseMaterial3D.CULL_DISABLED
					smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					smat.uv1_offset = Vector3(u_offset, 0.0, 0.0)
					mi.set_surface_override_material(s, smat)
		for ch in cur.get_children():
			queue.append(ch)


func _get_front_active_gate(pinfo: Dictionary) -> Node3D:
	var g_list: Array = pinfo.get("gates", [])
	if not g_list.is_empty():
		var idx := clampi(int(pinfo.get("keys_inserted", 0)), 0, g_list.size() - 1)
		var candidate := g_list[idx] as Node3D
		if candidate != null and is_instance_valid(candidate):
			return candidate
	return pinfo.get("gate", null) as Node3D


func _update_portal_visual(pinfo: Dictionary) -> void:
	var kind := str(pinfo.get("kind", "door"))
	var gtype := str(pinfo.get("gate_type", "gate"))
	var keys_req := int(pinfo.get("keys_required", 0))
	var keys_ins := int(pinfo.get("keys_inserted", 0))
	var keys_rem := maxi(0, keys_req - keys_ins)
	var unlocked := bool(pinfo.get("unlocked", false))
	var wp_state := str(pinfo.get("waypoint_state", "unvisited"))
	var mk := pinfo.get("marker", null) as Node3D
	var gnd := pinfo.get("gate", null) as Node3D
	var lbl := pinfo.get("label", null) as Label3D

	var g_list: Array = pinfo.get("gates", [])
	if g_list.is_empty() and gnd != null:
		g_list = [gnd]
	if stage_objects != null:
		for gi in range(g_list.size()):
			var gn := g_list[gi] as Node3D
			if gn != null and is_instance_valid(gn):
				var layer_active := (not unlocked) and (keys_req <= 0 or gi >= keys_ins)
				stage_objects.set_doorway_gate_active(gn, layer_active)
	if kind == "warp" and stage_objects != null:
		var wnd := pinfo.get("warp_node", null) as Node3D
		if wnd != null and is_instance_valid(wnd):
			stage_objects.set_area_warp_state(wnd, unlocked, bool(pinfo.get("is_victory_warp", false)))

	if not unlocked:
		# Exact Retail KIND 25 @ 0x020ec9b8 (FUN_0209f5a0 mode 0):
		# While a doorway's gate is LOCKED, the floating waypoint stays HIDDEN behind the red laser fence!
		if mk != null and is_instance_valid(mk):
			mk.visible = (kind == "warp")
			if kind == "warp":
				_apply_waypoint_uv_state(mk, 0.0, Color(1.0, 0.35, 0.30))
		if lbl != null and is_instance_valid(lbl):
			if gtype == "double_key_gate":
				lbl.text = "DOUBLE KEY GATE (%d/%d KEYS | HELD: %d)" % [keys_ins, keys_req, _get_keys_held()]
				lbl.modulate = Color(1.0, 0.78, 0.24)
			elif gtype == "key_gate":
				lbl.text = "KEY GATE (NEEDS %d KEY | HELD: %d)" % [keys_rem, _get_keys_held()]
				lbl.modulate = Color(1.0, 0.82, 0.30)
			else:
				lbl.text = "GATE LOCKED (DEFEAT HOSTILES)"
				lbl.modulate = Color(1.0, 0.38, 0.38)
		return

	# Unlocked waypoint visual states — 1:1 Retail PSZ ROM UV & Model States:
	#   1. "return_home" -> o0c_return.glb (Cyan/Teal-Blue #4AC5EE, kind=26 FUN_020a03ac)
	#   2. "coming_from" -> o0c_point.glb + o0c_point_0.ita.nsbta (u=+0.5 Green, subtle lime tint, FUN_0209f498 s+68)
	#   3. "visited"     -> o0c_point.glb + o0c_point_0.ita.nsbta (u=+0.5 Pure ROM Bright Green, FUN_02032ee4)
	#   4. "unvisited"   -> o0c_point.glb + o0c_point_1.ita.nsbta (u= 0.0 Pure ROM White/Silver, FUN_0209f5a0 mode 2)
	if mk != null and is_instance_valid(mk):
		mk.visible = true
	if kind == "warp":
		_apply_waypoint_uv_state(mk, 0.0, Color(0.45, 0.96, 1.0) if bool(pinfo.get("is_telepipe", false)) else Color(1.0, 0.90, 0.35))
		if lbl != null and is_instance_valid(lbl):
			lbl.text = str(pinfo["unlocked_text"])
			lbl.modulate = Color(0.45, 0.96, 1.0) if bool(pinfo.get("is_telepipe", false)) else Color(1.0, 0.90, 0.35)
		return

	match wp_state:
		"return_home":
			_apply_waypoint_uv_state(mk, 0.0, Color.WHITE)
			if lbl != null and is_instance_valid(lbl):
				lbl.text = "%s [RETURN HOME]" % str(pinfo["unlocked_text"])
				lbl.modulate = Color(0.32, 0.84, 1.0)
		"coming_from":
			_apply_waypoint_uv_state(mk, 0.5, Color(0.86, 1.0, 0.58))
			if lbl != null and is_instance_valid(lbl):
				lbl.text = "%s [CAME FROM]" % str(pinfo["unlocked_text"])
				lbl.modulate = Color(0.75, 1.0, 0.52)
		"visited":
			_apply_waypoint_uv_state(mk, 0.5, Color.WHITE)
			if lbl != null and is_instance_valid(lbl):
				lbl.text = "%s [VISITED]" % str(pinfo["unlocked_text"])
				lbl.modulate = Color(0.38, 1.0, 0.62)
		_:  # "unvisited"
			_apply_waypoint_uv_state(mk, 0.0, Color.WHITE)
			if lbl != null and is_instance_valid(lbl):
				lbl.text = "%s [UNVISITED]" % str(pinfo["unlocked_text"])
				lbl.modulate = Color(0.96, 0.98, 1.0)


func _refresh_all_portal_visuals() -> void:
	for pinfo in _room_portals:
		_update_portal_visual(pinfo)


func _try_unlock_key_gate(pinfo: Dictionary) -> bool:
	if bool(pinfo.get("unlocked", false)):
		return true
	var keys_req := int(pinfo.get("keys_required", 0))
	var keys_ins := int(pinfo.get("keys_inserted", 0))
	var keys_rem := maxi(0, keys_req - keys_ins)
	if keys_req <= 0 or keys_rem <= 0:
		return false
	if not _active_enemies.is_empty():
		return false
	var held := _get_keys_held()
	if held <= 0:
		return false
	# Authentic Retail Double-Key Gate (FUN_0208e8f4 / FUN_0208ebb4 / FUN_0208ec18):
	# Consume up to `keys_rem` keys (supports inserting 1 key now and the 2nd key later, or both at once!).
	var spend := mini(held, keys_rem)
	_set_keys_held(held - spend)
	keys_ins += spend
	pinfo["keys_inserted"] = keys_ins
	var dname := str(pinfo.get("dir", ""))
	if not _cur_cell.is_empty():
		if not _cur_cell.has("gates_keys_inserted"):
			_cur_cell["gates_keys_inserted"] = {}
		(_cur_cell["gates_keys_inserted"] as Dictionary)[dname] = keys_ins
	var g_list: Array = pinfo.get("gates", [])
	var gnd := pinfo.get("gate", null) as Node3D
	if not g_list.is_empty():
		var unlocked_idx := clampi(keys_ins - 1, 0, g_list.size() - 1)
		if g_list[unlocked_idx] is Node3D:
			gnd = g_list[unlocked_idx] as Node3D
	var fx_pos := gnd.position if (gnd != null and is_instance_valid(gnd)) else (pinfo["node"] as Node3D).position
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_PICKUP, -4.0, 1.25)
	PSZVFX.spawn_glb_burst(_entities_root, fx_pos + Vector3(0.0, 0.8, 0.0), PSZVFX.FX_LVUP, 0.8, 1.1)
	if keys_ins >= keys_req:
		pinfo["unlocked"] = true
		if not _cur_cell.is_empty() and _cur_cell.has("gates_unlocked"):
			(_cur_cell["gates_unlocked"] as Dictionary)[dname] = true
		_update_portal_visual(pinfo)
		if net_client != null and net_client.is_connected_bridge:
			net_client.send_gate_unlock(int(_cur_cell.get("room_index", 0)), dname)
		hud.show_message("%s Unlocked! (-%d Key%s)" % [
			"Double Key Gate" if keys_req >= 2 else "Key Gate",
			spend,
			"s" if spend >= 2 else "",
		], 2.8)
	else:
		_update_portal_visual(pinfo)
		hud.show_message("Inserted Key 1/%d into Double Key Gate! Find 1 more Key!" % keys_req, 3.0)
	return true


func _unlock_portal(from_combat_clear: bool = true) -> void:
	_portal_unlocked = true
	if stage_objects != null:
		stage_objects.unlock_room_clear_barriers()
	for pinfo in _room_portals:
		var gtype := str(pinfo.get("gate_type", "gate"))
		# Combat clear unlocks "none" and standard "gate" doors (and Area/Boss warps),
		# while "key_gate" and "double_key_gate" REMAIN LOCKED until unlocked with 1 / 2 Room Keys!
		if gtype == "none" or gtype == "gate":
			pinfo["unlocked"] = true
			var dname := str(pinfo.get("dir", ""))
			if str(pinfo.get("kind", "")) == "door" and not _cur_cell.is_empty() and _cur_cell.has("gates_unlocked"):
				(_cur_cell["gates_unlocked"] as Dictionary)[dname] = true
		_update_portal_visual(pinfo)

	if not from_combat_clear:
		if _stage_phase == "boss" and _exit_portal == null:
			var b_ctr := collision.get_spawn_center() if collision.valid else Vector3.ZERO
			_spawn_boss_telepipe(b_ctr)
		return

	_rooms_cleared_in_run += 1
	QuestManager.notify_room_cleared()
	var center := collision.get_spawn_center() if collision.valid else Vector3.ZERO

	if in_boss_room:
		_boss_bar_panel.visible = false
		_portal_grace_timer = maxf(_portal_grace_timer, 1.2)
		if player != null and is_instance_valid(player):
			if player.is_restrained:
				player.set_restrained(false)
			if not player.status_effect.is_empty():
				player.status_effect = ""
				player._status_timer = 0.0
		if area_code == "02":
			_clear_ozette_boss_storm()
		var boss_chest_anchor := stage_objects.get_chest_spawn_pos(center, 0) if stage_objects != null else center
		if area_code == "07" and _shrine_boss_stage == 1:
			# Mother Trinity fell in s07z_na1 -> spawn Boss Chests + transition warp to Dark Falz Sanctum (s07z_na2)!
			for bi in range(-1, 2):
				var raw_cp := Vector2(boss_chest_anchor.x + float(bi) * 2.1, boss_chest_anchor.z)
				var cpos := collision.find_nearest_walkable(raw_cp) if collision.valid else raw_cp
				stage_objects.spawn_treasure_chest(Vector3(cpos.x, 0.0, cpos.y), true, false)
			var wpos := Vector3(center.x, 0.0, center.z - 5.0)
			if collision.valid:
				var wp2 := collision.find_nearest_walkable(Vector2(wpos.x, wpos.z))
				wpos = Vector3(wp2.x, 0.0, wp2.y)
			_exit_portal = _add_portal_node(wpos, "warp", "N", Vector2i(-1, -1), "WARP -> DARK FALZ SANCTUM (s07z_na2)", "gate", true, false, wpos, "unvisited", 0)
			if not _room_portals.is_empty():
				var pinfo: Dictionary = _room_portals[_room_portals.size() - 1]
				pinfo["shrine_next_boss"] = true
				_update_portal_visual(pinfo)
			_field_bgm_mode = "normal"
			PSZAudioFX.switch_bgm(bgm_player, PSZAudioFX.get_stage_bgm(area_code, "normal"), GameState.bgm_volume, 0.85, false)
			PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_PICKUP, -5.0, 1.15)
			hud.show_message("MOTHER TRINITY DEFEATED! Enter the Warp to confront DARK FALZ!", 5.0)
			return
		_set_field_bgm_mode("clear", 0.45, false)
		# Authentic PSZ Boss Room Clear: spawn 3 glowing Boss Treasure Chests (o0c_trebox.glb) + Telepipe!
		# Spread horizontally if anchor is N/S-centered, or vertically if East-rim anchored (e.g. s02z_na1 at X=16.38)!
		var spread_tangent := absf(boss_chest_anchor.x) > 10.0 and absf(boss_chest_anchor.z) < 6.0
		for bi in range(-1, 2):
			var raw_cp := Vector2(boss_chest_anchor.x, boss_chest_anchor.z + float(bi) * 2.1) if spread_tangent else Vector2(boss_chest_anchor.x + float(bi) * 2.1, boss_chest_anchor.z)
			var cpos := collision.find_nearest_walkable(raw_cp) if collision.valid else raw_cp
			stage_objects.spawn_treasure_chest(Vector3(cpos.x, 0.0, cpos.y), true, false)
			PSZVFX.spawn_glb_burst(_entities_root, Vector3(cpos.x, 0.5, cpos.y), PSZVFX.FX_LVUP, 0.75, 0.9)
		_spawn_boss_telepipe(center)
		PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_PICKUP, -5.0, 1.15)
		var cspec := _get_chained_story_exit_spec()
		var clear_msg := str(cspec.get("clear_hint", "BOSS DEFEATED! Open the Boss Treasure Chests & enter the Telepipe to return!"))
		hud.show_message(clear_msg, 4.8)
		_try_trigger_story_event("boss_clear")
	else:
		if not _cur_cell.is_empty():
			_cur_cell["cleared"] = true
			var had_enemies := int(_cur_cell.get("wave_count", 0)) > 0 or _stage_phase == "mid"
			if had_enemies and not bool(_cur_cell.get("chest_spawned", false)):
				_cur_cell["chest_spawned"] = true
				var is_rare := (str(_cur_cell.get("role", "")) == "treasure")
				var chest_pos := stage_objects.get_chest_spawn_pos(center, int(_cur_cell.get("room_seed", 0)))
				_cur_cell["chest_pos"] = chest_pos
				stage_objects.spawn_treasure_chest(chest_pos, false, is_rare)
				PSZVFX.spawn_glb_burst(_entities_root, chest_pos + Vector3(0.0, 0.45, 0.0), PSZVFX.FX_LVUP, 0.65, 0.85)
				PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_PICKUP, -6.0, 1.1)
				hud.show_message("Room Cleared! A Treasure Chest appeared!", 3.2)
		else:
			# Subclasses like EternalTowerStage: always spawn a Room-Clear Treasure Chest!
			var chest_pos := stage_objects.get_chest_spawn_pos(center, 0)
			stage_objects.spawn_treasure_chest(chest_pos, false, false)
			PSZVFX.spawn_glb_burst(_entities_root, chest_pos + Vector3(0.0, 0.45, 0.0), PSZVFX.FX_LVUP, 0.65, 0.85)
			hud.show_message("Room Cleared! Open the Treasure Chest & proceed to Warp Gate!", 3.2)
		if _stage_phase == "half_a" and _rooms_cleared_in_run == 1:
			_try_trigger_story_event("half_a_room1_clear")


func _on_container_broken(pos: Vector3) -> void:
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CRATE, -7.0)
	var drop := PSZDropEngine.roll_box_drop(area_code, GameState.db)
	# Items from broken boxes pop onto the ground first, then show pickup prompt!
	var ang := randf() * TAU
	var land_2d := Vector2(pos.x + cos(ang) * 0.72, pos.z + sin(ang) * 0.72)
	if collision != null and collision.valid:
		land_2d = collision.find_nearest_walkable(land_2d)
	var dnode := PSZDropEngine.spawn_drop_node(_entities_root, Vector3(land_2d.x, 0.0, land_2d.y), drop, pos, 1.15, 0.36, 0.0)
	_drops.append(dnode)
	hud.show_message("Box smashed!", 1.2)


func _on_treasure_chest_opened(pos: Vector3, is_boss_chest: bool, is_rare_room: bool) -> void:
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CRATE, -5.0, 1.18)
	PSZVFX.spawn_glb_burst(_entities_root, pos + Vector3(0.0, 0.45, 0.0), PSZVFX.FX_ITEM, 0.7, 1.0)
	if not _cur_cell.is_empty() and not is_boss_chest:
		_cur_cell["chest_opened"] = true
	var items := PSZDropEngine.roll_chest_drops(area_code, GameState.db, is_boss_chest, is_rare_room)
	var radius := 1.85 if is_boss_chest else 1.55
	for i in range(items.size()):
		var ang := float(i) * TAU / float(maxi(1, items.size())) + 0.35
		var off := Vector2(pos.x + cos(ang) * radius, pos.z + sin(ang) * radius)
		if collision != null and collision.valid:
			off = collision.find_nearest_walkable(off)
		# Authentic PSZ treasure fountain: items shoot high into the air and land in a circle around the open chest!
		var dnode := PSZDropEngine.spawn_drop_node(
			_entities_root,
			Vector3(off.x, 0.0, off.y),
			items[i],
			pos + Vector3(0.0, 0.35, 0.0),
			2.35,
			0.55,
			float(i) * 0.05,
		)
		_drops.append(dnode)
	hud.show_message("Treasure Chest opened! (%d items!)" % items.size(), 2.2)


func _on_recovery_pod_used() -> void:
	if player == null:
		return
	player.hp = player.max_hp
	player.pp = player.max_pp
	if player.character != null:
		player.character.current_hp = player.hp
		player.character.current_pp = player.pp
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CURE, -6.0)
	PSZVFX.spawn_glb_burst(_entities_root, player.position + Vector3(0.0, 0.5, 0.0), PSZVFX.FX_LVUP, 0.6, 0.8)
	hud.update_player(player)
	hud.show_message("Recovery Pod: HP & PP Restored!", 2.0)


var _active_bear_trap: Node3D = null
var _trap_vision_timer: float = 0.0


func _on_trap_triggered(dmg: int, status_name: String) -> void:
	if player == null:
		return
	var elem := ""
	var eff := ""
	var disp := status_name
	match status_name:
		"Burn":
			elem = "Fire"
			eff = "Burn"
			disp = "Heat / Bomb Trap"
		"Poison":
			elem = "Dark"
			eff = "Poison"
			disp = "Poison Trap"
		"Ice", "Freeze":
			elem = "Ice"
			eff = "Freeze"
			disp = "Ice Trap"
		"Confuse", "Light":
			elem = "Light"
			eff = "Confuse"
			disp = "Light Trap"
		"Paralyze", "Shock Fence":
			elem = "Lightning"
			eff = "Paralyze"
			disp = "Shock Fence"
		"Needler":
			elem = ""
			eff = ""
			disp = "Needler Trap"
		"Stun":
			elem = ""
			eff = "Stun"
			disp = "Snare / Spike Trap"
		_:
			if disp.is_empty():
				disp = "Spike Trap"
	var actual := player.take_damage(dmg, elem, 999, "")
	if not eff.is_empty():
		player.apply_status_effect(eff, 6.0)
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CRATE, -5.0, 0.85)
	PSZVFX.spawn_glb_burst(_entities_root, player.position + Vector3(0.0, 0.45, 0.0), PSZVFX.FX_EXPLOSION if elem == "Fire" else PSZVFX.FX_TECH, 0.75, 0.95)
	var st_sfx := (" [%s!]" % eff) if not eff.is_empty() else ""
	hud.show_message("Hit %s! (-%d HP)%s" % [disp, actual if actual > 0 else dmg, st_sfx], 2.2)


func _on_heal_trap_triggered(_pos: Vector3, heal_ratio: float) -> void:
	if player == null:
		return
	var heal_amt := maxi(1, int(floor(float(player.max_hp) * heal_ratio)))
	player.hp = mini(player.max_hp, player.hp + heal_amt)
	if player.character != null:
		player.character.current_hp = player.hp
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CURE, -6.0)
	PSZVFX.spawn_glb_burst(_entities_root, player.position + Vector3(0.0, 0.5, 0.0), PSZVFX.FX_LVUP, 0.65, 0.9)
	PSZVFX.spawn_damage_number(_entities_root, player.position, "+%d" % heal_amt, Color(0.35, 1.0, 0.55))
	hud.update_player(player)
	hud.show_message("Heal Trap: +%d HP!" % heal_amt, 2.0)


func _has_innate_trap_vision() -> bool:
	var ch := GameState.get_active_character()
	return ch != null and ch.get_race_index(GameState.db) == 2


func _refresh_trap_vision() -> void:
	if stage_objects != null:
		stage_objects.set_trap_vision_active(_has_innate_trap_vision() or _trap_vision_timer > 0.0)


func activate_trap_vision(dur: float = 30.0) -> void:
	_trap_vision_timer = maxf(_trap_vision_timer, dur)
	_refresh_trap_vision()
	if hud != null:
		hud.show_message("Trap Vision active (%ds)!" % int(ceil(_trap_vision_timer)), 2.0)


func deploy_player_trap(elem_idx: int, from_player: PSZPlayer = null) -> Node3D:
	if stage_objects == null:
		return null
	var p := from_player if from_player != null else player
	if p == null:
		return null
	var fwd := -p.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var target_pos := p.position + fwd * 0.95
	if collision != null and collision.valid:
		target_pos = collision.resolve_move(p.position, target_pos)
	var lv := p.character.level if p.character != null else 1
	var dmg := maxi(25, 22 + lv * 3)
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_PICKUP, -6.0, 1.15)
	return stage_objects.spawn_player_trap(target_pos, elem_idx, dmg)


func _on_player_trap_detonated(pos: Vector3, elem_idx: int, radius: float, status_name: String, damage: int) -> void:
	if elem_idx == 0:
		PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CURE, -5.0)
		PSZVFX.spawn_glb_burst(_entities_root, pos + Vector3(0.0, 0.5, 0.0), PSZVFX.FX_LVUP, 0.85, 1.0)
		if player != null and player.position.distance_to(pos) <= radius:
			var heal_amt := maxi(1, int(round(float(player.max_hp) * 0.50)))
			player.hp = mini(player.max_hp, player.hp + heal_amt)
			if player.character != null:
				player.character.current_hp = player.hp
			PSZVFX.spawn_damage_number(_entities_root, player.position, "+%d" % heal_amt, Color(0.35, 1.0, 0.55))
			player.stats_changed.emit()
			if hud != null:
				hud.update_player(player)
				hud.show_message("Heal Trap: +%d HP!" % heal_amt, 2.0)
		for pnpc in _partners:
			if pnpc != null and is_instance_valid(pnpc) and pnpc.position.distance_to(pos) <= radius and pnpc.has_method("revive"):
				pnpc.revive(0.50)
		return
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CRATE, -5.0, 0.90)
	PSZVFX.spawn_glb_burst(_entities_root, pos + Vector3(0.0, 0.5, 0.0), PSZVFX.FX_EXPLOSION if elem_idx == 1 else PSZVFX.FX_TECH, 0.85, 1.05)
	for raw_en in _active_enemies.duplicate():
		var en := raw_en as PSZEnemy
		if en != null and is_instance_valid(en) and en.hp > 0 and en.position.distance_to(pos) <= radius:
			en.apply_damage(damage, en.position - pos, false)
			if not status_name.is_empty():
				en.apply_status(status_name, 3)


func _apply_weapon_hit_effects(en: PSZEnemy, dmg: int, hit_dir: Vector3, crit: bool, res: Dictionary, proc: String, proc_lv: int, is_shield_stun: bool) -> void:
	if en == null or not is_instance_valid(en):
		return
	if bool(res.get("instant_kill", false)):
		en.apply_damage(en.hp + 9999, hit_dir, true, Color(1.0, 0.92, 0.45))
		PSZVFX.spawn_damage_number(_entities_root, en.position, "HEAVEN!", Color(1.0, 0.92, 0.45))
	else:
		en.apply_damage(dmg, hit_dir, crit)
	if not proc.is_empty():
		en.apply_status(proc, proc_lv)
	if float(res.get("debuff_atp", 0.0)) > 0.0:
		en.apply_status("Jellen", proc_lv)
	if float(res.get("debuff_dfp", 0.0)) > 0.0:
		en.apply_status("Zalure", proc_lv)
	if is_shield_stun:
		en.apply_status("Stun", 1)


static func _tech_status_for_element(elem: String) -> String:
	match elem:
		"Fire": return "Burn"
		"Ice": return "Freeze"
		"Lightning": return "Stun"
		"Light": return "Confuse"
		"Dark": return "Poison"
		_: return ""


func _on_bear_trap_captured(pos: Vector3, trap_node: Node3D) -> void:
	if player == null:
		return
	_active_bear_trap = trap_node
	player.set_restrained(true, Vector3(pos.x, player.position.y, pos.z))
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CRATE, -5.0, 0.9)
	hud.show_message("Caught in Capture Trap! Mash Attack to break free!", 2.5)


func _on_bear_trap_released(pos: Vector3, dealt_damage: int) -> void:
	_active_bear_trap = null
	if player == null:
		return
	player.set_restrained(false)
	if dealt_damage > 0:
		var actual := player.take_damage(dealt_damage, "", 999, "")
		PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CRATE, -4.0, 0.78)
		PSZVFX.spawn_glb_burst(_entities_root, pos + Vector3(0.0, 0.4, 0.0), PSZVFX.FX_EXPLOSION, 0.7, 0.9)
		hud.show_message("Capture Trap snapped! (-%d HP)" % (actual if actual > 0 else dealt_damage), 2.2)
	else:
		hud.show_message("Broke free from Capture Trap!", 1.8)


func _on_trap_disarmed(pos: Vector3, label_txt: String) -> void:
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CRATE, -6.0, 1.15)
	PSZVFX.spawn_glb_burst(_entities_root, pos + Vector3(0.0, 0.35, 0.0), PSZVFX.FX_EXPLOSION, 0.55, 0.85)
	hud.show_message("Disarmed %s!" % label_txt, 1.6)


func _on_sensor_triggered(turrets_woken: int) -> void:
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_COUNTER, -5.0, 1.35)
	if turrets_woken > 0:
		hud.show_message("Motion Sensor Tripped! %d Auto-Turret(s) Activated!" % turrets_woken, 2.4)


func _on_switch_activated(_link_ids: Array) -> void:
	PSZAudioFX.play_ui_confirm(self)
	if stage_objects != null and not stage_objects.fences.is_empty():
		hud.show_message("Switch Activated! (%d locked barrier group remaining)" % stage_objects.fences.size(), 2.2)
	else:
		hud.show_message("Switch Activated! Linked laser barrier disengaged!", 2.4)


func _on_turret_fired(from_pos: Vector3, dmg: int) -> void:
	if player == null:
		return
	var aim := player.position
	var p_ref := player
	PSZVFX.spawn_projectile(_entities_root, from_pos, aim, Color(1.0, 0.42, 0.18), func():
		if is_instance_valid(p_ref) and p_ref.position.distance_to(aim) < 1.9:
			p_ref.take_damage(dmg)
	, PSZStageObjects.TURRET_BULLET_GLB)


func _on_bomb_exploded(pos: Vector3, radius: float, dmg: int) -> void:
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CRATE, -4.0, 0.72)
	PSZVFX.spawn_glb_burst(_entities_root, pos + Vector3(0.0, 0.4, 0.0), PSZVFX.FX_EXPLOSION, 1.1, 1.4)
	var r2 := radius * radius
	for raw_e in _active_enemies.duplicate():
		var e := raw_e as PSZEnemy
		if e != null and is_instance_valid(e) and e.position.distance_squared_to(pos) <= r2:
			if collision == null or not collision.valid or not bool(collision.raycast_wall(pos + Vector3.UP * 0.7, e.position + Vector3.UP * 0.7).get("blocked", false)):
				e.apply_damage(dmg, e.position - pos, true, Color(1.0, 0.55, 0.18))
	if player != null and is_instance_valid(player) and player.position.distance_squared_to(pos) <= r2:
		if collision == null or not collision.valid or not bool(collision.raycast_wall(pos + Vector3.UP * 0.7, player.position + Vector3.UP * 0.7).get("blocked", false)):
			player.take_damage(dmg, "Fire", 999, "")
	hud.show_message("BOOM! Explosive Trap detonated!", 1.8)


func _on_key_collected(pos: Vector3) -> void:
	if not _cur_cell.is_empty():
		var col_n := int(_cur_cell.get("keys_collected", 0)) + 1
		_cur_cell["keys_collected"] = col_n
		var kcnt := int(_cur_cell.get("key_count", 1))
		if col_n >= kcnt:
			_cur_cell["key_collected"] = true
	_set_keys_held(_get_keys_held() + 1)
	_refresh_all_portal_visuals()
	if net_client != null and net_client.is_connected_bridge:
		net_client.send_key_pickup(int(_cur_cell.get("room_index", 0)))
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_PICKUP, -5.0, 1.15)
	PSZVFX.spawn_glb_burst(_entities_root, pos + Vector3(0.0, 0.5, 0.0), PSZVFX.FX_ITEM_GET, 0.6, 0.9)
	hud.show_message("Collected Room Key! (Keys Held: %d)" % _get_keys_held(), 2.6)


func _on_enemy_damaged(enemy: PSZEnemy, amount: int, hp_after: int, from_remote: bool) -> void:
	if not from_remote and enemy.enemy_key >= 0 and net_client != null and net_client.is_connected_bridge:
		if hp_after > 0:
			net_client.send_enemy_damage(enemy.enemy_key, amount, hp_after)


func _on_boss_minion_spawn(enemy_id: String, pos: Vector3) -> void:
	if enemy_id == "boss_robot_mobius":
		var rinfo := GameState.db.get_enemy("boss_robot").duplicate()
		if rinfo.is_empty():
			return
		rinfo["name"] = "D Mobius"
		rinfo["is_twin"] = true
		var twin := PSZBoss.new()
		var twp := collision.find_nearest_walkable(Vector2(pos.x, pos.z)) if collision.valid else Vector2(pos.x, pos.z)
		twin.position = Vector3(twp.x, 0.0, twp.y)
		_entities_root.add_child(twin)
		twin.setup(rinfo, collision, player, GameState.get_difficulty_multiplier())
		twin.defeated.connect(_on_enemy_defeated)
		twin.boss_announcement.connect(func(msg: String): hud.show_message(msg, 2.5))
		_active_enemies.append(twin)
		return
	var info := GameState.db.get_enemy(enemy_id)
	if info.is_empty():
		return
	var en := PSZEnemy.new()
	var wp := collision.find_nearest_walkable(Vector2(pos.x, pos.z)) if collision.valid else Vector2(pos.x, pos.z)
	en.position = Vector3(wp.x, 0.0, wp.y)
	_entities_root.add_child(en)
	en.setup(info, collision, player, GameState.get_difficulty_multiplier())
	en.defeated.connect(_on_enemy_defeated)
	_active_enemies.append(en)


func _on_enemy_defeated(enemy: PSZEnemy) -> void:
	_active_enemies.erase(enemy)
	if enemy.enemy_key >= 0:
		_remote_killed_keys[enemy.enemy_key] = true
		if not enemy.killed_by_remote and net_client != null and net_client.is_connected_bridge:
			net_client.send_enemy_kill(enemy.enemy_key, enemy.max_hp)
	if enemy == _active_boss:
		_active_boss = null
		_boss_bar_panel.visible = false
	var ch := GameState.get_active_character()
	if ch != null:
		var leveled := ch.add_exp(enemy.exp_reward, GameState.db)
		if leveled:
			player.sync_stats_from_record(false)
			PSZVFX.spawn_glb_burst(_entities_root, player.position + Vector3(0, 0.5, 0), PSZVFX.FX_LVUP, 1.0, 1.3)
			hud.show_message("LEVEL UP! Lv.%d!" % ch.level, 3.2)
		else:
			hud.show_message("%s defeated (+%d EXP)" % [enemy.display_name, enemy.exp_reward], 1.6)
		hud.update_player(player)

	# Authentic Phantasy Star Zero loot rule:
	# Enemies award EXP only — items NEVER drop directly from enemies!
	# Items come exclusively from Room-Clear / Boss Treasure Chests (o0c_trebox) & breakable field boxes!
	QuestManager.notify_enemy_killed(enemy.is_boss)
	if _active_enemies.is_empty():
		if in_boss_room and not _boss_climax_waves.is_empty():
			_boss_climax_wave_idx += 1
			if _boss_climax_wave_idx < _boss_climax_waves.size():
				var ctr_b := collision.get_spawn_center() if collision.valid else Vector3.ZERO
				var br_id := str(_run_plan.get("boss_room", {}).get("id", "s%sz_na1" % area_code))
				_spawn_climax_pack_wave(ctr_b, br_id, _boss_climax_wave_idx)
				return
			_boss_climax_waves.clear()
			QuestManager.notify_enemy_killed(true)
			_unlock_portal(true)
			return
		if not in_boss_room and not _cur_cell.is_empty():
			var rem := int(_cur_cell.get("waves_remaining", 1)) - 1
			_cur_cell["waves_remaining"] = maxi(0, rem)
			if rem > 0:
				var ctr := collision.get_spawn_center() if collision.valid else Vector3.ZERO
				_spawn_current_wave(ctr, str(_cur_cell.get("room_id", "")))
				return
		_unlock_portal(true)


func resolve_player_attack(
	p: PSZPlayer,
	reach: float,
	combo_step: int,
	is_heavy: bool,
	is_pa: bool,
	shifta_mult: float,
	is_ranged: bool,
) -> void:
	var fwd := -p.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var ch := p.character
	var st := ch.get_derived_stats(GameState.db) if ch != null else {"ata": 180, "weapon_attrs": {}}
	var welem := ch.weapon_element if ch != null else "None"
	var wlv := ch.weapon_element_lv if ch != null else 0
	if not welem.is_empty() and welem != "None" and wlv > 0:
		wlv = mini(5, wlv + int(st.get("element_lv_bonus", 0)))
	var wpn := GameState.db.get_weapon(ch.equipped_weapon_id) if ch != null else {}
	var cat := str(wpn.get("category", "Saber"))
	var pa_variant := int(ch.equipped_weapon_instance.get("pa_variant", wpn.get("pa_variant", 1))) if ch != null else int(wpn.get("pa_variant", 1))
	var pa_data := GameState.db.get_photon_art(cat, maxi(1, pa_variant)) if is_pa else {}

	var base_max_targets := int(WEAPON_MAX_TARGETS.get(cat, int(wpn.get("max_targets", 1))))
	var pa_delta := int(pa_data.get("target_delta", 0))
	var max_targets := maxi(1, base_max_targets + pa_delta) if is_pa else base_max_targets

	var eff_reach := maxf(reach, float(wpn.get("range_m", 2.5)))
	var eff_ranged := is_ranged
	var is_tech_wpn := bool(st.get("is_tech_weapon", cat in ["Rod", "Wand", "Slicer"]))
	var eff_atp := maxi(p.atp, p.mst) if is_tech_wpn else p.atp
	var hits_per_target := 1
	var hit_scale := 1.0

	match cat:
		"Slicer":
			eff_ranged = true
			eff_reach = maxf(eff_reach, 12.0)
			eff_atp = maxi(p.atp, p.mst)
		"Gunblade":
			if is_heavy or is_pa:
				eff_ranged = true
				eff_reach = maxf(eff_reach, 9.5)
		"Handgun":
			eff_ranged = true
			eff_reach = maxf(eff_reach, 10.5)
		"Rifle":
			eff_ranged = true
			eff_reach = maxf(eff_reach, 14.0)
		"Mech Gun", "Mechgun":
			eff_ranged = true
			eff_reach = maxf(eff_reach, 9.0)
			hits_per_target = 3 if combo_step >= 3 else 2
			hit_scale = 0.58
		"Bazooka":
			eff_ranged = true
			eff_reach = maxf(eff_reach, 12.0)
		"Laser Cannon":
			eff_ranged = true
			eff_reach = maxf(eff_reach, 13.5)
		"Dagger", "Double Saber":
			hits_per_target = 2
			hit_scale = 0.62

	if is_pa and float(pa_data.get("range_m", 0.0)) > 0.0:
		var pa_r := float(pa_data.get("range_m", eff_reach))
		eff_reach = maxf(eff_reach, pa_r) if not eff_ranged else maxf(pa_r, float(wpn.get("range_m", eff_reach)))

	var hit_angles: Array = wpn.get("hit_angles_deg", []) as Array
	var half_deg := 50.0
	if is_pa and pa_data.has("arc_deg"):
		half_deg = float(pa_data.get("arc_deg", 60.0))
	elif not hit_angles.is_empty():
		half_deg = float(hit_angles[clampi(combo_step - 1, 0, hit_angles.size() - 1)])
	else:
		half_deg = rad_to_deg(acos(clampf(float(WEAPON_HIT_ARC.get(cat, 0.30)), -1.0, 1.0)))

	# Single-target guns fire along a tight forward ray rather than a wide sweeping fan!
	var is_single_ray_gun: bool = eff_ranged and (cat in ["Handgun", "Rifle", "Mech Gun", "Mechgun", "Gunblade"]) and max_targets == 1
	if is_single_ray_gun and not is_pa:
		half_deg = minf(half_deg, 15.0)
	var min_dot := cos(deg_to_rad(clampf(half_deg, 5.0, 180.0)))

	var candidates: Array = []
	var target_pool: Array = _active_enemies.duplicate()
	if _active_boss != null and is_instance_valid(_active_boss) and not _active_boss.falz_bits.is_empty():
		for fb in _active_boss.falz_bits:
			if fb != null and is_instance_valid(fb) and fb.hp > 0:
				target_pool.append(fb)
	for raw_en in target_pool:
		var en := raw_en as PSZEnemy
		if en == null or not is_instance_valid(en) or en.hp <= 0:
			continue
		var diff: Vector3 = en.position - p.position
		diff.y = 0.0
		var dist: float = diff.length()
		if dist > eff_reach + en.hit_radius:
			continue
		if not eff_ranged and absf(en.position.y - p.position.y) > 3.2:
			continue
		var facing := fwd.dot(diff.normalized()) if dist > 0.01 else 1.0
		var req_dot := min_dot
		var lt_cur := p.get_locked_target() if p.has_method("get_locked_target") else null
		if is_single_ray_gun and en == lt_cur:
			req_dot = minf(min_dot, cos(deg_to_rad(40.0)))
		if facing < req_dot:
			continue
		if collision != null and collision.valid:
			var wall := collision.raycast_wall(p.position, en.position)
			if bool(wall.get("blocked", false)):
				continue
		if cat == "Laser Cannon":
			var lat := (diff - fwd * diff.dot(fwd)).length()
			if lat > 1.25 + en.hit_radius and facing < cos(deg_to_rad(25.0)):
				continue
		var score := dist - facing * (2.5 if is_single_ray_gun else 0.75)
		candidates.append({"enemy": en, "diff": diff, "dist": dist, "score": score})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) < float(b["score"])
	)

	if stage_objects != null:
		if is_single_ray_gun:
			var obj_reach := eff_reach
			if not candidates.is_empty():
				obj_reach = minf(obj_reach, float(candidates[0]["dist"]) + 0.1)
			stage_objects.check_ray_hit(p.position, fwd, obj_reach, 1, 0.95)
		elif cat == "Laser Cannon":
			stage_objects.check_line_corridor(p.position, fwd, eff_reach, 1.15)
		elif cat != "Bazooka":
			stage_objects.check_attack_hits_cone(p.position, reach, fwd, min_dot)

	if is_pa or is_heavy:
		PSZVFX.spawn_weapon_pa_fx(_entities_root, cat, p.position, p.rotation.y, combo_step)
	else:
		PSZVFX.spawn_glb_burst(_entities_root, p.position + Vector3(0.0, 0.85, 0.0), PSZVFX.get_attack_start_fx(cat), 0.20, 0.85)

	var chain_m := p.get_chain_multiplier()
	var pa_pow := int(pa_data.get("power_pct", 185))
	var pa_ata := int(pa_data.get("ata_pct", 120))
	var hits := 0
	for cand in candidates:
		if hits >= max_targets:
			break
		var en := cand["enemy"] as PSZEnemy
		var diff: Vector3 = cand["diff"]
		var dist: float = float(cand["dist"])
		if en == null or not is_instance_valid(en):
			continue
		hits += 1
		p.register_chain_hit()
		for _sub_hit in range(hits_per_target):
			if not is_instance_valid(en) or en.hp <= 0:
				break
			var dmg_res_pct := en.ranged_res if eff_ranged else en.melee_res
			var res := PSZCombat.calc_melee_damage(
				eff_atp, en.dfp, combo_step, is_heavy, is_pa, shifta_mult,
				int(st.get("ata", 180)), en.evp, welem, wlv, en.weakness, dmg_res_pct,
				pa_pow, pa_ata, chain_m, eff_ranged, dist, eff_reach,
				p.hp, p.max_hp, ch.meseta if ch != null else 0, en.get_frozen_level(),
				int(wpn.get("element_proc_rate", 15)), en.get_zalure_mult(), int(st.get("crit_bonus", 0)), en is PSZBoss
			)
			if bool(res.get("miss", false)):
				PSZVFX.spawn_damage_number(_entities_root, en.position, "MISS", Color(0.75, 0.78, 0.85))
				continue
			var dmg := maxi(1, int(round(float(res["damage"]) * hit_scale)))
			var crit := bool(res["crit"])
			var proc := str(res.get("status", ""))
			var proc_lv := maxi(1, int(res.get("status_lv", maxi(1, wlv))))
			if int(res.get("hp_drain", 0)) > 0:
				p.hp = mini(p.max_hp, p.hp + int(res["hp_drain"]))
			if int(res.get("pp_drain", 0)) > 0:
				p.pp = mini(p.max_pp, p.pp + int(res["pp_drain"]))
			if int(res.get("hp_cost", 0)) > 0:
				p.hp = maxi(1, p.hp - int(res["hp_cost"]))
			if ch != null:
				ch.current_hp = p.hp
				ch.current_pp = p.pp
				if int(res.get("meseta_cost", 0)) > 0:
					ch.meseta = maxi(0, ch.meseta - int(res["meseta_cost"]))
				if int(res.get("meseta_gain", 0)) > 0:
					ch.meseta += int(res["meseta_gain"])
				if int(res.get("exp_gain", 0)) > 0:
					var leveled := ch.add_exp(int(res["exp_gain"]), GameState.db)
					if leveled:
						p.sync_stats_from_record(false)
			if eff_ranged:
				var target_en := en
				var impact_pos := en.position
				var hit_res := res.duplicate()
				var bazooka_cap := max_targets - 1
				PSZVFX.spawn_projectile(_entities_root, p.position, impact_pos, Color(0.35, 0.92, 1.0), func():
					_apply_weapon_hit_effects(target_en, dmg, diff, crit, hit_res, proc, proc_lv, false)
					if cat == "Bazooka":
						PSZVFX.spawn_glb_burst(_entities_root, impact_pos + Vector3(0.0, 0.7, 0.0), PSZVFX.FX_EXPLOSION, 0.35, 1.2)
						if stage_objects != null:
							stage_objects.check_point_hits(impact_pos, 2.8)
						var sp_cnt := 0
						for splashed in _active_enemies.duplicate():
							if sp_cnt >= bazooka_cap:
								break
							var se := splashed as PSZEnemy
							if se != null and is_instance_valid(se) and se != target_en and se.position.distance_to(impact_pos) <= 2.8:
								se.apply_damage(maxi(1, int(round(float(dmg) * 0.75))), se.position - impact_pos, false)
								sp_cnt += 1
				, PSZVFX.get_bullet_fx(cat))
			else:
				_apply_weapon_hit_effects(en, dmg, diff, crit, res, proc, proc_lv, cat == "Shield" and (is_heavy or is_pa))
	if hits == 0 and eff_ranged:
		var dry_end := p.position + fwd * minf(eff_reach, 9.0)
		if collision != null and collision.valid:
			var w_dry := collision.raycast_wall(p.position, dry_end)
			if bool(w_dry.get("blocked", false)):
				dry_end = w_dry.get("hit_pos", dry_end)
		if cat == "Bazooka" and stage_objects != null:
			stage_objects.check_point_hits(dry_end, 2.8)
		PSZVFX.spawn_projectile(_entities_root, p.position, dry_end, Color(0.35, 0.92, 1.0), Callable(), PSZVFX.get_bullet_fx(cat), 0.18)
	if hits > 0:
		PSZAudioFX.play_hit(self, is_heavy or is_pa)
		p.stats_changed.emit()


func _find_tech_target(p: PSZPlayer, max_range: float = 14.0) -> PSZEnemy:
	var best: PSZEnemy = null
	var best_d := max_range
	if _active_boss != null and is_instance_valid(_active_boss) and _active_boss.enemy_id == "boss_darkfalz" and _active_boss.falz_cage_active:
		var cage_d := 3.5
		for fb in _active_boss.falz_bits:
			if fb != null and is_instance_valid(fb) and fb.hp > 0:
				var d_fb := p.position.distance_to(fb.position)
				if d_fb < cage_d:
					cage_d = d_fb
					best = fb
	var lt := p.get_locked_target() if p.has_method("get_locked_target") else null
	if best == null and lt is PSZEnemy and is_instance_valid(lt) and (lt as PSZEnemy).hp > 0 and p.position.distance_to(lt.position) <= best_d:
		best = lt as PSZEnemy
	if best == null:
		var tech_pool: Array = _active_enemies.duplicate()
		if _active_boss != null and is_instance_valid(_active_boss) and not _active_boss.falz_bits.is_empty():
			for fb in _active_boss.falz_bits:
				if fb != null and is_instance_valid(fb) and fb.hp > 0:
					tech_pool.append(fb)
		for en in tech_pool:
			if not is_instance_valid(en) or (en as PSZEnemy).hp <= 0:
				continue
			var d := p.position.distance_to(en.position)
			if d < best_d:
				best_d = d
				best = en
	return best


func _apply_tech_hit_to_enemy(
	p: PSZPlayer,
	en: PSZEnemy,
	tech: Dictionary,
	lv: int,
	is_charged: bool,
	dmg_scale: float = 1.0,
	base_dmg: int = 0,
	hit_dir: Vector3 = Vector3.ZERO,
) -> int:
	if en == null or not is_instance_valid(en) or en.hp <= 0:
		return 0
	var tid := str(tech.get("id", ""))
	var elem := str(tech.get("element", "Fire"))
	var col := Color.from_string(str(tech.get("color", "#45d8ff")), Color.CYAN)
	var lvls: Array = tech.get("levels", [])
	var lv_entry: Dictionary = lvls[clampi(lv - 1, 0, lvls.size() - 1)] if not lvls.is_empty() else {}
	var mode_dict: Dictionary = lv_entry.get("charged" if is_charged else "normal", {})
	var power := float(mode_dict.get("power", float(tech.get("power", 1.35)) * 100.0))
	var f_mult := GameState.db.get_force_tech_mult(p.character.class_id, tid) if p.character != null else 1.0
	var tech_res_pct := 0 if elem == en.weakness else en.get_resist_for_element(elem)
	var dmg := PSZCombat.calc_tech_damage(p.mst, power, elem, en.weakness, tech_res_pct, f_mult, 1.0, p.get_chain_multiplier(), is_charged)
	if base_dmg > dmg and is_charged:
		dmg = base_dmg
	dmg = maxi(1, int(round(float(dmg) * dmg_scale)))
	var se_chance := int(mode_dict.get("se_chance", 0))
	var se_lv := maxi(1, int(mode_dict.get("se_lv", 1)))
	var se_name := _tech_status_for_element(elem)
	var dir_v := hit_dir if hit_dir.length_squared() > 0.001 else (en.position - p.position)
	en.apply_damage(dmg, dir_v, is_charged, col)
	if not se_name.is_empty() and se_chance > 0 and (randi() % 100) < se_chance:
		en.apply_status(se_name, se_lv)
	p.register_chain_hit()
	return dmg


func resolve_player_technique(p: PSZPlayer, tech: Dictionary, base_dmg: int, is_charged: bool = false, tech_lv: int = 1) -> void:
	var tid := str(tech.get("id", ""))
	var ttype := str(tech.get("type", "projectile"))
	var elem := str(tech.get("element", "Fire"))
	var col := Color.from_string(str(tech.get("color", "#45d8ff")), Color.CYAN)
	var lvls: Array = tech.get("levels", [])
	var lv_entry: Dictionary = lvls[clampi(tech_lv - 1, 0, lvls.size() - 1)] if not lvls.is_empty() else {}
	var mode_dict: Dictionary = lv_entry.get("charged" if is_charged else "normal", {})
	var max_targets := maxi(1, int(mode_dict.get("targets_or_val", 5)))
	var range_m := float(mode_dict.get("range_m", 3.0))

	var best: PSZEnemy = _find_tech_target(p, 14.0)
	var fwd := -p.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD

	# 1. Barta / Gibarta & Megid normal: ground piercing wave / dark orb along a forward line (casts even with no enemies!)
	if tid == "tech_barta" or (tid == "tech_megid" and not is_charged):
		var dir := fwd
		if best != null and collision != null and collision.valid:
			if not bool(collision.raycast_wall(p.position, best.position).get("blocked", false)):
				var to_b := Vector3(best.position.x - p.position.x, 0.0, best.position.z - p.position.z)
				if to_b.length() > 0.15:
					dir = to_b.normalized()
		elif best != null:
			var to_b2 := Vector3(best.position.x - p.position.x, 0.0, best.position.z - p.position.z)
			if to_b2.length() > 0.15:
				dir = to_b2.normalized()

		var base_len := 10.5 if tid == "tech_barta" and not is_charged else (8.5 if tid == "tech_barta" else 11.0)
		var eff_len := base_len
		if collision != null and collision.valid:
			var wchk := collision.raycast_wall(p.position, p.position + dir * base_len)
			if bool(wchk.get("blocked", false)):
				var hp_w: Vector3 = wchk.get("hit_pos", p.position + dir * 2.0)
				eff_len = clampf(Vector2(hp_w.x - p.position.x, hp_w.z - p.position.z).length() - 0.15, 0.8, base_len)

		if tid == "tech_barta":
			PSZVFX.spawn_barta_wave(_entities_root, p.position, dir, eff_len, is_charged, 0.72)
		else:
			var mfx := PSZVFX.get_tech_primary_fx(tid, elem, false)
			PSZVFX.spawn_projectile(_entities_root, p.position, p.position + dir * eff_len, col, Callable(), mfx, clampf(eff_len / 28.0, 0.14, 0.28), mfx)

		var lanes: Array = [-0.34, 0.0, 0.34] if (tid == "tech_barta" and is_charged) else [0.0]
		var corridor_hw := 1.35 if tid == "tech_barta" else 1.25
		var line_hits: Array = []
		var tech_pool: Array = _active_enemies.duplicate()
		if _active_boss != null and is_instance_valid(_active_boss) and not _active_boss.falz_bits.is_empty():
			for fb in _active_boss.falz_bits:
				if fb != null and is_instance_valid(fb) and fb.hp > 0:
					tech_pool.append(fb)
		for raw_en in tech_pool:
			var en := raw_en as PSZEnemy
			if en == null or not is_instance_valid(en) or en.hp <= 0:
				continue
			if collision != null and collision.valid and bool(collision.raycast_wall(p.position, en.position).get("blocked", false)):
				continue
			var rel := Vector3(en.position.x - p.position.x, 0.0, en.position.z - p.position.z)
			for ang in lanes:
				var ldir := dir.rotated(Vector3.UP, ang)
				var along := rel.dot(ldir)
				if along >= -0.4 and along <= eff_len + en.hit_radius:
					var lat := (rel - ldir * along).length()
					if lat <= corridor_hw + en.hit_radius:
						line_hits.append({"enemy": en, "along": along})
						break
		line_hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["along"]) < float(b["along"])
		)
		var count_hit := 0
		var total_dmg := 0
		for lh in line_hits:
			if count_hit >= max_targets:
				break
			var en_hit := lh["enemy"] as PSZEnemy
			var dealt := _apply_tech_hit_to_enemy(p, en_hit, tech, tech_lv, is_charged, 1.0, base_dmg, dir)
			if dealt > 0:
				total_dmg += dealt
				count_hit += 1
		if stage_objects != null:
			for ang in lanes:
				var ldir := dir.rotated(Vector3.UP, ang)
				stage_objects.check_line_corridor(p.position, ldir, eff_len, corridor_hw)
		if count_hit > 0:
			hud.show_message("%s%s hit %d target(s) (%d)" % ["Charged " if is_charged else "", str(tech.get("name", "Tech")), count_hit, total_dmg], 1.5)
		return

	# 2. Debuffs (Jellen / Zalure)
	if ttype in ["debuff_atp", "debuff_dfp"]:
		var debuff_name: String = "Jellen" if ttype == "debuff_atp" else "Zalure"
		if best == null:
			PSZVFX.spawn_technique_cast_fx(_entities_root, tid, p.position, true, is_charged)
			return
		if collision != null and collision.valid and bool(collision.raycast_wall(p.position, best.position).get("blocked", false)):
			hud.show_message("%s blocked by obstacle!" % str(tech.get("name", "Tech")), 1.1)
			return
		PSZVFX.spawn_technique_cast_fx(_entities_root, tid, best.position, true, is_charged)
		best.apply_status(debuff_name, tech_lv)
		PSZVFX.spawn_damage_number(_entities_root, best.position, debuff_name.to_upper(), col)
		if is_charged:
			var aoe_r := maxf(3.2, range_m)
			for near_en in _active_enemies.duplicate():
				var ne := near_en as PSZEnemy
				if ne != null and is_instance_valid(ne) and ne != best and ne.position.distance_to(best.position) <= aoe_r:
					ne.apply_status(debuff_name, tech_lv)
		hud.show_message("%s Lv.%d -> %s!" % [str(tech.get("name", "Tech")), tech_lv, best.display_name], 1.5)
		return

	# 3. Remaining Offensive Techs (Foie/Rafoie, Zonde/Gizonde, Grants, Charged Gimegid)
	if best == null:
		var fallback_pos := p.position + fwd * 6.5
		if tid == "tech_zonde":
			PSZVFX.spawn_lightning_strike(_entities_root, fallback_pos, is_charged)
		elif tid == "tech_grants":
			PSZVFX.spawn_grants_pillar(_entities_root, fallback_pos, is_charged)
		elif tid == "tech_megid" and is_charged:
			PSZVFX.spawn_glb_burst(_entities_root, fallback_pos + Vector3(0.0, 0.3, 0.0), PSZVFX.get_tech_primary_fx(tid, elem, true), -1.0, 1.0)
		else:
			var tfx_empty := PSZVFX.get_tech_primary_fx(tid, elem, is_charged)
			PSZVFX.spawn_projectile(_entities_root, p.position, fallback_pos, col, Callable(), tfx_empty, 0.18, PSZVFX.FX_EXPLOSION)
		if stage_objects != null:
			stage_objects.check_attack_hits_cone(p.position, 8.5, fwd, 0.35)
		return

	if collision != null and collision.valid and bool(collision.raycast_wall(p.position, best.position).get("blocked", false)):
		hud.show_message("%s blocked by obstacle!" % str(tech.get("name", "Tech")), 1.1)
		return

	var target_en := best
	var impact := best.position

	if tid == "tech_zonde":
		PSZVFX.spawn_lightning_strike(_entities_root, impact, is_charged)
		var dealt_z := _apply_tech_hit_to_enemy(p, target_en, tech, tech_lv, is_charged, 1.0, base_dmg)
		if is_charged:
			var z_hits := 1
			var aoe_rz := maxf(3.6, range_m)
			for near_en in _active_enemies.duplicate():
				if z_hits >= max_targets:
					break
				var ne := near_en as PSZEnemy
				if ne != null and is_instance_valid(ne) and ne != target_en and ne.hp > 0 and ne.position.distance_to(impact) <= aoe_rz:
					_apply_tech_hit_to_enemy(p, ne, tech, tech_lv, is_charged, 0.85, base_dmg)
					z_hits += 1
		if stage_objects != null:
			stage_objects.check_point_hits(impact, 2.6 if is_charged else 1.6)
		hud.show_message("%s%s -> %s (%d)" % ["Charged " if is_charged else "", str(tech.get("name", "Zonde")), target_en.display_name, dealt_z], 1.5)
	elif tid == "tech_grants":
		PSZVFX.spawn_grants_pillar(_entities_root, impact, is_charged)
		var dealt_g := _apply_tech_hit_to_enemy(p, target_en, tech, tech_lv, is_charged, 1.0, base_dmg)
		if is_charged:
			var g_hits := 1
			var aoe_rg := maxf(3.0, range_m)
			for near_en in _active_enemies.duplicate():
				if g_hits >= max_targets:
					break
				var ne := near_en as PSZEnemy
				if ne != null and is_instance_valid(ne) and ne != target_en and ne.hp > 0 and ne.position.distance_to(impact) <= aoe_rg:
					_apply_tech_hit_to_enemy(p, ne, tech, tech_lv, is_charged, 0.85, base_dmg)
					g_hits += 1
		if stage_objects != null:
			stage_objects.check_point_hits(impact, 2.6 if is_charged else 1.8)
		hud.show_message("%s%s -> %s (%d)" % ["Charged " if is_charged else "", str(tech.get("name", "Grants")), target_en.display_name, dealt_g], 1.5)
	elif tid == "tech_megid" and is_charged:
		PSZVFX.spawn_glb_burst(_entities_root, impact + Vector3(0.0, 0.2, 0.0), PSZVFX.get_tech_primary_fx(tid, elem, true), -1.0, 1.0)
		var dealt_m := _apply_tech_hit_to_enemy(p, target_en, tech, tech_lv, true, 1.0, base_dmg)
		var pull_r := 3.8
		var m_hits := 1
		for near_en in _active_enemies.duplicate():
			if m_hits >= max_targets:
				break
			var ne := near_en as PSZEnemy
			if ne != null and is_instance_valid(ne) and ne != target_en and ne.hp > 0 and ne.position.distance_to(impact) <= pull_r:
				var pull_v := impact - ne.position
				pull_v.y = 0.0
				if pull_v.length() > 0.6:
					ne.position += pull_v.normalized() * minf(1.2, pull_v.length() * 0.45)
				_apply_tech_hit_to_enemy(p, ne, tech, tech_lv, true, 0.90, base_dmg)
				m_hits += 1
		if stage_objects != null:
			stage_objects.check_point_hits(impact, 2.8)
		hud.show_message("Gimegid -> %s (%d)" % [target_en.display_name, dealt_m], 1.5)
	else:
		# Foie (normal = strictly 1-target projectile; charged = Rafoie AoE explosion)
		var proj_fx := PSZVFX.get_tech_primary_fx(tid, elem, is_charged)
		var imp_fx := PSZVFX.get_tech_primary_fx(tid, elem, true) if is_charged else PSZVFX.FX_EXPLOSION
		var dist_p := p.position.distance_to(impact)
		var fly_dur := clampf(dist_p / 30.0, 0.10, 0.18)
		PSZVFX.spawn_projectile(_entities_root, p.position, impact, col, func():
			var dealt_f := 0
			if is_instance_valid(target_en):
				dealt_f = _apply_tech_hit_to_enemy(p, target_en, tech, tech_lv, is_charged, 1.0, base_dmg)
			if stage_objects != null:
				stage_objects.check_point_hits(impact, 2.8 if is_charged else 1.4)
			if is_charged:
				var f_hits := 1
				var aoe_rf := maxf(3.2, range_m)
				for near_en in _active_enemies.duplicate():
					if f_hits >= max_targets:
						break
					var ne := near_en as PSZEnemy
					if ne != null and is_instance_valid(ne) and ne != target_en and ne.hp > 0 and ne.position.distance_to(impact) <= aoe_rf:
						_apply_tech_hit_to_enemy(p, ne, tech, tech_lv, true, 0.80, base_dmg)
						f_hits += 1
			hud.show_message("%s%s -> %s (%d)" % ["Charged " if is_charged else "", str(tech.get("name", "Foie")), target_en.display_name if is_instance_valid(target_en) else "Target", dealt_f], 1.5)
		, proj_fx, fly_dur, imp_fx)


func resolve_photon_blast(p: PSZPlayer, pb_name: String, dmg: int) -> void:
	PSZVFX.spawn_photon_blast_summon(_entities_root, p.position, pb_name)
	for raw_en in _active_enemies.duplicate():
		var en := raw_en as PSZEnemy
		if en != null and is_instance_valid(en):
			en.apply_damage(dmg, Vector3.ZERO, true, Color(0.35, 0.92, 1.0))


func _on_palette_action(aid: String) -> void:
	if not player.controls_enabled:
		return
	match aid:
		"attack": player.perform_attack(false, false)
		"heavy": player.perform_attack(true, false)
		"pa", "photon_art": player.perform_attack(false, true)
		"dodge": player.perform_dodge_roll()
		"pb", "photon_blast": player.trigger_photon_blast()
		_:
			if aid.begins_with("tech_"):
				player.cast_technique(aid)
			elif aid.begins_with("itm_"):
				player.use_consumable(aid)


func _open_pause() -> void:
	if not pause_menu.visible and _stage_vn_overlay != null and is_instance_valid(_stage_vn_overlay) and _stage_vn_overlay.visible:
		return
	if pause_menu.visible:
		pause_menu.close_menu()
	else:
		player.controls_enabled = false
		pause_menu.open_menu(player)


func _open_pause_map() -> void:
	if not pause_menu.visible and _stage_vn_overlay != null and is_instance_valid(_stage_vn_overlay) and _stage_vn_overlay.visible:
		return
	if pause_menu.visible:
		var map_idx := PSZPauseMenu.SECTIONS.find("Map")
		if pause_menu._section_idx != map_idx:
			pause_menu._on_nav_clicked(map_idx)
		else:
			pause_menu.close_menu()
	else:
		player.controls_enabled = false
		pause_menu.open_menu(player, "Map")


func _trigger_interact() -> void:
	if not player.controls_enabled:
		return
	# 1. Pick up nearby landed drops from chests/boxes
	for dnode in _drops.duplicate():
		if is_instance_valid(dnode) and not bool(dnode.get_meta("in_flight", false)) and player.position.distance_to(dnode.position) < 2.0:
			var dd: Dictionary = dnode.get_meta("drop_data", {})
			var ch := GameState.get_active_character()
			if ch != null:
				if str(dd.get("item_type", "")) == "meseta":
					ch.meseta += int(dd.get("amount", 10))
				elif str(dd.get("item_type", "")) == "disk":
					var d_tid := str(dd.get("tech_id", dd.get("item_id", "")))
					var d_lv := int(dd.get("level", (dd.get("instance", {}) as Dictionary).get("level", 1)))
					var d_res := ch.add_tech_disk(d_tid, d_lv, GameState.db)
					if not bool(d_res.get("ok", false)):
						hud.show_message(str(d_res.get("msg", "Item Pack full!")))
						return
				else:
					ch.add_item(str(dd.get("item_id", "")), str(dd.get("item_type", "consumable")), int(dd.get("amount", 1)))
				GameState.save_characters()
				PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_PICKUP, -7.0)
				hud.update_player(player)
				hud.show_message("Picked up %s!" % str(dd.get("label", "Item")))
			_drops.erase(dnode)
			dnode.queue_free()
			return
	# 2. Open nearby Room-Clear / Boss Treasure Chest or read Message Pack with [A]
	if stage_objects != null and stage_objects.try_open_nearby_chest(player.position, 2.5):
		return
	if stage_objects != null and stage_objects.try_read_nearby_mspack(player.position, 2.2):
		return
	# 3. Unlock nearby Key Gate / Double Key Gate OR step through any unlocked doorway / Area Warp Gate!
	for pinfo in _room_portals:
		var pkind := str(pinfo.get("kind", "door"))
		var nd := pinfo["node"] as Node3D
		var gnd := _get_front_active_gate(pinfo)
		var check_pos := gnd.position if (gnd != null and is_instance_valid(gnd) and not bool(pinfo.get("unlocked", false))) else (nd.position if nd != null else Vector3.ZERO)
		var in_range := _is_player_in_warp_zone(pinfo, true) if pkind == "warp" else (nd != null and is_instance_valid(nd) and player.position.distance_to(check_pos) < 3.0)
		if in_range:
			if not bool(pinfo.get("unlocked", false)):
				if _try_unlock_key_gate(pinfo):
					return
				return
			_activate_room_portal(pinfo)
			return
	if _portal_unlocked and _exit_portal != null and player.position.distance_to(_exit_portal.position) < 2.8:
		_activate_warp_portal()


func _is_player_in_warp_zone(pinfo: Dictionary, for_prompt: bool = false) -> bool:
	if player == null:
		return false
	var ref_nd := pinfo.get("warp_node", null) as Node3D
	if ref_nd == null or not is_instance_valid(ref_nd):
		ref_nd = pinfo.get("node", null) as Node3D
	if ref_nd == null or not is_instance_valid(ref_nd):
		return false
	var ref_pos := ref_nd.global_position if ref_nd.is_inside_tree() else ref_nd.position
	var ref_yaw := ref_nd.global_rotation.y if ref_nd.is_inside_tree() else ref_nd.rotation.y
	var sub_id := int(pinfo.get("warp_sub_id", 0))
	if sub_id == 0:
		# o0s_warpm: 5.8m wide curved warp curtain (X in [-2.9, 2.9], Z in [-1.15, 0.0]) leading into north exit corridor (-Z)
		var lp := (player.position - ref_pos).rotated(Vector3.UP, -ref_yaw)
		if for_prompt:
			return absf(lp.x) <= 3.4 and lp.z <= 2.4 and lp.z >= -15.0
		return absf(lp.x) <= 3.1 and lp.z <= 0.75 and lp.z >= -15.0
	if sub_id == 2:
		var d_tp := Vector2(player.position.x - ref_pos.x, player.position.z - ref_pos.z).length()
		return d_tp <= (2.3 if for_prompt else 1.25)
	# o0s_warpb: 6.0m diameter circular warp pad (X/Z in [-3.0, 3.0])
	var d_xz := Vector2(player.position.x - ref_pos.x, player.position.z - ref_pos.z).length()
	return d_xz <= (3.2 if for_prompt else 2.35)


func try_partner_revive_player(p: PSZPlayer) -> bool:
	if _partner_revives_remaining <= 0 or p == null or not is_instance_valid(p):
		return false
	var chosen: PSZPartnerNPC = null
	for pnpc in _partners:
		if pnpc != null and is_instance_valid(pnpc) and pnpc.can_revive_player():
			if pnpc.partner_id == "sarisa":
				chosen = pnpc
				break
			if chosen == null:
				chosen = pnpc
	if chosen == null:
		return false
	_partner_revives_remaining -= 1
	_partner_revives_used += 1
	chosen.perform_player_revive(p)
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_CURE, -4.0)
	if hud != null:
		hud.show_message("%s revived you! (%d revives left)" % [chosen.display_name, _partner_revives_remaining], 2.8)
	return true


func _on_player_defeated() -> void:
	if _defeat_sequence_active:
		return
	_defeat_sequence_active = true
	if player != null and is_instance_valid(player):
		player.controls_enabled = false
	if DisplayServer.get_name() == "headless" and not has_meta("suppress_headless_defeat_warp"):
		if player != null and is_instance_valid(player):
			player.hp = player.max_hp
			if player.character != null:
				player.character.current_hp = player.hp
		QuestManager.reset_deployed_to_accepted()
		GameState.save_characters()
		GameState.enter_area("00")
		return
	if shell != null and shell.bottom_root != null:
		var old_ov := shell.bottom_root.get_node_or_null("IncapacitatedOverlay")
		if old_ov != null:
			old_ov.queue_free()
	var panel := PanelContainer.new()
	panel.name = "IncapacitatedOverlay"
	panel.z_index = 100
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -240
	panel.offset_right = 240
	panel.offset_top = -115
	panel.offset_bottom = 115
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.04, 0.07, 0.96)
	sb.border_color = Color(0.95, 0.25, 0.25, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	shell.bottom_root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "INCAPACITATED"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
	hdr.add_theme_font_size_override("font_size", 22)
	vb.add_child(hdr)

	var dmg_amt := player.last_damage_amount if player != null else 0
	var body := Label.new()
	body.text = "Party overwhelmed in %s (Final Hit: -%d HP).\nChoose whether to retry this room or return to Dairon City." % [str(area_info.get("name", "Field")), dmg_amt]
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", Color(0.96, 0.96, 1.0))
	body.add_theme_font_size_override("font_size", 14)
	vb.add_child(body)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 12)
	vb.add_child(hbox)

	var retry_btn := Button.new()
	retry_btn.text = "RETRY ROOM / BOSS"
	retry_btn.custom_minimum_size = Vector2(180, 36)
	retry_btn.pressed.connect(func():
		if is_instance_valid(panel):
			panel.queue_free()
		_defeat_sequence_active = false
		QuestManager.boss_defeated = false
		if player != null and is_instance_valid(player):
			player.hp = player.max_hp
			player.pp = player.max_pp
			player.status_effect = ""
			player._invuln_timer = 1.5
			if player.character != null:
				player.character.current_hp = player.hp
				player.character.current_pp = player.pp
			player.controls_enabled = true
			player.stats_changed.emit()
		_load_room(0)
	)
	hbox.add_child(retry_btn)

	var btn := Button.new()
	btn.text = "RETURN TO DAIRON CITY"
	btn.custom_minimum_size = Vector2(190, 36)
	btn.pressed.connect(func():
		if is_instance_valid(panel):
			panel.queue_free()
		if player != null and is_instance_valid(player):
			player.hp = player.max_hp
			player.pp = player.max_pp
			if player.character != null:
				player.character.current_hp = player.hp
				player.character.current_pp = player.pp
		QuestManager.reset_deployed_to_accepted()
		GameState.save_characters()
		if is_inside_tree():
			GameState.enter_area("00")
	)
	hbox.add_child(btn)
	retry_btn.call_deferred("grab_focus")


func _activate_room_portal(pinfo: Dictionary) -> void:
	var kind := str(pinfo.get("kind", "door"))
	if kind == "return":
		QuestManager.reset_deployed_to_accepted()
		GameState.save_characters()
		PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_COUNTER, -7.0)
		GameState.enter_area("00")
		return
	if kind == "warp":
		_activate_warp_portal()
		return
	var dir_name := str(pinfo.get("dir", "N"))
	var opp_map := {"N": "S", "S": "N", "E": "W", "W": "E"}
	_cur_grid_pos = pinfo["target"]
	PSZAudioFX.play_ui_confirm(self)
	_load_room(0, str(opp_map.get(dir_name, "S")))


func _activate_warp_portal() -> void:
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_COUNTER, -7.0)
	if _stage_phase == "half_a":
		if not _run_plan.get("mid_room", {}).is_empty():
			_stage_phase = "mid"
		else:
			_stage_phase = "half_b"
			_cur_grid_pos = _run_plan.get("half_b", {}).get("start_pos", Vector2i(2, 2))
		_remote_killed_keys.clear()
		_load_room(0)
	elif _stage_phase == "mid":
		_stage_phase = "half_b"
		_cur_grid_pos = _run_plan.get("half_b", {}).get("start_pos", Vector2i(2, 2))
		_remote_killed_keys.clear()
		_load_room(0)
	elif _stage_phase == "half_b":
		_stage_phase = "boss"
		_remote_killed_keys.clear()
		_load_room(0)
	else:
		if area_code == "07" and _shrine_boss_stage == 1:
			_shrine_boss_stage = 2
			_remote_killed_keys.clear()
			_load_room(0)
			return
		var chain_spec := _get_chained_story_exit_spec()
		if not chain_spec.is_empty():
			var warp_sk := str(chain_spec.get("warp_vn_script", ""))
			if not warp_sk.is_empty() and PSZVNOverlay.has_script(warp_sk) and not _fired_stage_events.has("chain_warp:" + warp_sk):
				_fired_stage_events["chain_warp:" + warp_sk] = true
				_pending_chain_exit_spec = chain_spec.duplicate(true)
				var ch_w := GameState.get_active_character()
				if ch_w != null:
					ch_w.set_flag(50, 0)
				if player != null:
					player.controls_enabled = false
				var ov := _ensure_stage_vn_overlay()
				ov.play_script(warp_sk, str(chain_spec.get("warp_vn_title", "")))
				return
			_execute_chained_story_exit(chain_spec)
			return
		GameState.save_characters()
		if area_code == "07":
			GameState.set_meta("pending_ending_epilogue", true)
			get_tree().change_scene_to_file("res://scenes/frontend/ending_sequence.tscn")
		else:
			GameState.enter_area("00")


func _get_chained_story_exit_spec() -> Dictionary:
	## Retail ROM next_quest_id chaining: Ch.5 (Makara 30500) -> Ch.6 (Arca 30600), Ch.6 (Arca 30600) -> Ch.7 (Dark Shrine 30700).
	if not QuestManager.has_active_quest():
		return {}
	var qid := str(QuestManager.active_quest.get("id", ""))
	if qid == "quest_0030500":
		return {
			"next_quest_id": "quest_0030600",
			"next_area_code": "06",
			"portal_label": "TELEPORTER -> ARCA PLANT (MOON)",
			"clear_hint": "HOSTILES DEFEATED! Open the Treasure Chests & activate the Moon Teleporter!",
			"warp_vn_script": "st05s_ev05",
			"warp_vn_title": "CHAPTER 5  //  A FAR JOURNEY",
			"arrival_vn_script": "st06s_ev00",
			"arrival_vn_title": "CHAPTER 6  //  TRUTH REVEALED",
		}
	if qid == "quest_0030600":
		var ch := GameState.get_active_character()
		var is_human := (ch == null or ch.get_race_index(GameState.db) == 0)
		return {
			"next_quest_id": "quest_0030700",
			"next_area_code": "07",
			"portal_label": "TELEPORTER -> THE DARK SHRINE",
			"clear_hint": "BOSS DEFEATED! Open the Boss Chests & enter the Teleporter to return to Ana!",
			"warp_vn_script": "st06s_ev04",
			"warp_vn_title": "CHAPTER 6  //  TRUTH REVEALED",
			"arrival_vn_script": "st07h_ev00" if is_human else "st07nc_ev00",
			"arrival_vn_title": "CHAPTER 7  //  CURTAIN CALL",
		}
	return {}


func _execute_chained_story_exit(chain_spec: Dictionary) -> void:
	var ch := GameState.get_active_character()
	if ch != null:
		ch.set_flag(50, 0)
	if QuestManager.has_active_quest():
		if not QuestManager.has_completed_quest():
			QuestManager.force_complete_active_quest()
		QuestManager.report_completed_quest()
	var next_qid := str(chain_spec.get("next_quest_id", ""))
	var next_area := str(chain_spec.get("next_area_code", ""))
	var arrival_sk := str(chain_spec.get("arrival_vn_script", ""))
	var arrival_title := str(chain_spec.get("arrival_vn_title", ""))
	if not next_qid.is_empty() and QuestManager.accept_quest(next_qid):
		QuestManager.begin_deployed_quest()
	if not arrival_sk.is_empty():
		QuestManager.queue_stage_arrival_event(next_qid, arrival_sk, arrival_title)
	GameState.save_characters()
	_last_chained_area_code = next_area
	if defer_scene_transition_in_test:
		GameState.current_area_code = next_area
		return
	GameState.enter_area(next_area)


func _try_trigger_pending_arrival_event() -> bool:
	var qid := str(QuestManager.active_quest.get("id", "")) if QuestManager.has_active_quest() else ""
	var ev := QuestManager.consume_stage_arrival_event(qid)
	if ev.is_empty():
		return false
	var sk := str(ev.get("script", ""))
	if sk.is_empty() or not PSZVNOverlay.has_script(sk):
		return false
	var ev_key := "arrival:%s:%s" % [qid, sk]
	if _fired_stage_events.has(ev_key):
		return false
	_fired_stage_events[ev_key] = true
	if player != null:
		player.controls_enabled = false
	var ov := _ensure_stage_vn_overlay()
	ov.play_script(sk, str(ev.get("title", "")))
	return true


func has_pending_interact() -> bool:
	if player == null:
		return false
	for dnode in _drops:
		if is_instance_valid(dnode) and not bool(dnode.get_meta("in_flight", false)) and player.position.distance_to(dnode.position) < 2.0:
			return true
	if stage_objects != null and (stage_objects.has_nearby_chest(player.position, 2.5) or stage_objects.has_nearby_mspack(player.position, 2.2)):
		return true
	for pinfo in _room_portals:
		var pkind := str(pinfo.get("kind", "door"))
		var nd := pinfo["node"] as Node3D
		var gnd := _get_front_active_gate(pinfo)
		var check_pos := gnd.position if (gnd != null and is_instance_valid(gnd) and not bool(pinfo.get("unlocked", false))) else (nd.position if nd != null else Vector3.ZERO)
		var in_range := _is_player_in_warp_zone(pinfo, true) if pkind == "warp" else (nd != null and is_instance_valid(nd) and player.position.distance_to(check_pos) < 3.0)
		if in_range:
			if bool(pinfo.get("unlocked", false)):
				return true
			if int(pinfo.get("keys_required", 0)) > 0 and _active_enemies.is_empty() and _get_keys_held() > 0:
				return true
	if _portal_unlocked and _exit_portal != null and player.position.distance_to(_exit_portal.position) < 2.8:
		return true
	return false


func _process(delta: float) -> void:
	if _snow_mmi != null and is_instance_valid(_snow_mmi):
		_update_rioh_snow(delta)


func _set_field_bgm_mode(new_mode: String, fade_sec: float = 0.70, sync_phase: bool = true) -> void:
	if bgm_player == null or new_mode == _field_bgm_mode:
		return
	_field_bgm_mode = new_mode
	var target_path := ""
	match new_mode:
		"normal", "battle", "rare":
			target_path = PSZAudioFX.get_stage_bgm(area_code, new_mode)
		"boss":
			var bgm_key := str(area_info.get("boss_id", ""))
			if area_code == "07":
				bgm_key = "boss_mother" if _shrine_boss_stage == 1 else "boss_darkfalz"
			target_path = PSZAudioFX.get_boss_bgm(bgm_key, area_code)
		"clear":
			target_path = PSZAudioFX.BGM_STAGECLEAR
	if not target_path.is_empty():
		PSZAudioFX.switch_bgm(bgm_player, target_path, GameState.bgm_volume, fade_sec, sync_phase)


func _evaluate_field_bgm(delta: float) -> void:
	if bgm_player == null or _field_bgm_mode == "clear" or in_boss_room:
		return
	var vn_open := _stage_vn_overlay != null and is_instance_valid(_stage_vn_overlay) and _stage_vn_overlay.visible
	if vn_open:
		return
	var has_living := false
	var has_rare := (str(_cur_cell.get("role", "")) == "treasure")
	var combat_engaged := false
	for en in _active_enemies:
		if is_instance_valid(en) and en.hp > 0:
			has_living = true
			if en.enemy_id.contains("_rare") or en.enemy_id.begins_with("rappy") or en.enemy_id in ["booma", "jigobooma"]:
				has_rare = true
			if player == null or player.position.distance_to(en.position) <= 22.0:
				combat_engaged = true
	if has_living and has_rare:
		_combat_calm_timer = 0.0
		_set_field_bgm_mode("rare", 0.75, true)
	elif has_living and (combat_engaged or not _portal_unlocked):
		_combat_calm_timer = 0.0
		_set_field_bgm_mode("battle", 0.65, true)
	else:
		_combat_calm_timer += delta
		if _combat_calm_timer >= 0.45:
			_set_field_bgm_mode("normal", 1.05, true)


func _physics_process(delta: float) -> void:
	if player == null:
		return
	_tick_net(delta)
	_evaluate_field_bgm(delta)
	if _active_boss != null and is_instance_valid(_active_boss):
		_boss_bar.value = _active_boss.hp
	elif in_boss_room and not _boss_climax_waves.is_empty():
		var rem_hp := 0
		for en in _active_enemies:
			if is_instance_valid(en):
				rem_hp += maxi(0, en.hp)
		_boss_bar.value = rem_hp
	var t_now := float(Time.get_ticks_msec()) * 0.001
	var portals: Array = []
	for pinfo in _room_portals:
		if pinfo["node"] is Node3D and is_instance_valid(pinfo["node"]):
			portals.append(pinfo["node"])
		var mk = pinfo.get("marker", null)
		if mk is Node3D and is_instance_valid(mk):
			# Exact retail FUN_0209f508 / FUN_020a0474 vertical bob: Y_base + sin(phase) * 0.20m
			(mk as Node3D).position.y = 1.75 + sin(t_now * 3.5) * 0.20
	if portals.is_empty() and _exit_portal != null:
		portals.append(_exit_portal)
	var radar_drops: Array = _drops.duplicate()
	var radar_keys: Array = []
	var radar_traps: Array = []
	if stage_objects != null:
		for tc in stage_objects.treasure_chests:
			if is_instance_valid(tc):
				radar_drops.append(tc)
		for k in stage_objects.keys:
			if is_instance_valid(k):
				radar_keys.append(k)
		radar_traps = stage_objects.get_radar_visible_traps()
	if hud != null and hud.radar != null:
		hud.radar.update_radar(collision, player.position, player.rotation.y, _active_enemies, radar_drops, portals, radar_keys, radar_traps)
	if not player.controls_enabled:
		return
	if player.is_restrained and _active_bear_trap != null and is_instance_valid(_active_bear_trap) and player.restraint_struggle_hits >= 5:
		stage_objects.release_captured_bear_trap(_active_bear_trap, false)
	if _portal_grace_timer > 0.0:
		_portal_grace_timer = maxf(0.0, _portal_grace_timer - delta)
	if _trap_vision_timer > 0.0:
		_trap_vision_timer = maxf(0.0, _trap_vision_timer - delta)
		if _trap_vision_timer <= 0.0:
			_refresh_trap_vision()
	if stage_objects != null:
		var epos_list: Array = []
		for raw_e in _active_enemies:
			var en := raw_e as Node3D
			if en != null and is_instance_valid(en):
				epos_list.append(en.position)
		stage_objects.tick_player_interactions(delta, player.position, epos_list)

	var prompt := ""
	for dnode in _drops.duplicate():
		if not is_instance_valid(dnode):
			_drops.erase(dnode)
			continue
		if bool(dnode.get_meta("in_flight", false)):
			continue
		dnode.rotation.y += 0.06
		if player.position.distance_to(dnode.position) < 1.9:
			var dd: Dictionary = dnode.get_meta("drop_data", {})
			prompt = "[A] (J / F) — Pick up %s" % str(dd.get("label", "Item"))
			break
	if prompt.is_empty() and stage_objects != null and stage_objects.has_nearby_chest(player.position, 2.5):
		prompt = "[A] / Attack — Open Treasure Chest!"
	if prompt.is_empty() and stage_objects != null and stage_objects.has_nearby_mspack(player.position, 2.2):
		prompt = "[A] (J / F) — Read Message Pack"
	if prompt.is_empty():
		for pinfo in _room_portals:
			var pkind := str(pinfo.get("kind", "door"))
			var nd := pinfo["node"] as Node3D
			var gnd := _get_front_active_gate(pinfo)
			var is_unl := bool(pinfo.get("unlocked", false))
			var check_pos := gnd.position if (gnd != null and is_instance_valid(gnd) and not is_unl) else (nd.position if nd != null else Vector3.ZERO)
			var dist := player.position.distance_to(check_pos) if (nd != null and is_instance_valid(nd)) else 999.0
			var in_zone := _is_player_in_warp_zone(pinfo, true) if pkind == "warp" else (dist < 3.0)
			if in_zone:
				if is_unl:
					prompt = "[A] (J / F) — %s" % str(pinfo["unlocked_text"])
					# Smooth walk-through loading zone transition (unlocked doors + Area/Intermission/Boss warps!)
					if _portal_grace_timer <= 0.0:
						if pkind == "door" and nd != null and player.position.distance_to(nd.position) < 1.65:
							_activate_room_portal(pinfo)
							return
						if pkind == "warp" and not bool(pinfo.get("is_telepipe", false)) and _is_player_in_warp_zone(pinfo, false):
							_activate_room_portal(pinfo)
							return
				else:
					var kreq := int(pinfo.get("keys_required", 0))
					var kins := int(pinfo.get("keys_inserted", 0))
					var krem := maxi(0, kreq - kins)
					if kreq > 0:
						if not _active_enemies.is_empty():
							prompt = "Key Gate Locked — Defeat %d hostiles & bring %d Key(s)!" % [_active_enemies.size(), krem]
						elif _get_keys_held() > 0:
							# Auto-insert/unlock when walking right up to the key gate with key(s)!
							if dist < 2.15:
								_try_unlock_key_gate(pinfo)
								return
							prompt = "[A] — Insert Key into %s (%d/%d)" % ["Double Key Gate" if kreq >= 2 else "Key Gate", mini(kreq, kins + _get_keys_held()), kreq]
						else:
							prompt = "%s Locked — Find %d Key(s) (%d/%d held)" % ["Double Key Gate" if kreq >= 2 else "Key Gate", krem, _get_keys_held(), krem]
					else:
						prompt = "Gate Locked — Defeat %d hostiles!" % _active_enemies.size()
				break
	if prompt.is_empty() and _exit_portal != null and player.position.distance_to(_exit_portal.position) < 2.5:
		prompt = "[A] (J / F) — Enter Warp" if _portal_unlocked else "Defeat %d enemies to unlock!" % _active_enemies.size()
	hud.set_interact_prompt(prompt)


func debug_defeat_room_enemies() -> int:
	## Story-testing debug helper (F8 / Backslash): defeats all remaining waves/enemies in the current room cleanly.
	var killed := 0
	var safety := 0
	if _active_boss != null and is_instance_valid(_active_boss) and not _active_boss.falz_bits.is_empty():
		for raw_bit in _active_boss.falz_bits.duplicate():
			var bit := raw_bit as PSZEnemy
			if bit != null and is_instance_valid(bit) and bit.hp > 0:
				bit.apply_damage(999999, Vector3.ZERO)
	while not _active_enemies.is_empty() and safety < 16:
		safety += 1
		for raw_en in _active_enemies.duplicate():
			var en := raw_en as PSZEnemy
			if en != null and is_instance_valid(en) and en.hp > 0:
				en.apply_damage(999999, Vector3.ZERO)
				killed += 1
	PSZAudioFX.play_ui_confirm(self)
	if hud != null and (_stage_vn_overlay == null or not _stage_vn_overlay.visible):
		if killed > 0:
			hud.show_message("[DEBUG] Defeated %d hostile(s) in room!" % killed, 2.2)
		else:
			hud.show_message("[DEBUG] Room already clear!", 1.5)
	return killed


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event is InputEventKey and event.pressed and (event.keycode == KEY_F8 or event.keycode == KEY_BACKSLASH):
		var vn_open := _stage_vn_overlay != null and is_instance_valid(_stage_vn_overlay) and _stage_vn_overlay.visible
		var menu_open := pause_menu != null and is_instance_valid(pause_menu) and pause_menu.visible
		if player != null and player.controls_enabled and not menu_open and not vn_open:
			debug_defeat_room_enemies()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and event.keycode == KEY_TAB:
		if hud != null:
			hud.toggle_progress_panel()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ds_start"):
		_open_pause()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ds_select") and player.controls_enabled:
		if hud != null:
			hud.toggle_radar()
		get_viewport().set_input_as_handled()
		return
	if player.controls_enabled and (event.is_action_pressed("ds_a") or (event is InputEventKey and event.pressed and event.keycode == KEY_ENTER)):
		if not Input.is_action_pressed("ds_r") and has_pending_interact():
			_trigger_interact()
			get_viewport().set_input_as_handled()


func _ensure_stage_vn_overlay() -> PSZVNOverlay:
	if _stage_vn_overlay == null or not is_instance_valid(_stage_vn_overlay):
		_stage_vn_overlay = PSZVNOverlay.new()
		_stage_vn_overlay.name = "StageVNOverlay"
		add_child(_stage_vn_overlay)
		_stage_vn_overlay.finished.connect(_on_stage_vn_finished)
	return _stage_vn_overlay


func _try_trigger_story_event(trigger_name: String) -> bool:
	if not QuestManager.has_active_quest():
		return false
	var qid := str(QuestManager.active_quest.get("id", ""))
	if not STORY_QUEST_EVENTS.has(qid):
		return false
	var qmap: Dictionary = STORY_QUEST_EVENTS[qid]
	if not qmap.has(trigger_name):
		return false
	var ev_key := "%s:%s" % [qid, trigger_name]
	if _fired_stage_events.has(ev_key):
		return false
	var spec: Dictionary = qmap[trigger_name]
	var sk := str(spec.get("script", ""))
	if qid == "quest_0030700" and sk.begins_with("st07h_"):
		var ch := GameState.get_active_character()
		if ch != null and ch.get_race_index(GameState.db) != 0:
			var alt := sk.replace("st07h_", "st07nc_")
			if PSZVNOverlay.has_script(alt):
				sk = alt
	if sk.is_empty() or not PSZVNOverlay.has_script(sk):
		return false
	_fired_stage_events[ev_key] = true
	_pending_event_party = spec.get("set_party", null)
	_pending_event_toast = str(spec.get("toast", ""))
	if player != null:
		player.controls_enabled = false
	var ov := _ensure_stage_vn_overlay()
	ov.play_script(sk, str(spec.get("title", "")))
	return true


func _on_stage_vn_finished(sk: String) -> void:
	_last_stage_vn_script = sk
	if _stage_vn_overlay != null and is_instance_valid(_stage_vn_overlay):
		_last_stage_vn_flags = _stage_vn_overlay.last_script_flags.duplicate()
	if _pending_event_party is Array:
		_story_party_override.clear()
		for pid in (_pending_event_party as Array):
			_story_party_override.append(str(pid))
		_story_party_override_set = true
		_spawn_story_partners()
	_pending_event_party = null
	if not _pending_event_toast.is_empty() and hud != null:
		hud.show_message(_pending_event_toast, 3.5)
	_pending_event_toast = ""
	if not _pending_chain_exit_spec.is_empty():
		var cspec := _pending_chain_exit_spec.duplicate(true)
		_pending_chain_exit_spec.clear()
		_execute_chained_story_exit(cspec)
		return
	if bool(get_meta("_pending_boss_intro", false)):
		set_meta("_pending_boss_intro", false)
		_play_boss_intro_cutscene()
		return
	if player != null:
		player.controls_enabled = true
		_portal_grace_timer = maxf(_portal_grace_timer, 1.2)


func _clear_ozette_boss_storm() -> void:
	# Update sky/ambient environment on Octo Diablo's defeat without recompiling all o0s_zsky alpha shaders synchronously on WebGL 2.0.
	if _stage_env != null:
		_stage_env.background_color = Color(0.58, 0.78, 0.96)
		_stage_env.ambient_light_color = Color(0.95, 0.96, 0.90)


func _play_boss_intro_cutscene() -> void:
	if _active_boss == null or not is_instance_valid(_active_boss):
		set_meta("_boss_intro_active", false)
		if player != null:
			player.controls_enabled = true
		return
	if player != null:
		player.controls_enabled = false
	var boss := _active_boss
	var land_pos := boss.position
	set_meta("_last_boss_intro_id", boss.enemy_id)
	set_meta("_boss_intro_active", true)
	if boss.enemy_id == "boss_octopus":
		boss.start_intro(2.2 if _last_stage_vn_script != "st03h_ev05" else 4.8)
		_play_octo_intro_cutscene(boss)
		return
	PSZAudioFX.play_enemy_sfx(self, boss.enemy_id, "attack")
	var finish_intro := func():
		if is_instance_valid(boss):
			boss.end_intro()
			boss._play_clip("clip_idle", false, 1.0)
		set_meta("_boss_intro_active", false)
		if camera != null and is_instance_valid(camera):
			camera.clear_cutscene_view()
		if player != null and is_instance_valid(player):
			player.controls_enabled = true
			_portal_grace_timer = maxf(_portal_grace_timer, 1.2)
	match boss.enemy_id:
		"boss_dragon":
			boss.start_intro(1.65)
			if hud != null:
				hud.show_message("WARNING: REYBURN — THE VALLEY KING DESCENDS!", 2.4)
			if camera != null:
				camera.set_cutscene_view(land_pos + Vector3(0.0, 5.2, 13.5), land_pos + Vector3(0.0, 2.0, 0.0))
			boss.play_named_clip("z_001_fly", true, 1.0)
			boss.position = land_pos + Vector3(0.0, 0.0, -9.0)
			if boss._model_root != null:
				boss._model_root.position.y = 9.0
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(boss, "position", land_pos, 1.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			if boss._model_root != null:
				tw.tween_property(boss._model_root, "position:y", 0.0, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.chain().tween_callback(func():
				if is_instance_valid(boss):
					boss.play_named_clip("z_001_tht", false, 1.0)
					PSZVFX.spawn_glb_burst(_entities_root, land_pos + Vector3(0.0, 0.5, 0.0), PSZVFX.FX_EXPLOSION, 0.75, 1.6)
					PSZAudioFX.play_enemy_sfx(self, boss.enemy_id, "attack")
				finish_intro.call()
			)
		"boss_robot":
			boss.start_intro(1.65)
			if hud != null:
				hud.show_message("WARNING: CHAOS & MOBIUS — OBLIVION GUARDIANS DEPLOY!", 2.4)
			if camera != null:
				camera.set_cutscene_view(land_pos + Vector3(0.0, 4.8, 12.5), land_pos + Vector3(0.0, 1.6, 0.0))
			boss._play_subactor_anim(boss._chaos_actor, PSZBoss.ROBOT_CHAOS_ANIM, "stt")
			boss._play_subactor_anim(boss._mobius_actor, PSZBoss.ROBOT_MOBIUS_ANIM, "stt")
			PSZVFX.spawn_glb_burst(_entities_root, land_pos + Vector3(-2.1, 0.7, 0.0), PSZBoss.BSEF_GLB, 1.1, 1.3)
			PSZVFX.spawn_glb_burst(_entities_root, land_pos + Vector3(2.1, 0.7, 0.0), PSZBoss.BSEF_GLB, 1.1, 1.3)
			if boss._model_root != null:
				boss._model_root.position.y = 6.5
				var tw := create_tween()
				tw.tween_property(boss._model_root, "position:y", 0.0, 1.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
				tw.tween_interval(0.30)
				tw.tween_callback(finish_intro)
			else:
				var tw := create_tween()
				tw.tween_interval(1.65)
				tw.tween_callback(finish_intro)
		"boss_robot_cmb":
			boss.start_intro(1.65)
			if hud != null:
				hud.show_message("WARNING: HUMILIAS — ARCA GUARDIAN COMBINES!", 2.4)
			if camera != null:
				camera.set_cutscene_view(land_pos + Vector3(0.0, 5.2, 13.0), land_pos + Vector3(0.0, 1.8, 0.0))
			boss.play_named_clip("z003_wat", true, 1.0)
			PSZVFX.spawn_glb_burst(_entities_root, land_pos + Vector3(0.0, 0.5, 0.0), PSZVFX.FX_EXPLOSION, 0.9, 1.8)
			if boss._model_root != null:
				boss._model_root.position.y = 7.0
				var tw := create_tween()
				tw.tween_property(boss._model_root, "position:y", 0.0, 1.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_interval(0.30)
				tw.tween_callback(finish_intro)
			else:
				var tw := create_tween()
				tw.tween_interval(1.65)
				tw.tween_callback(finish_intro)
		"boss_mother":
			boss.start_intro(1.75)
			if hud != null:
				hud.show_message("WARNING: MOTHER TRINITY — GUARDIAN OF THE SHRINE!", 2.4)
			if camera != null:
				camera.set_cutscene_view(land_pos + Vector3(0.0, 5.6, 13.8), land_pos + Vector3(0.0, 2.2, 0.0))
			boss.play_named_clip("z_004_stdup", true, 1.0)
			PSZVFX.spawn_glb_burst(_entities_root, land_pos + Vector3(0.0, 1.0, 0.0), PSZBoss.MOTHER_BR_GLB, 1.1, 1.8)
			if boss._model_root != null:
				boss._model_root.position.y = 6.0
				var tw := create_tween()
				tw.tween_property(boss._model_root, "position:y", 0.0, 1.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				tw.tween_interval(0.30)
				tw.tween_callback(finish_intro)
			else:
				var tw := create_tween()
				tw.tween_interval(1.75)
				tw.tween_callback(finish_intro)
		"boss_darkfalz":
			boss.start_intro(1.85)
			if hud != null:
				hud.show_message("WARNING: DARK FALZ — LIVING DARKNESS AWAKENS!", 2.6)
			if camera != null:
				camera.set_cutscene_view(land_pos + Vector3(0.0, 6.0, 14.5), land_pos + Vector3(0.0, 2.0, 0.0))
			boss.play_named_clip("z_005_up", true, 1.0)
			PSZVFX.spawn_glb_burst(_entities_root, land_pos + Vector3(0.0, 0.6, 0.0), PSZBoss.FALZ_BHOLE_GLB, 1.2, 2.0)
			if boss._model_root != null:
				boss._model_root.position.y = -4.5
				var tw := create_tween()
				tw.tween_property(boss._model_root, "position:y", 0.0, 1.50).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				tw.tween_interval(0.35)
				tw.tween_callback(finish_intro)
			else:
				var tw := create_tween()
				tw.tween_interval(1.85)
				tw.tween_callback(finish_intro)
		_:
			boss.start_intro(1.35)
			if hud != null:
				hud.show_message("WARNING: %s DESCENDS INTO THE ARENA!" % boss.display_name.to_upper(), 2.4)
			if camera != null:
				camera.set_cutscene_view(land_pos + Vector3(0.0, 4.5, 11.5), land_pos + Vector3(0.0, 1.3, 0.0))
			PSZVFX.spawn_glb_burst(_entities_root, land_pos + Vector3(0.0, 0.5, 0.0), PSZVFX.FX_LVUP, 0.9, 1.6)
			var tw := create_tween()
			tw.tween_interval(1.35)
			tw.tween_callback(finish_intro)


func _play_octo_intro_cutscene(boss: PSZBoss) -> void:
	# s02z_na1 Pit Emergence (and 4-beat Sarisa ambush/rescue expansion when following st03h_ev05)
	if boss._model_root != null:
		boss._model_root.position.y = -5.5
	var is_sarisa_ambush := (_last_stage_vn_script == "st03h_ev05")
	if is_sarisa_ambush:
		var sarisa_npc: PSZPartnerNPC = null
		var kai_npc: PSZPartnerNPC = null
		for pnpc in _partners:
			if pnpc == null or not is_instance_valid(pnpc):
				continue
			pnpc.cutscene_controlled = true
			if pnpc.partner_id == "sarisa":
				sarisa_npc = pnpc
			elif pnpc.partner_id == "kai":
				kai_npc = pnpc
		var sarisa_pos := Vector3(0.0, 0.0, 13.0)
		if sarisa_npc != null:
			sarisa_npc.position = sarisa_pos
			sarisa_npc.play_cutscene_anim("city/wait")
		if camera != null:
			camera.set_cutscene_view(sarisa_pos + Vector3(3.6, 2.2, 4.0), sarisa_pos + Vector3(0.0, 1.0, 0.0))
		PSZAudioFX.play_octo_sfx(self, "clows")
		PSZVFX.spawn_glb_burst(_entities_root, sarisa_pos + Vector3(0.0, 0.6, 0.0), PSZVFX.FX_HIT, 0.85, 1.3)
		if hud != null:
			hud.show_message("SARISA SNARED BY OCTO DIABLO'S TENTACLE!", 2.2)

		var rescued_by_player := bool(_last_stage_vn_flags.get(140, 1) == 1)
		var tw := create_tween()
		tw.tween_interval(1.35)
		tw.tween_callback(func():
			if rescued_by_player and player != null and is_instance_valid(player):
				player.position = sarisa_pos + Vector3(-1.15, 0.0, 0.8)
				player.rotation.y = 0.0
				if player.avatar != null:
					player.avatar.trigger_attack_swing(1, true, 1.5)
				PSZVFX.spawn_glb_burst(_entities_root, sarisa_pos + Vector3(0.0, 0.9, 0.0), PSZVFX.FX_EXHIT, 0.55, 1.4)
				if hud != null:
					hud.show_message("I'll save you! You slashed the tentacle free!", 2.2)
			elif kai_npc != null and is_instance_valid(kai_npc):
				kai_npc.position = sarisa_pos + Vector3(1.15, 0.0, 0.8)
				kai_npc.play_cutscene_anim("wpn/atk1")
				PSZVFX.spawn_glb_burst(_entities_root, sarisa_pos + Vector3(0.0, 0.9, 0.0), PSZVFX.FX_EXHIT, 0.55, 1.4)
				if hud != null:
					hud.show_message("Kai leaps in to rescue Sarisa!", 2.2)
		)
		tw.tween_interval(1.45)
		tw.tween_callback(func():
			if is_instance_valid(boss):
				if sarisa_npc != null and is_instance_valid(sarisa_npc) and player != null and is_instance_valid(player):
					sarisa_npc.position = player.position + Vector3(-1.6, 0.0, 1.2)
				if camera != null:
					camera.set_cutscene_view(Vector3(0.0, 6.8, 19.5), Vector3(0.0, 1.6, 0.0))
				PSZAudioFX.play_octo_sfx(self, "appear")
				PSZVFX.spawn_glb_burst(_entities_root, Vector3(0.0, 0.6, 0.0), PSZVFX.FX_EXPLOSION, 1.0, 2.0)
				if boss._model_root != null:
					var rise := create_tween()
					rise.tween_property(boss._model_root, "position:y", 0.0, 1.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				if hud != null:
					hud.show_message("WARNING: OCTO DIABLO EMERGES FROM THE ABYSS!", 2.6)
		)
		tw.tween_interval(2.0)
		tw.tween_callback(func():
			for pnpc in _partners:
				if pnpc != null and is_instance_valid(pnpc):
					pnpc.cutscene_controlled = false
			if is_instance_valid(boss):
				boss.end_intro()
			set_meta("_boss_intro_active", false)
			if camera != null and is_instance_valid(camera):
				camera.clear_cutscene_view()
			if player != null and is_instance_valid(player):
				player.controls_enabled = true
				_portal_grace_timer = maxf(_portal_grace_timer, 1.2)
		)
	else:
		# Free Play / Newman Ch.1 / CAST Ch.2 s02z_na1: 2.2s Abyssal Pit Emergence
		boss.play_named_clip("z_002_wat", true, 1.0)
		if camera != null:
			camera.set_cutscene_view(Vector3(0.0, 6.5, 19.0), Vector3(0.0, 1.4, 0.0))
		PSZAudioFX.play_octo_sfx(self, "appear")
		PSZVFX.spawn_glb_burst(_entities_root, Vector3(0.0, 0.6, 0.0), PSZVFX.FX_EXPLOSION, 1.0, 2.0)
		if hud != null:
			hud.show_message("WARNING: OCTO DIABLO EMERGES FROM THE PIT!", 2.4)
		var tw := create_tween()
		if boss._model_root != null:
			tw.tween_property(boss._model_root, "position:y", 0.0, 1.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.75)
		tw.tween_callback(func():
			if is_instance_valid(boss):
				boss.end_intro()
			set_meta("_boss_intro_active", false)
			if camera != null and is_instance_valid(camera):
				camera.clear_cutscene_view()
			if player != null and is_instance_valid(player):
				player.controls_enabled = true
				_portal_grace_timer = maxf(_portal_grace_timer, 1.2)
		)
