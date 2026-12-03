extends Node2D

const TRAINING_DUMMY_SCENE := preload("res://scenes/world/training_dummy.tscn")
const TRAINING_SPAWN := Vector2(1440.0, 1020.0)
const MAIN_MENU_SCENE_PATH := "res://scenes/ui/main_menu.tscn"

const ARENA_CENTER := Vector2(1440.0, 960.0)
const P1_SPAWN := Vector2(1260.0, 960.0)
const P2_SPAWN := Vector2(1620.0, 960.0)
const WINS_TO_VICTORY := 2

var p1_node: GojoPlayer
@onready var arena_camera: Camera2D = $ArenaCamera
@onready var hud: CanvasLayer = $HUD

var _p2_node: GojoPlayer
var _current_round: int = 1
var _p1_wins: int = 0
var _p2_wins: int = 0
var _round_ending: bool = false
var _match_over: bool = false


func _ready() -> void:
	if GameState.selected_mode == GameState.GameMode.PVP:
		_setup_pvp_match()
		return
	p1_node = _spawn_fighter(GameState.selected_character, 1, true, TRAINING_SPAWN)
	if not p1_node:
		return
	arena_camera.set_target(p1_node)
	hud.bind_player(p1_node)
	if GameState.selected_mode == GameState.GameMode.TRAINING:
		_spawn_training_dummy()


func _spawn_fighter(id: String, slot: int, local: bool, spawn: Vector2) -> GojoPlayer:
	var scene: PackedScene
	if GameState.is_playable_character(id):
		var path: String = GameState.CHARACTERS[id]["scene"]
		if ResourceLoader.exists(path):
			scene = load(path) as PackedScene
	var instance := scene.instantiate() if scene else null
	var fighter := instance as GojoPlayer
	if not fighter:
		if instance:
			instance.free()
		GameState.menu_notice = "Could not load fighter: %s." % id
		_return_to_main_menu.call_deferred()
		return null
	fighter.name = "P%d" % slot
	fighter.player_slot = slot
	fighter.is_local_controlled = local
	fighter.position = spawn
	if GameState.selected_mode == GameState.GameMode.PVP:
		fighter.combat_locked = true
		fighter.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(fighter)
	return fighter


func _spawn_training_dummy() -> void:
	var dummy := TRAINING_DUMMY_SCENE.instantiate() as Node2D
	dummy.position = ARENA_CENTER
	add_child(dummy)

	var sparring = preload("res://scenes/world/sparring_dummy.tscn").instantiate()
	sparring.position = ARENA_CENTER + Vector2(112, 0)
	sparring.target = p1_node
	add_child(sparring)


func _setup_pvp_match() -> void:
	# A disconnect during scene change clears the roster before this node exists.
	if not NetworkManager.is_online or NetworkManager.p1_character.is_empty():
		GameState.menu_notice = "The room is no longer connected."
		_return_to_main_menu.call_deferred()
		return
	p1_node = _spawn_fighter(NetworkManager.p1_character, 1, NetworkManager.is_host, P1_SPAWN)
	if not p1_node:
		return
	_p2_node = _spawn_fighter(NetworkManager.p2_character, 2, not NetworkManager.is_host, P2_SPAWN)
	if not _p2_node:
		return
	p1_node.died.connect(_on_player_died)
	_p2_node.died.connect(_on_player_died)

	var local_p := p1_node if NetworkManager.is_host else _p2_node
	var remote_p := _p2_node if NetworkManager.is_host else p1_node
	arena_camera.set_target(local_p)
	hud.bind_player(local_p)
	hud.bind_pvp_opponent(remote_p)
	hud.rematch_requested.connect(_on_rematch_requested)
	hud.main_menu_requested.connect(_return_to_main_menu)
	NetworkManager.opponent_disconnected.connect(_on_opponent_disconnected)
	if NetworkManager.is_host:
		NetworkManager.both_arenas_ready.connect(_start_first_round, CONNECT_ONE_SHOT)
	NetworkManager.mark_arena_ready()


func _start_first_round() -> void:
	await get_tree().create_timer(0.35).timeout
	if is_inside_tree() and NetworkManager.is_online and not _match_over:
		_rpc_start_round.rpc(1, 0, 0)


func _clear_active_skills() -> void:
	for node in get_tree().get_nodes_in_group("active_skills"):
		if is_instance_valid(node):
			node.queue_free()


