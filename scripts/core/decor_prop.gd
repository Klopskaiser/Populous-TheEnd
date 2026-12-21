class_name DecorProp extends Node3D

## A prop of the campaign worlds (user request 2026-12-21: more immersion): a campfire,
## a log seat ... Look only, like the ground decor: no collision, no navigation, nothing
## in the save game. Missions set them with MissionDirector.place_prop().
##
## A prop with a fire (FIRE_KINDS) burns all the time: flames, sparks and smoke come
## from the model's <kind>_effekte.json (tools/gebaeude, BuildingWorkFx), a warm light
## flickers over it. Fire and light belong to FogOfWar.FX_GROUP: the player sees them
## only where he has sight; the model itself stays like the terrain.
##
## Models: tools/gebaeude/modelle/wildnis.py -> assets/models/decor/.

const MODELS: Dictionary = {
	&"campfire": "models/decor/campfire.glb",
	&"log_seat": "models/decor/log_seat.glb",
	&"fallen_log": "models/decor/fallen_log.glb",
}
const FIRE_KINDS: Array[StringName] = [&"campfire"]
## Ground decor (ferns, stones) keeps this far away from a prop (metres).
const CLEAR_RADIUS: Dictionary = {&"campfire": 1.2, &"log_seat": 0.9, &"fallen_log": 1.9}
## Half the length of the fallen log along its local x (the model is 3,6 m plus the
## root plate): MissionDirector tilts it so both ends rest on the ground.
const LOG_HALF_LENGTH: float = 1.8
const LIGHT_COLOR: Color = Color(1.0, 0.62, 0.30)
const LIGHT_ENERGY: float = 1.6
const LIGHT_RANGE: float = 6.5
const LIGHT_HEIGHT: float = 0.8

var kind: StringName = &""
var salt: int = 0
var _light: OmniLight3D = null
var _time: float = 0.0


static func create(p_kind: StringName, pos: Vector3, yaw: float, p_salt: int,
		tilt: float = 0.0) -> DecorProp:
	var prop: DecorProp = DecorProp.new()
	prop.name = "Prop_%s" % p_kind
	prop.kind = p_kind
	prop.salt = p_salt
	prop.position = pos
	# Euler order YXZ: the tilt (about the local z) comes first, then the yaw.
	prop.rotation = Vector3(0.0, yaw, tilt)
	return prop


static func clear_radius(p_kind: StringName) -> float:
	return float(CLEAR_RADIUS.get(p_kind, 0.8))


func _ready() -> void:
	var model: Node3D = AssetLibrary.instantiate_model(String(MODELS.get(kind, "")))
	if model != null:
		add_child(model)
	if kind in FIRE_KINDS:
		_add_fire()
	get_tree().call_group(&"ground_decor", &"clear_around", global_position, clear_radius(kind))


func _add_fire() -> void:
	var fire: Node3D = Node3D.new()
	fire.name = "Fire"
	fire.add_to_group(FogOfWar.FX_GROUP)
	add_child(fire)
	var fx: BuildingWorkFx = BuildingWorkFx.create(kind, salt)
	if fx != null:
		fire.add_child(fx)
		fx.set_working(true, 0.0)
	_light = OmniLight3D.new()
	_light.light_color = LIGHT_COLOR
	_light.light_energy = LIGHT_ENERGY
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, LIGHT_HEIGHT, 0.0)
	fire.add_child(_light)
	set_process(true)


## The light flickers: three sines, phase from the salt (no randf(), CLAUDE.md).
func _process(delta: float) -> void:
	if _light == null:
		set_process(false)
		return
	_time += delta
	var s: float = float(salt % 997)
	var f: float = 0.82 + 0.10 * sin(_time * 11.3 + s) + 0.06 * sin(_time * 23.9 + s * 1.7) \
		+ 0.04 * sin(_time * 4.1 + s * 0.3)
	_light.light_energy = LIGHT_ENERGY * f
