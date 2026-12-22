extends TestBase

## Building blocks of campaign I.2 (user spec 2026-12-22) on a flat bare world: the cage
## with prisoners (PrisonCage), the armoury (Armoury, BuildingManager.hand_over) and a
## catapult nobody else can take (CrewedVehicle.bound_to_tribe).

const TICK: float = 0.1
const PLAYER: int = 0
const ENEMY: int = 1

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const CAGE_SCENE: PackedScene = preload("res://scenes/buildings/prison_cage.tscn")
const ARMOURY_SCENE: PackedScene = preload("res://scenes/buildings/armoury.tscn")


func _make_world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(PLAYER), Tribe.new(ENEMY)]
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, null, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um)
	for tribe in tribes:
		tribe.set_spells(Spell.create_player_set())
	return {"td": td, "nav": nav, "tribes": tribes, "um": um, "bm": bm, "tc": tc, "wpm": wpm}


func _free_world(w: Dictionary) -> void:
	w.tc.free()
	w.bm.free()
	w.um.free()
	w.wpm.free()


func _sim(w: Dictionary, seconds: float) -> void:
	for i in range(int(ceil(seconds / TICK))):
		w.um.tick_units(TICK)
		w.um.tick(TICK)
		w.bm.tick(TICK)


func _spawn(w: Dictionary, scene: PackedScene, tribe_id: int, at: Vector2) -> Unit:
	return w.um.spawn_unit(scene, tribe_id, Vector3(at.x, 5.0, at.y))


func _cage(w: Dictionary, cell: Vector2i, count: int = 6) -> PrisonCage:
	var cage: PrisonCage = w.bm.place(CAGE_SCENE, w.tribes[ENEMY], cell, 0, true)
	cage.imprison(BRAVE_SCENE, count, PLAYER)
	return cage


## A fireball bolt of `tribe_id` straight at `target` until it is gone.
func _fireball(w: Dictionary, tribe_id: int, from: Vector3, target: Vector3) -> void:
	var bolt: FireballBolt = FireballBolt.new()
	bolt.setup(tribe_id, from, target, null, w.um, w.td, 1.5)
	w.um.register_projectile(bolt)
	for i in range(100):
		w.um.tick(TICK)
		if not is_instance_valid(bolt) or bolt.done:
			return


# --- The cage -----------------------------------------------------------------------------

func test_iron_holds() -> void:
	var w: Dictionary = _make_world()
	var cage: PrisonCage = _cage(w, Vector2i(40, 40))
	check(cage.prisoners_left() == 6, "six sit inside")
	check(w.tribes[PLAYER].units.is_empty(), "prisoners are no units yet")
	check(not cage.is_attackable(), "nobody storms it")
	cage.take_damage(9999)
	check(MissionDirector.stands(cage) and not cage.is_open, "damage does nothing to it")
	_free_world(w)


func test_enemy_fire_opens_it_and_spares_the_prisoners() -> void:
	var w: Dictionary = _make_world()
	var cage: PrisonCage = _cage(w, Vector2i(40, 40))
	var middle: Vector3 = cage.center_world()
	var guard: Unit = _spawn(w, WARRIOR_SCENE, ENEMY, Vector2(middle.x + 2.4, middle.z))
	var guard_hp: int = guard.health
	var seen: Array = []
	cage.opened.connect(func(c: PrisonCage, freed: Array[Unit]) -> void: seen.append([c, freed]))
	_fireball(w, PLAYER, middle + Vector3(0.0, 0.0, 9.0), middle)
	check(seen.size() == 1 and seen[0][0] == cage, "it reports once that it burst")
	var freed: Array[Unit] = seen[0][1] if not seen.is_empty() else ([] as Array[Unit])
	check(freed.size() == 6, "all six are out")
	check(cage.prisoners_left() == 0, "nobody is left inside")
	check(not MissionDirector.stands(cage), "the cage no longer stands")
	check(w.tribes[PLAYER].units.size() == 6, "they belong to the player now")
	for u in freed:
		check(u.health == u.max_health and u.state != Unit.State.THROWN, "unharmed by the blast")
		check(u.tribe_id == PLAYER and u.in_world, "a follower in the world")
	check(guard.health < guard_hp, "the guard beside it takes the blast")
	_free_world(w)


func test_own_fire_does_not_open_it() -> void:
	var w: Dictionary = _make_world()
	var cage: PrisonCage = _cage(w, Vector2i(40, 40))
	_fireball(w, ENEMY, cage.center_world() + Vector3(0.0, 0.0, 9.0), cage.center_world())
	check(not cage.is_open, "the jailers' fire leaves it shut")
	_fireball(w, PLAYER, cage.center_world() + Vector3(0.0, 0.0, 14.0),
		cage.center_world() + Vector3(0.0, 0.0, 7.0))
	check(not cage.is_open, "a ball that lands well beside it does nothing")
	_free_world(w)


