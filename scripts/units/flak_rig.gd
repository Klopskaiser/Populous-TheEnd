class_name FlakRig extends RefCounted

## Moving parts of the Bolzenwerfer model (assets/models/units/crossbow_flak.glb,
## built by tools/fahrzeuge/bolzenwerfer_turm_bauen.py; node contract in
## tools/fahrzeuge/LIESMICH.md). Pure visual: CrossbowFlak._tick_visual feeds it
## the simulation state, nothing here touches the simulation or the RNG stream.
##
## The mechanism (user spec 2026-12-12, turret model): the crossbow sits on a
## turret at the front of the frame and swings up to +-Balance.FLAK_TURRET_ARC
## while the frame stays put. A steam engine at the rear drives a pulley, its belt
## the tower pulley behind the turret; a worm inside the turret turns the crank in
## its left cheek once per shot. The crank and a visible rod PUSH the slider back:
## its claw lies in front of the string and pushes it into the trigger notch
## (rear dead centre), then the slider runs forward again. The rest pose of the
## model is the cocked crossbow with the slider at the front dead centre. All
## lengths (crank radius, rod length, stroke, notch) are read from the rest pose
## of the nodes; only the numbers below are part of the contract with the build
## script (its protocol line "Vertrag").

## A limb swings this far (rad) from cocked to relaxed (ARM_FEDERWEG).
const LIMB_RELAX: float = 0.0683
## Support legs and the rear spade swing this far (rad) about their local X from
## stowed (rest pose) to set down.
const ANCHOR_SWING: float = 2.2
## The tower pulley turns this much faster than the crank.
const TOWER_PULLEY_RATIO: float = 3.0
## The engine pulley turns this fraction of the tower pulley (radius ratio).
const ENGINE_PULLEY_SHARE: float = 0.7386
## The belt texture moves this far in v per turn of the tower pulley.
const BELT_UV_PER_TURN: float = 1.7975
## The magazine swings this far (rad) up for reloading.
const MAGAZINE_TILT: float = 0.85
## The piston rod runs this far (m) to and fro.
const PISTON_STROKE: float = 0.06
## The released string snaps back to the relaxed bow within this time (s).
const STRING_SNAP_TIME: float = 0.035
## The next bolt drops into the groove at this phase of the cocking cycle.
const BOLT_DROP_PHASE: float = 0.9

## Per-model knobs (set before setup): the steam tank's crossbow has longer limbs
## (LIMB_RELAX 0.0933) and its pulley belongs to the engine, not to the cocking cycle.
var limb_relax: float = LIMB_RELAX
var drives_pulley: bool = true

var turret: Node3D = null
var crank: Node3D = null
var rod: Node3D = null
var slider: Node3D = null
var limbs: Array[Node3D] = []
var strings: Array[Node3D] = []
var bolt: Node3D = null
var magazine: Node3D = null
var magazine_bolts: Node3D = null
var tower_pulley: Node3D = null
var pulley: Node3D = null
var belt: MeshInstance3D = null
var flywheel: Node3D = null
var piston: Node3D = null
var chimney: Node3D = null
var anchors: Array[Node3D] = []

## Rest pose (the cocked crossbow, slider forward). Turret space.
var _turret_rest_y: float = 0.0
var _crank_rest_x: float = 0.0
var _axle: Vector2 = Vector2.ZERO          # crank axle (y, z)
var _pin0: Vector2 = Vector2.ZERO          # crank pin relative to the axle (y, z)
var _rod_len: float = 1.0
var _rod_angle0: float = 0.0
var _rod_x: float = 0.0
var _slider_y: float = 0.0
var _slider_side: float = -1.0             # the slider pin lies behind (-1) the axle
var _z_front: float = 0.0                  # slider pin at the front dead centre (rest)
var _z_rear: float = 0.0                   # ... at the rear one (string in the notch)
var _phase_rear: float = 0.5
var _nock_rest: Vector3 = Vector3.ZERO     # string centre in the notch
var _relaxed_z: float = 0.0                # string centre of the relaxed bow
var _claw_off: float = 0.0                 # string centre ahead of the slider pin when pushed
var _limb_rest_y: Array[float] = []
var _limb_side: Array[float] = []
var _string_tip: Array[Vector3] = []
var _anchor_rest: Array[Basis] = []
var _magazine_rest_x: float = 0.0
var _tower_rest_x: float = 0.0
var _pulley_rest_x: float = 0.0
var _flywheel_rest_x: float = 0.0
var _piston_rest_z: float = 0.0
var _belt_mat: BaseMaterial3D = null
var _belt_v: float = 0.0
var _last_phase: float = 1.0


