extends TestBase

## Bretter, Sägewerk und verstärkter Wachturm (Paket 2, Nutzervorgabe 2026-12-20):
## boards are a second building material. They lie in the same piles as wood (mixed,
## WoodPile.MAX_AMOUNT pieces together), burn and fly with the tornado like wood,
## are stored mixed in a Holzstation, carried two at a time and never mixed with wood
## in one load. The Sägewerk saws 2 wood into 1 board (20 worker-seconds, 4 brave
## slots, a store of 20, "Sägen an/aus"); the verstärkter Wachturm is built and
## repaired from 4 boards.

const TICK: float = 0.1
const MAX_TICKS: int = 6000

const SAWMILL_SCENE: PackedScene = preload("res://scenes/buildings/sawmill.tscn")
const RTOWER_SCENE: PackedScene = preload("res://scenes/buildings/reinforced_watchtower.tscn")
const TRAINING_HALL_SCENE: PackedScene = preload("res://scenes/buildings/training_hall.tscn")
const WOOD_DEPOT_SCENE: PackedScene = preload("res://scenes/buildings/wood_depot.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


func _make_world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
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
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	return {"td": td, "nav": nav, "tribe": tribe, "unit_manager": um,
		"building_manager": bm, "tree_manager": tm, "wood_pile_manager": wpm, "commands": tc}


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
	w.wood_pile_manager.tick(TICK)


# --- Values ---------------------------------------------------------------------------

func test_values() -> void:
	check(Balance.SAWMILL_WOOD_COST == 12 and Balance.SAWMILL_WORKER_SLOTS == 4,
		"sawmill: 12 wood, 4 slots")
	check(Balance.SAWMILL_WOOD_PER_BOARD == 2 and is_equal_approx(Balance.SAWMILL_WORK_PER_BOARD, 20.0),
		"2 wood -> 1 board in 20 worker-seconds")
	check(Balance.SAWMILL_BOARD_STORAGE == 20, "board store of 20")
	var t: ReinforcedWatchtower = RTOWER_SCENE.instantiate() as ReinforcedWatchtower
	check(t.builds_with_boards() and t.wood_cost == 7, "reinforced tower costs 7 boards")
	check(t.max_health == Balance.REINFORCED_WATCHTOWER_HP, "the tower has its board-building HP")
	check(t.crew_capacity() == 3 and is_equal_approx(t.sight_radius(), 18.0)
		and is_equal_approx(t.spell_ward_radius(), 15.0)
		and t.max_melee_raiders() == Balance.WATCHTOWER_MAX_RAIDERS,
		"3 crew, 18 m sight, 15 m ward, raiders stay at 5")
	check(t is Watchtower and t.asset_kind() == &"reinforced_watchtower", "a watchtower of its own kind")
	t.free()
	var plain: Watchtower = Watchtower.new()
	check(not plain.builds_with_boards() and plain.crew_capacity() == 2
		and is_equal_approx(plain.spell_ward_radius(), Balance.WATCHTOWER_SPELL_WARD_RADIUS),
		"the plain watchtower keeps its values")
	plain.free()
	check(Tribe.BUILDING_PREREQUISITES[&"sawmill"] == [&"training_hall"],
		"the sawmill follows the training hall")
	check(Tribe.BUILDING_PREREQUISITES[&"reinforced_watchtower"] == [&"sawmill"],
		"the board tower follows the sawmill")
	var found: Dictionary = {}
	for e in Sidebar.default_build_entries():
		found[e["id"]] = e
	check(found.has(&"sawmill") and found.has(&"reinforced_watchtower"), "both in the build menu")
	check(bool(found[&"reinforced_watchtower"].get("boards", false))
		and int(found[&"reinforced_watchtower"]["wood_cost"]) == 7, "the menu shows 7 boards")


## User spec 2026-12-21: every building's HP come from its cost — 60 per wood, 150 per board
## (2.5 x a wood) — times its factor: 0.5 fragile, 1 normal, 2 reinforced. The hut counts its
## upgrades at full price.
const HP_FACTORS: Dictionary = {
	&"hut": 1.0, &"warrior_camp": 2.0, &"temple": 1.0, &"firewarrior_camp": 1.0,
	&"training_hall": 0.5, &"forester": 0.5, &"animal_farm": 0.5, &"nature_grove": 1.0, &"workshop": 1.0,
	&"airship_wharf": 1.0, &"watchtower": 1.0, &"sawmill": 1.0, &"reinforced_watchtower": 2.0,
	&"steam_factory": 1.0, &"wood_depot": 2.0, &"ritual_chamber": 0.5,
}


func test_building_hp_rule() -> void:
	check(is_equal_approx(Balance.BUILDING_HP_PER_BOARD, 2.5 * Balance.BUILDING_HP_PER_WOOD)
		and is_equal_approx(Balance.BUILDING_HP_PER_WOOD, 60.0), "60 per wood, 150 per board")
	for e in Sidebar.default_build_entries():
		var b: Building = (e["scene"] as PackedScene).instantiate() as Building
		var rate: float = Balance.BUILDING_HP_PER_BOARD if b.builds_with_boards() else Balance.BUILDING_HP_PER_WOOD
		check(HP_FACTORS.has(e["id"]), "%s has a factor" % e["id"])
		var want: int = int(float(b.wood_cost) * rate * float(HP_FACTORS.get(e["id"], 0.0)))
		check(b.max_health == want, "%s: %d HP (%d x %s x %s = %d)" % [e["id"], b.max_health, b.wood_cost,
			rate, HP_FACTORS.get(e["id"], 0.0), want])
		b.free()
	var cost: int = Balance.HUT_WOOD_COST
	for stage in range(Balance.HUT_HP_PER_STAGE.size()):
		check(Balance.HUT_HP_PER_STAGE[stage] == int(float(cost) * Balance.BUILDING_HP_PER_WOOD),
			"hut stage %d: %d HP for %d wood" % [stage, Balance.HUT_HP_PER_STAGE[stage], cost])
		cost += Balance.HUT_UPGRADE_WOOD_COST
	check(Balance.REINFORCED_WATCHTOWER_HP == 2100 and Balance.STEAM_FACTORY_HP == 1950
		and Balance.HUT_HP_PER_STAGE[4] == 1380, "2100, 1950 and 1380 HP")


# --- Piles ----------------------------------------------------------------------------

func test_wood_and_boards_share_a_pile() -> void:
	var w: Dictionary = _make_world()
	var wpm: WoodPileManager = w.wood_pile_manager
	var at: Vector3 = Vector3(40.0, 5.0, 40.0)
	wpm.deposit(at, 3)
	wpm.deposit(at, 2, true)
	check(wpm.piles.size() == 1, "boards land on the wood pile (%d piles)" % wpm.piles.size())
	var pile: WoodPile = wpm.piles[0]
	check(pile.amount == 3 and pile.boards == 2 and pile.space_left() == 0, "3 wood + 2 boards = full")
	wpm.deposit(at, 1, true)
	check(wpm.piles.size() == 2 and wpm.total_boards() == 3, "the next board opens a new pile")
	check(wpm.wood_in_radius(at, 3.0) == 3 and wpm.wood_in_radius(at, 3.0, true) == 3,
		"wood and boards are counted apart")
	check(wpm.take_from_pile(pile, 5, true) == 2 and pile.amount == 3 and pile.boards == 0,
		"taking boards leaves the wood")
	check(WoodPile._make_texture(3, 2) != WoodPile._make_texture(5, 0), "boards are drawn differently")
	_free_world(w)


func test_boards_burn() -> void:
	var w: Dictionary = _make_world()
	var wpm: WoodPileManager = w.wood_pile_manager
	wpm.deposit(Vector3(40.0, 5.0, 40.0), 2, true)
	check(wpm.ignite_in_radius(Vector3(40.0, 5.0, 40.0), 2.0) == 1, "a board pile catches fire")
	for i in range(30):
		wpm.tick(TICK)
	check(wpm.total_boards() == 0 and wpm.piles.is_empty(), "the boards burnt away")
	_free_world(w)


func test_tornado_debris_keeps_the_boards() -> void:
	var w: Dictionary = _make_world()
	var d: TornadoDebris = TornadoDebris.new()
	d.setup(Vector3(40.0, 5.0, 40.0), 1, w.td, w.wood_pile_manager, null, 0.0)
	d.set_boards(3)
	d._settle()
	check(w.wood_pile_manager.total_wood() == 1 and w.wood_pile_manager.total_boards() == 3,
		"the whirled pile lands with wood AND boards")
	var only: TornadoDebris = TornadoDebris.new()
	only.setup(Vector3(60.0, 5.0, 60.0), 0, w.td, w.wood_pile_manager, null, 0.0)
	only.set_boards(2)
	check(not only.vanish, "a pile of boards only is no sapling")
	only._settle()
	check(w.wood_pile_manager.total_boards() == 5, "it lands as boards")
	d.free()
	only.free()
	_free_world(w)


func test_depot_stores_both() -> void:
	var w: Dictionary = _make_world()
	var depot: WoodDepot = w.building_manager.place(WOOD_DEPOT_SCENE, w.tribe, Vector2i(50, 50),
		0, true) as WoodDepot
	check(depot.store_wood(3) == 3 and depot.store_wood(4, true) == 4, "rack takes wood and boards")
	check(depot.stored_wood() == 3 and depot.stored_boards() == 4 and depot.stored_total() == 7,
		"both are counted (and together against the capacity)")
	check(depot.storage_left() == WoodDepot.CAPACITY - 7, "shared capacity")
	check(depot.take_stored(2, true) == 2 and depot.stored_boards() == 2, "boards come out again")
	_free_world(w)


# --- Carrying -------------------------------------------------------------------------

func test_brave_carries_boards_not_mixed() -> void:
	var w: Dictionary = _make_world()
	var wpm: WoodPileManager = w.wood_pile_manager
	var at: Vector3 = w.nav.cell_to_world(Vector2i(60, 60))
	wpm.deposit(at, 3, true)
	var b: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, at + Vector3(2.0, 0.0, 0.0)) as Brave
	b.order_pickup(wpm.piles[0])
	var ticks: int = 0
	while b.carried_wood <= 0 and ticks < 400:
		_tick_world(w)
		ticks += 1
	check(b.carried_wood == Brave.CARRY_CAPACITY and b.carries_boards,
		"a manual pickup of a board pile takes two boards (%d, boards %s)" % [b.carried_wood,
			b.carries_boards])
	check(b._carry_or(&"walk") == &"carry_boards_walk" and b._carry_or(&"idle") == &"carry_boards",
		"the board-carrying animations play")
	check(b.carried_of(true) == 2 and b.carried_of(false) == 0, "the load is boards only")
	b._begin_load(false)
	check(b.carried_wood == 0 and wpm.total_boards() == 3, "picking up wood first puts the boards down")
	_free_world(w)