func test_the_spell_stays_on_the_cage() -> void:
	var w: Dictionary = _make_world()
	var cage: PrisonCage = _cage(w, Vector2i(40, 40))
	var middle: Vector3 = cage.center_world()
	var guard: Unit = _spawn(w, WARRIOR_SCENE, ENEMY, Vector2(middle.x + 1.7, middle.z))
	var wolf: Unit = _spawn(w, SHAMAN_SCENE, PLAYER, Vector2(middle.x, middle.z + 9.0))
	var ctx: SpellContext = SpellContext.new()
	ctx.unit_manager = w.um
	ctx.terrain_data = w.td
	var spell: Spell = w.tribes[PLAYER].get_spell(&"fireball")
	check(wolf != null and spell.execute(w.tribes[PLAYER], middle, ctx), "the fireball flies")
	var bolt: FireballBolt = w.um.projectiles[w.um.projectiles.size() - 1] as FireballBolt
	check(bolt != null and bolt.chase_target == null, "aimed at the cage it chases nobody")
	for i in range(40):
		w.um.tick(TICK)
	check(cage.is_open, "and bursts it")
	check(spell.execute(w.tribes[PLAYER], guard.position, ctx), "a second one at the guard")
	bolt = w.um.projectiles[w.um.projectiles.size() - 1] as FireballBolt
	check(bolt != null and bolt.chase_target == guard, "at a person it chases as ever")
	_free_world(w)


func test_the_freed_come_to_the_shaman() -> void:
	var w: Dictionary = _make_world()
	var wolf: Unit = _spawn(w, SHAMAN_SCENE, PLAYER, Vector2(41.5, 55.0))
	var cage: PrisonCage = _cage(w, Vector2i(40, 40), 3)
	# The reachable ground was just worked out, with the cage still on it.
	w.nav.island_at(Vector2i(10, 10))
	check(w.nav.island_at(Vector2i(41, 41)) < 0, "the cage stands on blocked ground")
	cage.break_open()
	_sim(w, 6.0)
	check(w.tribes[PLAYER].units.size() == 4, "three freed and she")
	for u in w.tribes[PLAYER].units:
		if u != wolf:
			check(MissionDirector.flat_distance(u.position, wolf.position) < 6.0, "at her side")
	_free_world(w)


# --- The armoury ------------------------------------------------------------------------------

func test_armoury_changes_hands_and_runs_out() -> void:
	var w: Dictionary = _make_world()
	var armoury: Armoury = w.bm.place(ARMOURY_SCENE, w.tribes[ENEMY], Vector2i(40, 40), 0, true)
	check(not armoury.is_attackable(), "nobody tears it down")
	var braves: Array[Unit] = []
	for i in range(5):
		braves.append(_spawn(w, BRAVE_SCENE, PLAYER, Vector2(40.0 + i, 52.0)))
	w.tc.order_train(armoury, braves)
	check(armoury.incoming.is_empty(), "as long as it is the enemy's, nobody of ours is armed")
	w.bm.hand_over(armoury, w.tribes[PLAYER])
	check(armoury.tribe_id == PLAYER and armoury.tribe == w.tribes[PLAYER], "it is the player's now")
	check(armoury in w.tribes[PLAYER].buildings and not (armoury in w.tribes[ENEMY].buildings),
		"in the player's list and in no other")
	armoury.stock = 3
	w.tc.order_train(armoury, braves)
	check(armoury.incoming.size() == 3, "only as many line up as there are swords")
	_sim(w, 40.0)
	var warriors: int = 0
	for u in w.tribes[PLAYER].units:
		if u.unit_kind() == &"warrior":
			warriors += 1
	check(warriors == 3, "three braves got their swords (%d)" % warriors)
	check(armoury.stock == 0 and not armoury.has_queue_room(), "the racks are empty")
	check(w.tribes[PLAYER].units.size() == 5, "nobody got lost on the way")
	_free_world(w)


# --- The bound catapult ---------------------------------------------------------------------

func test_bound_catapult_burns_with_and_without_crew() -> void:
	for crewed in [true, false]:
		var w: Dictionary = _make_world()
		var siege: CrewedVehicle = _spawn(w, SIEGE_SCENE, ENEMY, Vector2(45.0, 45.0)) as CrewedVehicle
		siege.bound_to_tribe = true
		if crewed:
			for i in range(2):
				var u: Unit = _spawn(w, BRAVE_SCENE, ENEMY, Vector2(46.0, 46.0))
				u.order_crew(siege)
				siege.on_crew_boarded(u)
			check(siege.boarded_count() == 2, "two serve it")
		check(not siege.capturable_by(PLAYER), "the player cannot man it")
		check(not siege.destroys_when_uncrewed(), "it does not fall apart by itself")
		_fireball(w, PLAYER, siege.position + Vector3(0.0, 0.0, 9.0), siege.position)
		_sim(w, 6.0)
		check(not MissionDirector.is_alive(siege), "one fireball burns it down (crew %s)" % crewed)
		_free_world(w)
