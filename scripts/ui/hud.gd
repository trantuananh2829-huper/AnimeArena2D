extends CanvasLayer

@export var player_path: NodePath

@onready var dash_bar: ProgressBar = $Root/TopLeftPanel/HBox/InfoVBox/DashBar
@onready var dash_status_label: Label = $Root/TopLeftPanel/HBox/InfoVBox/DashRow/DashStatus
@onready var location_label: Label = $Root/LocationTag/LocationLabel
@onready var reticle: Sprite2D = $AimReticle
@onready var combo_panel: PanelContainer = $Root/ComboPanel
@onready var info_vbox: VBoxContainer = $Root/TopLeftPanel/HBox/InfoVBox
@onready var top_left_panel: PanelContainer = $Root/TopLeftPanel
@onready var hint_label: Label = $Root/ControlsHint/HintLabel
@onready var root_control: Control = $Root

# Baked from Patch block `patch/pixel-effects` (`ui/combo-counter`)
const COMBO_TEXTURES: Array[Texture2D] = [
	preload("res://assets/sprites/vfx/vfx_combo_1.png"),
	preload("res://assets/sprites/vfx/vfx_combo_2.png"),
	preload("res://assets/sprites/vfx/vfx_combo_3.png"),
	preload("res://assets/sprites/vfx/vfx_combo_4.png"),
	preload("res://assets/sprites/vfx/vfx_combo_5.png"),
	preload("res://assets/sprites/vfx/vfx_combo_6.png"),
	preload("res://assets/sprites/vfx/vfx_combo_7.png"),
	preload("res://assets/sprites/vfx/vfx_combo_8.png"),
	preload("res://assets/sprites/vfx/vfx_combo_9.png"),
	preload("res://assets/sprites/vfx/vfx_combo_10.png"),
	preload("res://assets/sprites/vfx/vfx_combo_11.png"),
	preload("res://assets/sprites/vfx/vfx_combo_12.png"),
]
const COMBO_FRAMES := 16
const COMBO_ANIM_DURATION := 1.45
const COMBO_RESET_TIME := 2.4

# Baked from Patch block `patch/pixel-effects` (`ui/health-bar-hit`, 21 fill states 0%..100%)
const TEX_HP_BAR_STATES := preload("res://assets/sprites/vfx/vfx_hp_bar_states.png")
const HP_BAR_FRAME_W := 136
const HP_BAR_FRAME_H := 28
const HP_BAR_STEPS := 21

# Indexed by the player's existing blue, red and purple cooldown slots.
const SLOT_KEYS := ["Q/1", "E/2", "R/3"]
const GOJO_SKILLS: Array[Dictionary] = [
	{"name": "Blue", "short": "BLUE", "touch": "BLUE", "color": Color(0.32, 0.88, 1.0)},
	{"name": "Red", "short": "RED", "touch": "RED", "color": Color(1.0, 0.28, 0.34)},
	{"name": "Purple", "short": "PURPLE", "touch": "PURP", "color": Color(0.82, 0.38, 1.0)},
]
const KILLUA_SKILLS: Array[Dictionary] = [
	{"name": "Thunder Palm", "short": "PALM", "touch": "PALM", "color": Color(0.30, 0.95, 1.0)},
	{"name": "Godspeed", "short": "SPEED", "touch": "SPEED", "color": Color(1.0, 0.88, 0.30)},
	{"name": "Whirlwind", "short": "WHIRL", "touch": "WHIRL", "color": Color(0.76, 0.56, 1.0)},
]
var _skills: Array[Dictionary] = []
@onready var portrait: TextureRect = $Root/TopLeftPanel/HBox/Portrait
@onready var char_name: Label = $Root/TopLeftPanel/HBox/InfoVBox/NameRow/CharName
@onready var dash_label: Label = $Root/TopLeftPanel/HBox/InfoVBox/DashRow/DashLabel

const MOBILE_CONTROLS_SCRIPT := preload("res://scripts/ui/mobile_controls.gd")

var _player: GojoPlayer
var _opponent: GojoPlayer
var _mobile_controls: MobileControls
var _skill_hotbar: HBoxContainer
var _touch_toggle_btn: Button
var _sfx_toggle_btn: Button
var _settings_panel: PanelContainer
var _control_mode_label: Label

