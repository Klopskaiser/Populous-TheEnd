extends TestBase

## Animals take every area and trample damage (plans/10p stage 2, user spec 2026-12-21).
## The contract: every script that hurts, burns, throws or rolls units found by a radius
## query also reaches the animals through AnimalHarm — or stands below with its reason.
## Then the sources themselves, one probe each, against a deer or monkey in their way.

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const GOLEM_SCENE: PackedScene = preload("res://scenes/units/golem.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const TICK: float = 0.1
const MAX_TICKS: int = 400

## Scripts that query units in a radius and harm units, but are no area damage: with the
## reason why the animals stay out.
const EXEMPT: Dictionary = {
	"res://scripts/buildings/building.gd": "door threats and footprint clearing; its blast hits only the raiders inside",
	"res://scripts/core/unit_manager.gd": "idle groups and crowding, no damage",
	"res://scripts/units/airship.gd": "target scan; the throws are its own deck crew falling off",
	"res://scripts/core/animal_manager.gd": "the animals themselves",
}
## A unit query in a radius, and what counts as harm done to what it found.
const QUERY: String = "get_units_in_radius("
const QUERY_BODY: String = "get_units_touching("
const HARM: Array[String] = ["take_damage(", ".ignite(", ".lava_contact(", "scorch(", "throw_airborne(", "start_roll(", "apply_lift("]


func _flat(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _world() -> Dictionary:
	var td: TerrainData = _flat()
	var nav: NavGrid = NavGrid.new(td)
	var t0: Tribe = Tribe.new(0)
	var t1: Tribe = Tribe.new(1)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [t0, t1] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.tree_manager = tm
	ctx.wood_pile_manager = wpm
	var am: AnimalManager = AnimalManager.new()
	am.setup(td, nav, um, bm, tm, 4242)
	return {"td": td, "nav": nav, "t0": t0, "t1": t1, "tm": tm, "wpm": wpm, "um": um,
		"bm": bm, "ctx": ctx, "am": am}


func _free(w: Dictionary) -> void:
	w.am.free()
	w.bm.free()
	w.um.free()
	w.wpm.free()
	w.tm.free()


## An animal at `at` with 1000 hit points, so every hit shows in full.
func _beast(w: Dictionary, at: Vector3, kind: Animal.Kind = Animal.Kind.DEER) -> Animal:
	var a: Animal = w.am.add_animal(kind, at)
	a.max_health = 1000
	a.health = 1000
	return a


func _run_until(w: Dictionary, done: Callable) -> int:
	for i in range(MAX_TICKS):
		if done.call():
			return i
		w.um.tick(TICK)
	return MAX_TICKS


# --- The contract ----------------------------------------------------------------------------

func test_every_area_damage_source_reaches_the_animals() -> void:
	var files: Array[String] = []
	_collect("res://scripts", files)
	check(files.size() > 50, "setup: the scripts are found (%d)" % files.size())
	var missing: PackedStringArray = []
	var sources: int = 0
	for path in files:
		var text: String = FileAccess.get_file_as_string(path)
		if not text.contains(QUERY) and not text.contains(QUERY_BODY):
			continue
		var harms: bool = false
		for h in HARM:
			harms = harms or text.contains(h)
		if not harms:
			continue
		if EXEMPT.has(path):
			continue
		sources += 1
		if not text.contains("AnimalHarm."):
			missing.append(path)
	check(sources >= 18, "the damage sources are found (%d)" % sources)
	check(missing.is_empty(), "every area damage source reaches the animals (AnimalHarm), missing: %s"
		% ", ".join(missing))
	for path: String in EXEMPT:
		check(FileAccess.file_exists(path), "exempt script still exists: %s" % path)


func _collect(dir: String, out: Array[String]) -> void:
	for d in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(d), out)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))


