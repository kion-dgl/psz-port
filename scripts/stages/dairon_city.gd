class_name DaironCityStage
extends Control
## Single-Widescreen 1:1 Dairon City Hub (s00e_sa1 Plaza, s00e_sa2 Main Gate & Guild, s00e_sa3 Hall, s00e_sa4 Sewer).
## Authentic 1:1 placements, np_*.glb models, story-state NPC spawns (s00e_sa1_c.rel & s00e_sa2_c.rel),
## and full ZBB Visual Novel Dialog Engine (npc10..npc30 + Chapter 1..7 story cutscenes)!

const WARP_PROP_GLB := "res://assets/objects/o00a/o0c_point.glb"
const CITY_BIRD_GLB := "res://assets/objects/special_e/o0c_bird.glb"
const CITY_COMPASS_GLB := "res://assets/objects/special_c3/o00_compass.glb"
const CITY_COMPASS2_GLB := "res://assets/objects/special_c3/o00_compass2.glb"
const CITY_WARP_IDLE_GLB := "res://assets/objects/special_c3/o0s_warpcb.glb"
const CITY_WARP_NORMAL_GLB := "res://assets/objects/special_c3/o0s_warpcn.glb"
const CITY_WARP_HARD_GLB := "res://assets/objects/special_c3/o0s_warpch.glb"
const CITY_WARP_SHARD_GLB := "res://assets/objects/special_c3/o0s_warpcv.glb"

var shell: PSZDualScreen
var collision: PSZCollision = PSZCollision.new()
var player: PSZPlayer
var camera: PSZCamera
var hud: PSZHUD
var shop_ui: PSZShopUI
var password_ui: PSZPasswordUI
var pause_menu: PSZPauseMenu
var vn_overlay: PSZVNOverlay
var bgm_player: AudioStreamPlayer

var _city_root: Node3D
var _props_root: Node3D
var _interactables: Array = []
var _portal_nodes: Array = []
var _nearest_interactable: Dictionary = {}
var _current_room: String = "s00e_sa1"
var _current_sub: String = "e"
var _current_title: String = "Main Plaza"
var _pending_deploy_zone: String = ""
var _portal_grace_timer: float = 0.0
var _theater_replay_active: bool = false
var _current_bgm_zone: String = ""
var _ui_bgm_override: String = ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	GameState.db.ensure_loaded()
	var ch := GameState.ensure_default_character()
	var st := ch.get_derived_stats(GameState.db)
	ch.current_hp = int(st["max_hp"])
	ch.current_pp = int(st["max_pp"])
	GameState.save_characters()

	shell = PSZDualScreen.new()
	add_child(shell)
	shell.build(true)

	_setup_environment()
	_city_root = Node3D.new()
	shell.top_viewport.add_child(_city_root)
	_props_root = Node3D.new()
	shell.top_viewport.add_child(_props_root)

	player = PSZPlayer.new()
	player.name = "Player"
	shell.top_viewport.add_child(player)
	player.initialize(ch, collision, self)

	camera = PSZCamera.new()
	camera.name = "PSZCamera"
	shell.top_viewport.add_child(camera)
	camera.current = true

	_setup_ui()

	# Returning from a completed field mission spawns right in the Teleporter Room (s00e_sa3), just like retail PSZ!
	if QuestManager.has_completed_quest():
		load_district("s00e_sa3", "e", "Teleporter Room", Vector2(0.0, 5.5), PI)
		hud.show_message("Mission Complete! Head south to Main Gate & report at the Guild Counter!", 4.8)
	else:
		load_district("s00e_sa1", "e", "Main Plaza")

	_current_bgm_zone = _get_district_bgm_zone()
	var will_play_intro := (ch.story_progress <= 0 and not GameState.is_multi_play())
	bgm_player = PSZAudioFX.create_bgm_player(self, PSZAudioFX.get_city_zone_bgm(_current_bgm_zone), GameState.bgm_volume, true, not will_play_intro)

	# Brand-new character (story_progress == 0) in Single Play: start authentic racial Chapter 1 opening!
	# In Multi-Play mode, players jump straight into Dairon City lobby without the Single-Play story intro.
	if will_play_intro:
		var r := ch.get_race_index(GameState.db)
		var intro_key := "st01n_ev00" if r == 1 else ("st01c_ev00" if r == 2 else "st01h_ev00")
		var rlabel := "NEWMAN" if r == 1 else ("CAST" if r == 2 else "HUMAN")
		ch.story_progress = 1000 + r * 100
		ch.story_chapter = 0
		GameState.save_characters()
		_play_vn_scene(intro_key, "CHAPTER 1 (%s)  //  OPENING" % rlabel)
		if vn_overlay == null or not vn_overlay.visible:
			PSZAudioFX.resume_bgm(bgm_player)


func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.66, 0.88)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.90, 1.0)
	env.ambient_light_energy = 1.05
	we.environment = env
	shell.top_viewport.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	sun.light_energy = 1.15
	shell.top_viewport.add_child(sun)


