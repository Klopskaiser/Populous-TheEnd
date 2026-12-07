extends TestBase

## "Mit Technikern besetzen" (user spec 2026-12-07): a button on own vehicles. The
## tribe's free technicians nearby swap places with the crew's non-technicians and
## fill free slots up to the maximum — only while the vehicle is not fighting.

const TICK: float = 0.05
const MAX_TICKS: int = 4000

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const AIRSHIP_SCENE: PackedScene = preload("res://scenes/units/airship.tscn")


func _make_world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var enemy: Tribe = Tribe.new(1)
	# No automatic backfill: the tests watch exactly what the button does.
	tribe.auto_recrew_vehicles = false
	enemy.auto_recrew_vehicles = false
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe, enemy] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	return {"td": td, "nav": nav, "tribe": tribe, "enemy": enemy,
		"unit_manager": um, "building_manager": bm, "tree_manager": tm,
		"wood_pile_manager": wpm, "commands": tc}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _tick_world(w: Dictionary, ticks: int = 1) -> void:
	for t in range(ticks):
		w.building_manager.tick(TICK)
		for u in w.unit_manager.units.duplicate():
			if is_instance_valid(u):
				u.tick(TICK)
		w.unit_manager.tick(TICK)


func _spawn(w: Dictionary, scene: PackedScene, at: Vector3, tribe_id: int = 0) -> Unit:
	return w.unit_manager.spawn_unit(scene, tribe_id, at)


## Boards `scene` onto the vehicle and ticks until it actually serves.
func _board(w: Dictionary, vehicle: CrewedVehicle, scene: PackedScene) -> Unit:
	var u: Unit = _spawn(w, scene, vehicle.position + Vector3(1.0, 0.0, 0.0))
	u.order_crew(vehicle)
	var ticks: int = 0
	while not u.siege_boarded and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return u


## `count` idle technicians on a small arc `dist` metres from the vehicle.
func _technicians_near(w: Dictionary, vehicle: CrewedVehicle, count: int,
		dist: float = 6.0) -> Array[Unit]:
	var out: Array[Unit] = []
	for i in range(count):
		var a: float = float(i) * 0.35
		out.append(_spawn(w, TECHNICIAN_SCENE,
			vehicle.position + Vector3(cos(a) * dist, 0.0, sin(a) * dist)))
	return out


func _kinds(vehicle: CrewedVehicle) -> Dictionary:
	var k: Dictionary = {}
	for m in vehicle.crew:
		if is_instance_valid(m):
			k[m.unit_kind()] = int(k.get(m.unit_kind(), 0)) + 1
	return k


func test_technicians_replace_the_crew_and_fill_up() -> void:
	var w: Dictionary = _make_world()
	var cat: CrewedVehicle = _spawn(w, SIEGE_SCENE, w.nav.cell_to_world(Vector2i(40, 40))) as CrewedVehicle
	var b1: Unit = _board(w, cat, BRAVE_SCENE)
	var b2: Unit = _board(w, cat, BRAVE_SCENE)
	var wa: Unit = _board(w, cat, WARRIOR_SCENE)
	var techs: Array[Unit] = _technicians_near(w, cat, 4)
	var spot: Vector3 = techs[0].position
	check(cat.technician_swap_count() == 4, "3 swaps + 1 free slot = 4 technicians wanted")
	var sent: int = w.commands.order_crew_technicians(w.tribe, cat)
	check(sent == 4, "all four technicians are sent (got %d)" % sent)
	check(_kinds(cat).get(&"technician", 0) == 4 and cat.crew.size() == 4,
		"the crew is four technicians now: %s" % str(_kinds(cat)))
	for m in [b1, b2, wa]:
		check(m.siege_engine == null and not (m in cat.crew), "%s left the crew" % m.unit_kind())
	check(b1.state == Unit.State.MOVE, "a replaced brave walks off")
	_tick_world(w, 400)
	check(b1.position.distance_to(spot) < 2.0,
		"to where its technician stood (%.1f m off)" % b1.position.distance_to(spot))
	check(cat.technician_crew_count() == 4, "and the technicians board and serve")
	_free_world(w)


