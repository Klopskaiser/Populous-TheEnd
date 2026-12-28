class_name VolcanoZone extends Node3D

## The volcano's eruption controller: sits on the growing cone for LIFETIME
## seconds. Once the cone has reached its full height (the morph is done),
## the crater erupts SURGE_COUNT times: every SURGE_INTERVAL a LavaSurge wells
## up and creeps down the flanks (leaves a black scorch skirt), and an ANIMATED
## smoke column rises from the crater (looping puffs that grow and fade;
## in-game only). Phase 10c cut the eruption from four fast waves to TWO slow,
## terrain-following ones — so the flanks are now painted by the real lava
## instead of by a zone-wide ignition disc, and the zone's own continuous burn
## shrank to the CRATER (it only exists to close the gaps between waves right
## at the vent). Buildings are wrecked by actual lava contact only
## (Building.add_lava_contact via the surges — one stage per full contact
## interval). The mountain underneath is permanent and stays after the zone
## despawns. Ticked via the UnitManager projectile list.

const LIFETIME: float = Balance.VOLCANO_ZONE_LIFETIME
const RADIUS: float = 5.0
## How far the lava sheet runs, from the centre: past the mountain's foot
## (surge radius = lava reach; user spec 2026-12-28).
const LAVA_REACH: float = VolcanoSpell.RADIUS + Balance.VOLCANO_LAVA_RANGE
## The zone's OWN continuous burn covers the vent only; everything further out
## is the surges' business (phase 10c).
const CRATER_REACH: float = RADIUS * 0.6
## Dauer des zweiten Morphs, der die Mulde zum Gipfelplateau auffuellt (10k).
const CRATER_FILL_DURATION: float = 1.5
## Eruptions start only once the cone is at max height (morph duration).
const SURGE_START: float = VolcanoSpell.DURATION
## Counted, not derived from the lifetime: a later lifetime change must not
## silently add waves back.
const SURGE_COUNT: int = Balance.VOLCANO_SURGE_COUNT
## WARNING: a value above LAVA_MOLTEN_TIME + LAVA_BUILDING_CONTACT_GRACE would
## silently switch OFF the volcano's building damage — the contact accumulator
## would void itself in the gap between the two waves (see plans/10c).
const SURGE_INTERVAL: float = Balance.VOLCANO_SURGE_INTERVAL
const IGNITE_INTERVAL: float = 0.2
## Smoke animation: puff cycle length, rise height and speed source values.
const SMOKE_PUFFS: int = 5
const SMOKE_CYCLE: float = 3.2
const SMOKE_RISE: float = 4.5
## Fireballs spat from the crater (user spec 2026-12-11): real catapult shots
## (SiegeShot, same impact) in random directions, counted, from the summit centre.
## Range is the HORIZONTAL distance past the mountain's foot (VolcanoSpell.RADIUS):
## the flank costs no range, every ball lands outside the slope.
const BOMB_COUNT: int = Balance.VOLCANO_BOMB_COUNT
const BOMB_NEAR: float = VolcanoSpell.RADIUS + Balance.VOLCANO_BOMB_MIN_RANGE
const BOMB_FAR: float = VolcanoSpell.RADIUS + Balance.VOLCANO_BOMB_RANGE
## Re-rolls for a landing point that lies off the disc (volcano near the rim).
const BOMB_AIM_TRIES: int = 8

var done: bool = false
var tribe_id: int = 0
var unit_manager: UnitManager = null
var terrain_data: TerrainData = null
var building_manager: BuildingManager = null

var _time: float = 0.0
var _surge_timer: float = 0.0
var _surges_spawned: int = 0
## Grundhoehe des Gelaendes VOR dem Ausbruch (fuer die Randhoehe beim Auffuellen)
## und ob die Mulde schon geschlossen ist.
var _base_height: float = -9999.0
var _crater_filled: bool = false
var _ignite_timer: float = 0.0
var _smoke: Array[MeshInstance3D] = []
## Path avoidance (2026-12-07): the burning crater is a hazard cell disc while
## the zone's own burn runs (the surges register their sheets themselves).
var _hazard_nav: NavGrid = null
var _hazard_cells: PackedInt32Array = PackedInt32Array()
var _smoke_mats: Array[StandardMaterial3D] = []
var _bomb_timer: float = 0.0
var _bombs_spawned: int = 0
## Own seeded stream (like the firestorm): the global RNG of the tests stays untouched.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## One sector of TAU / BOMB_COUNT per ball, in shuffled order: random, but the
## balls cover every side of the mountain instead of clumping.
var _bomb_sectors: Array[int] = []