# --- Sawmill --------------------------------------------------------------------------

func _staffed_sawmill(w: Dictionary, crew: int, cell: Vector2i = Vector2i(60, 60)) -> Sawmill:
	var sm: Sawmill = w.building_manager.place(SAWMILL_SCENE, w.tribe, cell, 0, true) as Sawmill
	for i in range(crew):
		var b: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			sm.entrance_world() + Vector3(1.0 + i * 0.5, 0.0, 1.0)) as Brave
		b.order_workshop(sm)
	return sm


func test_sawmill_saws_boards_from_wood() -> void:
	var w: Dictionary = _make_world()
	var sm: Sawmill = _staffed_sawmill(w, 4)
	check(sm.occupants.size() == 4 and not sm.has_free_slot(), "four braves take the four slots")
	w.wood_pile_manager.deposit(sm.delivery_point(), 8)
	var ticks: int = 0
	while sm.stored_boards() < 4 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(sm.stored_boards() == 4, "8 wood became 4 boards (%d after %d ticks)" % [
		sm.stored_boards(), ticks])
	check(w.wood_pile_manager.total_wood() == 0, "the wood is used up")
	# 4 workers: 5 s per board -> 4 boards in about 20 s (plus walking in).
	check(float(ticks) * TICK < 40.0, "four workers saw quickly (%.1f s)" % (float(ticks) * TICK))
	for pile in sm._board_piles:
		check(not pile.clickable and pile.no_merge, "store piles are the sawmill's own")
	_free_world(w)


