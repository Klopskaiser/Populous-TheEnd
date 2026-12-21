class_name SteamFactoryLook extends Node3D

## Moving parts of the Dampfmaschinenhalle (user spec 2026-12-20: "ein paar bewegte
## Teile beim Produzieren"): while a tank is being built (SteamFactory.is_working) the
## beam engine turns the flywheel, the walking beam rocks, the piston works in its
## cylinder and the steam hammer in the yard strikes once per turn (slow lift, fast fall).
##
## Purely visual: no simulation state, no RNG, nothing saved. The parts are the model
## nodes of tools/gebaeude/modelle/dampfhalle.py, built at their rest pose with their
## origin at the model origin (tools/gebaeude/LIESMICH.md, "Bewegte Teile"). Blender
## coordinates (x, y, z) are Godot (x, z, -y) here, so every axis "parallel to Y" of the
## build script is the local Z axis and the motion plane is the local x-y plane.

const PART_FLYWHEEL: String = "dampf_schwungrad"
const PART_BEAM: String = "dampf_balancier"
const PART_ROD: String = "dampf_pleuel"
const PART_PISTON: String = "dampf_kolben"
const PART_HAMMER: String = "dampf_baer"

## Flywheel shaft (x, height) and crank radius; walking-beam pivot, east arm, rod length.
const SHAFT: Vector2 = Vector2(3.05, 1.00)
const CRANK_R: float = 0.25
const BEAM_PIVOT: Vector2 = Vector2(2.00, 3.00)
const BEAM_EAST: float = 1.05
const BEAM_WEST: float = 0.80
const ROD_LEN: float = 2.0156
## The hammer falls this far onto the work piece; it falls in this share of a turn.
const HAMMER_DROP: float = 0.50
const HAMMER_FALL_SHARE: float = 0.15

const REVS_PER_S: float = 0.8
const SPIN_RATE: float = 0.7

var factory: SteamFactory = null

var _model: Node3D = null
var _parts: Dictionary = {}
var _rest: Dictionary = {}
var _angle: float = 0.0
var _speed: float = 0.0


func _process(delta: float) -> void:
	if factory == null or not is_instance_valid(factory):
		return
	_find_parts()
	var working: bool = factory.is_working() and not factory._destroyed
	_speed = move_toward(_speed, 1.0 if working else 0.0, delta * SPIN_RATE)
	if _speed > 0.0 and not _parts.is_empty():
		_angle = fmod(_angle + _speed * REVS_PER_S * TAU * delta, TAU)
		pose(_angle)


func _find_parts() -> void:
	var root: Node3D = factory._mesh_root
	if root == _model:
		return
	_model = root
	_parts.clear()
	_rest.clear()
	if root == null:
		return
	for n in [PART_FLYWHEEL, PART_BEAM, PART_ROD, PART_PISTON, PART_HAMMER]:
		var node: Node3D = root.find_child(n, true, false) as Node3D
		if node != null:
			_parts[n] = node
			_rest[n] = node.transform


## Crank pin at flywheel angle `phi` (from +x towards up).
static func crank_pin(phi: float) -> Vector2:
	return SHAFT + Vector2(cos(phi), sin(phi)) * CRANK_R


## Walking-beam angle (+ = east end up) for flywheel angle `phi`: the east end lies on
## the circle about the pivot and ROD_LEN from the crank pin (four-bar linkage).
static func beam_angle(phi: float) -> float:
	var k: Vector2 = crank_pin(phi)
	var to: Vector2 = k - BEAM_PIVOT
	var d: float = to.length()
	var a: float = (BEAM_EAST * BEAM_EAST - ROD_LEN * ROD_LEN + d * d) / (2.0 * d)
	var h: float = sqrt(maxf(BEAM_EAST * BEAM_EAST - a * a, 0.0))
	var dir: Vector2 = to / d
	var base: Vector2 = BEAM_PIVOT + dir * a
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var e1: Vector2 = base + perp * h
	var e2: Vector2 = base - perp * h
	var e: Vector2 = e1 if e1.x >= e2.x else e2
	return atan2(e.y - BEAM_PIVOT.y, e.x - BEAM_PIVOT.x)


## Hammer drop (0 = up as built, -HAMMER_DROP = on the work piece): it falls fast at
## the start of a turn and is lifted slowly over the rest, so the rest pose is phi 0.
static func hammer_offset(phi: float) -> float:
	var u: float = fposmod(phi / TAU, 1.0)
	if u < HAMMER_FALL_SHARE:
		var f: float = u / HAMMER_FALL_SHARE
		return -HAMMER_DROP * f * f
	return -HAMMER_DROP * (1.0 - (u - HAMMER_FALL_SHARE) / (1.0 - HAMMER_FALL_SHARE))


func pose(phi: float) -> void:
	var theta: float = beam_angle(phi)
	var theta0: float = beam_angle(0.0)
	_turn(PART_FLYWHEEL, SHAFT, phi)
	_turn(PART_BEAM, BEAM_PIVOT, theta - theta0)
	var rod: Node3D = _parts.get(PART_ROD)
	if rod != null:
		var k0: Vector2 = crank_pin(0.0)
		var e0: Vector2 = BEAM_PIVOT + Vector2(cos(theta0), sin(theta0)) * BEAM_EAST
		var k: Vector2 = crank_pin(phi)
		var e: Vector2 = BEAM_PIVOT + Vector2(cos(theta), sin(theta)) * BEAM_EAST
		var turn: float = (e - k).angle() - (e0 - k0).angle()
		var b: Basis = Basis(Vector3(0, 0, 1), turn)
		var p0: Vector3 = Vector3(k0.x, k0.y, 0.0)
		var p: Vector3 = Vector3(k.x, k.y, 0.0)
		rod.transform = Transform3D(b, p - b * p0) * (_rest[PART_ROD] as Transform3D)
	var piston: Node3D = _parts.get(PART_PISTON)
	if piston != null:
		var west: float = -BEAM_WEST * (sin(theta) - sin(theta0))
		piston.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, west, 0.0)) \
			* (_rest[PART_PISTON] as Transform3D)
	var hammer: Node3D = _parts.get(PART_HAMMER)
	if hammer != null:
		hammer.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, hammer_offset(phi), 0.0)) \
			* (_rest[PART_HAMMER] as Transform3D)


## Turns a part by `angle` about the local Z axis through `pivot` (x, height).
func _turn(part: String, pivot: Vector2, angle: float) -> void:
	var node: Node3D = _parts.get(part)
	if node == null:
		return
	var b: Basis = Basis(Vector3(0, 0, 1), angle)
	var p: Vector3 = Vector3(pivot.x, pivot.y, 0.0)
	node.transform = Transform3D(b, p - b * p) * (_rest[part] as Transform3D)
