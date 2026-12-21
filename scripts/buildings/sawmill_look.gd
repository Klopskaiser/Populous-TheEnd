class_name SawmillLook extends Node3D

## Moving parts and a visible worker of the sawmill (user spec 2026-12-20 evening):
## while the saw runs (Sawmill.is_working) the steam engine turns the flywheel, the
## crank drives the frame saw up and down, and one brave walks between the log pile,
## the log carriage and the board stack. Each log he brings appears on the carriage when
## he arrives there (user spec 2026-12-20 night) and travels through the saw until the
## next one comes; the carriage pushes it up to the feed roller and rolls back.
##
## Purely visual: no simulation state, no RNG, nothing saved. The parts are the model
## nodes named in tools/gebaeude/modelle/saegewerk.py (TEILE), built at their rest pose
## with their origin at the model origin; this node sets their transforms from the
## crank kinematics, with the measurements of that module. The worker is a stand-in
## brave registered ONLY with the UnitRenderer (not with a tribe or the UnitManager): it
## looks like the real thing (tribe colour, eight views, fog) but no one can select,
## attack or count it. It stands for one of the housed workers.

## Hall measurements of saegewerk.py (Blender metres before scaling: x right, y back,
## z up) and the scale/offset the 7x7 model applies to the hall.
const S: float = 1.15
const DX: float = 0.10
const DY: float = 1.20
const XC: float = 0.08          # shaft (along y): x
const ZC: float = 0.70          # shaft: height
const KR: float = 0.16          # frame-saw crank radius
const KW0: float = 2.0071286    # its rest angle, 115 degrees (from +x towards +z)
const ARM_Z0: float = 1.50      # joint of the connecting rod on the saw frame, at rest
const KRD: float = 0.25         # steam crank radius (on the flywheel)
const KWD0: float = 0.4363323   # its rest angle, 25 degrees
const XK0: float = 1.24         # crosshead at rest (moves along x at height ZC)

## Shaft revolutions per second at full speed, and how fast the machine spins up and
## runs out (fraction of full speed per second).
const REVS_PER_S: float = 1.1
const SPIN_RATE: float = 0.8

const PART_FRAME: String = "saege_gatter"
const PART_SHAFT: String = "saege_welle"
const PART_SAW_ROD: String = "saege_pleuel_gatter"
const PART_CROSSHEAD: String = "saege_kreuzkopf"
const PART_STEAM_ROD: String = "saege_pleuel_dampf"
const PART_LOG: String = "saege_stamm"
const PART_CART: String = "saege_wagen"
const MAIN_MESH: String = "sawmill"

## Log and carriage (saegewerk.py, LIESMICH "Sägewerk"): built at the start position,
## both move along model -z towards the saw. The log runs LOG_TRAVEL until its rear end
## is past the blades, the carriage pushes it CART_TRAVEL (then it stands at the feed
## roller), waits there until the log is through the saw and only then rolls back, in
## CART_BACK seconds (user spec 2026-12-21: it went back too early). The log is cut
## through LOG_SPARE seconds before the next one arrives (then hidden: it is boards
## now), which leaves the carriage time to be back at the start.
const LOG_TRAVEL: float = 2.047
const CART_TRAVEL: float = 0.661
const CART_BACK: float = 1.8
const LOG_SPARE: float = 2.0

## Worker route in MODEL coordinates (Blender x, y of the 7x7 model): at the log pile,
## beside the log carriage, in front of the carriage, at the board stack.
const AT_LOGS: Vector2 = Vector2(-0.20, -2.55)
const AT_CARRIAGE: Vector2 = Vector2(-0.35, -0.30)
const BEFORE_CARRIAGE: Vector2 = Vector2(-1.10, -1.55)
const AT_STACK: Vector2 = Vector2(-2.40, -1.35)
## The loop: [target, anim, seconds (0 = walk there), facing (model x, y) while standing].
## Reaching leg DELIVERY_LEG (at the carriage with the log) delivers a new log.
const ROUTE: Array = [
	[AT_LOGS, &"idle", 1.2, Vector2(1, 0)],
	[AT_CARRIAGE, &"carry_walk", 0.0, Vector2.ZERO],
	[AT_CARRIAGE, &"attack", 4.0, Vector2(-1, 0.3)],
	[BEFORE_CARRIAGE, &"carry_boards_walk", 0.0, Vector2.ZERO],
	[AT_STACK, &"carry_boards_walk", 0.0, Vector2.ZERO],
	[AT_STACK, &"carry_boards", 0.8, Vector2(0, 1)],
	[AT_STACK, &"idle", 0.6, Vector2(0, 1)],
	[AT_LOGS, &"walk", 0.0, Vector2.ZERO],
]
const DELIVERY_LEG: int = 2
const WALK_SPEED: float = 1.4
const WORKER_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")

var sawmill: Sawmill = null

