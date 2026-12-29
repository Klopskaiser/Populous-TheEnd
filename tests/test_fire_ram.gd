extends TestBase

## Headless tests for the fire ram (Feuerramme) and its workshop: production
## (11-wood building, 4 wood / 40 worker-seconds per ram, independent per-tribe
## cap), the scorch burn (no contact damage), the forward flame rectangle
## (no minimum range, friendly fire, vehicle ignition, building stage per full
## burst, tree ignition), the crew's ranged-distraction immunity and the
## shared vehicle destruction/capture rules.

const TICK: float = 0.1
const MAX_TICKS: int = 3000

const RAM_WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/fire_ram_workshop.tscn")
const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const FIRE_RAM_SCENE: PackedScene = preload("res://scenes/units/fire_ram.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")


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
	return {
		"td": td, "nav": nav, "tribe": tribe0, "tribe1": tribe1,
		"unit_manager": um, "building_manager": bm,
		"tree_manager": tm, "wood_pile_manager": wpm, "commands": tc,
	}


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


func _spawn_ram(w: Dictionary, tribe_id: int, pos: Vector3) -> FireRam:
	return w.unit_manager.spawn_unit(FIRE_RAM_SCENE, tribe_id, pos) as FireRam


## Spawns a brave and boards it onto the vehicle (ticking until it serves).
func _board_crew(w: Dictionary, engine, tribe_id: int = 0) -> Brave:
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, tribe_id, engine.position + Vector3(1.0, 0.0, 0.0)) as Brave
	brave.order_crew(engine)
	var ticks: int = 0
	while not brave.siege_boarded and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return brave


func _house_worker(w: Dictionary, ws: Workshop) -> Brave:
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, ws.entrance_world() + Vector3(1.0, 0.0, 1.0)) as Brave
	brave.order_workshop(ws)
	var ticks: int = 0
	while not brave.workshop_inside and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return brave


# --- Workshop ---------------------------------------------------------------------

func test_fire_ram_workshop_produces_a_ram() -> void:
	var w: Dictionary = _make_world()
	var ws: FireRamWorkshop = w.building_manager.place(
		RAM_WORKSHOP_SCENE, w.tribe, Vector2i(60, 60), 0, true) as FireRamWorkshop
	check(ws != null, "fire-ram workshop placed")
	check(ws.wood_cost == Balance.FIRERAM_WORKSHOP_WOOD_COST,
		"die Rammenwerkstatt uebernimmt FIRERAM_WORKSHOP_WOOD_COST (%d) aus Balance"
			% Balance.FIRERAM_WORKSHOP_WOOD_COST)
	check(ws.footprint == Balance.FIRERAM_WORKSHOP_FOOTPRINT
			and ws.footprint == Vector2i(3, 6),
		"3x6 footprint (schmale Front, tiefe Halle), got %s" % str(ws.footprint))
	# Nicht-quadratisch: gedreht muss der Grundriss mitdrehen (BuildingManager).
	var turned: FireRamWorkshop = w.building_manager.place(
		RAM_WORKSHOP_SCENE, w.tribe, Vector2i(40, 40), 1, true) as FireRamWorkshop
	check(turned.footprint == Vector2i(6, 3),
		"nach Osten gedreht wird daraus 6x3, got %s" % str(turned.footprint))
	check(ws.worker_slots() == 3, "3 worker slots")
	check(ws.display_name() == "Feuerrammenwerkstatt", "display name")
	_house_worker(w, ws)
	w.wood_pile_manager.deposit(ws.delivery_point(), FireRamWorkshop.RAM_WOOD)
	var stock_before: int = ws.stock_wood()
	var ticks: int = 0
	while not ws.production_active and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(ws.production_active, "production started")
	check(stock_before - ws.stock_wood() == FireRamWorkshop.RAM_WOOD,
		"starting consumed exactly %d wood" % FireRamWorkshop.RAM_WOOD)
	ticks = 0
	var rams: int = 0
	while rams == 0 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
		rams = w.tribe._owned_unit_kind_count(&"fireram")
	check(rams == 1, "one fire ram rolled out")
	# 1 housed worker: 40 worker-seconds = ~400 ticks (+ walk-in slack).
	check(ticks <= int(FireRamWorkshop.WORK_PER_RAM / TICK) + 200,
		"finished in roughly 40 worker-seconds with one worker")
	_free_world(w)


func test_caps_are_independent_per_vehicle_type() -> void:
	var w: Dictionary = _make_world()
	var ram_ws: FireRamWorkshop = w.building_manager.place(
		RAM_WORKSHOP_SCENE, w.tribe, Vector2i(60, 60), 0, true) as FireRamWorkshop
	var cat_ws: Workshop = w.building_manager.place(
		WORKSHOP_SCENE, w.tribe, Vector2i(80, 80), 0, true) as Workshop
	w.wood_pile_manager.deposit(ram_ws.delivery_point(), 10)
	w.wood_pile_manager.deposit(cat_ws.delivery_point(), 10)
	w.tribe.max_fire_rams = 1
	# Crewed: unmanned vehicles do not count toward the caps (user spec 2026-12-21).
	_board_crew(w, _spawn_ram(w, 0, Vector3(40, 0, 40)))
	check(w.tribe.owned_fire_ram_count() == 1, "one own ram exists")
	check(w.tribe.owned_catapult_count() == 0, "rams never count as catapults")
	check(not ram_ws.can_start_production(), "ram cap blocks the ram workshop")
	check(cat_ws.can_start_production(), "the catapult workshop is unaffected")
	_board_crew(w, w.unit_manager.spawn_unit(SIEGE_SCENE, 0, Vector3(44, 0, 40)))
	check(w.tribe.owned_catapult_count() == 1, "catapults keep their own count")
	check(w.tribe.owned_fire_ram_count() == 1, "catapults never count as rams")
	_free_world(w)