func load_district(room_id: String, sub_dir: String, title: String, custom_spawn: Vector2 = Vector2(9999.0, 9999.0), custom_yaw: float = 9999.0) -> void:
	_current_room = room_id
	_current_sub = sub_dir
	_current_title = title
	for c in _city_root.get_children():
		c.queue_free()
	for c in _props_root.get_children():
		c.queue_free()
	_interactables.clear()
	_portal_nodes.clear()

	collision.load_from_json("res://data/stages/collision/%s.collision.json" % room_id)
	var glb := "res://assets/stages/00/%s/%s.glb" % [sub_dir, room_id]
	var room_inst := PSZAssetLoader.instantiate_model(glb)
	if room_inst != null:
		_city_root.add_child(room_inst)
		PSZModManager.apply_3d_overrides(room_inst, glb)
	PSZStageUVAnimator.attach_to_room(_city_root, room_id)

	var desired_spawn := custom_spawn
	var desired_yaw := custom_yaw
	if desired_spawn.x > 9000.0:
		match room_id:
			"s00e_sa1":
				desired_spawn = Vector2(-7.76, 59.96)  # Exact ROM s00e_sa1_c.rel [13] south plaza entrance facing north
			"s00e_sa2":
				desired_spawn = Vector2(-0.01, 13.26)  # Exact ROM s00e_sa2_c.rel [09] south entrance facing Guild & Teleporter
			"s00e_sa3":
				desired_spawn = Vector2(0.0, 12.8)  # South entrance bridge facing north toward Teleporter Pad & close to exit trigger
			"s00e_sa4":
				desired_spawn = Vector2(0.0, -1.67)  # Sewer floor facing north (-Z) toward both Sewer shops
			_:
				var sc := collision.get_spawn_center() if collision.valid else Vector3.ZERO
				desired_spawn = Vector2(sc.x, sc.z)

	if desired_yaw > 9000.0:
		desired_yaw = 0.0  # Face north (-Z) so fixed city camera sits cleanly on +Z side

	var sp := collision.find_nearest_walkable(desired_spawn) if collision.valid else desired_spawn
	player.position = Vector3(sp.x, 0.0, sp.y)
	player.rotation.y = desired_yaw
	_portal_grace_timer = 0.85

	match room_id:
		"s00e_sa1":
			camera.set_city_fixed_angle(0.0, 5.2, 2.25, 1.45, 44.0)
		"s00e_sa2":
			camera.set_city_fixed_angle(0.0, 5.4, 2.35, 1.50, 44.0)
		"s00e_sa3":
			camera.set_city_fixed_angle(0.0, 5.6, 2.55, 1.45, 44.0)
		"s00e_sa4":
			camera.set_city_fixed_angle(0.0, 4.8, 2.15, 1.35, 44.0)
		_:
			camera.set_city_fixed_angle(0.0, 5.0, 2.25, 1.40, 44.0)
	camera.attach_target(player)
	if room_id in ["s00e_sa2", "s00e_sa3", "s00e_sa4"]:
		_mark_playtest_flag("pt_" + room_id)
	_refresh_header()
	_spawn_district_entities(room_id)
	_current_bgm_zone = ""
	_ui_bgm_override = ""
	_update_city_bgm(0.65)
	_check_district_story_trigger(room_id)


func _mark_playtest_flag(key: String) -> void:
	var ch := GameState.get_active_character()
	if ch == null:
		return
	if int(ch.story_flags.get(key, 0)) == 0:
		ch.story_flags[key] = 1
		GameState.save_characters()


func _check_district_story_trigger(room_id: String) -> void:
	if GameState.is_multi_play() or room_id != "s00e_sa2" or vn_overlay == null or vn_overlay.visible:
		return
	var ch := GameState.get_active_character()
	if ch == null:
		return
	var prog := ch.get_effective_progress(GameState.db)
	match prog:
		1001:
			_play_vn_scene("st01h_ev01", "CHAPTER 1 (HUMAN)  //  HUNTERS' GUILD")
		1101:
			_play_vn_scene("st01n_ev01", "CHAPTER 1 (NEWMAN)  //  HUNTERS' GUILD")
		1201:
			_play_vn_scene("st01c_ev01", "CHAPTER 1 (CAST)  //  HUNTERS' GUILD")


func _refresh_header() -> void:
	if hud == null:
		return
	var ch := GameState.get_active_character()
	var chap := clampi(ch.get_effective_progress(GameState.db) / 1000, 1, 8) if ch != null else 1
	var mode_tag := "[MULTI-PLAY]" if GameState.is_multi_play() else "[CH.%d]" % chap
	hud.set_area_header("DAIRON: %s  %s" % [_current_title.to_upper(), mode_tag])


func _refresh_district_npcs() -> void:
	for c in _props_root.get_children():
		c.queue_free()
	_interactables.clear()
	_portal_nodes.clear()
	_refresh_header()
	_spawn_district_entities(_current_room)


