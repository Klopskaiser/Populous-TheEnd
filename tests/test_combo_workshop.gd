extends TestBase

## Combination workshops, technician wharf and building prerequisites (user spec
## 2026-12-11): the Werkstatt builds catapults + fire rams, the wharf airships +
## flaks; tribe-wide production switches; alternation / cap skip; the wharf is
## manned by technicians only (who fell trees for it); the wharf needs a standing
## training hall, the ritual chamber a temple or fire temple.

const TICK: float = 0.1
const MAX_TICKS: int = 4000

const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const WHARF_SCENE: PackedScene = preload("res://scenes/buildings/airship_wharf.tscn")
const FIRERAM_WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/fire_ram_workshop.tscn")
const TRAINING_HALL_SCENE: PackedScene = preload("res://scenes/buildings/training_hall.tscn")
const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/temple.tscn")
const FIREWARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/firewarrior_camp.tscn")
const RITUAL_CHAMBER_SCENE: PackedScene = preload("res://scenes/buildings/ritual_chamber.tscn")
const WATCHTOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")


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
	return {"td": td, "nav": nav, "tribe": tribe0, "tribe1": tribe1,
		"unit_manager": um, "building_manager": bm, "tree_manager": tm,
		"wood_pile_manager": wpm, "commands": tc}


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


func _house(w: Dictionary, ws: Workshop, scene: PackedScene) -> Brave:
	var b: Brave = w.unit_manager.spawn_unit(
		scene, 0, ws.entrance_world() + Vector3(1.0, 0.0, 1.0)) as Brave
	b.order_workshop(ws)
	var ticks: int = 0
	while b.job == ws and not b.workshop_inside and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return b


## Produces until `count` vehicles of the shop rolled out (each pending one is
## removed from the pad), returns their kinds in order.
func _produce(w: Dictionary, ws: Workshop, count: int) -> Array[StringName]:
	var kinds: Array[StringName] = []
	var ticks: int = 0
	while kinds.size() < count and ticks < MAX_TICKS:
		if ws.stock_wood() < 10:
			w.wood_pile_manager.deposit(ws.delivery_point(), 10)
		_tick_world(w)
		ticks += 1
		var e = ws.pending_engine
		if e != null and is_instance_valid(e):
			kinds.append(e.unit_kind())
			ws.pending_engine = null
			e.position += Vector3(0.0, 0.0, 30.0 + 6.0 * float(kinds.size()))
	return kinds


# --- Product choice --------------------------------------------------------------------

func test_product_kinds() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = w.building_manager.place(
		WORKSHOP_SCENE, w.tribe, Vector2i(40, 40), 0, true) as Workshop
	var wharf: AirshipWharf = w.building_manager.place(
		WHARF_SCENE, w.tribe, Vector2i(70, 70), 0, true) as AirshipWharf
	var old: FireRamWorkshop = w.building_manager.place(
		FIRERAM_WORKSHOP_SCENE, w.tribe, Vector2i(40, 70), 0, true) as FireRamWorkshop
	check(ws.product_kinds() == ([&"siege", &"fireram"] as Array[StringName]),
		"the workshop builds catapults and fire rams")
	check(wharf.product_kinds() == ([&"airship", &"flak"] as Array[StringName]),
		"the wharf builds airships and flaks")
	check(old.product_kinds() == ([&"fireram"] as Array[StringName]),
		"an old fire-ram workshop keeps building fire rams")
	check(Workshop.wood_for_kind(&"flak") == 6, "a flak costs 6 wood")
	# Alternation, switches, caps.
	ws.last_product = &"siege"
	check(ws.pick_product() == &"fireram", "both on: after a catapult a fire ram")
	ws.last_product = &"fireram"
	check(ws.pick_product() == &"siege", "and after a fire ram a catapult")
	w.tribe.produce_fire_rams = false
	check(ws.pick_product() == &"siege", "fire rams switched off: catapults only")
	w.tribe.produce_fire_rams = true
	w.tribe.max_catapults = 0
	ws.last_product = &"fireram"
	check(ws.pick_product() == &"fireram", "catapults at their cap: fire rams")
	w.tribe.max_fire_rams = 0
	ws.current_product = ws.pick_product()
	check(ws.product_cap_reached(), "both at their cap: production waits")
	w.tribe.max_catapults = 3
	w.tribe.produce_catapults = false
	w.tribe.max_fire_rams = 3
	w.tribe.produce_fire_rams = false
	ws.current_product = ws.pick_product()
	check(ws.product_cap_reached(), "both switched off: production waits")
	_free_world(w)


## A real production run alternates (workshop: catapult, fire ram, catapult).
func test_workshop_alternates_in_production() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = w.building_manager.place(
		WORKSHOP_SCENE, w.tribe, Vector2i(60, 40), 0, true) as Workshop
	for i in range(3):
		_house(w, ws, BRAVE_SCENE)
	var kinds: Array[StringName] = _produce(w, ws, 3)
	check(kinds == ([&"siege", &"fireram", &"siege"] as Array[StringName]),
		"catapult, fire ram, catapult (got %s)" % [kinds])
	_free_world(w)


# --- Technician wharf ------------------------------------------------------------------

