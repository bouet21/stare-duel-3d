class_name MatchController
extends Node3D

signal hud_message(title: String, subtitle: String, color: Color)
signal killfeed_event(text: String, color: Color)
signal structured_killfeed_event(killer_name: String, killer_role: int, victim_name: String, victim_role: int, weapon_label: String, is_headshot: bool, is_melee: bool, local_involvement: int)
signal hit_feedback(hit_type: String, damage: int, hit_world_pos: Vector3)
signal local_player_damaged(damage: int, new_hp: int, is_headshot: bool, attacker_pos: Vector3)
signal local_player_killed(killer_name: String, killer_role: int, weapon_label: String, is_headshot: bool, is_melee: bool)
signal match_state_changed
signal match_ended_stats(winner_peer_id: int, winner_name: String, scores_dict: Dictionary, stats_dict: Dictionary, target_goal: int)

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const BOT_NAMES: Array[String] = ["Bot Viper", "Bot Ghost", "Bot Pulse", "Bot Shadow", "Bot Nova"]

const BODY_SHOT_DAMAGE: int = 20
const HEADSHOT_DAMAGE: int = 50
const SHOOT_MAX_RANGE: float = 160.0
const ENTITY_MELEE_RANGE: float = 2.45
const ENTITY_MELEE_MIN_DOT: float = 0.35

# Line-of-sight freeze tuning: focused central elliptical gaze cone (peripheral screen edges do NOT freeze Entity!)
const LOS_MAX_DISTANCE: float = 75.0
const LOS_HALF_HFOV_RAD: float = deg_to_rad(28.0)   # 56 deg total horizontal central zone (was 114 deg edge-to-edge)
const LOS_HALF_VFOV_RAD: float = deg_to_rad(22.0)   # 44 deg total vertical central zone (was 86 deg)

var spawned_players: Dictionary = {} # peer_id (int) -> PlayerController
var _entity_peer_id: int = 0
var _entity_peer_ids: Array[int] = []
var _entity_frozen_map: Dictionary = {}    # entity_pid -> bool
var _entity_gaze_slow_map: Dictionary = {} # entity_pid -> bool
var _entity_tag_frz_map: Dictionary = {}   # entity_pid -> float
var _entity_tag_cd_map: Dictionary = {}    # entity_pid -> float
var _entity_currently_frozen: bool = false
var _entity_currently_gaze_slowed: bool = false
var _tag_freeze_timer: float = 0.0
var _tag_freeze_cd: float = 0.0
var _survive_stat_accum: float = 0.0
var _ping_cooldowns: Dictionary = {}       # peer_id -> float msec
var _last_world_shot_ms: Dictionary = {}   # shooter_id -> int msec (debounces multi-pellet shotgun SFX)
var _starting_next_round: bool = false
var _los_ray_query: PhysicsRayQueryParameters3D = null
var _last_shooter_killed_by_shooter: bool = false
var _last_killer_peer_id: int = 0
var _phase_timer_sync_accum: float = 0.0
var _loaded_map_id: int = -1
var _last_tag_map_id: int = -1
var _map_data: Dictionary = {}
var _hazard_zones: Array[Dictionary] = [] # { "pos": Vector3, "radius": float, "life": float, "owner_id": int, "owner_role": int, "tick_accum": float }

# Extra Game Modes state (Hot Potato, Coop Beacons, Blackout, Cursed Hill)
var _mode_props_root: Node3D = null
var _blackout_pulse_accum: float = 0.0
var _mode_obj_sync_accum: float = 0.0
var _coop_beacons: Array[Dictionary] = [] # { "pos": Vector3, "progress": float, "done": bool, "node": Node3D, "mat": StandardMaterial3D, "lbl": Label3D }
var _coop_revive_prog: Dictionary = {}    # downed_pid -> float
var _hill_points: Array[Vector3] = []
var _hill_index: int = 0
var _hill_pos: Vector3 = Vector3.ZERO
var _hill_rotate_timer: float = 0.0
var _hill_scores: Dictionary = {}         # peer_id -> float seconds
var _hill_visual: Node3D = null
var _hill_label: Label3D = null

# Dedicated random map pool for Pilla-Pilla & Patata Caliente (excludes Laboratorio Springs test map [7]!)
const TAG_RANDOM_MAP_POOL: Array[int] = [4, 5, 6, 8, 9, 10]

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var dir_light: DirectionalLight3D = $DirectionalLight3D
@onready var arena_builder: ArenaBuilder = $ArenaGeometry
@onready var players_container: Node3D = $Players
@onready var vfx_container: Node3D = $Vfx
@onready var spawn_shooter_a: Marker3D = $Spawns/SpawnShooterA
@onready var spawn_shooter_b: Marker3D = $Spawns/SpawnShooterB
@onready var spawn_entity: Marker3D = $Spawns/SpawnEntity


func _ready() -> void:
	NetworkManager.players_updated.connect(_on_players_updated)
	GameState.video_settings_changed.connect(_apply_arena_graphics)
	_apply_arena_graphics()


func _apply_arena_graphics() -> void:
	var is_blackout := GameState.is_blackout_mode()
	var is_deep := GameState.is_deep_blackout_mode()
	var potato := GameState.potato_shading
	var dyn_lights := GameState.dynamic_lights_enabled
	ArenaBuilder.apply_graphics_mode(potato)
	if dir_light != null:
		dir_light.shadow_enabled = GameState.shadows_enabled
		if is_deep:
			dir_light.light_energy = 0.004
		elif is_blackout:
			dir_light.light_energy = 0.035
		else:
			dir_light.light_energy = 1.22 if not dyn_lights else 0.95
	if world_env != null and world_env.environment != null:
		world_env.environment.glow_enabled = GameState.glow_enabled and not potato
		world_env.environment.fog_enabled = is_blackout or (not potato and GameState.graphics_preset >= 2)
		world_env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR if potato else Environment.TONE_MAPPER_ACES
		if is_deep:
			world_env.environment.background_mode = Environment.BG_COLOR
			world_env.environment.background_color = Color(0.002, 0.003, 0.006)
			world_env.environment.ambient_light_energy = 0.008
			world_env.environment.fog_light_color = Color(0.003, 0.004, 0.008)
			world_env.environment.fog_density = 0.056
		elif potato:
			world_env.environment.background_mode = Environment.BG_COLOR
			world_env.environment.background_color = Color(0.025, 0.034, 0.056)
			world_env.environment.ambient_light_energy = 0.05 if is_blackout else 0.68
			world_env.environment.fog_light_color = Color(0.035, 0.044, 0.072)
			world_env.environment.fog_density = 0.042 if is_blackout else 0.012
		else:
			world_env.environment.background_mode = Environment.BG_SKY
			world_env.environment.ambient_light_energy = 0.045 if is_blackout else (0.58 if not dyn_lights else 0.42)
			world_env.environment.fog_light_color = Color(0.052, 0.064, 0.098)
			world_env.environment.fog_density = 0.042 if is_blackout else 0.012
	_apply_arena_map_lights(is_blackout, is_deep, dyn_lights)


func _apply_arena_map_lights(is_blackout: bool, is_deep: bool, dyn_lights: bool = true) -> void:
	if arena_builder == null:
		return
	for node in arena_builder.find_children("*", "OmniLight3D", true, false):
		var ol := node as OmniLight3D
		if ol == null:
			continue
		if not ol.has_meta("base_energy"):
			ol.set_meta("base_energy", ol.light_energy)
		var base_e: float = float(ol.get_meta("base_energy"))
		if is_deep or (not dyn_lights):
			ol.visible = false
		elif is_blackout:
			ol.visible = true
			ol.light_energy = base_e * 0.25
		else:
			ol.visible = true
			ol.light_energy = base_e


func _exit_tree() -> void:
	_starting_next_round = false
	if NetworkManager.players_updated.is_connected(_on_players_updated):
		NetworkManager.players_updated.disconnect(_on_players_updated)
	if GameState.video_settings_changed.is_connected(_apply_arena_graphics):
		GameState.video_settings_changed.disconnect(_apply_arena_graphics)
	BulletImpactVfx.clear_all_holes()
	_cleanup_ai_bot_entries()


func _is_free_practice() -> bool:
	return NetworkManager.transport_mode == GameState.TransportMode.SOLO_PRACTICE and GameState.bot_fill_count <= 0


func _is_bot_id(pid: int) -> bool:
	return pid >= 8000 and pid < 9000


func _cleanup_ai_bot_entries() -> void:
	var removed := false
	for pid_var in NetworkManager.players.keys():
		var pid: int = int(pid_var)
		if _is_bot_id(pid):
			NetworkManager.players.erase(pid)
			removed = true
	if removed:
		NetworkManager.players_updated.emit()


func _host_sync_ai_bots() -> void:
	if not NetworkManager.is_host():
		return
	for pid_var in NetworkManager.players.keys():
		if _is_bot_id(int(pid_var)):
			NetworkManager.players.erase(int(pid_var))
	var human_count := NetworkManager.players.size()
	var wanted := clampi(GameState.bot_fill_count, 0, maxi(0, GameState.MAX_PLAYERS - human_count))
	for i in range(wanted):
		var bid := 8001 + i
		NetworkManager.players[bid] = {
			"name": BOT_NAMES[i % BOT_NAMES.size()],
			"role": GameState.Role.SHOOTER,
			"score": 0,
			"shooter_skin": (i + 1) % CharacterCatalog.SHOOTER_SKINS.size(),
			"entity_skin": (i + 2) % CharacterCatalog.ENTITY_SKINS.size(),
			"glove_skin": (i + 1) % CharacterCatalog.GLOVE_SKINS.size(),
			"knife_skin": i % GameState.KNIFE_SKINS.size(),
			"is_bot": true,
		}
	if wanted > 0:
		NetworkManager.players_updated.emit()


func _collect_bot_roster() -> Dictionary:
	var out: Dictionary = {}
	for pid_var in NetworkManager.players.keys():
		var pid: int = int(pid_var)
		if _is_bot_id(pid):
			out[pid] = (NetworkManager.players[pid] as Dictionary).duplicate(true)
	return out


func _ensure_map_loaded(map_id: int) -> void:
	if _loaded_map_id == map_id and not _map_data.is_empty():
		return
	_loaded_map_id = map_id
	_map_data = arena_builder.build_map(map_id)
	if _map_data.has("shooter_a"):
		spawn_shooter_a.global_transform = _map_data["shooter_a"]
	if _map_data.has("shooter_b"):
		spawn_shooter_b.global_transform = _map_data["shooter_b"]
	if _map_data.has("entity"):
		spawn_entity.global_transform = _map_data["entity"]
	_apply_arena_graphics()


func _unhandled_input(event: InputEvent) -> void:
	# In Solo Practice / Debug Lab (without AI bots), press G to swap instantly between Shooter and Entity!
	if not _is_free_practice():
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed(&"debug_toggle_role"):
		var local_p := get_local_player()
		if local_p == null or not local_p.is_alive:
			return
		var next_role := GameState.Role.ENTITY if local_p.role == GameState.Role.SHOOTER else GameState.Role.SHOOTER
		local_p.role = next_role
		local_p.is_frozen = false
		local_p._ability_cooldown = 0.0
		local_p.apply_role_appearance()
		if next_role == GameState.Role.ENTITY:
			hud_message.emit("MODO PRÁCTICA: EL ENTE", "Wallhack activo · [E] Habilidad · Click Izq cuerpo a cuerpo · [G] vuelve a Pistolero", Color(1.0, 0.25, 0.3))
		else:
			hud_message.emit("MODO PRÁCTICA: PISTOLERO", "[1/2] Arma/Cuchillo · [F] Inspeccionar · [Z] Ping · [G] cambia a El Ente", Color(0.4, 0.85, 1.0))


func start_match() -> void:
	_starting_next_round = false
	_clear_players()
	_ensure_map_loaded(GameState.selected_map_id)
	if NetworkManager.is_host():
		_host_sync_ai_bots()
		NetworkManager.reset_match_stats()
	_spawn_all_connected_players()
	if NetworkManager.is_host():
		GameState.current_round = 0
		for pid in NetworkManager.players.keys():
			NetworkManager.players[pid]["score"] = 0
		# Short delay ensures clients have finished instancing ArenaMap before Round 1 RPC
		await get_tree().create_timer(0.15).timeout
		if is_instance_valid(self) and is_inside_tree() and NetworkManager.is_host():
			_host_start_next_round()


func host_restart_match() -> void:
	if not NetworkManager.is_host():
		return
	_host_sync_ai_bots()
	NetworkManager.reset_match_stats()
	GameState.current_round = 0
	for pid in NetworkManager.players.keys():
		NetworkManager.players[pid]["score"] = 0
	_host_start_next_round()


func _clear_players() -> void:
	for child in players_container.get_children():
		players_container.remove_child(child)
		child.queue_free()
	spawned_players.clear()
	BulletImpactVfx.clear_all_holes()


func _spawn_all_connected_players() -> void:
	var peer_ids: Array = NetworkManager.players.keys()
	peer_ids.sort()
	for pid in peer_ids:
		_spawn_player_for_peer(int(pid))


func _spawn_player_for_peer(pid: int) -> void:
	if spawned_players.has(pid):
		return
	var player := PLAYER_SCENE.instantiate() as PlayerController
	player.name = str(pid)
	player.peer_id = pid
	player.is_ai_bot = _is_bot_id(pid)
	player.match_controller = self
	player.set_multiplayer_authority(1 if player.is_ai_bot else pid)
	players_container.add_child(player)
	spawned_players[pid] = player


func get_local_player() -> PlayerController:
	if multiplayer.multiplayer_peer == null:
		return null
	var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else -1
	return spawned_players.get(local_id, null) as PlayerController


func _on_players_updated() -> void:
	# Clean up players who disconnected mid-match (preserve Solo Practice dummies >= 9000)
	var removed_any := false
	var entity_left := false
	for pid in spawned_players.keys():
		if int(pid) >= 9000:
			continue
		if not NetworkManager.players.has(pid):
			var node: Node = spawned_players[pid]
			if is_instance_valid(node):
				if node.get_parent() != null:
					node.get_parent().remove_child(node)
				node.queue_free()
			spawned_players.erase(pid)
			removed_any = true
			if _entity_peer_ids.has(int(pid)):
				_entity_peer_ids.erase(int(pid))
				_entity_frozen_map.erase(int(pid))
				_entity_gaze_slow_map.erase(int(pid))
				_entity_tag_frz_map.erase(int(pid))
				_entity_tag_cd_map.erase(int(pid))
				_entity_peer_id = _entity_peer_ids[0] if not _entity_peer_ids.is_empty() else 0
				if _entity_peer_ids.is_empty():
					entity_left = true
	if removed_any and NetworkManager.is_host() and (GameState.current_phase == GameState.MatchPhase.LIVE or GameState.current_phase == GameState.MatchPhase.FREEZE_TIME):
		if not _is_free_practice() and NetworkManager.players.size() < 2:
			hud_message.emit("PARTIDA FINALIZADA", "Quedan menos de 2 jugadores · Volviendo al lobby...", Color(1.0, 0.72, 0.25))
			NetworkManager.host_return_to_lobby()
		elif entity_left:
			_host_end_round_draw("EL ENTE SE DESCONECTÓ")
		else:
			_host_evaluate_round_outcome()


