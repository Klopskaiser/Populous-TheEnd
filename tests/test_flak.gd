extends TestBase

## Armbrust-Flak (test unit 2026-12-11): bolt piercing/graze/range/terrain,
## the fireball-style hit reaction slices, magazine, deploy/pack; plus the
## momentum-roll fix (a momentum roll slides out and lies still).

const TICK: float = 0.1
const MAX_TICKS: int = 3000
const FLAK_SCENE: PackedScene = preload("res://scenes/units/crossbow_flak.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const FIRE_RAM_SCENE: PackedScene = preload("res://scenes/units/fire_ram.tscn")
const AIRSHIP_SCENE: PackedScene = preload("res://scenes/units/airship.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe0: Tribe = Tribe.new(0)
	var tribe1: Tribe = Tribe.new(1)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe0, tribe1] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	return {"td": td, "nav": nav, "unit_manager": um, "building_manager": bm,
		"tree_manager": tm, "wood_pile_manager": wpm, "commands": tc,
		"tribe": tribe0, "tribe1": tribe1}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _tick_world(w: Dictionary) -> void:
	w.building_manager.tick(TICK)
	for u in w.unit_manager.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK)
	w.unit_manager.tick(TICK)


func _tough(w: Dictionary, tribe_id: int, at: Vector3) -> Unit:
	var u: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, tribe_id, at)
	u.max_health = 1000
	u.health = 1000
	return u


func _board_crew(w: Dictionary, flak: CrewedVehicle,
		scene: PackedScene = BRAVE_SCENE) -> Brave:
	var brave: Brave = w.unit_manager.spawn_unit(
		scene, flak.tribe_id, flak.position + Vector3(0.0, 0.0, 1.0)) as Brave
	brave.order_crew(flak)
	var ticks: int = 0
	while not brave.siege_boarded and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return brave


## A bolt from the flak's muzzle at (41, 60) straight along +x.
func _bolt(flak: CrossbowFlak) -> FlakBolt:
	var bolt: FlakBolt = FlakBolt.new()
	bolt.setup(flak, Vector3(41.0, 5.0 + FlakBolt.FLY_HEIGHT, 60.0),
		Vector3(50.0, 5.0 + FlakBolt.FLY_HEIGHT, 60.0), Balance.FLAK_BOLT_RANGE)
	return bolt


func _fly(bolt: FlakBolt) -> void:
	for i in range(30):
		if bolt.done:
			break
		bolt.tick(TICK)


func test_reaction_slices() -> void:
	var none: float = Balance.FLAK_BOLT_NO_REACTION_CHANCE
	check(FlakBolt.reaction_for(0.0, false) == FlakBolt.REACT_NONE, "bottom slice: no reaction")
	check(FlakBolt.reaction_for(none + 0.001, false) == FlakBolt.REACT_LIFT, "then the uppercut")
	check(FlakBolt.reaction_for(none + Balance.FLAK_BOLT_LIFT_CHANCE + 0.001, false)
		== FlakBolt.REACT_ROLL, "then the knock-over")
	check(FlakBolt.reaction_for(0.999, false) == FlakBolt.REACT_PUSH, "the rest shoves")
	check(FlakBolt.reaction_for(none + Balance.FLAK_BOLT_LIFT_CHANCE_ROLLING + 0.3, true)
		== FlakBolt.REACT_ROLL, "a rolling target is kept down more often")
	check(Balance.FLAK_BOLT_NO_REACTION_CHANCE + Balance.FLAK_BOLT_LIFT_CHANCE
		+ Balance.FLAK_BOLT_ROLL_CHANCE < 1.0, "a plain shove stays possible")


## Eight enemies in a row: the bolt hits the first six, the rest stay untouched.
func test_bolt_pierces_six() -> void:
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	var row: Array[Unit] = []
	for i in range(8):
		row.append(_tough(w, 1, Vector3(43.0 + i, 0.0, 60.0)))
	var bolt: FlakBolt = _bolt(flak)
	_fly(bolt)
	var hit: int = 0
	for i in range(8):
		if row[i].health == 1000 - FlakBolt.DAMAGE:
			hit += 1
	check(bolt.done and bolt.hits == FlakBolt.MAX_HITS, "the bolt stops after six hits")
	check(hit == 6, "exactly six full hits (got %d)" % hit)
	check(row[6].health == 1000 and row[7].health == 1000, "the units behind stay untouched")
	bolt.free()
	_free_world(w)


