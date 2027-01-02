extends TestBase

## Tierzucht (Natur-Richtung, user spec 2026-12-20 night): 25 wood, three brave slots (six, then five until 2026-12-21),
## 3 wood and 30 worker-seconds per meat, a wood store of 25 in front (five pile slots),
## at most 10 meat on the rack (model nodes meat_01..10). Each meat gives 10 housed hut
## workers 90 s of more breeding (+50 % below 200 followers, else +35 %), not stacking;
## new meat is taken from the racks while people are uncovered.

const TICK: float = 0.1
const MAX_TICKS: int = 6000

const FARM_SCENE: PackedScene = preload("res://scenes/buildings/animal_farm.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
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
	return {"td": td, "nav": nav, "tribe": tribe, "unit_manager": um,
		"building_manager": bm, "tree_manager": tm, "wood_pile_manager": wpm}


func _free_world(w: Dictionary) -> void:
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


func _staffed_farm(w: Dictionary, crew: int, cell: Vector2i = Vector2i(60, 60)) -> AnimalFarm:
	var farm: AnimalFarm = w.building_manager.place(FARM_SCENE, w.tribe, cell, 0, true) as AnimalFarm
	for i in range(crew):
		var b: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			farm.entrance_world() + Vector3(1.0 + i * 0.4, 0.0, 1.0)) as Brave
		b.order_workshop(farm)
	return farm


## A hut with `crew` braves inside.
func _hut(w: Dictionary, cell: Vector2i, crew: int) -> Hut:
	var hut: Hut = w.building_manager.place(HUT_SCENE, w.tribe, cell, 0, true) as Hut
	hut.upgrade_stage = Balance.HUT_CREW_PER_STAGE.size() - 1   # six places
	for i in range(crew):
		hut.admit_crew(w.unit_manager.spawn_unit(BRAVE_SCENE, 0, hut.center_world()))
	return hut


func test_values() -> void:
	var farm: AnimalFarm = FARM_SCENE.instantiate() as AnimalFarm
	check(farm.wood_cost == 20 and not farm.builds_with_boards(), "the farm costs 20 wood")
	check(farm.worker_slots() == 3 and farm.footprint == Vector2i(7, 5), "3 workers, 7 x 5")
	check(farm.product_wood() == 3 and is_equal_approx(farm.work_per_product(), 30.0),
		"3 wood and 30 worker-seconds per meat")
	check(farm.stock_target() == 25 and AnimalFarm.MEAT_STORAGE == 10,
		"25 wood in store, 10 meat on the rack")
	farm.free()
	var t: Tribe = Tribe.new(0)
	check(not t.building_unlocked(&"animal_farm"), "the farm needs a finished forester")


func test_farm_turns_wood_into_meat() -> void:
	var w: Dictionary = _make_world()
	var farm: AnimalFarm = _staffed_farm(w, 4)
	check(farm.occupants.size() == 3, "three of four braves take the three slots")
	w.wood_pile_manager.deposit(farm.delivery_point(), 9)
	var ticks: int = 0
	while farm.meat < 3 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(farm.meat == 3, "9 wood became 3 meat (%d after %d ticks)" % [farm.meat, ticks])
	check(w.wood_pile_manager.total_wood() == 0, "the wood is used up")
	# Three workers: 10 s per meat -> about 30 s plus walking in.
	check(float(ticks) * TICK < 50.0, "three workers are quick (%.1f s)" % (float(ticks) * TICK))
	_free_world(w)


