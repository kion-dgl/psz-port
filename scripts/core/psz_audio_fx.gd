class_name PSZAudioFX
extends Node
## Audio helper for extracted Nintendo DS SDAT BGM streams (MP3 native looping) & SWAR SFX WAVs.
## Features:
##   - Dual-deck equal-power crossfading (_BGMController) with phase-synced Field Normal<->Combat transitions
##   - Ref-counted pause/resume stack (preventing stuck stream_paused across VN cutscenes & menus)
##   - Live GameState.bgm_volume synchronization
##   - Safe Browser Web Audio autoplay unlock on first user interaction (never overlaps VNBGMPlayer)

const BGM_OPENING := "res://assets/audio/bgm/strm_opening.mp3"
const BGM_ENDING := "res://assets/audio/bgm/strm_ending.mp3"
const BGM_TITLE := "res://assets/audio/bgm/seq_bgm_title.mp3"
const BGM_MAINMENU := "res://assets/audio/bgm/seq_bgm_mainmenu.mp3"
const BGM_CHARA := "res://assets/audio/bgm/seq_bgm_chara.mp3"
const BGM_CITY := "res://assets/audio/bgm/seq_bgm_city.mp3"
const BGM_CITY_COUNTER := "res://assets/audio/bgm/seq_bgm_city_counter.mp3"
const BGM_CITY_GATE := "res://assets/audio/bgm/seq_bgm_city_gate.mp3"
const BGM_CITY_EVENT := "res://assets/audio/bgm/seq_bgm_city_event.mp3"
const BGM_CITY_GATE_EVENT := "res://assets/audio/bgm/seq_bgm_city_gate_event.mp3"
const BGM_LIGHT_GENERAL := "res://assets/audio/bgm/seq_bgm_light_general.mp3"
const BGM_UNDERGROUND := "res://assets/audio/bgm/seq_bgm_underground.mp3"
const BGM_SHOP := "res://assets/audio/bgm/seq_bgm_shop.mp3"
const BGM_STAGECLEAR := "res://assets/audio/bgm/seq_bgm_stageclear.mp3"

## 1:1 Retail ARM9 (0x0209137e) area_code -> sound_data_bgm_stageXX.sdat index mapping
const STAGE_BGM_INDEX := {
	"01": "01",  # Gurhacia Valley
	"02": "03",  # Ozette Wetlands
	"03": "02",  # Rioh Snowfield
	"04": "05",  # Makara Ruins
	"05": "04",  # Oblivion City Paru
	"06": "06",  # Arca Plant
	"07": "07",  # Dark Shrine
	"08": "08",  # Eternal Tower
}

const CITY_ZONE_BGMS := {
	"plaza": BGM_CITY,
	"market": BGM_SHOP,
	"sewer": BGM_UNDERGROUND,
	"guild_area": BGM_CITY_GATE_EVENT,
	"guild_counter": BGM_CITY_COUNTER,
	"mayors_office": BGM_LIGHT_GENERAL,
	"teleporter": BGM_CITY_GATE,
}

const SFX_UI_CURSOR := "res://assets/audio/sfx/se_system_cursor.wav"            # Exact ROM SEQARC_SYSTEM[2] SE_SYSTEM_CURSOR
const SFX_UI_CONFIRM := "res://assets/audio/sfx/se_system_decide.wav"           # Exact ROM SEQARC_SYSTEM[0] SE_SYSTEM_DECIDE
const SFX_UI_CANCEL := "res://assets/audio/sfx/se_system_cancel.wav"            # Exact ROM SEQARC_SYSTEM[1] SE_SYSTEM_CANCEL
const SFX_UI_WINDOW_OPEN := "res://assets/audio/sfx/se_system_window_open.wav"  # Exact ROM SEQARC_SYSTEM[4] SE_SYSTEM_WINDOW_OPEN
const SFX_UI_ERROR := "res://assets/audio/sfx/se_system_error.wav"              # Exact ROM SEQARC_SYSTEM[5] SE_SYSTEM_ERROR
const SFX_UI_MESSAGE := "res://assets/audio/sfx/se_system_message.wav"          # Exact ROM SEQARC_SYSTEM[24] SE_SYSTEM_MESSAGE
const SFX_COUNTER := "res://assets/audio/sfx/wave_counter_00.wav"
const SFX_DODGE := "res://assets/audio/sfx/wave_player_21.wav"       # Exact ROM SE_PLAYER_ESCAPE (BANK[1] inst[0] -> swav 21)
const SFX_PLAYER_HIT := "res://assets/audio/sfx/wave_player_08.wav"  # Exact ROM SE_PLAYER_DAMAGE (BANK[1] inst[18] -> swav 08)
const SFX_PICKUP := "res://assets/audio/sfx/wave_player_16.wav"      # Exact ROM SE_PLAYER_PICKUP (BANK[1] inst[24] -> swav 16)
const SFX_CURE := "res://assets/audio/sfx/wave_player_07.wav"        # Exact ROM SE_PLAYER_CURE (BANK[1] inst[19] -> swav 07)
const SFX_CRATE := "res://assets/audio/sfx/wave_object_00.wav"       # Exact ROM SE_OBJECT_BREAK
const SFX_HIT_LIGHT := "res://assets/audio/sfx/wave_hit_00.wav"
const SFX_HIT_HEAVY := "res://assets/audio/sfx/wave_hit_02.wav"