# PvP HUD nodes
var _pvp_score_panel: PanelContainer
var _pvp_score_label: Label
var _opp_hp_panel: PanelContainer
var _opp_hp_bar: ProgressBar
var _opp_hp_label: Label
var _banner_panel: PanelContainer
var _banner_label: Label
var _result_panel: PanelContainer
var _result_title: Label
var _result_sub: Label
var _rematch_btn: Button
var _menu_btn: Button

signal rematch_requested()
signal main_menu_requested()
var _combo_sprite: Sprite2D
var _combo_hits: int = 0
var _combo_reset_timer: float = 0.0
var _combo_anim_elapsed: float = 0.0
var _combo_playing: bool = false

var _hp_bar_rect: TextureRect
var _hp_bar_atlas: AtlasTexture
var _hp_label: Label
var _last_hp: int = -1
var _hp_hit_flash: float = 0.0
var _skill_bars: Array[ProgressBar] = []
var _skill_status_labels: Array[Label] = []


func _ready() -> void:
	if location_label:
		location_label.text = "SHIBUYA · " + GameState.get_mode_name()
	if combo_panel:
		combo_panel.visible = false
	_build_hp_bar()
	_build_mobile_controls()
	_build_quick_toggles()
	if GameState.selected_mode == GameState.GameMode.PVP:
		_build_pvp_hud()

	_combo_sprite = Sprite2D.new()
	_combo_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_combo_sprite.hframes = COMBO_FRAMES
	_combo_sprite.scale = Vector2(0.78, 0.78)
	_combo_sprite.z_index = 40
	_combo_sprite.visible = false
	add_child(_combo_sprite)
	_position_combo_sprite()

	var initial_player: GojoPlayer
	if not player_path.is_empty():
		initial_player = get_node_or_null(player_path) as GojoPlayer
	bind_player(initial_player)


func bind_player(player: GojoPlayer) -> void:
	if is_instance_valid(player) and player == _player:
		return
	if is_instance_valid(_player):
		if _player.dash_cooldown_changed.is_connected(_on_dash_cooldown_changed):
			_player.dash_cooldown_changed.disconnect(_on_dash_cooldown_changed)
		if _player.attack_landed.is_connected(_on_attack_landed):
			_player.attack_landed.disconnect(_on_attack_landed)
		if _player.hp_changed.is_connected(_on_hp_changed):
			_player.hp_changed.disconnect(_on_hp_changed)
		if _player.skill_cooldown_changed.is_connected(_on_skill_cooldown_changed):
			_player.skill_cooldown_changed.disconnect(_on_skill_cooldown_changed)
	_player = player
	_last_hp = -1
	_hp_hit_flash = 0.0
	_hp_bar_rect.modulate = Color.WHITE
	_combo_playing = false
	_combo_hits = 0
	_combo_reset_timer = 0.0
	_combo_sprite.hide()
	if _skill_hotbar:
		root_control.remove_child(_skill_hotbar)
		_skill_hotbar.queue_free()
		_skill_hotbar = null
		_skill_status_labels.clear()
		_skill_bars.clear()

	top_left_panel.visible = is_instance_valid(_player)
	if is_instance_valid(_player):
		var id := _player.get_fighter_id()
		var character: Dictionary = GameState.CHARACTERS.get(id, {})
		_skills = KILLUA_SKILLS if id == "killua" else GOJO_SKILLS
		char_name.text = _fighter_name(id)
		dash_label.text = "LIMITLESS DASH" if id == "gojo" else "DASH"
		var portrait_path: String = character.get("portrait", "res://assets/sprites/%s/%s_portrait.png" % [id, id])
		portrait.texture = load(portrait_path) if ResourceLoader.exists(portrait_path) else null
		if portrait.texture == null and _player.anim_sprite and _player.anim_sprite.sprite_frames:
			var sprite := _player.anim_sprite
			if sprite.sprite_frames.has_animation(sprite.animation) and sprite.sprite_frames.get_frame_count(sprite.animation) > 0:
				portrait.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
		hint_label.text = "LMB: Combo | Q/1: %s | E/2: %s | R/3: %s | SPACE: Dash" % [
			_skills[0]["name"], _skills[1]["name"], _skills[2]["name"]]
		_build_skill_hotbar()
		_player.dash_cooldown_changed.connect(_on_dash_cooldown_changed)
		_player.attack_landed.connect(_on_attack_landed)
		_player.hp_changed.connect(_on_hp_changed)
		_player.skill_cooldown_changed.connect(_on_skill_cooldown_changed)
		_on_hp_changed(_player.current_hp, _player.max_hp)
	_mobile_controls.bind_player(_player, _skills)
	_on_dash_cooldown_changed(0.0, 1.0)
	for i in range(_skill_bars.size()):
		_on_skill_cooldown_changed(i, 0.0, 1.0)
	_refresh_touch_mode_ui()


