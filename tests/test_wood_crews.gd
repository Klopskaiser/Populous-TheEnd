extends TestBase

## Keine Obergrenze fuer Holz-Braves (Nutzerreport 2026-12-21): "die Anzahl der Braves,
## die Holz tragen, scheint begrenzt; Rechtsklick auf das Saegewerk zum Bretterabholen
## klappt nicht; Holz bleibt liegen, wenn ich Braves auf liegendes Holz schicke."
##
##  * Baustelle/Ausbau/Reparatur/Werkstatt: wer keinen der Arbeitsplaetze mehr bekommt
##    (Building.MAX_WORKERS, Workshop-Plaetze), traegt als Zulieferer Holz heran,
##    solange das Gebaeude welches braucht, statt nur hinzulaufen.
##  * Saegewerk mit Brettern im Lager: wer keinen freien Platz bekommt, traegt sie
##    hinaus (vorher nur bei vollem Lager).
##  * Rechtsklick auf einen Stapel: die Braves verteilen sich auf die Stapel daneben
##    (je Stapel so viele, wie er Ladungen hat), statt alle zum selben zu laufen.

const TICK: float = 0.1
const MAX_TICKS: int = 1500

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/temple.tscn")
const SAWMILL_SCENE: PackedScene = preload("res://scenes/buildings/sawmill.tscn")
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


func _run(w: Dictionary, until: Callable) -> int:
	for i in range(MAX_TICKS):
		w.unit_manager.tick_units(TICK)
		w.unit_manager.tick(TICK)
		w.building_manager.tick(TICK)
		if until.call():
			return i
	return MAX_TICKS


func _braves(w: Dictionary, n: int, at: Vector3) -> Array[Unit]:
	var out: Array[Unit] = []
	for i in range(n):
		out.append(w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			at + Vector3(float(i % 5), 0.0, float(i / 5))))
	return out


func test_a_full_site_turns_the_extra_braves_into_carriers() -> void:
	var w: Dictionary = _make_world()
	var site: Building = w.building_manager.place(TEMPLE_SCENE, w.tribe, Vector2i(40, 40), 0,
		false)
	for i in range(4):
		w.wood_pile_manager.deposit(Vector3(20.0 + 3.0 * i, 5.0, 20.0), 5)
	var n: int = Building.MAX_WORKERS + 3
	var braves: Array[Unit] = _braves(w, n, site.center_world() + Vector3(12.0, 0.0, 0.0))
	check(w.commands.order_build(braves, site) == n, "alle %d Braves nehmen den Befehl an" % n)
	var workers: int = 0
	var carriers: int = 0
	for b in braves:
		if (b as Brave).job == site:
			workers += 1
		elif (b as Brave).has_supply_job():
			carriers += 1
	check(workers == Building.MAX_WORKERS, "die Arbeitsplaetze sind voll (%d)" % workers)
	check(carriers == 3, "die uebrigen tragen Holz heran statt nur hinzulaufen (%d)" % carriers)
	_free_world(w)


func test_no_carriers_for_a_paid_site() -> void:
	var w: Dictionary = _make_world()
	var site: Building = w.building_manager.place(TEMPLE_SCENE, w.tribe, Vector2i(40, 40), 0,
		false)
	# The whole price already lies at the entrance: nothing left to carry.
	w.wood_pile_manager.deposit(site.delivery_point(), 5)
	w.wood_pile_manager.deposit(site.delivery_point(), 5)
	w.wood_pile_manager.deposit(site.delivery_point(), 5)
	var braves: Array[Unit] = _braves(w, Building.MAX_WORKERS + 2,
		site.center_world() + Vector3(12.0, 0.0, 0.0))
	w.commands.order_build(braves, site)
	for b in braves:
		check(not (b as Brave).has_supply_job(), "ein bezahlter Bau bekommt keine Zulieferer")
	_free_world(w)


func test_carriers_split_the_missing_wood() -> void:
	var w: Dictionary = _make_world()
	var site: Building = w.building_manager.place(TEMPLE_SCENE, w.tribe, Vector2i(40, 40), 0,
		false)
	# A stock far from the site so every trip is a real walk.
	for i in range(6):
		w.wood_pile_manager.deposit(Vector3(20.0 + 3.0 * i, 5.0, 20.0), 5)
	var braves: Array[Unit] = _braves(w, Building.MAX_WORKERS + 10,
		site.center_world() + Vector3(12.0, 0.0, 0.0))
	w.commands.order_build(braves, site)
	var ticks: int = _run(w, func() -> bool: return site.wood_needed_total() <= 0)
	check(ticks < MAX_TICKS, "der Bau ist mit Zulieferern bezahlt (%d Ticks)" % ticks)
	var lying: int = w.wood_pile_manager.wood_in_radius(site.delivery_point(),
		Building.ABSORB_RADIUS)
	check(lying <= Brave.CARRY_CAPACITY * 2,
		"und es liegt kaum ueberzaehliges Holz am Bau (%d)" % lying)
	_free_world(w)