func _spawn_district_entities(room_id: String) -> void:
	var ch := GameState.get_active_character()
	var prog := ch.get_effective_progress(GameState.db) if ch != null else 1000
	var chap := clampi(prog / 1000, 1, 8)

	var points: Array = []
	match room_id:
		"s00e_sa1":
			# Exact 1:1 placements, yaw angles, np_*.glb models & npcXX.zbb links from set/00/e/sa1/s00e_sa1_c.rel!
			points = [
				{"id": "goto_sa2", "label": "North Gate -> Guild & Teleporter", "pos": Vector3(-0.2, 0.0, 12.6), "yaw": 0.0, "color": Color(0.25, 0.92, 1.0), "npc_mdl": "", "anim": "", "clamp": true, "range": 3.2, "auto_walk": true},
				{"id": "weapon_shop", "label": "Weapon & Armor Shop", "pos": Vector3(-5.78, 0.0, 20.18), "yaw": deg_to_rad(25.0), "color": Color(1.0, 0.65, 0.25), "npc_mdl": "res://assets/objects/special_c1/np_002_00_0.glb", "anim": "res://data/animations/npcs/np_002_00.tres", "clamp": false, "range": 4.2},
				{"id": "item_shop", "label": "Item Shop", "pos": Vector3(-11.72, 0.0, 30.16), "yaw": deg_to_rad(52.9), "color": Color(1.0, 0.92, 0.35), "npc_mdl": "res://assets/objects/special_c1/np_003_00_0.glb", "anim": "res://data/animations/npcs/np_003_00.tres", "clamp": false, "range": 4.2},
				{"id": "custom_shop", "label": "Custom Shop", "pos": Vector3(6.71, 0.0, 24.81), "yaw": deg_to_rad(315.3), "color": Color(0.95, 0.48, 1.0), "npc_mdl": "res://assets/objects/special_c1/np_004_00_0.glb", "anim": "res://data/animations/npcs/np_004_00.tres", "clamp": false, "range": 4.2},
				# Exact s00e_sa1_c.rel town citizens linked to their ROM .zbb scripts (npc10, npc11, npc12, npc13)!
				{"id": "vn_npc10", "label": "Ohyo", "pos": Vector3(-3.49, 0.0, 45.14), "yaw": deg_to_rad(40.0), "color": Color(0.85, 0.92, 1.0), "npc_mdl": "res://assets/objects/special_c1/np_005_00_0.glb", "anim": "res://data/animations/npcs/np_005_00.tres", "clamp": false, "range": 3.2},
				{"id": "vn_npc12", "label": "Millio", "pos": Vector3(-13.53, 0.0, 53.61), "yaw": deg_to_rad(45.1), "color": Color(0.95, 0.9, 0.75), "npc_mdl": "res://assets/objects/special_c1/np_006_00_0.glb", "anim": "res://data/animations/npcs/np_006_00.tres", "clamp": false, "range": 3.2},
				{"id": "vn_npc13", "label": "Cyan", "pos": Vector3(-10.94, 0.0, 52.61), "yaw": deg_to_rad(346.4), "color": Color(1.0, 0.8, 0.92), "npc_mdl": "res://assets/objects/special_c1/np_007_00_0.glb", "anim": "res://data/animations/npcs/np_007_00.tres", "clamp": false, "range": 3.2},
				{"id": "vn_npc11", "label": "Natsume", "pos": Vector3(4.36, 0.0, 49.61), "yaw": deg_to_rad(312.5), "color": Color(1.0, 0.78, 0.88), "npc_mdl": "res://assets/objects/special_c1/np_010_00_0.glb", "anim": "res://data/animations/npcs/np_010_00.tres", "clamp": false, "range": 3.2},
				# Ambient Plaza Cats
				{"id": "npc_cat1", "label": "Stray Cat", "pos": Vector3(-7.58, 1.13, 48.97), "yaw": deg_to_rad(45.7), "color": Color(0.9, 0.85, 0.7), "npc_mdl": "res://assets/objects/special_c1/np_008_00_0.glb", "anim": "res://data/animations/npcs/np_008_00.tres", "clamp": false, "range": 2.4},
				{"id": "npc_cat2", "label": "Shop Cat", "pos": Vector3(-11.06, 1.19, 24.91), "yaw": deg_to_rad(7.8), "color": Color(0.9, 0.85, 0.7), "npc_mdl": "res://assets/objects/special_c1/np_008_02_0.glb", "anim": "res://data/animations/npcs/np_008_02.tres", "clamp": false, "range": 2.4},
			]
			# 1:1 ROM Sewer Manhole trigger (FUN_020a1a10 -> FUN_02078a3c -> Story Flag 52):
			# Hidden/uninteractable until Nicolas gives his manhole tip in st04s_ev00 (Ch.4 Mayor's Office briefing).
			if QuestManager.is_sewer_unlocked(ch):
				points.append({"id": "goto_sa4", "label": "Sewer Entrance (Manhole)", "pos": Vector3(-13.52, 0.0, 57.33), "yaw": 0.0, "color": Color(0.4, 1.0, 0.78), "npc_mdl": "", "anim": "", "clamp": false, "range": 3.4, "hide_waypoint": true})
			# Retail DS verified (py-desmume Human/CAST/Newman Chapter 1):
			# Main Plaza (s00e_sa1) contains only Dairon townspeople & shopkeepers in Ch.1 (Kai/Sarisa wait ahead in Main Gate story events).
			# Story Partners ONLY spawn once their canonical story milestone allows them in town (e.g., Ogi ONLY after Ch.4 Paru rebuilds his body!).
			if QuestManager.is_sarisa_in_city(ch):
				points.append({"id": "partner_sarisa", "label": "Sarisa (Story Partner)", "pos": Vector3(1.8, 0.0, 35.5), "yaw": deg_to_rad(335.0), "color": Color(1.0, 0.72, 0.88), "npc_mdl": "res://assets/players/pc_a00_000.glb", "anim": "res://data/animations/player/city_w.tres", "clamp": true, "range": 3.2})
			if QuestManager.is_ogi_in_city(ch):
				points.append({"id": "partner_ogi", "label": "Ogi (Story Partner)", "pos": Vector3(-2.6, 0.0, 36.2), "yaw": deg_to_rad(25.0), "color": Color(0.55, 0.88, 1.0), "npc_mdl": "res://assets/players/pc_a02_000.glb", "anim": "res://data/animations/player/city_m.tres", "clamp": true, "range": 3.2})
			# Authentic s00e_sa1.set.json tid=0x2d ambient soaring birds (o0c_bird.glb)!
			var bps := PSZAssetLoader.load_model_packed(CITY_BIRD_GLB)
			if bps != null:
				var bird_positions := [Vector3(-31.64, 10.68, 22.48), Vector3(-32.79, 7.53, 43.77)]
				for bi in range(bird_positions.size()):
					var bn := Node3D.new()
					bn.name = "CityBird_%d" % bi
					bn.position = bird_positions[bi]
					var binst := bps.instantiate()
					bn.add_child(binst)
					PSZModManager.apply_3d_overrides(binst, CITY_BIRD_GLB)
						_props_root.add_child(bn)

		"s00e_sa2":
			# Exact 1:1 placements & story progress gates from set/00/e/sa2/s00e_sa2_c.rel!
			#   Straight North corridor (0.0, -17.5): North Gate -> Teleporter Room (s00e_sa3)!
			#   Northeast corridor (13.6, -13.6 -> 0x09 @ 15.15,-15.18, extra=20): Mayor's Office (npc20.zbb)!
			#   Northwest counters: Personnel Counter (-10.46, -7.89) & Guild Quest Counter (-7.92, -10.46)!
			var guild_lbl := "* Guild Counter (REPORT READY!)" if QuestManager.has_completed_quest() else "Guild Quest Counter"
			var sa3_lbl := ("North Gate -> Teleporter Room (%s)" % str(QuestManager.active_quest.get("title", ""))) if QuestManager.has_accepted_quest() else "North Gate -> Teleporter Room"
			var pending_briefing := QuestManager.get_pending_mayor_briefing(ch)
			var mayor_story := (not GameState.is_multi_play()) and (not pending_briefing.is_empty())
			var mayor_lbl := "* Mayor's Office (STORY BRIEFING!)" if mayor_story else "Mayor's Office"
			points = [
				# Straight ahead up the North corridor: Teleporter Room (s00e_sa3)!
				{"id": "goto_sa3", "label": sa3_lbl, "pos": Vector3(0.0, 0.0, -17.5), "yaw": 0.0, "color": Color(1.0, 0.88, 0.25) if QuestManager.has_accepted_quest() else Color(0.25, 0.92, 1.0), "npc_mdl": "", "anim": "", "clamp": true, "range": 3.4, "auto_walk": true},
				{"id": "joint_trunk", "label": "Personnel Counter (Trunk / Joint Trunk)", "pos": Vector3(-10.46, 0.0, -7.89), "yaw": deg_to_rad(44.5), "color": Color(0.55, 0.95, 1.0), "npc_mdl": "res://assets/objects/special_c2/np_000_00_0.glb", "anim": "res://data/animations/npcs/np_000_00.tres", "clamp": false, "range": 4.2},
				{"id": "quest_counter", "label": guild_lbl, "pos": Vector3(-7.92, 0.0, -10.46), "yaw": deg_to_rad(44.7), "color": Color(1.0, 0.88, 0.25) if QuestManager.has_completed_quest() else Color(0.35, 1.0, 0.62), "npc_mdl": "res://assets/objects/special_c2/np_001_00_0.glb", "anim": "res://data/animations/npcs/np_001_00.tres", "clamp": false, "range": 4.2},
				# Exact ROM type=0x09 door @ (15.15, -15.18) with extra=20 -> Mayor Dairon's Office (npc20.zbb)!
				{"id": "vn_npc20", "label": mayor_lbl, "pos": Vector3(13.6, 0.0, -13.6), "yaw": 0.0, "color": Color(1.0, 0.92, 0.25) if mayor_story else Color(1.0, 0.78, 0.35), "npc_mdl": "", "anim": "", "clamp": true, "range": 3.8},
				# Exact s00e_sa2_c.rel NPCs: Gray (extra=22 -> npc22.zbb) & Lindow (extra=21 -> npc21.zbb)
				{"id": "vn_npc22", "label": "Gray (Guild Guide)", "pos": Vector3(-6.89, 0.0, 4.36), "yaw": deg_to_rad(62.1), "color": Color(0.85, 0.92, 1.0), "npc_mdl": "res://assets/objects/special_c2/np_009_00_0.glb", "anim": "res://data/animations/npcs/np_009_00.tres", "clamp": false, "range": 3.2},
				{"id": "vn_npc21", "label": "Lindow (City Lore)", "pos": Vector3(4.68, 0.0, -9.24), "yaw": deg_to_rad(315.0), "color": Color(1.0, 0.78, 0.90), "npc_mdl": "res://assets/objects/special_c2/np_012_00_0.glb", "anim": "res://data/animations/npcs/np_012_00.tres", "clamp": false, "range": 3.2},
				{"id": "goto_sa1_north", "label": "South Gate -> Return to Plaza", "pos": Vector3(0.0, 0.0, 17.2), "yaw": 0.0, "color": Color(0.4, 1.0, 0.8), "npc_mdl": "", "anim": "", "clamp": true, "range": 3.2, "auto_walk": true},
			]
			# 1:1 ROM Story-State Spawn Rule from s00e_sa2_c.rel [01]: extra=(23, 8000) -> Ana ONLY appears after clearing Story (Ch.8 / prog >= 8000)!
			if QuestManager.is_ana_in_city(ch):
				points.append({"id": "vn_npc23", "label": "Ana", "pos": Vector3(9.10, 0.0, 0.87), "yaw": 0.0, "color": Color(0.95, 0.82, 1.0), "npc_mdl": "res://assets/objects/special_c2/np_013_00_0.glb", "anim": "res://data/animations/npcs/np_013_00.tres", "clamp": false, "range": 3.2})

		"s00e_sa3":
			# Exact 1:1 Teleporter Room (set/00/e/sa3/s00e_sa3_c.rel):
			#   Center (0.0, 0.0, 0.0): Planetary Teleporter Pad! Stepping on it launches your accepted quest immediately!
			#   South corridor (0.0, 0.0, 14.5): Return to Main Gate & Hunters' Guild (s00e_sa2)!
			var pad_lbl := "Planetary Teleporter (Visit Guild Counter or Free Warp)"
			var pad_col := Color(0.35, 0.90, 1.0)
			if QuestManager.has_accepted_quest():
				var aq := QuestManager.active_quest
				var zname := str(GameState.db.get_area(str(aq.get("zone_code", "01"))).get("name", "Field"))
				pad_lbl = "TELEPORT TO %s - %s" % [zname.to_upper(), str(aq.get("title", "Mission"))]
				pad_col = Color(1.0, 0.90, 0.28)
			elif QuestManager.has_completed_quest():
				pad_lbl = "Teleporter Pad (Report Completed Quest at Guild Counter!)"
				pad_col = Color(0.65, 0.95, 0.72)
			points = [
				{"id": "teleporter_pad", "label": pad_lbl, "pos": Vector3(0.0, 0.0, 0.0), "yaw": 0.0, "color": pad_col, "npc_mdl": "", "anim": "", "clamp": true, "range": 4.2, "auto_walk": false},
				{"id": "goto_sa2_from_sa3", "label": "South Gate -> Main Gate & Guild", "pos": Vector3(0.0, 0.0, 16.2), "yaw": 0.0, "color": Color(0.4, 1.0, 0.8), "npc_mdl": "", "anim": "", "clamp": true, "range": 3.2, "auto_walk": true},
			]

		"s00e_sa4":
			# Exact 1:1 Underground Sewer placements & shop IDs from ROM set/00/e/sa4/s00e_sa4_c.rel:
			#   [0]+[4] (-6.31, 0, -4.98) shop_id=5, np_018_00_0.glb -> Photon Collector ("Photon Drop trade")
			#   [1]+[3] ( 8.45, 0, -4.45) shop_id=6, np_017_00_0.glb -> Weapon Collector ("Enemy drop synthesis")
			#   [5]     (10.85, 0, -0.32) shop_id=9                  -> Password Machine (east wall vending machine)
			#   [6]     (-10.98, 1.12, -3.17) np_008_01_0.glb        -> Sewer Cat
			#   [2]     ( 0.00, 0, -3.71) tid=36                     -> Exit Ladder back to Main Plaza (s00e_sa1)
			points = [
				{"id": "photon_collector", "label": "Photon Collector", "pos": Vector3(-6.31, 0.0, -4.98), "yaw": 0.0, "color": Color(0.95, 0.48, 1.0), "npc_mdl": "res://assets/objects/special_c4/np_018_00_0.glb", "anim": "res://data/animations/npcs/np_018_00.tres", "clamp": false, "range": 4.2},
				{"id": "enemy_collector", "label": "Weapon Collector", "pos": Vector3(8.45, 0.0, -4.45), "yaw": 0.0, "color": Color(1.0, 0.65, 0.25), "npc_mdl": "res://assets/objects/special_c4/np_017_00_0.glb", "anim": "res://data/animations/npcs/np_017_00.tres", "clamp": false, "range": 4.2},
				{"id": "password_machine", "label": "Password Machine", "pos": Vector3(10.85, 0.0, -0.32), "yaw": 0.0, "color": Color(0.45, 0.90, 1.0), "npc_mdl": "", "anim": "", "clamp": false, "range": 3.4, "hide_waypoint": true},
				{"id": "npc_cat1", "label": "Sewer Cat", "pos": Vector3(-10.98, 1.12, -3.17), "yaw": deg_to_rad(51.9), "color": Color(0.9, 0.85, 0.7), "npc_mdl": "res://assets/objects/special_c4/np_008_01_0.glb", "anim": "res://data/animations/npcs/np_008_01.tres", "clamp": false, "range": 2.6},
				{"id": "goto_sa1_sewer", "label": "Exit Ladder -> Main Plaza", "pos": Vector3(0.0, 0.0, -3.71), "yaw": 0.0, "color": Color(0.4, 1.0, 0.8), "npc_mdl": "", "anim": "", "clamp": false, "range": 3.4, "hide_waypoint": true},
			]
		_:
			var ctr := collision.get_spawn_center() if collision.valid else Vector3.ZERO
			points = [
				{"id": "vn_npc30" if room_id == "s00a_nr1" else "vn_npc20", "label": "Naura's Bakery Sisters" if room_id == "s00a_nr1" else "Mayor Dairon", "pos": Vector3(ctr.x, 0.0, ctr.z - 2.0), "yaw": 0.0, "color": Color(1.0, 0.85, 0.4), "npc_mdl": "res://assets/objects/special_c1/np_003_00_0.glb", "anim": "res://data/animations/npcs/np_003_00.tres", "clamp": true, "range": 3.4},
				{"id": "goto_sa1_north", "label": "Return to Dairon City Plaza", "pos": Vector3(ctr.x, 0.0, ctr.z + 3.0), "yaw": 0.0, "color": Color(0.4, 1.0, 0.8), "npc_mdl": "", "anim": "", "clamp": true, "range": 3.2},
			]

	for pt in points:
		var node := Node3D.new()
		var raw_pos: Vector3 = pt["pos"]
		if bool(pt.get("clamp", false)) and collision.valid:
			var wp := collision.find_nearest_walkable(Vector2(raw_pos.x, raw_pos.z))
			node.position = Vector3(wp.x, raw_pos.y, wp.y)
		else:
			node.position = raw_pos
		node.rotation.y = float(pt.get("yaw", 0.0))
		var mpath := str(pt.get("npc_mdl", ""))
		if str(pt.get("id", "")) == "teleporter_pad":
			# Authentic 1:1 Retail Planetary Teleporter (special_c3):
			#   Always show compass floor ring (o00_compass + o00_compass2 with 1_wave UV scroll -0.2082/s).
			#   ONLY activate the difficulty-colored warp beam (o0s_warpcn Normal, o0s_warpch Hard, o0s_warpcv Super Hard)
			#   once the player has accepted a quest from the Guild Counter!
			for base_glb in [CITY_COMPASS_GLB, CITY_COMPASS2_GLB]:
				var cinst := PSZAssetLoader.instantiate_model(base_glb)
				if cinst != null:
					node.add_child(cinst)
					PSZModManager.apply_3d_overrides(cinst, base_glb)
			if QuestManager.has_accepted_quest():
				var beam_glb := CITY_WARP_NORMAL_GLB
				match GameState.selected_difficulty:
					"HARD": beam_glb = CITY_WARP_HARD_GLB
					"SUPER HARD": beam_glb = CITY_WARP_SHARD_GLB
					_: beam_glb = CITY_WARP_NORMAL_GLB
				var winst := PSZAssetLoader.instantiate_model(beam_glb)
				if winst != null:
					winst.name = "CityTeleporterBeam"
					node.add_child(winst)
					PSZModManager.apply_3d_overrides(winst, beam_glb)
				PSZStageUVAnimator.attach_custom(node, {
					"1_wave": {"trans_t": {"linear": [0.0, -0.2082]}},
					"mark2": {"trans_s": {"linear": [0.0, -1.7144]}},
				}, 2161.0, 30.0, "city_teleporter")
			else:
				PSZStageUVAnimator.attach_custom(node, {
					"1_wave": {"trans_t": {"linear": [0.0, -0.2082]}},
				}, 2161.0, 30.0, "city_teleporter_idle")
		elif not mpath.is_empty():
			var inst := PSZAssetLoader.instantiate_model(mpath)
			if inst != null:
				node.add_child(inst)
				PSZModManager.apply_3d_overrides(inst, mpath)
				_play_npc_anim(inst, str(pt.get("anim", "")))
		elif not bool(pt.get("auto_walk", false)) and not bool(pt.get("hide_waypoint", false)):
			var wp_inst := PSZAssetLoader.instantiate_model(WARP_PROP_GLB)
			if wp_inst != null:
				node.add_child(wp_inst)
				PSZModManager.apply_3d_overrides(wp_inst, WARP_PROP_GLB)
		if not bool(pt.get("auto_walk", false)) and not bool(pt.get("hide_waypoint", false)):
			var lbl := Label3D.new()
			lbl.text = str(pt["label"])
			lbl.position = Vector3(0.0, 2.25 if not mpath.is_empty() else 1.5, 0.0)
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.font_size = 20
			lbl.modulate = pt["color"]
			node.add_child(lbl)
		_props_root.add_child(node)
		pt["node"] = node
		_interactables.append(pt)
		_portal_nodes.append(node)