func _physics_process(delta: float) -> void:
	if not NetworkManager.is_host():
		return
	if GameState.current_phase == GameState.MatchPhase.LOBBY or GameState.current_phase == GameState.MatchPhase.MATCH_END:
		return

	# Tick round/freeze timers on Host
	if not _is_free_practice():
		GameState.phase_timer = maxf(0.0, GameState.phase_timer - delta)
		_phase_timer_sync_accum += delta
		if _phase_timer_sync_accum >= 0.20:
			_phase_timer_sync_accum = 0.0
			_rpc_sync_timer.rpc(GameState.phase_timer, GameState.is_last_shooter_alert, _tag_freeze_timer, _tag_freeze_cd, GameState.blackout_xray_on)

	match GameState.current_phase:
		GameState.MatchPhase.FREEZE_TIME:
			if GameState.phase_timer <= 0.0:
				_host_enter_live_phase()
		GameState.MatchPhase.LIVE:
			_host_check_entity_observation(delta)
			_host_tick_hazard_zones(delta)
			_host_tick_special_modes(delta)
			if not _is_free_practice():
				_survive_stat_accum += delta
				if _survive_stat_accum >= 1.0:
					_survive_stat_accum -= 1.0
					for pid_v in spawned_players.keys():
						var sp_p := spawned_players[int(pid_v)] as PlayerController
						if sp_p != null and sp_p.is_alive and not sp_p.is_downed and sp_p.role == GameState.Role.SHOOTER:
							NetworkManager.record_stat_add(int(pid_v), "survive_sec", 1)
				if GameState.phase_timer <= 0.0:
					_host_handle_round_timeout()
		GameState.MatchPhase.ROUND_END:
			if GameState.phase_timer <= 0.0:
				_host_advance_after_round_end()


# ==============================================================================
# ROUND LIFECYCLE (HOST-AUTHORITATIVE)
# ==============================================================================
func _get_map_playable_bounds() -> Dictionary:
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	if arena_builder != null:
		for child in arena_builder.get_children():
			if child is StaticBody3D and not child.is_in_group(&"invisible_barrier"):
				var sb := child as StaticBody3D
				for sub in sb.get_children():
					if sub is CollisionShape3D and (sub as CollisionShape3D).shape is BoxShape3D:
						var bs := (sub as CollisionShape3D).shape as BoxShape3D
						# Main floor slabs define the playable footprint cleanly
						if bs.size.x >= 18.0 and bs.size.z >= 18.0 and sb.position.y <= 0.5:
							min_x = minf(min_x, sb.position.x - bs.size.x * 0.5)
							max_x = maxf(max_x, sb.position.x + bs.size.x * 0.5)
							min_z = minf(min_z, sb.position.z - bs.size.z * 0.5)
							max_z = maxf(max_z, sb.position.z + bs.size.z * 0.5)
	if min_x == INF:
		min_x = -24.0
		max_x = 24.0
		min_z = -20.0
		max_z = 20.0
	# Inset safely inside perimeter walls
	var inset := 3.4
	if max_x - min_x > inset * 2.5:
		min_x += inset
		max_x -= inset
	if max_z - min_z > inset * 2.5:
		min_z += inset
		max_z -= inset
	return {"min_x": min_x, "max_x": max_x, "min_z": min_z, "max_z": max_z}


func _probe_safe_spawn_at(world_x: float, world_z: float, max_y_allow: float, barrier_rids: Array[RID]) -> Dictionary:
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return {}
	var space := world.direct_space_state
	# Cast from sky down to find walkable floor surface (excluding invisible skybox ceiling!)
	var q_down := PhysicsRayQueryParameters3D.create(Vector3(world_x, 16.0, world_z), Vector3(world_x, -1.0, world_z), 1, barrier_rids)
	var hit := space.intersect_ray(q_down)
	if hit.is_empty():
		return {}
	var n: Vector3 = hit["normal"]
	if n.y < 0.90:
		return {}
	var hp: Vector3 = hit["position"]
	if hp.y < -0.2 or hp.y > max_y_allow:
		return {}
	var col_n := hit.get("collider", null) as Node
	if col_n != null and (col_n.is_in_group(&"invisible_barrier") or col_n.is_in_group(&"walkable_slope")):
		return {}

	var feet := hp + Vector3(0.0, 0.12, 0.0)
	# 1. Confirm solid floor footprint around feet (never spawn half off a ledge/pillar!)
	for off in [Vector3(0.85, 0.0, 0.0), Vector3(-0.85, 0.0, 0.0), Vector3(0.0, 0.0, 0.85), Vector3(0.0, 0.0, -0.85)]:
		var fq := PhysicsRayQueryParameters3D.create(feet + off + Vector3(0.0, 0.55, 0.0), feet + off - Vector3(0.0, 0.65, 0.0), 1, barrier_rids)
		var fh := space.intersect_ray(fq)
		if fh.is_empty() or absf((fh["position"] as Vector3).y - hp.y) > 0.35:
			return {}

	# 2. Confirm clear headroom (2.15m tall)
	var hq := PhysicsRayQueryParameters3D.create(feet + Vector3(0.0, 0.25, 0.0), feet + Vector3(0.0, 2.20, 0.0), 1, barrier_rids)
	if not space.intersect_ray(hq).is_empty():
		return {}

	# 3. Confirm horizontal capsule clearance (1.05m radius in 8 directions at ankles & head!)
	for h_y in [0.45, 1.55]:
		var center := feet + Vector3(0.0, h_y, 0.0)
		for i in range(8):
			var a := float(i) * (TAU / 8.0)
			var dir := Vector3(cos(a), 0.0, sin(a))
			var rq := PhysicsRayQueryParameters3D.create(center, center + dir * 1.05, 1, barrier_rids)
			if not space.intersect_ray(rq).is_empty():
				return {}

	# Face toward arena center cleanly
	var to_center := Vector3(-feet.x, 0.0, -feet.z)
	var yaw := atan2(-to_center.x, -to_center.z) if to_center.length_squared() > 0.25 else 0.0
	return {"tf": Transform3D(Basis(Vector3.UP, yaw), feet), "pos": feet}


func _generate_valid_spawn_candidates() -> Array[Transform3D]:
	var out: Array[Transform3D] = [
		spawn_entity.global_transform,
		spawn_shooter_a.global_transform,
		spawn_shooter_b.global_transform,
	]
	var barrier_rids: Array[RID] = []
	if arena_builder != null:
		for ch in arena_builder.get_children():
			if ch is StaticBody3D and ch.is_in_group(&"invisible_barrier"):
				barrier_rids.append((ch as StaticBody3D).get_rid())

	var bounds := _get_map_playable_bounds()
	var min_x: float = float(bounds["min_x"])
	var max_x: float = float(bounds["max_x"])
	var min_z: float = float(bounds["min_z"])
	var max_z: float = float(bounds["max_z"])
	var max_y_allow := maxf(maxf(spawn_shooter_a.global_position.y, spawn_shooter_b.global_position.y), spawn_entity.global_position.y) + 2.0
	max_y_allow = maxf(max_y_allow, 4.5)

	# Sample an evenly spaced 7x7 grid across the entire arena with slight round-to-round jitter
	var cols := 7
	var rows := 7
	var step_x := (max_x - min_x) / float(maxi(cols - 1, 1))
	var step_z := (max_z - min_z) / float(maxi(rows - 1, 1))
	for gx in range(cols):
		for gz in range(rows):
			var wx := clampf(min_x + float(gx) * step_x + randf_range(-step_x * 0.22, step_x * 0.22), min_x, max_x)
			var wz := clampf(min_z + float(gz) * step_z + randf_range(-step_z * 0.22, step_z * 0.22), min_z, max_z)
			var res := _probe_safe_spawn_at(wx, wz, max_y_allow, barrier_rids)
			if not res.is_empty():
				out.append(res["tf"] as Transform3D)
	return out


func _compute_separated_spawns(peer_ids: Array, entity_ids: Array[int]) -> Dictionary:
	var spawns_dict: Dictionary = {}
	var candidates := _generate_valid_spawn_candidates()
	var placed_positions: Array[Vector3] = []
	var placed_entity_positions: Array[Vector3] = []
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null

	# 1. Place Entities first (Entity 0 on map's Entity spawn; Entity 1+ farthest away!)
	for ei in range(entity_ids.size()):
		var eid := entity_ids[ei]
		var chosen_tf: Transform3D = spawn_entity.global_transform
		if ei > 0 and candidates.size() > 1:
			var best_score := -1.0
			for tf in candidates:
				var p := tf.origin
				var min_d := INF
				for pp in placed_positions:
					min_d = minf(min_d, p.distance_to(pp))
				if min_d > best_score:
					best_score = min_d
					chosen_tf = tf
		spawns_dict[eid] = chosen_tf
		placed_positions.append(chosen_tf.origin)
		placed_entity_positions.append(chosen_tf.origin)

	# 2. Place Shooters/Runners in shuffled order using Farthest-Point Sampling + Cover Bonus!
	var shooter_ids: Array[int] = []
	for pid_v in peer_ids:
		var pid: int = int(pid_v)
		if not entity_ids.has(pid):
			shooter_ids.append(pid)
	shooter_ids.shuffle()

	for sid in shooter_ids:
		var best_tf: Transform3D = spawn_shooter_a.global_transform
		var best_score := -9999.0
		for tf in candidates:
			var p := tf.origin
			var min_all := INF
			for pp in placed_positions:
				min_all = minf(min_all, p.distance_to(pp))
			if min_all == INF:
				min_all = 30.0
			var min_ent := INF
			for ep in placed_entity_positions:
				min_ent = minf(min_ent, p.distance_to(ep))
			if min_ent == INF:
				min_ent = 30.0

			# Primary objective: maximize minimum distance to ANY already-placed player (nobody spawns next to anyone!)
			var score := minf(min_all, min_ent * 0.95)
			# Bonus when walls block immediate spawn-to-spawn LOS with other players
			if space != null and not placed_positions.is_empty():
				var blocked_count := 0
				var p_eye := p + Vector3(0.0, 1.45, 0.0)
				for pp in placed_positions:
					var pp_eye := pp + Vector3(0.0, 1.45, 0.0)
					if not space.intersect_ray(PhysicsRayQueryParameters3D.create(p_eye, pp_eye, 1)).is_empty():
						blocked_count += 1
				score += (float(blocked_count) / float(placed_positions.size())) * 4.5
			score += randf_range(0.0, 0.65)
			if score > best_score:
				best_score = score
				best_tf = tf

		spawns_dict[sid] = best_tf
		placed_positions.append(best_tf.origin)

	return spawns_dict


func _host_start_next_round() -> void:
	if _starting_next_round:
		return
	if not _is_free_practice() and NetworkManager.players.size() < 2:
		NetworkManager.host_return_to_lobby()
		return
	_starting_next_round = true
	# In Pilla-Pilla & Patata Caliente multiplayer, pick a fresh random parkour map every round!
	if GameState.is_chase_speed_mode() and not _is_free_practice():
		var candidates: Array[int] = []
		for mid in TAG_RANDOM_MAP_POOL:
			if mid != _last_tag_map_id:
				candidates.append(mid)
		if candidates.is_empty():
			candidates = TAG_RANDOM_MAP_POOL.duplicate()
		var picked: int = candidates[randi() % candidates.size()]
		_last_tag_map_id = picked
		GameState.selected_map_id = picked

	var map_changed := (_loaded_map_id != GameState.selected_map_id) or _map_data.is_empty()
	_ensure_map_loaded(GameState.selected_map_id)
	if map_changed:
		# Wait 1 physics frame so freshly built floor & wall StaticBody3D colliders are active for spawn probing!
		await get_tree().physics_frame
		if not is_instance_valid(self) or not is_inside_tree() or not NetworkManager.is_host():
			_starting_next_round = false
			return

	GameState.current_round += 1
	GameState.is_last_shooter_alert = false
	_last_shooter_killed_by_shooter = false
	_last_killer_peer_id = 0
	_entity_peer_ids.clear()
	_entity_frozen_map.clear()
	_entity_gaze_slow_map.clear()
	_entity_tag_frz_map.clear()
	_entity_tag_cd_map.clear()
	_entity_currently_frozen = false
	_entity_currently_gaze_slowed = false
	_tag_freeze_timer = 0.0
	_tag_freeze_cd = 0.0
	_survive_stat_accum = 0.0
	GameState.tag_freeze_remaining = 0.0
	GameState.tag_freeze_cooldown = 0.0
	_hazard_zones.clear()

	var peer_ids: Array = NetworkManager.players.keys()
	peer_ids.sort()
	if peer_ids.is_empty():
		_starting_next_round = false
		return

	# Choose 1 or 2 Entities for this round (Hot Potato always uses 1 Entity!)
	_entity_peer_id = 0
	if not _is_free_practice() and peer_ids.size() >= 2:
		var want_entities := 1 if GameState.game_mode == GameState.GameMode.HOT_POTATO else clampi(GameState.entity_count, 1, 2)
		want_entities = mini(want_entities, peer_ids.size() - 1)
		if GameState.entity_select_mode == GameState.EntitySelectMode.HOST_CHOSEN and peer_ids.has(GameState.chosen_entity_peer_id):
			_entity_peer_ids.append(GameState.chosen_entity_peer_id)
		var pool: Array = peer_ids.duplicate()
		for chosen in _entity_peer_ids:
			pool.erase(chosen)
		pool.shuffle()
		while _entity_peer_ids.size() < want_entities and not pool.is_empty():
			_entity_peer_ids.append(int(pool.pop_front()))
		if not _entity_peer_ids.is_empty():
			_entity_peer_id = _entity_peer_ids[0]
		for eid in _entity_peer_ids:
			_entity_frozen_map[eid] = false
			_entity_gaze_slow_map[eid] = false
			_entity_tag_frz_map[eid] = 0.0
			_entity_tag_cd_map[eid] = 0.0

	var roles_dict: Dictionary = {}
	for pid_var in peer_ids:
		var pid: int = int(pid_var)
		var r: int = GameState.Role.ENTITY if _entity_peer_ids.has(pid) else GameState.Role.SHOOTER
		roles_dict[pid] = r
		NetworkManager.players[pid]["role"] = r

	var spawns_dict: Dictionary = _compute_separated_spawns(peer_ids, _entity_peer_ids)

	var scores_dict: Dictionary = _collect_scores_dict()
	var bot_roster: Dictionary = _collect_bot_roster()
	var freeze_dur := 0.0 if _is_free_practice() else GameState.FREEZE_TIME_SECONDS
	_starting_next_round = false
	_rpc_begin_round.rpc(GameState.current_round, roles_dict, spawns_dict, scores_dict, freeze_dur, GameState.selected_map_id, GameState.game_mode, bot_roster)


