extends Control

const GAME_SCENE_PATH := "res://scenes/main.tscn"

@onready var center_area: CenterContainer = $CenterArea
@onready var home_panel: Control = $CenterArea/HomePanel
@onready var mode_panel: Control = $CenterArea/ModePanel
@onready var char_panel: Control = $CenterArea/CharPanel
@onready var settings_panel: Control = $CenterArea/SettingsPanel
@onready var selected_char_label: Label = $BottomBar/SelectedCharLabel
@onready var status_label: Label = $BottomBar/StatusLabel

@onready var btn_play: Button = $CenterArea/HomePanel/VBox/PlayButton
@onready var btn_char: Button = $CenterArea/HomePanel/VBox/CharButton
@onready var btn_quit: Button = $CenterArea/HomePanel/VBox/QuitButton
@onready var btn_settings: Button = $CenterArea/HomePanel/VBox/SettingsButton

@onready var btn_versus: Button = $CenterArea/ModePanel/VBox/VersusButton
@onready var btn_training: Button = $CenterArea/ModePanel/VBox/TrainingButton
@onready var btn_endless: Button = $CenterArea/ModePanel/VBox/EndlessButton
@onready var btn_mode_back: Button = $CenterArea/ModePanel/VBox/BackButton

@onready var btn_gojo: Button = $CenterArea/CharPanel/VBox/RosterRow/GojoCard/VBox/SelectGojoButton
@onready var btn_killua: Button = $CenterArea/CharPanel/VBox/RosterRow/KilluaCard/VBox/SelectKilluaButton
@onready var killua_portrait: TextureRect = $CenterArea/CharPanel/VBox/RosterRow/KilluaCard/VBox/Portrait
@onready var btn_locked2: Button = $CenterArea/CharPanel/VBox/RosterRow/LockedCard2/VBox/SelectLocked2
@onready var btn_char_back: Button = $CenterArea/CharPanel/VBox/BackButton
@onready var btn_settings_back: Button = $CenterArea/SettingsPanel/VBox/BackButton
@onready var btn_computer: Button = $CenterArea/SettingsPanel/VBox/ComputerButton
@onready var btn_phone: Button = $CenterArea/SettingsPanel/VBox/PhoneButton
@onready var btn_auto: Button = $CenterArea/SettingsPanel/VBox/AutoButton
@onready var settings_status_label: Label = $CenterArea/SettingsPanel/VBox/StatusLabel

var _pvp_panel: PanelContainer
var _room_code_label: Label
var _room_status_label: Label
var _code_input: LineEdit
var _btn_create_room: Button
var _btn_join_room: Button
var _btn_cancel_room: Button


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	NetworkManager.leave_room()

	# Upgrade Versus button to active PvP Mode (BO3)
	btn_versus.text = "PVP MODE   (1v1 · BO3)"
	btn_versus.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0, 1.0))

	btn_play.pressed.connect(func():
		SoundManager.play("ui_click")
		_show_mode_panel()
	)
	btn_char.pressed.connect(func():
		SoundManager.play("ui_click")
		_show_char_panel()
	)
	btn_quit.pressed.connect(_on_quit_pressed)
	btn_settings.pressed.connect(func():
		SoundManager.play("ui_click")
		_show_settings_panel()
	)
	btn_computer.pressed.connect(func(): _set_control_mode(GameState.ControlMode.COMPUTER))
	btn_phone.pressed.connect(func(): _set_control_mode(GameState.ControlMode.PHONE))
	btn_auto.pressed.connect(func(): _set_control_mode(GameState.ControlMode.AUTO))
	btn_settings_back.pressed.connect(func():
		SoundManager.play("ui_back")
		_show_home_panel()
	)

	btn_versus.pressed.connect(_on_pvp_pressed)
	btn_training.pressed.connect(_on_training_pressed)
	btn_endless.pressed.connect(_on_endless_pressed)
	btn_mode_back.pressed.connect(func():
		SoundManager.play("ui_back")
		_show_home_panel()
	)

	var portrait_path: String = GameState.CHARACTERS["killua"]["portrait"]
	if ResourceLoader.exists(portrait_path):
		killua_portrait.texture = load(portrait_path) as Texture2D
	btn_gojo.pressed.connect(_select_character.bind("gojo"))
	btn_killua.pressed.connect(_select_character.bind("killua"))
	btn_locked2.pressed.connect(func():
		SoundManager.play("ui_back")
		_set_status("Character locked — coming soon!")
	)
	btn_char_back.pressed.connect(func():
		SoundManager.play("ui_back")
		_show_home_panel()
	)

	_build_pvp_panel()

	NetworkManager.room_created.connect(_on_room_created)
	NetworkManager.room_join_started.connect(_on_room_join_started)
	NetworkManager.room_connected.connect(_on_room_connected)
	NetworkManager.connection_failed.connect(_on_connection_failed)

	_update_selected_character_ui()
	_show_home_panel()
	if not GameState.menu_notice.is_empty():
		_set_status(GameState.menu_notice)
		GameState.menu_notice = ""