@rpc("authority", "call_local", "reliable")
func _rpc_start_round(round_num: int, p1_w: int, p2_w: int) -> void:
	_current_round = round_num
	_p1_wins = p1_w
	_p2_wins = p2_w
	_round_ending = false
	_match_over = false

	_clear_active_skills()
	p1_node.process_mode = Node.PROCESS_MODE_INHERIT
	_p2_node.process_mode = Node.PROCESS_MODE_INHERIT
	p1_node.reset_for_round(P1_SPAWN)
	p1_node.aim_direction = Vector2.RIGHT
	p1_node.combat_locked = true
	if _p2_node:
		_p2_node.reset_for_round(P2_SPAWN)
		_p2_node.aim_direction = Vector2.LEFT
		_p2_node.combat_locked = true

	if hud:
		hud.hide_pvp_result()
		hud.update_pvp_score(_current_round, _p1_wins, _p2_wins)
		hud.show_pvp_banner("ROUND %d" % _current_round)
	SoundManager.play("round_start", -1.0, 0.0)

	await get_tree().create_timer(1.1).timeout
	if not is_inside_tree() or _round_ending or _match_over:
		return
	if hud:
		hud.show_pvp_banner("FIGHT!")
	p1_node.combat_locked = false
	if _p2_node:
		_p2_node.combat_locked = false

	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree() or _round_ending or _match_over:
		return
	if hud:
		hud.show_pvp_banner("")


func _on_player_died(loser: GojoPlayer) -> void:
	if _round_ending or _match_over:
		return
	if not NetworkManager.is_online or not NetworkManager.is_host:
		return

	_round_ending = true
	var winner_slot := 2 if loser.player_slot == 1 else 1
	if winner_slot == 1:
		_p1_wins += 1
	else:
		_p2_wins += 1

	_rpc_round_finished.rpc(winner_slot, _p1_wins, _p2_wins, _current_round)

	if _p1_wins >= WINS_TO_VICTORY or _p2_wins >= WINS_TO_VICTORY:
		await get_tree().create_timer(1.8).timeout
		if is_inside_tree() and not _match_over and NetworkManager.is_online:
			_rpc_match_finished.rpc(winner_slot, _p1_wins, _p2_wins)
	else:
		await get_tree().create_timer(2.2).timeout
		if is_inside_tree() and not _match_over and NetworkManager.is_online:
			_rpc_start_round.rpc(_current_round + 1, _p1_wins, _p2_wins)


@rpc("authority", "call_local", "reliable")
func _rpc_round_finished(winner_slot: int, p1_w: int, p2_w: int, round_num: int) -> void:
	_round_ending = true
	_p1_wins = p1_w
	_p2_wins = p2_w
	p1_node.combat_locked = true
	if _p2_node:
		_p2_node.combat_locked = true

	SoundManager.play("ko", 0.0, 0.0)
	if hud:
		hud.update_pvp_score(round_num, _p1_wins, _p2_wins)
		hud.show_pvp_banner("K.O.!  P%d WINS ROUND %d" % [winner_slot, round_num])


@rpc("authority", "call_local", "reliable")
func _rpc_match_finished(winner_slot: int, p1_w: int, p2_w: int) -> void:
	_match_over = true
	p1_node.combat_locked = true
	if _p2_node:
		_p2_node.combat_locked = true

	var local_slot := 1 if (NetworkManager.is_host or not NetworkManager.is_online) else 2
	var did_win := (winner_slot == local_slot)
	SoundManager.play("victory" if did_win else "defeat", 0.0, 0.0)
	if hud:
		hud.show_pvp_banner("")
		hud.show_pvp_result(did_win, p1_w, p2_w)


func _on_rematch_requested() -> void:
	if not _match_over:
		return
	if not NetworkManager.is_online:
		_return_to_main_menu()
	elif NetworkManager.is_host:
		_rpc_start_round.rpc(1, 0, 0)
	else:
		_rpc_request_rematch.rpc_id(1)


@rpc("any_peer", "reliable")
func _rpc_request_rematch() -> void:
	if NetworkManager.is_host and _match_over:
		_rpc_start_round.rpc(1, 0, 0)


func _on_opponent_disconnected() -> void:
	if _match_over:
		GameState.menu_notice = "Your opponent left the room."
		_return_to_main_menu()
		return
	_match_over = true
	p1_node.combat_locked = true
	if _p2_node:
		_p2_node.combat_locked = true
	if hud:
		hud.show_pvp_banner("")
		hud.show_pvp_result(true, _p1_wins, _p2_wins, "Your opponent left the room.")


func _return_to_main_menu() -> void:
	NetworkManager.leave_room()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_return_to_main_menu()