func _play_npc_anim(inst: Node, lib_path: String) -> void:
	if lib_path.is_empty():
		return
	var skel := _find_skel(inst)
	if skel == null or skel.get_parent() == null:
		return
	var lib := PSZAssetLoader.load_animation_library(lib_path)
	if lib == null or lib.get_animation_list().is_empty():
		return
	var ap := AnimationPlayer.new()
	skel.get_parent().add_child(ap)
	ap.add_animation_library("npc", lib)
	if lib.has_animation("wait"):
		ap.play("npc/wait")
	else:
		ap.play("npc/" + str(lib.get_animation_list()[0]))


func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f := _find_skel(c)
		if f != null:
			return f
	return null


func _setup_ui() -> void:
	hud = PSZHUD.new()
	add_child(hud)
	hud.mount(shell)
	hud.update_player(player)
	player.stats_changed.connect(func(): hud.update_player(player))
	player.status_message.connect(func(m: String): hud.show_message(m))
	hud.interact_button_pressed.connect(_trigger_interact)
	hud.menu_button_pressed.connect(_open_pause)
	hud.palette_action_pressed.connect(_on_palette_action)

	shop_ui = PSZShopUI.new()
	shell.bottom_root.add_child(shop_ui)
	shop_ui.city_district_requested.connect(func(rid: String, sub: String, ttl: String):
		load_district(rid, sub, ttl)
	)
	shop_ui.quest_deploy_requested.connect(_on_quest_deploy_requested)
	shop_ui.vn_event_requested.connect(func(sk: String, ttl: String):
		_play_vn_scene(sk, ttl)
	)
	shop_ui.theater_event_requested.connect(_play_theater_scene)
	shop_ui.closed.connect(func():
		_ui_bgm_override = ""
		if vn_overlay == null or not vn_overlay.visible:
			player.controls_enabled = true
			_update_city_bgm(0.65)
		hud.update_player(player)
		_refresh_district_npcs()
	)

	pause_menu = PSZPauseMenu.new()
	shell.bottom_root.add_child(pause_menu)
	pause_menu.closed.connect(func():
		player.controls_enabled = true
		hud.update_player(player)
	)

	password_ui = PSZPasswordUI.new()
	shell.bottom_root.add_child(password_ui)
	password_ui.closed.connect(func():
		player.controls_enabled = true
		hud.update_player(player)
	)

	vn_overlay = PSZVNOverlay.new()
	shell.bottom_root.add_child(vn_overlay)
	vn_overlay.finished.connect(_on_vn_finished)

	if not QuestManager.quest_accepted.is_connected(_on_quest_accepted):
		QuestManager.quest_accepted.connect(_on_quest_accepted)
	if not QuestManager.quest_reported.is_connected(_on_quest_reported):
		QuestManager.quest_reported.connect(_on_quest_reported)