## Regression (user bug): a lightly damaged workshop that STILL holds its
## production stock at the entrance could not be repaired — the repair worker
## detached before the workshop banked that stock into the repair buffer, so it
## deadlocked (right-click "did nothing"). The worker must now stay and repair.
func test_damaged_workshop_repairs_with_entrance_stock() -> void:
	var w: Dictionary = _make_world()
	var ws: FireRamWorkshop = w.building_manager.place(
		RAM_WORKSHOP_SCENE, w.tribe, Vector2i(60, 60), 0, true) as FireRamWorkshop
	check(ws.is_usable(), "pre-built workshop is usable")
	# The production stock sits at the entrance (>= the floored repair cost).
	w.wood_pile_manager.deposit(ws.delivery_point(), FireRamWorkshop.RAM_WOOD)
	# Stage-1 damage (30% HP): unusable, ~floor(0.30 * 11) = 3 wood to repair.
	ws.apply_destruction_stages(1)
	check(not ws.is_usable() and ws.destruction_stage() >= 1,
		"stage-1 damage makes it unusable")
	var hp_before: int = ws.health
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, ws.entrance_world() + Vector3(1.5, 0.0, 1.5)) as Brave
	brave.order_repair(ws)
	check(brave.job == ws, "the brave took the repair job")
	var ticks: int = 0
	while ws.health < ws.max_health and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(ws.health > hp_before, "the damaged workshop is actually repaired (no deadlock)")
	check(ws.health == ws.max_health, "repair completes back to full HP")
	check(ws.is_usable(), "the repaired workshop is usable again")
	_free_world(w)


# --- Scorch (burn without contact damage) -------------------------------------------

func test_scorch_burns_without_contact_damage() -> void:
	var w: Dictionary = _make_world()
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(40, 0, 40))
	check(not brave.is_burning(), "starts unburnt")
	brave.scorch(Vector3(38, 0, 40))
	check(brave.is_burning(), "scorch sets the unit alight")
	check(brave.health == brave.max_health,
		"NO immediate contact damage (unlike lava ignite)")
	for i in range(20):
		_tick_world(w)
	check(brave.health < brave.max_health, "the burn ticks damage over time")
	_free_world(w)


# --- Flame rectangle ------------------------------------------------------------------

## Ram at (60,60) with heading +z; boards one brave (drives AND fires).
func _armed_ram(w: Dictionary) -> FireRam:
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board_crew(w, ram)
	return ram


func test_flame_rectangle_hits_and_misses() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	var pos: Vector3 = ram.position
	# In front (heading starts +z): inside range 5, no minimum range.
	var near_front: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, pos + Vector3(0, 0, 2.2))
	var behind: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, pos + Vector3(0, 0, -3.0))
	var friend: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, pos + Vector3(0.5, 0, 3.0))
	ram.order_attack(near_front)
	var ticks: int = 0
	while not near_front.is_burning() and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(near_front.is_burning(), "enemy at 2.2 m in front burns")
	check(friend.is_burning(), "own unit in the cone burns too (friendly fire)")
	check(not behind.is_burning(), "the unit BEHIND the ram never burns")
	check(near_front.health == near_front.max_health
			or near_front.health > near_front.max_health - 25,
		"no big instant hit — damage is the burn itself")
	_free_world(w)


## User spec 2026-11-21: every burst deals FIRERAM_BURST_DAMAGE (5) flat to every unit it hits —
## ONCE per burst and unit, even if it leaves the jet and comes back; only the next burst
## deals it again. The burn comes on top as before.
func test_each_burst_deals_its_flat_damage_once_per_unit() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)   # heading +z
	var p: Vector3 = ram.position
	var foe: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, p + Vector3(0, 0, 3.0))
	var full: int = foe.health
	ram._reload = 0.0
	ram._burn_point(foe.position, TICK, false, 3.0)
	check(ram._flame_time > 0.0, "the burst opens")
	ram._apply_flames()
	check(foe.health == full - Balance.FIRERAM_BURST_DAMAGE,
		"the burst deals %d flat (%d -> %d)" % [Balance.FIRERAM_BURST_DAMAGE, full, foe.health])
	check(foe.is_burning(), "and sets it alight as before")
	ram._apply_flames()
	check(foe.health == full - Balance.FIRERAM_BURST_DAMAGE, "the next check of the SAME burst adds nothing")
	foe.position = p + Vector3(0, 0, 20.0)   # out of the jet ...
	foe._sync_soa_pos()
	w.unit_manager.tick(0.0)
	ram._apply_flames()
	foe.position = p + Vector3(0, 0, 3.0)    # ... and back in
	foe._sync_soa_pos()
	w.unit_manager.tick(0.0)
	ram._apply_flames()
	check(foe.health == full - Balance.FIRERAM_BURST_DAMAGE, "re-entering the jet adds nothing either")
	# The burst ends, the next one opens: it deals its damage again.
	ram._flame_time = 0.0
	ram._reload = 0.0
	ram._burn_point(foe.position, TICK, false, 3.0)
	ram._apply_flames()
	check(foe.health == full - 2 * Balance.FIRERAM_BURST_DAMAGE, "the next burst hits again (%d)" % foe.health)
	_free_world(w)


## The flame cone fans out 2 -> 3 wide: a unit at a side offset that is OUTSIDE
## the cone near the nozzle is INSIDE it near the far end.
func test_flame_cone_widens_toward_the_far_end() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)   # heading +z
	var p: Vector3 = ram.position
	# Target straight ahead, close enough that the ram stops and fires (no roll).
	var target_pos: Vector3 = p + Vector3(0, 0, 2.0)
	var target: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, target_pos)
	# Same side offset (1.3 m) at two ranges: near the nozzle (narrow, ~1.07 m
	# half-width) it is outside; near the far end (wide, ~1.45 m) it is inside.
	var near_pos: Vector3 = p + Vector3(1.3, 0, 1.9)
	var far_pos: Vector3 = p + Vector3(1.3, 0, 5.7)
	var near_side: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, near_pos)
	var far_side: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, far_pos)
	ram.order_attack(target)
	var ticks: int = 0
	while not far_side.is_burning() and ticks < MAX_TICKS:
		target.position = target_pos
		target._sync_soa_pos()
		near_side.position = near_pos
		near_side._sync_soa_pos()
		far_side.position = far_pos
		far_side._sync_soa_pos()
		_tick_world(w)
		ticks += 1
	check(far_side.is_burning(),
		"a unit at side 1.3 m near the far end is caught (cone widened to 3)")
	check(not near_side.is_burning(),
		"the same side offset near the nozzle is NOT caught (cone still 2 wide)")
	_free_world(w)