var _model: Node3D = null
var _parts: Dictionary = {}
var _angle: float = 0.0
var _speed: float = 0.0
var _rod_len: float = 0.0
var _steam_rod_len: float = 0.0

var _worker: Brave = null
var _renderer: UnitRenderer = null
var _leg: int = 0
var _leg_time: float = 0.0
var _worker_pos: Vector2 = AT_LOGS
## Seconds of work since the last log arrived on the carriage; starts at 0 = the log of
## the model at the start position.
var _since_log: float = 0.0
var _main: Node3D = null


func _ready() -> void:
	var pin: Vector2 = _pin(KR, KW0)
	_rod_len = Vector2(pin.x - XC, ARM_Z0 - pin.y).length()
	var steam: Vector2 = _pin(KRD, KWD0)
	_steam_rod_len = Vector2(XK0 - steam.x, steam.y - ZC).length()


func _exit_tree() -> void:
	_drop_worker()


func _process(delta: float) -> void:
	if sawmill == null or not is_instance_valid(sawmill):
		return
	_find_parts()
	var working: bool = sawmill.is_working() and not sawmill._destroyed
	_speed = move_toward(_speed, 1.0 if working else 0.0, delta * SPIN_RATE)
	if _speed > 0.0 and not _parts.is_empty():
		_angle = fmod(_angle + _speed * REVS_PER_S * TAU * delta, TAU)
		_pose_parts()
	if working:
		_tick_worker(delta)
		_since_log += delta
		# No worker (no renderer): the logs still come in the worker's rhythm.
		if _worker == null and _since_log >= loop_duration():
			_since_log = 0.0
	else:
		_drop_worker()
	_pose_log()


# --- Machine ----------------------------------------------------------------------------

func _find_parts() -> void:
	var root: Node3D = sawmill._mesh_root
	if root == _model:
		return
	_model = root
	_parts.clear()
	if root == null:
		return
	_main = root.find_child(MAIN_MESH, true, false) as Node3D
	for n in [PART_FRAME, PART_SHAFT, PART_SAW_ROD, PART_CROSSHEAD, PART_STEAM_ROD,
			PART_LOG, PART_CART]:
		var node: Node3D = root.find_child(n, true, false) as Node3D
		if node != null:
			_parts[n] = node
	if not _parts.is_empty():
		_pose_parts()


## Crank pin (hall x, z) at radius r and angle a around the shaft.
static func _pin(r: float, a: float) -> Vector2:
	return Vector2(XC + r * cos(a), ZC + r * sin(a))


## Hall point (x, z) in the model's local Godot frame (x, up, -y); the crank plane
## is a plane z = const there, so the third coordinate is left at 0.
static func _local(p: Vector2) -> Vector3:
	return Vector3(p.x * S + DX, p.y * S, 0.0)


## Where the saw frame and the crosshead stand at shaft angle `angle` (0 = rest):
## {pin, arm_z, steam_pin, cross_x}, in hall coordinates.
func crank_state(angle: float) -> Dictionary:
	var pin: Vector2 = _pin(KR, KW0 + angle)
	var arm_z: float = pin.y + sqrt(maxf(0.0, _rod_len * _rod_len - pow(pin.x - XC, 2.0)))
	var steam: Vector2 = _pin(KRD, KWD0 + angle)
	var cross_x: float = steam.x + sqrt(maxf(0.0,
		_steam_rod_len * _steam_rod_len - pow(steam.y - ZC, 2.0)))
	return {"pin": pin, "arm_z": arm_z, "steam_pin": steam, "cross_x": cross_x}


func _pose_parts() -> void:
	var st: Dictionary = crank_state(_angle)
	var rest: Dictionary = crank_state(0.0)
	var shaft: Node3D = _parts.get(PART_SHAFT)
	if shaft != null:
		var pivot: Vector3 = _local(Vector2(XC, ZC))
		var b: Basis = Basis(Vector3(0, 0, 1), _angle)
		shaft.transform = Transform3D(b, pivot - b * pivot)
	var frame: Node3D = _parts.get(PART_FRAME)
	if frame != null:
		frame.transform = Transform3D(Basis.IDENTITY,
			Vector3(0.0, (float(st.arm_z) - ARM_Z0) * S, 0.0))
	var cross: Node3D = _parts.get(PART_CROSSHEAD)
	if cross != null:
		cross.transform = Transform3D(Basis.IDENTITY,
			Vector3((float(st.cross_x) - XK0) * S, 0.0, 0.0))
	_pose_rod(_parts.get(PART_SAW_ROD), rest.pin, Vector2(XC, ARM_Z0),
		st.pin, Vector2(XC, st.arm_z))
	_pose_rod(_parts.get(PART_STEAM_ROD), rest.steam_pin, Vector2(XK0, ZC),
		st.steam_pin, Vector2(st.cross_x, ZC))