func _exit_tree() -> void:
	if QuestManager != null and QuestManager.quest_accepted.is_connected(_on_quest_accepted):
		QuestManager.quest_accepted.disconnect(_on_quest_accepted)
	if QuestManager != null and QuestManager.quest_reported.is_connected(_on_quest_reported):
		QuestManager.quest_reported.disconnect(_on_quest_reported)


func _on_quest_accepted(q: Dictionary) -> void:
	if hud != null:
		hud.show_message("Accepted '%s'! Walk north into the Teleporter Room (s00e_sa3) to deploy!" % str(q.get("title", "Quest")), 4.2)
	_refresh_district_npcs()


func _on_quest_reported(q: Dictionary, reward_meseta: int, reward_exp: int) -> void:
	if hud != null:
		hud.show_message("Quest Complete: %s! (+%d Meseta, +%d EXP)" % [str(q.get("title", "Quest")), reward_meseta, reward_exp], 4.8)
		hud.update_player(player)
	_refresh_district_npcs()


func _play_vn_scene(script_key: String, title: String = "") -> void:
	_theater_replay_active = false
	player.controls_enabled = false
	if not vn_overlay.play_script(script_key, title):
		player.controls_enabled = true


func _play_theater_scene(script_key: String, title: String = "", initial_regs: Dictionary = {}) -> void:
	_theater_replay_active = true
	player.controls_enabled = false
	if not vn_overlay.play_script(script_key, title, true, initial_regs):
		_theater_replay_active = false
		player.controls_enabled = true