func test_without_animals_every_call_is_a_no_op() -> void:
	var w: Dictionary = _world()
	var a: Animal = _beast(w, Vector3(40, 5, 40))
	check(AnimalHarm.manager() == w.am, "the manager registers itself on setup")
	w.am.free()
	w.erase("am")
	check(AnimalHarm.manager() == null, "and drops out when freed")
	check(AnimalHarm.damage_in_radius(Vector3(40, 5, 40), 5.0, 10) == 0 and AnimalHarm.near(Vector3(40, 5, 40), 5.0).is_empty(),
		"without a manager nothing is hit")
	check(a.health == 1000, "setup: untouched")
	w.bm.free()
	w.um.free()
	w.wpm.free()
	w.tm.free()


# --- Spells ------------------------------------------------------------------------------------

func test_fireball_hurts_and_whirls_the_animals() -> void:
	var w: Dictionary = _world()
	w.um.spawn_unit(SHAMAN_SCENE, 0, Vector3(30, 5, 30))
	var deer: Animal = _beast(w, Vector3(40, 5, 30))
	var far: Animal = _beast(w, Vector3(60, 5, 30))
	check(FireballSpell.new().execute(w.t0, deer.position, w.ctx), "setup: the fireball flies")
	var bolt: FireballBolt = w.um.projectiles[0]
	check(_run_until(w, func() -> bool: return bolt.done) < MAX_TICKS, "setup: it lands")
	check(deer.health == 1000 - Balance.FIREBALL_DIRECT_DAMAGE and deer.state == Animal.State.FLY,
		"the direct hit hurts the deer and whirls it up")
	check(far.health == 1000 and far.state != Animal.State.FLY, "an animal far off is untouched")
	_free(w)


func test_lightning_strikes_an_animal_and_hurls_its_neighbours() -> void:
	var w: Dictionary = _world()
	var deer: Animal = w.am.add_animal(Animal.Kind.DEER, Vector3(40, 5, 30))
	var monkey: Animal = _beast(w, Vector3(41, 5, 30), Animal.Kind.MONKEY)
	var spell: LightningSpell = LightningSpell.new()
	check(spell.execute(w.t0, Vector3(40.3, 5, 30), w.ctx), "with no unit there the bolt takes the animal")
	check(deer.is_corpse(), "it kills the deer")
	check(monkey.state == Animal.State.FLY, "the monkey beside it is hurled away")
	check(not spell.execute(w.t0, Vector3(90, 5, 90), w.ctx), "nothing there: the cast still fails")
	_free(w)


func test_the_earthquake_hurts_and_rolls_them() -> void:
	var w: Dictionary = _world()
	var deer: Animal = _beast(w, Vector3(42, 5, 30))
	check(EarthquakeSpell.new().execute(w.t0, Vector3(40, 5, 30), w.ctx), "setup: the earth quakes")
	check(deer.health == 1000 - EarthquakeSpell.UNIT_DAMAGE and deer.state == Animal.State.ROLL,
		"the deer is hurt and tumbles away")
	check(deer.roll_dir.x > 0.9, "away from the epicentre")
	_free(w)


func test_the_swarm_stings_them() -> void:
	var w: Dictionary = _world()
	var deer: Animal = _beast(w, Vector3(40.5, 5, 30))
	check(SwarmSpell.new().execute(w.t0, Vector3(40.5, 5, 30), w.ctx), "setup: the swarm comes")
	var cloud: SwarmCloud = w.um.projectiles[0]
	cloud._redirect = 999.0   # pinned over the deer (its drift is random)
	cloud._drift = Vector3.ZERO
	_run_until(w, func() -> bool: return deer.health < 1000)
	check(deer.health < 1000, "the swarm stings the deer")
	_free(w)


func test_the_tornado_whirls_them_up() -> void:
	var w: Dictionary = _world()
	var deer: Animal = _beast(w, Vector3(40.5, 5, 40.5))
	check(TornadoSpell.new().execute(w.t0, Vector3(40, 5, 40), w.ctx), "setup: the tornado")
	var vortex: TornadoVortex = w.um.projectiles[0]
	vortex._redirect = 999.0
	vortex._drift = Vector3.ZERO
	check(_run_until(w, func() -> bool: return deer.state == Animal.State.FLY) < MAX_TICKS,
		"the deer in its path is whirled up")
	check(deer.fall_damage == TornadoVortex.FALL_DAMAGE, "with the tornado's fall damage")
	_free(w)


