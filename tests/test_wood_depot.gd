extends TestBase

## Headless tests for the Holzstation (WoodDepot): storage as REAL wood piles
## (capacity, store/take, pile registry sync with tornado/fire/consumers),
## the single destruction stage, the destroyed-depot pile handover and the
## brave haul/relay delivery orders.

const TICK: float = 0.05
const MAX_TICKS: int = 20000

const DEPOT_SCENE: PackedScene = preload("res://scenes/buildings/wood_depot.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	return {
		"td": td, "nav": nav, "tribe": tribe,
		"unit_manager": um, "building_manager": bm,
		"tree_manager": tm, "wood_pile_manager": wpm,
	}


func _free_world(w: Dictionary) -> void:
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _depot(w: Dictionary, cell: Vector2i) -> WoodDepot:
	return w.building_manager.place(DEPOT_SCENE, w.tribe, cell, 0, true) as WoodDepot


# --- Basics ---------------------------------------------------------------------

func test_cost_footprint_and_single_stage() -> void:
	var w: Dictionary = _make_world()
	check(WoodDepot.WOOD_COST == Balance.WOOD_DEPOT_WOOD_COST,
		"die Holzstation uebernimmt WOOD_DEPOT_WOOD_COST (%d) aus Balance"
			% Balance.WOOD_DEPOT_WOOD_COST)
	var depot: WoodDepot = _depot(w, Vector2i(60, 60))
	check(depot != null and depot.footprint == Vector2i(1, 1), "1x1 footprint")
	check(depot.is_usable(), "finished depot is usable")
	# Single destruction stage: heavy damage never disables it...
	depot.health = 1
	check(depot.destruction_stage() == 0, "damaged depot stays at stage 0")
	check(depot.is_usable(), "damaged depot stays fully usable")
	# ...only health 0 destroys it.
	depot.health = 0
	check(depot.destruction_stage() == 4, "dead depot is stage 4")
	_free_world(w)


# --- Storage as real piles --------------------------------------------------------

func test_store_take_and_capacity() -> void:
	var w: Dictionary = _make_world()
	var wpm: WoodPileManager = w.wood_pile_manager
	var depot: WoodDepot = _depot(w, Vector2i(60, 60))
	check(depot.store_wood(7) == 7, "7 wood fit into the empty rack")
	check(depot.stored_wood() == 7, "stored amount is derived from the piles")
	check(depot.store_wood(WoodDepot.CAPACITY) == WoodDepot.CAPACITY - 7,
		"overflow is rejected at the capacity")
	check(depot.stored_wood() == WoodDepot.CAPACITY, "rack is full")
	check(depot.storage_left() == 0, "no space left")
	check(wpm.total_wood() == WoodDepot.CAPACITY, "stock are real registered piles")
	# The stock lies inside the consumer absorb radius around the entrance.
	check(wpm.wood_in_radius(depot.delivery_point(), Building.ABSORB_RADIUS)
		== WoodDepot.CAPACITY, "workshops/sites within 5 m see the stock")
	check(depot.take_stored(8) == 8, "take_stored hands out wood")
	check(depot.stored_wood() == WoodDepot.CAPACITY - 8, "stock shrank accordingly")
	# Stock piles must not steal right-clicks from the depot's own click body.
	for pile in wpm.piles_in_radius(depot.center_world(), 1.0):
		check(not pile.clickable, "stock piles are not click targets")
	_free_world(w)


func test_consumers_and_tornado_stay_in_sync() -> void:
	var w: Dictionary = _make_world()
	var wpm: WoodPileManager = w.wood_pile_manager
	var depot: WoodDepot = _depot(w, Vector2i(60, 60))
	depot.store_wood(12)
	# A construction site / workshop absorbing via take_from_radius drains the
	# rack directly — the derived count follows.
	var taken: int = wpm.take_from_radius(depot.delivery_point(), Building.ABSORB_RADIUS, 5)
	check(taken == 5, "radius consumers can take stock wood")
	check(depot.stored_wood() == 7, "stored count follows external takes")
	# The tornado removes whole piles (scatter) — the count follows too.
	var piles: Array[WoodPile] = wpm.piles_in_radius(depot.center_world(), 1.0)
	check(not piles.is_empty(), "stock piles found at the rack")
	var removed: int = piles[0].amount
	wpm.remove_pile(piles[0])
	check(depot.stored_wood() == 7 - removed, "stored count follows pile removal")
	_free_world(w)