func _on_vn_finished(sk: String) -> void:
	if _theater_replay_active:
		_theater_replay_active = false
		_ui_bgm_override = ""
		player.controls_enabled = true
		hud.update_player(player)
		_update_city_bgm(0.65)
		if bgm_player != null and not bgm_player.playing and PSZAudioFX.get_pause_count(bgm_player) == 0:
			PSZAudioFX.resume_bgm(bgm_player)
		return
	# Chain 2-part Mayor Dairon briefing scenes seamlessly so the next Story Quest unlocks cleanly!
	var ch := GameState.get_active_character()
	if ch != null:
		var prog := ch.get_effective_progress(GameState.db)
		if sk == "st01h_ev02" and prog == 1003 and PSZVNOverlay.has_script("st01h_ev03"):
			_play_vn_scene("st01h_ev03", "CHAPTER 1 (HUMAN)  //  BRIEFING")
			return
		elif sk == "st02h_ev02" and prog == 2003 and PSZVNOverlay.has_script("st02h_ev03"):
			_play_vn_scene("st02h_ev03", "CHAPTER 2 (HUMAN)  //  BRIEFING")
			return
		elif sk == "st02n_ev02" and prog == 2103 and PSZVNOverlay.has_script("st02n_ev03"):
			_play_vn_scene("st02n_ev03", "CHAPTER 2 (NEWMAN)  //  BRIEFING")
			return
		elif sk == "st02c_ev02" and prog == 2203 and PSZVNOverlay.has_script("st02c_ev03"):
			_play_vn_scene("st02c_ev03", "CHAPTER 2 (CAST)  //  BRIEFING")
			return
		elif sk == "st03h_ev01" and prog == 3002 and PSZVNOverlay.has_script("st03h_ev02"):
			_play_vn_scene("st03h_ev02", "CHAPTER 3 (HUMAN)  //  BRIEFING")
			return
		elif sk == "st03n_ev01" and prog == 3102 and PSZVNOverlay.has_script("st03n_ev02"):
			_play_vn_scene("st03n_ev02", "CHAPTER 3 (NEWMAN)  //  BRIEFING")
			return
		elif sk == "st03c_ev00" and prog == 3201 and PSZVNOverlay.has_script("st03c_ev01"):
			_play_vn_scene("st03c_ev01", "CHAPTER 3 (CAST)  //  BRIEFING")
			return

	if not _pending_deploy_zone.is_empty():
		var zc := _pending_deploy_zone
		_pending_deploy_zone = ""
		QuestManager.begin_deployed_quest()
		GameState.enter_area(zc)
		return
	_ui_bgm_override = ""
	player.controls_enabled = true
	hud.update_player(player)
	_refresh_district_npcs()
	_update_city_bgm(0.65)
	if bgm_player != null and not bgm_player.playing and PSZAudioFX.get_pause_count(bgm_player) == 0:
		PSZAudioFX.resume_bgm(bgm_player)
	if sk == "st04s_ev00" and hud != null and QuestManager.is_sewer_unlocked(ch):
		hud.show_message("Nicolas's Tip: Underground Sewer unlocked! Check the manhole in SW Main Plaza!", 5.2)


