class_name PrisonCage extends Building

## Iron cage with prisoners (user spec 2026-12-22, campaign I.2): a building of the game,
## not a trick of one mission. Occupants (kind and number) and the tribe they join are set
## with imprison(). They are only SHOWN in the cage and become units the moment it breaks
## open, so the blast that opens it does not touch them.
##
## Iron: nobody storms it, no weapon and no stone hurts it. Fire magic bursts it
## (on_fire_blast: the shaman's fireball, the firestorm), and so does whatever takes a
## building apart as a whole (tornado, broken or flooded ground). Its own tribe's fire
## does not open it. Not in the build menu; belongs to the jailers' tribe.

## Broken open, `freed` stand where they were held (already registered, of their new tribe).
signal opened(cage: PrisonCage, freed: Array[Unit])

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const FOOTPRINT: Vector2i = Balance.PRISON_CAGE_FOOTPRINT
## Prisoners stand in rows of this many.
const ROW: int = 3
const C_IRON: Color = Color(0.24, 0.23, 0.25)
const C_PLANK: Color = Color(0.36, 0.26, 0.17)
## The clothes of the prisoners: nobody's colour.
const C_PRISONER: Color = Color(0.62, 0.56, 0.47)
## The freed run to the shaman of their new tribe when she is this close (metres).
const FOLLOW_RADIUS: float = 30.0

var prisoner_scene: PackedScene = BRAVE_SCENE
var prisoner_count: int = Balance.PRISON_CAGE_PRISONERS
## The tribe whose followers they become (its shaman's people).
var prisoner_tribe: int = 0
var is_open: bool = false
var _figures: Node3D = null


func _init() -> void:
	wood_cost = 0
	footprint = FOOTPRINT
	max_health = Balance.PRISON_CAGE_HP
	health = max_health


func display_name() -> String:
	return "Käfig"


func asset_kind() -> StringName:
	return &"prison_cage"


func housing_capacity() -> int:
	return 0


## Who sits inside and whom they follow once free.
func imprison(scene: PackedScene, count: int, joins_tribe: int) -> void:
	prisoner_scene = scene
	prisoner_count = maxi(count, 0)
	prisoner_tribe = joins_tribe
	_show_prisoners()


## Prisoners still held.
func prisoners_left() -> int:
	return 0 if is_open else prisoner_count


# --- Iron --------------------------------------------------------------------------------

func is_attackable() -> bool:
	return false


func take_damage(_amount: int, _source: int = DMG_GENERIC) -> void:
	pass


func add_lava_contact(_seconds: float) -> void:
	pass


## Torn at as a whole (tornado, earthquake): it breaks.
func apply_destruction_stages(count: int) -> void:
	if count > 0:
		break_open()


func is_fire_target() -> bool:
	return not is_open


func on_fire_blast(caster_tribe: int, from: Vector3) -> void:
	if caster_tribe != tribe_id:
		break_open(from)


# --- Opening ---------------------------------------------------------------------------------

## The cage bursts; `from` = where the blast was (the door flies away from it).
func break_open(from: Vector3 = Vector3.INF) -> void:
	if is_open or _destroyed:
		return
	_throw_door(from)
	ImpactBurst.spawn(self, center_world(), ImpactBurst.Style.IRON, 1.6, terrain_data, 0.8)
	_play_sfx(&"building_damaged")
	destroy()


## However it goes down, the prisoners come out alive.
func destroy() -> void:
	if _destroyed:
		return
	var release: bool = not is_open
	is_open = true
	if _figures != null:
		_figures.visible = false
	super.destroy()
	if release:
		opened.emit(self, _release())


func _release() -> Array[Unit]:
	var freed: Array[Unit] = []
	if unit_manager == null or prisoner_scene == null or prisoner_tribe >= unit_manager.tribes.size():
		return freed
	if nav_grid != null:
		nav_grid.refresh_islands()   # they walk off the ground the cage stood on
	for i in range(prisoner_count):
		var pos: Vector3 = position + prisoner_spot(i).rotated(Vector3.UP, float(orientation) * PI * 0.5)
		if terrain_data != null:
			pos.y = terrain_data.get_height(pos.x, pos.z)
		var u: Unit = unit_manager.spawn_unit(prisoner_scene, prisoner_tribe, pos)
		if u != null:
			freed.append(u)
	var leader: Unit = unit_manager.tribes[prisoner_tribe].shaman
	if leader != null and is_instance_valid(leader) and leader.state != Unit.State.DEAD:
		var there: Vector3 = Vector3(leader.position.x - position.x, 0.0, leader.position.z - position.z)
		if there.length() <= FOLLOW_RADIUS:
			for i in range(freed.size()):
				freed[i].order_move(leader.position - there.limit_length(1.6)
					+ TribeCommands.group_slot_offset(i))
	return freed