## Graze band: 3 HP, no hit counted; farther out nothing.
func test_bolt_grazes_and_misses() -> void:
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	var graze: Unit = _tough(w, 1, Vector3(45.0, 0.0, 60.4))
	var clear: Unit = _tough(w, 1, Vector3(47.0, 0.0, 60.8))
	var bolt: FlakBolt = _bolt(flak)
	_fly(bolt)
	check(graze.health == 1000 - FlakBolt.GRAZE_DAMAGE, "0.4 m off the line: graze damage")
	check(clear.health == 1000, "0.8 m off the line: untouched")
	check(bolt.hits == 0, "grazes do not use up the bolt")
	bolt.free()
	_free_world(w)


## The bolt lands at the range limit; friendly fire hits own units, not the crew.
func test_bolt_range_and_friendly_fire() -> void:
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	var own: Unit = _tough(w, 0, Vector3(44.0, 0.0, 60.0))
	var crew: Unit = _tough(w, 0, Vector3(46.0, 0.0, 60.0))
	crew.siege_engine = flak   # stands for a boarded crew member
	var at_edge: Unit = _tough(w, 1, Vector3(41.0 + CrossbowFlak.FIRE_RANGE - 0.4, 0.0, 60.0))
	var far: Unit = _tough(w, 1, Vector3(41.0 + Balance.FLAK_BOLT_RANGE + 0.6, 0.0, 60.0))
	var bolt: FlakBolt = _bolt(flak)
	_fly(bolt)
	check(bolt.done, "the bolt has landed")
	check(own.health == 1000 - 8,
		"friendly fire: an own unit in the line takes half the hit, rounded up (8 of 15, 2026-12-12)")
	check(crew.health == 1000, "the flak's own crew is spared")
	check(at_edge.health < 1000, "the sinking bolt still hits at the edge of the 14 m range")
	check(far.health == 1000, "nothing beyond the 14 m bolt range is hit")
	bolt.free()
	_free_world(w)


## A cliff between muzzle and target stops the bolt.
func test_bolt_stops_at_a_wall() -> void:
	var w: Dictionary = _make_world()
	for z in range(55, 66):
		for x in range(46, 48):
			w.td.set_vertex_height(x, z, 10.0)
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	var behind: Unit = _tough(w, 1, Vector3(50.0, 0.0, 60.0))
	var bolt: FlakBolt = _bolt(flak)
	_fly(bolt)
	check(bolt.done, "the bolt is stuck in the wall")
	check(behind.health == 1000, "the unit behind the wall is safe")
	bolt.free()
	_free_world(w)


## 30 bolts empty the magazine; the reload takes reload_time(). A pause of
## the same length refills a partly used one.
func test_magazine_and_refill() -> void:
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	for i in range(CrossbowFlak.MAGAZINE):
		flak._fire(Vector3(50, 6, 60))
	check(flak.ammo == 0 and flak.is_reloading(), "empty after 40 bolts, reloading")
	check(CrossbowFlak.MAGAZINE == 20, "magazine of 20 (2026-12-12, before 30)")
	flak._tick_magazine(flak.reload_time() - 0.2)
	check(flak.ammo == 0, "still reloading shortly before the end")
	flak._tick_magazine(0.3)
	check(flak.ammo == CrossbowFlak.MAGAZINE and not flak.is_reloading(), "full again")
	for i in range(5):
		flak._fire(Vector3(50, 6, 60))
	flak._tick_magazine(flak.reload_time() + 0.01)
	check(flak.ammo == CrossbowFlak.MAGAZINE, "a pause refills a partly used magazine")
	_free_world(w)


## Attack: it sets down first (no bolt before the deploy time), then fires; a
## move order packs it up before it rolls.
func test_deploy_fire_and_pack() -> void:
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	_board_crew(w, flak)
	_board_crew(w, flak)
	check(flak.active_crew_count() >= 2, "two crew aboard")
	var enemy: Unit = _tough(w, 1, Vector3(48, 0, 60))
	flak.order_attack(enemy)
	_tick_world(w)
	check(flak.mode == CrossbowFlak.Mode.DEPLOYING, "it sets down to fire")
	for i in range(3):
		_tick_world(w)
	check(flak.ammo == CrossbowFlak.MAGAZINE, "no bolt while still setting down")
	for i in range(12):
		_tick_world(w)
	check(flak.mode == CrossbowFlak.Mode.DEPLOYED, "deployed")
	check(flak.ammo < CrossbowFlak.MAGAZINE, "it fires once set down")
	check(enemy.health < 1000, "the target was hit")
	var at: Vector3 = flak.position
	flak.order_move(Vector3(20, 0, 60))
	for i in range(3):
		_tick_world(w)
	check(flak.mode == CrossbowFlak.Mode.PACKING, "a move order packs it up")
	check(flak.position.distance_to(at) < 0.01, "no driving while packing")
	for i in range(10):
		_tick_world(w)
	check(flak.mode == CrossbowFlak.Mode.PACKED, "packed")
	check(flak.position.x < at.x - 1.0, "then it drives off")
	_free_world(w)


