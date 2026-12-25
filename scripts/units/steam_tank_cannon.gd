class_name SteamTankCannon extends SteamTank

## Dampfpanzer mit Kanone (Paket 3, user spec 2026-12-20 night): four big wheels, a crude
## cannon on a sliding sled (+-80 deg turret). One shot every 1.9 s, a ball magazine of 3
## at the rear of the barrel (the balls slide forward), 3 s reload with the magazine
## animation, 15 m. A ball does what a catapult stone does (shockwave, one building
## stage), but flies fast and flat and leaves no lava (iron, not fire).

const PULLEY_SHARE: float = 0.5417
const BELT_UV_PER_TURN: float = 3.5478
const CONROD_LENGTH: float = 0.28
## The sled runs back this far on a shot (fast), then forward again (slow).
const RECOIL: float = 0.35
const RECOIL_BACK_TIME: float = 0.06
const RECOIL_RETURN_TIME: float = 1.2
## The cannon ball: flat speed and arc height.
const BALL_SPEED: float = 26.0
const BALL_ARC: float = 1.2
## Reload animation: the magazine lid swings open this far (rad, model LID_TILT).
const LID_OPEN: float = 1.40
## After a shot the balls slide one place down the chute (model NACHRUTSCH, in
## BallMagazine space).
const BALL_STEP: Vector3 = Vector3(0.0, -0.131, 0.131)
## Loading (user spec 2026-12-20 spät): the lowest ball lies on the breech hatch
## (BreechHatch, a trapdoor into the barrel, hinge along the barrel, open = +rotation.z
## 1.05). After a shot the hatch opens, the ball drops into the barrel (BALL_DROP down
## to the bore axis, BallMagazine space), the hatch shuts and the rest slide down.
## So the chute shows ammo - 1 balls: the one in the barrel counts as ammo.
## Times after the shot (s): hatch open, drop, hatch shut, slide.
const HATCH_OPEN: float = 1.05
const BALL_DROP: Vector3 = Vector3(0.0, -0.27, 0.0)
const LOAD_HATCH_OPEN: Vector2 = Vector2(0.15, 0.3)
const LOAD_DROP: Vector2 = Vector2(0.3, 0.45)
const LOAD_HATCH_SHUT: Vector2 = Vector2(0.45, 0.6)
const LOAD_SLIDE: Vector2 = Vector2(0.6, 0.95)

var _sled: Node3D = null
var _sled_rest_z: float = 0.0
var _balls: Array[Node3D] = []
var _ball_rest: Array[Vector3] = []
var _lid: Node3D = null
var _lid_rest_x: float = 0.0
var _hatch: Node3D = null
var _hatch_rest_z: float = 0.0
var _flash: MeshInstance3D = null


func _init() -> void:
	super()
	_set_hull_health(Balance.STEAM_TANK_CANNON_HP)
	turret_arc = Balance.STEAM_TANK_CANNON_TURRET_ARC
	fire_range_m = Balance.STEAM_TANK_CANNON_RANGE
	golem_reach_step = Balance.STEAM_TANK_CANNON_GOLEM_REACH_BONUS
	min_range = Balance.STEAM_TANK_CANNON_MIN_RANGE
	magazine = Balance.STEAM_TANK_CANNON_MAGAZINE
	ammo = magazine
	shot_interval_s = Balance.STEAM_TANK_CANNON_SHOT_INTERVAL
	reload_time_s = Balance.STEAM_TANK_CANNON_RELOAD_TIME
	board_cost = Balance.STEAM_TANK_CANNON_BOARDS
	turret_pivot_offset = 0.35
	muzzle_reach = 1.6
	muzzle_height = 1.5
	projectile_speed = BALL_SPEED
	needs_line = false
	hits_airships = true   # like the catapult (user spec 2026-12-20 spät)
	hits_vehicles = true   # vehicles directly, like the catapult (user spec 2026-12-21)
	chassis_half_length = 1.85
	chassis_half_width = 1.3
	vehicle_separation = 2.7
	vehicle_ring_scale = 6.5
	model_path = "models/units/steam_tank_cannon.glb"


func unit_kind() -> StringName:
	return &"steam_tank_cannon"


func _pulley_share() -> float:
	return PULLEY_SHARE


func _belt_uv_per_turn() -> float:
	return BELT_UV_PER_TURN


func _conrod_length() -> float:
	return CONROD_LENGTH


func _fire_shot(aim: Vector3) -> void:
	if _flash != null:
		_flash.visible = true
	if path_service == null or not (path_service is UnitManager):
		return
	var from: Vector3 = _turret_pivot() + turret_heading() * muzzle_reach
	from.y = terrain_data.get_height(from.x, from.z) if terrain_data != null else position.y
	var air: bool = _gun_target is Airship
	var target: Vector3 = aim
	if not air:
		target.y = terrain_data.get_height(aim.x, aim.z) if terrain_data != null else aim.y
	var shot: SiegeShot = SiegeShot.new()
	shot.speed = BALL_SPEED
	shot.arc_height = BALL_ARC
	shot.spawns_lava = false
	shot.iron_ball = true
	shot.setup(tribe_id, from, target, self, path_service as UnitManager, terrain_data,
		building_manager)
	# Aimed at an airship hull: a miss fizzles in the air (like the catapult).
	shot.air_shot = air
	path_service.register_projectile(shot)
	_play_sfx(&"siege_fire")