func _fighter_name(id: String) -> String:
	var character: Dictionary = GameState.CHARACTERS.get(id, {})
	return character.get("name", "KILLUA ZOLDYCK" if id == "killua" else id.to_upper())


func bind_pvp_opponent(opponent: GojoPlayer) -> void:
	if is_instance_valid(_opponent) and _opponent.hp_changed.is_connected(_on_opponent_hp_changed):
		_opponent.hp_changed.disconnect(_on_opponent_hp_changed)
	_opponent = opponent
	if _opp_hp_panel:
		_opp_hp_panel.visible = is_instance_valid(_opponent)
	if is_instance_valid(_opponent):
		_opponent.hp_changed.connect(_on_opponent_hp_changed)
		_on_opponent_hp_changed(_opponent.current_hp, _opponent.max_hp)


func _build_mobile_controls() -> void:
	if root_control == null:
		return
	_mobile_controls = MOBILE_CONTROLS_SCRIPT.new()
	_mobile_controls.name = "MobileControls"
	root_control.add_child(_mobile_controls)
	_mobile_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_quick_toggles() -> void:
	if root_control == null:
		return
	var row := HBoxContainer.new()
	row.name = "QuickToggles"
	row.anchor_left = 0.0
	row.anchor_top = 0.0
	row.offset_left = 8.0
	row.offset_top = 90.0
	row.add_theme_constant_override("separation", 4)
	root_control.add_child(row)

	_touch_toggle_btn = Button.new()
	_touch_toggle_btn.text = "TOUCH: OFF"
	_touch_toggle_btn.focus_mode = Control.FOCUS_NONE
	_touch_toggle_btn.add_theme_font_size_override("font_size", 7)
	_touch_toggle_btn.pressed.connect(_on_toggle_touch)
	row.add_child(_touch_toggle_btn)

	_sfx_toggle_btn = Button.new()
	_sfx_toggle_btn.text = "SFX: ON"
	_sfx_toggle_btn.focus_mode = Control.FOCUS_NONE
	_sfx_toggle_btn.add_theme_font_size_override("font_size", 7)
	_sfx_toggle_btn.pressed.connect(_on_toggle_sfx)
	row.add_child(_sfx_toggle_btn)


func _on_toggle_touch() -> void:
	SoundManager.play("ui_click")
	var next_mode := GameState.ControlMode.COMPUTER if GameState.is_touch_controls_active() else GameState.ControlMode.PHONE
	GameState.set_control_mode(next_mode)
	_refresh_touch_mode_ui()


func _on_toggle_sfx() -> void:
	SoundManager.muted = not SoundManager.muted
	if _sfx_toggle_btn:
		_sfx_toggle_btn.text = "SFX: OFF" if SoundManager.muted else "SFX: ON"
	if not SoundManager.muted:
		SoundManager.play("ui_click")


func _refresh_touch_mode_ui() -> void:
	var touch_on := GameState.is_touch_controls_active()
	if _mobile_controls:
		_mobile_controls.visible = touch_on and is_instance_valid(_player)
	if _skill_hotbar:
		_skill_hotbar.visible = not touch_on
	if reticle:
		reticle.visible = not touch_on and (_result_panel == null or not _result_panel.visible)
	if hint_label:
		hint_label.get_parent().visible = not touch_on and is_instance_valid(_player)
	if _touch_toggle_btn:
		_touch_toggle_btn.text = "CONTROLS: TOUCH" if touch_on else "CONTROLS: PC"
		_touch_toggle_btn.tooltip_text = "Quickly switch control schemes. You can also change this in Settings from the main menu."
	if touch_on or (_result_panel != null and _result_panel.visible):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