func _build_pvp_panel() -> void:
	_pvp_panel = PanelContainer.new()
	_pvp_panel.name = "PvpPanel"
	_pvp_panel.custom_minimum_size = Vector2(320, 0)
	_pvp_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.12, 0.94)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.38, 0.92, 1.0, 0.85)
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_left = 3
	style.corner_radius_bottom_right = 3
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	_pvp_panel.add_theme_stylebox_override("panel", style)
	center_area.add_child(_pvp_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	_pvp_panel.add_child(vb)

	var title := Label.new()
	title.text = "PVP ROOM · BEST OF 3 (NO TIME LIMIT)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(0.42, 0.94, 1.0, 1.0))
	vb.add_child(title)

	_btn_create_room = Button.new()
	_btn_create_room.text = "CREATE ROOM"
	_btn_create_room.add_theme_font_size_override("font_size", 10)
	_btn_create_room.pressed.connect(_on_create_room_pressed)
	vb.add_child(_btn_create_room)

	_room_code_label = Label.new()
	_room_code_label.text = ""
	_room_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_code_label.add_theme_font_size_override("font_size", 16)
	_room_code_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42, 1.0))
	_room_code_label.visible = false
	vb.add_child(_room_code_label)

	var sep := HSeparator.new()
	vb.add_child(sep)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 6)
	vb.add_child(join_row)

	_code_input = LineEdit.new()
	_code_input.placeholder_text = "Enter 6-digit code..."
	_code_input.max_length = 6
	_code_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_input.add_theme_font_size_override("font_size", 11)
	_code_input.text_submitted.connect(func(_t): _on_join_room_pressed())
	join_row.add_child(_code_input)

	_btn_join_room = Button.new()
	_btn_join_room.text = "JOIN ROOM"
	_btn_join_room.add_theme_font_size_override("font_size", 10)
	_btn_join_room.pressed.connect(_on_join_room_pressed)
	join_row.add_child(_btn_join_room)

	_room_status_label = Label.new()
	_room_status_label.text = "Create a room or enter a 6-digit room code to play 1v1."
	_room_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_room_status_label.add_theme_font_size_override("font_size", 8)
	_room_status_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.98, 1.0))
	vb.add_child(_room_status_label)

	_btn_cancel_room = Button.new()
	_btn_cancel_room.text = "< BACK"
	_btn_cancel_room.add_theme_font_size_override("font_size", 9)
	_btn_cancel_room.pressed.connect(func():
		SoundManager.play("ui_back")
		NetworkManager.leave_room()
		_reset_pvp_ui()
		_show_mode_panel()
	)
	vb.add_child(_btn_cancel_room)


func _reset_pvp_ui() -> void:
	if _room_code_label:
		_room_code_label.visible = false
		_room_code_label.text = ""
	if _btn_create_room:
		_btn_create_room.disabled = false
	if _btn_join_room:
		_btn_join_room.disabled = false
	if _code_input:
		_code_input.editable = true
	if _room_status_label:
		_room_status_label.text = "Create a room or enter a 6-digit room code to play 1v1."


func _show_home_panel() -> void:
	home_panel.visible = true
	mode_panel.visible = false
	char_panel.visible = false
	settings_panel.visible = false
	if _pvp_panel:
		_pvp_panel.visible = false
	_set_status("")
	btn_play.grab_focus()


func _show_mode_panel() -> void:
	home_panel.visible = false
	mode_panel.visible = true
	char_panel.visible = false
	settings_panel.visible = false
	if _pvp_panel:
		_pvp_panel.visible = false
	_set_status("Choose a game mode")
	btn_versus.grab_focus()