func test_flames_ignite_enemy_ground_vehicles() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	var foe: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, ram.position + Vector3(0, 0, 3.0)) as SiegeEngine
	_board_crew(w, foe, 1)   # served: a neutral vehicle could not be ordered (2026-09-06)
	ram.order_attack(foe)
	var ticks: int = 0
	while not foe.is_burning() and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(foe.is_burning(), "an enemy catapult in the cone catches fire")
	while foe.state != Unit.State.DEAD and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(foe.state == Unit.State.DEAD, "the burning wreck is destroyed")
	_free_world(w)


func test_full_burst_stages_a_building_once() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	# Enemy hut with its near edge ~3 m in front of the nozzle.
	var cell: Vector2i = w.nav.world_to_cell(ram.position + Vector3(0, 0, 6.0))
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1, cell, 0, true)
	check(hut != null, "enemy hut placed in front of the ram")
	ram.order_attack_building(hut)
	# Run until the first full burst has been delivered (flame 1 s + checks).
	var ticks: int = 0
	while hut.destruction_stage() < 1 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(hut.destruction_stage() == 1,
		"one full flame burst = exactly one destruction stage (grace-window rule)")
	# Immediately after the first stage no second stage may exist yet — the
	# reload gap (1.5 s at full crew, 3 s at 1) must not leak extra stages.
	for i in range(5):
		_tick_world(w)
	check(hut.destruction_stage() == 1, "no second stage during the reload")
	_free_world(w)


func test_flames_ignite_trees() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	var tree_cell: Vector2i = w.nav.world_to_cell(ram.position + Vector3(0, 0, 3.0))
	var tree = w.tree_manager.spawn_tree(tree_cell, 2)
	check(tree != null and not tree.is_burning(), "tree starts unburnt")
	var victim: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0.4, 0, 3.0))
	ram.order_attack(victim)
	var ticks: int = 0
	while not tree.is_burning() and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(tree.is_burning(), "a tree in the flame cone catches fire")
	_free_world(w)


func test_minimum_range_holds_fire_point_blank() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	# An enemy INSIDE the 1 m minimum range stands behind the nozzle — the ram
	# holds its fire against it instead of wasting bursts.
	var hugger: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0, 0, 0.5))
	ram.order_attack(hugger)
	for i in range(40):
		# Pin the hugger point-blank: its melee brawl with the ram's crew would
		# otherwise shove it randomly past the 1 m minimum, where the ram
		# legitimately opens fire (flaky) — INSIDE the minimum is the contract.
		hugger.position = ram.position + Vector3(0, 0, 0.5)
		hugger._sync_soa_pos()
		_tick_world(w)
	check(not hugger.is_burning(),
		"a unit inside the 1 m minimum range is never burnt")
	check(ram._flame_time <= 0.0, "no burst was started against it")
	_free_world(w)


# --- Crew distraction immunity --------------------------------------------------------

func test_ram_crew_ignores_ranged_harassment() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var crew: Brave = _board_crew(w, ram)
	# Ranged pressure from 6 m: the crew must NOT counter-attack.
	var shooter: Unit = w.unit_manager.spawn_unit(
		FIREWARRIOR_SCENE, 1, ram.position + Vector3(-6.0, 0, 0))
	crew._maybe_retaliate(shooter)
	check(crew.state == Unit.State.CREW,
		"ram crew ignores ranged harassment (stays at its post)")
	check(crew.attack_target == null, "no counter-target was locked")
	# Direct melee pressure: the crew defends itself.
	var brawler: Unit = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 1, crew.position + Vector3(0.8, 0, 0))
	crew._maybe_retaliate(brawler)
	check(crew.attack_target == brawler, "direct melee IS retaliated")
	_free_world(w)


## Der eigentliche Schaden des alten Verhaltens: wer dem Schuetzen nachlaeuft,
## reisst die Leine und ist die Crew LOS. Diese Zusicherung faellt, sobald
## jemand crew_defends_melee_only wieder auf false setzt.
func test_ranged_harassment_never_costs_the_catapult_its_crew() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	for i in range(3):
		_board_crew(w, engine)
	var before: int = engine.active_crew_count()
	check(before == 3, "three men serve the catapult")
	# A firewarrior 8 m away really shoots at the crew for a while.
	var shooter: Unit = w.unit_manager.spawn_unit(
		FIREWARRIOR_SCENE, 1, engine.position + Vector3(-8.0, 0, 0))
	shooter.order_attack(engine.crew[0])
	# Not active_crew_count(): a fireball may knock a man into a short roll
	# (State.ROLL) — he stays crew and is back at his post afterwards.
	var men: Array = engine.crew.duplicate()
	var chased: bool = false
	for i in range(400):
		_tick_world(w)
		for m in men:
			if is_instance_valid(m) and m.state != Unit.State.DEAD \
					and (m.attack_target == shooter or m.state == Unit.State.ATTACK):
				chased = true
	check(not chased, "nobody left the catapult to chase the shooter")
	var lost: int = 0
	for m in men:
		if is_instance_valid(m) and m.state != Unit.State.DEAD and not engine.crew.has(m):
			lost += 1
	check(lost == 0, "no living man dropped out of the crew (%d did)" % lost)
	_free_world(w)


# --- Cooldown & movement gates ----------------------------------------------------------

