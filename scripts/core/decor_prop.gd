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
	# Campaign I.2 (2026-12-22, tools/gebaeude/modelle/spanwelt.py).
	&"great_fire": "models/decor/great_fire.glb",
	&"jump_stone": "models/decor/jump_stone.glb",
	&"tree_stump": "models/decor/tree_stump.glb",
	&"wood_stack": "models/decor/wood_stack.glb",
	&"sword_rack": "models/decor/sword_rack.glb",
	# Campaign I.5 (2026-12-24): where the harpy's people broke jump stones out of the ground.
	&"stone_socket": "models/decor/stone_socket.glb",
	&"dig_crane": "models/decor/dig_crane.glb",
	# Campaign I.5 (2026-12-24): the overgrown village, from the game's own buildings (RUINS).
	&"ruin_hut": "models/buildings/hut2.glb",
	&"ruin_frame": "models/buildings/hut3.glb",
	&"ruin_workshop": "models/buildings/workshop.glb",
	&"ruin_lodge": "models/buildings/forester.glb",
}
## Abandoned buildings: [asset kind of the skeleton, destruction stage they stand in]. Their
## tribe colour has faded to RUIN_COLOR.
const RUINS: Dictionary = {&"ruin_hut": [&"hut2", 2], &"ruin_frame": [&"hut3", 3],
	&"ruin_workshop": [&"workshop", 1], &"ruin_lodge": [&"forester", 3]}
const RUIN_COLOR: Color = Color(0.42, 0.38, 0.32)
const FIRE_KINDS: Array[StringName] = [&"campfire", &"great_fire"]
## Lines in the stone that the mission lets shine (set_glowing).
const GLOW_KINDS: Array[StringName] = [&"jump_stone", &"stone_socket"]
## Ground decor (ferns, stones) keeps this far away from a prop (metres).
const CLEAR_RADIUS: Dictionary = {&"campfire": 1.2, &"log_seat": 0.9, &"fallen_log": 1.9,
	&"great_fire": 3.2, &"jump_stone": 3.0, &"stone_socket": 2.6, &"dig_crane": 1.6, &"wood_stack": 1.8, &"sword_rack": 1.2,
	&"ruin_hut": 2.6, &"ruin_frame": 2.6, &"ruin_workshop": 3.6, &"ruin_lodge": 1.6}
## Light of the bigger ones: [energy, range, height, colour].
const LIGHTS: Dictionary = {
	&"great_fire": [3.4, 17.0, 2.2, Color(1.0, 0.58, 0.26)],
	&"jump_stone": [2.6, 15.0, 1.8, Color(0.55, 0.80, 1.0)],
	&"stone_socket": [2.6, 12.0, 1.4, Color(0.55, 0.80, 1.0)],
}
## How fast the jump stone wakes up and falls asleep again, share per second.
const GLOW_RATE: float = 0.7
## Half the length of the fallen log along its local x (the model is 3,6 m plus the
## root plate): MissionDirector tilts it so both ends rest on the ground.
const LOG_HALF_LENGTH: float = 1.8
const LIGHT_COLOR: Color = Color(1.0, 0.62, 0.30)
const LIGHT_ENERGY: float = 1.6
const LIGHT_RANGE: float = 6.5
const LIGHT_HEIGHT: float = 0.8

var kind: StringName = &""
var salt: int = 0
var _energy: float = LIGHT_ENERGY
var _light: OmniLight3D = null
var _time: float = 0.0
## GLOW_KINDS: the lines shine (set_glowing), everything else has no glow.
var glowing: bool = false
var _glow: float = 0.0
var _glow_fx: BuildingWorkFx = null
var _glow_material: StandardMaterial3D = null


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
		if RUINS.has(kind):
			Building.tint_emblem_surfaces(model, RUIN_COLOR)
			var skeleton: BuildingSkeleton = BuildingSkeleton.create(RUINS[kind][0], model)
			if skeleton != null:
				skeleton.show_destruction_stage(int(RUINS[kind][1]))
	if kind in FIRE_KINDS:
		_add_fire()
	elif kind in GLOW_KINDS:
		_add_glow(model)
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
	_add_light(fire)
	set_process(true)