func test_stock_burns_like_normal_piles() -> void:
	var w: Dictionary = _make_world()
	var wpm: WoodPileManager = w.wood_pile_manager
	var depot: WoodDepot = _depot(w, Vector2i(60, 60))
	depot.store_wood(10)
	var lit: int = wpm.ignite_in_radius(depot.center_world(), 1.5)
	check(lit > 0, "fire ignites the stock piles")
	wpm.tick(WoodPile.BURN_TIME + 0.5)
	check(depot.stored_wood() == 0, "burnt stock is gone")
	_free_world(w)


func test_adopts_foreign_piles_on_the_rack() -> void:
	var w: Dictionary = _make_world()
	var wpm: WoodPileManager = w.wood_pile_manager
	var depot: WoodDepot = _depot(w, Vector2i(60, 60))
	depot.store_wood(3)
	wpm.create_pile_at(depot.center_world(), true).set_amount(4)
	depot.tick(WoodDepot.ADOPT_INTERVAL + 0.1)
	check(depot.stored_wood() == 7, "a stray pile on the rack is folded into the stock")
	check(wpm.total_wood() == 7, "no wood was duplicated or lost")
	_free_world(w)


func test_destroyed_depot_leaves_clickable_piles() -> void:
	var w: Dictionary = _make_world()
	var wpm: WoodPileManager = w.wood_pile_manager
	var depot: WoodDepot = _depot(w, Vector2i(60, 60))
	depot.store_wood(9)
	depot.destroy()
	check(wpm.total_wood() == 9, "the stock keeps lying around after destruction")
	for pile in wpm.piles_in_radius(w.nav.cell_to_world(Vector2i(60, 60)), 1.5):
		check(pile.clickable, "left-over piles are right-click targets again")
	_free_world(w)


# --- Brave haul & relay orders ------------------------------------------------------

func test_depot_haul_moves_stock_to_the_other_depot() -> void:
	var w: Dictionary = _make_world()
	var source: WoodDepot = _depot(w, Vector2i(58, 60))
	var target: WoodDepot = _depot(w, Vector2i(66, 60))
	source.store_wood(7)
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(58, 63))) as Brave
	w.unit_manager.tick(TICK)
	brave.order_depot_haul(source)
	check(brave.state == Unit.State.GATHER, "haul order starts the gather loop")
	var ticks: int = 0
	while target.stored_wood() < 7 and ticks < MAX_TICKS:
		w.building_manager.tick(TICK)
		w.unit_manager.tick(TICK)
		brave.tick(TICK)
		ticks += 1
	check(target.stored_wood() == 7, "the whole stock arrived at the other depot")
	check(source.stored_wood() == 0, "the source depot ran dry")
	_free_world(w)


func test_depot_haul_without_second_depot_is_a_plain_move() -> void:
	var w: Dictionary = _make_world()
	var depot: WoodDepot = _depot(w, Vector2i(60, 60))
	depot.store_wood(5)
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(55, 60))) as Brave
	w.unit_manager.tick(TICK)
	brave.order_depot_haul(depot)
	check(brave.state == Unit.State.MOVE, "no second depot: the brave just walks there")
	check(depot.stored_wood() == 5, "the stock stays untouched")
	_free_world(w)