const BOSS_BGMS := {
	"boss_dragon": "res://assets/audio/bgm/seq_bgm_dragon.mp3",
	"boss_octopus": "res://assets/audio/bgm/seq_bgm_octopus.mp3",
	"boss_robot": "res://assets/audio/bgm/seq_bgm_robot1.mp3",
	"boss_robot_cmb": "res://assets/audio/bgm/seq_bgm_robot2.mp3",
	"boss_mother": "res://assets/audio/bgm/seq_bgm_df_a.mp3",
	"boss_darkfalz": "res://assets/audio/bgm/seq_bgm_df_b.mp3",
	"boss_pack": "res://assets/audio/bgm/seq_bgm_boss.mp3",
}

const WEAPON_SWING_SFX := {
	"Saber": "res://assets/audio/sfx/wave_arm01sever_00.wav",
	"Sword": "res://assets/audio/sfx/wave_arm02sword_00.wav",
	"Dagger": "res://assets/audio/sfx/wave_arm03dagger_00.wav",
	"Spear": "res://assets/audio/sfx/wave_arm04spear_00.wav",
	"Claw": "res://assets/audio/sfx/wave_arm05claw_00.wav",
	"Shield": "res://assets/audio/sfx/wave_arm06shield_00.wav",
	"Double Saber": "res://assets/audio/sfx/wave_arm07doublesever_00.wav",
	"Handgun": "res://assets/audio/sfx/wave_arm08handgun_00.wav",
	"Rifle": "res://assets/audio/sfx/wave_arm09rifle_00.wav",
	"Gunblade": "res://assets/audio/sfx/wave_arm10gunblade_00.wav",
	"Mech Gun": "res://assets/audio/sfx/wave_arm11machinegun_00.wav",
	"Bazooka": "res://assets/audio/sfx/wave_arm09rifle_01.wav",
	"Laser Cannon": "res://assets/audio/sfx/wave_arm09rifle_ag_00.wav",
	"Rod": "res://assets/audio/sfx/wave_technic_00.wav",
	"Wand": "res://assets/audio/sfx/wave_technic_01.wav",
	"Slicer": "res://assets/audio/sfx/wave_arm03dagger_01.wav",
}

const TECH_SFX := {
	"tech_foie": "res://assets/audio/sfx/wave_technic_00.wav",
	"tech_barta": "res://assets/audio/sfx/wave_technic_01.wav",
	"tech_zonde": "res://assets/audio/sfx/wave_technic_02.wav",
	"tech_resta": "res://assets/audio/sfx/wave_technic_04.wav",
	"tech_shifta": "res://assets/audio/sfx/wave_technic_05.wav",
	"tech_deband": "res://assets/audio/sfx/wave_technic_06.wav",
}