func test_restaffed_farm_repairs_then_fetches_and_produces() -> void:
	var w: Dictionary = _make_world()
	var farm: AnimalFarm = _staffed_farm(w, 3)
	farm.take_damage(50)
	w.wood_pile_manager.deposit(farm.delivery_point(), 2)
	w.wood_pile_manager.deposit(farm.delivery_point() + Vector3(10, 0, 0), 5)
	for i in range(5):
		_tick_world(w)
	var crew: Array[Brave] = farm.occupants.duplicate()
	for i in range(crew.size()):
		farm.eject_worker(0)
	for b in crew:
		b.order_workshop(farm)
	for i in range(600):
		_tick_world(w)
	check(farm.health == farm.max_health, "the crew can use the entrance wood for repairs")
	check(farm.inside_count() == 3, "all three workers return to the farm")
	check(farm.meat == 2, "one wood repaired the farm and six became meat")
	_free_world(w)


func test_damaged_farm_keeps_crew_until_wood_is_available() -> void:
	var w: Dictionary = _make_world()
	var farm: AnimalFarm = _staffed_farm(w, 1)
	farm.take_damage(50)
	for i in range(50):
		_tick_world(w)
	check(farm.wood_stalled and farm.inside_count() == 1, "the worker waits inside without wood")
	w.wood_pile_manager.deposit(farm.delivery_point() + Vector3(10, 0, 0), 4)
	for i in range(800):
		_tick_world(w)
	check(farm.health == farm.max_health and farm.meat == 1, "fetch and production resume unaided")
	_free_world(w)


func test_nearby_farms_do_not_carry_each_others_stock_back_and_forth() -> void:
	var w: Dictionary = _make_world()
	var a: AnimalFarm = _staffed_farm(w, 3)
	var b: AnimalFarm = _staffed_farm(w, 3, Vector2i(70, 60))
	w.wood_pile_manager.deposit(a.delivery_point() + Vector3(5, 0, 10), 30)
	for i in range(600):
		_tick_world(w)
	check(a.meat > 0 and b.meat > 0, "both farms produce from the shared supply")
	_free_world(w)


func test_wood_goes_onto_the_slots_and_rack_fills_up() -> void:
	var w: Dictionary = _make_world()
	var farm: AnimalFarm = _staffed_farm(w, 1)
	farm.paused = true
	w.wood_pile_manager.deposit(farm.delivery_point(), 25)
	for i in range(20):
		_tick_world(w)
	check(farm.stored_wood() == 25, "25 wood lie on the slots (%d)" % farm.stored_wood())
	check(farm._slot_piles.size() == 5, "on all five slots")
	for pile in farm._slot_piles:
		check(not pile.clickable and pile.no_merge, "the slot piles are the farm's own")
	farm.paused = false
	farm.meat = AnimalFarm.MEAT_STORAGE
	for i in range(300):
		_tick_world(w)
	check(farm.stored_wood() == 25 and not farm.production_active, "a full rack takes no wood")
	_free_world(w)


## Destroyed (user spec 2026-12-20 spät): the wood on the slots and the wood of the
## meat in progress stay in the world; the stored meat is lost.
func test_destroyed_farm_leaves_its_wood_and_loses_the_meat() -> void:
	var w: Dictionary = _make_world()
	var farm: AnimalFarm = _staffed_farm(w, 2)
	w.wood_pile_manager.deposit(farm.delivery_point(), 10)
	var ticks: int = 0
	while not farm.production_active and ticks < 400:
		_tick_world(w)
		ticks += 1
	farm.meat = 4
	var on_slots: int = farm.stored_wood()
	check(farm.production_active and on_slots == 10 - Balance.ANIMAL_FARM_WOOD_PER_MEAT,
		"meat in progress, %d wood on the slots" % on_slots)
	farm.destroy()
	check(w.wood_pile_manager.total_wood() == 10, "all 10 wood are still in the world (%d)" % \
		w.wood_pile_manager.total_wood())
	check(farm.meat == 0, "the stored meat is gone")
	_free_world(w)