func test_flame_cooldown_scales_with_crew() -> void:
	check(is_inf(FireRam.flame_cooldown_for_crew(0)), "0 crew cannot fire")
	check_near(FireRam.flame_cooldown_for_crew(1), 3.0, "1 crew reloads slowly")
	check_near(FireRam.flame_cooldown_for_crew(4), 1.4, "full crew reloads fastest")
	check(FireRam.flame_cooldown_for_crew(2) < 3.0, "more crew -> faster")


func test_one_crew_moves_and_fires() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	ram.order_move(w.nav.cell_to_world(Vector2i(70, 60)))
	check(ram.state != Unit.State.MOVE, "an unmanned ram never moves")
	_board_crew(w, ram)
	ram.order_move(w.nav.cell_to_world(Vector2i(70, 60)))
	check(ram.state == Unit.State.MOVE, "ONE crew member drives the ram")
	# ... and the same single member fires (covered by the flame tests above,
	# which run with exactly one boarded brave).
	_free_world(w)


## Anti-twitch (Spieltest 3): the ram fires ON THE MOVE — a runner that keeps
## its distance near the range edge is pursued and burnt without the ram
## stopping at the 5 m border first.
func test_ram_fires_while_rolling_after_a_runner() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	var runner: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0, 0, 4.5))
	ram.order_attack(runner)
	var start_z: float = ram.position.z
	var burst_started: bool = false
	for i in range(60):
		# Pin the runner 4.5 m ahead (inside the band, beyond the 4 m hold point) —
		# a stop-and-go ram would stand still instead of closing in.
		runner.position = ram.position + Vector3(0, 0, 4.5)
		runner._sync_soa_pos()
		_tick_world(w)
		burst_started = burst_started or ram._flame_time > 0.0
	check(burst_started, "the burst starts while the chase is still rolling")
	check(ram.position.z > start_z + 1.0,
		"the ram kept rolling after the runner while firing")
	check(runner.is_burning(), "the fleeing runner was scorched on the move")
	_free_world(w)


## Anti-twitch (Spieltest 3): a foe already inside the flame range always
## takes over — the ram does not chase an ordered runner past an enemy
## standing right in front of the nozzle.
func test_ram_prefers_in_range_target_over_chase() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	var runner: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0, 0, 9.0))
	var near: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0, 0, 3.0))
	ram.order_attack(runner)   # ordered chase target beyond FIRE_RANGE
	for i in range(30):
		runner.position = ram.position + Vector3(0, 0, 9.0)
		runner._sync_soa_pos()
		near.position = ram.position + Vector3(0, 0, 3.0)
		near._sync_soa_pos()
		_tick_world(w)
		if ram.attack_target == near:
			break
	check(ram.attack_target == near,
		"the ram swaps the out-of-range order for the enemy already in range")
	check(not ram._target_ordered, "the swapped target is a normal auto target")
	_free_world(w)


## Target priority (user request): an ordered target that has crept INSIDE the
## minimum range (unhittable) is swapped for any shootable enemy in the flame
## band — the ram must not sit and hold fire while a reachable foe stands there.
func test_ram_swaps_too_close_ordered_target_for_band_enemy() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	# Ordered target hugging the nozzle (inside 1 m), a second enemy in the band.
	var close_enemy: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0, 0, 0.6))
	close_enemy.max_health = 100000
	close_enemy.health = 100000
	var band_enemy: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0, 0, 3.0))
	var band_pos: Vector3 = band_enemy.position
	ram.order_attack(close_enemy)
	check(ram._target_ordered, "starts on the ordered close target")
	var swapped: bool = false
	for i in range(60):
		close_enemy.position = ram.position + Vector3(0, 0, 0.6)   # pin inside min
		close_enemy._sync_soa_pos()
		band_enemy.position = band_pos
		band_enemy._sync_soa_pos()
		_tick_world(w)
		if ram.attack_target == band_enemy:
			swapped = true
		if band_enemy.is_burning():
			break
	check(swapped, "the ram swaps the too-close ordered target for the band enemy")
	check(not ram._target_ordered, "the swapped-in band enemy is a normal auto target")
	check(band_enemy.is_burning(), "the shootable band enemy is actually burnt")
	_free_world(w)


## Target priority (user request): a single scorch is already lethal, so an AUTO
## ram must NOT keep chasing an already-BURNING target while a FRESH (unlit) enemy
## is available — it spreads the fire instead of aggressively pursuing the one it
## already lit.
func test_ram_hands_off_a_burning_target_for_a_fresh_one() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	# The current AUTO target is already burning and sits beyond fire range (the
	# ram would otherwise chase it up to RAM_AGGRO).
	var burning: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0, 0, 7.0))
	burning.scorch(burning.position)
	check(burning.is_burning(), "the current target is burning")
	# A fresh (unlit) enemy comfortably within aggro.
	var fresh: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0, 0, 4.0))
	ram._begin_attack(burning)   # auto target (not ordered)
	check(ram.attack_target == burning and not ram._target_ordered,
		"auto-engaged the burning target")
	ram._target_search_timer = 0.0   # force a scan on the next _burn_unit
	ram._burn_unit(burning, TICK)
	check(ram.attack_target == fresh,
		"the ram hands the burning target off to the fresh enemy")
	check(not fresh.is_burning(), "the handed-off target is still fresh")
	_free_world(w)


## Stand-off (user request): the ram fires from comfortably within range
## (~FIRE_RANGE * HOLD_RANGE_FRAC = 4 m) instead of nosing right up to the enemy.
func test_ram_holds_at_standoff_range() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)   # cell (60,60), heading +z
	# A stationary enemy just outside fire range, pinned in the world.
	var foe_pos: Vector3 = ram.position + Vector3(0, 0, 6.0)
	var foe: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, foe_pos)
	foe.max_health = 100000
	foe.health = 100000
	ram.order_attack(foe)
	for _i in range(200):
		foe.position = foe_pos
		foe._sync_soa_pos()
		_tick_world(w)
	var dist: float = ram._flat_dist(ram.position, foe.position)
	var standoff: float = FireRam.FIRE_RANGE * FireRam.HOLD_RANGE_FRAC
	check(dist <= standoff + 0.4, "the ram closed to about the stand-off range (%.1f m)" % dist)
	check(dist >= standoff - 0.7,
		"the ram did NOT nose right up to the enemy (%.1f m, stand-off %.1f)" % [dist, standoff])
	check(foe.is_burning(), "the ram burned the foe from stand-off range")
	_free_world(w)