func _build_pvp_hud() -> void:
	if root_control == null:
		return

	# Top-center BO3 Scoreboard (No time limit)
	_pvp_score_panel = PanelContainer.new()
	_pvp_score_panel.anchor_left = 0.5
	_pvp_score_panel.anchor_right = 0.5
	_pvp_score_panel.offset_left = -112.0
	_pvp_score_panel.offset_right = 112.0
	_pvp_score_panel.offset_top = 6.0
	_pvp_score_panel.offset_bottom = 32.0
	var s_style := StyleBoxFlat.new()
	s_style.bg_color = Color(0.04, 0.05, 0.12, 0.9)
	s_style.border_width_left = 1
	s_style.border_width_top = 1
	s_style.border_width_right = 1
	s_style.border_width_bottom = 1
	s_style.border_color = Color(0.38, 0.92, 1.0, 0.85)
	s_style.corner_radius_top_left = 3
	s_style.corner_radius_top_right = 3
	s_style.corner_radius_bottom_left = 3
	s_style.corner_radius_bottom_right = 3
	_pvp_score_panel.add_theme_stylebox_override("panel", s_style)
	root_control.add_child(_pvp_score_panel)

	_pvp_score_label = Label.new()
	_pvp_score_label.text = "P1  ○ ○   |   ROUND 1   |   ○ ○  P2"
	_pvp_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pvp_score_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pvp_score_label.add_theme_font_size_override("font_size", 9)
	_pvp_score_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))
	_pvp_score_panel.add_child(_pvp_score_label)

	# Top-right Opponent HP Panel
	_opp_hp_panel = PanelContainer.new()
	_opp_hp_panel.anchor_left = 1.0
	_opp_hp_panel.anchor_right = 1.0
	_opp_hp_panel.offset_left = -170.0
	_opp_hp_panel.offset_right = -8.0
	_opp_hp_panel.offset_top = 34.0
	_opp_hp_panel.offset_bottom = 66.0
	var o_style := StyleBoxFlat.new()
	o_style.bg_color = Color(0.06, 0.04, 0.1, 0.88)
	o_style.border_width_left = 1
	o_style.border_width_top = 1
	o_style.border_width_right = 1
	o_style.border_width_bottom = 1
	o_style.border_color = Color(1.0, 0.32, 0.48, 0.85)
	o_style.content_margin_left = 6.0
	o_style.content_margin_right = 6.0
	o_style.content_margin_top = 3.0
	o_style.content_margin_bottom = 4.0
	_opp_hp_panel.add_theme_stylebox_override("panel", o_style)
	root_control.add_child(_opp_hp_panel)

	var ovb := VBoxContainer.new()
	ovb.add_theme_constant_override("separation", 2)
	_opp_hp_panel.add_child(ovb)

	_opp_hp_label = Label.new()
	_opp_hp_label.text = "OPPONENT  500 / 500"
	_opp_hp_label.add_theme_font_size_override("font_size", 8)
	_opp_hp_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.65, 1.0))
	ovb.add_child(_opp_hp_label)

	_opp_hp_bar = ProgressBar.new()
	_opp_hp_bar.custom_minimum_size = Vector2(0, 8)
	_opp_hp_bar.show_percentage = false
	_opp_hp_bar.value = 100.0
	var obg := StyleBoxFlat.new()
	obg.bg_color = Color(0.12, 0.05, 0.1, 0.95)
	_opp_hp_bar.add_theme_stylebox_override("background", obg)
	var ofill := StyleBoxFlat.new()
	ofill.bg_color = Color(1.0, 0.25, 0.4, 1.0)
	_opp_hp_bar.add_theme_stylebox_override("fill", ofill)
	ovb.add_child(_opp_hp_bar)

	# Center Round / K.O. Banner
	_banner_panel = PanelContainer.new()
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_top = 0.5
	_banner_panel.anchor_right = 0.5
	_banner_panel.anchor_bottom = 0.5
	_banner_panel.offset_left = -150.0
	_banner_panel.offset_right = 150.0
	_banner_panel.offset_top = -24.0
	_banner_panel.offset_bottom = 24.0
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b_style := StyleBoxFlat.new()
	b_style.bg_color = Color(0.04, 0.04, 0.1, 0.9)
	b_style.border_width_top = 2
	b_style.border_width_bottom = 2
	b_style.border_color = Color(0.42, 0.95, 1.0, 0.95)
	_banner_panel.add_theme_stylebox_override("panel", b_style)
	root_control.add_child(_banner_panel)

	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 15)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.9, 1.0))
	_banner_panel.add_child(_banner_label)

	# Final Match Result Panel (BO3 Winner)
	_result_panel = PanelContainer.new()
	_result_panel.anchor_left = 0.5
	_result_panel.anchor_top = 0.5
	_result_panel.anchor_right = 0.5
	_result_panel.anchor_bottom = 0.5
	_result_panel.offset_left = -130.0
	_result_panel.offset_right = 130.0
	_result_panel.offset_top = -64.0
	_result_panel.offset_bottom = 64.0
	_result_panel.visible = false
	var r_style := StyleBoxFlat.new()
	r_style.bg_color = Color(0.05, 0.05, 0.13, 0.96)
	r_style.border_width_left = 2
	r_style.border_width_top = 2
	r_style.border_width_right = 2
	r_style.border_width_bottom = 2
	r_style.border_color = Color(0.42, 0.95, 1.0, 0.95)
	r_style.content_margin_left = 12.0
	r_style.content_margin_right = 12.0
	r_style.content_margin_top = 10.0
	r_style.content_margin_bottom = 10.0
	_result_panel.add_theme_stylebox_override("panel", r_style)
	root_control.add_child(_result_panel)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 8)
	rvb.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_panel.add_child(rvb)

	_result_title = Label.new()
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_size_override("font_size", 18)
	rvb.add_child(_result_title)

	_result_sub = Label.new()
	_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_sub.add_theme_font_size_override("font_size", 10)
	_result_sub.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0, 1.0))
	rvb.add_child(_result_sub)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	rvb.add_child(btn_row)

	_rematch_btn = Button.new()
	_rematch_btn.text = "REMATCH"
	_rematch_btn.add_theme_font_size_override("font_size", 9)
	_rematch_btn.pressed.connect(func():
		SoundManager.play("ui_click")
		rematch_requested.emit()
	)
	btn_row.add_child(_rematch_btn)

	_menu_btn = Button.new()
	_menu_btn.text = "MAIN MENU"
	_menu_btn.add_theme_font_size_override("font_size", 9)
	_menu_btn.pressed.connect(func():
		SoundManager.play("ui_back")
		main_menu_requested.emit()
	)
	btn_row.add_child(_menu_btn)