func test_sawmill_stops_when_full_or_off() -> void:
	var w: Dictionary = _make_world()
	var sm: Sawmill = _staffed_sawmill(w, 2)
	for i in range(40):
		_tick_world(w)   # both walk in
	sm.store_boards(Sawmill.BOARD_STORAGE)
	check(sm.store_full() and sm.stored_boards() == 20, "the store holds 20 boards")
	w.wood_pile_manager.deposit(sm.delivery_point(), 4)
	_tick_world(w)
	check(not sm.production_active and sm.emptying,
		"a full store saws nothing and starts to be emptied")
	# (Since 2026-12-20 spät a worker carries the full store out — test below.)
	sm.emptying = false
	var taken: int = 0
	for pile in sm._board_piles.duplicate():
		taken += w.wood_pile_manager.take_from_pile(pile, 5 - taken, true)
	check(sm.stored_boards() == 15, "five boards taken out")
	sm.paused = true
	for i in range(600):
		_tick_world(w)
	check(w.wood_pile_manager.total_wood() == 4, "'Sägen aus' saws nothing")
	sm.paused = false
	for i in range(600):
		_tick_world(w)
	check(w.wood_pile_manager.total_wood() == 0 and sm.stored_boards() == 17,
		"switched on again it saws (%d boards, %d wood)" % [sm.stored_boards(),
			w.wood_pile_manager.total_wood()])
	_free_world(w)