@rpc("authority", "call_local", "reliable")
func _rpc_begin_round(
	round_num: int,
	roles_dict: Dictionary,
	spawns_dict: Dictionary,
	scores_dict: Dictionary,
	freeze_dur: float,
	map_id: int,
	mode_id: int = 0,
	bot_roster: Dictionary = {}
) -> void:
	# Ensure remote clients have exact AI bot roster in NetworkManager.players (remove stale bots on rematch!)
	for old_pid_var in NetworkManager.players.keys():
		var old_pid: int = int(old_pid_var)
		if _is_bot_id(old_pid) and not bot_roster.has(old_pid) and not bot_roster.has(str(old_pid)):
			NetworkManager.players.erase(old_pid)
			if spawned_players.has(old_pid):
				var old_n: Node = spawned_players[old_pid]
				if is_instance_valid(old_n):
					if old_n.get_parent() != null:
						old_n.get_parent().remove_child(old_n)
					old_n.queue_free()
				spawned_players.erase(old_pid)
	for b_pid_var in bot_roster.keys():
		var b_pid: int = int(b_pid_var)
		NetworkManager.players[b_pid] = (bot_roster[b_pid_var] as Dictionary).duplicate(true)

	GameState.selected_map_id = map_id
	GameState.game_mode = mode_id
	_ensure_map_loaded(map_id)
	_apply_arena_graphics()
	GameState.current_round = round_num
	GameState.tag_freeze_remaining = 0.0
	GameState.tag_freeze_cooldown = 0.0
	GameState.mode_objective_text = ""
	GameState.mode_objective_progress = -1.0
	GameState.blackout_xray_on = true
	_blackout_pulse_accum = 0.0
	_hazard_zones.clear()
	_last_world_shot_ms.clear()
	if round_num == 1 and not NetworkManager.is_host():
		NetworkManager.reset_match_stats()
	if vfx_container != null:
		for vch in vfx_container.get_children():
			vfx_container.remove_child(vch)
			vch.queue_free()
	_build_mode_props_for_round()
	if NetworkManager.is_host() and (GameState.game_mode == GameState.GameMode.COOP_BEACONS or GameState.game_mode == GameState.GameMode.CURSED_HILL):
		_host_sync_mode_props_after_physics()
	if freeze_dur <= 0.0:
		GameState.current_phase = GameState.MatchPhase.LIVE
		GameState.phase_timer = 0.0
	else:
		GameState.current_phase = GameState.MatchPhase.FREEZE_TIME
		GameState.phase_timer = freeze_dur
	GameState.is_last_shooter_alert = false
	BulletImpactVfx.clear_all_holes()
	_apply_scores_dict(scores_dict)

	for pid_var in roles_dict.keys():
		var pid: int = int(pid_var)
		if not spawned_players.has(pid):
			_spawn_player_for_peer(pid)
		var p := spawned_players[pid] as PlayerController
		var r: int = int(roles_dict[pid])
		var spawn_tf: Transform3D = spawns_dict[pid]
		var info: Dictionary = NetworkManager.players.get(pid, {})
		var p_name: String = str(info.get("name", "Jugador"))
		var s_skin: int = int(info.get("shooter_skin", 0))
		var e_skin: int = int(info.get("entity_skin", 0))
		var g_skin: int = int(info.get("glove_skin", 0))
		if NetworkManager.players.has(pid):
			NetworkManager.players[pid]["role"] = r
		p.configure_for_round(r, spawn_tf, p_name, s_skin, e_skin, g_skin)
		p.is_round_locked = (freeze_dur > 0.5)

	if _is_free_practice():
		_spawn_solo_practice_dummies()

	var local_p := get_local_player()
	if local_p != null:
		var m := GameState.game_mode
		if _is_free_practice():
			var map_name: String = str(ArenaBuilder.MAPS[clampi(GameState.selected_map_id, 0, ArenaBuilder.MAPS.size() - 1)]["name"])
			hud_message.emit("%s · %s" % [map_name.to_upper(), GameState.get_mode_name(m).to_upper()], "[1/2] Arma/Cuchillo · [F] Inspeccionar · [Z] Ping · [G] Cambia Rol · [Esc] Menú", Color(0.55, 0.9, 1.0))
		elif m == GameState.GameMode.TAG_PILLA:
			if local_p.role == GameState.Role.ENTITY:
				hud_message.emit("RONDA %d — PILLA-PILLA" % round_num, "Eres el Ente · Misma velocidad · Si te miran: 2s congelado → 2s inmune · ¡Pilla a todos!", Color(1.0, 0.25, 0.3))
			else:
				hud_message.emit("RONDA %d — PILLA-PILLA" % round_num, "¡Huye y haz parkour! · Mirar al Ente lo congela 2s · Sobrevive 75s", Color(0.35, 0.92, 0.72))
		elif m == GameState.GameMode.HOT_POTATO:
			if local_p.role == GameState.Role.ENTITY:
				hud_message.emit("RONDA %d — ¡TIENES LA PATATA!" % round_num, "¡Pilla a un corredor para pasarle el Ente antes de que llegue a 0s!", Color(1.0, 0.45, 0.15))
			else:
				hud_message.emit("RONDA %d — PATATA CALIENTE" % round_num, "Escapa del Ente · Si te pilla os cambiáis los roles · Quien sea Ente a los 0s explota", Color(1.0, 0.78, 0.25))
		elif m == GameState.GameMode.COOP_BEACONS:
			if local_p.role == GameState.Role.ENTITY:
				hud_message.emit("RONDA %d — BALIZAS · ERES EL ENTE" % round_num, "¡Impide que activen las 5 balizas! · Derriba a ambos corredores a la vez para ganar", Color(1.0, 0.25, 0.3))
			else:
				hud_message.emit("RONDA %d — COOPERATIVO: 5 BALIZAS" % round_num, "Sin fuego amigo · Uno congela al Ente, el otro carga las 5 balizas (3s) o revive al compañero", Color(0.32, 0.96, 0.65))
		elif m == GameState.GameMode.BLACKOUT_TAG:
			if local_p.role == GameState.Role.ENTITY:
				hud_message.emit("RONDA %d — APAGÓN PILLA-PILLA · ERES EL ENTE" % round_num, "Oscuridad total · Velocidad igualada (640 u/s) · Rayos X a pulsos cada 4s · ¡Pilla a todos!", Color(1.0, 0.20, 0.28))
			else:
				hud_message.emit("RONDA %d — APAGÓN: PILLA-PILLA" % round_num, "Oscuridad total · Parkour sin disparos · Click Der linterna (solo frenas al Ente iluminándolo)", Color(0.45, 0.88, 1.0))
		elif m == GameState.GameMode.BLACKOUT:
			if local_p.role == GameState.Role.ENTITY:
				hud_message.emit("RONDA %d — APAGÓN · ERES EL ENTE" % round_num, "Tus rayos X pulsan cada 4s · Solo te congelan si te enfocan con la linterna encendida", Color(1.0, 0.22, 0.32))
			else:
				hud_message.emit("RONDA %d — APAGÓN" % round_num, "Click Der enciende/apaga tu linterna · Solo congelas al Ente si tu linterna le ilumina", Color(0.52, 0.84, 1.0))
		elif m == GameState.GameMode.ONE_BULLET:
			if local_p.role == GameState.Role.ENTITY:
				hud_message.emit("RONDA %d — UNA BALA · ERES EL ENTE" % round_num, "Los pistoleros solo tienen 1 bala y tardan 2.8s en recargar · ¡Aprovecha sus fallos!", Color(1.0, 0.25, 0.3))
			else:
				hud_message.emit("RONDA %d — UNA BALA" % round_num, "1 bala letal (100 daño) · 2.8s recarga · Elimina al rival y sobrevive al Ente", Color(1.0, 0.82, 0.22))
		elif m == GameState.GameMode.CURSED_HILL:
			if local_p.role == GameState.Role.ENTITY:
				hud_message.emit("RONDA %d — ZONA MALDITA · ERES EL ENTE" % round_num, "Caza a los pistoleros que luchen por la zona luminosa · Elimina a ambos para ganar", Color(1.0, 0.25, 0.3))
			else:
				hud_message.emit("RONDA %d — ZONA MALDITA" % round_num, "Acumula 25s dentro de la zona luminosa (rota cada 20s) · ¡Vigila al rival y al Ente!", Color(0.88, 0.45, 1.0))
		elif local_p.role == GameState.Role.ENTITY:
			hud_message.emit("RONDA %d — ERES EL ENTE" % round_num, "Inmortal · Ves a través de paredes · Congelado si te miran · Ganas con 5 puntos", Color(1.0, 0.25, 0.3))
		else:
			hud_message.emit("RONDA %d — ERES PISTOLERO" % round_num, "Elimina al otro pistolero y sobrevive al Ente · Vigila al Ente para congelarlo", Color(0.35, 0.82, 1.0))

	match_state_changed.emit()


func _host_enter_live_phase() -> void:
	if not _is_free_practice():
		if NetworkManager.players.size() < 2:
			NetworkManager.host_return_to_lobby()
			return
		if _entity_peer_ids.is_empty():
			_host_end_round_draw("EL ENTE SE DESCONECTÓ")
			return
	var dur := GameState.get_effective_round_duration()
	_rpc_enter_live_phase.rpc(dur)


@rpc("authority", "call_local", "reliable")
func _rpc_enter_live_phase(round_time: float) -> void:
	GameState.current_phase = GameState.MatchPhase.LIVE
	GameState.phase_timer = round_time
	for p in spawned_players.values():
		var player := p as PlayerController
		player.is_round_locked = false
	match_state_changed.emit()


@rpc("authority", "call_local", "unreliable_ordered")
func _rpc_sync_timer(t: float, last_shooter_alert: bool, tag_frz_rem: float = 0.0, tag_frz_cd: float = 0.0, blackout_xray: bool = true) -> void:
	GameState.phase_timer = t
	GameState.is_last_shooter_alert = last_shooter_alert
	GameState.tag_freeze_remaining = tag_frz_rem
	GameState.tag_freeze_cooldown = tag_frz_cd
	GameState.blackout_xray_on = blackout_xray