func update_pvp_score(round_num: int, p1_wins: int, p2_wins: int) -> void:
	if _pvp_score_label == null:
		return
	var p1_pips := ("●" if p1_wins >= 1 else "○") + " " + ("●" if p1_wins >= 2 else "○")
	var p2_pips := ("●" if p2_wins >= 1 else "○") + " " + ("●" if p2_wins >= 2 else "○")
	_pvp_score_label.text = "P1  %s   |   ROUND %d   |   %s  P2" % [p1_pips, round_num, p2_pips]


func show_pvp_banner(text: String) -> void:
	if _banner_panel == null or _banner_label == null:
		return
	_banner_label.text = text
	_banner_panel.visible = not text.is_empty()


func show_pvp_result(did_win: bool, p1_wins: int, p2_wins: int, custom_sub: String = "") -> void:
	if _result_panel == null:
		return
	_result_title.text = "VICTORY!" if did_win else "DEFEAT"
	_result_title.add_theme_color_override("font_color", Color(0.38, 0.98, 0.65, 1.0) if did_win else Color(1.0, 0.32, 0.42, 1.0))
	_result_sub.text = custom_sub if not custom_sub.is_empty() else ("Final score: %d - %d" % [p1_wins, p2_wins])
	_result_panel.visible = true
	_refresh_touch_mode_ui()


func hide_pvp_result() -> void:
	if _result_panel:
		_result_panel.visible = false
	_refresh_touch_mode_ui()


func _on_opponent_hp_changed(cur_hp: int, max_hp: int) -> void:
	if _opp_hp_bar and max_hp > 0:
		_opp_hp_bar.value = clampf(float(cur_hp) / float(max_hp), 0.0, 1.0) * 100.0
	if _opp_hp_label and is_instance_valid(_opponent):
		_opp_hp_label.text = "%s  %d / %d" % [_fighter_name(_opponent.get_fighter_id()), cur_hp, max_hp]