# --- Board delivery (user spec 2026-12-20 spät) ---------------------------------------

func _boards_near(w: Dictionary, at: Vector3, radius: float) -> int:
	var n: int = 0
	for pile in w.wood_pile_manager.piles_in_radius(at, radius):
		n += pile.boards
	return n


## A full store: one worker carries it ALL to the nearest wood pile in reach, then
## goes back in; the others keep their places.
func test_full_store_is_emptied_to_the_nearest_pile() -> void:
	var w: Dictionary = _make_world()
	var sm: Sawmill = _staffed_sawmill(w, 2)
	for i in range(40):
		_tick_world(w)
	var pile_at: Vector3 = sm.delivery_point() + Vector3(9.0, 0.0, 4.0)
	w.wood_pile_manager.deposit(pile_at, 1, true)   # (boards: the workers fetch only wood)
	sm.store_boards(Sawmill.BOARD_STORAGE)
	check(sm.board_drop_point().distance_to(w.wood_pile_manager.piles_in_radius(pile_at, 0.5)[0].position) < 0.01,
		"the delivery point is the wood pile in reach")
	check(sm.rally_marker_point() == sm.board_drop_point(), "the marker shows it")
	var ticks: int = 0
	var most_out: int = 0
	while (sm.stored_boards() > 0 or sm.inside_count() < 2) and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
		var hauling: int = 0
		for b in sm.occupants:
			if is_instance_valid(b) and b.board_haul_mill() == sm:
				hauling += 1
		most_out = maxi(most_out, hauling)
	check(sm.stored_boards() == 0, "the store is empty (%d after %d ticks)" % [sm.stored_boards(), ticks])
	check(_boards_near(w, pile_at, 4.0) == 21 and w.wood_pile_manager.total_boards() == 21,
		"all 20 boards lie at the pile (%d of %d)" % [_boards_near(w, pile_at, 4.0),
			w.wood_pile_manager.total_boards()])
	check(most_out == 1, "one worker does it")
	check(sm.inside_count() == 2 and not sm.emptying, "and goes back in")
	_free_world(w)


## No pile in reach: the boards go to the spot in front of the entrance; a rally
## point set by the player wins.
func test_boards_go_in_front_or_to_the_rally_point() -> void:
	var w: Dictionary = _make_world()
	var sm: Sawmill = _staffed_sawmill(w, 1)
	for i in range(40):
		_tick_world(w)
	var front: Vector3 = sm.front_drop_point()
	check(sm.board_drop_point().distance_to(front) < 0.01, "without a pile: in front of the entrance")
	check(front.distance_to(sm.delivery_point()) > Building.ABSORB_RADIUS - 2.5,
		"a few metres out")
	sm.store_boards(6)
	sm.emptying = true
	var ticks: int = 0
	while (sm.stored_boards() > 0 or sm.inside_count() < 1) and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(_boards_near(w, front, 2.5) == 6, "they lie there (%d)" % _boards_near(w, front, 2.5))
	var rally: Vector3 = sm.delivery_point() + Vector3(-10.0, 0.0, 6.0)
	sm.rally_point = rally
	check(sm.board_drop_point() == rally and sm.rally_marker_point() == rally,
		"a rally point is the delivery point")
	_free_world(w)


