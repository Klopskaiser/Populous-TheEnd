class_name FlakRig extends RefCounted

## Moving parts of the Bolzenwerfer model (assets/models/units/crossbow_flak.glb,
## built by tools/fahrzeuge/bolzenwerfer_bauen.py; node contract in
## tools/fahrzeuge/LIESMICH.md). Pure visual: CrossbowFlak._tick_visual feeds it
## the simulation state, nothing here touches the simulation or the RNG stream.
##
## The mechanism (user spec 2026-12-11): a steam engine at the rear drives a
## pulley, its belt the big cocking wheel on the side of the stock. The wheel
## turns once per shot; a crank and a rod push the slider forward, it catches the
## string at the front dead centre and draws it back. The rest pose of the model
## is the cocked crossbow. All lengths (crank radius, rod length, draw) are read
## from the rest pose of the nodes; only the angles below are part of the
## contract with the build script.

## A limb swings this far (rad) from cocked to relaxed.
const LIMB_RELAX: float = 0.168
## Support legs and the rear spade swing this far (rad) about their local X from
## stowed (rest pose) to set down.
const ANCHOR_SWING: float = 2.2
## The pulley turns this much faster than the cocking wheel.
const BELT_RATIO: float = 3.0
## The belt texture moves this far in v per turn of the cocking wheel.
const BELT_UV_PER_TURN: float = 6.9093
## The magazine swings this far (rad) up for reloading.
const MAGAZINE_TILT: float = 0.85
## The piston rod runs this far (m) to and fro.
const PISTON_STROKE: float = 0.06
## The released string snaps back to the relaxed bow within this time (s).
const STRING_SNAP_TIME: float = 0.035
## The next bolt drops into the groove at this phase of the cocking cycle.
const BOLT_DROP_PHASE: float = 0.9

var cock_wheel: Node3D = null
var rod: Node3D = null
var slider: Node3D = null
var limbs: Array[Node3D] = []
var strings: Array[Node3D] = []
var bolt: Node3D = null
var magazine: Node3D = null
var magazine_bolts: Node3D = null
var pulley: Node3D = null
var belt: MeshInstance3D = null
var flywheel: Node3D = null
var piston: Node3D = null
var chimney: Node3D = null
var anchors: Array[Node3D] = []

## Rest pose (the cocked crossbow).
var _wheel_rest_x: float = 0.0
var _wheel_c: Vector2 = Vector2.ZERO       # axle (y, z)
var _pin0: Vector2 = Vector2.ZERO          # crank pin relative to the axle (y, z)
var _rod_len: float = 1.0
var _rod_angle0: float = 0.0
var _rod_x: float = 0.0
var _slider_y: float = 0.0
var _z_front: float = 0.0                  # slider pin at the front dead centre
var _z_rear: float = 0.0                   # ... at the rear one (rest pose)
var _phase_front: float = 0.5
var _nock_rest: Vector3 = Vector3.ZERO     # where the cocked string is held
var _limb_rest_y: Array[float] = []
var _limb_side: Array[float] = []
var _string_tip: Array[Vector3] = []
var _anchor_rest: Array[Basis] = []
var _magazine_rest_x: float = 0.0
var _pulley_rest_x: float = 0.0
var _flywheel_rest_x: float = 0.0
var _piston_rest_z: float = 0.0
var _belt_mat: BaseMaterial3D = null
var _belt_v: float = 0.0
var _last_phase: float = 1.0