func _build_hp_bar() -> void:
	if info_vbox == null:
		return
	if top_left_panel:
		top_left_panel.offset_right = 224.0
		top_left_panel.offset_bottom = 86.0

	var hp_row := HBoxContainer.new()
	var hp_title := Label.new()
	hp_title.text = "HP"
	hp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_title.add_theme_font_size_override("font_size", 8)
	hp_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.78, 1.0))
	hp_row.add_child(hp_title)

	_hp_label = Label.new()
	_hp_label.text = "500 / 500"
	_hp_label.add_theme_font_size_override("font_size", 8)
	_hp_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.48, 1.0))
	hp_row.add_child(_hp_label)

	_hp_bar_atlas = AtlasTexture.new()
	_hp_bar_atlas.atlas = TEX_HP_BAR_STATES
	_hp_bar_atlas.region = Rect2((HP_BAR_STEPS - 1) * HP_BAR_FRAME_W, 0, HP_BAR_FRAME_W, HP_BAR_FRAME_H)

	_hp_bar_rect = TextureRect.new()
	_hp_bar_rect.texture = _hp_bar_atlas
	_hp_bar_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hp_bar_rect.custom_minimum_size = Vector2(136, 22)
	_hp_bar_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hp_bar_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hp_bar_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	info_vbox.add_child(hp_row)
	info_vbox.add_child(_hp_bar_rect)
	info_vbox.move_child(hp_row, 1)
	info_vbox.move_child(_hp_bar_rect, 2)


func _build_skill_hotbar() -> void:
	if root_control == null:
		return

	var hbox := HBoxContainer.new()
	_skill_hotbar = hbox
	hbox.name = "SkillHotbar"
	hbox.anchor_left = 1.0
	hbox.anchor_top = 1.0
	hbox.anchor_right = 1.0
	hbox.anchor_bottom = 1.0
	hbox.offset_left = -226.0
	hbox.offset_top = -46.0
	hbox.offset_right = -8.0
	hbox.offset_bottom = -7.0
	hbox.add_theme_constant_override("separation", 5)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(hbox)

	for i in range(_skills.size()):
		var meta: Dictionary = _skills[i]
		var col: Color = meta["color"]

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(68, 36)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.05, 0.05, 0.12, 0.86)
		style.border_width_left = 1
		style.border_width_top = 1
		style.border_width_right = 1
		style.border_width_bottom = 1
		style.border_color = Color(col.r, col.g, col.b, 0.78)
		style.corner_radius_top_left = 2
		style.corner_radius_top_right = 2
		style.corner_radius_bottom_left = 2
		style.corner_radius_bottom_right = 2
		style.content_margin_left = 4.0
		style.content_margin_right = 4.0
		style.content_margin_top = 2.0
		style.content_margin_bottom = 3.0
		panel.add_theme_stylebox_override("panel", style)
		hbox.add_child(panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		panel.add_child(vb)

		var top_row := HBoxContainer.new()
		var key_lbl := Label.new()
		key_lbl.text = SLOT_KEYS[i]
		key_lbl.add_theme_font_size_override("font_size", 7)
		key_lbl.add_theme_color_override("font_color", Color(0.75, 0.8, 0.92, 0.9))
		key_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_row.add_child(key_lbl)

		var name_lbl := Label.new()
		name_lbl.text = String(meta["short"])
		name_lbl.add_theme_font_size_override("font_size", 7)
		name_lbl.add_theme_color_override("font_color", col)
		top_row.add_child(name_lbl)
		vb.add_child(top_row)

		var status_lbl := Label.new()
		status_lbl.text = "READY"
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status_lbl.add_theme_font_size_override("font_size", 8)
		status_lbl.add_theme_color_override("font_color", col)
		vb.add_child(status_lbl)

		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 4)
		bar.show_percentage = false
		bar.value = 100.0
		var bbg := StyleBoxFlat.new()
		bbg.bg_color = Color(0.08, 0.08, 0.16, 0.95)
		bar.add_theme_stylebox_override("background", bbg)
		var bfill := StyleBoxFlat.new()
		bfill.bg_color = col
		bar.add_theme_stylebox_override("fill", bfill)
		vb.add_child(bar)

		_skill_bars.append(bar)
		_skill_status_labels.append(status_lbl)


func _exit_tree() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _position_combo_sprite() -> void:
	if _combo_sprite == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	_combo_sprite.position = Vector2(vp_size.x - 86.0, 68.0)


