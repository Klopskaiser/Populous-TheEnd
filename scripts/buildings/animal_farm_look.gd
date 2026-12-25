class_name AnimalFarmLook extends Node3D

## The animals of the Tierzucht (user spec 2026-12-20 night): while the farm works
## (AnimalFarm.is_working) the deer graze with their heads, one monkey hops on the
## climbing tree and the other one swings its tail; with no work or paused all animals
## lie asleep (the `_schlaf` nodes of the model, no animation).
##
## Purely visual: no simulation state, no RNG, nothing saved. The nodes are those of
## tools/gebaeude/modelle/tierfarm.py (LIESMICH "Tierzucht", contract table): every
## animal has its own pivot as origin and an identity basis at rest; `_kopf` turns about
## local z in the neck joint, `_schwanz` about local x at the tail root.
##
## The model's building skeleton switches every mesh on again when the build or damage
## stage changes, so the visibility is re-applied each frame and follows the main mesh
## (`animal_farm`): when the hull is gone the animals are gone too.

const MAIN_MESH: String = "animal_farm"
const ANIMALS: Array[String] = [
	"tier_hirsch_1", "tier_reh_1", "tier_reh_2", "tier_affe_1", "tier_affe_2",
]
const SLEEP_SUFFIX: String = "_schlaf"
## Head node -> grazing angle about local z (radians), and its phase offset (s) so the
## three do not nod in step.
const HEADS: Dictionary = {
	"tier_hirsch_1_kopf": [-1.52, 0.0],
	"tier_reh_1_kopf": [-1.50, 2.3],
	"tier_reh_2_kopf": [-0.84, 4.1],   # at the trough: muzzle on the hay
}
const HOPPER: String = "tier_affe_1"
const TAIL: String = "tier_affe_2_schwanz"

## Grazing loop: head down, nibbling, head up, looking around.
const GRAZE_DOWN: float = 0.8
const GRAZE_EAT: float = 3.0
const GRAZE_UP: float = 0.7
const GRAZE_LOOK: float = 2.2
const GRAZE_NIBBLE: float = 0.06    # small nods while eating (radians)
## Hops: HOP_COUNT jumps of HOP_TIME each, then a rest.
const HOP_COUNT: int = 2
const HOP_TIME: float = 0.42
const HOP_REST: float = 1.6
const HOP_HEIGHT: float = 0.25
## Tail swing: amplitude (radians, the model is clear up to 25 degrees) and period.
const TAIL_SWING: float = 0.35
const TAIL_PERIOD: float = 1.7
## The animals stay awake this long after the work stops, so the short gap between
## two batches does not put them to sleep.
const WAKE_HOLD: float = 2.0

var farm: AnimalFarm = null

var _model: Node3D = null
var _main: Node3D = null
var _awake_nodes: Array[Node3D] = []
var _sleep_nodes: Array[Node3D] = []
var _heads: Array = []        # [node, angle, phase]
var _hopper: Node3D = null
var _hopper_rest: Vector3 = Vector3.ZERO
var _tail: Node3D = null
var _time: float = 0.0
var _hold: float = 0.0
var _awake: bool = false


func _process(delta: float) -> void:
	if farm == null or not is_instance_valid(farm):
		return
	bind(farm._mesh_root)
	var working: bool = farm.is_working() and not farm._destroyed
	_hold = WAKE_HOLD if working else maxf(0.0, _hold - delta)
	var awake: bool = working or _hold > 0.0
	if awake:
		_time += delta
	apply(_time, awake)
	farm._refresh_meat()   # the rack, too, against the skeleton switching meshes on


## Finds the animal nodes of `root` (the building's model); a new model resets them.
func bind(root: Node3D) -> void:
	if root == _model:
		return
	_model = root
	_main = null
	_awake_nodes.clear()
	_sleep_nodes.clear()
	_heads.clear()
	_hopper = null
	_tail = null
	if root == null:
		return
	_main = root.find_child(MAIN_MESH, true, false) as Node3D
	for a in ANIMALS:
		var n: Node3D = root.find_child(a, true, false) as Node3D
		var s: Node3D = root.find_child(a + SLEEP_SUFFIX, true, false) as Node3D
		if n != null:
			_awake_nodes.append(n)
		if s != null:
			_sleep_nodes.append(s)
	for h in HEADS:
		var n: Node3D = root.find_child(h, true, false) as Node3D
		if n != null:
			_heads.append([n, float(HEADS[h][0]), float(HEADS[h][1])])
	_hopper = root.find_child(HOPPER, true, false) as Node3D
	if _hopper != null:
		_hopper_rest = _hopper.position
	_tail = root.find_child(TAIL, true, false) as Node3D
	_awake = false
	apply(0.0, false)


## True when the bound model has the animal nodes.
func has_animals() -> bool:
	return not _awake_nodes.is_empty()


## Shows the awake or the sleeping animals and poses them at time `t` (s of work).
func apply(t: float, awake: bool) -> void:
	_awake = awake
	var shown: bool = _main == null or _main.visible
	for n in _awake_nodes:
		n.visible = shown and awake
	for n in _sleep_nodes:
		n.visible = shown and not awake
	if not awake:
		t = 0.0   # at rest: heads up, monkey seated, tail still
	for h in _heads:
		var node: Node3D = h[0]
		node.basis = Basis(Vector3(0, 0, 1), float(h[1]) * graze_weight(t + float(h[2]), awake))
	if _hopper != null:
		_hopper.position = _hopper_rest + Vector3(0.0, hop_height(t) if awake else 0.0, 0.0)
	if _tail != null:
		var swing: float = sin(t * TAU / TAIL_PERIOD) * TAIL_SWING if awake else 0.0
		_tail.basis = Basis(Vector3(1, 0, 0), swing)


func is_awake() -> bool:
	return _awake


## 0 = head up, 1 = muzzle on the ground (plus small nibbling nods while eating).
static func graze_weight(t: float, awake: bool = true) -> float:
	if not awake:
		return 0.0
	var loop: float = GRAZE_DOWN + GRAZE_EAT + GRAZE_UP + GRAZE_LOOK
	var p: float = fposmod(t, loop)
	if p < GRAZE_DOWN:
		return smoothstep(0.0, 1.0, p / GRAZE_DOWN)
	p -= GRAZE_DOWN
	if p < GRAZE_EAT:
		return 1.0 - GRAZE_NIBBLE * 0.5 * (1.0 - cos(p * TAU * 1.5))
	p -= GRAZE_EAT
	if p < GRAZE_UP:
		return 1.0 - smoothstep(0.0, 1.0, p / GRAZE_UP)
	return 0.0


## Lift of the hopping monkey at time `t`: HOP_COUNT parabolas, then a rest.
static func hop_height(t: float) -> float:
	var loop: float = HOP_COUNT * HOP_TIME + HOP_REST
	var p: float = fposmod(t, loop)
	if p >= HOP_COUNT * HOP_TIME:
		return 0.0
	var f: float = fposmod(p, HOP_TIME) / HOP_TIME
	return 4.0 * HOP_HEIGHT * f * (1.0 - f)