func test_lava_sets_them_alight_but_not_in_the_air() -> void:
	var w: Dictionary = _world()
	var deer: Animal = _beast(w, Vector3(40, 5, 30))
	var thrown: Animal = _beast(w, Vector3(41, 5, 30))
	w.am.throw_animal(thrown, Vector3(0, 6, 0))
	LavaCommon.ignite_all(w.um, Vector3(40, 5, 30), 3.0, null)
	check(deer.is_burning() and deer.health == 1000 - Balance.LAVA_CONTACT_DAMAGE, "the lava sets the deer alight")
	check(not thrown.is_burning(), "one in the air passes over it")
	var surge_deer: Animal = _beast(w, Vector3(80, 5, 80))
	var surge: LavaSurge = LavaSurge.new()
	surge.setup(surge_deer.position, w.um, w.td, 5.0)
	for i in range(10):
		surge.tick(0.1)
	check(surge_deer.is_burning(), "the volcano's lava sheet as well")
	surge.free()
	_free(w)


# --- Units, vehicles, golems -------------------------------------------------------------------

func test_the_flame_jet_hits_once_per_burst_and_burns() -> void:
	var w: Dictionary = _world()
	var ram: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, Vector3(40, 5, 30))
	var deer: Animal = _beast(w, Vector3(42, 5, 30))
	var behind: Animal = _beast(w, Vector3(37, 5, 30))
	var struck: Dictionary = {}
	FlameBurst.apply(ram, ram.position, Vector3(1, 0, 0), struck, {}, false, null, null)
	check(deer.health == 1000 - FlameBurst.BURST_DAMAGE and deer.is_burning(),
		"the animal in the cone takes the burst and burns")
	FlameBurst.apply(ram, ram.position, Vector3(1, 0, 0), struck, {}, false, null, null)
	check(deer.health == 1000 - FlameBurst.BURST_DAMAGE, "the flat damage only once per burst")
	check(behind.health == 1000 and not behind.is_burning(), "behind the nozzle nothing")
	_free(w)


func test_the_catapult_shock_hurts_them() -> void:
	var w: Dictionary = _world()
	var deer: Animal = _beast(w, Vector3(40, 5, 30))
	var shot: SiegeShot = SiegeShot.new()
	shot.unit_manager = w.um
	shot.terrain_data = w.td
	shot._shockwave(Vector3(40.5, 5, 30), 3.0, false)
	check(deer.health == 1000 - SiegeShot.SHOCK_DAMAGE, "the shock wave hurts the deer")
	check(deer.state != Animal.State.ROLL, "on flat ground it stays on its feet (no dice for animals)")
	shot.free()
	_free(w)


func test_a_vehicle_blast_hurts_and_lifts_them() -> void:
	var w: Dictionary = _world()
	var engine: CrewedVehicle = w.um.spawn_unit(SIEGE_SCENE, 0, Vector3(40, 5, 30)) as CrewedVehicle
	var deer: Animal = _beast(w, Vector3(41, 5, 30))
	engine._death_blast(engine.position, Vector3(1, 0, 0))
	check(deer.health == 1000 - CrewedVehicle.BLAST_DAMAGE and deer.state == Animal.State.FLY,
		"the blast hurts the deer and throws it")
	_free(w)


func test_melee_blows_hit_animals_in_the_brawl() -> void:
	var w: Dictionary = _world()
	var a: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, Vector3(40, 5, 30))
	var b: Unit = w.um.spawn_unit(WARRIOR_SCENE, 1, Vector3(41, 5, 30))
	b.max_health = 10000
	b.health = 10000
	var deer: Animal = _beast(w, Vector3(41.5, 5, 30.3))
	var away: Animal = _beast(w, Vector3(48, 5, 30))
	a._do_strike(b)
	check(deer.health < 1000, "the deer beside the struck warrior takes the blow")
	check(away.health == 1000, "one a few metres off does not")
	_free(w)