func test_meat_buff_covers_ten_people_each() -> void:
	var w: Dictionary = _make_world()
	var t: Tribe = w.tribe
	var farm: AnimalFarm = _staffed_farm(w, 0)
	var hut_a: Hut = _hut(w, Vector2i(40, 40), 6)
	var hut_b: Hut = _hut(w, Vector2i(40, 50), 6)
	var hut_c: Hut = _hut(w, Vector2i(50, 40), 6)
	check(t.housed_breeders() == 18, "18 people live in the huts")
	var base: float = hut_a._spawn_rate_factor()
	check(is_equal_approx(base, 6.0), "without meat the rate is the crew count")
	farm.meat = 5
	t.tick_meat(0.1)
	check(t.meat_buffs.size() == 2 and farm.meat == 3,
		"two meat cover the 18 people (%d buffs, %d left)" % [t.meat_buffs.size(), farm.meat])
	check(is_equal_approx(t.meat_breeding_bonus, 0.75), "+75 %% for a small tribe (%.2f)" % t.meat_breeding_bonus)
	check(is_equal_approx(hut_a._spawn_rate_factor(), 10.5), "a hut of six breeds like 10.5")
	t.tick_meat(30.0)
	check(t.meat_buffs.size() == 2 and farm.meat == 3, "no stacking: nothing more is taken")
	t.tick_meat(61.0)   # 91 s: both buffs ran out -> two new ones from the rack
	check(t.meat_buffs.size() == 2 and farm.meat == 1, "expired buffs pull new meat (%d left)" % farm.meat)
	t.tick_meat(91.0)
	check(t.meat_buffs.size() == 1 and farm.meat == 0, "the last meat covers ten")
	check(is_equal_approx(t.meat_breeding_bonus, 0.75 * 10.0 / 18.0),
		"so only that share gets the bonus (%.3f)" % t.meat_breeding_bonus)
	t.tick_meat(91.0)
	check(t.meat_buffs.is_empty() and is_equal_approx(t.meat_breeding_bonus, 0.0),
		"no meat, no bonus")
	hut_b.free()
	hut_c.free()
	_free_world(w)


func test_big_tribe_gets_50_percent() -> void:
	var w: Dictionary = _make_world()
	var t: Tribe = w.tribe
	var farm: AnimalFarm = _staffed_farm(w, 0)
	_hut(w, Vector2i(40, 40), 6)
	for cell in [Vector2i(40, 50), Vector2i(50, 40), Vector2i(50, 50), Vector2i(30, 40),
			Vector2i(30, 50)]:
		_hut(w, cell, 0)   # room for everyone: a full tribe would pause the meat
	for i in range(200):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(30.0 + float(i % 20), 5.0,
			80.0 + float(i / 20)))
	check(t.population() >= 200, "200 followers or more (%d)" % t.population())
	farm.meat = 1
	t.tick_meat(0.1)
	check(t.population() < t.housing_capacity(), "still room (%d/%d)" % [t.population(),
		t.housing_capacity()])
	check(is_equal_approx(t.meat_breeding_bonus, 0.5), "+50 %% from 200 on (%.2f)" % t.meat_breeding_bonus)
	_free_world(w)


## User spec 2026-12-21: while the tribe is full the huts breed nothing, so the meat is
## not burnt: running buffs stand still and no new meat leaves the rack.
func test_meat_rests_while_the_tribe_is_full() -> void:
	var w: Dictionary = _make_world()
	var t: Tribe = w.tribe
	var farm: AnimalFarm = _staffed_farm(w, 0)
	var hut: Hut = _hut(w, Vector2i(40, 40), 6)
	farm.meat = 4
	t.tick_meat(0.1)
	check(t.meat_buffs.size() == 1 and farm.meat == 3, "one meat covers the six")
	var left: float = t.meat_buffs[0]
	for i in range(Balance.HUT_CAPACITY_PER_STAGE[4] - t.population()):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(30.0 + float(i % 20), 5.0,
			80.0 + float(i / 20)))
	check(t.population() >= t.housing_capacity() and t.meat_paused(),
		"the tribe is full (%d/%d)" % [t.population(), t.housing_capacity()])
	check(hut.production_progress() < 0.0, "the hut breeds nothing")
	t.tick_meat(200.0)
	check(t.meat_buffs.size() == 1 and is_equal_approx(t.meat_buffs[0], left) and farm.meat == 3,
		"the buff stands still and no meat is taken (%d buffs, %d left)" % [t.meat_buffs.size(),
		farm.meat])
	check(Sidebar.meat_buff_text(t).contains("ruht"), "the info line says it rests: %s" % \
		Sidebar.meat_buff_text(t))
	_hut(w, Vector2i(50, 50), 0)   # new room: the buff runs on
	check(not t.meat_paused(), "room again")
	t.tick_meat(10.0)
	check(is_equal_approx(t.meat_buffs[0], left - 10.0), "the buff counts down again (%.1f)" % \
		t.meat_buffs[0])
	_free_world(w)