func test_wharf_takes_technicians_only() -> void:
	var w: Dictionary = _make_world()
	var wharf: AirshipWharf = w.building_manager.place(
		WHARF_SCENE, w.tribe, Vector2i(60, 60), 0, true) as AirshipWharf
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, wharf.entrance_world() + Vector3(1.0, 0.0, 1.0)) as Brave
	brave.order_workshop(wharf)
	check(brave.job != wharf and wharf.occupants.is_empty(), "a brave is turned away")
	var tech: Brave = _house(w, wharf, TECHNICIAN_SCENE)
	check(tech.workshop_inside, "a technician is housed in the wharf")
	check(tech.can_gather_wood(), "a wharf technician may fell trees")
	var ws: Workshop = w.building_manager.place(
		WORKSHOP_SCENE, w.tribe, Vector2i(30, 30), 0, true) as Workshop
	var other: Brave = w.unit_manager.spawn_unit(
		TECHNICIAN_SCENE, 0, ws.entrance_world() + Vector3(1.0, 0.0, 1.0)) as Brave
	other.order_workshop(ws)
	check(other.job != ws, "the workshop stays a brave's job")
	check(not other.can_gather_wood(), "a technician elsewhere still fells no trees")
	# Production: airship, then flak.
	_house(w, wharf, TECHNICIAN_SCENE)
	var kinds: Array[StringName] = _produce(w, wharf, 2)
	check(kinds == ([&"airship", &"flak"] as Array[StringName]),
		"the wharf builds an airship, then a flak (got %s)" % [kinds])
	_free_world(w)


# --- Prerequisites ---------------------------------------------------------------------

func test_prerequisites_must_stand() -> void:
	var w: Dictionary = _make_world()
	var t: Tribe = w.tribe
	check(not t.building_unlocked(&"airship_wharf"), "no training hall: wharf locked")
	check(not t.building_unlocked(&"ritual_chamber"), "no watchtower: ritual chamber locked")
	check(not t.building_unlocked(&"watchtower"), "no temple: watchtower locked")
	check(t.building_unlocked(&"workshop"), "the workshop has no prerequisite")
	check(w.commands.place_building(t, WHARF_SCENE, Vector2i(30, 30)) == null,
		"placing a wharf is refused")
	# A hall that is still a construction site does not count.
	var site: Building = w.building_manager.place(
		TRAINING_HALL_SCENE, t, Vector2i(60, 30), 0, false)
	check(site.under_construction and not t.building_unlocked(&"airship_wharf"),
		"a hall under construction does not unlock the wharf")
	var hall: Building = w.building_manager.place(
		TRAINING_HALL_SCENE, t, Vector2i(70, 30), 0, true)
	check(t.building_unlocked(&"airship_wharf"), "a finished hall unlocks the wharf")
	var wharf: Building = w.commands.place_building(t, WHARF_SCENE, Vector2i(30, 60))
	check(wharf != null, "now the wharf can be placed")
	hall.take_damage(99999)
	for i in range(3):
		_tick_world(w)
	check(not t.building_unlocked(&"airship_wharf"), "the hall fell: locked again")
	check(is_instance_valid(wharf) and wharf.health > 0, "the wharf placed before stays")
	# Mana path (2026-12-21): temple OR fire temple -> watchtower -> ritual chamber.
	w.building_manager.place(FIREWARRIOR_CAMP_SCENE, t, Vector2i(80, 60), 0, true)
	check(t.building_unlocked(&"watchtower"), "a fire temple unlocks the watchtower")
	check(not t.building_unlocked(&"ritual_chamber"), "but not the ritual chamber")
	var t1: Tribe = w.tribe1
	w.building_manager.place(TEMPLE_SCENE, t1, Vector2i(80, 90), 0, true)
	check(t1.building_unlocked(&"watchtower"), "so does a temple")
	check(w.commands.place_building(t1, WATCHTOWER_SCENE, Vector2i(96, 90)) != null,
		"and the watchtower can be placed")
	check(not t1.building_unlocked(&"ritual_chamber"), "a tower site does not unlock the chamber")
	w.building_manager.place(WATCHTOWER_SCENE, t1, Vector2i(96, 70), 0, true)
	check(t1.building_unlocked(&"ritual_chamber"), "a finished watchtower unlocks the chamber")
	check(w.commands.place_building(t1, RITUAL_CHAMBER_SCENE, Vector2i(60, 90)) != null,
		"and the chamber can be placed")
	_free_world(w)


# --- AI and savegame -------------------------------------------------------------------

func test_ai_ladder_and_caps() -> void:
	check(AIState.wharf_rung({}) == &"training_hall", "AI: a training hall before the wharf")
	check(AIState.wharf_rung({"training_hall": 1}) == &"",
		"AI: no wharf while the hall is still being built")
	check(AIState.wharf_rung({"training_hall": 1, "training_hall_ready": 1}) == &"airship_wharf",
		"AI: the wharf once the hall stands")
	check(AIState.vehicle_caps(0).has(&"flaks"), "AI sets a flak cap")


func test_switches_survive_the_snapshot() -> void:
	var t: Tribe = Tribe.new(0)
	t.produce_fire_rams = false
	t.produce_flaks = false
	t.max_flaks = 7
	var d: Dictionary = GameSnapshot._capture_tribe(t)
	var r: Tribe = Tribe.new(0)
	GameSnapshot._restore_tribe(r, d)
	check(r.produce_catapults and not r.produce_fire_rams and r.produce_airships \
		and not r.produce_flaks, "the production switches are restored")
	check(r.max_flaks == 7, "the flak cap is restored")