class _BGMController extends Node:
	var primary: AudioStreamPlayer
	var fadeout_deck: AudioStreamPlayer
	var want_loop: bool = true
	var want_playing: bool = false
	var volume_scale: float = 1.0
	var target_path: String = ""
	var pause_count: int = 0
	var _paused_pos: float = 0.0
	var _fade_active: bool = false
	var _fade_elapsed: float = 0.0
	var _fade_duration: float = 0.65
	var _out_start_lin: float = 0.0

	func _ready() -> void:
		fadeout_deck = AudioStreamPlayer.new()
		fadeout_deck.name = "BGMFadeoutDeck"
		add_child(fadeout_deck)

	func _exit_tree() -> void:
		want_playing = false
		_fade_active = false
		if fadeout_deck != null and is_instance_valid(fadeout_deck):
			fadeout_deck.stop()
			fadeout_deck.stream = null
		if primary != null and is_instance_valid(primary):
			primary.stop()
			primary.stream = null

	func _process(delta: float) -> void:
		if primary == null or not is_instance_valid(primary):
			return
		var base_vol := GameState.bgm_volume if GameState != null else 0.75
		var target_lin := clampf(base_vol * volume_scale, 0.0001, 1.0)
		if pause_count > 0:
			return
		if _fade_active:
			_fade_elapsed += delta
			var t := clampf(_fade_elapsed / maxf(0.05, _fade_duration), 0.0, 1.0)
			# Constant-power equal-loudness curve avoids mid-fade volume dips
			var in_lin := maxf(0.0001, target_lin * sqrt(t))
			primary.volume_db = linear_to_db(in_lin)
			if fadeout_deck != null and is_instance_valid(fadeout_deck) and fadeout_deck.playing:
				var out_lin := maxf(0.0001, _out_start_lin * sqrt(1.0 - t))
				fadeout_deck.volume_db = linear_to_db(out_lin)
			if t >= 1.0:
				_fade_active = false
				if fadeout_deck != null and is_instance_valid(fadeout_deck):
					fadeout_deck.stop()
					fadeout_deck.stream = null
		else:
			if primary.playing and not primary.stream_paused:
				primary.volume_db = linear_to_db(target_lin)

	func _input(event: InputEvent) -> void:
		if primary == null or not is_instance_valid(primary) or primary.stream == null:
			return
		if not want_playing or pause_count > 0 or primary.stream_paused:
			return
		# Only unlock suspended Web Audio on primary BGMPlayer when no VN BGM is currently playing
		if (event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch) and event.is_pressed():
			if primary.name == "BGMPlayer" and _has_playing_vn_bgm():
				return
			if not primary.playing and not target_path.is_empty():
				PSZAudioFX._stop_other_bgm_players(primary, fadeout_deck)
				primary.play()

	func _has_playing_vn_bgm() -> bool:
		var tree := get_tree()
		if PSZAudioFX._has_playing_vn_bgm_global(tree):
			return true
		if tree == null or tree.root == null:
			return false
		var vn := tree.root.find_child("VNBGMPlayer", true, false) as AudioStreamPlayer
		return vn != null and is_instance_valid(vn) and vn.playing and not vn.stream_paused

	func start_or_switch(path: String, volume_linear: float, fade_sec: float = 0.65, sync_phase: bool = false) -> void:
		if primary == null or not is_instance_valid(primary) or path.is_empty():
			return
		var base_vol := GameState.bgm_volume if GameState != null else 0.75
		if base_vol > 0.01:
			volume_scale = clampf(volume_linear / base_vol, 0.05, 1.5)
		else:
			volume_scale = 1.0

		var blocked_by_vn := (primary.name == "BGMPlayer" and _has_playing_vn_bgm())
		var already_loaded := (target_path == path and primary.stream != null)
		if already_loaded:
			if pause_count > 0 or blocked_by_vn:
				want_playing = false
				_fade_active = false
				if fadeout_deck != null and fadeout_deck.playing:
					fadeout_deck.stop()
					fadeout_deck.stream = null
				primary.stop()
				primary.stream_paused = true
				return
			want_playing = true
			primary.stream_paused = false
			if not primary.playing:
				PSZAudioFX._stop_other_bgm_players(primary, fadeout_deck)
				primary.volume_db = linear_to_db(maxf(0.001, volume_linear))
				primary.play()
			return

		if PSZAssetLoader.is_bgm_cached(path) or PSZAssetLoader.is_bundled_mode() or OS.has_feature("web") or DisplayServer.get_name() == "headless":
			var stream := PSZAudioFX.load_bgm_stream(path, want_loop)
			_apply_loaded_stream(path, stream, volume_linear, fade_sec, sync_phase)
		else:
			target_path = path
			PSZAssetLoader.synthesize_bgm_async(path, func(async_stream: AudioStream):
				if primary == null or not is_instance_valid(primary) or target_path != path or async_stream == null:
					return
				PSZAudioFX._configure_bgm_loop(async_stream, want_loop)
				PSZAudioFX._bgm_stream_cache[path] = async_stream
				_apply_loaded_stream(path, async_stream, volume_linear, fade_sec, sync_phase)
			)

	func _apply_loaded_stream(path: String, stream: AudioStream, volume_linear: float, fade_sec: float, sync_phase: bool) -> void:
		if stream == null or primary == null or not is_instance_valid(primary):
			return
		var blocked_by_vn := (primary.name == "BGMPlayer" and _has_playing_vn_bgm())
		var start_pos := 0.0
		if sync_phase and primary.playing and primary.stream != null and not primary.stream_paused:
			var old_pos := primary.get_playback_position()
			var new_len := stream.get_length()
			if new_len > 1.0:
				start_pos = fposmod(old_pos, new_len)

		# Hand off currently playing track to fadeout_deck for smooth crossfade
		var do_fade := (fade_sec > 0.02 and primary.playing and not primary.stream_paused and pause_count == 0 and not blocked_by_vn and primary.stream != null and fadeout_deck != null)
		if do_fade:
			var prev_stream := primary.stream
			var prev_pos := primary.get_playback_position()
			fadeout_deck.stop()
			fadeout_deck.stream = prev_stream
			var cur_db := primary.volume_db
			_out_start_lin = clampf(db_to_linear(cur_db), 0.001, 1.0)
			fadeout_deck.volume_db = cur_db
			var prev_len := prev_stream.get_length()
			fadeout_deck.play(fposmod(prev_pos, prev_len) if prev_len > 0.1 else 0.0)
		else:
			if fadeout_deck != null and fadeout_deck.playing:
				fadeout_deck.stop()
				fadeout_deck.stream = null

		target_path = path
		primary.set_meta("bgm_path", path)
		primary.stream = stream

		if pause_count > 0 or blocked_by_vn:
			want_playing = false
			_fade_active = false
			_paused_pos = 0.0
			if fadeout_deck != null and fadeout_deck.playing:
				fadeout_deck.stop()
				fadeout_deck.stream = null
			primary.stop()
			primary.stream_paused = true
			return

		want_playing = true
		primary.stream_paused = false
		if do_fade:
			_fade_active = true
			_fade_elapsed = 0.0
			_fade_duration = fade_sec
			primary.volume_db = linear_to_db(0.001)
		else:
			_fade_active = false
			primary.volume_db = linear_to_db(maxf(0.001, volume_linear))
		PSZAudioFX._stop_other_bgm_players(primary, fadeout_deck if do_fade else null)
		primary.play(start_pos)

	func pause() -> void:
		pause_count += 1
		want_playing = false
		if fadeout_deck != null and fadeout_deck.playing:
			fadeout_deck.stop()
			fadeout_deck.stream = null
		_fade_active = false
		if primary != null and is_instance_valid(primary):
			if primary.playing and not primary.stream_paused:
				_paused_pos = primary.get_playback_position()
			# Stop before setting stream_paused = true (Godot 4's AudioStreamPlayer.stop() clears stream_paused)
			primary.stop()
			primary.stream_paused = true

	func resume() -> void:
		if pause_count > 0:
			pause_count -= 1
		if pause_count > 0:
			return
		if primary == null or not is_instance_valid(primary):
			return
		if primary.name == "BGMPlayer" and _has_playing_vn_bgm():
			want_playing = false
			primary.stop()
			primary.stream_paused = true
			return
		want_playing = true
		primary.stream_paused = false
		if primary.stream != null and not primary.playing and not target_path.is_empty():
			PSZAudioFX._stop_other_bgm_players(primary, fadeout_deck)
			var base_vol := GameState.bgm_volume if GameState != null else 0.75
			primary.volume_db = linear_to_db(maxf(0.001, base_vol * volume_scale))
			var slen := primary.stream.get_length()
			var rpos := fposmod(_paused_pos, slen) if slen > 0.1 else 0.0
			primary.play(rpos)


