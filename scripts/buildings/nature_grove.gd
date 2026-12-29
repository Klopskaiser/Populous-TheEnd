class_name NatureGrove extends TrainingBuilding

## Naturhain (user spec 2026-12-29): the building behind the Tierzucht. TWO braves go in
## together and one Hirschkrieger (StagWarrior) comes out, so every one of them costs the
## tribe a head of population. A single brave waits at the door until a second one stands
## beside him: he stays in the world, can be attacked and can be sent elsewhere.

const WOOD_COST: int = Balance.NATURE_GROVE_WOOD_COST
const FOOTPRINT: Vector2i = Balance.NATURE_GROVE_FOOTPRINT
const TRAINING_TIME: float = Balance.NATURE_GROVE_TRAINING_TIME
const STAG_WARRIOR_SCENE: PackedScene = preload("res://scenes/units/stag_warrior.tscn")

const C_BARK: Color = Color(0.36, 0.26, 0.17)
const C_MOSS: Color = Color(0.3, 0.45, 0.2)

## The second brave inside (null = place free).
var partner: Brave = null


func _init() -> void:
	wood_cost = WOOD_COST
	footprint = FOOTPRINT
	max_health = Balance.NATURE_GROVE_HP
	health = max_health
	produces = STAG_WARRIOR_SCENE
	training_time = TRAINING_TIME


func display_name() -> String:
	return "Naturhain"


func asset_kind() -> StringName:
	return &"nature_grove"


# --- The bay for two -------------------------------------------------------------------

func crew_display_capacity() -> int:
	return Balance.NATURE_GROVE_BRAVES_PER_UNIT


func crew_display_filled() -> int:
	return inside().size()


func has_occupants() -> bool:
	return is_instance_valid(trainee) or is_instance_valid(partner)


func holds_trainee(brave) -> bool:
	return brave != null and (brave == trainee or brave == partner)


func inside() -> Array[Brave]:
	var result: Array[Brave] = super.inside()
	if is_instance_valid(partner):
		result.append(partner)
	return result


## Whoever stays behind keeps the first place, the next brave at the door joins him.
func _release_place(brave) -> void:
	if brave == trainee:
		trainee = partner
	partner = null


func _bay_ready() -> bool:
	return super._bay_ready() and is_instance_valid(partner)


func _prune_queue() -> void:
	super._prune_queue()
	if partner != null and not is_instance_valid(partner):
		partner = null
	if trainee == null and partner != null:
		_release_place(null)


## Two at a time: the front two walk in once both stand at the door. Only when one of the
## two inside was lost does a single brave follow.
func _admit_front() -> void:
	if unit_manager == null or _bay_ready():
		return
	var missing: int = Balance.NATURE_GROVE_BRAVES_PER_UNIT - inside().size()
	if incoming.size() < missing:
		return
	var next: Array[Brave] = incoming.slice(0, missing)
	for brave in next:
		if not _may_enter(brave):
			return
	for brave in next:
		if trainee == null:
			trainee = brave
		else:
			partner = brave
		_walk_in(brave)
	_train_timer = training_time


## Both braves become one Hirschkrieger: the second leaves the tribe here, the first in the base.
func _finish_one() -> void:
	var second: Brave = partner
	partner = null
	if is_instance_valid(second):
		if second.tribe != null:
			second.tribe.remove_unit(second)
		second.queue_free()
	super._finish_one()


## Without the model: two trunks leaning together over the door and a mossy dome behind.
func _create_visuals() -> void:
	super._create_visuals()
	if _has_custom_model:
		return
	var span: float = float(footprint.x)
	var dome: MeshInstance3D = MeshInstance3D.new()
	var half: SphereMesh = SphereMesh.new()
	half.radius = span * 0.42
	half.height = span * 0.42
	half.is_hemisphere = true
	dome.mesh = half
	dome.material_override = _make_material(C_MOSS)
	dome.position.z = -span * 0.06
	_mesh_root.add_child(dome)
	for side in [-1.0, 1.0]:
		var trunk: MeshInstance3D = MeshInstance3D.new()
		var stem: CylinderMesh = CylinderMesh.new()
		stem.top_radius = 0.14
		stem.bottom_radius = 0.24
		stem.height = 3.6
		trunk.mesh = stem
		trunk.material_override = _make_material(C_BARK)
		trunk.position = Vector3(side * 0.55, 1.75, span * 0.36)
		trunk.rotation.z = side * 0.3
		_mesh_root.add_child(trunk)
	_add_flag()