## Retreat (user request): with a threat inside the minimum range and NO other
## target to shoot, the ram drives backwards to reopen the firing distance and
## opens fire again the instant the minimum range is clear.
func test_ram_reverses_from_point_blank_then_fires() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	# A single enemy hugging the nozzle (inside 1 m), pinned in the WORLD so the
	# ram genuinely opens the gap by reversing (not by the enemy moving).
	var foe_pos: Vector3 = ram.position + Vector3(0, 0, 0.7)
	var foe: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, foe_pos)
	foe.max_health = 100000
	foe.health = 100000
	var start_z: float = ram.position.z
	ram.order_attack(foe)
	for i in range(80):
		foe.position = foe_pos
		foe._sync_soa_pos()
		_tick_world(w)
		if foe.is_burning():
			break
	check(ram.position.z < start_z - 0.1,
		"the ram reversed away from the point-blank threat")
	check(foe.is_burning(),
		"once the minimum range cleared, the ram opened fire again")
	_free_world(w)


## Regression (Spieltest 4): if the crew is pacified/converted away exactly as
## a burst ends, active_crew_count() is 0 and the reload must NOT latch to INF —
## otherwise the re-crewed ram could move but never fire again (user bug).
func test_ram_fires_again_after_crew_converted() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	var old_crew = ram.crew[0]
	var preacher: Unit = w.unit_manager.spawn_unit(
		PREACHER_SCENE, 1, ram.position + Vector3(0, 0, 6.0))
	# Force a burst to end on the very tick the sole crew sits down (pacified).
	ram._flame_time = 0.05
	old_crew.begin_conversion(preacher, 5.0)
	check(ram.active_crew_count() == 0, "the pacified crew no longer counts as active")
	ram.tick(0.1)   # burst ends here with zero active crew
	check(is_finite(ram._reload), "the reload never latches to INF (root of the bug)")
	# The old crew is converted away; a fresh brave re-mans the ram.
	old_crew.leave_crew()
	_board_crew(w, ram)
	var enemy: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0, 0, 3.0))
	ram.order_attack(enemy)
	var fired: bool = false
	for i in range(80):
		enemy.position = ram.position + Vector3(0, 0, 3.0)
		enemy._sync_soa_pos()
		_tick_world(w)
		fired = fired or ram._flame_time > 0.0
	check(fired, "the re-crewed ram can fire again")
	_free_world(w)


# --- Destruction & capture (shared vehicle rules) ---------------------------------------

func test_ram_burns_down_and_is_capturable() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	# Unmanned ram: an enemy brave boards it -> ownership switches.
	var raider: Brave = _board_crew(w, ram, 1)
	check(ram.tribe_id == 1, "boarding an unmanned ram takes it over")
	check(raider.siege_boarded, "the raider serves the captured ram")
	# Fire resistance: the ram has FIRE_LIVES lives. Anonymous (null-source)
	# ignites each count as one hit; only the FIRE_LIVES-th burns it down.
	ram.ignite(ram.position)
	check(ram.is_burning(), "fire sets the wooden ram alight")
	check(ram.state != Unit.State.DEAD, "one fire hit does not destroy the ram (3 lives)")
	for _i in range(FireRam.FIRE_LIVES - 2):
		ram.ignite(ram.position)
	check(ram.state != Unit.State.DEAD, "still alive one hit short of lethal")
	ram.ignite(ram.position)   # the lethal hit
	check(ram.state == Unit.State.DEAD, "the FIRE_LIVES-th fire hit burns it down")
	check(raider.state != Unit.State.DEAD, "the crew survives and is released")
	check(raider.siege_engine == null, "crew membership was cleared")
	_free_world(w)


func test_ram_throttles_repeated_hits_from_one_source() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board_crew(w, ram)
	# One source (identified by instance) can only cost ONE life however often it
	# touches the ram — until it counts as a fresh attack.
	var src: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, ram.position + Vector3(4, 0, 0))
	for _i in range(5):
		ram.ignite(ram.position, src)
	check(ram._fire_hits == 1, "repeated contact from the same source is one hit")
	# A different source adds a second hit.
	var src2: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, ram.position + Vector3(5, 0, 0))
	ram.ignite(ram.position, src2)
	check(ram._fire_hits == 2, "a different source costs another life")
	check(ram.state != Unit.State.DEAD, "two hits are not lethal (3 lives)")
	_free_world(w)


func test_ram_fire_source_counts_once_per_burst() -> void:
	var w: Dictionary = _make_world()
	var target: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board_crew(w, target)
	# An attacking ram is keyed per burst: repeated contact within one burst is
	# one hit, a new burst (bumped _burst_seq) is a fresh hit.
	var attacker: FireRam = _spawn_ram(w, 1, w.nav.cell_to_world(Vector2i(70, 70)))
	target.ignite(target.position, attacker)
	target.ignite(target.position, attacker)
	check(target._fire_hits == 1, "same burst from one ram is a single hit")
	attacker._burst_seq += 1   # next flame burst
	target.ignite(target.position, attacker)
	check(target._fire_hits == 2, "a fresh burst from the same ram hits again")
	_free_world(w)


func test_ram_regenerates_a_life_while_crewed() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board_crew(w, ram)
	ram.ignite(ram.position)
	# Ignite source spawned OUTSIDE the ram's aggro radius: the source only needs
	# to be a valid enemy for the hit's attribution key, and this test isolates
	# the time-based regen. If it sat in aggro the (correctly pursuing) ram would
	# engage it, its crew would leave for direct-melee retaliation and
	# active_crew_count() -> 0 would stall regen — unrelated to what we assert.
	ram.ignite(ram.position, w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(40, 0, 0)))
	check(ram._fire_hits == 2, "took two fire hits")
	# Crewed: heals one life after LIFE_REGEN_TIME (even without combat pause).
	var elapsed: float = 0.0
	while ram._fire_hits > 1 and elapsed < FireRam.LIFE_REGEN_TIME + 5.0:
		_tick_world(w)
		elapsed += TICK
	check(ram._fire_hits == 1, "a crewed ram regenerated one life after ~30 s")
	_free_world(w)