## Collects the nodes under `model`; false when the crossbow mechanism is not
## all there (the caller then shows the model without moving it).
func setup(model: Node3D) -> bool:
	cock_wheel = model.find_child("CockWheel", true, false) as Node3D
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
	pulley = model.find_child("Pulley", true, false) as Node3D
	belt = model.find_child("Belt", true, false) as MeshInstance3D
	flywheel = model.find_child("Flywheel", true, false) as Node3D
	piston = model.find_child("Piston", true, false) as Node3D
	chimney = model.find_child("Chimney", true, false) as Node3D
	for n in model.find_children("Anchor*", "Node3D", true, false):
		anchors.append(n as Node3D)
		_anchor_rest.append((n as Node3D).transform.basis)
	if magazine != null:
		_magazine_rest_x = magazine.rotation.x
	if pulley != null:
		_pulley_rest_x = pulley.rotation.x
	if flywheel != null:
		_flywheel_rest_x = flywheel.rotation.x
	if piston != null:
		_piston_rest_z = piston.position.z
	if belt != null and belt.mesh != null and belt.mesh.get_surface_count() > 0:
		var src: BaseMaterial3D = belt.mesh.surface_get_material(0) as BaseMaterial3D
		if src != null:
			# Own copy per vehicle: the running belt scrolls its texture.
			_belt_mat = src.duplicate() as BaseMaterial3D
			belt.set_surface_override_material(0, _belt_mat)
	if cock_wheel == null or rod == null or slider == null or limbs.size() != 2:
		return false
	_wheel_rest_x = cock_wheel.rotation.x
	_wheel_c = Vector2(cock_wheel.position.y, cock_wheel.position.z)
	_pin0 = Vector2(rod.position.y, rod.position.z) - _wheel_c
	_rod_x = rod.position.x
	_slider_y = slider.position.y
	_z_rear = slider.position.z
	var reach: Vector2 = Vector2(_slider_y - rod.position.y, _z_rear - rod.position.z)
	_rod_len = reach.length()
	_rod_angle0 = atan2(reach.x, reach.y)
	var h: float = _slider_y - _wheel_c.x
	var r: float = _pin0.length()
	_z_front = _wheel_c.y + sqrt(maxf((_rod_len + r) * (_rod_len + r) - h * h, 0.0))
	# Phase at which the crank points at the slider pin (front dead centre). The
	# wheel turns about +X, which lowers the angle measured from +Z towards +Y.
	var at_rest: float = atan2(_pin0.x, _pin0.y)
	var at_front: float = atan2(h, _z_front - _wheel_c.y)
	_phase_front = wrapf(at_rest - at_front, 0.0, TAU) / TAU
	_nock_rest = Vector3.ZERO
	for i in range(2):
		var tip: Vector3 = strings[i].position
		_string_tip.append(tip)
		_limb_rest_y.append(limbs[i].rotation.y)
		_limb_side.append(signf(limbs[i].position.x))
		_nock_rest += limbs[i].transform * (tip + strings[i].transform.basis.z) * 0.5
	return true


func has_mechanism() -> bool:
	return not _string_tip.is_empty()


## Slider pin z for a cocking phase (0 and 1 = cocked, the rest pose). Pure.
func slider_z(phase: float) -> float:
	return _crank(phase).z


## x = crank pin y, y = crank pin z, z = slider pin z.
func _crank(phase: float) -> Vector3:
	var a: float = TAU * phase
	var py: float = _wheel_c.x + _pin0.x * cos(a) - _pin0.y * sin(a)
	var pz: float = _wheel_c.y + _pin0.x * sin(a) + _pin0.y * cos(a)
	var dy: float = _slider_y - py
	return Vector3(py, pz, pz + sqrt(maxf(_rod_len * _rod_len - dy * dy, 0.0)))


## How far the string is drawn (0 = relaxed bow, 1 = cocked) at `phase` of the
## cocking cycle, `since_shot` seconds after the release. Pure.
func draw_at(phase: float, since_shot: float) -> float:
	if phase >= 1.0:
		return 1.0
	if phase >= _phase_front:
		return clampf((_z_front - slider_z(phase)) / maxf(_z_front - _z_rear, 0.001), 0.0, 1.0)
	return clampf(1.0 - since_shot / STRING_SNAP_TIME, 0.0, 1.0)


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
	cock_wheel.rotation.x = _wheel_rest_x + TAU * phase
	rod.position = Vector3(_rod_x, c.x, c.y)
	rod.rotation.x = -(atan2(_slider_y - c.x, c.z - c.y) - _rod_angle0)
	slider.position.z = c.z
	if pulley != null:
		pulley.rotation.x = _pulley_rest_x + TAU * phase * BELT_RATIO
	if _belt_mat != null and turned != 0.0:
		_belt_v = fposmod(_belt_v - turned * BELT_UV_PER_TURN, 1.0)
		_belt_mat.uv1_offset = Vector3(0.0, _belt_v, 0.0)
	var draw: float = draw_at(phase, since_shot)
	var nock: Vector3 = _nock_rest
	nock.z -= (1.0 - draw) * (_z_rear - _z_front)
	if phase < _phase_front and since_shot > STRING_SNAP_TIME:
		# The released string twangs for a moment.
		var t: float = since_shot - STRING_SNAP_TIME
		nock.z += 0.03 * sin(t * 75.0) * exp(-t * 22.0)
	for i in range(2):
		var limb: Node3D = limbs[i]
		limb.rotation.y = _limb_rest_y[i] - _limb_side[i] * LIMB_RELAX * (1.0 - draw)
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