func test_a_walking_golem_tramples_animals_outside_his_cap() -> void:
	var w: Dictionary = _world()
	var g: Golem = w.um.spawn_unit(GOLEM_SCENE, 0, Vector3(50, 5, 50)) as Golem
	while g.level < 1:
		g._credit_kill()
	var deer: Animal = _beast(w, Vector3(50.5, 5, 50))
	var beside: Animal = _beast(w, Vector3(54, 5, 50))
	var step: Vector3 = Vector3(0.4, 0, 0)
	g._tick_pos = g.position
	g._tick_trample(TICK)
	check(deer.health == 1000, "a standing golem tramples nothing")
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	var hit: int = g.trample_damage()
	check(hit > 0 and deer.health == 1000 - hit, "walking, he tramples the deer under him")
	check(beside.health == 1000, "not one beside him")
	check(is_equal_approx(deer.trample_left, Balance.GOLEM_TRAMPLE_INTERVAL) and g._trampled.is_empty(),
		"once per GOLEM_TRAMPLE_INTERVAL, outside his target cap")
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	check(deer.health == 1000 - hit, "not again inside the interval")
	_free(w)


func test_a_golem_stomp_hurts_the_animals_at_his_feet() -> void:
	var w: Dictionary = _world()
	var g: Golem = w.um.spawn_unit(GOLEM_SCENE, 0, Vector3(50, 5, 50)) as Golem
	var deer: Animal = _beast(w, g.position + Vector3(0.5, 0, 0))
	var far: Animal = _beast(w, g.position + Vector3(g.stomp_radius() + 3.0, 0, 0))
	g._land_attack(Golem.ATTACK_STOMP)
	check(deer.health == 1000 - g.attack_damage(Golem.ATTACK_STOMP), "the stomp hurts the deer at his feet")
	check(far.health == 1000, "outside its radius nothing")
	_free(w)


# --- The area queries --------------------------------------------------------------------------

func test_area_queries_cross_buckets_and_skip_the_dead() -> void:
	var w: Dictionary = _world()
	var edge: float = AnimalManager.HARM_CELL * 3.0
	var left: Animal = _beast(w, Vector3(edge - 0.5, 5, 40))
	var right: Animal = _beast(w, Vector3(edge + 0.5, 5, 40))
	var out: Animal = _beast(w, Vector3(edge + 3.0, 5, 40))
	var found: Array[Animal] = w.am.animals_near(Vector3(edge, 5, 40), 1.0)
	check(found.has(left) and found.has(right) and not found.has(out), "a query finds animals across a bucket border")
	w.am.hurt(right, 1000)
	check(not w.am.animals_near(Vector3(edge, 5, 40), 1.0).has(right), "a corpse is not hit any more")
	w.am.tick(TICK)
	check(not w.am.animals_near(Vector3(edge, 5, 40), 1.0).has(right) and w.am.animals_near(Vector3(edge, 5, 40), 1.0).has(left),
		"after a tick (buckets rebuilt) the same")
	check(w.am.damage_in_radius(Vector3(edge, 5, 40), 1.0, 7) == 1 and left.health == 993, "damage_in_radius hits the living")
	_free(w)


func test_a_lift_in_the_air_never_breaks_the_ceiling() -> void:
	var w: Dictionary = _world()
	var deer: Animal = _beast(w, Vector3(40, 5, 40))
	for i in range(6):
		w.am.lift(deer, Vector3(1, 0, 0), 3.0, 8.0)
		for k in range(3):
			w.am.tick(1.0 / 30.0)
	var peak: float = 0.0
	for k in range(120):
		w.am.tick(1.0 / 30.0)
		peak = maxf(peak, deer.lift)
	check(peak <= Balance.LIFT_MAX_HEIGHT + 0.01, "stacked lifts stay under the throw ceiling (%.2f)" % peak)
	check(deer.position.x > 41.0, "the push that no longer fits upward goes sideways")
	_free(w)