func _on_quest_deploy_requested(quest: Dictionary) -> void:
	var qid := str(quest.get("id", ""))
	var zc := str(quest.get("zone_code", "01"))
	var intro_ev := str(quest.get("intro_event", ""))
	var ch := GameState.get_active_character()
	if qid == "quest_0030700" and intro_ev.begins_with("st07h_") and ch != null and ch.get_race_index(GameState.db) != 0:
		var alt := intro_ev.replace("st07h_", "st07nc_")
		if PSZVNOverlay.has_script(alt):
			intro_ev = alt
	var prog := ch.get_effective_progress(GameState.db) if ch != null else 0
	if qid == "quest_0030600" and prog >= 6001:
		intro_ev = ""
	elif qid == "quest_0030700":
		var is_human := (ch == null or ch.get_race_index(GameState.db) == 0)
		if prog >= (7002 if is_human else 7102):
			intro_ev = ""
	if not intro_ev.is_empty() and PSZVNOverlay.has_script(intro_ev):
		_pending_deploy_zone = zc
		_play_vn_scene(intro_ev, "MISSION BRIEFING  //  %s" % str(quest.get("title", "")).to_upper())
	else:
		QuestManager.begin_deployed_quest()
		GameState.enter_area(zc)


func _on_palette_action(aid: String) -> void:
	if not player.controls_enabled:
		return
	player.execute_palette_action(aid, true)


func _open_pause() -> void:
	if vn_overlay != null and vn_overlay.visible:
		return
	if password_ui != null and password_ui.visible:
		password_ui.close_machine()
	elif shop_ui.visible:
		shop_ui.close_menu()
	elif pause_menu.visible:
		pause_menu.close_menu()
	else:
		player.controls_enabled = false
		pause_menu.open_menu(player)