# ==============================================================================
# WEEPING-ANGEL / SCP-173 LINE-OF-SIGHT FREEZE CHECK (HOST-AUTHORITATIVE)
# - Classic Duel: continuous freeze while observed
# - Pilla-Pilla (Tag): 2.0s freeze on sight -> 2.0s freeze-immunity cooldown!
# ==============================================================================
func _host_check_entity_observation(delta: float) -> void:
	if _entity_peer_ids.is_empty():
		return
	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return
	if _los_ray_query == null:
		_los_ray_query = PhysicsRayQueryParameters3D.new()
		_los_ray_query.collision_mask = 1
	var gaze_mode := GameState.entity_gaze_mode
	# New "Sin efecto (Imparable)" gaze mode: looking at the Entity never freezes or slows it!
	if gaze_mode == GameState.EntityGazeMode.NONE_UNSTOPPABLE:
		for eid in _entity_peer_ids:
			if bool(_entity_frozen_map.get(eid, false)):
				_entity_frozen_map[eid] = false
				_rpc_set_entity_frozen.rpc(eid, false, 0)
			if bool(_entity_gaze_slow_map.get(eid, false)):
				_entity_gaze_slow_map[eid] = false
				_rpc_set_entity_gaze_slowed.rpc(eid, false, 0)
			_entity_tag_frz_map[eid] = 0.0
			_entity_tag_cd_map[eid] = 0.0
		_tag_freeze_timer = 0.0
		_tag_freeze_cd = 0.0
		GameState.tag_freeze_remaining = 0.0
		GameState.tag_freeze_cooldown = 0.0
		_entity_currently_frozen = false
		_entity_currently_gaze_slowed = false
		return
	var is_blackout := GameState.is_blackout_mode()
	var max_los_dist := 34.0 if is_blackout else LOS_MAX_DISTANCE
	var max_los_dist_sq := (max_los_dist + 2.0) * (max_los_dist + 2.0)

	var best_hud_frz := 0.0
	var best_hud_cd := 0.0

	for eid in _entity_peer_ids:
		if not spawned_players.has(eid):
			continue
		var entity := spawned_players[eid] as PlayerController
		if entity == null or not entity.is_alive:
			continue

		var ability_immune := (entity._freeze_immune_timer > 0.0) or (entity._cloak_timer > 0.0) or (entity._swap_lock_timer > 0.0)
		var cur_frozen: bool = bool(_entity_frozen_map.get(eid, false))
		var cur_slowed: bool = bool(_entity_gaze_slow_map.get(eid, false))
		var t_frz: float = float(_entity_tag_frz_map.get(eid, 0.0))
		var t_cd: float = float(_entity_tag_cd_map.get(eid, 0.0))

		# Skip expensive raycasts when gaze observation cannot change state (immune, or in HARD_FREEZE_2S freeze/cooldown)!
		var need_los_check := not ability_immune
		if need_los_check and gaze_mode == GameState.EntityGazeMode.HARD_FREEZE_2S and (t_frz > 0.0 or t_cd > 0.0):
			need_los_check = false

		var observed := false
		var observer_pid := 0

		if need_los_check:
			var entity_pos := entity.global_position
			var entity_points := entity.get_los_sample_points()
			for pid_var in spawned_players.keys():
				var pid: int = int(pid_var)
				if _entity_peer_ids.has(pid):
					continue
				var shooter := spawned_players[pid] as PlayerController
				if shooter == null or not shooter.is_alive or shooter.is_downed or shooter.role != GameState.Role.SHOOTER:
					continue
				# In Apagón / Apagón Pilla-Pilla, you ONLY affect the Entity if your tactical flashlight is ON!
				if is_blackout and not shooter.flashlight_on:
					continue

				var eye_pos := shooter.get_eye_position()
				if eye_pos.distance_squared_to(entity_pos) > max_los_dist_sq:
					continue

				var cam_basis := shooter.get_look_basis()
				var forward := -cam_basis.z
				var right := cam_basis.x
				var up := cam_basis.y

				for target_pt in entity_points:
					var to_target := target_pt - eye_pos
					var dist := to_target.length()
					if dist < 0.1 or dist > max_los_dist:
						continue
					var dir := to_target / dist
					var fwd_dot := dir.dot(forward)
					if fwd_dot <= 0.0:
						continue

					# Focused elliptical central vision cone (keeps peripheral edges fair for Entity flanks)
					var nx := absf(atan2(dir.dot(right), fwd_dot)) / LOS_HALF_HFOV_RAD
					var ny := absf(atan2(dir.dot(up), fwd_dot)) / LOS_HALF_VFOV_RAD
					if (nx * nx + ny * ny) > 1.0:
						continue

					# Raycast against World walls (Layer 1) only (reusing single cached query object!)
					_los_ray_query.from = eye_pos
					_los_ray_query.to = target_pt
					var wall_hit := space_state.intersect_ray(_los_ray_query)
					if wall_hit.is_empty():
						observed = true
						observer_pid = pid
						break

				if observed:
					break

		if gaze_mode == GameState.EntityGazeMode.EASY_SLOW_100:
			if cur_frozen:
				_entity_frozen_map[eid] = false
				_rpc_set_entity_frozen.rpc(eid, false)
			_entity_tag_frz_map[eid] = 0.0
			_entity_tag_cd_map[eid] = 0.0
			var want_slow := observed and not ability_immune
			if want_slow != cur_slowed:
				_entity_gaze_slow_map[eid] = want_slow
				_rpc_set_entity_gaze_slowed.rpc(eid, want_slow, observer_pid if want_slow else 0)
				if want_slow and observer_pid != 0:
					NetworkManager.record_stat_add(observer_pid, "freezes", 1)
		elif gaze_mode == GameState.EntityGazeMode.HARD_FREEZE_2S:
			if cur_slowed:
				_entity_gaze_slow_map[eid] = false
				_rpc_set_entity_gaze_slowed.rpc(eid, false)
			var want_frozen := false
			if t_frz > 0.0:
				t_frz = maxf(0.0, t_frz - delta)
				if t_frz > 0.0 and not ability_immune:
					want_frozen = true
				else:
					t_frz = 0.0
					t_cd = GameState.TAG_FREEZE_COOLDOWN
					want_frozen = false
			elif t_cd > 0.0:
				t_cd = maxf(0.0, t_cd - delta)
				want_frozen = false
			else:
				if observed and not ability_immune:
					t_frz = GameState.TAG_FREEZE_DURATION
					want_frozen = true

			_entity_tag_frz_map[eid] = t_frz
			_entity_tag_cd_map[eid] = t_cd
			best_hud_frz = maxf(best_hud_frz, t_frz)
			best_hud_cd = maxf(best_hud_cd, t_cd)
			if want_frozen != cur_frozen:
				_entity_frozen_map[eid] = want_frozen
				_rpc_set_entity_frozen.rpc(eid, want_frozen, observer_pid if want_frozen else 0)
				if want_frozen and observer_pid != 0:
					NetworkManager.record_stat_add(observer_pid, "freezes", 1)
				_rpc_sync_timer.rpc(GameState.phase_timer, GameState.is_last_shooter_alert, best_hud_frz, best_hud_cd, GameState.blackout_xray_on)
		else:
			if cur_slowed:
				_entity_gaze_slow_map[eid] = false
				_rpc_set_entity_gaze_slowed.rpc(eid, false)
			var want_frozen := observed and not ability_immune
			if want_frozen != cur_frozen:
				_entity_frozen_map[eid] = want_frozen
				_rpc_set_entity_frozen.rpc(eid, want_frozen, observer_pid if want_frozen else 0)
				if want_frozen and observer_pid != 0:
					NetworkManager.record_stat_add(observer_pid, "freezes", 1)

	_tag_freeze_timer = best_hud_frz
	_tag_freeze_cd = best_hud_cd
	GameState.tag_freeze_remaining = best_hud_frz
	GameState.tag_freeze_cooldown = best_hud_cd
	_entity_currently_frozen = bool(_entity_frozen_map.get(_entity_peer_id, false))
	_entity_currently_gaze_slowed = bool(_entity_gaze_slow_map.get(_entity_peer_id, false))


@rpc("authority", "call_local", "reliable")
func _rpc_set_entity_frozen(entity_pid: int, frozen: bool, observer_pid: int = 0) -> void:
	if not spawned_players.has(entity_pid):
		return
	var entity := spawned_players[entity_pid] as PlayerController
	entity.set_frozen_state(frozen)
	if frozen and observer_pid != 0:
		var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else -1
		if observer_pid == local_id:
			var lp := get_local_player()
			if lp != null and lp.is_alive and lp.role == GameState.Role.SHOOTER:
				lp.play_hit_sfx("gaze_freeze_chime", -9.5)


@rpc("authority", "call_local", "reliable")
func _rpc_set_entity_gaze_slowed(entity_pid: int, slowed: bool, observer_pid: int = 0) -> void:
	if not spawned_players.has(entity_pid):
		return
	var entity := spawned_players[entity_pid] as PlayerController
	entity.set_gaze_slowed_state(slowed)
	if slowed and observer_pid != 0:
		var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else -1
		if observer_pid == local_id:
			var lp := get_local_player()
			if lp != null and lp.is_alive and lp.role == GameState.Role.SHOOTER:
				lp.play_hit_sfx("gaze_freeze_chime", -11.5)


@rpc("authority", "call_local", "unreliable")
func _rpc_entity_melee_anim(entity_pid: int) -> void:
	if not spawned_players.has(entity_pid):
		return
	var entity := spawned_players[entity_pid] as PlayerController
	entity.play_remote_melee_lunge()


# ==============================================================================
# SERVER-AUTHORITATIVE COMBAT (PISTOL HITSCAN + ENTITY MELEE)
# ==============================================================================
func _spawn_solo_practice_dummies() -> void:
	var dummy_specs: Array = _map_data.get("dummies", [])
	var wanted_ids: Dictionary = {}
	for spec_var in dummy_specs:
		wanted_ids[int((spec_var as Dictionary)["id"])] = true
	for pid in spawned_players.keys():
		if int(pid) >= 9000 and not wanted_ids.has(int(pid)):
			var old_d: Node = spawned_players[pid]
			if is_instance_valid(old_d):
				if old_d.get_parent() != null:
					old_d.get_parent().remove_child(old_d)
				old_d.queue_free()
			spawned_players.erase(pid)
	for spec_var in dummy_specs:
		var spec: Dictionary = spec_var
		var did: int = int(spec["id"])
		if not spawned_players.has(did):
			var dummy := PLAYER_SCENE.instantiate() as PlayerController
			dummy.name = "Dummy_%d" % did
			dummy.peer_id = did
			dummy.match_controller = self
			dummy.set_multiplayer_authority(did)
			players_container.add_child(dummy)
			spawned_players[did] = dummy
		var d := spawned_players[did] as PlayerController
		var tf := Transform3D(Basis.from_euler(Vector3(0.0, float(spec["yaw"]), 0.0)), spec["pos"])
		var s_skin: int = int(spec.get("s_skin", 0))
		var e_skin: int = int(spec.get("e_skin", NetworkManager.local_entity_skin))
		var g_skin: int = (did % CharacterCatalog.GLOVE_SKINS.size())
		d.configure_for_round(int(spec["role"]), tf, str(spec["name"]), s_skin, e_skin, g_skin)
		# Keep practice Entity dummies unfrozen so their idle/horror animations are visible in Solo / Debug Lab!
		d.is_frozen = false


@rpc("any_peer", "call_local", "reliable")
func request_shooter_fire(origin: Vector3, shot_dirs: PackedVector3Array, muzzle_pos: Vector3) -> void:
	if not NetworkManager.is_host():
		return
	var shooter_id := multiplayer.get_remote_sender_id()
	if shooter_id == 0:
		shooter_id = 1
	_host_resolve_shot_batch(shooter_id, origin, shot_dirs, muzzle_pos)


func host_execute_bot_fire(bot_id: int, origin: Vector3, shot_dir: Vector3) -> void:
	if not NetworkManager.is_host():
		return
	var muzzle := origin + shot_dir.normalized() * 0.55
	var wdef := GameState.get_weapon_def()
	var pellets: int = int(wdef.get("pellets", 1))
	var dirs := PackedVector3Array()
	dirs.resize(pellets)
	for i in range(pellets):
		var sdir := shot_dir
		if pellets > 1:
			sdir = (shot_dir + Vector3(randf_range(-0.07, 0.07), randf_range(-0.05, 0.05), randf_range(-0.07, 0.07))).normalized()
		dirs[i] = sdir
	_host_resolve_shot_batch(bot_id, origin, dirs, muzzle)


func _host_resolve_shot_batch(shooter_id: int, origin: Vector3, shot_dirs: PackedVector3Array, muzzle_pos: Vector3) -> void:
	if GameState.current_phase != GameState.MatchPhase.LIVE:
		return
	if GameState.is_no_shoot_mode() or shot_dirs.is_empty():
		return
	if not spawned_players.has(shooter_id):
		return
	var shooter := spawned_players[shooter_id] as PlayerController
	if not shooter.is_alive or shooter.is_downed or shooter.role != GameState.Role.SHOOTER:
		return

	var space_state := get_world_3d().direct_space_state
	var wdef := GameState.get_weapon_def()
	var max_pellets := clampi(shot_dirs.size(), 1, 10)
	var end_positions := PackedVector3Array()
	var hit_normals := PackedVector3Array()
	var hit_kinds := PackedStringArray()
	# Aggregate damage per victim across all pellets (prevents 7x health RPC & 7x hit popup spam!)
	var victim_dmg: Dictionary = {}      # victim_pid -> int
	var victim_hs: Dictionary = {}       # victim_pid -> bool
	var victim_pos: Dictionary = {}      # victim_pid -> Vector3
	var hit_immortal := false
	var immortal_pos := Vector3.ZERO

	for pi in range(max_pellets):
		var dir := shot_dirs[pi].normalized()
		var max_end := origin + dir * SHOOT_MAX_RANGE

		# Step 1: World raycast (Layer 1) to find nearest wall impact + surface normal
		var world_query := PhysicsRayQueryParameters3D.create(origin, max_end, 1)
		var world_hit := space_state.intersect_ray(world_query)
		var stop_pos: Vector3 = world_hit["position"] if not world_hit.is_empty() else max_end
		var world_normal: Vector3 = world_hit["normal"] if not world_hit.is_empty() else Vector3.ZERO
		var hit_col: Node = (world_hit["collider"] as Node) if not world_hit.is_empty() else null
		var hit_world: bool = (not world_hit.is_empty()) and (hit_col == null or not hit_col.is_in_group(&"invisible_barrier"))

		# Step 2: Test BOTH HeadHitbox (Layer 3) AND Body (Layer 2) so headshots never shoot THROUGH a closer player or Immortal Entity!
		var head_query := PhysicsRayQueryParameters3D.create(origin, stop_pos, 4, [shooter.head_hitbox.get_rid()])
		head_query.collide_with_areas = true
		head_query.collide_with_bodies = false
		var head_hit := space_state.intersect_ray(head_query)

		var body_query := PhysicsRayQueryParameters3D.create(origin, stop_pos, 2, [shooter.get_rid()])
		body_query.collide_with_areas = false
		body_query.collide_with_bodies = true
		var body_hit := space_state.intersect_ray(body_query)

		var head_victim: PlayerController = null
		var head_dsq := INF
		if not head_hit.is_empty():
			var hit_area := head_hit["collider"] as Area3D
			if hit_area != null and hit_area.get_parent() is PlayerController:
				head_victim = hit_area.get_parent() as PlayerController
				head_dsq = origin.distance_squared_to(head_hit["position"] as Vector3)

		var body_victim: PlayerController = null
		var body_dsq := INF
		if not body_hit.is_empty() and body_hit["collider"] is PlayerController:
			body_victim = body_hit["collider"] as PlayerController
			body_dsq = origin.distance_squared_to(body_hit["position"] as Vector3)

		var chosen_victim: PlayerController = null
		var chosen_hs := false
		var chosen_pos := stop_pos
		var chosen_norm := world_normal

		if head_victim != null and (body_victim == null or head_victim == body_victim or head_dsq <= body_dsq):
			chosen_victim = head_victim
			chosen_hs = true
			chosen_pos = head_hit["position"]
			chosen_norm = head_hit["normal"]
		elif body_victim != null:
			chosen_victim = body_victim
			chosen_hs = false
			chosen_pos = body_hit["position"]
			chosen_norm = body_hit["normal"]

		if chosen_victim != null:
			if not chosen_victim.is_alive:
				end_positions.append(chosen_pos)
				hit_normals.append(chosen_norm)
				hit_kinds.append("sky")
			elif chosen_victim.role == GameState.Role.ENTITY:
				end_positions.append(chosen_pos)
				hit_normals.append(chosen_norm)
				hit_kinds.append("immortal")
				hit_immortal = true
				immortal_pos = chosen_pos
			elif GameState.game_mode == GameState.GameMode.COOP_BEACONS and chosen_victim.role == GameState.Role.SHOOTER and not (_is_free_practice() and chosen_victim.peer_id >= 9000):
				end_positions.append(chosen_pos)
				hit_normals.append(chosen_norm)
				hit_kinds.append("sky")
			else:
				var dmg := 100 if GameState.game_mode == GameState.GameMode.ONE_BULLET else (int(wdef.get("head_dmg", HEADSHOT_DAMAGE)) if chosen_hs else int(wdef.get("body_dmg", BODY_SHOT_DAMAGE)))
				var vpid := chosen_victim.peer_id
				victim_dmg[vpid] = int(victim_dmg.get(vpid, 0)) + dmg
				if chosen_hs:
					victim_hs[vpid] = true
				victim_pos[vpid] = chosen_pos
				end_positions.append(chosen_pos)
				hit_normals.append(chosen_norm)
				hit_kinds.append("headshot" if chosen_hs else "body")
		else:
			end_positions.append(stop_pos)
			hit_normals.append(world_normal)
			hit_kinds.append("wall" if hit_world else "sky")

	# Determine aggregated hit feedback for the shooter (1 crisp SFX + 1 summed damage popup!)
	var fb_kind := ""
	var fb_dmg := 0
	var fb_pos := Vector3.ZERO
	for vpid_v in victim_dmg.keys():
		var vpid: int = int(vpid_v)
		var total_d: int = int(victim_dmg[vpid])
		var was_hs: bool = bool(victim_hs.get(vpid, false))
		fb_dmg += total_d
		if was_hs or fb_kind != "headshot":
			fb_kind = "headshot" if was_hs else "body"
		fb_pos = victim_pos[vpid]
	if fb_kind.is_empty() and hit_immortal:
		fb_kind = "immortal"
		fb_pos = immortal_pos

	# Broadcast ONE compact VFX RPC for the entire shot / shotgun blast!
	_rpc_shot_vfx_batch.rpc(shooter_id, muzzle_pos, end_positions, hit_normals, hit_kinds, fb_kind, fb_dmg, fb_pos)

	# Apply aggregated health updates & deaths cleanly
	for vpid_v in victim_dmg.keys():
		var vpid: int = int(vpid_v)
		if not spawned_players.has(vpid):
			continue
		var victim := spawned_players[vpid] as PlayerController
		if victim == null or not victim.is_alive:
			continue
		var total_d: int = int(victim_dmg[vpid])
		var was_hs: bool = bool(victim_hs.get(vpid, false))
		victim.health = maxi(0, victim.health - total_d)
		_rpc_update_health.rpc(victim.peer_id, victim.health, total_d, was_hs, shooter.get_authoritative_position())
		if victim.health <= 0:
			if _is_free_practice() and victim.peer_id >= 9000:
				victim.set_dead_state()
				var lp := get_local_player()
				if lp != null:
					lp.play_kill_sfx()
				structured_killfeed_event.emit(
					shooter.display_name,
					GameState.Role.SHOOTER,
					victim.display_name,
					GameState.Role.SHOOTER,
					_get_short_weapon_badge(false),
					was_hs,
					false,
					1
				)
				_respawn_practice_dummy_later(victim.peer_id)
			else:
				_host_handle_player_death(victim.peer_id, shooter.peer_id, was_hs, false)