func test_fills_up_to_max_crew_only() -> void:
	var w: Dictionary = _make_world()
	var cat: CrewedVehicle = _spawn(w, SIEGE_SCENE, w.nav.cell_to_world(Vector2i(40, 40))) as CrewedVehicle
	_board(w, cat, TECHNICIAN_SCENE)
	var techs: Array[Unit] = _technicians_near(w, cat, 8)
	check(w.commands.order_crew_technicians(w.tribe, cat) == cat.max_crew - 1,
		"only the five free slots are filled")
	check(cat.crew.size() == cat.max_crew, "full crew")
	var left: int = 0
	for t in techs:
		if t.siege_engine == null:
			left += 1
	check(left == 3, "the other three technicians stay where they are")
	check(cat.technician_swap_count() == 0, "a full technician crew: nothing left to do")
	_free_world(w)


func test_fewer_technicians_replace_braves_first() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn(w, AIRSHIP_SCENE, w.nav.cell_to_world(Vector2i(40, 40))) as Airship
	var fw: Unit = _board(w, ship, FIREWARRIOR_SCENE)
	var br: Unit = _board(w, ship, BRAVE_SCENE)
	var sh: Unit = _board(w, ship, SHAMAN_SCENE)
	var wa: Unit = _board(w, ship, WARRIOR_SCENE)
	var full: int = ship.crew.size()
	# Fill the remaining deck so no slot is free: only swaps can happen.
	while ship.crew.size() < ship.max_crew:
		_board(w, ship, WARRIOR_SCENE)
	_technicians_near(w, ship, 2)
	check(full == 4, "setup: four passengers")
	check(w.commands.order_crew_technicians(w.tribe, ship) == 2, "two technicians, two swaps")
	check(not (br in ship.crew), "the brave goes first")
	check(fw in ship.crew, "the deck gunner stays")
	check(sh in ship.crew, "the shaman is never swapped out")
	check(br.state != Unit.State.CREW and br.siege_engine == null,
		"the airship sets the replaced passenger down instead")
	check(not (wa in ship.crew), "the first warrior gives up the second place")
	_free_world(w)


func test_refused_in_combat() -> void:
	var w: Dictionary = _make_world()
	var cat: CrewedVehicle = _spawn(w, SIEGE_SCENE, w.nav.cell_to_world(Vector2i(40, 40))) as CrewedVehicle
	var br: Unit = _board(w, cat, BRAVE_SCENE)
	_technicians_near(w, cat, 2)
	var foe: Unit = _spawn(w, WARRIOR_SCENE, cat.position + Vector3(10.0, 0.0, 0.0), 1)
	cat.attack_target = foe
	check(cat.is_in_combat(), "a vehicle with an attack target fights")
	check(w.commands.order_crew_technicians(w.tribe, cat) == 0, "no swap while fighting")
	check(br in cat.crew and cat.crew.size() == 1, "the crew is unchanged")
	cat.attack_target = null
	br.crew_action_anim = &""
	br._in_melee = true
	check(cat.is_in_combat(), "a crew member in melee counts as fighting too")
	br._in_melee = false
	check(not cat.is_in_combat(), "calm again")
	check(w.commands.order_crew_technicians(w.tribe, cat) == 2, "now the swap works")
	_free_world(w)


func test_only_free_own_technicians_in_range() -> void:
	var w: Dictionary = _make_world()
	var cat: CrewedVehicle = _spawn(w, SIEGE_SCENE, w.nav.cell_to_world(Vector2i(40, 40))) as CrewedVehicle
	var other: CrewedVehicle = _spawn(w, SIEGE_SCENE, w.nav.cell_to_world(Vector2i(44, 40))) as CrewedVehicle
	_board(w, cat, BRAVE_SCENE)
	var busy: Unit = _board(w, other, TECHNICIAN_SCENE)
	_technicians_near(w, cat, 1, Balance.VEHICLE_TECH_SWAP_RADIUS + 3.0)   # too far
	_spawn(w, TECHNICIAN_SCENE, cat.position + Vector3(0.0, 0.0, 5.0), 1)   # enemy
	check(cat.technician_swap_candidates().is_empty(),
		"crewing another vehicle, out of range or foreign: no candidate")
	check(cat.technician_swap_count() == 0, "so the button has nothing to do")
	check(busy in other.crew, "the other vehicle keeps its technician")
	var enemy_cat: CrewedVehicle = _spawn(w, SIEGE_SCENE,
		w.nav.cell_to_world(Vector2i(40, 46)), 1) as CrewedVehicle
	_technicians_near(w, enemy_cat, 2)
	check(w.commands.order_crew_technicians(w.tribe, enemy_cat) == 0,
		"only for the tribe's own vehicles")
	_free_world(w)