## Right-click with braves on a FULL Sägewerk: they carry its boards out instead of
## joining; on a sawmill with room they join as workers.
func test_right_click_on_a_full_sawmill_hauls_the_boards() -> void:
	var w: Dictionary = _make_world()
	var sm: Sawmill = w.building_manager.place(SAWMILL_SCENE, w.tribe, Vector2i(60, 60), 0,
		true) as Sawmill
	var braves: Array[Unit] = []
	for i in range(2):
		braves.append(w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			sm.entrance_world() + Vector3(2.0 + i, 0.0, 2.0)))
	sm.store_boards(Sawmill.BOARD_STORAGE)
	w.commands.order_workshop(braves, sm)
	check(sm.occupants.is_empty(), "nobody joins a full sawmill")
	check((braves[0] as Brave).board_haul_mill() == sm, "they haul its boards")
	var ticks: int = 0
	while (sm.stored_boards() > 0 or braves[0].state != Unit.State.IDLE
			or braves[1].state != Unit.State.IDLE) and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(sm.stored_boards() == 0, "the store is empty (%d ticks)" % ticks)
	check(_boards_near(w, sm.front_drop_point(), 2.5) == 20, "all in front of the entrance")
	check(braves[0].state == Unit.State.IDLE and braves[1].state == Unit.State.IDLE,
		"then they stand idle")
	w.commands.order_workshop(braves, sm)
	check(sm.occupants.size() == 2, "with room they join as workers")
	_free_world(w)


## Destroyed: the store and the material of the board in progress stay in the world,
## on the ground.
func test_destroyed_sawmill_leaves_its_wood_and_boards() -> void:
	var w: Dictionary = _make_world()
	var sm: Sawmill = _staffed_sawmill(w, 1)
	for i in range(40):
		_tick_world(w)
	sm.store_boards(7)
	w.wood_pile_manager.deposit(sm.delivery_point(), 2)
	var ticks: int = 0
	while not sm.production_active and ticks < 200:
		_tick_world(w)
		ticks += 1
	check(sm.production_active and w.wood_pile_manager.total_wood() == 0, "a board is being sawn")
	sm.destroy()
	check(w.wood_pile_manager.total_boards() == 7, "the 7 stored boards stay")
	check(w.wood_pile_manager.total_wood() == Balance.SAWMILL_WOOD_PER_BOARD,
		"the wood of the board in progress lies there again")
	for pile in w.wood_pile_manager.piles_in_radius(sm.center_world(), 6.0):
		check(absf(pile.position.y - w.td.get_height(pile.position.x, pile.position.z)) < 0.01,
			"pile on the ground (y %.2f)" % pile.position.y)
	_free_world(w)


func test_two_sawmills_share_a_full_wood_depot() -> void:
	var w: Dictionary = _make_world()
	var a: Sawmill = _staffed_sawmill(w, 4)
	var b: Sawmill = _staffed_sawmill(w, 4, Vector2i(68, 60))
	# In front of A, outside B's automatic consumption radius.
	var depot: WoodDepot = w.building_manager.place(WOOD_DEPOT_SCENE, w.tribe, Vector2i(65, 69), 0, true)
	for i in range(45):
		_tick_world(w)
	check(a.wood_stalled and b.wood_stalled, "both crews have run out of wood")
	depot.store_wood(WoodDepot.CAPACITY)
	for i in range(150):
		_tick_world(w)
	check(a.stored_boards() > 0, "the first mill saws directly from the depot")
	check(b.stored_boards() > 0, "the second crew can fetch from the same depot")
	for i in range(800):
		_tick_world(w)
	check(a.stored_boards() + b.stored_boards() == 12 and w.wood_pile_manager.total_wood() == 1,
		"25 shared logs yield 12 boards and one remaining log")
	_free_world(w)


func test_both_sawmills_saw_directly_from_one_depot() -> void:
	var w: Dictionary = _make_world()
	var a: Sawmill = _staffed_sawmill(w, 1)
	var b: Sawmill = w.building_manager.place(SAWMILL_SCENE, w.tribe, Vector2i(60, 75), 2, true)
	var worker: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, b.entrance_world())
	worker.order_workshop(b)
	# Facing doors, the rack is 3 m from A and 4 m from B. Both can saw in place.
	var depot: WoodDepot = w.building_manager.place(WOOD_DEPOT_SCENE, w.tribe, Vector2i(63, 70), 0, true)
	depot.store_wood(4)
	depot.store_wood(21, true)
	for i in range(25):
		_tick_world(w)
	check(a.production_active and b.production_active, "both mills start without hauling")
	check(depot.stored_wood() == 0 and depot.stored_boards() == 21,
		"each mill took two logs without touching boards")
	_free_world(w)