## The animals (user spec 2026-12-20 night): at work the deer graze, one monkey hops and
## the other swings its tail; without work or paused they all lie asleep, still.
func test_animals_graze_hop_and_sleep() -> void:
	var model: Node3D = (load("res://assets/models/buildings/animal_farm.glb") as PackedScene).instantiate()
	var look: AnimalFarmLook = AnimalFarmLook.new()
	look.bind(model)
	check(look.has_animals(), "the model has the animal nodes")
	for a in AnimalFarmLook.ANIMALS:
		check(model.find_child(a + AnimalFarmLook.SLEEP_SUFFIX, true, false) != null,
			"%s has a sleeping pose" % a)
	# Asleep: only the sleeping animals, everything at rest.
	look.apply(3.0, false)
	for a in AnimalFarmLook.ANIMALS:
		var awake: Node3D = model.find_child(a, true, false) as Node3D
		var asleep: Node3D = model.find_child(a + AnimalFarmLook.SLEEP_SUFFIX, true, false) as Node3D
		check(not awake.visible and asleep.visible, "%s sleeps" % a)
	var head: Node3D = model.find_child("tier_reh_1_kopf", true, false) as Node3D
	check(head.basis.is_equal_approx(Basis.IDENTITY), "a sleeping deer does not nod")
	# Awake: the awake animals, heads going down to graze, monkey hopping, tail swinging.
	var hopper: Node3D = model.find_child(AnimalFarmLook.HOPPER, true, false) as Node3D
	var rest_y: float = hopper.position.y
	var head_min: float = 0.0
	var hop_max: float = 0.0
	var tail_max: float = 0.0
	var tail: Node3D = model.find_child(AnimalFarmLook.TAIL, true, false) as Node3D
	var t: float = 0.0
	while t < 12.0:
		look.apply(t, true)
		head_min = minf(head_min, head.basis.get_euler().z)
		hop_max = maxf(hop_max, hopper.position.y - rest_y)
		tail_max = maxf(tail_max, absf(tail.basis.get_euler().x))
		t += 0.05
	for a in AnimalFarmLook.ANIMALS:
		var awake: Node3D = model.find_child(a, true, false) as Node3D
		var asleep: Node3D = model.find_child(a + AnimalFarmLook.SLEEP_SUFFIX, true, false) as Node3D
		check(awake.visible and not asleep.visible, "%s is awake at work" % a)
	check(head_min < -1.3, "the deer's head goes down to the grass (%.2f rad)" % head_min)
	check(hop_max > 0.2 and hop_max <= AnimalFarmLook.HOP_HEIGHT + 0.001,
		"the monkey hops (%.2f m)" % hop_max)
	check(tail_max > 0.25 and tail_max < deg_to_rad(25.0), "the tail swings (%.2f rad)" % tail_max)
	# Back asleep: monkey seated again, tail still.
	look.apply(13.0, false)
	check(is_equal_approx(hopper.position.y, rest_y), "the monkey sits down to sleep")
	check(tail.basis.is_equal_approx(Basis.IDENTITY), "the tail lies still")
	# The skeleton hid the hull: no animals at all.
	(model.find_child(AnimalFarmLook.MAIN_MESH, true, false) as Node3D).visible = false
	look.apply(0.0, true)
	for a in AnimalFarmLook.ANIMALS:
		check(not (model.find_child(a, true, false) as Node3D).visible, "%s is gone with the hull" % a)
	look.free()
	model.free()