func test_ram_does_not_regenerate_without_crew() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	ram.ignite(ram.position)   # unmanned
	check(ram._fire_hits == 1, "took a fire hit")
	for _i in range(int((FireRam.LIFE_REGEN_TIME + 5.0) / TICK)):
		_tick_world(w)
	check(ram._fire_hits == 1, "an uncrewed ram does not heal")
	_free_world(w)


## Auto-aggro (user request): an unmanned enemy GROUND vehicle is harmless and
## capturable and NEUTRAL (2026-09-06) — the armed ram's auto-acquisition ignores
## it, and since the neutral rule so does an explicit order. Once the enemy
## mans it, the order is accepted.
func test_armed_ram_ignores_neutral_vehicle_even_when_ordered() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	var foe: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, ram.position + Vector3(0, 0, 5.0)) as SiegeEngine
	for i in range(30):
		_tick_world(w)
	check(ram.attack_target == null and ram.state != Unit.State.ATTACK,
		"the unmanned enemy catapult is never auto-acquired")
	check(not foe.is_burning(), "no flames were opened on it")
	ram.order_attack(foe)
	check(ram.attack_target == null, "an explicit order on a neutral vehicle is refused")
	var foe_crew: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, foe.position + Vector3(1.0, 0.0, 0.0)) as Brave
	foe_crew.order_crew(foe)
	var ticks: int = 0
	while not foe_crew.siege_boarded and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(not foe.is_neutral(), "the enemy catapult is served now")
	ram.order_attack(foe)
	check(ram.attack_target == foe, "a served enemy vehicle can be ordered as target")
	_free_world(w)


# --- Death blast --------------------------------------------------------------------

## Burns the ram down with FIRE_LIVES anonymous (null-source) ignites — each
## counts once, the last one triggers _destroy_vehicle and the death blast.
func _burn_down(ram: FireRam) -> void:
	for _i in range(FireRam.FIRE_LIVES):
		ram.ignite(ram.position)


func test_death_blast_hits_field_units_and_throws_them() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var p: Vector3 = ram.position   # heading +z: field = 2 ahead / 4 behind, 3 wide
	var front_in: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, p + Vector3(0, 0, 1.5))
	var back_in: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, p + Vector3(0, 0, -3.5))
	var side_in: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, p + Vector3(1.2, 0, 0.5))
	var friend_in: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, p + Vector3(0.5, 0, -1.0))
	var side_out: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, p + Vector3(2.0, 0, 0.5))
	var front_out: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, p + Vector3(0, 0, 2.5))
	var back_out: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, p + Vector3(0, 0, -4.5))
	_burn_down(ram)
	check(ram.state == Unit.State.DEAD, "the ram burnt down")
	check(front_in.health == front_in.max_health - FireRam.BLAST_DAMAGE,
		"unit 1.5 m ahead took the blast damage")
	check(front_in.state == Unit.State.THROWN, "... and was thrown into an arc")
	check(back_in.health == back_in.max_health - FireRam.BLAST_DAMAGE,
		"unit 3.5 m behind took the blast damage (4-deep tail)")
	check(back_in.state == Unit.State.THROWN, "... and was thrown into an arc")
	check(side_in.health == side_in.max_health - FireRam.BLAST_DAMAGE,
		"unit 1.2 m to the side took the blast damage (3 wide)")
	check(friend_in.health == friend_in.max_health - FireRam.BLAST_DAMAGE,
		"own unit inside the field is hit too (friendly fire)")
	check(side_out.health == side_out.max_health,
		"unit 2.0 m to the side stays unhurt (field is 3 wide)")
	check(front_out.health == front_out.max_health,
		"unit 2.5 m ahead stays unhurt (field reaches 2 ahead)")
	check(back_out.health == back_out.max_health,
		"unit 4.5 m behind stays unhurt (field reaches 4 behind)")
	_free_world(w)


func test_death_blast_stages_buildings_and_ignites_vehicles() -> void:
	var w: Dictionary = _make_world()
	# Own hut with its footprint reaching into the 3-deep tail (placed BEFORE the
	# ram so the ram's nav-block disc cannot veto the placement).
	var hut: Building = w.building_manager.place(
		HUT_SCENE, w.tribe, Vector2i(60, 55), 0, true)
	check(hut != null, "hut placed behind the ram's spot")
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var foe: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, ram.position + Vector3(0, 0, 1.5)) as SiegeEngine
	_burn_down(ram)
	check(ram.state == Unit.State.DEAD, "the ram burnt down")
	check(hut.destruction_stage() == 1,
		"a building in the field takes exactly one destruction stage")
	check(foe.is_burning(), "a vehicle in the field catches fire (one fire hit)")
	check(foe.state != Unit.State.DEAD, "the vehicle is staged, not levelled")
	_free_world(w)


func test_death_blast_only_on_ground_destruction() -> void:
	var w: Dictionary = _make_world()
	# Drowning (flooded terrain): the wreck goes under without a blast.
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var bystander: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0, 0, 1.5))
	ram.drown()
	check(ram.state == Unit.State.DEAD, "the ram drowned")
	check(bystander.health == bystander.max_health
			and bystander.state != Unit.State.THROWN,
		"drowning triggers no death blast")
	# Tornado tip: torn into wood, no blast either.
	var ram2: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(80, 80)))
	var bystander2: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram2.position + Vector3(0, 0, 1.5))
	ram2.burst_into_wood()
	check(ram2.state == Unit.State.DEAD, "the tornado tore the ram apart")
	check(bystander2.health == bystander2.max_health
			and bystander2.state != Unit.State.THROWN,
		"the tornado tip triggers no death blast")
	_free_world(w)