func _respawn_practice_dummy_later(dummy_id: int) -> void:
	await get_tree().create_timer(2.0).timeout
	if not is_instance_valid(self) or not is_inside_tree() or not spawned_players.has(dummy_id):
		return
	var d := spawned_players[dummy_id] as PlayerController
	if d == null or not is_instance_valid(d):
		return
	d.configure_for_round(GameState.Role.SHOOTER, d.global_transform, d.display_name, d.shooter_skin_id, 0, d.glove_skin_id)


@rpc("any_peer", "call_local", "reliable")
func request_use_ability(ability_id: String, origin: Vector3, look_dir: Vector3, teleport_epoch: int = 0) -> void:
	if not NetworkManager.is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	_host_apply_ability(sender_id, ability_id, origin, look_dir, teleport_epoch)


func _host_apply_ability(sender_id: int, ability_id: String, origin: Vector3, look_dir: Vector3, teleport_epoch: int = 0) -> void:
	if GameState.current_phase != GameState.MatchPhase.LIVE:
		return
	if not spawned_players.has(sender_id):
		return
	var caster := spawned_players[sender_id] as PlayerController
	if caster == null or not caster.is_alive or caster.is_downed:
		return

	var fx_color := Color(0.45, 0.92, 1.0)
	var beam_end := Vector3.ZERO
	match ability_id:
		"dash":
			fx_color = Color(1.0, 0.35, 0.78)
		"super_jump":
			fx_color = Color(0.35, 0.85, 1.0)
		"cloak":
			fx_color = Color(0.65, 0.35, 1.0)
			_rpc_apply_ability_status.rpc(sender_id, "cloak", 3.0, Vector3.ZERO)
		"shockwave":
			fx_color = Color(1.0, 0.75, 0.25)
			for pid_var in spawned_players.keys():
				var pid: int = int(pid_var)
				if pid == sender_id:
					continue
				var target := spawned_players[pid] as PlayerController
				if target == null or not target.is_alive or target.is_downed:
					continue
				if (GameState.is_chase_speed_mode() or GameState.game_mode == GameState.GameMode.COOP_BEACONS) and target.role != GameState.Role.ENTITY:
					continue
				var delta_v := (target.get_authoritative_position() + Vector3(0.0, 1.0, 0.0)) - origin
				if delta_v.length() <= 9.0:
					var push := Vector3(delta_v.x, 0.0, delta_v.z).normalized() * 10.5 + Vector3(0.0, 3.8, 0.0)
					_rpc_apply_ability_status.rpc(pid, "slow", 1.6, push)
		"grapple_pull":
			fx_color = Color(1.0, 0.84, 0.22)
			beam_end = look_dir # For grapple_pull, look_dir carries the world anchor point!
		"time_rewind":
			fx_color = Color(0.28, 0.96, 1.0)
			beam_end = look_dir # Carries the restored rewind point!
			caster.apply_server_teleport_snap(look_dir - Vector3(0.0, 1.0, 0.0), teleport_epoch)
		"acid_zone":
			fx_color = Color(0.45, 1.0, 0.28)
			var z_pos := caster.get_authoritative_position()
			_hazard_zones.append({
				"pos": z_pos,
				"radius": 4.2,
				"life": 5.5,
				"owner_id": sender_id,
				"owner_role": caster.role,
				"tick_accum": 0.0,
			})
			_rpc_spawn_hazard_zone.rpc(z_pos, 4.2, 5.5, fx_color)
		"low_grav_surge":
			fx_color = Color(1.0, 0.48, 0.16)
		"spectral_lunge":
			fx_color = Color(1.0, 0.25, 0.30)
		"blood_frenzy":
			fx_color = Color(1.0, 0.12, 0.18)
			caster.apply_ability_status("freeze_immune", 1.2)
			_rpc_apply_ability_status.rpc(sender_id, "freeze_immune", 1.2, Vector3.ZERO)
		"frost_pulse":
			fx_color = Color(0.42, 0.92, 1.0)
			for pid_var in spawned_players.keys():
				var pid: int = int(pid_var)
				if pid == sender_id:
					continue
				var target := spawned_players[pid] as PlayerController
				if target == null or not target.is_alive or target.role != GameState.Role.SHOOTER:
					continue
				if target.get_authoritative_position().distance_to(caster.get_authoritative_position()) <= 10.0:
					_rpc_apply_ability_status.rpc(pid, "slow", 2.2, Vector3.ZERO)
		"void_blink":
			fx_color = Color(0.82, 0.28, 1.0)
			beam_end = look_dir
			caster.apply_server_teleport_snap(look_dir - Vector3(0.0, 1.0, 0.0), teleport_epoch)
		"lightning_chain":
			fx_color = Color(1.0, 0.92, 0.20)
		"plague_cloud":
			fx_color = Color(0.32, 0.95, 0.20)
			var p_pos := caster.get_authoritative_position()
			_hazard_zones.append({
				"pos": p_pos,
				"radius": 5.5,
				"life": 6.0,
				"owner_id": sender_id,
				"owner_role": caster.role,
				"tick_accum": 0.0,
			})
			_rpc_spawn_hazard_zone.rpc(p_pos, 5.5, 6.0, fx_color)
		"void_pull":
			fx_color = Color(1.0, 0.38, 0.08)
			var aim_d := look_dir.normalized()
			var space_p := get_world_3d().direct_space_state
			var best_t: PlayerController = null
			var best_d := 16.0
			for pid_var in spawned_players.keys():
				var pid: int = int(pid_var)
				if pid == sender_id:
					continue
				var t_p := spawned_players[pid] as PlayerController
				if t_p == null or not t_p.is_alive or t_p.role != GameState.Role.SHOOTER:
					continue
				var t_center := t_p.get_authoritative_position() + Vector3(0.0, 1.0, 0.0)
				var to_t := t_center - origin
				var dist := to_t.length()
				if dist < 1.2 or dist > best_d:
					continue
				if to_t.normalized().dot(aim_d) < 0.84:
					continue
				if space_p != null:
					var wq := PhysicsRayQueryParameters3D.create(origin, t_center, 1)
					if not space_p.intersect_ray(wq).is_empty():
						continue
				best_d = dist
				best_t = t_p
			if best_t != null:
				var target_c := best_t.get_authoritative_position() + Vector3(0.0, 1.0, 0.0)
				var yank_dir := (origin - target_c).normalized()
				var yank_vel := Vector3(yank_dir.x * 13.5, 4.2, yank_dir.z * 13.5)
				_rpc_apply_ability_status.rpc(best_t.peer_id, "pull", 0.9, yank_vel)
				beam_end = target_c
		"phase_shift":
			fx_color = Color(0.92, 0.56, 1.0)
			_rpc_apply_ability_status.rpc(sender_id, "cloak", 2.8, Vector3.ZERO)
		"shadow_surge":
			fx_color = Color(1.0, 0.24, 0.26)
			caster.apply_ability_status("freeze_immune", 1.0)
			_rpc_apply_ability_status.rpc(sender_id, "freeze_immune", 1.0, Vector3.ZERO)

	_rpc_ability_fx.rpc(sender_id, ability_id, origin, fx_color, beam_end)


func _host_tick_hazard_zones(delta: float) -> void:
	if _hazard_zones.is_empty():
		return
	for i in range(_hazard_zones.size() - 1, -1, -1):
		var z: Dictionary = _hazard_zones[i]
		z["life"] = float(z["life"]) - delta
		if float(z["life"]) <= 0.0:
			_hazard_zones.remove_at(i)
			continue
		z["tick_accum"] = float(z["tick_accum"]) + delta
		if float(z["tick_accum"]) < 0.25:
			continue
		z["tick_accum"] = 0.0
		var zpos: Vector3 = z["pos"]
		var zrad_sq := float(z["radius"]) * float(z["radius"])
		var owner_id: int = int(z["owner_id"])
		var owner_role: int = int(z["owner_role"])
		for pid_var in spawned_players.keys():
			var pid: int = int(pid_var)
			if pid == owner_id:
				continue
			var p := spawned_players[pid] as PlayerController
			if p == null or not p.is_alive:
				continue
			if owner_role == GameState.Role.ENTITY and p.role != GameState.Role.SHOOTER:
				continue
			if (GameState.is_chase_speed_mode() or GameState.game_mode == GameState.GameMode.COOP_BEACONS) and owner_role == GameState.Role.SHOOTER and p.role != GameState.Role.ENTITY:
				continue
			var diff := p.global_position - zpos
			if absf(diff.y) <= 2.2 and (diff.x * diff.x + diff.z * diff.z) <= zrad_sq:
				_rpc_apply_ability_status.rpc(pid, "slow", 0.45, Vector3.ZERO)


@rpc("authority", "call_local", "unreliable")
func _rpc_spawn_hazard_zone(pos: Vector3, radius: float, duration: float, col: Color) -> void:
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.08
	cyl.radial_segments = 20
	disc.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.34)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.6
	disc.material_override = mat
	disc.layers = 1
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vfx_container.add_child(disc)
	disc.global_position = pos + Vector3(0.0, 0.06, 0.0)
	var tw := disc.create_tween()
	tw.tween_interval(maxf(duration - 0.6, 0.2))
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tw.tween_callback(disc.queue_free)


@rpc("authority", "call_local", "reliable")
func _rpc_apply_ability_status(target_pid: int, status_type: String, duration: float, knockback: Vector3) -> void:
	if not spawned_players.has(target_pid):
		return
	var target := spawned_players[target_pid] as PlayerController
	target.apply_ability_status(status_type, duration, knockback)


@rpc("authority", "call_local", "unreliable")
func _rpc_ability_fx(caster_id: int, ability_id: String, origin: Vector3, fx_color: Color, beam_end: Vector3 = Vector3.ZERO) -> void:
	BulletImpactVfx.spawn_sparks(vfx_container, origin, Vector3.UP, fx_color, 12)
	if beam_end.length_squared() > 0.01:
		BulletTracer.spawn(vfx_container, origin, beam_end, fx_color)
		BulletImpactVfx.spawn_sparks(vfx_container, beam_end, Vector3.UP, fx_color, 10)
	var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else -1
	if caster_id != local_id and spawned_players.has(caster_id):
		var caster := spawned_players[caster_id] as PlayerController
		var sfx := "ability_pulse" if (ability_id == "shockwave" or ability_id == "frost_pulse" or ability_id == "blood_frenzy" or ability_id == "acid_zone" or ability_id == "plague_cloud") else ("ability_blink" if (ability_id == "void_blink" or ability_id == "time_rewind" or ability_id == "void_pull") else "ability_dash")
		caster.play_world_sfx(sfx, -3.5)


@rpc("any_peer", "call_local", "reliable")
func request_entity_melee(origin: Vector3, look_dir: Vector3) -> void:
	if not NetworkManager.is_host():
		return
	var entity_id := multiplayer.get_remote_sender_id()
	if entity_id == 0:
		entity_id = 1
	_host_resolve_entity_melee(entity_id, origin, look_dir)


func host_execute_bot_melee(bot_id: int, origin: Vector3, look_dir: Vector3) -> void:
	if not NetworkManager.is_host():
		return
	_host_resolve_entity_melee(bot_id, origin, look_dir)


