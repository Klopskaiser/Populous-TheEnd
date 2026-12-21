class_name ReincarnationSite extends Building

## Reincarnation Site: the shaman's respawn location (praying was dropped as
## a feature in phase 10c). Exactly one per tribe, pre-placed at match start. While the tribe's shaman is dead,
## the site counts down respawn_timer and then spawns exactly one new shaman
## at its edge. No site (destroyed) or a damaged site (not usable) -> no
## respawn: losing it is a real risk.

const WOOD_COST: int = 0
const FOOTPRINT: Vector2i = Balance.REINCARNATION_SITE_FOOTPRINT
## Seconds between the shaman's death and her reincarnation (classic value; the
## tribe decides, Tribe.shaman_respawn_time — the fox mage needs half).
const RESPAWN_TIME: float = Balance.SHAMAN_RESPAWN_TIME

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")

var respawn_timer: float = 0.0
## True while a respawn countdown is running (shaman dead).
var respawn_pending: bool = false
## Latch for the self-destruction (10d): the circle only gives itself up once it
## has actually SEEN a follower. Without it a site placed before the tribe's
## braves exist (match setup order) would sink on its very first tick.
var _saw_followers: bool = false
## Injected by BuildingManager.place: its spell_context runs the levelling around the circle.
var building_manager: BuildingManager = null
## True once the levelling for the pending respawn has started (see _start_levelling).
var _level_started: bool = false
## The site's own clock (seconds it has been active, i.e. since the match began —
## the site is pre-placed). Saved; the harpy's wood no longer waits for it (since 2026-12-21 it runs from
## the start, before that from minute 3).
var age: float = 0.0
## Seconds until the harpy's next wood drop; runs only while she lives. One interval at
## the start, so the first wood comes at 0:30.
var wood_timer: float = Balance.HARPY_WOOD_INTERVAL


func _init() -> void:
	wood_cost = WOOD_COST
	footprint = FOOTPRINT
	max_health = Balance.REINCARNATION_SITE_HP
	health = max_health


func display_name() -> String:
	return "Reinkarnationsplatz"


## The reincarnation circle is not a valid attack TARGET for anything: melee
## storm, firewarrior fire, catapult / fire-ram bombardment, the airship deck
## crew and the AI's spell and attack-wave target choice all skip it. Attacking
## it never was a way to win — the tribe falls when its last FOLLOWER dies and
## the circle then sinks itself (see _tribe_has_no_followers below).
func is_attackable() -> bool:
	return false


# --- Invulnerability (phase 10d) ---------------------------------------------
# The circle takes NO damage at all any more: not from units, spells, catapults,
# lava or terrain deformation (SpellContext.check_terrain_integrity skips it).
# It only ever disappears through its own self-destruction below — that makes the
# defeat chain "last follower dies -> circle sinks -> shaman dies -> tribe out"
# the single way a tribe can be eliminated, instead of a lucky volcano roll.

func take_damage(_amount: int, _source: int = DMG_GENERIC) -> void:
	pass


func apply_destruction_stages(_count: int) -> void:
	pass


func add_lava_contact(_seconds: float) -> void:
	pass


## True once the tribe has no living follower left — the shaman herself does not
## count. The circle then gives itself up (see _tick_active): with nobody left to
## rebuild, keeping the tribe's lifeline alive would only stall the match.
func _tribe_has_no_followers() -> bool:
	if tribe == null:
		return false
	for unit in tribe.units:
		if not is_instance_valid(unit) or unit.state == Unit.State.DEAD:
			continue
		if unit == tribe.shaman:
			continue
		if not unit.counts_population:
			continue   # a vehicle is no follower (2026-09-06)
		return false
	return true


## Remaining respawn wait for UI countdowns; -1 while the shaman lives.
func respawn_remaining() -> float:
	return respawn_timer if respawn_pending else -1.0