## Nutzerreport 2026-08-05: explodiert die Ramme MITTEN im Feuerstoss, blieb der
## Feuerstrahl in der Luft haengen und verschwand erst mit der Leiche. Ursache:
## tick() ueberspringt den ganzen Flammenblock bei State.DEAD — also auch das
## _show_flame_cone(false), das einen Stoss beendet.
func test_death_ends_the_flame_burst_at_once() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	var victim: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0, 0, 3.0))
	ram.order_attack(victim)
	var started: bool = false
	for i in range(120):
		victim.position = ram.position + Vector3(0, 0, 3.0)
		victim._sync_soa_pos()
		_tick_world(w)
		if ram._flame_time > 0.0:
			started = true
			break
	check(started, "a burst is running")

	# The ram bursts apart mid-burst.
	ram._destroy_vehicle(true)
	check(ram.state == Unit.State.DEAD, "the ram is dead")
	check(ram._flame_time <= 0.0, "the burst ended with it (no flame left hanging)")

	# And the dead ram cannot burn anyone any more.
	var hp_before: int = victim.health
	for i in range(40):
		victim.position = ram.position + Vector3(0, 0, 3.0)
		victim._sync_soa_pos()
		_tick_world(w)
	check(victim.health == hp_before,
		"a destroyed ram deals no further flame damage (%d -> %d)"
			% [hp_before, victim.health])
	_free_world(w)


## An ORDERED building is burnt even with an enemy unit inside the ram's aggro
## (user bug 2026-12-11: the ram turned on the units around the building).
func test_ordered_building_is_not_dropped_for_units_in_range() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	var cell: Vector2i = w.nav.world_to_cell(ram.position + Vector3(0, 0, 6.0))
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1, cell, 0, true)
	# Beside the ram: inside its 12 m aggro, outside the warrior's 8 m melee aggro.
	var foe: Unit = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 1, ram.position + Vector3(-10.5, 0, 0))
	foe.max_health = 1000
	foe.health = 1000
	check(ram._nearest_enemy_unit(FireRam.RAM_AGGRO) == foe, "the warrior is within ram aggro")
	ram.order_attack_building(hut)
	var switched: bool = false
	var ticks: int = 0
	while hut.destruction_stage() < 1 and ticks < 600:
		_tick_world(w)
		switched = switched or ram.attack_target == foe
		ticks += 1
	check(not switched, "the ram never swaps the ordered building for the warrior")
	check(hut.destruction_stage() >= 1, "the ordered hut burns")
	_free_world(w)


## User spec 2026-12-12: an own unit in the jet takes no flat burst damage, only the burn.
func test_own_units_take_no_flat_burst_damage_only_the_burn() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)   # heading +z, tribe 0
	var p: Vector3 = ram.position
	var foe: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, p + Vector3(-0.6, 0, 3.0))
	var friend: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, p + Vector3(0.6, 0, 3.0))
	var foe_full: int = foe.health
	var friend_full: int = friend.health
	ram._reload = 0.0
	ram._burn_point(foe.position, TICK, false, 3.0)
	ram._apply_flames()
	check(foe.health == foe_full - Balance.FIRERAM_BURST_DAMAGE, "the enemy takes the flat 5")
	check(friend.health == friend_full, "the own warrior takes no flat damage (%d)" % friend.health)
	check(friend.is_burning(), "but he burns like before")
	_free_world(w)


# --- Thorns (user spec 2026-12-24) -------------------------------------------------------

func _tick_with_trees(w: Dictionary) -> void:
	_tick_world(w)
	w.tree_manager.tick(TICK)


## Bush cells of a hedge across the ram's way: `deep` rows, 13 bushes wide.
func _plant_hedge(w: Dictionary, type: TreeResource.TreeType, deep: int) -> void:
	for row in range(deep):
		for i in range(-6, 7):
			w.tree_manager.spawn_tree(Vector2i(60 + i * 2, 70 + row * 2), 2, type)


## A right-click on magic thorns: the ram drives up, burns the bush and the ones around it and
## stops there; the breach goes through a ring three bushes deep, a vehicle fits through.
func test_ram_burns_a_breach_through_magic_thorns() -> void:
	var w: Dictionary = _make_world()
	_plant_hedge(w, TreeResource.TreeType.MAGIC_THORN, 3)
	var tm: TreeManager = w.tree_manager
	var count: int = tm.trees.size()
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 55)))
	for i in range(3):
		_board_crew(w, ram)
	var bush: TreeResource = tm.tree_at(Vector2i(60, 72))
	var centre: Vector3 = bush.position
	check(w.commands.order_chop([ram] as Array[Unit], bush) == 1, "the ram takes the order")
	check(ram.burns_thorns() and ram.state == Unit.State.ATTACK, "and goes to work")
	var ticks: int = 0
	while ram.state == Unit.State.ATTACK and ticks < MAX_TICKS:
		_tick_with_trees(w)
		ticks += 1
	for i in range(30):
		_tick_with_trees(w)
	check(ram.state == Unit.State.IDLE and not ram.burns_thorns(), "the ram is done after %.0f s" % (ticks * TICK))
	check(ticks * TICK < 120.0, "within two minutes (%.0f s)" % (ticks * TICK))
	check(tm.thorns_near(centre, Balance.FIRERAM_THORN_CLEAR_RADIUS, centre).is_empty(), "the patch is clear")
	check(tm.trees.size() > count / 3, "the hedge beside it stands (%d of %d)" % [tm.trees.size(), count])
	check(not w.nav.find_vehicle_path(ram.position, w.nav.cell_to_world(Vector2i(60, 72))).is_empty()
		and w.nav.is_cell_vehicle_walkable(Vector2i(60, 72)), "a vehicle fits through the breach")
	_free_world(w)


