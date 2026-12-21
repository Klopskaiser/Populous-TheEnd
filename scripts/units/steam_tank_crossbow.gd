class_name SteamTankCrossbow extends SteamTank

## Dampfpanzer mit Bolzenwerfer (Paket 3, user spec 2026-12-20 night): big front wheel,
## small rear wheel, a crossbow turret (+-100 deg). 150 shots/min, magazine 25, 3 s
## reload, 13 m; its bolts are the Bolzenwerfer's (FlakBolt: pierce, same damage).
## The crossbow cocks and reloads like the Bolzenwerfer (FlakRig with the tank's longer
## limbs; the pulley belongs to the steam engine, SteamTankParts).

## Contract numbers of steam_tank_crossbow.glb (tools/fahrzeuge/LIESMICH.md).
const PULLEY_SHARE: float = 0.5455
const BELT_UV_PER_TURN: float = 3.2986
const CONROD_LENGTH: float = 0.24
const LIMB_RELAX: float = 0.0933

var _rig: FlakRig = null
var _cycle_time: float = 1000.0
var _cycle_len: float = 0.4
var _shown_fill: float = 1.0


func _init() -> void:
	super()
	_set_hull_health(Balance.STEAM_TANK_CROSSBOW_HP)
	turret_arc = Balance.STEAM_TANK_CROSSBOW_TURRET_ARC
	fire_range_m = Balance.STEAM_TANK_CROSSBOW_RANGE
	min_range = 1.0
	magazine = Balance.STEAM_TANK_CROSSBOW_MAGAZINE
	ammo = magazine
	shot_interval_s = Balance.STEAM_TANK_CROSSBOW_SHOT_INTERVAL
	reload_time_s = Balance.STEAM_TANK_CROSSBOW_RELOAD_TIME
	board_cost = Balance.STEAM_TANK_CROSSBOW_BOARDS
	turret_pivot_offset = 0.3
	muzzle_reach = 1.1
	muzzle_height = 1.7
	projectile_speed = FlakBolt.SPEED
	needs_line = true
	chassis_half_length = 1.65
	chassis_half_width = 1.15
	vehicle_separation = 2.4
	vehicle_ring_scale = 6.0
	model_path = "models/units/steam_tank_crossbow.glb"


func unit_kind() -> StringName:
	return &"steam_tank_crossbow"


func _pulley_share() -> float:
	return PULLEY_SHARE


func _belt_uv_per_turn() -> float:
	return BELT_UV_PER_TURN


func _conrod_length() -> float:
	return CONROD_LENGTH


func _fire_shot(aim: Vector3) -> void:
	_cycle_time = 0.0
	_cycle_len = _shot_cooldown
	if path_service == null:
		return
	var head: Vector3 = turret_heading()
	var muzzle: Vector3 = _turret_pivot() + head * muzzle_reach
	muzzle.y = (terrain_data.get_height(muzzle.x, muzzle.z) if terrain_data != null \
		else position.y) + FlakBolt.FLY_HEIGHT
	var bolt: FlakBolt = FlakBolt.new()
	bolt.setup(self, muzzle, muzzle + head * maxf(_flat_dist(muzzle, aim), 1.0), fire_range())
	path_service.register_projectile(bolt)
	if is_inside_tree():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_sfx(&"flak_fire"):
			audio.play_sfx(&"flak_fire", position)
			return
	_emit_combat_hit(&"throw")


func _fire(aim: Vector3) -> void:
	var was: int = ammo
	super._fire(aim)
	if was > 0 and ammo <= 0:
		_play_sfx(&"flak_reload")


func _on_reloaded() -> void:
	_play_sfx(&"flak_reload_done")


func _setup_weapon_parts(custom: Node3D) -> void:
	var muzzle: Node3D = custom.find_child("Muzzle", true, false) as Node3D
	_read_turret_geometry(custom, muzzle)
	_rig = FlakRig.new()
	_rig.limb_relax = LIMB_RELAX
	_rig.drives_pulley = false
	if not _rig.setup(custom):
		_rig = null


## Turret axis and muzzle from the model (root-local, z = ahead).
func _read_turret_geometry(custom: Node3D, muzzle: Node3D) -> void:
	if not is_inside_tree() or _turret_node == null:
		return
	var to_root: Transform3D = custom.global_transform.affine_inverse()
	var pivot: Vector3 = (to_root * _turret_node.global_transform).origin
	turret_pivot_offset = pivot.z
	if muzzle != null:
		var m: Vector3 = (to_root * muzzle.global_transform).origin
		muzzle_reach = maxf(m.z - pivot.z, 0.3)
		muzzle_height = m.y


func _pose_weapon(delta: float) -> void:
	_cycle_time += delta
	if _rig == null:
		return
	var phase: float = clampf(_cycle_time / maxf(_cycle_len, 0.001), 0.0, 1.0)
	var reloading: bool = _reload_left > 0.0
	_rig.pose_cycle(phase, _cycle_time, ammo > 0 and not reloading)
	if reloading:
		var q: float = 1.0 - clampf(_reload_left / maxf(reload_time(), 0.001), 0.0, 1.0)
		_shown_fill = FlakRig.reload_fill(q)
		_rig.pose_magazine(FlakRig.reload_tilt(q), _shown_fill)
	else:
		_shown_fill = move_toward(_shown_fill, float(ammo) / float(magazine), 2.5 * delta)
		_rig.pose_magazine(0.0, _shown_fill)