## Runs only while the site is usable (Building.tick gates on is_usable) —
## a destroyed site cannot reincarnate the shaman. Since 10d the circle is
## invulnerable, so "not usable" only ever means "gone".
func _tick_active(delta: float) -> void:
	if tribe == null or unit_manager == null:
		return
	# Self-destruction (10d): no followers left -> the circle sinks like any other
	# wreck. There is no way back — a destroyed site never reincarnates again.
	if _tribe_has_no_followers():
		if _saw_followers:
			destroy()
			return
	else:
		_saw_followers = true
	age += delta
	_tick_harpy_wood(delta)
	var shaman: Unit = tribe.shaman
	if shaman != null and is_instance_valid(shaman) and shaman.state != Unit.State.DEAD:
		respawn_pending = false   # never a second shaman
		return
	if not respawn_pending:
		respawn_pending = true
		respawn_timer = tribe.shaman_respawn_time()
		_level_started = false
		return
	respawn_timer -= delta
	# The ground comes first (user spec 2026-12-06): it is levelled over the last
	# REINCARNATION_LEVEL_DURATION seconds, so she appears on the finished ground — out of the water.
	if not _level_started and respawn_timer <= Balance.REINCARNATION_LEVEL_DURATION:
		_level_started = true
		_start_levelling()
	if respawn_timer <= 0.0:
		respawn_pending = false
		unit_manager.spawn_unit(SHAMAN_SCENE, tribe_id, edge_spawn_position())


## The shaman's arrival at match start (user spec 2026-12-12): she does not
## stand there from frame one but comes out of the circle like after a death —
## the respawn countdown is started with `delay` seconds, the ground is levelled
## over its last REINCARNATION_LEVEL_DURATION seconds and she appears at the edge.
func summon_shaman(delay: float = Balance.SHAMAN_START_SPAWN_DELAY) -> void:
	respawn_pending = true
	respawn_timer = maxf(delay, 0.0)
	_level_started = false


## The harpy's gift (10n): from the start (user spec 2026-12-21, before: minute 3), HARPY_WOOD_AMOUNT
## wood every HARPY_WOOD_INTERVAL seconds as a ground pile at the circle, only while she lives — the time
## she is dead does not count towards the next drop.
func _tick_harpy_wood(delta: float) -> void:
	if not tribe.shaman_brings_wood() or not tribe.shaman_alive():
		return
	wood_timer -= delta
	if wood_timer <= 0.0001:   # the tick that reaches 0:30 drops it (float slack of the summed ticks)
		wood_timer += Balance.HARPY_WOOD_INTERVAL
		_refund_wood(Balance.HARPY_WOOD_AMOUNT)


## The height the circle stands at when she appears (user spec 2026-12-06): its own ground, but at least
## REINCARNATION_MIN_ABOVE_WATER above the sea — a circle that sank too far is lifted out of the water.
func level_height() -> float:
	var h: float = center_world().y if terrain_data != null else 0.0
	return maxf(h, TerrainData.SEA_LEVEL + Balance.REINCARNATION_MIN_ABOVE_WATER)


## Lifts the circle out of the water if need be and levels the ground around it (user spec 2026-12-06):
## everything within REINCARNATION_LEVEL_RADIUS of its middle goes to level_height(), raised or lowered,
## with a bank to the old ground; other buildings stay untouched. Needs the spell context.
func _start_levelling() -> void:
	if terrain_data == null or unit_manager == null or building_manager == null \
			or building_manager.spell_context == null:
		return
	var blocked: Array[Rect2i] = []
	for b in building_manager.buildings:
		if is_instance_valid(b) and b != self:
			blocked.append(b.footprint_rect().grow(1))
	var plan: Dictionary = level_plan(terrain_data, center_world(), footprint_rect(), level_height(),
		Balance.REINCARNATION_LEVEL_RADIUS, Balance.REINCARNATION_LEVEL_SLOPE, blocked)
	if (plan.indices as PackedInt32Array).is_empty():
		return
	var morph: TerrainMorph = TerrainMorph.new()
	morph.setup(building_manager.spell_context, plan, Balance.REINCARNATION_LEVEL_DURATION)
	unit_manager.register_projectile(morph)