func _process(delta: float) -> void:
	if reticle:
		reticle.position = get_viewport().get_mouse_position()

	if _combo_reset_timer > 0.0:
		_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
		if _combo_reset_timer <= 0.0:
			_combo_hits = 0

	if _combo_playing and _combo_sprite:
		_combo_anim_elapsed += delta
		if _combo_anim_elapsed >= COMBO_ANIM_DURATION:
			_combo_playing = false
			_combo_sprite.visible = false
		else:
			var t := clampf(_combo_anim_elapsed / COMBO_ANIM_DURATION, 0.0, 1.0)
			_combo_sprite.frame = clampi(int(floor(t * float(COMBO_FRAMES))), 0, COMBO_FRAMES - 1)


	if _hp_hit_flash > 0.0 and _hp_bar_rect:
		_hp_hit_flash = maxf(0.0, _hp_hit_flash - delta)
		if _hp_hit_flash > 0.0:
			_hp_bar_rect.modulate = Color(1.6, 0.85, 0.85, 1.0)
		else:
			_hp_bar_rect.modulate = Color.WHITE


func _on_hp_changed(cur_hp: int, max_hp: int) -> void:
	if _last_hp >= 0 and cur_hp < _last_hp:
		_hp_hit_flash = 0.16
	_last_hp = cur_hp
	if _hp_bar_atlas and max_hp > 0:
		var ratio := clampf(float(cur_hp) / float(max_hp), 0.0, 1.0)
		var step_idx := clampi(int(round(ratio * float(HP_BAR_STEPS - 1))), 0, HP_BAR_STEPS - 1)
		_hp_bar_atlas.region = Rect2(step_idx * HP_BAR_FRAME_W, 0, HP_BAR_FRAME_W, HP_BAR_FRAME_H)
	if _hp_label:
		_hp_label.text = "%d / %d" % [cur_hp, max_hp]


func _on_skill_cooldown_changed(skill_index: int, remaining: float, max_cd: float) -> void:
	if skill_index < 0 or skill_index >= _skill_bars.size():
		return
	if _mobile_controls:
		_mobile_controls.set_skill_cooldown(skill_index, remaining, max_cd)
	var bar := _skill_bars[skill_index]
	var lbl := _skill_status_labels[skill_index]
	var col: Color = _skills[skill_index]["color"]
	var ratio := 1.0 if max_cd <= 0.0 else clampf(1.0 - (remaining / max_cd), 0.0, 1.0)
	bar.value = ratio * 100.0
	if remaining <= 0.01:
		lbl.text = "READY"
		lbl.add_theme_color_override("font_color", col)
	else:
		lbl.text = "%.1fs" % remaining
		lbl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.86, 1.0))


func _on_attack_landed(_combo_step: int, is_heavy: bool) -> void:
	_combo_hits += 1
	_combo_reset_timer = COMBO_RESET_TIME
	_combo_anim_elapsed = 0.0
	_combo_playing = true

	if _combo_sprite:
		_position_combo_sprite()
		var idx := clampi(_combo_hits - 1, 0, COMBO_TEXTURES.size() - 1)
		_combo_sprite.texture = COMBO_TEXTURES[idx]
		_combo_sprite.hframes = COMBO_FRAMES
		_combo_sprite.frame = 0
		_combo_sprite.scale = Vector2(0.86, 0.86) if is_heavy else Vector2(0.76, 0.76)
		_combo_sprite.visible = true


func _on_dash_cooldown_changed(remaining: float, max_cd: float) -> void:
	if _mobile_controls:
		_mobile_controls.set_dash_cooldown(remaining)
	if dash_bar == null or dash_status_label == null:
		return
	var ratio := 1.0 if max_cd <= 0.0 else clampf(1.0 - (remaining / max_cd), 0.0, 1.0)
	dash_bar.value = ratio * 100.0
	if remaining <= 0.01:
		dash_status_label.text = "READY"
		dash_status_label.modulate = Color(0.42, 0.94, 1.0)
		dash_bar.modulate = Color(0.38, 0.92, 1.0)
	else:
		dash_status_label.text = "%.2fs" % remaining
		dash_status_label.modulate = Color(0.68, 0.72, 0.86)
		dash_bar.modulate = Color(0.32, 0.52, 0.85)