func test_sawmill_with_boards_and_a_full_crew_lets_the_rest_haul() -> void:
	var w: Dictionary = _make_world()
	var sm: Sawmill = w.building_manager.place(SAWMILL_SCENE, w.tribe, Vector2i(60, 60), 0,
		true) as Sawmill
	var crew: Array[Unit] = _braves(w, Balance.SAWMILL_WORKER_SLOTS,
		sm.entrance_world() + Vector3(2.0, 0.0, 2.0))
	w.commands.order_workshop(crew, sm)
	sm.store_boards(6)
	check(not sm.store_full(), "das Lager ist NICHT voll (6 Bretter)")
	var extra: Array[Unit] = _braves(w, 2, sm.entrance_world() + Vector3(-3.0, 0.0, 3.0))
	w.commands.order_workshop(extra, sm)
	for b in extra:
		check((b as Brave).board_haul_mill() == sm, "wer keinen Platz bekommt, holt Bretter ab")
	var ticks: int = _run(w, func() -> bool: return sm.stored_boards() == 0)
	check(ticks < MAX_TICKS, "das Lager wird geleert (%d Ticks)" % ticks)
	_free_world(w)


func test_sawmill_with_a_free_slot_still_takes_workers() -> void:
	var w: Dictionary = _make_world()
	var sm: Sawmill = w.building_manager.place(SAWMILL_SCENE, w.tribe, Vector2i(60, 60), 0,
		true) as Sawmill
	sm.store_boards(6)
	var braves: Array[Unit] = _braves(w, Balance.SAWMILL_WORKER_SLOTS + 1,
		sm.entrance_world() + Vector3(2.0, 0.0, 2.0))
	w.commands.order_workshop(braves, sm)
	var joined: int = 0
	var hauling: int = 0
	for b in braves:
		if (b as Brave).job == sm:
			joined += 1
		elif (b as Brave).board_haul_mill() == sm:
			hauling += 1
	check(joined == Balance.SAWMILL_WORKER_SLOTS, "freie Plaetze werden besetzt (%d)" % joined)
	check(hauling == 1, "der Rest traegt die Bretter (%d)" % hauling)
	_free_world(w)


func test_pickup_spreads_over_the_heap() -> void:
	var w: Dictionary = _make_world()
	w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(80, 80), 0, true)
	var piles: Array[WoodPile] = []
	for i in range(3):
		var at: Vector3 = Vector3(40.0 + 2.5 * i, 5.0, 40.0)
		w.wood_pile_manager.deposit(at, 5)
		piles.append(w.wood_pile_manager.nearest_pile(at))
	check(w.wood_pile_manager.piles.size() == 3, "drei getrennte Stapel")
	var braves: Array[Unit] = _braves(w, 9, Vector3(44.0, 5.0, 46.0))
	check(w.commands.order_pickup(braves, piles[0]) == 9, "alle nehmen den Befehl an")
	var per_pile: Dictionary = {}
	for b in braves:
		var p = (b as Brave).task_pile
		per_pile[p] = int(per_pile.get(p, 0)) + 1
	for p in piles:
		check(int(per_pile.get(p, 0)) == 3, "je Stapel drei Braves (%d)" % int(per_pile.get(p, 0)))
	var ticks: int = _run(w, func() -> bool: return w.wood_pile_manager.total_wood() == 0)
	check(ticks < MAX_TICKS, "kein Holz bleibt liegen (%d Ticks)" % ticks)
	_free_world(w)


func test_a_brave_at_an_emptied_pile_takes_the_next_one() -> void:
	var w: Dictionary = _make_world()
	w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(80, 80), 0, true)
	w.wood_pile_manager.deposit(Vector3(40.0, 5.0, 40.0), 2)
	var clicked: WoodPile = w.wood_pile_manager.nearest_pile(Vector3(40.0, 5.0, 40.0))
	w.wood_pile_manager.deposit(Vector3(43.0, 5.0, 40.0), 2)
	var brave: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(40.0, 5.0, 48.0)) as Brave
	brave.order_pickup(clicked)
	# Someone else takes the clicked pile first.
	w.wood_pile_manager.take_from_pile(clicked, 2)
	var ticks: int = _run(w, func() -> bool: return brave.carried_wood > 0)
	check(ticks < MAX_TICKS, "er nimmt den Nachbarstapel")
	check(w.wood_pile_manager.total_wood() == 0, "und laesst nichts liegen")
	_free_world(w)


func test_pickup_never_sweeps_wood_at_a_building() -> void:
	var w: Dictionary = _make_world()
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(40, 40), 0, true)
	w.wood_pile_manager.deposit(hut.delivery_point(), 5)
	var away: Vector3 = hut.delivery_point() + Vector3(0.0, 0.0, 6.0)
	w.wood_pile_manager.deposit(away, 5)
	var clicked: WoodPile = w.wood_pile_manager.nearest_pile(away)
	var brave: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, away + Vector3(3.0, 0.0, 0.0)) as Brave
	var heap: Array[WoodPile] = brave.pickup_heap(clicked.position, false)
	check(heap.size() == 1 and heap[0] == clicked,
		"der Stapel an der Huette gehoert nicht zum geklickten Haufen (%d)" % heap.size())
	_free_world(w)