## Collects the nodes under `model`; false when the crossbow mechanism is not
## all there (the caller then shows the model without moving it).
func setup(model: Node3D) -> bool:
	turret = model.find_child("Turret", true, false) as Node3D
	crank = model.find_child("Crank", true, false) as Node3D
	rod = model.find_child("Rod", true, false) as Node3D
	slider = model.find_child("Slider", true, false) as Node3D
	for side: String in ["L", "R"]:
		var limb: Node3D = model.find_child("Limb_" + side, true, false) as Node3D
		var cord: Node3D = model.find_child("String_" + side, true, false) as Node3D
		if limb != null and cord != null and cord.get_parent() == limb:
			limbs.append(limb)
			strings.append(cord)
	bolt = model.find_child("Bolt", true, false) as Node3D
	magazine = model.find_child("Magazine", true, false) as Node3D
	magazine_bolts = model.find_child("MagazineBolts", true, false) as Node3D
	tower_pulley = model.find_child("TowerPulley", true, false) as Node3D
	pulley = model.find_child("Pulley", true, false) as Node3D
	belt = model.find_child("Belt", true, false) as MeshInstance3D
	flywheel = model.find_child("Flywheel", true, false) as Node3D
	piston = model.find_child("Piston", true, false) as Node3D
	chimney = model.find_child("Chimney", true, false) as Node3D
	for n in model.find_children("Anchor*", "Node3D", true, false):
		anchors.append(n as Node3D)
		_anchor_rest.append((n as Node3D).transform.basis)
	if turret != null:
		_turret_rest_y = turret.rotation.y
	if magazine != null:
		_magazine_rest_x = magazine.rotation.x
	if tower_pulley != null:
		_tower_rest_x = tower_pulley.rotation.x
	if pulley != null:
		_pulley_rest_x = pulley.rotation.x
	if flywheel != null:
		_flywheel_rest_x = flywheel.rotation.x
	if piston != null:
		_piston_rest_z = piston.position.z
	if drives_pulley and belt != null and belt.mesh != null and belt.mesh.get_surface_count() > 0:
		var src: BaseMaterial3D = belt.mesh.surface_get_material(0) as BaseMaterial3D
		if src != null:
			# Own copy per vehicle: the running belt scrolls its texture.
			_belt_mat = src.duplicate() as BaseMaterial3D
			belt.set_surface_override_material(0, _belt_mat)
	if crank == null or rod == null or slider == null or limbs.size() != 2:
		return false
	_crank_rest_x = crank.rotation.x
	_axle = Vector2(crank.position.y, crank.position.z)
	_pin0 = Vector2(rod.position.y, rod.position.z) - _axle
	_rod_x = rod.position.x
	_slider_y = slider.position.y
	_z_front = slider.position.z
	_slider_side = -1.0 if _z_front < _axle.y else 1.0
	var reach: Vector2 = Vector2(_slider_y - rod.position.y, _z_front - rod.position.z)
	_rod_len = reach.length()
	_rod_angle0 = atan2(reach.x, reach.y)
	var h: float = _slider_y - _axle.x
	var r: float = _pin0.length()
	_z_rear = _axle.y + _slider_side * sqrt(maxf((_rod_len + r) * (_rod_len + r) - h * h, 0.0))
	# Phase at which the crank points at the slider pin (rear dead centre: the
	# string lies in the notch). The crank turns about +X, which lowers the angle
	# measured from +Z towards +Y.
	var at_rest: float = atan2(_pin0.x, _pin0.y)
	var at_rear: float = atan2(h, _z_rear - _axle.y)
	_phase_rear = wrapf(at_rest - at_rear, 0.0, TAU) / TAU
	_nock_rest = Vector3.ZERO
	_relaxed_z = 0.0
	for i in range(2):
		var limb: Node3D = limbs[i]
		var tip: Vector3 = strings[i].position
		_string_tip.append(tip)
		_limb_rest_y.append(limb.rotation.y)
		_limb_side.append(signf(limb.position.x))
		_nock_rest += limb.transform * (tip + strings[i].transform.basis.z) * 0.5
		var relaxed: Transform3D = Transform3D(
			Basis(Vector3.UP, limb.rotation.y - _limb_side[i] * limb_relax), limb.position)
		_relaxed_z += (relaxed * tip).z * 0.5
	_claw_off = _nock_rest.z - _z_rear
	return true