## The height map around the circle: every vertex of its `own` footprint and within `radius` of `centre`
## goes to `level`; beyond, a bank of at most `slope` metres per metre joins the old ground (raised or
## lowered toward the level, at most 20 m out). Vertices on `blocked` cells stay. Same plan format as
## Golem.flatten_plan.
static func level_plan(td: TerrainData, centre: Vector3, own: Rect2i, level: float, radius: float,
		slope: float, blocked: Array[Rect2i] = []) -> Dictionary:
	var cs: float = TerrainData.CELL_SIZE
	var empty: Dictionary = {"indices": PackedInt32Array(), "targets": PackedFloat32Array(), "rect": Rect2i()}
	var window: float = radius + 20.0
	var dev: float = 0.0
	for vz in range(maxi(int(floor((centre.z - window) / cs)), 0), mini(int(ceil((centre.z + window) / cs)), td.verts - 1) + 1):
		for vx in range(maxi(int(floor((centre.x - window) / cs)), 0), mini(int(ceil((centre.x + window) / cs)), td.verts - 1) + 1):
			dev = maxf(dev, absf(td.heights[vz * td.verts + vx] - level))
	var reach: float = radius + minf(dev / maxf(slope, 0.05) + cs, 20.0)
	var indices: PackedInt32Array = PackedInt32Array()
	var targets: PackedFloat32Array = PackedFloat32Array()
	var min_v: Vector2i = Vector2i(td.verts, td.verts)
	var max_v: Vector2i = Vector2i(-1, -1)
	for vz in range(maxi(int(floor((centre.z - reach) / cs)), 0), mini(int(ceil((centre.z + reach) / cs)), td.verts - 1) + 1):
		for vx in range(maxi(int(floor((centre.x - reach) / cs)), 0), mini(int(ceil((centre.x + reach) / cs)), td.verts - 1) + 1):
			if Golem._vertex_blocked(blocked, vx, vz):
				continue
			var idx: int = vz * td.verts + vx
			var h: float = td.heights[idx]
			var d: float = Vector2(float(vx) * cs - centre.x, float(vz) * cs - centre.z).length()
			var on_own: bool = vx >= own.position.x and vx <= own.end.x and vz >= own.position.y and vz <= own.end.y
			var band: float = 0.0 if on_own else maxf(d - radius, 0.0) * slope
			if d > reach and not on_own:
				continue
			var target: float = clampf(h, level - band, level + band)
			if absf(target - h) < 0.01:
				continue
			indices.append(idx)
			targets.append(target)
			min_v = Vector2i(mini(min_v.x, vx), mini(min_v.y, vz))
			max_v = Vector2i(maxi(max_v.x, vx), maxi(max_v.y, vz))
	if indices.is_empty():
		return empty
	var cmin: Vector2i = Vector2i(clampi(min_v.x - 1, 0, td.size - 1), clampi(min_v.y - 1, 0, td.size - 1))
	var cmax: Vector2i = Vector2i(clampi(max_v.x, 0, td.size - 1), clampi(max_v.y, 0, td.size - 1))
	return {"indices": indices, "targets": targets, "rect": Rect2i(cmin, cmax - cmin + Vector2i.ONE)}


func asset_kind() -> StringName:
	return &"reincarnation_site"


func _create_visuals() -> void:
	super._create_visuals()
	if _has_custom_model:
		return
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.4
	ring.mesh = torus
	ring.material_override = _make_material(Color(0.92, 0.9, 0.85))
	ring.position.y = 0.15
	ring.scale = Vector3(1.0, 0.4, 1.0)
	_mesh_root.add_child(ring)
	var stone: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.3
	cyl.bottom_radius = 0.4
	cyl.height = 1.2
	stone.mesh = cyl
	stone.material_override = _make_material(Color(0.85, 0.82, 0.75))
	stone.position.y = 0.6
	_mesh_root.add_child(stone)
	_add_flag()