func _host_resolve_entity_melee(entity_id: int, origin: Vector3, look_dir: Vector3) -> void:
	if GameState.current_phase != GameState.MatchPhase.LIVE:
		return
	if not spawned_players.has(entity_id):
		return
	var entity := spawned_players[entity_id] as PlayerController
	if not entity.is_alive or entity.role != GameState.Role.ENTITY:
		return
	# Strictly block melee if this Entity is currently observed/frozen
	if entity.is_frozen or bool(_entity_frozen_map.get(entity_id, false)):
		return

	_rpc_entity_melee_anim.rpc(entity_id)

	var dir := look_dir.normalized()
	var auth_eye := entity.get_authoritative_position() + Vector3(0.0, PlayerController.CROUCH_EYE_Y if entity.is_crouched else PlayerController.STAND_EYE_Y, 0.0)
	var check_origin := origin
	if check_origin.distance_to(auth_eye) > 1.35:
		check_origin = auth_eye
	var space_state := get_world_3d().direct_space_state
	var best_victim: PlayerController = null
	var best_dist: float = ENTITY_MELEE_RANGE

	for pid_var in spawned_players.keys():
		var pid: int = int(pid_var)
		if pid == entity_id:
			continue
		var candidate := spawned_players[pid] as PlayerController
		if candidate == null or not candidate.is_alive or candidate.is_downed or candidate.role != GameState.Role.SHOOTER:
			continue

		var target_center := candidate.get_authoritative_position() + Vector3(0.0, 1.0, 0.0)
		var to_target := target_center - check_origin
		var dist := to_target.length()
		if dist > best_dist:
			continue
		if dist > 0.05 and to_target.normalized().dot(dir) < ENTITY_MELEE_MIN_DOT:
			continue

		# Make sure no wall is between Entity and Shooter
		var wall_q := PhysicsRayQueryParameters3D.create(check_origin, target_center, 1)
		if not space_state.intersect_ray(wall_q).is_empty():
			continue

		best_dist = dist
		best_victim = candidate

	if best_victim != null:
		if _is_free_practice() and best_victim.peer_id >= 9000:
			best_victim.health = 0
			_rpc_update_health.rpc(best_victim.peer_id, 0)
			var vpos := best_victim.global_position + Vector3(0.0, 1.2, 0.0)
			best_victim.set_dead_state()
			var lp := get_local_player()
			if lp != null:
				lp.play_kill_sfx()
			structured_killfeed_event.emit(
				entity.display_name,
				GameState.Role.ENTITY,
				best_victim.display_name,
				GameState.Role.SHOOTER,
				_get_short_weapon_badge(true),
				false,
				true,
				1
			)
			hit_feedback.emit("melee", 999, vpos)
			_respawn_practice_dummy_later(best_victim.peer_id)
		elif GameState.game_mode == GameState.GameMode.HOT_POTATO:
			# Hot Potato: instant role swap! Tagged Runner becomes the new Entity with 1.8s grace lock
			_entity_peer_id = best_victim.peer_id
			_entity_peer_ids = [best_victim.peer_id]
			_entity_frozen_map.clear()
			_entity_gaze_slow_map.clear()
			_entity_tag_frz_map.clear()
			_entity_tag_cd_map.clear()
			_entity_currently_frozen = false
			_tag_freeze_timer = 0.0
			_tag_freeze_cd = 0.0
			if GameState.phase_timer < 8.0:
				GameState.phase_timer = 8.0
			_rpc_hot_potato_swap.rpc(entity_id, best_victim.peer_id, GameState.phase_timer)
		elif GameState.game_mode == GameState.GameMode.COOP_BEACONS:
			# Coop Beacons: Runner gets DOWNED (can be revived by teammate!); if all downed -> Entity wins!
			if best_victim.is_downed:
				return
			_coop_revive_prog[best_victim.peer_id] = 0.0
			_rpc_set_player_downed.rpc(best_victim.peer_id, true, entity_id)
			_host_evaluate_round_outcome()
		else:
			best_victim.health = 0
			_rpc_update_health.rpc(best_victim.peer_id, 0)
			_host_handle_player_death(best_victim.peer_id, entity_id, false, true)


@rpc("any_peer", "call_local", "reliable")
func request_spawn_ping(pos: Vector3, kind: String) -> void:
	if not NetworkManager.is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	var now_ms := Time.get_ticks_msec()
	if now_ms - int(_ping_cooldowns.get(sender_id, 0)) < 1100:
		return
	_ping_cooldowns[sender_id] = now_ms
	var sender_name := str(NetworkManager.players.get(sender_id, {}).get("name", "Jugador"))
	_rpc_spawn_ping.rpc(sender_id, sender_name, pos, kind)


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_ping(_sender_id: int, sender_name: String, pos: Vector3, kind: String) -> void:
	var is_danger := (kind == "entity")
	var col := Color(1.0, 0.24, 0.30) if is_danger else Color(0.28, 0.92, 1.0)
	var holder := Node3D.new()
	vfx_container.add_child(holder)
	holder.global_position = pos

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.58)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.6

	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.14
	cyl.height = 3.2
	cyl.radial_segments = 12
	beam.mesh = cyl
	beam.position = Vector3(0.0, 1.6, 0.0)
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(beam)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.32
	tm.outer_radius = 0.44
	ring.mesh = tm
	ring.position = Vector3(0.0, 0.08, 0.0)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ring)

	var lbl := Label3D.new()
	lbl.position = Vector3(0.0, 2.35, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 44
	lbl.outline_size = 10
	lbl.modulate = col
	lbl.text = ("⚠ ¡ENTE AQUÍ! (%s)" % sender_name) if is_danger else ("📍 %s" % sender_name)
	holder.add_child(lbl)

	var sfx := AudioStreamPlayer3D.new()
	sfx.stream = SfxSynth.get_sound("ping_chime")
	sfx.bus = &"SFX"
	sfx.volume_db = -3.0
	sfx.max_distance = 55.0
	holder.add_child(sfx)
	sfx.play()

	var tw := holder.create_tween()
	tw.tween_interval(3.9)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.6)
	tw.tween_callback(holder.queue_free)
	if is_danger:
		killfeed_event.emit("⚠ %s marcó al ENTE" % sender_name, Color(1.0, 0.42, 0.45))


@rpc("authority", "call_local", "unreliable")
func _rpc_shot_vfx_batch(
	shooter_id: int,
	muzzle_pos: Vector3,
	end_positions: PackedVector3Array,
	hit_normals: PackedVector3Array,
	hit_kinds: PackedStringArray,
	fb_kind: String,
	fb_dmg: int,
	fb_pos: Vector3
) -> void:
	var count := mini(end_positions.size(), mini(hit_normals.size(), hit_kinds.size()))
	var is_pellet_spread := (count > 1)
	for i in range(count):
		var end_pos: Vector3 = end_positions[i]
		var hit_normal: Vector3 = hit_normals[i]
		var hit_kind: String = hit_kinds[i]
		var tracer_color := Color(1.0, 0.90, 0.48, 0.95)
		if hit_kind == "headshot":
			tracer_color = Color(1.0, 0.30, 0.22, 0.98)
		elif hit_kind == "immortal":
			tracer_color = Color(0.88, 0.38, 1.0, 0.98)

		BulletTracer.spawn(vfx_container, muzzle_pos, end_pos, tracer_color)

		# Spawn persistent bullet holes on walls/crates/floors + directional impact sparks!
		var spark_n := 3 if is_pellet_spread else 5
		if hit_kind == "wall":
			BulletImpactVfx.spawn_bullet_hole(vfx_container, end_pos, hit_normal)
			BulletImpactVfx.spawn_sparks(vfx_container, end_pos, hit_normal, Color(1.0, 0.85, 0.42), spark_n)
		elif hit_kind == "immortal":
			BulletImpactVfx.spawn_sparks(vfx_container, end_pos, hit_normal, Color(0.9, 0.35, 1.0), 4 if is_pellet_spread else 9)
		elif hit_kind == "headshot":
			BulletImpactVfx.spawn_sparks(vfx_container, end_pos, hit_normal, Color(1.0, 0.18, 0.18), 5 if is_pellet_spread else 10)
		elif hit_kind == "body":
			BulletImpactVfx.spawn_sparks(vfx_container, end_pos, hit_normal, Color(0.95, 0.22, 0.2), 3 if is_pellet_spread else 6)

	var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else -1
	if shooter_id != local_id and spawned_players.has(shooter_id):
		var now_shot_ms := Time.get_ticks_msec()
		if now_shot_ms - int(_last_world_shot_ms.get(shooter_id, 0)) >= 75:
			_last_world_shot_ms[shooter_id] = now_shot_ms
			var shooter := spawned_players[shooter_id] as PlayerController
			var wsfx := str(GameState.get_weapon_def().get("sfx", "pistol"))
			shooter.play_world_sfx("pistol_distant" if wsfx == "pistol" else wsfx, -4.0)

	if shooter_id == local_id and not fb_kind.is_empty():
		var local_p := get_local_player()
		if local_p != null:
			if fb_kind == "headshot":
				local_p.play_hit_sfx("headshot", -0.5)
			elif fb_kind == "immortal":
				local_p.play_hit_sfx("ricochet", -1.5)
			elif fb_kind == "body":
				local_p.play_hit_sfx("hit", -1.0)
		hit_feedback.emit(fb_kind, fb_dmg, fb_pos)


@rpc("authority", "call_local", "reliable")
func _rpc_update_health(target_pid: int, new_hp: int, dmg_taken: int = 0, is_headshot: bool = false, attacker_pos: Vector3 = Vector3.ZERO) -> void:
	if spawned_players.has(target_pid):
		var p := spawned_players[target_pid] as PlayerController
		p.health = new_hp
		var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else -1
		if target_pid == local_id and dmg_taken > 0 and new_hp > 0:
			p.apply_local_damage_kick(dmg_taken, is_headshot)
			local_player_damaged.emit(dmg_taken, new_hp, is_headshot, attacker_pos)


# ==============================================================================
# DEATHS & ROUND OUTCOME EVALUATION
# ==============================================================================
func _host_handle_player_death(victim_id: int, killer_id: int, is_headshot: bool, is_melee: bool) -> void:
	var killer_is_shooter := spawned_players.has(killer_id) and (spawned_players[killer_id] as PlayerController).role == GameState.Role.SHOOTER
	_last_shooter_killed_by_shooter = killer_is_shooter
	_last_killer_peer_id = killer_id
	NetworkManager.record_stat_add(killer_id, "kills", 1)
	if is_headshot:
		NetworkManager.record_stat_add(killer_id, "headshots", 1)
	NetworkManager.record_stat_add(victim_id, "deaths", 1)
	_rpc_on_player_killed.rpc(victim_id, killer_id, is_headshot, is_melee)
	_host_evaluate_round_outcome()


func _get_short_weapon_badge(is_melee: bool) -> String:
	if is_melee:
		return "PILLADO" if GameState.is_tag_rules_mode() else "ENTE"
	if GameState.game_mode == GameState.GameMode.ONE_BULLET:
		return "UNA BALA"
	match GameState.selected_weapon:
		GameState.WeaponType.DEAGLE:
			return "DEAGLE"
		GameState.WeaponType.SHOTGUN:
			return "ESCOPETA"
		_:
			return "USP-S"


@rpc("authority", "call_local", "reliable")
func _rpc_on_player_killed(victim_id: int, killer_id: int, is_headshot: bool, is_melee: bool) -> void:
	var victim_pos := Vector3.ZERO
	var victim_node: PlayerController = null
	if spawned_players.has(victim_id):
		victim_node = spawned_players[victim_id] as PlayerController
		victim_pos = victim_node.global_position + Vector3(0.0, 1.2, 0.0)
		victim_node.set_dead_state()

	var killer_name: String = str(NetworkManager.players.get(killer_id, {}).get("name", "???"))
	var killer_role: int = int(NetworkManager.players.get(killer_id, {}).get("role", GameState.Role.ENTITY if is_melee else GameState.Role.SHOOTER))
	var victim_name: String = str(NetworkManager.players.get(victim_id, {}).get("name", "???"))
	var victim_role: int = int(NetworkManager.players.get(victim_id, {}).get("role", GameState.Role.SHOOTER))
	var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else -1

	if killer_id == local_id:
		var lp := get_local_player()
		if lp != null:
			lp.play_kill_sfx()

	if victim_id == local_id:
		if victim_node != null:
			victim_node.begin_death_cam(killer_id)
			victim_node.play_local_sfx("death_thud", -1.5)
		GameState.rumble_gamepad(0.80, 0.65, 0.22)
		var wep_lbl := "CUERPO A CUERPO" if is_melee else ("UNA BALA" if GameState.game_mode == GameState.GameMode.ONE_BULLET else str(GameState.get_weapon_def()["name"]).to_upper())
		local_player_killed.emit(killer_name, killer_role, wep_lbl, is_headshot, is_melee)

	var local_inv := 1 if (killer_id == local_id) else (2 if (victim_id == local_id) else 0)
	structured_killfeed_event.emit(
		killer_name,
		killer_role,
		victim_name,
		victim_role,
		_get_short_weapon_badge(is_melee),
		is_headshot,
		is_melee,
		local_inv
	)
	if is_melee and killer_id == local_id:
		hit_feedback.emit("melee", 999, victim_pos)


func _host_evaluate_round_outcome() -> void:
	if GameState.current_phase != GameState.MatchPhase.LIVE and GameState.current_phase != GameState.MatchPhase.FREEZE_TIME:
		return

	var active_shooters: Array[int] = []
	for pid_var in spawned_players.keys():
		var pid: int = int(pid_var)
		var p := spawned_players[pid] as PlayerController
		if p.role == GameState.Role.SHOOTER and p.is_alive and not p.is_downed:
			active_shooters.append(pid)

	if GameState.game_mode == GameState.GameMode.HOT_POTATO:
		if active_shooters.is_empty():
			_host_end_round_draw("NO QUEDAN CORREDORES")
		return

	# Case 1: All Shooters/Runners are caught/dead/downed -> The Entity (or Entities!) win the round!
	if active_shooters.is_empty():
		var alive_entities: Array[int] = []
		for eid in _entity_peer_ids:
			if NetworkManager.players.has(eid):
				alive_entities.append(eid)
		if alive_entities.size() == 1:
			var win_msg := "EL ENTE PILLÓ A TODOS" if GameState.is_tag_rules_mode() else ("EL ENTE DERRIBÓ AL EQUIPO" if GameState.game_mode == GameState.GameMode.COOP_BEACONS else "EL ENTE ELIMINÓ A TODOS")
			_host_award_round_win(alive_entities[0], win_msg)
		elif alive_entities.size() >= 2:
			var win_msg := "LOS ENTES PILLARON A TODOS" if GameState.is_tag_rules_mode() else "LOS ENTES ELIMINARON A TODOS"
			_host_award_team_win(alive_entities, win_msg, true)
		else:
			_host_end_round_draw("RONDA TERMINADA")
		return

	# Coop Beacons & Cursed Hill do not trigger the 25s Last Shooter timer cap
	if GameState.game_mode == GameState.GameMode.COOP_BEACONS or GameState.game_mode == GameState.GameMode.CURSED_HILL:
		return

	# Case 2: Only 1 Shooter/Runner left -> MUST survive escaping the Entity to win the round!
	if active_shooters.size() == 1 and NetworkManager.players.size() >= 3:
		var survivor_id := active_shooters[0]
		if not GameState.is_last_shooter_alert:
			GameState.is_last_shooter_alert = true
			var cap_t := 30.0 if GameState.is_tag_rules_mode() else GameState.LAST_SHOOTER_TIME_CAP
			GameState.phase_timer = minf(GameState.phase_timer, cap_t)
			_rpc_last_shooter_alert.rpc(survivor_id, GameState.phase_timer)


@rpc("authority", "call_local", "reliable")
func _rpc_last_shooter_alert(survivor_id: int, new_timer: float) -> void:
	GameState.is_last_shooter_alert = true
	GameState.phase_timer = new_timer
	var survivor_name: String = str(NetworkManager.players.get(survivor_id, {}).get("name", "Corredor"))
	var title := "¡ÚLTIMO CORREDOR!" if GameState.is_tag_rules_mode() else "¡ÚLTIMO PISTOLERO!"
	hud_message.emit(
		title,
		"%s debe sobrevivir %.0fs al Ente para ganar la ronda" % [survivor_name, new_timer],
		Color(1.0, 0.65, 0.2)
	)