func setup(p_tribe_id: int, at: Vector3, p_unit_manager: UnitManager,
		p_terrain_data: TerrainData, p_building_manager: BuildingManager) -> void:
	tribe_id = p_tribe_id
	position = at
	unit_manager = p_unit_manager
	terrain_data = p_terrain_data
	building_manager = p_building_manager
	_hazard_nav = LavaCommon.nav_of(p_unit_manager)
	# Grundhoehe VOR dem Morph festhalten: danach hat der Kegel das Gelaende schon
	# angehoben und die Randhoehe waere nicht mehr rekonstruierbar (10k).
	if terrain_data != null:
		_base_height = terrain_data.get_height(at.x, at.z)
	var seed_cell: Vector2i = Vector2i(int(floor(at.x)), int(floor(at.z)))
	_rng.seed = seed_cell.x * 40503 + seed_cell.y * 96269 + 7
	for i in range(BOMB_COUNT):
		_bomb_sectors.append(i)
	for i in range(BOMB_COUNT - 1, 0, -1):   # Fisher-Yates with the own stream
		var j: int = _rng.randi_range(0, i)
		var tmp: int = _bomb_sectors[i]
		_bomb_sectors[i] = _bomb_sectors[j]
		_bomb_sectors[j] = tmp


func tick(delta: float) -> void:
	if done:
		return
	_time += delta
	if _time >= LIFETIME:
		done = true
		_hazard_cells = LavaCommon.sync_hazard(_hazard_nav, _hazard_cells,
			PackedInt32Array())
		return
	# Ride the growing cone (crater visuals rise with the tip).
	if terrain_data != null:
		position.y = terrain_data.get_height(position.x, position.z)
	if _time >= SURGE_START:
		if _hazard_cells.is_empty() and _hazard_nav != null:
			_hazard_cells = LavaCommon.sync_hazard(_hazard_nav, _hazard_cells,
				LavaCommon.disc_cells(_hazard_nav, position.x, position.z,
					CRATER_REACH + Balance.LAVA_PATH_MARGIN))
		_surge_timer -= delta
		if _surge_timer <= 0.0 and _surges_spawned < SURGE_COUNT:
			_surge_timer = SURGE_INTERVAL
			_surges_spawned += 1
			_spawn_surge()
		_bomb_timer -= delta
		if _bomb_timer <= 0.0 and _bombs_spawned < BOMB_COUNT:
			_bomb_timer = _rng.randf_range(Balance.VOLCANO_BOMB_INTERVAL_MIN,
				Balance.VOLCANO_BOMB_INTERVAL_MAX)
			_bombs_spawned += 1
			_spit_fireball()
		_ignite_timer -= delta
		if _ignite_timer <= 0.0:
			_ignite_timer = IGNITE_INTERVAL
			_ignite_covered_units()
	_animate_smoke()


## Liquid lava wells up at the crater and races down every flank at once,
## reaching past the foot of the mountain (a ring around its base).
func _spawn_surge() -> void:
	if unit_manager == null:
		return
	# position, not global_position: _spawn_surge runs from tick(), which in
	# headless tests happens outside the scene tree (see TerrainMorph).
	SpellAudio.play_named(self, &"spell_volcano_erupt", position)
	var surge: LavaSurge = LavaSurge.new()
	surge.setup(position, unit_manager, terrain_data, LAVA_REACH, building_manager)
	# ONE big surge since 10k, so it may run longer and therefore further
	# (Nutzervorgabe). Set AFTER setup — setup assigns the default lifetime.
	surge.lifetime = Balance.VOLCANO_LAVA_LIFETIME
	unit_manager.register_projectile(surge)
	# The lava has spilled over the rim: the hollow fills up and the summit ends
	# as a small round plateau (10k). A second, short morph — the hole must not
	# stay open, and a filled crater is walkable.
	_fill_the_crater()