## Where prisoner `i` stands, from the middle of the cage (door side +z).
func prisoner_spot(i: int) -> Vector3:
	@warning_ignore("integer_division")
	var rows: int = maxi((prisoner_count + ROW - 1) / ROW, 1)
	@warning_ignore("integer_division")
	var row: int = i / ROW
	var in_row: int = mini(prisoner_count - row * ROW, ROW)
	return Vector3((float(i % ROW) - float(in_row - 1) * 0.5) * 0.72, 0.0,
		(float(row) - float(rows - 1) * 0.5) * -0.85)


# --- Look ----------------------------------------------------------------------------------

## Authored with the door facing south (+z). Without a model: plank floor, bars, roof.
func _create_visuals() -> void:
	super._create_visuals()
	if not _has_custom_model:
		_mesh_root.add_child(placeholder_cage(2.5, 1.9))
	_show_prisoners()


## A plain cage of `width` x `width` metres; its door is the mesh node "door".
static func placeholder_cage(width: float, height: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Cage"
	var half: float = width * 0.5
	_bar(root, Vector3(width, 0.12, width), Vector3(0.0, 0.06, 0.0), C_PLANK)
	_bar(root, Vector3(width, 0.10, width), Vector3(0.0, height, 0.0), C_IRON)
	var n: int = 7
	for i in range(n):
		var t: float = lerpf(-half, half, float(i) / float(n - 1))
		for z: float in [-half, half]:
			if z > 0.0 and absf(t) < width * 0.25:
				continue   # the door
			_bar(root, Vector3(0.07, height, 0.07), Vector3(t, height * 0.5, z), C_IRON)
		for x: float in [-half, half]:
			_bar(root, Vector3(0.07, height, 0.07), Vector3(x, height * 0.5, t), C_IRON)
	var door: MeshInstance3D = _bar(root, Vector3(width * 0.48, height * 0.9, 0.06),
		Vector3(0.0, height * 0.5, half), C_IRON)
	door.name = "door"
	return root


static func _bar(root: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	mi.material_override = mat
	mi.position = at
	root.add_child(mi)
	return mi


func _show_prisoners() -> void:
	if _mesh_root == null or is_open:
		return
	if _figures != null:
		_figures.queue_free()
	_figures = Node3D.new()
	_figures.name = "Prisoners"
	_figures.add_to_group(FogOfWar.FX_GROUP)
	add_child(_figures)
	var probe: Unit = prisoner_scene.instantiate() as Unit
	var kind: StringName = probe.unit_kind()
	probe.free()
	for i in range(prisoner_count):
		var f: CagedFigure = CagedFigure.create(kind, &"idle", C_PRISONER, 1.0, float(i) * 1.37)
		f.position = prisoner_spot(i).rotated(Vector3.UP, float(orientation) * PI * 0.5) \
			+ Vector3(0.0, 0.12, 0.0)
		_figures.add_child(f)


func _throw_door(from: Vector3) -> void:
	if _mesh_root == null or not is_inside_tree() or unit_manager == null:
		return
	throw_door(_mesh_root, from, unit_manager, terrain_data)


## Tears the mesh "door" out of `model` and lets it tumble away from `from`
## (BuildingShards). Shared with the cage wagon.
static func throw_door(model: Node3D, from: Vector3, um: UnitManager, td: TerrainData) -> void:
	var door: MeshInstance3D = model.find_child("door", true, false) as MeshInstance3D
	if door == null:
		return
	var at: Transform3D = door.global_transform
	door.get_parent().remove_child(door)
	door.owner = null
	door.transform = at
	var out: Vector3 = at.basis.z.normalized()
	if from != Vector3.INF:
		var away: Vector3 = Vector3(at.origin.x - from.x, 0.0, at.origin.z - from.z)
		if away.length() > 0.8:
			out = away.normalized()
	var shards: BuildingShards = BuildingShards.new()
	shards.terrain_data = td
	shards.rest_time = 9.0
	shards.max_time = 14.0
	um.register_projectile(shards)
	shards.add_piece(door, out * 6.5 + Vector3.UP * 5.5, Vector3(7.0, 2.0, 1.5),
		BuildingShards.LIE_TILE, 0.05)