## Bugfix 2026-12-11: a momentum roll slides out and lies still for the rest of
## its minimum time instead of tumbling on at ROLL_SPEED (golem kick 1 s / 4 m/s
## covered 3.1 m with a jerk, now ~1.4 m).
func test_momentum_roll_slides_out_and_lies_still() -> void:
	var w: Dictionary = _make_world()
	var u: Unit = _tough(w, 0, Vector3(60, 0, 60))
	var x0: float = u.position.x
	u.start_roll(Vector3(1, 0, 0), 1.0, 4.0)
	var at_08: float = 0.0
	for i in range(8):
		u.tick(TICK)
	at_08 = u.position.x
	check(u.state == Unit.State.ROLL, "still down at 0.8 s")
	u.tick(TICK)
	check(absf(u.position.x - at_08) < 0.001, "lies still once the momentum is gone")
	for i in range(3):
		u.tick(TICK)
	check(u.state != Unit.State.ROLL, "gets up after the minimum time")
	check(u.position.x - x0 < 1.6, "slid ~1.4 m, not 3 m (got %.2f)" % (u.position.x - x0))
	_free_world(w)


## A plain tumble that gets a boost never drops below ROLL_SPEED (no dip).
func test_boosted_tumble_keeps_roll_speed() -> void:
	var w: Dictionary = _make_world()
	var u: Unit = _tough(w, 0, Vector3(60, 0, 60))
	u.start_roll(Vector3(1, 0, 0), 2.0)
	u.start_roll(Vector3(1, 0, 0), 0.0, 7.5)
	var last: float = u.position.x
	var slowest: float = INF
	for i in range(15):
		u.tick(TICK)
		slowest = minf(slowest, (u.position.x - last) / TICK)
		last = u.position.x
	check(slowest >= Balance.ROLL_SPEED - 0.01, "never slower than ROLL_SPEED (%.2f)" % slowest)
	_free_world(w)


# --- Vehicle targets, aggro, technicians (user spec 2026-12-11) ----------------------

## An attack order on an enemy ground vehicle: catapult and fire ram aim at the
## machine, the flak and foot units take its crew — the flak member after member.
func test_vehicle_attack_order() -> void:
	var w: Dictionary = _make_world()
	var enemy: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, Vector3(52, 0, 60)) as SiegeEngine
	var c1: Brave = _board_crew(w, enemy)
	var c2: Brave = _board_crew(w, enemy)
	for c in [c1, c2]:
		c.max_health = 1000
		c.health = 1000
	check(enemy.auto_attackable(), "the enemy catapult is manned")
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(42, 0, 60)) as CrossbowFlak
	_board_crew(w, flak)
	_board_crew(w, flak)
	var cat: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(42, 0, 54)) as SiegeEngine
	_board_crew(w, cat)
	_board_crew(w, cat)
	var ram: FireRam = w.unit_manager.spawn_unit(
		FIRE_RAM_SCENE, 0, Vector3(42, 0, 66)) as FireRam
	_board_crew(w, ram)
	_board_crew(w, ram)
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(45, 0, 63))
	w.commands.order_attack([flak, cat, ram, warrior] as Array[Unit], enemy)
	check(cat.attack_target == enemy, "the catapult aims at the vehicle")
	check(ram.attack_target == enemy, "the fire ram aims at the vehicle")
	check(flak.attack_target in [c1, c2] and flak._target_ordered,
		"the flak takes a crew member (ordered)")
	check(warrior.attack_target in [c1, c2], "a warrior goes for the crew")
	var first: Unit = flak.attack_target
	var other: Unit = c2 if first == c1 else c1
	first.take_damage(99999)
	_tick_world(w)
	check(flak.attack_target == other and flak._target_ordered,
		"after the first crew member the flak takes the next one")
	_free_world(w)


## Airships are out of reach for the fire ram and the flak (hull and deck crew).
func test_ram_and_flak_ignore_airships() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = w.unit_manager.spawn_unit(
		AIRSHIP_SCENE, 1, Vector3(50, 0, 60)) as Airship
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(42, 0, 60)) as CrossbowFlak
	_board_crew(w, flak)
	_board_crew(w, flak)
	var ram: FireRam = w.unit_manager.spawn_unit(
		FIRE_RAM_SCENE, 0, Vector3(42, 0, 66)) as FireRam
	_board_crew(w, ram)
	flak.order_attack(ship)
	ram.order_attack(ship)
	check(flak.attack_target == null, "the flak refuses an airship")
	check(ram.attack_target == null, "the fire ram refuses an airship")
	var deck: Unit = _tough(w, 1, Vector3(50, 0, 60))
	deck.siege_engine = ship
	deck.siege_boarded = true
	if deck.rides_airborne():
		flak.order_attack(deck)
		ram.order_attack(deck)
		check(flak.attack_target == null and ram.attack_target == null,
			"nor do they take its deck crew")
	_free_world(w)