static var _bgm_stream_cache: Dictionary = {}
static var _sfx_cache: Dictionary = {}
static var _registered_bgm_players: Array[AudioStreamPlayer] = []


static func load_bgm_stream(path: String, loop: bool = true) -> AudioStream:
	if path.is_empty():
		return null
	var stream: AudioStream = null
	if _bgm_stream_cache.has(path):
		stream = _bgm_stream_cache[path] as AudioStream
	else:
		stream = PSZAssetLoader.load_audio(path)
		if stream != null:
			_bgm_stream_cache[path] = stream
	_configure_bgm_loop(stream, loop)
	return stream


static func _configure_bgm_loop(stream: AudioStream, looping: bool) -> void:
	if stream != null:
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = looping
			(stream as AudioStreamMP3).loop_offset = 0.0
		elif stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = looping
		elif stream is AudioStreamWAV:
			var wav := stream as AudioStreamWAV
			if looping:
				var bpf := 2 * (2 if wav.stereo else 1)
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = int(wav.data.size() / maxi(1, bpf))
			else:
				wav.loop_mode = AudioStreamWAV.LOOP_DISABLED


static func preload_bgm(path: String, loop: bool = true) -> void:
	load_bgm_stream(path, loop)


static func get_stage_bgm(area_code: String, mode: String = "normal") -> String:
	if area_code == "00":
		return BGM_CITY
	var st_idx := str(STAGE_BGM_INDEX.get(area_code, area_code))
	var clean_mode := mode if mode in ["normal", "battle", "rare"] else "normal"
	var p := "res://assets/audio/bgm/seq_bgm_stage%s_%s.mp3" % [st_idx, clean_mode]
	if PSZAssetLoader.exists(p):
		return p
	var p_norm := "res://assets/audio/bgm/seq_bgm_stage%s_normal.mp3" % st_idx
	if PSZAssetLoader.exists(p_norm):
		return p_norm
	return BGM_CITY