func _setup_weapon_parts(custom: Node3D) -> void:
	_sled = custom.find_child("Sled", true, false) as Node3D
	if _sled != null:
		_sled_rest_z = _sled.position.z
	for i in range(1, 4):
		var b: Node3D = custom.find_child("Ball_%d" % i, true, false) as Node3D
		if b != null:
			_balls.append(b)
			_ball_rest.append(b.position)
	_lid = custom.find_child("MagazineLid", true, false) as Node3D
	if _lid != null:
		_lid_rest_x = _lid.rotation.x
	_hatch = custom.find_child("BreechHatch", true, false) as Node3D
	if _hatch != null:
		_hatch_rest_z = _hatch.rotation.z
	var muzzle: Node3D = custom.find_child("Muzzle", true, false) as Node3D
	if is_inside_tree() and _turret_node != null:
		var to_root: Transform3D = custom.global_transform.affine_inverse()
		var pivot: Vector3 = (to_root * _turret_node.global_transform).origin
		turret_pivot_offset = pivot.z
		if muzzle != null:
			var m: Vector3 = (to_root * muzzle.global_transform).origin
			muzzle_reach = maxf(m.z - pivot.z, 0.5)
			muzzle_height = m.y
	if muzzle != null:
		_flash = MeshInstance3D.new()
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = 0.35
		sphere.height = 0.7
		_flash.mesh = sphere
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.75, 0.3, 0.85)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash.material_override = mat
		_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flash.visible = false
		muzzle.add_child(_flash)


func _pose_weapon(_delta: float) -> void:
	if _sled != null:
		var z: float = _since_shot
		var k: float = z / RECOIL_BACK_TIME if z < RECOIL_BACK_TIME \
			else maxf(0.0, 1.0 - (z - RECOIL_BACK_TIME) / RECOIL_RETURN_TIME)
		_sled.position.z = _sled_rest_z - RECOIL * smoothstep(0.0, 1.0, k)
	if _flash != null and _since_shot > 0.08:
		_flash.visible = false
	_pose_loading()


## Lid, hatch and balls for the current magazine state (see LOAD_*). Reloading
## (3 s, only after the last ball): the lid opens, the chute fills up ball by ball,
## the lid shuts and the first ball is loaded like after a shot.
func _pose_loading() -> void:
	var lid: float = 0.0
	var t: float = _since_shot   # time into the loading cycle
	var in_chute: int = ammo     # balls in the chute before the drop
	if _reload_left > 0.0:
		var q: float = 1.0 - clampf(_reload_left / maxf(reload_time(), 0.001), 0.0, 1.0)
		var fill: float = clampf((q - 0.15) / 0.45, 0.0, 1.0)
		in_chute = int(floor(fill * float(magazine) + 0.0001))
		lid = clampf(minf(q / 0.12, (0.7 - q) / 0.1), 0.0, 1.0)
		# The last part of the reload loads the first ball (same steps, squeezed).
		var load_start: float = 0.72
		t = -1.0 if q < load_start else \
			(q - load_start) / (1.0 - load_start) * LOAD_SLIDE.y
	elif ammo <= 0:
		in_chute = 0
		t = -1.0
	var hatch: float = 0.0
	var drop: float = 0.0
	var slide: float = 0.0
	if t >= 0.0:
		hatch = minf(_phase(t, LOAD_HATCH_OPEN), 1.0 - _phase(t, LOAD_HATCH_SHUT))
		drop = _phase(t, LOAD_DROP)
		slide = _phase(t, LOAD_SLIDE)
	for i in range(_balls.size()):
		var ball: Node3D = _balls[i]
		if t < 0.0 or drop <= 0.0:
			# Before the drop (or no loading): the chute as it is.
			ball.visible = i < in_chute
			ball.position = _ball_rest[i]
		elif drop < 1.0:
			# The lowest ball falls through the open hatch, the others wait.
			ball.visible = i < in_chute
			ball.position = _ball_rest[i] + (BALL_DROP * smoothstep(0.0, 1.0, drop) if i == 0
				else Vector3.ZERO)
		else:
			# Dropped: ball i comes from the place of ball i+1.
			ball.visible = i < in_chute - 1
			ball.position = _ball_rest[i] - BALL_STEP * (1.0 - smoothstep(0.0, 1.0, slide))
	if _lid != null:
		_lid.rotation.x = _lid_rest_x - LID_OPEN * smoothstep(0.0, 1.0, lid)
	if _hatch != null:
		_hatch.rotation.z = _hatch_rest_z + HATCH_OPEN * smoothstep(0.0, 1.0, hatch)


## 0 before span.x, 1 after span.y, linear between.
static func _phase(t: float, span: Vector2) -> float:
	return clampf((t - span.x) / maxf(span.y - span.x, 0.001), 0.0, 1.0)
