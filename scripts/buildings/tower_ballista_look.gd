class_name TowerBallistaLook extends Node3D

## Shows the Bolzenwerfer of the verstärkter Wachturm: turns the platform of the model
## (node PLATFORM, tools/gebaeude/modelle/wachturm2.py), tilts the crossbow on its stand and
## cocks and reloads it (FlakRig). Purely visual: reads TowerBallista, nothing here touches
## the simulation or the RNG.
##
## The crossbow is the one of the Bolzenwerfer Ausf. B: the node "Elevation" of its model
## (tools/fahrzeuge), origin on the tilt axis.

const PLATFORM: String = "turm_plattform"
const WEAPON_MODEL: String = "models/units/steam_tank_crossbow.glb"
const WEAPON_NODE: String = "Elevation"

var tower: ReinforcedWatchtower = null

var _platform: Node3D = null
var _weapon: Node3D = null
var _rig: FlakRig = null
var _shown_fill: float = 1.0


## Puts the crossbow on the platform of a loaded tower model and returns it (null when the
## platform or the weapon model is missing). Also for pictures of the bare model.
static func mount(model: Node3D) -> Node3D:
	var platform: Node3D = model.find_child(PLATFORM, true, false) as Node3D
	if platform == null:
		return null
	var tank: Node3D = AssetLibrary.instantiate_model(WEAPON_MODEL)
	if tank == null:
		return null
	var weapon: Node3D = tank.find_child(WEAPON_NODE, true, false) as Node3D
	if weapon != null:
		weapon.get_parent().remove_child(weapon)
		_disown(weapon)
		weapon.transform = Transform3D(Basis(),
			Vector3(0.0, TowerBallista.PIVOT_Y, TowerBallista.PIVOT_AHEAD))
		platform.add_child(weapon)
	tank.free()
	return weapon


static func _disown(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_disown(child)


func _ready() -> void:
	_platform = get_parent().find_child(PLATFORM, true, false) as Node3D
	_weapon = mount(get_parent())
	if _weapon == null:
		return
	_rig = FlakRig.new()
	_rig.limb_relax = SteamTankCrossbow.LIMB_RELAX
	_rig.drives_pulley = false
	if not _rig.setup(_weapon):
		_rig = null
	_pose(0.0)


func _process(delta: float) -> void:
	if tower != null and is_instance_valid(tower) and _weapon != null:
		_pose(delta)


func _pose(delta: float) -> void:
	if tower == null:
		return
	var b: TowerBallista = tower.ballista
	# The model root carries the building's orientation, the platform its world heading.
	_platform.rotation.y = b.yaw - float(tower.orientation) * PI * 0.5
	_weapon.rotation.x = b.tilt
	_weapon.visible = not tower.under_construction
	if _rig == null:
		return
	_rig.pose_cycle(clampf(b.since_shot / TowerBallista.SHOT_INTERVAL, 0.0, 1.0), b.since_shot,
		b.ammo > 0 and not b.is_reloading())
	if b.is_reloading():
		var q: float = 1.0 - clampf(b.reload_left / TowerBallista.RELOAD_TIME, 0.0, 1.0)
		_shown_fill = FlakRig.reload_fill(q)
		_rig.pose_magazine(FlakRig.reload_tilt(q), _shown_fill)
	else:
		_shown_fill = move_toward(_shown_fill, float(b.ammo) / float(TowerBallista.MAGAZINE), 2.5 * delta)
		_rig.pose_magazine(0.0, _shown_fill)