## Auto targets: units within 16 m (beyond the 13 m range) before buildings;
## with no unit around a building within 16 m.
func test_aggro_units_before_buildings() -> void:
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	_board_crew(w, flak)
	_board_crew(w, flak)
	check(is_equal_approx(flak.aggro_radius(), 16.0), "aggro radius 16")
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1, Vector2i(53, 59), 0, true)
	check(flak._nearest_enemy_unit(flak.aggro_radius()) == null, "no enemy unit yet")
	flak._target_search_timer = 0.0
	check(flak._auto_acquire(0.1) and flak.attack_building == hut,
		"no unit around: the building within 16 m is attacked")
	# A warrior (a brave would walk into its own hut).
	var u: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(55, 0, 63))
	u.max_health = 1000
	u.health = 1000
	check(flak.reach_dist_to(u) > CrossbowFlak.FIRE_RANGE, "the unit stands beyond 13 m")
	for i in range(10):
		_tick_world(w)
	check(flak.attack_target == u, "a unit within aggro takes priority over the building")
	_free_world(w)


## An ORDERED building is shot at even with an enemy unit inside aggro — the
## counterpart to test_aggro_units_before_buildings (user bug 2026-12-11).
func test_ordered_building_is_not_dropped_for_units_in_range() -> void:
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	_board_crew(w, flak)
	_board_crew(w, flak)
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1, Vector2i(53, 59), 0, true)
	var u: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(55, 0, 63))
	u.max_health = 1000
	u.health = 1000
	flak.order_attack_building(hut)
	var hp0: int = hut.health
	var switched: bool = false
	var ticks: int = 0
	while hut.health == hp0 and ticks < 600:
		_tick_world(w)
		switched = switched or flak.attack_target == u
		ticks += 1
	check(not switched, "the flak never swaps the ordered building for the warrior")
	check(flak.attack_building == hut, "the ordered building stays the focus")
	check(hut.health < hp0, "the ordered hut takes bolt damage")
	_free_world(w)


## The first technician gives the fire ram's bonuses (speed, resistances); every
## further one -20 % reload and +15 % fire rate.
func test_technician_bonuses() -> void:
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	var t1: Brave = _board_crew(w, flak, TECHNICIAN_SCENE)
	for i in range(20):
		_tick_world(w)
	check(flak.technician_crew_count() == 1, "one technician aboard")
	check(flak.speed > Balance.FLAK_SPEED * 1.01, "the first technician makes it faster")
	check(t1.has_buff(Unit.BUFF_FIRE_RESIST) and t1.has_buff(Unit.BUFF_PANIC_RESIST),
		"the technician is fire and panic resistant")
	check(is_equal_approx(flak.reload_time(),
		Balance.FLAK_RELOAD_TIME * CrossbowFlak.crew_reload_factor(1)),
		"one technician (alone aboard): only the crew factor")
	check(is_equal_approx(flak.shot_interval(), CrossbowFlak.SHOT_INTERVAL),
		"one technician: normal fire rate")
	_board_crew(w, flak, TECHNICIAN_SCENE)
	_board_crew(w, flak, TECHNICIAN_SCENE)
	check(flak.technician_crew_count() == 3, "three technicians aboard")
	check(is_equal_approx(flak.reload_time(),
		Balance.FLAK_RELOAD_TIME * CrossbowFlak.crew_reload_factor(3) * 0.6),
		"two more: reload -40 % on top of the crew factor")
	check(is_equal_approx(flak.shot_interval(), CrossbowFlak.SHOT_INTERVAL / 1.3),
		"two more: fire rate +30 %")
	check(is_equal_approx(flak.deploy_time(), Balance.FLAK_DEPLOY_TIME),
		"deploy time stays")
	_free_world(w)


## Gliding (user spec 2026-12-11): a small bump no longer lifts the bolt over
## the heads in the dip behind it — it sinks back to chest height and hits.
func test_bolt_glides_into_a_dip() -> void:
	var w: Dictionary = _make_world()
	for z in range(55, 66):
		w.td.set_vertex_height(44, z, 5.6)
		for x in range(46, 49):
			w.td.set_vertex_height(x, z, 4.0)
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	var low: Unit = _tough(w, 1, Vector3(47.0, 0.0, 60.0))
	low.position.y = w.td.get_height(47.0, 60.0)
	var bolt: FlakBolt = _bolt(flak)
	_fly(bolt)
	check(low.health == 1000 - FlakBolt.DAMAGE, "the unit in the dip behind the bump is hit")
	check(FlakBolt.line_reaches(w.td, w.nav, Vector3(41.0, 5.9, 60.0),
		Vector3(50.0, 5.9, 60.0)), "bump and dip do not block the line of fire")
	bolt.free()
	_free_world(w)