## A rod built from a0 to c0 (hall x, z) placed so it runs from a to c.
static func _pose_rod(rod: Node3D, a0: Vector2, c0: Vector2, a: Vector2, c: Vector2) -> void:
	if rod == null:
		return
	var turn: float = (c - a).angle() - (c0 - a0).angle()
	var b: Basis = Basis(Vector3(0, 0, 1), turn)
	rod.transform = Transform3D(b, _local(a) - b * _local(a0))


# --- Log and carriage --------------------------------------------------------------------

## Seconds of one worker loop (standing times plus the walks at WALK_SPEED).
static func loop_duration() -> float:
	var total: float = 0.0
	var pos: Vector2 = (ROUTE[ROUTE.size() - 1] as Array)[0]
	for step in ROUTE:
		var target: Vector2 = step[0]
		var seconds: float = float(step[2])
		total += seconds if seconds > 0.0 else pos.distance_to(target) / WALK_SPEED
		pos = target
	return total


## Where log and carriage are `t` seconds after a log arrived:
## {log: travel m, cart: travel m, shown: log still visible}.
static func log_state(t: float) -> Dictionary:
	var feed: float = maxf(0.5, loop_duration() - LOG_SPARE)
	var s: float = clampf(t / feed, 0.0, 1.0)
	var travel: float = s * LOG_TRAVEL
	# The carriage goes with the log up to the roller, waits there until the log is
	# through, then rolls back.
	var cart: float = minf(travel, CART_TRAVEL)
	if t > feed:
		cart = CART_TRAVEL * maxf(0.0, 1.0 - (t - feed) / CART_BACK)
	return {"log": travel, "cart": cart, "shown": t < feed}


func _pose_log() -> void:
	var st: Dictionary = log_state(_since_log)
	var shown: bool = _main == null or not is_instance_valid(_main) or _main.visible
	var log: Node3D = _parts.get(PART_LOG)
	if log != null:
		log.position = Vector3(0.0, 0.0, -float(st.log))
		# Re-applied every frame: the building skeleton switches every mesh on again
		# when the build or damage stage changes.
		log.visible = shown and bool(st.shown)
	var cart: Node3D = _parts.get(PART_CART)
	if cart != null:
		cart.position = Vector3(0.0, 0.0, -float(st.cart))


# --- Worker -----------------------------------------------------------------------------

func _tick_worker(delta: float) -> void:
	if _worker == null:
		if not _spawn_worker():
			return
	var step: Array = ROUTE[_leg]
	var target: Vector2 = step[0]
	var seconds: float = float(step[2])
	if seconds <= 0.0:
		var to: Vector2 = target - _worker_pos
		var dist: float = to.length()
		var move: float = WALK_SPEED * delta
		_set_anim(step[1])
		if dist > 0.001:
			_face(to)
		if dist <= move:
			_worker_pos = target
			_next_leg()
		else:
			_worker_pos += to / dist * move
	else:
		_set_anim(step[1])
		_face(step[3])
		_leg_time += delta
		if _leg_time >= seconds:
			_next_leg()
	_place_worker()


func _next_leg() -> void:
	_leg = (_leg + 1) % ROUTE.size()
	_leg_time = 0.0
	if _leg == DELIVERY_LEG:
		_since_log = 0.0   # he lays the log he carried onto the carriage


func _spawn_worker() -> bool:
	var um: UnitManager = sawmill.unit_manager
	if um == null or um.unit_renderer == null or _model == null:
		return false
	_renderer = um.unit_renderer
	_worker = WORKER_SCENE.instantiate() as Brave
	_worker.tribe_id = sawmill.tribe_id
	# He starts at the carriage with a fresh log (the old one is cut or never came).
	_worker_pos = AT_CARRIAGE
	_leg = DELIVERY_LEG
	_leg_time = 0.0
	_since_log = 0.0
	_place_worker()
	_renderer.register_unit(_worker)
	return true


func _drop_worker() -> void:
	if _worker == null:
		return
	if _renderer != null and is_instance_valid(_renderer):
		_renderer.unregister_unit(_worker)
	_worker.free()
	_worker = null


func _set_anim(anim: StringName) -> void:
	if _worker.anim_base_name != anim:
		_worker.anim_base_name = anim
		_worker.anim_start_ms = Time.get_ticks_msec()


## Model direction (x, y) -> world facing.
func _face(dir: Vector2) -> void:
	if dir.length_squared() < 0.000001 or _model == null:
		return
	var w: Vector3 = _model.global_transform.basis * Vector3(dir.x, 0.0, -dir.y)
	w.y = 0.0
	if w.length_squared() > 0.000001:
		_worker.facing = w.normalized()


func _place_worker() -> void:
	if _model == null:
		return
	_worker.position = _model.global_transform * Vector3(_worker_pos.x, 0.0, -_worker_pos.y)