static func get_city_zone_bgm(zone_id: String) -> String:
	var p := str(CITY_ZONE_BGMS.get(zone_id, BGM_CITY))
	return p if PSZAssetLoader.exists(p) else BGM_CITY


static func get_city_district_bgm(room_id: String) -> String:
	match room_id:
		"s00e_sa2":
			return get_city_zone_bgm("guild_area")
		"s00e_sa3":
			return get_city_zone_bgm("teleporter")
		"s00e_sa4":
			return get_city_zone_bgm("sewer")
		"s00a_nr1":
			return get_city_zone_bgm("market")
		_:
			return get_city_zone_bgm("plaza")


static func get_boss_bgm(boss_id: String, area_code: String = "") -> String:
	if (area_code == "03" or area_code == "04") and boss_id != "boss_darkfalz":
		var bp := str(BOSS_BGMS["boss_pack"])
		if PSZAssetLoader.exists(bp):
			return bp
	var p := str(BOSS_BGMS.get(boss_id, BOSS_BGMS["boss_pack"]))
	return p if PSZAssetLoader.exists(p) else BGM_CITY


static func _prune_bgm_registry() -> void:
	var kept: Array[AudioStreamPlayer] = []
	for p in _registered_bgm_players:
		if p != null and is_instance_valid(p) and not p.is_queued_for_deletion():
			kept.append(p)
	_registered_bgm_players = kept