func _trigger_interact() -> void:
	if not player.controls_enabled or _nearest_interactable.is_empty():
		return
	var iid := str(_nearest_interactable["id"])
	if iid == "goto_sa2":
		load_district("s00e_sa2", "e", "Main Gate & Guild", Vector2(-0.01, 13.26), 0.0)
		return
	elif iid == "goto_sa3":
		load_district("s00e_sa3", "e", "Teleporter Room", Vector2(0.0, 12.8), 0.0)
		return
	elif iid == "goto_sa2_from_sa3":
		load_district("s00e_sa2", "e", "Main Gate & Guild", Vector2(0.0, -13.2), PI)
		return
	elif iid == "goto_sa4":
		if not QuestManager.is_sewer_unlocked(GameState.get_active_character()):
			return
		load_district("s00e_sa4", "e", "Underground Sewer", Vector2(0.0, -1.67), 0.0)
		return
	elif iid == "goto_sa1_north":
		load_district("s00e_sa1", "e", "Main Plaza", Vector2(-0.2, 16.0), PI)
		return
	elif iid == "goto_sa1_sewer":
		load_district("s00e_sa1", "e", "Main Plaza", Vector2(-12.0, 56.5), 0.0)
		return
	elif iid == "teleporter_pad":
		PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_COUNTER, -7.0)
		# Retail 1:1 PSZ flow: interacting with the Planetary Teleporter opens the Teleporter Menu
		# (showing only the active quest DEPLOY when a quest is accepted, or Free Play areas when none is selected).
		_ui_bgm_override = "teleporter"
		_update_city_bgm(0.50)
		player.controls_enabled = false
		shop_ui.open_warp_gate()
		return

	if iid.begins_with("vn_"):
		PSZAudioFX.play_ui_confirm(self)
		var npc_key := iid.substr(3)
		_mark_playtest_flag("pt_" + npc_key)
		if npc_key == "npc20":
			_ui_bgm_override = "mayors_office"
			_update_city_bgm(0.45)
			if not GameState.is_multi_play():
				var pb := QuestManager.get_pending_mayor_briefing(GameState.get_active_character())
				if not pb.is_empty():
					var bsk := str(pb.get("script", "npc20"))
					if PSZVNOverlay.has_script(bsk):
						_play_vn_scene(bsk, "CHAPTER %d  //  MAYOR DAIRON'S OFFICE" % int(pb.get("chapter", 1)))
						return
		_play_vn_scene(npc_key)
		return

	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_COUNTER, -8.0)
	player.controls_enabled = false
	var ch := GameState.get_active_character()
	var nm := ch.char_name if ch != null else "Hunter"
	match iid:
		"warp_gate":
			_ui_bgm_override = "teleporter"
			_update_city_bgm(0.50)
			shop_ui.open_warp_gate()
		"quest_counter":
			_ui_bgm_override = "guild_counter"
			_update_city_bgm(0.50)
			shop_ui.open_quest_counter()
		"weapon_shop":
			_mark_playtest_flag("pt_weapon_shop")
			_ui_bgm_override = "market"
			_update_city_bgm(0.50)
			shop_ui.open_weapon_shop(player)
		"item_shop":
			_mark_playtest_flag("pt_item_shop")
			_ui_bgm_override = "market"
			_update_city_bgm(0.50)
			shop_ui.open_item_shop(player)
		"custom_shop":
			_mark_playtest_flag("pt_custom_shop")
			_ui_bgm_override = "market"
			_update_city_bgm(0.50)
			shop_ui.open_custom_tekker(player)
		"photon_collector":
			_mark_playtest_flag("pt_photon_collector")
			_ui_bgm_override = "sewer"
			_update_city_bgm(0.50)
			shop_ui.open_photon_collector(player)
		"enemy_collector":
			_mark_playtest_flag("pt_enemy_collector")
			_ui_bgm_override = "sewer"
			_update_city_bgm(0.50)
			shop_ui.open_enemy_collector(player)
		"password_machine":
			_mark_playtest_flag("pt_password_machine")
			password_ui.open_machine()
		"joint_trunk":
			_mark_playtest_flag("pt_joint_trunk")
			_ui_bgm_override = "guild_counter"
			_update_city_bgm(0.50)
			shop_ui.open_joint_trunk(player)
		"partner_kai":
			if PSZVNOverlay.has_script("st01h_ev01"):
				_play_vn_scene("st01h_ev01", "KAI  //  DAIRON CITY")
			else:
				vn_overlay.play_simple_dialog("Kai", ["Hey %s! Head north to Main Gate, visit Mayor Dairon's Office, and accept our Chapter 1 mission at the Guild Counter!" % nm], 1, 2)
		"partner_sarisa":
			if PSZVNOverlay.has_script("tutorial_sarisa"):
				_play_vn_scene("tutorial_sarisa", "SARISA  //  DAIRON CITY")
			else:
				vn_overlay.play_simple_dialog("Sarisa", ["I'm ready whenever you are, %s! Let's check the Guild Counter for our next Story Mission." % nm], 1, 1)
		"partner_ogi":
			vn_overlay.play_simple_dialog("Ogi", ["Greetings, %s. My chassis sensors indicate new missions are available at the Hunters' Guild." % nm], 1, 3)
		"npc_cat1", "npc_cat2":
			vn_overlay.play_simple_dialog("Dairon Cat", ["Meow~ \n(The cat stretches lazily in the warm Dairon sunlight.)"], 1, -1)


func _get_district_bgm_zone() -> String:
	match _current_room:
		"s00e_sa2":
			return "guild_area"
		"s00e_sa3":
			return "teleporter"
		"s00e_sa4":
			return "sewer"
		"s00a_nr1":
			return "market"
		_:
			return "plaza"


func _update_city_bgm(fade_sec: float = 0.75) -> void:
	if bgm_player == null:
		return
	var target_zone := _ui_bgm_override if not _ui_bgm_override.is_empty() else _get_district_bgm_zone()
	if target_zone == _current_bgm_zone:
		return
	_current_bgm_zone = target_zone
	PSZAudioFX.switch_bgm(bgm_player, PSZAudioFX.get_city_zone_bgm(target_zone), GameState.bgm_volume, fade_sec, false)


func _physics_process(delta: float) -> void:
	if player == null:
		return
	if _portal_grace_timer > 0.0:
		_portal_grace_timer = maxf(0.0, _portal_grace_timer - delta)
	if hud != null and hud.radar != null:
		hud.radar.update_radar(collision, player.position, player.rotation.y, [], [], _portal_nodes)
	if not player.controls_enabled:
		return
	_nearest_interactable = {}
	var best_d := 999.0
	for it in _interactables:
		var nd: Node3D = it["node"]
		var max_r := float(it.get("range", 3.2))
		var d := player.position.distance_to(nd.position)
		if d < max_r and d < best_d:
			best_d = d
			_nearest_interactable = it
	if not _nearest_interactable.is_empty():
		hud.set_interact_prompt("[A] (J / F / Enter) - %s" % str(_nearest_interactable["label"]))
		# Authentic retail PSZ walk-through gates & active Teleporter Pad (with grace timer to avoid bounce-back)
		if _portal_grace_timer <= 0.0 and bool(_nearest_interactable.get("auto_walk", false)) and best_d < 1.85:
			_trigger_interact()
			return
	else:
		hud.set_interact_prompt("")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if vn_overlay != null and vn_overlay.visible:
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
		_trigger_interact()
		get_viewport().set_input_as_handled()