func has_mechanism() -> bool:
	return not _string_tip.is_empty()


## Turret yaw (rad) relative to the frame; positive turns the crossbow to the left
## (+x). The caller clamps it to the arc.
func pose_turret(yaw: float) -> void:
	if turret != null:
		turret.rotation.y = _turret_rest_y + yaw


## Slider pin z for a cocking phase (0 and 1 = front dead centre, the rest pose). Pure.
func slider_z(phase: float) -> float:
	return _crank(phase).z


## x = crank pin y, y = crank pin z, z = slider pin z.
func _crank(phase: float) -> Vector3:
	var a: float = TAU * phase
	var py: float = _axle.x + _pin0.x * cos(a) - _pin0.y * sin(a)
	var pz: float = _axle.y + _pin0.x * sin(a) + _pin0.y * cos(a)
	var dy: float = _slider_y - py
	return Vector3(py, pz, pz + _slider_side * sqrt(maxf(_rod_len * _rod_len - dy * dy, 0.0)))


## Where the claw holds the string at `phase` (string centre z): it never lets the
## string forward of this.
func _claw_z(phase: float) -> float:
	return slider_z(phase) + _claw_off


## How far the string is drawn (0 = relaxed bow, 1 = cocked) at `phase` of the
## cocking cycle, `since_shot` seconds after the release. Pure.
func draw_at(phase: float, since_shot: float) -> float:
	if phase >= 1.0 or phase >= _phase_rear:
		return 1.0
	var span: float = maxf(_relaxed_z - _nock_rest.z, 0.001)
	var pushed: float = clampf((_relaxed_z - _claw_z(phase)) / span, 0.0, 1.0)
	var snapping: float = clampf(1.0 - since_shot / STRING_SNAP_TIME, 0.0, 1.0)
	return maxf(pushed, snapping)