## The pose curves: grazing between head up and muzzle on the ground, hops with rests.
func test_graze_and_hop_curves() -> void:
	check(AnimalFarmLook.graze_weight(0.0, false) == 0.0, "no grazing asleep")
	var top: float = 0.0
	for i in range(200):
		top = maxf(top, AnimalFarmLook.graze_weight(float(i) * 0.05))
		check(AnimalFarmLook.graze_weight(float(i) * 0.05) <= 1.0, "grazing never overshoots")
	check(top >= 0.99, "the muzzle reaches the ground")
	check(AnimalFarmLook.hop_height(AnimalFarmLook.HOP_COUNT * AnimalFarmLook.HOP_TIME + 0.5) == 0.0,
		"the monkey rests between hops")


# --- Hunted meat (plans/10p stage 4, user spec 2026-12-21) ------------------------------

## Three full huts (18 people) and nothing else: room for 135, so nothing rests.
func _hunt_world() -> Dictionary:
	var w: Dictionary = _make_world()
	for cell in [Vector2i(40, 40), Vector2i(40, 50), Vector2i(50, 40)]:
		_hut(w, cell, 6)
	return w


func _fill_up(w: Dictionary, count: int) -> void:
	for i in range(count):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(30.0 + float(i % 20), 5.0,
			80.0 + float(i / 20)))


func test_a_delivery_is_a_buff_at_once_and_ends_after_90_s() -> void:
	var w: Dictionary = _hunt_world()
	var t: Tribe = w.tribe
	t.deliver_hunt_meat()
	check(t.hunt_buffs.size() == 1 and t.meat_buffs.is_empty(), "one animal, one hunt buff")
	check(is_equal_approx(t.meat_breeding_bonus, 0.25 * 10.0 / 18.0),
		"+25 %% for ten of 18 at once, before any tick (%.3f)" % t.meat_breeding_bonus)
	t.deliver_hunt_meat()
	check(is_equal_approx(t.meat_breeding_bonus, 0.25), "two cover all 18: +25 %% (%.3f)" % \
		t.meat_breeding_bonus)
	var hut: Hut = null
	for b in t.buildings:
		if b is Hut:
			hut = b
	check(is_equal_approx(hut._spawn_rate_factor(), 7.5), "a hut of six breeds like 7.5")
	t.tick_meat(89.0)
	check(t.hunt_buffs.size() == 2 and is_equal_approx(t.meat_breeding_bonus, 0.25), "still on after 89 s")
	t.tick_meat(1.1)
	check(t.hunt_buffs.is_empty() and is_equal_approx(t.meat_breeding_bonus, 0.0), "gone after 90 s")
	_free_world(w)


func test_hunted_meat_gives_25_percent_to_a_big_tribe_too() -> void:
	var w: Dictionary = _hunt_world()
	var t: Tribe = w.tribe
	for cell in [Vector2i(50, 50), Vector2i(30, 40), Vector2i(30, 50)]:
		_hut(w, cell, 0)   # room for everyone
	_fill_up(w, 200)
	check(t.population() >= Balance.MEAT_BONUS_POPULATION and not t.meat_paused(),
		"a big tribe with room (%d/%d)" % [t.population(), t.housing_capacity()])
	t.deliver_hunt_meat()
	t.deliver_hunt_meat()
	t.tick_meat(0.1)
	check(is_equal_approx(t.meat_breeding_bonus, 0.25), "+25 %% as well (%.3f)" % t.meat_breeding_bonus)
	_free_world(w)