## 10h ERSETZT test_pickup_relay_delivers_into_the_depot: das alte Stapel-Relais
## (Stapel an einem eigenen Gebaeude -> selbstaendig ins naechste Regal tragen) hatte
## nur EINEN Ausloeser, den Einzel-Rechtsklick — und der HAELT das Holz jetzt.
## _next_area_pile ueberspringt Stapel an eigenen Gebaeuden, der Flaechenauftrag
## konnte den Fall also nie ausloesen. Einraeumen ist damit ein Zwei-Klick-Vorgang,
## und das ist deterministischer: aufnehmen, dann auf das Regal klicken.
func test_holding_brave_puts_the_wood_into_the_clicked_rack() -> void:
	var w: Dictionary = _make_world()
	var wpm: WoodPileManager = w.wood_pile_manager
	var hut: Hut = w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(30, 30), 0, true) as Hut
	var depot: WoodDepot = _depot(w, Vector2i(44, 31))
	var pile: WoodPile = wpm.create_pile_at(hut.entrance_world() + Vector3(1.0, 0, 0))
	pile.set_amount(Brave.CARRY_CAPACITY)   # one full load (2026-12-20: 2, was 3)
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(36, 33))) as Brave
	w.unit_manager.tick(TICK)
	brave.order_pickup(pile)
	var ticks: int = 0
	while brave.carried_wood == 0 and ticks < MAX_TICKS:
		w.building_manager.tick(TICK)
		w.unit_manager.tick(TICK)
		brave.tick(TICK)
		ticks += 1
	check(brave.carried_wood > 0, "der Brave hat das Holz aufgenommen")
	check(brave.holds_wood_for_drop(), "und haelt es (kein selbstaendiges Relais mehr)")
	check(depot.stored_wood() == 0, "das Regal ist noch leer")
	# Diese Testwelt hat keinen TribeCommands — direkt auf dem Brave, gleiche Wirkung.
	check(brave.order_drop_wood(depot.delivery_point(), depot),
		"Ablegen ins Regal befohlen")
	ticks = 0
	while depot.stored_wood() < Brave.CARRY_CAPACITY and ticks < MAX_TICKS:
		w.building_manager.tick(TICK)
		w.unit_manager.tick(TICK)
		brave.tick(TICK)
		ticks += 1
	check(depot.stored_wood() == Brave.CARRY_CAPACITY, "und landet im Regal")
	_free_world(w)

# ============================================================================
# Aus test_genesis_depot_haul.gd (2026-12-13 zusammengelegt).
# Genesisgolem-Holz einlagern (Nutzervorgabe 2026-12-06): steht ein Genesisgolem mit Holz in
# Reichweite (GENESIS_GOLEM_DEPOT_HAUL_RANGE) einer eigenen Holzstation, tragen untaetige Braves
# sein Holz hinein, bis er leer oder die Station voll ist. Rang unter Baustellen, Ausbauten und
# Werkstaetten: die nehmen die Schlepper vorweg, und solange eine davon nahe beim Golem Holz
# braucht, ruht das Schleppen.
# ============================================================================

const GENESIS_SCENE: PackedScene = preload("res://scenes/units/genesis_golem.tscn")

const TICK_haul: float = 0.1


func _make_world_haul() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var t0: Tribe = Tribe.new(0)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [t0] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	return {"td": td, "nav": nav, "t0": t0, "um": um, "bm": bm, "tm": tm, "wpm": wpm}


func _free_world_haul(w: Dictionary) -> void:
	w.tm.free()
	w.wpm.free()
	w.bm.free()
	w.um.free()


func _tick_world(w: Dictionary) -> void:
	w.bm.tick(TICK_haul)
	for u in w.um.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK_haul)
	w.um.tick(TICK_haul)
	w.wpm.tick(TICK_haul)


func _braves(w: Dictionary, n: int, at: Vector3) -> Array[Brave]:
	var out: Array[Brave] = []
	for i in range(n):
		out.append(w.um.spawn_unit(BRAVE_SCENE, 0,
			at + Vector3(float(i) * 1.5, 0.0, 0.0)) as Brave)
	return out


func _haulers(braves: Array[Brave]) -> int:
	var n: int = 0
	for b in braves:
		if b.has_golem_haul():
			n += 1
	return n


func test_idle_braves_carry_his_wood_into_the_depot_until_it_is_full() -> void:
	var w: Dictionary = _make_world_haul()
	var depot: WoodDepot = w.bm.place(DEPOT_SCENE, w.t0, Vector2i(60, 60), 0, true) as WoodDepot
	var g: GenesisGolem = w.um.spawn_unit(GENESIS_SCENE, 0, Vector3(50.5, 5, 60.5)) as GenesisGolem
	g.add_wood(30)
	var braves: Array[Brave] = _braves(w, 3, Vector3(62.5, 5, 63.5))
	check(g.can_haul_to(depot), "golem in reach of the empty depot: hauling allowed")
	var peak: int = 0
	var ticks: int = 0
	while depot.storage_left() > 0 and ticks < 900:
		_tick_world(w)
		peak = maxi(peak, _haulers(braves))
		ticks += 1
	check(depot.stored_wood() == WoodDepot.CAPACITY,
		"the depot is full (%d of %d after %.0f s)" % [depot.stored_wood(),
			WoodDepot.CAPACITY, float(ticks) * TICK_haul])
	check(peak == 3, "all three idle braves hauled (peak %d)" % peak)
	for i in range(30):
		_tick_world(w)
	check(_haulers(braves) == 0, "full depot: the haulers stop")
	var carried: int = 0
	for b in braves:
		carried += b.carried_wood
	# Piles hold his pile, the depot stock and anything dropped; g.wood is the rest he holds.
	check(g.wood + w.wpm.total_wood() + carried == 30,
		"no wood got lost (%d + %d + %d)" % [g.wood, w.wpm.total_wood(), carried])
	check(g.total_wood() <= 30 - WoodDepot.CAPACITY,
		"the depot's wood came from him (%d left)" % g.total_wood())
	_free_world_haul(w)