## Normal thorns take one burst; a new order ends the burning; without a crew no order.
func test_ram_thorn_order_on_normal_thorns_and_its_end() -> void:
	var w: Dictionary = _make_world()
	var tm: TreeManager = w.tree_manager
	var bush: TreeResource = tm.spawn_tree(Vector2i(60, 66), 2, TreeResource.TreeType.THORN)
	var far: TreeResource = tm.spawn_tree(Vector2i(60, 80), 2, TreeResource.TreeType.THORN)
	var fir: TreeResource = tm.spawn_tree(Vector2i(50, 55), 2)
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 55)))
	check(not ram.order_burn_thorns(bush), "no crew, no order")
	_board_crew(w, ram)
	check(not ram.order_burn_thorns(fir), "a tree is no thorn bush")
	check(ram.order_burn_thorns(far), "order on the far bush")
	ram.order_move(ram.position + Vector3(4, 0, 0))
	check(not ram.burns_thorns(), "a move order ends it")
	check(ram.order_burn_thorns(bush), "order on the near bush")
	var ticks: int = 0
	while tm.tree_at(Vector2i(60, 66)) != null and ticks < 400:
		_tick_with_trees(w)
		ticks += 1
	check(tm.tree_at(Vector2i(60, 66)) == null, "the bush burnt down (%.0f s)" % (ticks * TICK))
	check(is_instance_valid(far) and not ram.burns_thorns(), "the far bush is none of its business")
	_free_world(w)


## The rest of the selection: with a ram nobody else walks into the flames; braves cannot fell
## magic thorns and walk there instead.
func test_only_the_ram_takes_the_thorn_order() -> void:
	var w: Dictionary = _make_world()
	var bush: TreeResource = w.tree_manager.spawn_tree(Vector2i(60, 66), 2, TreeResource.TreeType.MAGIC_THORN)
	var ram: FireRam = _spawn_ram(w, 0, w.nav.cell_to_world(Vector2i(60, 55)))
	_board_crew(w, ram)
	var brave: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(50, 55))) as Brave
	check(w.commands.order_chop([ram, brave] as Array[Unit], bush) == 1, "one takes it")
	check(brave.state == Unit.State.IDLE, "the brave stays where he is")
	check(w.commands.order_chop([brave] as Array[Unit], bush) == 0, "a brave alone cannot fell it")
	check(brave.state == Unit.State.MOVE, "he walks there")
	_free_world(w)


## The same flame from someone else (dragon maid's breath, FlameBurst) leaves magic thorns alone.
func test_foreign_flames_leave_magic_thorns_alone() -> void:
	var w: Dictionary = _make_world()
	var bush: TreeResource = w.tree_manager.spawn_tree(Vector2i(60, 60), 2, TreeResource.TreeType.MAGIC_THORN)
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, bush.position - Vector3(0, 0, 3))
	for i in range(5):
		FlameBurst.apply(warrior, warrior.position, Vector3(0, 0, 1), {}, {}, true, w.tree_manager, null)
	check(bush.stage == 2 and not bush.is_burning(), "it stands whole")
	_free_world(w)


func _giant(w: Dictionary, tribe_id: int, at: Vector3) -> Golem:
	var g: Golem = w.unit_manager.spawn_unit(load("res://scenes/units/golem.tscn"), tribe_id, at) as Golem
	while g.height_m() < 79.0:
		g._credit_kill()
	g._stretch_queued = false
	g.snap_shown_size()
	g.max_health = 100000
	g.health = 100000
	return g


func _pin_giant(g: Golem, at: Vector3) -> void:
	g.state = Unit.State.IDLE
	g.attack_target = null
	g.position = at
	g._sync_soa_pos()


## User spec 2026-12-25: aggro and flame range run to the rim of a golem's target circle. The idle ram finds
## the giant, stops at the stand-off range before her rim and burns her from there.
func test_ram_measures_a_golem_by_her_rim() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = _armed_ram(w)
	var at: Vector3 = ram.position + Vector3(0, 0, 40.0)
	var g: Golem = _giant(w, 1, at)
	var r: float = g.target_radius()
	for step in [[0.5, false], [-0.5, true]]:
		at = ram.position + Vector3(0, 0, r + FireRam.RAM_AGGRO + float(step[0]))
		_pin_giant(g, at)
		w.unit_manager.tick(0.0)
		check((ram._nearest_enemy_unit(FireRam.RAM_AGGRO) == g) == bool(step[1]),
			"rim %.1f m away: %s" % [FireRam.RAM_AGGRO + float(step[0]), step[1]])
	for _i in range(200):
		_pin_giant(g, at)
		_tick_world(w)
		# Measure at ignition. The giant can then kill the crew and the fire expires.
		if g.is_burning():
			break
	var gap: float = ram.reach_dist_to(g)
	var standoff: float = FireRam.FIRE_RANGE * FireRam.HOLD_RANGE_FRAC
	check(absf(gap - standoff) <= 0.7, "she stops %.1f m before the rim (stand-off %.1f)" % [gap, standoff])
	check(g.is_burning() and int(g.damage_taken.get(&"fireram", 0)) > 0, "and burns her from there")
	_free_world(w)


## The cone touches an enemy golem's circle, not one beside or behind it; an own golem still counts by the middle.
func test_flames_reach_a_golem_at_her_rim() -> void:
	for case in [[1, Vector3(0, 0, 4.0), true], [1, Vector3(0, 0, 7.0), false], [0, Vector3(0, 0, 4.0), false],
			[1, Vector3(4.0, 0, 0), false]]:
		var w: Dictionary = _make_world()
		var ram: FireRam = _armed_ram(w)
		ram._heading = Vector3(0, 0, 1)
		var off: Vector3 = case[1]
		var g: Golem = _giant(w, int(case[0]), ram.position + Vector3(0, 0, 40.0))
		_pin_giant(g, ram.position + off + off.normalized() * g.target_radius())
		w.unit_manager.tick(0.0)
		ram._burst_struck.clear()
		ram._apply_flames()
		check(g.is_burning() == bool(case[2]), "tribe %d, rim at %s: burns %s" % [case[0], off, case[2]])
		_free_world(w)