## Poses the crossbow for the cocking phase 0..1 since the last shot (1 = cocked
## and at rest). `bolt_ready`: a bolt may lie in the groove once it is cocked.
func pose_cycle(phase: float, since_shot: float, bolt_ready: bool) -> void:
	if not has_mechanism():
		if bolt != null:
			bolt.visible = bolt_ready and phase >= BOLT_DROP_PHASE
		return
	phase = clampf(phase, 0.0, 1.0)
	var turned: float = phase - _last_phase
	if turned < -0.5:
		turned += 1.0   # a new shot: 1 and 0 are the same pose
	_last_phase = phase
	var c: Vector3 = _crank(phase)
	crank.rotation.x = _crank_rest_x + TAU * phase
	rod.position = Vector3(_rod_x, c.x, c.y)
	rod.rotation.x = -(atan2(_slider_y - c.x, c.z - c.y) - _rod_angle0)
	slider.position.z = c.z
	var tower_turns: float = phase * TOWER_PULLEY_RATIO
	if tower_pulley != null:
		tower_pulley.rotation.x = _tower_rest_x + TAU * fposmod(tower_turns, 1.0)
	if pulley != null and drives_pulley:
		pulley.rotation.x = _pulley_rest_x + TAU * fposmod(tower_turns * ENGINE_PULLEY_SHARE, 1.0)
	if _belt_mat != null and turned != 0.0 and drives_pulley:
		_belt_v = fposmod(_belt_v - turned * TOWER_PULLEY_RATIO * BELT_UV_PER_TURN, 1.0)
		_belt_mat.uv1_offset = Vector3(0.0, _belt_v, 0.0)
	var draw: float = draw_at(phase, since_shot)
	var nock: Vector3 = _nock_rest
	nock.z = _relaxed_z - draw * (_relaxed_z - _nock_rest.z)
	if phase < _phase_rear:
		if since_shot > STRING_SNAP_TIME:
			# The released string twangs for a moment ...
			var t: float = since_shot - STRING_SNAP_TIME
			nock.z += 0.03 * sin(t * 75.0) * exp(-t * 22.0)
		# ... but never through the claw in front of it.
		nock.z = minf(nock.z, c.z + _claw_off)
	for i in range(2):
		var limb: Node3D = limbs[i]
		limb.rotation.y = _limb_rest_y[i] - _limb_side[i] * limb_relax * (1.0 - draw)
		var tip: Vector3 = _string_tip[i]
		var to_nock: Vector3 = limb.transform.affine_inverse() * nock - tip
		var z: Vector3 = to_nock.normalized()
		var x: Vector3 = Vector3.UP.cross(z).normalized()
		strings[i].transform = Transform3D(Basis(x, z.cross(x), to_nock), tip)
	if bolt != null:
		bolt.visible = bolt_ready and phase >= BOLT_DROP_PHASE


## Support legs and spade: 0 = stowed, 1 = set down. They drop under their own
## weight (slow start) and rebound a little on the ground.
func pose_anchors(fraction: float) -> void:
	var f: float = clampf(fraction, 0.0, 1.0)
	var swing: float = f * f
	if f > 0.8:
		swing -= 0.05 * sin((f - 0.8) / 0.2 * PI)
	for i in range(anchors.size()):
		anchors[i].transform.basis = _anchor_rest[i] * Basis(Vector3.RIGHT, swing * ANCHOR_SWING)


## Magazine: `tilt` 0 = closed, 1 = swung up for loading; `fill` 0..1 is the
## height of the bolt stack.
func pose_magazine(tilt: float, fill: float) -> void:
	if magazine != null:
		magazine.rotation.x = _magazine_rest_x + clampf(tilt, 0.0, 1.0) * MAGAZINE_TILT
	if magazine_bolts != null:
		magazine_bolts.visible = fill > 0.02
		magazine_bolts.scale.y = clampf(fill, 0.02, 1.0)


## Flywheel angle (rad, keeps growing) and the piston rod that follows it.
func pose_engine(angle: float) -> void:
	if flywheel != null:
		flywheel.rotation.x = _flywheel_rest_x + wrapf(angle, -PI, PI)
	if piston != null:
		piston.position.z = _piston_rest_z + PISTON_STROKE * (cos(angle) - 1.0)


## Magazine tilt (0..1) for the reload progress q (0..1): up in the first
## REL_SWING of the time, down in the last. Pure and static.
static func reload_tilt(q: float) -> float:
	const REL_SWING: float = 0.15
	if q <= 0.0 or q >= 1.0:
		return 0.0
	if q < REL_SWING:
		return smoothstep(0.0, 1.0, q / REL_SWING)
	if q > 1.0 - REL_SWING:
		return smoothstep(0.0, 1.0, (1.0 - q) / REL_SWING)
	return 1.0


## Bolt stack (0..1) for the reload progress q: filled while the magazine is up.
static func reload_fill(q: float) -> float:
	return clampf((q - 0.15) / 0.65, 0.0, 1.0)