func _add_light(host: Node3D) -> void:
	var values: Array = LIGHTS.get(kind, [LIGHT_ENERGY, LIGHT_RANGE, LIGHT_HEIGHT, LIGHT_COLOR])
	_energy = float(values[0])
	_light = OmniLight3D.new()
	_light.light_color = values[3]
	_light.light_energy = _energy
	_light.omni_range = float(values[1])
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, float(values[2]), 0.0)
	host.add_child(_light)


## The jump stone (or its empty socket) sleeps: the model's lines (its surface "runen") are dark until
## set_glowing(true).
func _add_glow(model: Node3D) -> void:
	var host: Node3D = Node3D.new()
	host.name = "Glow"
	host.add_to_group(FogOfWar.FX_GROUP)
	add_child(host)
	_glow_fx = BuildingWorkFx.create(kind, salt)
	if _glow_fx != null:
		host.add_child(_glow_fx)
		_glow_fx.set_working(false, 0.0)
	_add_light(host)
	_light.light_energy = 0.0
	if model == null:
		return
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		for i in range(mi.mesh.get_surface_count()):
			var mat: StandardMaterial3D = mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat != null and mat.resource_name.begins_with("runen"):
				_glow_material = mat.duplicate() as StandardMaterial3D
				mi.set_surface_override_material(i, _glow_material)
	_show_glow(0.0)


func set_glowing(on: bool) -> void:
	if glowing == on:
		return
	glowing = on
	if _glow_fx != null:
		_glow_fx.set_working(on, 0.0)
	set_process(true)


func _show_glow(share: float) -> void:
	if _glow_material != null:
		_glow_material.emission_enabled = true
		_glow_material.emission_energy_multiplier = 0.06 + 3.0 * share
		if kind == &"stone_socket":   # dead until the ground wakes
			_glow_material.albedo_color = Color.WHITE * lerpf(0.4, 1.0, share)


## Many props of one kind in one MultiMesh, turned and sized by hash (tree stumps). Null
## without a model.
static func field(p_kind: StringName, spots: Array[Vector3], p_salt: int) -> Node3D:
	var model: Node3D = AssetLibrary.instantiate_model(String(MODELS.get(p_kind, "")))
	if model == null:
		return null
	var root: Node3D = Node3D.new()
	root.name = "Field_%s" % p_kind
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (node as MeshInstance3D).mesh
		mm.instance_count = spots.size()
		for i in range(spots.size()):
			var size: float = lerpf(0.75, 1.3, GroundDecor.hash01(i, 5, p_salt))
			var turn: Basis = Basis(Vector3.UP, GroundDecor.hash01(i, 6, p_salt) * TAU)
			mm.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * size), spots[i]))
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.multimesh = mm
		root.add_child(inst)
	model.free()
	return root


## The light flickers: three sines, phase from the salt (no randf(), CLAUDE.md).
func _process(delta: float) -> void:
	if _light == null:
		set_process(false)
		return
	_time += delta
	if kind in GLOW_KINDS:
		_glow = move_toward(_glow, 1.0 if glowing else 0.0, GLOW_RATE * delta)
		if _glow_fx != null:
			_glow_fx.set_working(glowing, delta)
		var beat: float = _glow * (0.85 + 0.15 * sin(_time * 3.2))
		_light.light_energy = _energy * beat
		_show_glow(beat)
		return
	var s: float = float(salt % 997)
	var f: float = 0.82 + 0.10 * sin(_time * 11.3 + s) + 0.06 * sin(_time * 23.9 + s * 1.7) \
		+ 0.04 * sin(_time * 4.1 + s * 0.3)
	_light.light_energy = _energy * f