static func register_bgm_player(player: AudioStreamPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return
	_prune_bgm_registry()
	if not (player in _registered_bgm_players):
		_registered_bgm_players.append(player)
	if not bool(player.get_meta("bgm_exit_hooked", false)):
		player.set_meta("bgm_exit_hooked", true)
		player.tree_exiting.connect(func():
			if is_instance_valid(player):
				var c := _get_controller(player)
				if c != null and c.fadeout_deck != null and is_instance_valid(c.fadeout_deck):
					c.fadeout_deck.stop()
					c.fadeout_deck.stream = null
				player.stop()
				player.stream = null
				_registered_bgm_players.erase(player)
		)


static func _collect_bgm_players_in_subtree(node: Node, out: Array[AudioStreamPlayer]) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is AudioStreamPlayer:
		var ap := node as AudioStreamPlayer
		if ap.name in ["BGMPlayer", "VNBGMPlayer", "BGMFadeoutDeck"] and not (ap in out):
			out.append(ap)
	for child in node.get_children():
		_collect_bgm_players_in_subtree(child, out)


static func _all_known_bgm_players(tree: SceneTree) -> Array[AudioStreamPlayer]:
	_prune_bgm_registry()
	var all_p: Array[AudioStreamPlayer] = _registered_bgm_players.duplicate()
	if tree != null and tree.root != null:
		_collect_bgm_players_in_subtree(tree.root, all_p)
	return all_p


static func _has_playing_vn_bgm_global(tree: SceneTree) -> bool:
	for ap in _all_known_bgm_players(tree):
		if ap != null and is_instance_valid(ap) and not ap.is_queued_for_deletion() and ap.name == "VNBGMPlayer":
			if ap.playing and not ap.stream_paused and not bool(ap.get_meta("vn_halted", false)):
				return true
	return false


static func _stop_other_bgm_players(keep_player: AudioStreamPlayer, keep_fadeout: AudioStreamPlayer = null) -> void:
	var tree := keep_player.get_tree() if (keep_player != null and is_instance_valid(keep_player) and keep_player.is_inside_tree()) else null
	for other in _all_known_bgm_players(tree):
		if other == null or not is_instance_valid(other):
			continue
		if other == keep_player or other == keep_fadeout:
			continue
		var c := _get_controller(other)
		if c != null:
			if c.fadeout_deck != null and is_instance_valid(c.fadeout_deck) and c.fadeout_deck != keep_fadeout:
				c.fadeout_deck.stop()
				c.fadeout_deck.stream = null
			c._fade_active = false
			c.want_playing = false
		other.stop()
		if c != null and c.pause_count > 0:
			other.stream_paused = true


static func pause_all_other_bgm(except_player: AudioStreamPlayer, already_paused: Array[AudioStreamPlayer] = []) -> Array[AudioStreamPlayer]:
	var newly_paused: Array[AudioStreamPlayer] = []
	var tree := except_player.get_tree() if (except_player != null and is_instance_valid(except_player) and except_player.is_inside_tree()) else null
	for other in _all_known_bgm_players(tree):
		if other == null or not is_instance_valid(other) or other == except_player:
			continue
		if other.name == "BGMFadeoutDeck":
			other.stop()
			other.stream = null
			continue
		if other.name == "VNBGMPlayer":
			other.set_meta("vn_halted", true)
			other.stop()
			other.stream_paused = true
			continue
		if other in already_paused:
			var c := _get_controller(other)
			if c != null:
				if c.fadeout_deck != null and is_instance_valid(c.fadeout_deck):
					c.fadeout_deck.stop()
					c.fadeout_deck.stream = null
				c._fade_active = false
			other.stop()
			other.stream_paused = true
		else:
			pause_bgm(other)
			newly_paused.append(other)
	return newly_paused


static func count_playing_bgm_players(root: Node) -> Array[Dictionary]:
	var found: Array[AudioStreamPlayer] = []
	_collect_bgm_players_in_subtree(root, found)
	var out: Array[Dictionary] = []
	for ap in found:
		if ap != null and is_instance_valid(ap) and not ap.is_queued_for_deletion():
			if ap.playing and not ap.stream_paused:
				var pname: String = str(ap.get_parent().name) if ap.get_parent() != null else "null"
				out.append({
					"name": ap.name,
					"path": get_active_bgm_path(ap),
					"parent": pname,
				})
	return out


static func _get_controller(player: AudioStreamPlayer) -> _BGMController:
	if player == null or not is_instance_valid(player):
		return null
	if player.has_meta("bgm_controller"):
		var c = player.get_meta("bgm_controller")
		if c is _BGMController and is_instance_valid(c):
			return c as _BGMController
	return null


static func create_bgm_player(parent: Node, bgm_path: String, volume_linear: float = 0.75, loop: bool = true, start_playing: bool = true) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = "BGMPlayer"
	parent.add_child(player)
	register_bgm_player(player)
	var ctrl := _BGMController.new()
	ctrl.name = "BGMController"
	ctrl.primary = player
	ctrl.want_loop = loop
	player.add_child(ctrl)
	player.set_meta("bgm_controller", ctrl)
	# Safety fallback restart only for non-native-loop streams (never fires on paused players)
	if loop:
		player.finished.connect(func():
			if not is_instance_valid(player) or not player.is_inside_tree():
				return
			var c := _get_controller(player)
			if c != null and (not c.want_playing or c.pause_count > 0 or player.stream_paused):
				return
			if player.name == "BGMPlayer" and c != null and c._has_playing_vn_bgm():
				return
			if player.stream != null:
				player.play()
		)
	if start_playing:
		switch_bgm(player, bgm_path, volume_linear, 0.0, false)
	elif not bgm_path.is_empty() and PSZAssetLoader.exists(bgm_path):
		var stream := load_bgm_stream(bgm_path, loop)
		var base_vol := GameState.bgm_volume if GameState != null else 0.75
		ctrl.want_playing = false
		ctrl.volume_scale = clampf(volume_linear / base_vol, 0.05, 1.5) if base_vol > 0.01 else 1.0
		ctrl.target_path = bgm_path
		player.set_meta("bgm_path", bgm_path)
		player.stream = stream
		player.stop()
		player.stream_paused = true
	return player


static func switch_bgm(
	player: AudioStreamPlayer,
	bgm_path: String,
	volume_linear: float = 0.75,
	fade_sec: float = 0.65,
	sync_phase: bool = false,
) -> void:
	if player == null or not is_instance_valid(player) or not PSZAssetLoader.exists(bgm_path):
		return
	var ctrl := _get_controller(player)
	if ctrl != null:
		ctrl.start_or_switch(bgm_path, volume_linear, fade_sec, sync_phase)
		return
	# Standalone fallback if called on an AudioStreamPlayer without _BGMController (e.g. VNBGMPlayer)
	register_bgm_player(player)
	var already: bool = (str(player.get_meta("bgm_path", "")) == bgm_path and player.stream != null)
	if already and player.playing and not player.stream_paused:
		_stop_other_bgm_players(player)
		player.volume_db = linear_to_db(maxf(0.001, volume_linear))
		return
	var stream := load_bgm_stream(bgm_path, true)
	if stream == null:
		return
	player.stop()
	player.stream_paused = false
	player.set_meta("bgm_path", bgm_path)
	player.stream = stream
	player.volume_db = linear_to_db(maxf(0.001, volume_linear))
	_stop_other_bgm_players(player)
	player.play()


static func pause_bgm(player: AudioStreamPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return
	var ctrl := _get_controller(player)
	if ctrl != null:
		ctrl.pause()
	else:
		player.stop()
		player.stream_paused = true


static func resume_bgm(player: AudioStreamPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return
	var ctrl := _get_controller(player)
	if ctrl != null:
		ctrl.resume()
	else:
		player.stream_paused = false
		_stop_other_bgm_players(player)
		if player.stream != null and not player.playing:
			player.play()


static func is_bgm_paused(player: AudioStreamPlayer) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var ctrl := _get_controller(player)
	if ctrl != null:
		return ctrl.pause_count > 0 or not ctrl.want_playing or player.stream_paused
	return player.stream_paused


static func get_pause_count(player: AudioStreamPlayer) -> int:
	if player == null or not is_instance_valid(player):
		return 0
	var ctrl := _get_controller(player)
	if ctrl != null:
		return ctrl.pause_count
	return 1 if player.stream_paused else 0


static func get_active_bgm_path(player: AudioStreamPlayer) -> String:
	if player == null or not is_instance_valid(player):
		return ""
	var ctrl := _get_controller(player)
	if ctrl != null:
		return ctrl.target_path
	return str(player.get_meta("bgm_path", ""))


static func play_sfx(parent: Node, wav_path: String, volume_db: float = -6.0, pitch: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree() or wav_path.is_empty():
		return
	var stream: AudioStream = null
	if _sfx_cache.has(wav_path):
		stream = _sfx_cache[wav_path] as AudioStream
	else:
		stream = PSZAssetLoader.load_audio(wav_path)
		if stream is AudioStreamWAV:
			(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
		if stream != null:
			_sfx_cache[wav_path] = stream
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	var sfx_mult := GameState.sfx_volume if GameState != null else 0.9
	p.volume_db = volume_db + linear_to_db(maxf(0.05, sfx_mult))
	p.pitch_scale = pitch
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func play_ui_cursor(parent: Node) -> void:
	play_sfx(parent, SFX_UI_CURSOR, -10.0, 1.0)


static func play_ui_confirm(parent: Node) -> void:
	play_sfx(parent, SFX_UI_CONFIRM, -8.0, 1.0)


static func play_ui_cancel(parent: Node) -> void:
	play_sfx(parent, SFX_UI_CANCEL, -8.0, 1.0)


static func play_ui_error(parent: Node) -> void:
	play_sfx(parent, SFX_UI_ERROR, -8.0, 1.0)


static func play_ui_message(parent: Node) -> void:
	play_sfx(parent, SFX_UI_MESSAGE, -9.0, 1.0)


static func play_ui_window_open(parent: Node) -> void:
	play_sfx(parent, SFX_UI_WINDOW_OPEN, -8.0, 1.0)


static func play_weapon_swing(parent: Node, category: String, is_heavy: bool = false) -> void:
	var p := str(WEAPON_SWING_SFX.get(category, WEAPON_SWING_SFX["Saber"]))
	play_sfx(parent, p, -7.0, 0.88 if is_heavy else 1.05)


static func play_hit(parent: Node, is_heavy: bool = false) -> void:
	play_sfx(parent, SFX_HIT_HEAVY if is_heavy else SFX_HIT_LIGHT, -7.0, 1.0 + randf_range(-0.06, 0.08))


static func play_technique(parent: Node, tech_id: String) -> void:
	var p := str(TECH_SFX.get(tech_id, "res://assets/audio/sfx/wave_technic_00.wav"))
	play_sfx(parent, p, -6.0, 1.0)


const ENEMY_SFX_FAMILY := {
	"vulture": "valture", "roc": "valture", "roc_rare": "valture",
	"snake": "snake", "snake_rare": "snake", "lizard": "dragonkid",
	"wolf": "wolf", "hyena": "wolf", "hyena_rare": "wolf",
	"lion": "lion", "lion_rare": "lion", "tiger": "lion",
	"booma": "booma", "jigobooma": "booma",
	"rappy": "rappy", "rappy_blue": "rappy", "rappy_red": "rappy",
	"frog": "frog", "frog_bomb": "frog", "frog_rare": "frog",
	"seal": "furseal", "seal_rare": "furseal",
	"shrimp": "pelican", "shrimp_rare": "pelican",
	"bat": "bat", "bat_blue": "bat",
	"mole": "mole", "armadillo": "armadillo", "armadillo_rare": "armadillo",
	"rabbit": "rabbit", "rabbit_rare": "rabbit", "deer": "deer",
	"gorilla": "gorilla", "gorilla_female": "gorilla", "gorilla_rare": "gorilla",
	"orangutan": "orangutan", "orangutan_rare": "orangutan",
	"board": "machine_small", "board_blue": "machine_small", "board_green": "machine_small",
	"shooter": "machine_small", "shooter_leader": "machine_small",
	"quad": "machine_middle", "quad_rare": "machine_middle",
	"tank": "machine_large", "tank_rare": "machine_large",
	"circle": "dark_small", "circle_black": "dark_small",
	"leg": "dark_small", "leg_black": "dark_small",
	"lower": "dark_middle", "lower_black": "dark_middle",
	"swordman": "dark_large", "swordman_b": "dark_large",
	"swordman_rare": "dark_large", "swordman_rare_b": "dark_large",
	"mother": "tiny_mother", "mother_gun": "tiny_mother",
	"mother_sword": "tiny_mother", "mother_tech": "tiny_mother",
	"boss_dragon": "boss_dragon01", "boss_octopus": "boss_octopus",
	"boss_robot": "boss_robot", "boss_robot_cmb": "boss_robot",
	"boss_mother": "tiny_mother", "boss_mother_piece": "tiny_mother",
	"boss_darkfalz": "boss_df1",
}


static func play_enemy_sfx(parent: Node, enemy_id: String, action: String = "attack") -> void:
	var fam := str(ENEMY_SFX_FAMILY.get(enemy_id, "booma"))
	var p := "res://assets/audio/sfx/enemy_%s_%s.wav" % [fam, action]
	if not PSZAssetLoader.exists(p):
		p = "res://assets/audio/sfx/enemy_%s_attack.wav" % fam
	if PSZAssetLoader.exists(p):
		play_sfx(parent, p, -7.0, 1.0 + randf_range(-0.05, 0.05))


static func play_octo_sfx(parent: Node, octo_action: String) -> void:
	play_enemy_sfx(parent, "boss_octopus", octo_action)


const CLASS_VOICE_BANKS := {
	0: ["m9", "m10", "m1", "m11", "m4", "m12", "m7", "m14"],    # HUmar
	1: ["f1", "f4", "f15", "f5", "f6", "f11", "f7", "f9"],      # HUmarl
	2: ["m12", "m4", "m11", "m1", "m2", "m5", "m14", "m3"],     # HUnewm
	3: ["f1", "f15", "f4", "f5", "f10", "f6", "f9", "f8"],      # HUnewearl
	4: ["m5", "m12", "m3", "m6", "m8", "m15", "m2", "m7"],      # HUcast
	5: ["f13", "f15", "f4", "f1", "f5", "f7", "f8", "f12"],     # HUcaseal
	6: ["m2", "m15", "m12", "m13", "m6", "m3", "m5", "m8"],     # RAmar
	7: ["f5", "f10", "f4", "f13", "f15", "f7", "f8", "f9"],     # RAmarl
	8: ["m15", "m2", "m6", "m13", "m5", "m8", "m12", "m3"],     # RAcast
	9: ["f12", "f9", "f2", "f3", "f11", "f6", "f4", "f8"],      # RAcaseal
	10: ["m14", "m7", "m11", "m12", "m4", "m1", "m3", "m8"],    # FOmar
	11: ["f8", "f2", "f9", "f12", "f5", "f10", "f13", "f6"],    # FOmarl
	12: ["m12", "m4", "m14", "m7", "m11", "m3", "m5", "m2"],    # FOnewm
	13: ["f3", "f2", "f9", "f12", "f14", "f6", "f11", "f15"],   # FOnewearl
}


static func get_player_voice_sfx(class_id: int, voice_idx: int, sample_alt: int = 0) -> String:
	if voice_idx < 0 or voice_idx >= 8:
		return ""
	var banks: Array = CLASS_VOICE_BANKS.get(clampi(class_id, 0, 13), CLASS_VOICE_BANKS[0])
	if banks.is_empty():
		return ""
	var bank: String = str(banks[voice_idx])
	return "res://assets/audio/sfx/wave_voice_%s_%02d.wav" % [bank, posmod(sample_alt, 2)]


static func play_player_voice(parent: Node, class_id: int, voice_idx: int, sample_alt: int = 0) -> String:
	var p := get_player_voice_sfx(class_id, voice_idx, sample_alt)
	if not p.is_empty() and PSZAssetLoader.exists(p):
		play_sfx(parent, p, -3.0, 1.0)
	return p


static func find_first_sfx() -> String:
	return SFX_HIT_LIGHT if PSZAssetLoader.exists(SFX_HIT_LIGHT) else ""