## Farm meat covers first, hunted meat the rest — and it never keeps farm meat on the rack.
func test_farm_meat_covers_first_and_hunted_meat_the_rest() -> void:
	var w: Dictionary = _hunt_world()
	var t: Tribe = w.tribe
	var farm: AnimalFarm = _staffed_farm(w, 0)
	farm.meat = 1
	t.tick_meat(0.1)
	t.deliver_hunt_meat()
	check(t.meat_buffs.size() == 1 and t.hunt_buffs.size() == 1, "one of each")
	check(is_equal_approx(t.meat_breeding_bonus, (10.0 * 0.75 + 8.0 * 0.25) / 18.0),
		"ten at +75 %%, eight at +25 %% (%.3f)" % t.meat_breeding_bonus)
	check(Sidebar.meat_buff_text(t).contains("10/18") and Sidebar.hunt_buff_text(t).contains("8/18"),
		"a line each: %s | %s" % [Sidebar.meat_buff_text(t), Sidebar.hunt_buff_text(t)])
	farm.meat = 1
	t.tick_meat(0.1)
	check(farm.meat == 0 and t.meat_buffs.size() == 2, "the rack still serves those on hunted meat")
	check(is_equal_approx(t.meat_breeding_bonus, 0.75), "nobody counts twice (%.3f)" % t.meat_breeding_bonus)
	check(t.hunt_buffs.size() == 1, "the hunt buff runs on in the background")
	_free_world(w)


## User spec 2026-12-22: with everyone covered, meat renews the oldest hunt buff.
func test_hunted_meat_renews_the_oldest_buff_when_everyone_is_covered() -> void:
	var w: Dictionary = _hunt_world()
	var t: Tribe = w.tribe
	t.deliver_hunt_meat()
	t.tick_meat(30.0)
	t.deliver_hunt_meat()
	t.tick_meat(20.0)
	check(is_equal_approx(t.hunt_buffs[0], 40.0) and is_equal_approx(t.hunt_buffs[1], 70.0),
		"two buffs cover all 18, 40 s and 70 s left (%s)" % t.hunt_buffs)
	t.deliver_hunt_meat()
	check(t.hunt_buffs.size() == 2 and is_equal_approx(t.hunt_buffs[0], 90.0)
		and is_equal_approx(t.hunt_buffs[1], 70.0), "the oldest is back at 90 s, no third one (%s)" % t.hunt_buffs)
	t.deliver_hunt_meat()
	check(is_equal_approx(t.hunt_buffs[1], 90.0), "the next meat renews the other one (%s)" % t.hunt_buffs)
	check(is_equal_approx(t.meat_breeding_bonus, 0.25), "the bonus itself does not grow")
	_free_world(w)


func test_hunted_meat_beside_farm_meat_renews_and_is_forfeited_when_the_farm_feeds_all() -> void:
	var w: Dictionary = _hunt_world()
	var t: Tribe = w.tribe
	var farm: AnimalFarm = _staffed_farm(w, 0)
	farm.meat = 1
	t.tick_meat(0.1)
	t.deliver_hunt_meat()
	t.tick_meat(20.0)
	t.deliver_hunt_meat()
	check(t.meat_buffs.size() == 1 and t.hunt_buffs.size() == 1 and is_equal_approx(t.hunt_buffs[0], 90.0),
		"farm meat for ten, the hunt buff of the other eight is renewed (%s)" % t.hunt_buffs)
	farm.meat = 1
	t.tick_meat(10.0)
	check(t.meat_buffs.size() == 2, "now farm meat covers all")
	var left: float = t.hunt_buffs[0]
	t.deliver_hunt_meat()
	check(t.hunt_buffs.size() == 1 and is_equal_approx(t.hunt_buffs[0], left), "forfeited: nothing renewed")
	check(t.hunt_meat_delivered == 3, "though it counts as delivered")
	_free_world(w)
	var empty: Tribe = Tribe.new(0)
	empty.deliver_hunt_meat()
	check(empty.hunt_buffs.is_empty(), "without hut people there is no buff either")