func test_sawmill_can_fetch_wood_next_to_a_board_consumer() -> void:
	var w: Dictionary = _make_world()
	var sm: Sawmill = _staffed_sawmill(w, 2)
	var factory: SteamFactory = w.building_manager.place(
		preload("res://scenes/buildings/steam_factory.tscn"), w.tribe, Vector2i(72, 60), 0, true)
	var at: Vector3 = factory.delivery_point()
	var tech: Technician = w.unit_manager.spawn_unit(
		preload("res://scenes/units/technician.tscn"), 0, at)
	tech.order_workshop(factory)
	w.wood_pile_manager.deposit(at, 2)
	w.wood_pile_manager.deposit(at, 1, true)
	for i in range(350):
		_tick_world(w)
	check(sm.stored_boards() == 1, "the sawmill can use the logs in a mixed pile")
	check(factory.stock_wood() == 1, "the factory keeps its board")
	_free_world(w)


func test_two_sawmills_can_use_an_equidistant_pile_once() -> void:
	var w: Dictionary = _make_world()
	var a: Sawmill = _staffed_sawmill(w, 1)
	var b: Sawmill = _staffed_sawmill(w, 1, Vector2i(68, 60))
	w.wood_pile_manager.deposit(a.delivery_point().lerp(b.delivery_point(), 0.5), 2)
	check(a.stock_wood() + b.stock_wood() == 2, "one mill owns the shared pile")
	for i in range(250):
		_tick_world(w)
	check(a.stored_boards() + b.stored_boards() == 1, "the shared pile yields one board")
	_free_world(w)


func test_sawmill_workers_fetch_wood() -> void:
	var w: Dictionary = _make_world()
	var sm: Sawmill = _staffed_sawmill(w, 4)
	for i in range(12):
		w.tree_manager.spawn_tree(Vector2i(50 + 2 * (i % 6), 74 + 2 * (i / 6)), 3)
	var ticks: int = 0
	while sm.stored_boards() < 3 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(sm.stored_boards() >= 3, "the crew fells trees and saws (%d boards after %d ticks)" % [
		sm.stored_boards(), ticks])
	_free_world(w)


# --- Board building -------------------------------------------------------------------

func test_reinforced_tower_is_built_from_boards() -> void:
	var w: Dictionary = _make_world()
	var site: Building = w.building_manager.place(RTOWER_SCENE, w.tribe, Vector2i(60, 60))
	check(site != null and site.under_construction, "site placed")
	var far: Vector3 = w.nav.cell_to_world(Vector2i(72, 60))
	w.wood_pile_manager.deposit(far, 7, true)
	w.wood_pile_manager.deposit(far + Vector3(0.0, 0.0, 4.0), 5)   # wood: of no use here
	for i in range(6):
		w.tree_manager.spawn_tree(Vector2i(48 + 2 * i, 72), 3)
	var braves: Array[Brave] = []
	for i in range(3):
		var b: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			w.nav.cell_to_world(Vector2i(56 + i, 66))) as Brave
		b.order_build(site)
		braves.append(b)
	var max_wood_carried: int = 0
	var ticks: int = 0
	while site.under_construction and ticks < MAX_TICKS:
		_tick_world(w)
		for b in braves:
			if b.carried_of(false) > 0:
				max_wood_carried = maxi(max_wood_carried, b.carried_of(false))
		ticks += 1
	check(not site.under_construction, "the board tower got finished (%d ticks, %d/%d boards)" % [
		ticks, site.wood_delivered, site.wood_cost])
	check(w.wood_pile_manager.total_boards() == 0, "all seven boards were used")
	check(w.wood_pile_manager.total_wood() == 5, "the wood pile was left alone")
	check(max_wood_carried == 0, "nobody fetched wood or felled a tree for it")
	_free_world(w)


func test_board_site_without_boards_stalls() -> void:
	var w: Dictionary = _make_world()
	var site: Building = w.building_manager.place(RTOWER_SCENE, w.tribe, Vector2i(60, 60))
	w.wood_pile_manager.deposit(site.delivery_point(), 5)   # wood at the door does not count
	for i in range(6):
		w.tree_manager.spawn_tree(Vector2i(48 + 2 * i, 72), 3)
	var b: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
		w.nav.cell_to_world(Vector2i(56, 66))) as Brave
	b.order_build(site)
	for i in range(900):
		_tick_world(w)
	check(site.wood_delivered == 0 and site.wood_incoming() == 0, "wood never pays a board site")
	check(site.under_construction, "no boards, no tower")
	_free_world(w)