func _host_handle_round_timeout() -> void:
	var alive_shooters: Array[int] = []
	for pid_var in spawned_players.keys():
		var pid: int = int(pid_var)
		var p := spawned_players[pid] as PlayerController
		if p.role == GameState.Role.SHOOTER and p.is_alive:
			alive_shooters.append(pid)

	if GameState.game_mode == GameState.GameMode.HOT_POTATO:
		# Whoever holds the Entity at 0.0s explodes! All Runners win +1 point!
		if _entity_peer_id != 0 and spawned_players.has(_entity_peer_id):
			_rpc_hot_potato_explode.rpc(_entity_peer_id)
		_host_award_team_win(alive_shooters, "¡LA PATATA EXPLOTÓ! (+1 PUNTO)")
		return

	if GameState.game_mode == GameState.GameMode.COOP_BEACONS:
		var alive_ents: Array[int] = []
		for eid in _entity_peer_ids:
			if NetworkManager.players.has(eid):
				alive_ents.append(eid)
		if alive_ents.size() == 1:
			_host_award_round_win(alive_ents[0], "SE AGOTÓ EL TIEMPO DE LAS BALIZAS")
		elif alive_ents.size() >= 2:
			_host_award_team_win(alive_ents, "SE AGOTÓ EL TIEMPO DE LAS BALIZAS", true)
		else:
			_host_end_round_draw("TIEMPO AGOTADO")
		return

	if GameState.game_mode == GameState.GameMode.CURSED_HILL:
		var best_pid := 0
		var best_sec := 0.1
		for sid in alive_shooters:
			var sc := float(_hill_scores.get(sid, 0.0))
			if sc > best_sec:
				best_sec = sc
				best_pid = sid
		if best_pid != 0:
			_host_award_round_win(best_pid, "MAYOR CONTROL DE LA ZONA (%.1fs)" % best_sec)
		else:
			_host_end_round_draw("TIEMPO AGOTADO — SIN CONTROL")
		return

	if GameState.is_tag_rules_mode():
		if alive_shooters.size() == 1:
			_host_award_round_win(alive_shooters[0], "SOBREVIVIÓ AL PILLA-PILLA")
		elif alive_shooters.size() > 1:
			_host_award_team_win(alive_shooters, "CORREDORES SOBREVIVIERON (+1 PUNTO)")
		else:
			_host_end_round_draw("TIEMPO AGOTADO")
		return

	if alive_shooters.size() == 1:
		_host_award_round_win(alive_shooters[0], "SOBREVIVIÓ AL ENTE")
	else:
		_host_end_round_draw("TIEMPO AGOTADO — EMPATE")


func _host_award_team_win(winner_ids: Array[int], reason: String, is_entity_team: bool = false) -> void:
	if winner_ids.is_empty():
		_host_end_round_draw("TIEMPO AGOTADO")
		return
	var goal := GameState.ENTITY_ROUNDS_TO_WIN if (is_entity_team and GameState.does_entity_win_at_five()) else GameState.rounds_to_win
	var names: Array[String] = []
	var match_winner_id := 0
	for sid in winner_ids:
		if NetworkManager.players.has(sid):
			NetworkManager.players[sid]["score"] = int(NetworkManager.players[sid].get("score", 0)) + 1
			names.append(str(NetworkManager.players[sid].get("name", "Jugador")))
			if int(NetworkManager.players[sid]["score"]) >= goal and match_winner_id == 0:
				match_winner_id = sid
	var scores_dict := _collect_scores_dict()
	if match_winner_id != 0:
		var wname: String = str(NetworkManager.players[match_winner_id].get("name", "Jugador"))
		_rpc_match_ended.rpc(match_winner_id, wname, scores_dict, goal, NetworkManager.match_stats)
	else:
		_rpc_round_ended.rpc(" + ".join(names), reason, scores_dict, goal)


func _host_award_round_win(winner_peer_id: int, reason: String) -> void:
	if NetworkManager.players.has(winner_peer_id):
		NetworkManager.players[winner_peer_id]["score"] = int(NetworkManager.players[winner_peer_id].get("score", 0)) + 1
	var winner_name: String = str(NetworkManager.players.get(winner_peer_id, {}).get("name", "Jugador"))
	var winner_score: int = int(NetworkManager.players.get(winner_peer_id, {}).get("score", 0))
	var scores_dict := _collect_scores_dict()

	# In PvP+Entity modes, the Entity wins the match upon reaching 5 points; Shooters use Host's rounds_to_win
	var is_entity_winner := _entity_peer_ids.has(winner_peer_id)
	var win_goal := GameState.ENTITY_ROUNDS_TO_WIN if (GameState.does_entity_win_at_five() and is_entity_winner) else GameState.rounds_to_win

	if winner_score >= win_goal:
		_rpc_match_ended.rpc(winner_peer_id, winner_name, scores_dict, win_goal, NetworkManager.match_stats)
	else:
		_rpc_round_ended.rpc(winner_name, reason, scores_dict, win_goal)


func _host_end_round_draw(reason: String) -> void:
	_rpc_round_ended.rpc("", reason, _collect_scores_dict())


