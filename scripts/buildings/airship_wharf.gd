class_name AirshipWharf extends Workshop

## Luftschiffwerft: manufactures airships and crossbow flaks (combination
## wharf since 2026-12-11; manned by technicians only) — the complete production machinery
## (worker slots, stock fetching, worker-seconds, auto-crew, rally dispatch,
## exit blocking, per-tribe cap) is inherited from the catapult workshop; only
## the product, the dimensions and the worker count differ.
##
## NOTE for type checks: `is Workshop` matches this subclass too — sites that
## distinguish the kinds (sidebar crew view, AI building counts) must check
## AirshipWharf FIRST.

const WHARF_WOOD_COST: int = Balance.AIRSHIP_WHARF_WOOD_COST
const WHARF_FOOTPRINT: Vector2i = Balance.AIRSHIP_WHARF_FOOTPRINT
const WHARF_MAX_HEALTH: int = Balance.AIRSHIP_WHARF_HP
const WHARF_SLOTS: int = Balance.WHARF_WORKER_SLOTS
const WORK_PER_AIRSHIP: float = Balance.WHARF_WORK_PER_AIRSHIP
const AIRSHIP_WOOD: int = Balance.WHARF_AIRSHIP_WOOD


func _init() -> void:
	super()
	wood_cost = WHARF_WOOD_COST
	footprint = WHARF_FOOTPRINT
	max_health = WHARF_MAX_HEALTH
	health = WHARF_MAX_HEALTH


func display_name() -> String:
	return "Luftschiffwerft"


func asset_kind() -> StringName:
	return &"airship_wharf"


# --- Product hooks --------------------------------------------------------------------

## Combination wharf since 2026-12-11: airships and crossbow flaks.
func product_kinds() -> Array[StringName]:
	return [&"airship", &"flak"]


func worker_slots() -> int:
	return WHARF_SLOTS


## Only technicians man the wharf (user spec 2026-12-11) — and here they also
## fell trees for its stock (Technician.can_gather_wood).
func accepts_worker(brave: Brave) -> bool:
	return brave != null and brave.unit_kind() == &"technician"


# --- Visuals (placeholder) -----------------------------------------------------------

## The workshop hall scaled up, with a balloon nose poking out of the gate
## (so the building reads as "airship wharf").
func _create_visuals() -> void:
	super._create_visuals()
	if _has_custom_model:
		return
	var d: float = float(footprint.y)
	var nose: MeshInstance3D = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.1
	sphere.height = 2.2
	nose.mesh = sphere
	nose.material_override = _make_material(Color(0.75, 0.68, 0.5))
	nose.scale = Vector3(1.0, 0.8, 1.6)
	nose.position = Vector3(0.0, 1.6, d * 0.32)
	_mesh_root.add_child(nose)