func test_board_refund_is_boards() -> void:
	var w: Dictionary = _make_world()
	var t: Building = w.building_manager.place(RTOWER_SCENE, w.tribe, Vector2i(60, 60), 0, true)
	t._refund_wood(3)
	check(w.wood_pile_manager.total_boards() == 3 and w.wood_pile_manager.total_wood() == 0,
		"a board building pays back boards")
	_free_world(w)


# --- AI -------------------------------------------------------------------------------

func _ai_counts() -> Dictionary:
	# A settled tribe: every early rung done (see test_ai.gd for the ladder).
	return {"hut": 12, "warrior_camp": 2, "wood_depot": 1, "firewarrior_camp": 2,
		"temple": 2, "workshop": 9, "airship_wharf": 9, "training_hall": 1,
		"training_hall_ready": 1, "watchtower": 2, "watchtower_target": 2,
		"forester": 1, "braves": 40, "population": 200, "housing_capacity": 400,
		"target_huts": 12, "brave_stream": 0.0, "shop_rack": 5, "hut_rack": 5}


func test_ai_builds_a_sawmill_then_board_towers() -> void:
	var c: Dictionary = _ai_counts()
	check(AIState.next_building_kind(c) != &"sawmill", "no sawmill without the unlock")
	c["sawmill_unlocked"] = true
	check(AIState.next_building_kind(c) == &"sawmill", "a sawmill once the hall stands")
	c["sawmill"] = 1
	c["reinforced_unlocked"] = true
	check(AIState.next_building_kind(c) != &"reinforced_watchtower", "no board tower without boards")
	c["boards_stored"] = 6
	check(AIState.next_building_kind(c) != &"reinforced_watchtower", "not with 6 boards")
	c["boards_stored"] = 7
	check(AIState.next_building_kind(c) == &"reinforced_watchtower", "a board tower with 7 boards (%s)"
		% AIState.next_building_kind(c))
	c["reinforced_watchtower"] = Balance.AI_TARGET_REINFORCED_WATCHTOWERS
	check(AIState.next_building_kind(c) != &"reinforced_watchtower", "capped")


# --- Moving saw and visible worker (2026-12-20 evening) -------------------------------

func test_sawmill_crank_kinematics() -> void:
	var look: SawmillLook = SawmillLook.new()
	look._ready()
	var rest: Dictionary = look.crank_state(0.0)
	check(absf(float(rest.arm_z) - SawmillLook.ARM_Z0) < 0.001, "the saw frame is at rest at angle 0")
	check(absf(float(rest.cross_x) - SawmillLook.XK0) < 0.001, "the crosshead is at rest at angle 0")
	var dz_min: float = 9.0
	var dz_max: float = -9.0
	var dx_min: float = 9.0
	var dx_max: float = -9.0
	for i in range(144):
		var st: Dictionary = look.crank_state(TAU * float(i) / 144.0)
		dz_min = minf(dz_min, float(st.arm_z) - SawmillLook.ARM_Z0)
		dz_max = maxf(dz_max, float(st.arm_z) - SawmillLook.ARM_Z0)
		dx_min = minf(dx_min, float(st.cross_x) - SawmillLook.XK0)
		dx_max = maxf(dx_max, float(st.cross_x) - SawmillLook.XK0)
	# saegewerk.py (hall metres): frame from 0.49 to 2.58, sill top 0.16, saw head 2.86;
	# piston rod from the crosshead 0.75 into the cylinder (1.48 .. 2.10).
	check(dz_max - dz_min > 0.25, "the saw frame strokes visibly (%.2f m)" % (dz_max - dz_min))
	check(0.49 + dz_min > 0.16 and 2.58 + dz_max < 2.86,
		"the saw frame stays between sill and head (%.2f .. %.2f)" % [dz_min, dz_max])
	check(SawmillLook.XK0 + 0.75 + dx_min > 1.48 and SawmillLook.XK0 + 0.75 + dx_max < 2.10,
		"the piston rod never leaves the cylinder (%.2f .. %.2f)" % [dx_min, dx_max])
	look.free()