## Building (user spec 2026-12-11): the bolt flies on half the building's cut —
## units right at the wall are hit, units behind the building stay safe; an
## enemy building takes the building damage once.
func test_bolt_passes_half_a_building() -> void:
	var w: Dictionary = _make_world()
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1, Vector2i(53, 59), 0, true)
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	var at_wall: Unit = _tough(w, 1, Vector3(52.9, 0.0, 60.0))
	var in_door: Unit = _tough(w, 1, Vector3(53.6, 0.0, 60.0))
	var hp0: int = hut.health
	var bolt: FlakBolt = _bolt(flak)
	_fly(bolt)
	check(bolt.done and bolt._travel < 53.0 - 41.0 + 2.6,
		"the bolt sticks half way into the 4 m hut (flew %.2f m)" % bolt._travel)
	check(at_wall.health == 1000 - FlakBolt.DAMAGE, "the unit right at the wall is hit")
	check(in_door.health == 1000 - FlakBolt.DAMAGE, "the unit at the door is hit")
	check(hut.health == hp0 - FlakBolt.BUILDING_DAMAGE, "the enemy hut takes the damage once")
	var cell_far: Vector2i = Vector2i(58, 60)
	check(not FlakBolt.line_reaches(w.td, w.nav, Vector3(41.0, 5.9, 60.0),
		w.nav.cell_to_world(cell_far)), "a unit behind the hut is out of the line of fire")
	check(FlakBolt.line_reaches(w.td, w.nav, Vector3(41.0, 5.9, 60.0),
		hut.center_world(), hut), "the hut itself is in the line of fire")
	bolt.free()
	_free_world(w)


## Line of fire (user spec 2026-12-11): behind a wall the flak does not fire
## into the cliff, it drives round until it has a clear line, then shoots.
func test_flak_moves_instead_of_firing_into_a_wall() -> void:
	var w: Dictionary = _make_world()
	# 3 m: a wall for the bolt, but low enough that the chassis driving round its
	# end stays below CrewedVehicle.BREAK_HEIGHT_SPAN.
	for z in range(55, 66):
		for x in range(46, 48):
			w.td.set_vertex_height(x, z, 8.0)
	w.nav.update_region(Rect2i(40, 50, 20, 20))
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	_board_crew(w, flak)
	_board_crew(w, flak)
	var enemy: Unit = _tough(w, 1, Vector3(51, 0, 60))
	var start: Vector3 = flak.position
	flak.order_attack(enemy)
	for i in range(15):
		_tick_world(w)
	check(flak.ammo == CrossbowFlak.MAGAZINE, "no bolt into the wall")
	check(flak.position.distance_to(start) > 0.5, "it moves up instead")
	var ticks: int = 0
	while enemy.health == 1000 and ticks < 600:
		_tick_world(w)
		ticks += 1
	check(enemy.health < 1000, "round the wall it hits the target (%d ticks)" % ticks)
	_free_world(w)


## Reload by crew (user spec 2026-12-11 evening): twice as long with 2, linear
## down to FLAK_RELOAD_TIME with 4; the fire rate does not change.
func test_reload_scales_with_crew() -> void:
	check(is_equal_approx(CrossbowFlak.crew_reload_factor(2), 2.0), "2 crew: double")
	check(is_equal_approx(CrossbowFlak.crew_reload_factor(3), 1.5), "3 crew: 1.5x")
	check(is_equal_approx(CrossbowFlak.crew_reload_factor(4), 1.0), "4 crew: normal")
	check(is_equal_approx(CrossbowFlak.crew_reload_factor(1), 2.0), "fewer than 2 count as 2")
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	_board_crew(w, flak)
	_board_crew(w, flak)
	var two_reload: float = flak.reload_time()
	var two_rate: float = flak.shot_interval()
	_board_crew(w, flak)
	_board_crew(w, flak)
	check(flak.active_crew_count() == 4, "four aboard")
	check(is_equal_approx(two_reload, 2.0 * Balance.FLAK_RELOAD_TIME), "2 crew: 8 s")
	check(is_equal_approx(flak.reload_time(), Balance.FLAK_RELOAD_TIME), "4 crew: 4 s")
	check(is_equal_approx(flak.shot_interval(), two_rate), "the fire rate is the same")
	check(Balance.FLAK_SPEED < Balance.BRAVE_SPEED, "slower than a brave")
	_free_world(w)