func _show_char_panel() -> void:
	home_panel.visible = false
	mode_panel.visible = false
	char_panel.visible = true
	settings_panel.visible = false
	if _pvp_panel:
		_pvp_panel.visible = false
	_set_status("Select your fighter")
	btn_gojo.grab_focus()


func _show_pvp_panel() -> void:
	home_panel.visible = false
	mode_panel.visible = false
	char_panel.visible = false
	settings_panel.visible = false
	if _pvp_panel:
		_pvp_panel.visible = true
	_reset_pvp_ui()
	_set_status("PvP 1v1 · First to 2 rounds · No time limit")
	if _btn_create_room:
		_btn_create_room.grab_focus()


func _show_settings_panel() -> void:
	home_panel.visible = false
	mode_panel.visible = false
	char_panel.visible = false
	settings_panel.visible = true
	if _pvp_panel:
		_pvp_panel.visible = false
	_update_settings_ui()
	_set_status("")
	btn_computer.grab_focus()


func _set_control_mode(mode: GameState.ControlMode) -> void:
	SoundManager.play("ui_click")
	GameState.set_control_mode(mode)
	_update_settings_ui()


func _update_settings_ui() -> void:
	settings_status_label.text = "Selected: " + GameState.get_control_mode_name()
	btn_computer.text = "COMPUTER  ✓" if GameState.control_mode == GameState.ControlMode.COMPUTER else "COMPUTER"
	btn_phone.text = "PHONE  ✓" if GameState.control_mode == GameState.ControlMode.PHONE else "PHONE"
	btn_auto.text = "AUTO  ✓" if GameState.control_mode == GameState.ControlMode.AUTO else "AUTO"


func _on_pvp_pressed() -> void:
	SoundManager.play("ui_click")
	_show_pvp_panel()


func _on_create_room_pressed() -> void:
	SoundManager.play("ui_click")
	NetworkManager.create_room()


func _on_join_room_pressed() -> void:
	SoundManager.play("ui_click")
	if _code_input:
		NetworkManager.join_room(_code_input.text)


func _on_room_created(code: String) -> void:
	if _room_code_label:
		_room_code_label.text = "ROOM CODE:  %s" % code
		_room_code_label.visible = true
	if _btn_create_room:
		_btn_create_room.disabled = true
	if _btn_join_room:
		_btn_join_room.disabled = true
	if _code_input:
		_code_input.editable = false
	if _room_status_label:
		_room_status_label.text = "Waiting for another player to enter code %s..." % code


func _on_room_join_started(code: String) -> void:
	if _btn_create_room:
		_btn_create_room.disabled = true
	if _btn_join_room:
		_btn_join_room.disabled = true
	if _code_input:
		_code_input.editable = false
	if _room_status_label:
		_room_status_label.text = "Searching for and connecting to room %s..." % code


func _on_room_connected(_is_host: bool) -> void:
	SoundManager.play("round_start")
	GameState.selected_mode = GameState.GameMode.PVP
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_connection_failed(reason: String) -> void:
	SoundManager.play("ui_back")
	_reset_pvp_ui()
	if _room_status_label:
		_room_status_label.text = reason
	_set_status(reason)


func _on_training_pressed() -> void:
	SoundManager.play("ui_click")
	GameState.selected_mode = GameState.GameMode.TRAINING
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_endless_pressed() -> void:
	SoundManager.play("ui_back")
	_set_status("Endless Mode is a placeholder — coming soon!")


func _select_character(id: String) -> void:
	SoundManager.play("ui_click")
	GameState.selected_character = id
	_update_selected_character_ui()
	_set_status("Selected: " + String(GameState.CHARACTERS[id]["name"]))


func _update_selected_character_ui() -> void:
	var info: Dictionary = GameState.CHARACTERS.get(GameState.selected_character, GameState.CHARACTERS["gojo"])
	if selected_char_label:
		selected_char_label.text = "FIGHTER: " + String(info["name"])
	btn_gojo.text = "SELECTED" if GameState.selected_character == "gojo" else "SELECT"
	btn_killua.text = "SELECTED" if GameState.selected_character == "killua" else "SELECT"


func _set_status(msg: String) -> void:
	if status_label:
		status_label.text = msg


func _on_quit_pressed() -> void:
	SoundManager.play("ui_back")
	NetworkManager.leave_room()
	get_tree().quit()
