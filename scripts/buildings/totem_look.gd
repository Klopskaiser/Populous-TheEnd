class_name TotemLook extends Node3D

## The totem at work (user spec 2026-12-25: an active animation while it is being worked):
## as long as a follower is inside (Totem.is_working) the two upper heads lift off, a light
## glows in the joints, the wings beat slowly, the top head looks around and the eyes pulse.
## Afterwards everything settles back into the pole. The fire in the mouth and the embers
## around the plinth are work effects (BuildingWorkFx, totem_effekte.json).
##
## Purely visual: no simulation state, no RNG, nothing saved. The parts are the nodes of
## tools/gebaeude/modelle/totem.py: the heads with their origin at the model origin, the
## wings as children of the middle head with their origin at the shoulder.

const PART_MIDDLE: String = "totem_mitte"
const PART_TOP: String = "totem_oben"
const PART_WING_L: String = "totem_fluegel_l"
const PART_WING_R: String = "totem_fluegel_r"

## Seconds to wake up; settling takes as long. Longer than the gap between two
## sacrifices, so a line in front of the totem keeps it awake.
const WAKE_TIME: float = 2.5
## Each upper head floats this far above the one below (m), breathing by BREATH.
const LIFT: float = 0.24
const BREATH: float = 0.05
const BREATH_HZ: float = 0.28
## Wings: raised by WING_RAISE, beating by WING_BEAT (rad).
const WING_RAISE: float = 0.16
const WING_BEAT: float = 0.30
const WING_HZ: float = 0.45
## The top head looks left and right (rad), the middle one a little against it.
const LOOK_ANGLE: float = 0.50
const LOOK_HZ: float = 0.11
const COUNTER_TURN: float = 0.16
## The light in the joints swells between a third and all of CORE_ENERGY; the eyes dim by
## EYE_DIM in between (brighter than at rest would only clip).
const CORE_ENERGY: float = 1.3
const EYE_DIM: float = 0.65
const PULSE_HZ: float = 0.56

var totem: Totem = null

var _model: Node3D = null
var _parts: Dictionary = {}
var _rest: Dictionary = {}
var _awake: float = 0.0   # 0 = a plain pole, 1 = fully awake
var _time: float = 0.0


func _process(delta: float) -> void:
	if totem == null or not is_instance_valid(totem):
		return
	_find_parts()
	var working: bool = totem.is_working() and not totem._destroyed
	if not working and _awake <= 0.0:
		return
	_awake = move_toward(_awake, 1.0 if working else 0.0, delta / WAKE_TIME)
	# Every awakening starts from the same pose (all swings at zero).
	_time = _time + delta if _awake > 0.0 else 0.0
	pose(smoothstep(0.0, 1.0, _awake), _time)


func _find_parts() -> void:
	var root: Node3D = totem._mesh_root
	if root == _model:
		return
	_model = root
	_parts.clear()
	_rest.clear()
	if root == null:
		return
	for n in [PART_MIDDLE, PART_TOP, PART_WING_L, PART_WING_R]:
		var node: Node3D = root.find_child(n, true, false) as Node3D
		if node != null:
			_parts[n] = node
			_rest[n] = node.transform


## Poses the parts for the strength `a` (0 = at rest, exactly as built) at time `t`.
func pose(a: float, t: float) -> void:
	var middle_up: float = a * (LIFT + BREATH * sin(t * TAU * BREATH_HZ))
	var top_up: float = middle_up + a * (LIFT + BREATH * sin(t * TAU * BREATH_HZ - 1.1))
	var look: float = sin(t * TAU * LOOK_HZ)
	_move(PART_MIDDLE, Vector3.UP * middle_up, Vector3.UP, -a * COUNTER_TURN * look)
	_move(PART_TOP, Vector3.UP * top_up, Vector3.UP, a * LOOK_ANGLE * look)
	var beat: float = a * (WING_RAISE + WING_BEAT * sin(t * TAU * WING_HZ))
	_move(PART_WING_R, Vector3.ZERO, Vector3.BACK, beat)
	_move(PART_WING_L, Vector3.ZERO, Vector3.BACK, -beat)
	var pulse: float = 0.5 + 0.5 * sin(t * TAU * PULSE_HZ)
	totem.set_glow(a * CORE_ENERGY * (0.35 + 0.65 * pulse), 1.0 - a * EYE_DIM * (1.0 - pulse))


## Rest pose, turned by `angle` about its own origin and shifted.
func _move(part: String, shift: Vector3, axis: Vector3, angle: float) -> void:
	var node: Node3D = _parts.get(part)
	if node == null:
		return
	var rest: Transform3D = _rest[part]
	node.transform = Transform3D(Basis(axis, angle) * rest.basis, rest.origin + shift)
