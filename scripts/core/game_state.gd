extends Node
## Global runtime state, 3-slot DS character save manager, and offline policy for psz-godot-port.
## Reference: retail DS C reference/src/ov001 (save), ov002 (mode select), ov018 (charcreate).

enum GameMode { NONE, SINGLE_PLAY, MULTI_PLAY }

const BOOT_CONFIG_PATH := "res://data/config/boot_config.tres"
const SETTINGS_PATH := "user://psz_options.cfg"
const CHARACTERS_PATH := "user://psz_characters.cfg"
const MANIFEST_PATH := "res://port/manifest.json"
const MAX_CHARACTER_SLOTS := 8  # 3 original DS cartridge slots + 5 extra non-canon slots
const JOINT_TRUNK_CAP := 200

var boot_config: PSZBootConfig
var db: PSZDataDB = PSZDataDB.new()

var selected_mode: GameMode = GameMode.NONE
var selected_difficulty: String = "NORMAL"  # NORMAL, HARD, SUPER HARD
var current_area_code: String = "00"

# Character Save Slots (3 canonical DS slots + 5 extra slots)
var character_slots: Array = [null, null, null, null, null, null, null, null]
var active_slot_index: int = -1
var creating_slot_index: int = 0

# Shared Dairon City Joint Trunk (200-slot shared storage)
var storage_items: Array = []
var storage_meseta: int = 0

# Options
var bgm_volume: float = 0.80
var sfx_volume: float = 0.90
var show_debug_hud: bool = false


func _ready() -> void:
	db.ensure_loaded()
	if ResourceLoader.exists(BOOT_CONFIG_PATH):
		boot_config = load(BOOT_CONFIG_PATH) as PSZBootConfig
	load_options()
	load_characters()


func can_select_online() -> bool:
	return boot_config == null or boot_config.online_mode_enabled


func select_single_play() -> void:
	selected_mode = GameMode.SINGLE_PLAY


func select_multi_play() -> void:
	selected_mode = GameMode.MULTI_PLAY


func is_multi_play() -> bool:
	return selected_mode == GameMode.MULTI_PLAY


func get_active_character() -> PSZCharacterRecord:
	if active_slot_index >= 0 and active_slot_index < character_slots.size():
		return character_slots[active_slot_index] as PSZCharacterRecord
	return null


func ensure_default_character() -> PSZCharacterRecord:
	var rec := get_active_character()
	if rec != null:
		return rec
	for i in range(MAX_CHARACTER_SLOTS):
		if character_slots[i] != null:
			active_slot_index = i
			return character_slots[i] as PSZCharacterRecord
	var created := PSZCharacterRecord.create_new(0, "SARISA", 0, 0, db)
	character_slots[0] = created
	active_slot_index = 0
	save_characters()
	return created


func get_personal_trunk() -> Array:
	var rec := get_active_character()
	if rec == null:
		return []
	return rec.personal_trunk_items


func deposit_to_trunk(item_dict: Dictionary, to_personal: bool = false) -> bool:
	var trunk: Array = storage_items
	var cap := JOINT_TRUNK_CAP
	if to_personal:
		var rec := get_active_character()
		if rec == null:
			return false
		trunk = rec.personal_trunk_items
		cap = PSZCharacterRecord.PERSONAL_TRUNK_CAP

	var itype := str(item_dict.get("type", "consumable"))
	var iid := str(item_dict.get("id", ""))
	if itype in ["consumable", "material", "disk", "trap", "element", "grinder"]:
		for existing in trunk:
			if existing is Dictionary and str(existing.get("id", "")) == iid:
				var q := int(existing.get("qty", 1))
				if q < 99:
					existing["qty"] = mini(99, q + int(item_dict.get("qty", 1)))
					return true
	if trunk.size() >= cap:
		return false
	trunk.append(item_dict.duplicate(true))
	return true


func withdraw_from_trunk(index: int, from_personal: bool = false) -> Dictionary:
	var trunk: Array = storage_items
	if from_personal:
		var rec := get_active_character()
		if rec == null:
			return {}
		trunk = rec.personal_trunk_items
	if index < 0 or index >= trunk.size():
		return {}
	var taken = trunk[index]
	trunk.remove_at(index)
	return taken if taken is Dictionary else {}


func get_difficulty_multiplier() -> float:
	match selected_difficulty:
		"HARD":
			return 1.85
		"SUPER HARD":
			return 3.10
		_:
			return 1.0


func load_characters() -> void:
	character_slots = []
	for _i in range(MAX_CHARACTER_SLOTS):
		character_slots.append(null)
	var cfg := ConfigFile.new()
	if cfg.load(CHARACTERS_PATH) != OK:
		return
	for slot in range(MAX_CHARACTER_SLOTS):
		var sec := "slot_%d" % slot
		if not cfg.has_section(sec) or not bool(cfg.get_value(sec, "occupied", false)):
			continue
		var d := {}
		for key in cfg.get_section_keys(sec):
			d[key] = cfg.get_value(sec, key)
		character_slots[slot] = PSZCharacterRecord.from_dict(d)
	if cfg.has_section("trunk"):
		var raw_items = cfg.get_value("trunk", "items", [])
		storage_items = raw_items if raw_items is Array else []
		storage_meseta = int(cfg.get_value("trunk", "meseta", 0))


func save_characters() -> void:
	var cfg := ConfigFile.new()
	for slot in range(MAX_CHARACTER_SLOTS):
		var sec := "slot_%d" % slot
		var rec: PSZCharacterRecord = (character_slots[slot] as PSZCharacterRecord) if slot < character_slots.size() else null
		if rec == null:
			cfg.set_value(sec, "occupied", false)
		else:
			var d := rec.to_dict()
			for k in d.keys():
				cfg.set_value(sec, str(k), d[k])
	cfg.set_value("trunk", "items", storage_items)
	cfg.set_value("trunk", "meseta", storage_meseta)
	cfg.save(CHARACTERS_PATH)


func load_options() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	bgm_volume = float(cfg.get_value("audio", "bgm_volume", 0.80))
	sfx_volume = float(cfg.get_value("audio", "sfx_volume", 0.90))
	selected_difficulty = str(cfg.get_value("game", "difficulty", "NORMAL"))


func save_options() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("game", "difficulty", selected_difficulty)
	cfg.save(SETTINGS_PATH)


func load_port_manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	return parsed if parsed is Dictionary else {}


func enter_area(area_code: String) -> void:
	current_area_code = area_code
	var info := db.get_area(area_code)
	var spath: String = str(info.get("scene_path", "res://scenes/stages/dairon_city.tscn"))
	if ResourceLoader.exists(spath):
		get_tree().change_scene_to_file(spath)
	else:
		get_tree().change_scene_to_file("res://scenes/stages/dairon_city.tscn")