@rpc("authority", "call_local", "reliable")
func _rpc_round_ended(winner_name: String, reason: String, scores_dict: Dictionary, target_goal: int = -1) -> void:
	GameState.current_phase = GameState.MatchPhase.ROUND_END
	GameState.phase_timer = GameState.ROUND_END_DELAY
	_apply_scores_dict(scores_dict)
	var goal_n := GameState.rounds_to_win if target_goal <= 0 else target_goal

	if winner_name.is_empty():
		hud_message.emit("RONDA EMPATADA", reason, Color(0.85, 0.85, 0.9))
	else:
		hud_message.emit(
			"%s GANA LA RONDA" % winner_name.to_upper(),
			"%s · Meta: %d puntos" % [reason, goal_n],
			Color(0.35, 1.0, 0.55)
		)
	match_state_changed.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_match_ended(winner_peer_id: int, winner_name: String, scores_dict: Dictionary, target_goal: int = -1, stats_dict: Dictionary = {}) -> void:
	GameState.current_phase = GameState.MatchPhase.MATCH_END
	GameState.phase_timer = 0.0
	_apply_scores_dict(scores_dict)
	for p in spawned_players.values():
		(p as PlayerController).is_round_locked = true

	var winner_score: int = int(scores_dict.get(winner_peer_id, 0))
	var goal_n := GameState.rounds_to_win if target_goal <= 0 else target_goal
	hud_message.emit(
		"🏆 ¡%s GANA LA PARTIDA!" % winner_name.to_upper(),
		"Alcanzó %d / %d puntos" % [winner_score, goal_n],
		Color(1.0, 0.85, 0.25)
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	match_ended_stats.emit(winner_peer_id, winner_name, scores_dict, stats_dict, goal_n)
	match_state_changed.emit()


func _host_advance_after_round_end() -> void:
	_host_start_next_round()


# ==============================================================================
# SPECIAL GAME MODES: HOT POTATO, COOP BEACONS, BLACKOUT, CURSED HILL
# ==============================================================================
func _host_sync_mode_props_after_physics() -> void:
	# Wait 1 physics step so freshly-built map StaticBody3D shapes are registered in PhysicsServer3D,
	# then snap all Beacons / Cursed Hill points to true floor height and broadcast identically to all peers!
	var expected_round := GameState.current_round
	await get_tree().physics_frame
	if not is_instance_valid(self) or not is_inside_tree() or not NetworkManager.is_host():
		return
	if GameState.current_round != expected_round:
		return
	if GameState.game_mode == GameState.GameMode.COOP_BEACONS and not _coop_beacons.is_empty():
		var synced: Array = []
		for b in _coop_beacons:
			synced.append(_snap_to_floor(b["pos"]))
		_rpc_apply_mode_prop_positions.rpc(synced)
	elif GameState.game_mode == GameState.GameMode.CURSED_HILL and not _hill_points.is_empty():
		var synced: Array = []
		for hp in _hill_points:
			synced.append(_snap_to_floor(hp))
		_rpc_apply_mode_prop_positions.rpc(synced)


@rpc("authority", "call_local", "reliable")
func _rpc_apply_mode_prop_positions(positions: Array) -> void:
	if GameState.game_mode == GameState.GameMode.COOP_BEACONS:
		for i in range(mini(positions.size(), _coop_beacons.size())):
			var p: Vector3 = positions[i]
			_coop_beacons[i]["pos"] = p
			var n := _coop_beacons[i]["node"] as Node3D
			if n != null and is_instance_valid(n):
				n.position = p
	elif GameState.game_mode == GameState.GameMode.CURSED_HILL and positions.size() > 0:
		_hill_points.clear()
		for pv in positions:
			_hill_points.append(pv as Vector3)
		_hill_index = clampi(_hill_index, 0, _hill_points.size() - 1)
		_hill_pos = _hill_points[_hill_index]
		if _hill_visual != null and is_instance_valid(_hill_visual):
			_hill_visual.position = _hill_pos


func _snap_to_floor(raw_pos: Vector3) -> Vector3:
	var world := get_world_3d()
	if world != null and world.direct_space_state != null:
		var q := PhysicsRayQueryParameters3D.create(Vector3(raw_pos.x, 7.0, raw_pos.z), Vector3(raw_pos.x, -1.0, raw_pos.z), 1)
		var hit := world.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			return Vector3(hp.x, hp.y + 0.05, hp.z)
	return Vector3(raw_pos.x, 0.08, raw_pos.z)


func _build_mode_props_for_round() -> void:
	if _mode_props_root != null and is_instance_valid(_mode_props_root):
		if _mode_props_root.get_parent() != null:
			_mode_props_root.get_parent().remove_child(_mode_props_root)
		_mode_props_root.queue_free()
	_mode_props_root = Node3D.new()
	_mode_props_root.name = "ModeProps"
	add_child(_mode_props_root)

	_coop_beacons.clear()
	_coop_revive_prog.clear()
	_hill_points.clear()
	_hill_scores.clear()
	_hill_visual = null
	_hill_label = null
	_mode_obj_sync_accum = 0.0

	var sa := spawn_shooter_a.global_position
	var sb := spawn_shooter_b.global_position
	var se := spawn_entity.global_position
	var center := Vector3((sa.x + sb.x) * 0.5, 0.05, (sa.z + sb.z) * 0.5)
	var pts: Array[Vector3] = [
		_snap_to_floor(Vector3(center.x, 0.0, center.z + 5.5)),
		_snap_to_floor(sa.lerp(center, 0.45)),
		_snap_to_floor(sb.lerp(center, 0.45)),
		_snap_to_floor(se.lerp(center, 0.42)),
		_snap_to_floor(Vector3(center.x, 0.0, -se.z * 0.48)),
	]

	if GameState.game_mode == GameState.GameMode.COOP_BEACONS:
		for i in range(GameState.COOP_BEACONS_TOTAL):
			var bpos := pts[i % pts.size()]
			var holder := Node3D.new()
			holder.position = bpos
			_mode_props_root.add_child(holder)

			var col_cyan := Color(0.18, 0.85, 1.0)
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(col_cyan.r, col_cyan.g, col_cyan.b, 0.48)
			mat.emission_enabled = true
			mat.emission = col_cyan
			mat.emission_energy_multiplier = 2.2

			var pillar := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.24
			pm.bottom_radius = 0.34
			pm.height = 3.2
			pm.radial_segments = 16
			pillar.mesh = pm
			pillar.position = Vector3(0.0, 1.6, 0.0)
			pillar.material_override = mat
			pillar.layers = 1
			pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(pillar)

			var ring := MeshInstance3D.new()
			var rm := TorusMesh.new()
			rm.inner_radius = 2.25
			rm.outer_radius = 2.45
			rm.rings = 28
			rm.ring_segments = 8
			ring.mesh = rm
			ring.position = Vector3(0.0, 0.08, 0.0)
			ring.material_override = mat
			ring.layers = 1
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(ring)

			var lbl := Label3D.new()
			lbl.position = Vector3(0.0, 3.6, 0.0)
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.text = "⚡ BALIZA %d" % (i + 1)
			lbl.font_size = 44
			lbl.outline_size = 10
			lbl.modulate = col_cyan
			lbl.no_depth_test = true
			holder.add_child(lbl)

			_coop_beacons.append({"pos": bpos, "progress": 0.0, "done": false, "node": holder, "mat": mat, "lbl": lbl})

	elif GameState.game_mode == GameState.GameMode.CURSED_HILL:
		_hill_points = pts
		_hill_index = 0
		_hill_pos = _hill_points[0]
		_hill_rotate_timer = GameState.CURSED_HILL_ROTATE_SECONDS

		_hill_visual = Node3D.new()
		_hill_visual.position = _hill_pos
		_mode_props_root.add_child(_hill_visual)

		var hcol := Color(0.95, 0.68, 0.16)
		var hmat := StandardMaterial3D.new()
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.albedo_color = Color(hcol.r, hcol.g, hcol.b, 0.24)
		hmat.emission_enabled = true
		hmat.emission = hcol
		hmat.emission_energy_multiplier = 2.0

		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 3.8
		bm.bottom_radius = 3.8
		bm.height = 4.6
		bm.radial_segments = 28
		beam.mesh = bm
		beam.position = Vector3(0.0, 2.3, 0.0)
		beam.material_override = hmat
		beam.layers = 1
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hill_visual.add_child(beam)

		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 3.65
		rm.outer_radius = 3.92
		rm.rings = 32
		rm.ring_segments = 8
		ring.mesh = rm
		ring.position = Vector3(0.0, 0.08, 0.0)
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.albedo_color = hcol
		rmat.emission_enabled = true
		rmat.emission = hcol
		rmat.emission_energy_multiplier = 2.6
		ring.material_override = rmat
		ring.layers = 1
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hill_visual.add_child(ring)

		_hill_label = Label3D.new()
		_hill_label.position = Vector3(0.0, 4.9, 0.0)
		_hill_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_hill_label.text = "👑 ZONA MALDITA"
		_hill_label.font_size = 52
		_hill_label.outline_size = 12
		_hill_label.modulate = hcol
		_hill_label.no_depth_test = true
		_hill_visual.add_child(_hill_label)


func _host_tick_special_modes(delta: float) -> void:
	var m := GameState.game_mode
	if GameState.is_blackout_mode(m):
		_blackout_pulse_accum = fmod(_blackout_pulse_accum + delta, 4.0)
		GameState.blackout_xray_on = (_blackout_pulse_accum < 1.4)
		_mode_obj_sync_accum += delta
		if _mode_obj_sync_accum >= 0.25:
			_mode_obj_sync_accum = 0.0
			var prefix := "🌑 APAGÓN PILLA-PILLA" if m == GameState.GameMode.BLACKOUT_TAG else "🌑 APAGÓN"
			var msg := ("%s · PULSO RAYOS X ACTIVO" % prefix) if GameState.blackout_xray_on else ("%s · USA TU LINTERNA PARA FRENAR AL ENTE" % prefix)
			_rpc_sync_mode_objective.rpc(msg, -1.0)
		return

	if m == GameState.GameMode.HOT_POTATO:
		_mode_obj_sync_accum += delta
		if _mode_obj_sync_accum >= 0.20:
			_mode_obj_sync_accum = 0.0
			var ent_name: String = str(NetworkManager.players.get(_entity_peer_id, {}).get("name", "Ente"))
			var hp_dur := maxf(GameState.get_effective_round_duration(), 1.0)
			var prog := clampf(1.0 - (GameState.phase_timer / hp_dur), 0.0, 1.0)
			_rpc_sync_mode_objective.rpc("💣 PATATA EN: %s  ·  EXPLOTA EN %.1fs" % [ent_name.to_upper(), GameState.phase_timer], prog)
		return

	if m == GameState.GameMode.COOP_BEACONS:
		var done_count := 0
		var active_prog := -1.0
		var status_str := ""
		# 1. Tick beacon charging by alive non-downed Shooters
		for bi in range(_coop_beacons.size()):
			var b: Dictionary = _coop_beacons[bi]
			if bool(b["done"]):
				done_count += 1
				continue
			var bpos: Vector3 = b["pos"]
			var charging := false
			for pid_v in spawned_players.keys():
				var p := spawned_players[int(pid_v)] as PlayerController
				if p == null or not p.is_alive or p.is_downed or p.role != GameState.Role.SHOOTER:
					continue
				if p.global_position.distance_to(bpos) <= 2.75:
					charging = true
					break
			if charging:
				b["progress"] = float(b["progress"]) + delta
				active_prog = clampf(float(b["progress"]) / GameState.COOP_BEACON_CHARGE_TIME, 0.0, 1.0)
				status_str = "⚡ CARGANDO BALIZA %d (%d%%) · %d / %d" % [bi + 1, int(active_prog * 100.0), done_count, GameState.COOP_BEACONS_TOTAL]
				if float(b["progress"]) >= GameState.COOP_BEACON_CHARGE_TIME:
					b["done"] = true
					done_count += 1
					_rpc_beacon_completed.rpc(bi, done_count)
			else:
				b["progress"] = maxf(0.0, float(b["progress"]) - delta * 0.45)

		# 2. Tick reviving downed teammates
		for pid_v in spawned_players.keys():
			var d_pid: int = int(pid_v)
			var downed_p := spawned_players[d_pid] as PlayerController
			if downed_p == null or not downed_p.is_alive or not downed_p.is_downed:
				continue
			var being_revived := false
			for h_pid_v in spawned_players.keys():
				var h_pid: int = int(h_pid_v)
				if h_pid == d_pid:
					continue
				var helper := spawned_players[h_pid] as PlayerController
				if helper == null or not helper.is_alive or helper.is_downed or helper.role != GameState.Role.SHOOTER:
					continue
				if helper.global_position.distance_to(downed_p.global_position) <= 2.55:
					being_revived = true
					break
			if being_revived:
				var rp := float(_coop_revive_prog.get(d_pid, 0.0)) + delta
				_coop_revive_prog[d_pid] = rp
				active_prog = clampf(rp / GameState.COOP_REVIVE_TIME, 0.0, 1.0)
				status_str = "🆘 REVIVIENDO A %s (%d%%)" % [downed_p.display_name.to_upper(), int(active_prog * 100.0)]
				if rp >= GameState.COOP_REVIVE_TIME:
					_coop_revive_prog[d_pid] = 0.0
					_rpc_set_player_downed.rpc(d_pid, false, 0)
			else:
				_coop_revive_prog[d_pid] = maxf(0.0, float(_coop_revive_prog.get(d_pid, 0.0)) - delta * 0.5)

		# 3. Check 5/5 Beacons Victory!
		if done_count >= GameState.COOP_BEACONS_TOTAL and not _is_free_practice():
			var team_ids: Array[int] = []
			for pid_v in spawned_players.keys():
				var p := spawned_players[int(pid_v)] as PlayerController
				if p != null and p.role == GameState.Role.SHOOTER:
					team_ids.append(int(pid_v))
			_host_award_team_win(team_ids, "¡5/5 BALIZAS ACTIVADAS!")
			return

		_mode_obj_sync_accum += delta
		if _mode_obj_sync_accum >= 0.16:
			_mode_obj_sync_accum = 0.0
			if status_str.is_empty():
				status_str = "⚡ BALIZAS ACTIVADAS: %d / %d" % [done_count, GameState.COOP_BEACONS_TOTAL]
			_rpc_sync_mode_objective.rpc(status_str, active_prog)
		return

	if m == GameState.GameMode.CURSED_HILL and not _hill_points.is_empty():
		_hill_rotate_timer -= delta
		if _hill_rotate_timer <= 0.0:
			_hill_rotate_timer = GameState.CURSED_HILL_ROTATE_SECONDS
			_hill_index = (_hill_index + 1) % _hill_points.size()
			_hill_pos = _hill_points[_hill_index]
			_rpc_set_hill_pos.rpc(_hill_pos)

		var inside_ids: Array[int] = []
		for pid_v in spawned_players.keys():
			var pid: int = int(pid_v)
			var p := spawned_players[pid] as PlayerController
			if p == null or not p.is_alive or p.role != GameState.Role.SHOOTER:
				continue
			var d := p.global_position - _hill_pos
			if absf(d.y) <= 2.8 and (d.x * d.x + d.z * d.z) <= (3.85 * 3.85):
				inside_ids.append(pid)

		var leader_prog := -1.0
		var hill_msg := ""
		if inside_ids.size() == 1:
			var cap_id := inside_ids[0]
			var new_s := float(_hill_scores.get(cap_id, 0.0)) + delta
			_hill_scores[cap_id] = new_s
			leader_prog = clampf(new_s / GameState.CURSED_HILL_GOAL_SECONDS, 0.0, 1.0)
			var cname: String = str(NetworkManager.players.get(cap_id, {}).get("name", "Pistolero"))
			hill_msg = "👑 %s CAPTURANDO: %.1f / %.0fs · ROTA EN %.0fs" % [cname.to_upper(), new_s, GameState.CURSED_HILL_GOAL_SECONDS, _hill_rotate_timer]
			if new_s >= GameState.CURSED_HILL_GOAL_SECONDS and not _is_free_practice():
				_host_award_round_win(cap_id, "DOMINÓ LA ZONA MALDITA (25s)")
				return
		elif inside_ids.size() >= 2:
			hill_msg = "⚔ ZONA EN DISPUTA · ROTA EN %.0fs" % _hill_rotate_timer
		else:
			hill_msg = "👑 ZONA MALDITA LIBRE · ROTA EN %.0fs" % _hill_rotate_timer

		_mode_obj_sync_accum += delta
		if _mode_obj_sync_accum >= 0.16:
			_mode_obj_sync_accum = 0.0
			_rpc_sync_mode_objective.rpc(hill_msg, leader_prog)


@rpc("authority", "call_local", "reliable")
func _rpc_hot_potato_swap(old_entity_id: int, new_entity_id: int, new_timer: float) -> void:
	_entity_peer_id = new_entity_id
	_entity_peer_ids = [new_entity_id]
	_entity_frozen_map.clear()
	_entity_gaze_slow_map.clear()
	_entity_currently_frozen = false
	_entity_currently_gaze_slowed = false
	GameState.phase_timer = new_timer
	if spawned_players.has(old_entity_id):
		var old_e := spawned_players[old_entity_id] as PlayerController
		old_e.set_frozen_state(false)
		old_e.set_gaze_slowed_state(false)
		old_e.swap_role_live(GameState.Role.SHOOTER, 0.0)
		if NetworkManager.players.has(old_entity_id):
			NetworkManager.players[old_entity_id]["role"] = GameState.Role.SHOOTER
	if spawned_players.has(new_entity_id):
		var new_e := spawned_players[new_entity_id] as PlayerController
		new_e.set_frozen_state(false)
		new_e.set_gaze_slowed_state(false)
		new_e.swap_role_live(GameState.Role.ENTITY, 1.8)
		BulletImpactVfx.spawn_sparks(vfx_container, new_e.global_position + Vector3(0.0, 1.1, 0.0), Vector3.UP, Color(1.0, 0.45, 0.12), 18)
		if NetworkManager.players.has(new_entity_id):
			NetworkManager.players[new_entity_id]["role"] = GameState.Role.ENTITY
	var new_name: String = str(NetworkManager.players.get(new_entity_id, {}).get("name", "Jugador"))
	killfeed_event.emit("💣 ¡PATATA PASADA A %s!" % new_name.to_upper(), Color(1.0, 0.55, 0.15))
	hud_message.emit("💣 ¡CAMBIO DE ENTE!", "%s tiene la patata · 1.8s para escapar" % new_name, Color(1.0, 0.45, 0.15))


@rpc("authority", "call_local", "reliable")
func _rpc_hot_potato_explode(entity_id: int) -> void:
	if spawned_players.has(entity_id):
		var e := spawned_players[entity_id] as PlayerController
		BulletImpactVfx.spawn_sparks(vfx_container, e.global_position + Vector3(0.0, 1.1, 0.0), Vector3.UP, Color(1.0, 0.25, 0.12), 28)
		e.set_dead_state()


@rpc("authority", "call_local", "reliable")
func _rpc_set_player_downed(target_pid: int, downed: bool, attacker_id: int = 0) -> void:
	if spawned_players.has(target_pid):
		var p := spawned_players[target_pid] as PlayerController
		p.set_downed_state(downed)
		var pname: String = str(NetworkManager.players.get(target_pid, {}).get("name", p.display_name))
		if downed:
			killfeed_event.emit("🆘 %s DERRIBADO — ¡Acércate 2s para revivirlo!" % pname, Color(1.0, 0.72, 0.16))
			var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else -1
			if attacker_id == local_id:
				hit_feedback.emit("melee", 999, p.global_position + Vector3(0.0, 1.0, 0.0))
		else:
			killfeed_event.emit("💚 ¡%s HA SIDO REVIVIDO!" % pname, Color(0.35, 1.0, 0.58))
			hud_message.emit("💚 ¡REVIVIDO!", "%s vuelve a la acción" % pname, Color(0.35, 1.0, 0.58))


@rpc("authority", "call_local", "reliable")
func _rpc_beacon_completed(beacon_idx: int, total_done: int) -> void:
	if beacon_idx >= 0 and beacon_idx < _coop_beacons.size():
		var b: Dictionary = _coop_beacons[beacon_idx]
		b["done"] = true
		var mat := b["mat"] as StandardMaterial3D
		var lbl := b["lbl"] as Label3D
		var col_ok := Color(0.28, 1.0, 0.55)
		if mat != null:
			mat.albedo_color = Color(col_ok.r, col_ok.g, col_ok.b, 0.52)
			mat.emission = col_ok
		if lbl != null:
			lbl.text = "✓ BALIZA %d ACTIVA" % (beacon_idx + 1)
			lbl.modulate = col_ok
		BulletImpactVfx.spawn_sparks(vfx_container, b["pos"] + Vector3(0.0, 1.5, 0.0), Vector3.UP, col_ok, 20)
	killfeed_event.emit("⚡ ¡Baliza %d activada! (%d / %d)" % [beacon_idx + 1, total_done, GameState.COOP_BEACONS_TOTAL], Color(0.32, 1.0, 0.62))


@rpc("authority", "call_local", "reliable")
func _rpc_set_hill_pos(new_pos: Vector3) -> void:
	_hill_pos = new_pos
	if _hill_visual != null and is_instance_valid(_hill_visual):
		_hill_visual.position = new_pos
	BulletImpactVfx.spawn_sparks(vfx_container, new_pos + Vector3(0.0, 1.0, 0.0), Vector3.UP, Color(1.0, 0.78, 0.22), 18)
	killfeed_event.emit("👑 ¡La Zona Maldita ha cambiado de posición!", Color(1.0, 0.78, 0.22))


@rpc("authority", "call_local", "unreliable_ordered")
func _rpc_sync_mode_objective(text: String, progress: float) -> void:
	GameState.mode_objective_text = text
	GameState.mode_objective_progress = progress


func get_climb_links() -> Array:
	return _map_data.get("climb_links", [])


func get_ai_objective_pos(for_role: int, from_pos: Vector3) -> Vector3:
	if for_role != GameState.Role.SHOOTER:
		return Vector3.INF
	if GameState.game_mode == GameState.GameMode.COOP_BEACONS:
		# Prioritize reviving a downed teammate first!
		var best_rev := Vector3.INF
		var best_rev_d := INF
		for pid_v in spawned_players.keys():
			var p := spawned_players[int(pid_v)] as PlayerController
			if p != null and p.is_alive and p.is_downed and p.role == GameState.Role.SHOOTER:
				var d := from_pos.distance_to(p.global_position)
				if d < best_rev_d:
					best_rev_d = d
					best_rev = p.global_position
		if best_rev != Vector3.INF:
			return best_rev
		# Otherwise head to nearest uncompleted beacon!
		var best_b := Vector3.INF
		var best_bd := INF
		for b in _coop_beacons:
			if not bool(b.get("done", false)):
				var bp: Vector3 = b["pos"]
				var d := from_pos.distance_to(bp)
				if d < best_bd:
					best_bd = d
					best_b = bp
		return best_b
	elif GameState.game_mode == GameState.GameMode.CURSED_HILL and not _hill_points.is_empty():
		return _hill_pos
	return Vector3.INF


func host_execute_bot_ability(bot_id: int, ability_id: String, origin: Vector3, look_dir: Vector3) -> void:
	if not NetworkManager.is_host() or GameState.current_phase != GameState.MatchPhase.LIVE:
		return
	if not spawned_players.has(bot_id):
		return
	_host_apply_ability(bot_id, ability_id, origin, look_dir, 0)


func _collect_scores_dict() -> Dictionary:
	var out: Dictionary = {}
	for pid in NetworkManager.players.keys():
		out[int(pid)] = int(NetworkManager.players[pid].get("score", 0))
	return out


func _apply_scores_dict(scores_dict: Dictionary) -> void:
	for pid_var in scores_dict.keys():
		var pid: int = int(pid_var)
		if NetworkManager.players.has(pid):
			NetworkManager.players[pid]["score"] = int(scores_dict[pid_var])
	NetworkManager.players_updated.emit()