## One fireball out of the summit centre: a catapult shot (same arc, shockwave,
## lava puddle and building damage as the siege engine's) to a random point on
## the ring BOMB_NEAR..BOMB_FAR around the centre (5..12 m past the foot), each
## ball in its own sector (_bomb_sectors). No shooter — the mountain is no unit (kill credit and
## raider blast handle a null shooter). Landing points off the disc are re-rolled;
## after BOMB_AIM_TRIES misses the ball is skipped (it still counts).
func _spit_fireball() -> void:
	if unit_manager == null:
		return
	var impact: Vector3 = Vector3.ZERO
	var found: bool = false
	var sector: int = _bomb_sectors[(_bombs_spawned - 1) % _bomb_sectors.size()] \
		if not _bomb_sectors.is_empty() else 0
	var width: float = TAU / float(maxi(BOMB_COUNT, 1))
	for _i in range(BOMB_AIM_TRIES):
		var angle: float = (float(sector) + _rng.randf()) * width
		# Area-uniform on the ring outside the slope.
		var r2: float = _rng.randf_range(BOMB_NEAR * BOMB_NEAR, BOMB_FAR * BOMB_FAR)
		var dist: float = sqrt(r2)
		impact = position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		if terrain_data == null:
			found = true
			break
		if terrain_data.has_ground(impact.x, impact.z):
			impact.y = terrain_data.get_height(impact.x, impact.z)
			found = true
			break
	if not found:
		return
	# From the summit centre: rim height (the hollow fills up to it anyway).
	var top: float = _base_height + VolcanoSpell.PEAK if _base_height > -9000.0 \
		else position.y
	var from: Vector3 = Vector3(position.x, top, position.z)
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(tribe_id, from, impact, null, unit_manager, terrain_data,
		building_manager)
	shot.weathered = false   # a spell: rain and storm do not weaken it
	# Look of the catapult's stone (like the firestorm); without the model the
	# shot keeps its glowing fireball.
	var stone: Dictionary = SiegeShot.catapult_stone()
	if not stone.is_empty():
		shot.stone_mesh = stone.mesh
		shot.stone_scale = stone.scale
	unit_manager.register_projectile(shot)


## Pulls the crater hollow up to rim height (see VolcanoSpell.fill_crater_targets).
func _fill_the_crater() -> void:
	if terrain_data == null or unit_manager == null or _crater_filled:
		return
	_crater_filled = true
	var centre: Vector2 = Vector2(position.x, position.z)
	var base: float = _base_height
	var plan: Dictionary = VolcanoSpell.fill_crater_targets(terrain_data, centre, base)
	if (plan.indices as PackedInt32Array).is_empty():
		return
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = terrain_data
	ctx.nav_grid = unit_manager.nav_grid
	ctx.unit_manager = unit_manager
	ctx.building_manager = building_manager
	var morph: TerrainMorph = TerrainMorph.new()
	morph.setup(ctx, plan, CRATER_FILL_DURATION)
	unit_manager.register_projectile(morph)


## Continuous burn AT THE VENT while the volcano is erupting: standing in the
## crater is lethal even between two waves. Everything beyond the crater is
## decided by the surges themselves (phase 10c) — that is what makes the lava
## follow the terrain instead of forming a perfect ignition disc. Same skip
## rule as LavaSurge: airborne (THROWN) units pass over the lava.
func _ignite_covered_units() -> void:
	if unit_manager == null:
		return
	for u in unit_manager.get_units_touching(position, CRATER_REACH, true):
		if u.state == Unit.State.DEAD or u.is_airborne() \
				or not LavaCommon.disc_touches(u, position, CRATER_REACH):
			continue   # airborne units (thrown, airship deck) pass over the lava
		u.note_harm(self)   # kill statistics: the crater's fire counts for the caster
		u.lava_contact(position)
	AnimalHarm.ignite_in_radius(position, CRATER_REACH)   # plans/10p stage 2


# --- Animated smoke column (in-game only) ----------------------------------------------

## Looping puffs: each rises out of the crater, swells and fades, phase-
## shifted against the others — a continuous column. Hidden until the cone
## has reached its full height.
func _animate_smoke() -> void:
	if _smoke.is_empty():
		return
	var active: bool = _time >= SURGE_START
	for i in range(_smoke.size()):
		var puff: MeshInstance3D = _smoke[i]
		puff.visible = active
		if not active:
			continue
		var t: float = fposmod((_time - SURGE_START) / SMOKE_CYCLE
			+ float(i) / float(SMOKE_PUFFS), 1.0)
		puff.position = Vector3(
			0.4 * sin(_time * 0.7 + float(i) * 2.1),
			VolcanoSpell.PEAK + 0.4 + t * SMOKE_RISE,
			0.4 * cos(_time * 0.6 + float(i) * 1.3))
		var s: float = 0.5 + t * 1.6
		puff.scale = Vector3(s, s, s)
		_smoke_mats[i].albedo_color.a = 0.5 * (1.0 - t)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_hazard_cells = LavaCommon.sync_hazard(_hazard_nav, _hazard_cells,
			PackedInt32Array())


func _ready() -> void:
	for i in range(SMOKE_PUFFS):
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.35, 0.33, 0.32, 0.5)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var puff: MeshInstance3D = MeshInstance3D.new()
		var s: SphereMesh = SphereMesh.new()
		s.radius = 0.7
		s.height = 1.1
		puff.mesh = s
		puff.material_override = mat
		puff.visible = false
		add_child(puff)
		_smoke.append(puff)
		_smoke_mats.append(mat)