func test_out_of_reach_nobody_hauls() -> void:
	var w: Dictionary = _make_world_haul()
	var depot: WoodDepot = w.bm.place(DEPOT_SCENE, w.t0, Vector2i(60, 60), 0, true) as WoodDepot
	var far: float = 60.5 - Balance.GENESIS_GOLEM_DEPOT_HAUL_RANGE - 12.0
	var g: GenesisGolem = w.um.spawn_unit(GENESIS_SCENE, 0, Vector3(far, 5, 60.5)) as GenesisGolem
	g.add_wood(30)
	var braves: Array[Brave] = _braves(w, 2, Vector3(62.5, 5, 63.5))
	check(not g.can_haul_to(depot), "golem beyond %.0f m: no hauling" % Balance.GENESIS_GOLEM_DEPOT_HAUL_RANGE)
	for i in range(30):
		_tick_world(w)
	check(_haulers(braves) == 0 and depot.stored_wood() == 0, "the braves stay idle")
	_free_world_haul(w)


func test_a_site_near_him_that_needs_wood_comes_first() -> void:
	var w: Dictionary = _make_world_haul()
	var depot: WoodDepot = w.bm.place(DEPOT_SCENE, w.t0, Vector2i(60, 60), 0, true) as WoodDepot
	var g: GenesisGolem = w.um.spawn_unit(GENESIS_SCENE, 0, Vector3(50.5, 5, 60.5)) as GenesisGolem
	g.add_wood(30)
	var site: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(48, 66), 0, false)
	check(site != null and site.wants_more_wood(), "(a hut site near him that lacks wood)")
	check(g.wood_wanted_nearby() and not g.can_haul_to(depot),
		"the site's need holds the depot hauling back")
	var braves: Array[Brave] = _braves(w, Building.MAX_WORKERS + 2, Vector3(56.5, 5, 63.5))
	for i in range(40):
		_tick_world(w)
	check(_haulers(braves) == 0, "nobody carries his wood into the depot while the site needs it")
	var builders: int = 0
	for b in braves:
		if b.job == site:
			builders += 1
	check(builders > 0, "the braves build the site instead (%d)" % builders)
	_free_world_haul(w)


func test_an_empty_handed_hauler_is_free_for_a_site() -> void:
	var w: Dictionary = _make_world_haul()
	var depot: WoodDepot = w.bm.place(DEPOT_SCENE, w.t0, Vector2i(60, 60), 0, true) as WoodDepot
	var g: GenesisGolem = w.um.spawn_unit(GENESIS_SCENE, 0, Vector3(50.5, 5, 60.5)) as GenesisGolem
	g.add_wood(30)
	var brave: Brave = _braves(w, 1, Vector3(62.5, 5, 63.5))[0]
	check(brave.order_golem_haul(g, depot), "the haul order is taken")
	check(brave.has_golem_haul() and brave.golem_haul_depot() == depot, "he hauls into that depot")
	check(Brave.is_free_worker(brave), "empty-handed hauler counts as free")
	brave.carried_wood = 2
	check(not Brave.is_free_worker(brave), "with a load he finishes the trip first")
	brave.carried_wood = 0
	# A site farther than the haul range from the golem, but within reach of the brave.
	var site: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(80, 62), 0, false)
	check(site != null and site.under_construction, "(a hut site east of the depot)")
	w.bm._recruit_workers()
	check(brave.job == site and not brave.has_golem_haul(), "the site takes the hauler")
	_free_world_haul(w)