## Close-in (user spec 2026-12-11 evening): standing, it fires up to 14 m without
## moving; driving up to a target it sets down only at 12 m.
func test_close_in_to_12_when_driving() -> void:
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	_board_crew(w, flak)
	_board_crew(w, flak)
	var near: Unit = _tough(w, 1, Vector3(40.0 + 13.5, 0.0, 60.0))
	var start: Vector3 = flak.position
	var ticks: int = 0
	while flak.ammo == CrossbowFlak.MAGAZINE and ticks < 200:
		_tick_world(w)
		ticks += 1
	check(flak.ammo < CrossbowFlak.MAGAZINE, "standing, it fires at 13.5 m")
	check(flak.position.distance_to(start) < 0.2, "without driving up first")
	for i in range(6):
		_tick_world(w)   # the bolt is in flight for ~0.34 s
	check(near.health < 1000, "and hits")
	_free_world(w)

	w = _make_world()
	flak = w.unit_manager.spawn_unit(FLAK_SCENE, 0, Vector3(40, 0, 60)) as CrossbowFlak
	_board_crew(w, flak)
	_board_crew(w, flak)
	var far: Unit = _tough(w, 1, Vector3(40.0 + 18.0, 0.0, 60.0))
	flak.order_attack(far)
	ticks = 0
	while flak.mode == CrossbowFlak.Mode.PACKED and ticks < 400:
		_tick_world(w)
		ticks += 1
	var d: float = flak.reach_dist_to(far)
	check(flak.mode == CrossbowFlak.Mode.DEPLOYING, "it sets down after the drive")
	check(d <= CrossbowFlak.CLOSE_IN_RANGE + 0.3 and d > CrossbowFlak.CLOSE_IN_RANGE - 1.5,
		"driving up it closes in to 12 m (%.2f m)" % d)
	_free_world(w)


# --- Model (tools/fahrzeuge/bolzenwerfer_bauen.py, FlakRig) ------------------------------

## The built model carries every node the game moves, and the crank geometry the
## rig reads from its rest pose is the cocked crossbow: the slider stands at the
## rear dead centre, runs to the front one and back within one turn.
func test_flak_model_carries_the_cocking_mechanism() -> void:
	var model: Node3D = AssetLibrary.instantiate_model("models/units/crossbow_flak.glb")
	if model == null:
		return   # no model file: the placeholder is shown (see CrossbowFlak._create_model)
	var rig: FlakRig = FlakRig.new()
	check(rig.setup(model), "the model has cocking wheel, rod, slider, limbs and strings")
	check(rig.anchors.size() == 3, "two support legs and the rear spade")
	check(rig.bolt != null and rig.magazine != null and rig.magazine_bolts != null,
		"bolt, magazine and bolt stack")
	check(rig.pulley != null and rig.belt != null and rig.flywheel != null
		and rig.piston != null and rig.chimney != null, "the steam engine's parts")
	check(model.find_children("Wheel*", "Node3D", true, false).size() == 4,
		"exactly four road wheels match \"Wheel*\" (cocking wheel and flywheel do not)")
	check(model.find_child("Flag", true, false) is MeshInstance3D, "the pennant takes the tribe colour")
	check(is_equal_approx(rig.slider_z(0.0), rig._z_rear) and is_equal_approx(rig.slider_z(1.0), rig._z_rear),
		"phase 0 and 1 are the rest pose")
	var lo: float = INF
	var hi: float = -INF
	for i in range(201):
		var z: float = rig.slider_z(float(i) / 200.0)
		lo = minf(lo, z)
		hi = maxf(hi, z)
	check(absf(lo - rig._z_rear) < 0.0005, "the rest pose is the rear dead centre (cocked)")
	check(absf(hi - rig._z_front) < 0.0005 and absf(rig.slider_z(rig._phase_front) - rig._z_front) < 0.0005,
		"the slider reaches the front dead centre at _phase_front")
	check(rig._z_front - rig._z_rear > 0.3, "a draw of more than 30 cm")
	check(absf(rig._nock_rest.x) < 0.001 and rig._nock_rest.z < rig._z_rear,
		"both string halves meet in the middle, behind the slider pin")
	# The string: cocked at rest, free right after the shot, caught at the front
	# dead centre and drawn back with the slider.
	check(is_equal_approx(rig.draw_at(1.0, 5.0), 1.0), "cocked at rest")
	check(is_equal_approx(rig.draw_at(0.2, 0.08), 0.0), "relaxed while the slider runs forward")
	check(rig.draw_at(rig._phase_front, 0.2) < 0.001, "caught at the front dead centre")
	var half: float = rig.draw_at((rig._phase_front + 1.0) * 0.5, 0.3)
	check(half > 0.2 and half < 0.8, "half drawn on the way back")
	# Posing it moves the parts and returns exactly to the rest pose.
	var rest_slider: Vector3 = rig.slider.position
	var rest_string: Transform3D = rig.strings[0].transform
	rig.pose_cycle(rig._phase_front, 0.2, true)
	check(absf(rig.slider.position.z - rig._z_front) < 0.0005, "posed at the front dead centre")
	check(not rig.bolt.visible, "no bolt in the groove before it is cocked")
	rig.pose_cycle(1.0, 0.4, true)
	check(rig.slider.position.is_equal_approx(rest_slider), "back in the rest pose")
	check(rig.strings[0].transform.is_equal_approx(rest_string), "the string is back where the model has it")
	check(rig.bolt.visible, "the next bolt lies in the groove")
	model.free()