func test_sawmill_model_has_moving_parts() -> void:
	var ps: PackedScene = load("res://assets/models/buildings/sawmill.glb")
	check(ps != null, "sawmill model loads")
	if ps == null:
		return
	var model: Node = ps.instantiate()
	for n in [SawmillLook.PART_FRAME, SawmillLook.PART_SHAFT, SawmillLook.PART_SAW_ROD,
			SawmillLook.PART_CROSSHEAD, SawmillLook.PART_STEAM_ROD]:
		var node: Node3D = model.find_child(n, true, false) as Node3D
		check(node != null and node.transform.is_equal_approx(Transform3D.IDENTITY),
			"model part %s exists at its rest pose" % n)
	model.free()


## The log (user spec 2026-12-20 night): shorter, it appears when the worker lays it on
## the carriage and travels through the saw until shortly before the next one comes; the
## carriage goes along up to the feed roller, waits until the log is through and is back
## before the next log (2026-12-21).
func test_sawmill_log_travels_to_the_saw() -> void:
	var loop: float = SawmillLook.loop_duration()
	check(loop > 8.0 and loop < 16.0, "one worker loop takes %.1f s" % loop)
	var start: Dictionary = SawmillLook.log_state(0.0)
	check(float(start.log) == 0.0 and float(start.cart) == 0.0 and bool(start.shown),
		"a fresh log lies at the start on the carriage")
	var last_log: float = -1.0
	var moved_forward: bool = true
	var cart_max: float = 0.0
	var t: float = 0.0
	while t < loop - SawmillLook.LOG_SPARE - 0.01:
		var st: Dictionary = SawmillLook.log_state(t)
		moved_forward = moved_forward and float(st.log) >= last_log
		last_log = float(st.log)
		check(float(st.cart) <= float(st.log) + 0.0001, "the carriage never runs ahead of the log")
		check(float(st.cart) >= cart_max - 0.0001, "the carriage never rolls back while the log is sawn")
		cart_max = maxf(cart_max, float(st.cart))
		t += 0.1
	check(moved_forward, "the log only moves towards the saw")
	check(absf(cart_max - SawmillLook.CART_TRAVEL) < 0.05,
		"the carriage reaches the feed roller (%.2f m)" % cart_max)
	var cut: Dictionary = SawmillLook.log_state(loop - 0.1)
	check(not bool(cut.shown), "before the next log the old one is cut through (hidden)")
	check(float(cut.cart) == 0.0, "and the carriage is back at the start")
	check(absf(float(SawmillLook.log_state(loop).log) - SawmillLook.LOG_TRAVEL) < 0.001,
		"the log ran its full way (%.3f m)" % SawmillLook.LOG_TRAVEL)
	# On the model: both nodes exist at their start pose and follow the state.
	var model: Node3D = (load("res://assets/models/buildings/sawmill.glb") as PackedScene).instantiate()
	var look: SawmillLook = SawmillLook.new()
	look._main = model.find_child(SawmillLook.MAIN_MESH, true, false) as Node3D
	for n in [SawmillLook.PART_LOG, SawmillLook.PART_CART]:
		var node: Node3D = model.find_child(n, true, false) as Node3D
		check(node != null and node.transform.is_equal_approx(Transform3D.IDENTITY),
			"model part %s exists at its start pose" % n)
		look._parts[n] = node
	look._since_log = loop * 0.5
	look._pose_log()
	var log: Node3D = look._parts[SawmillLook.PART_LOG]
	check(log.position.z < -0.5 and log.visible, "half way the log is on its way to the saw")
	look._main.visible = false   # the skeleton hid the hull
	look._pose_log()
	check(not log.visible, "no log without the hall")
	look._main.visible = true
	look._since_log = loop - 0.1
	look._pose_log()
	check(not log.visible, "a cut log is hidden")
	look.free()
	model.free()


func test_sawmill_look_is_visual_only() -> void:
	var w: Dictionary = _make_world()
	var sm: Sawmill = _staffed_sawmill(w, 4)
	w.wood_pile_manager.deposit(sm.delivery_point(), 8)
	var ticks: int = 0
	while not sm.is_working() and ticks < 600:
		_tick_world(w)
		ticks += 1
	check(sm.is_working(), "the saw runs")
	var look: SawmillLook = SawmillLook.new()
	look.sawmill = sm
	look._ready()
	var units_before: int = w.unit_manager.units.size()
	for i in range(10):
		look._process(0.1)
	check(look._speed > 0.5, "the machine spins up while sawing (%.2f)" % look._speed)
	check(look._worker == null, "no stand-in worker without a renderer (headless)")
	check(w.unit_manager.units.size() == units_before, "the look adds no unit")
	look.free()
	_free_world(w)
