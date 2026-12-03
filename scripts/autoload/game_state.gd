extends Node

enum GameMode {
	TRAINING,
	VERSUS,
	ENDLESS,
	PVP,
}

const CHARACTERS := {
	"gojo": {
		"name": "SATORU GOJO",
		"title": "The Strongest Jujutsu Sorcerer",
		"ability": "Limitless Dash • 8-Dir Movement",
		"portrait": "res://assets/sprites/gojo/gojo_portrait.png",
		"scene": "res://scenes/player/gojo.tscn",
		"unlocked": true,
	},
	"killua": {
		"name": "KILLUA ZOLDYCK",
		"title": "The Lightning Assassin",
		"ability": "Lightning Nen",
		"portrait": "res://assets/sprites/killua/killua_portrait.png",
		"scene": "res://scenes/player/killua.tscn",
		"unlocked": true,
	},
	"locked_2": {
		"name": "???",
		"title": "Coming Soon",
		"ability": "Locked",
		"portrait": "",
		"unlocked": false,
	},
}

enum ControlMode {
	AUTO,
	COMPUTER,
	PHONE,
}

const SETTINGS_PATH := "user://settings.cfg"

var selected_character: String = "gojo"
var menu_notice: String = ""
var selected_mode: GameMode = GameMode.TRAINING
var control_mode: ControlMode = ControlMode.AUTO


func _ready() -> void:
	_load_settings()


func is_playable_character(id: String) -> bool:
	return CHARACTERS.has(id) and CHARACTERS[id]["unlocked"]


func set_control_mode(mode: ControlMode) -> void:
	control_mode = mode
	_save_settings()


func is_touch_controls_active() -> bool:
	match control_mode:
		ControlMode.COMPUTER:
			return false
		ControlMode.PHONE:
			return true
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()


func get_control_mode_name() -> String:
	match control_mode:
		ControlMode.COMPUTER:
			return "COMPUTER"
		ControlMode.PHONE:
			return "PHONE"
	return "AUTO"


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	var saved_mode := int(config.get_value("controls", "mode", ControlMode.AUTO))
	if saved_mode >= ControlMode.AUTO and saved_mode <= ControlMode.PHONE:
		control_mode = saved_mode as ControlMode


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("controls", "mode", control_mode)
	config.save(SETTINGS_PATH)


func get_mode_name() -> String:
	match selected_mode:
		GameMode.TRAINING:
			return "TRAINING"
		GameMode.VERSUS:
			return "VERSUS"
		GameMode.ENDLESS:
			return "ENDLESS"
		GameMode.PVP:
			return "PVP · BO3"
	return "TRAINING"