func test_hunted_meat_rests_but_still_counts_while_the_tribe_is_full() -> void:
	var w: Dictionary = _hunt_world()
	var t: Tribe = w.tribe
	t.deliver_hunt_meat()
	t.tick_meat(20.0)
	var left: float = t.hunt_buffs[0]
	check(is_equal_approx(left, 70.0), "70 s left (%.1f)" % left)
	_fill_up(w, t.housing_capacity() - t.population())
	check(t.meat_paused(), "the tribe is full")
	t.tick_meat(200.0)
	check(t.hunt_buffs.size() == 1 and is_equal_approx(t.hunt_buffs[0], left), "the clock stands still")
	t.deliver_hunt_meat()
	check(t.hunt_buffs.size() == 2, "meat brought now covers the uncovered eight")
	t.deliver_hunt_meat()
	check(t.hunt_buffs.size() == 2 and is_equal_approx(t.hunt_buffs[0], 90.0), "the next one renews the oldest")
	check(Sidebar.hunt_buff_text(t).contains("ruht"), "the line says it rests: %s" % \
		Sidebar.hunt_buff_text(t))
	_hut(w, Vector2i(50, 50), 0)
	t.tick_meat(10.0)
	check(is_equal_approx(t.hunt_buffs[0], 80.0), "with new room it runs on")
	_free_world(w)


func test_hunt_buffs_survive_the_snapshot_and_old_saves_load() -> void:
	var t: Tribe = Tribe.new(0)
	t.meat_buffs = PackedFloat32Array([12.5])
	t.hunt_buffs = PackedFloat32Array([80.0, 33.5])
	var d: Dictionary = GameSnapshot._capture_tribe(t)
	var r: Tribe = Tribe.new(0)
	GameSnapshot._restore_tribe(r, d)
	check(r.hunt_buffs == t.hunt_buffs and r.meat_buffs == t.meat_buffs, "both kinds are restored")
	d.erase("hunt_buffs")   # a save from before stage 4
	var old: Tribe = Tribe.new(0)
	GameSnapshot._restore_tribe(old, d)
	check(old.hunt_buffs.is_empty() and old.meat_buffs == t.meat_buffs, "an old save loads without them")


func test_hunted_meat_is_explained() -> void:
	check(Handbook.buildings_page().contains("+25 % Nachwuchs")
		and Handbook.buildings_page().contains("den ältesten Jagdbonus wieder auf 90 s"), "handbook")
	check(TechTree.node_tooltip(TechTree.node_by_id(&"animal_farm")).contains("+25 % Nachwuchs")
		and TechTree.page_text().contains(TechTree.hunt_note()), "tech tree")


## The info line of the farm, the huts (only with a buff) and the reincarnation site.
func test_the_sidebar_shows_hunted_meat_on_its_own_line() -> void:
	var w: Dictionary = _hunt_world()
	var t: Tribe = w.tribe
	var farm: AnimalFarm = _staffed_farm(w, 0)
	var hut: Hut = _hut(w, Vector2i(50, 50), 0)
	var site: Building = w.building_manager.place(
		load("res://scenes/buildings/reincarnation_site.tscn"), t, Vector2i(80, 40), 0, true)
	var bar: Sidebar = Sidebar.new()
	check(String(bar._crew_view(farm)["info"]).ends_with("Kein Fleisch-Bonus\nKein Jagdfleisch-Bonus"),
		"farm without meat: %s" % bar._crew_view(farm)["info"])
	check(not String(bar._crew_view(hut)["info"]).contains("Jagdfleisch"), "hut: no line without a buff")
	t.deliver_hunt_meat()
	for b in [farm, hut, site]:
		var line: String = String(bar._crew_view(b)["info"]).get_slice("\n",
			String(bar._crew_view(b)["info"]).get_slice_count("\n") - 1)
		check(line == "Jagdfleisch-Bonus +14 % für 10/18 Leute", "%s: %s" % [b.name, line])
	bar.free()
	_free_world(w)