func test_flak_reload_swings_the_magazine_up_and_fills_it() -> void:
	check(FlakRig.reload_tilt(0.0) == 0.0 and FlakRig.reload_tilt(1.0) == 0.0, "closed before and after")
	check(FlakRig.reload_tilt(0.5) == 1.0, "up in the middle of the reload")
	check(FlakRig.reload_tilt(0.07) > 0.0 and FlakRig.reload_tilt(0.07) < 1.0, "swinging up")
	check(FlakRig.reload_fill(0.1) == 0.0, "empty when it swings up")
	check(FlakRig.reload_fill(0.85) == 1.0, "full before it swings down")
	check(FlakRig.reload_fill(0.5) > FlakRig.reload_fill(0.3), "filling in between")


## Nutzervorgabe 2026-12-11: zerstört explodiert der Bolzenwerfer sofort wie die
## Feuerramme (kein Abbrennen) — derselbe Todesschaden im selben Feld
## (Balance.FIRERAM_DEATH_BLAST_*: 2 vor, 4 hinter der Mitte, 3 breit).
func test_flak_explodes_on_destruction_like_the_fire_ram() -> void:
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(60, 0, 60)) as CrossbowFlak
	flak._heading = Vector3(0, 0, 1)
	var p: Vector3 = flak.position
	var front_in: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, p + Vector3(0, 0, 1.5))
	var back_in: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, p + Vector3(0, 0, -3.5))
	var friend_in: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, p + Vector3(1.2, 0, 0.5))
	var side_out: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, p + Vector3(2.0, 0, 0.5))
	var front_out: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, p + Vector3(0, 0, 2.5))
	check(flak.explodes_on_destruction(), "the flak is an exploding vehicle")
	check(flak.wreck_style() == VehicleWreck.BLAST, "its wreck is blown apart")
	check(CrossbowFlak.BLAST_DAMAGE == FireRam.BLAST_DAMAGE
			and CrossbowFlak.BLAST_DAMAGE == Balance.FIRERAM_DEATH_BLAST_DAMAGE,
		"the flak's blast damage is the fire ram's")
	flak.ignite(p)
	check(flak.state == Unit.State.DEAD, "one fire hit destroys it at once")
	check(not flak.is_burning(), "it does not burn down first")
	check(front_in.health == front_in.max_health - Balance.FIRERAM_DEATH_BLAST_DAMAGE,
		"unit 1.5 m ahead took the fire ram's blast damage")
	check(front_in.state == Unit.State.THROWN, "... and was thrown into an arc")
	check(back_in.health == back_in.max_health - Balance.FIRERAM_DEATH_BLAST_DAMAGE,
		"unit 3.5 m behind took the blast damage")
	check(friend_in.health == friend_in.max_health - Balance.FIRERAM_DEATH_BLAST_DAMAGE,
		"own unit inside the field is hit too (friendly fire)")
	check(side_out.health == side_out.max_health and front_out.health == front_out.max_health,
		"units outside the field stay unhurt")
	# A catapult still burns for a while before it breaks apart.
	var cat: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(80, 0, 80)) as SiegeEngine
	cat.ignite(cat.position)
	check(cat.state != Unit.State.DEAD and cat.is_burning(),
		"the catapult burns instead (no explosion)")
	# Drowning stays blast-free like the ram's.
	var flak2: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 80)) as CrossbowFlak
	var bystander: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, flak2.position + Vector3(0, 0, 1.0))
	flak2.drown()
	check(flak2.state == Unit.State.DEAD, "the flak drowned")
	check(bystander.health == bystander.max_health
			and bystander.state != Unit.State.THROWN,
		"drowning triggers no blast")
	_free_world(w)


## User spec 2026-12-12: projectiles of catapult and crossbow flak deal own units half,
## rounded up; enemies take the full value.
func test_friendly_projectile_damage_is_halved_and_rounded_up() -> void:
	check(Unit.projectile_damage(15, true) == 8, "a bolt hit on an own unit: 8 of 15")
	check(Unit.projectile_damage(5, true) == 3, "a graze on an own unit: 3 of 5")
	check(Unit.projectile_damage(30, true) == 15, "the catapult shock on an own unit: 15 of 30")
	check(Unit.projectile_damage(15, false) == 15, "an enemy takes the full hit")


## A bolt along the cell centres z = 60.5 (trees stand on cell centres).
func _tree_bolt(flak: CrossbowFlak) -> FlakBolt:
	var bolt: FlakBolt = FlakBolt.new()
	bolt.setup(flak, Vector3(41.0, 5.0 + FlakBolt.FLY_HEIGHT, 60.5),
		Vector3(50.0, 5.0 + FlakBolt.FLY_HEIGHT, 60.5), Balance.FLAK_BOLT_RANGE)
	return bolt


## User spec 2026-12-12: a full hit costs a tree one growth stage (no wood);
## on its last stage it is felled. Every struck tree counts as a hit, the bolt
## flies on; a tree beside the line is spared.
func test_bolt_cuts_trees_down_a_stage() -> void:
	var w: Dictionary = _make_world()
	var tm: TreeManager = w.tree_manager
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60.5)) as CrossbowFlak
	var big: TreeResource = tm.spawn_tree(Vector2i(44, 60), 4)
	var small: TreeResource = tm.spawn_tree(Vector2i(46, 60), 1)
	var sapling: TreeResource = tm.spawn_tree(Vector2i(48, 60), 0)
	var beside: TreeResource = tm.spawn_tree(Vector2i(50, 61), 4)
	var behind: Unit = _tough(w, 1, Vector3(52.5, 0.0, 60.5))
	var bolt: FlakBolt = _tree_bolt(flak)
	_fly(bolt)
	check(is_instance_valid(big) and big.stage == 3 and big.wood_yield() == 3,
		"a big tree loses one stage (4 -> 3)")
	check(not tm.has_tree_at(Vector2i(46, 60)), "a tree on its last stage is felled")
	check(not tm.has_tree_at(Vector2i(48, 60)), "a sapling in the line is felled too")
	check(is_instance_valid(beside) and beside.stage == 4, "a tree 1 m beside the line is spared")
	check(bolt.hits == 4, "three trees and the unit behind count as hits (got %d)" % bolt.hits)
	check(behind.health == 1000 - FlakBolt.DAMAGE, "the bolt flies on through the trees")
	check(w.wood_pile_manager.total_wood() == 0, "a struck tree yields no wood (no pile)")
	check(small == null or not is_instance_valid(small) or small.felled_flag,
		"the felled tree is gone")
	check(sapling == null or not is_instance_valid(sapling) or sapling.felled_flag,
		"the felled sapling is gone")
	bolt.free()
	_free_world(w)


## Trees and units share the six hits of a bolt, in flight order.
func test_trees_count_toward_six_hits() -> void:
	var w: Dictionary = _make_world()
	var tm: TreeManager = w.tree_manager
	var flak: CrossbowFlak = w.unit_manager.spawn_unit(
		FLAK_SCENE, 0, Vector3(40, 0, 60.5)) as CrossbowFlak
	var trees: Array[TreeResource] = []
	for x in [43, 45, 47]:
		trees.append(tm.spawn_tree(Vector2i(x, 60), 4))
	var row: Array[Unit] = []
	for x in [44.5, 46.5, 48.5, 49.5]:
		row.append(_tough(w, 1, Vector3(x, 0.0, 60.5)))
	var bolt: FlakBolt = _tree_bolt(flak)
	_fly(bolt)
	check(bolt.done and bolt.hits == FlakBolt.MAX_HITS, "the bolt stops after six hits")
	for tree in trees:
		check(tree.stage == 3, "every tree in front was struck once")
	for i in range(3):
		check(row[i].health == 1000 - FlakBolt.DAMAGE, "unit %d between the trees is hit" % i)
	check(row[3].health == 1000, "the unit behind the sixth hit stays untouched")
	bolt.free()
	_free_world(w)


## User spec 2026-12-12: smaller collision distances for the ground vehicles.
func test_small_vehicles_have_smaller_collision_distance() -> void:
	var flak: CrossbowFlak = CrossbowFlak.new()
	var ram: FireRam = FireRam.new()
	var cat: SiegeEngine = SiegeEngine.new()
	check(is_equal_approx(flak.vehicle_separation, 2.0), "crossbow flak: 2 m")
	check(is_equal_approx(ram.vehicle_separation, 2.5), "fire ram: 2.5 m")
	check(is_equal_approx(cat.vehicle_separation, 2.8), "catapult: 2.8 m")
	flak.free()
	ram.free()
	cat.free()
