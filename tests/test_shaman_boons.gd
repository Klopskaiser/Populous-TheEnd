extends TestBase

## Boni der Schamaninnen (Phase 10n, Nutzervorgabe 2026-12-11), Schritt 4 und 5:
## Harpie (Werkstatt, Feuerrammenwerkstatt, Werft und Ausbildungshalle doppelt so
## schnell, ab Beginn alle 30 s 2 Holz am Reinkarnationsplatz, solange sie lebt) und
## Fuchsmagierin (Ritualkammer doppelt so schnell, +1,5 Mana/s solange sie lebt, kein
## Kill-Bonus fuer den Toeter, Wiederbelebung nach 10 s). Die klassische Schamanin bleibt
## bei allen Werten wie vor 10n.

const TICK: float = 0.5
## Training buildings are let in and measured with finer ticks: the fox mage's
## chamber is done after 0.5 s, so a 0.5 s tick would finish the sacrifice inside
## the very tick that admits the brave.
const FINE_TICK: float = 0.05
const MEASURE_TICK: float = 0.1
const MAX_TICKS: int = 800

const SITE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const HALL_SCENE: PackedScene = preload("res://scenes/buildings/training_hall.tscn")
const CHAMBER_SCENE: PackedScene = preload("res://scenes/buildings/ritual_chamber.tscn")
const WARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const RAM_WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/fire_ram_workshop.tscn")
const WHARF_SCENE: PackedScene = preload("res://scenes/buildings/airship_wharf.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")


## A spell that only collects charges (pattern test_spells.gd).
class DummySpell extends Spell:
	func _init(p_id: StringName, cost: float, p_max: int) -> void:
		id = p_id
		charge_cost = cost
		max_charges = p_max

	func execute(_tribe: Tribe, _target: Vector3, _ctx: SpellContext) -> bool:
		return true


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world(kind: StringName) -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	tribe.shaman_kind = kind
	var enemy: Tribe = Tribe.new(1)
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
	return {"td": td, "nav": nav, "tribe": tribe, "enemy": enemy, "unit_manager": um,
		"bm": bm, "tm": tm, "wpm": wpm, "commands": tc}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tm.free()
	w.bm.free()
	w.unit_manager.free()
	w.wpm.free()


## Orders one brave into the building and ticks until it is inside (trainee).
func _admit(w: Dictionary, building: TrainingBuilding) -> bool:
	var brave: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
		w.nav.cell_to_world(Vector2i(30, 38))) as Brave
	w.commands.order_train(building, [brave] as Array[Unit])
	for i in range(MAX_TICKS):
		if building.trainee == brave:
			return true
		for unit in w.unit_manager.units.duplicate():
			if is_instance_valid(unit):
				unit.tick(FINE_TICK)
		building.tick(FINE_TICK)
	return false


## One tick with a trainee inside: how far the timer went and what it cost.
func _one_training_tick(w: Dictionary, building: TrainingBuilding) -> Dictionary:
	var timer_before: float = building._train_timer
	var debt_before: float = w.tribe.upkeep_debt()
	building.tick(MEASURE_TICK)
	return {"timer": timer_before - building._train_timer,
		"mana": w.tribe.upkeep_debt() - debt_before}


# --- Speed table ----------------------------------------------------------------

func test_building_speed_per_shaman() -> void:
	var classic: Tribe = Tribe.new(0)
	var harpy: Tribe = Tribe.new(0)
	harpy.shaman_kind = ShamanKind.HARPY
	var fox: Tribe = Tribe.new(0)
	fox.shaman_kind = ShamanKind.FOX_MAGE
	for kind in [&"workshop", &"fireram_workshop", &"airship_wharf", &"training_hall",
			&"ritual_chamber", &"warrior_camp", &"temple", &"firewarrior_camp", &"forester"]:
		check(classic.building_speed(kind) == 1.0, "classic: %s at normal speed" % kind)
	for kind in [&"workshop", &"fireram_workshop", &"airship_wharf", &"training_hall"]:
		check(harpy.building_speed(kind) == 2.0, "harpy: %s twice as fast" % kind)
		check(fox.building_speed(kind) == 1.0, "fox mage: %s at normal speed" % kind)
	check(fox.building_speed(&"ritual_chamber") == 2.0, "fox mage: ritual chamber twice as fast")
	check(harpy.building_speed(&"ritual_chamber") == 1.0 and harpy.building_speed(&"warrior_camp") == 1.0,
		"harpy: the other buildings stay")
	var hall: Building = HALL_SCENE.instantiate() as Building
	check(hall.work_speed() == 1.0, "a building without a tribe works at normal speed")
	hall.tribe = harpy
	check(hall.work_speed() == 2.0, "the hall of a harpy tribe works twice as fast")
	hall.free()


# --- Harpy ---------------------------------------------------------------------

func test_harpy_trains_technicians_in_half_the_time_and_mana() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.HARPY]:
		var w: Dictionary = _make_world(kind)
		var hall: TrainingBuilding = w.bm.place(HALL_SCENE, w.tribe, Vector2i(30, 30), 0, true) \
			as TrainingBuilding
		check(_admit(w, hall), "%s: the brave goes in" % kind)
		var step: Dictionary = _one_training_tick(w, hall)
		var speed: float = 2.0 if kind == ShamanKind.HARPY else 1.0
		check(is_equal_approx(step.timer, MEASURE_TICK * speed),
			"%s: the timer runs %.0fx (%.2f s per tick)" % [kind, speed, step.timer])
		check(is_equal_approx(step.mana, Balance.TRAINING_MANA_PER_BUILDING * MEASURE_TICK),
			"%s: mana still flows per second (%.2f)" % [kind, step.mana])
		check(is_equal_approx(hall.training_time / speed,
			Balance.TRAINING_HALL_TRAINING_TIME / speed),
			"%s: a technician takes %.1f s" % [kind, hall.training_time / speed])
		_free_world(w)
	check(is_equal_approx(Balance.TRAINING_HALL_TRAINING_TIME / 2.0, 3.5),
		"the harpy's technician: 3.5 s")


func test_harpy_workshops_count_double_worker_seconds() -> void:
	for scene in [WORKSHOP_SCENE, RAM_WORKSHOP_SCENE, WHARF_SCENE]:
		for kind in [ShamanKind.CLASSIC, ShamanKind.HARPY]:
			var w: Dictionary = _make_world(kind)
			var ws: Workshop = w.bm.place(scene, w.tribe, Vector2i(30, 30), 0, true) as Workshop
			var worker_scene: PackedScene = TECHNICIAN_SCENE if ws is AirshipWharf else BRAVE_SCENE
			var b: Brave = w.unit_manager.spawn_unit(worker_scene, 0, ws.edge_spawn_position()) as Brave
			check(ws.accepts_worker(b), "%s takes this worker" % ws.asset_kind())
			ws.reserve_slot(b)
			b.job = ws
			b.workshop_inside = true
			ws.current_product = ws.pick_product()
			ws.production_active = true
			ws.work_done = 0.0
			ws.tick(TICK)
			var speed: float = 2.0 if kind == ShamanKind.HARPY else 1.0
			check(is_equal_approx(ws.work_done, TICK * speed),
				"%s %s: one worker adds %.2f worker-seconds per tick" % [kind, ws.asset_kind(), ws.work_done])
			_free_world(w)


## Nutzervorgabe 2026-12-21: ab Beginn (0:30, 1:00 …), nicht erst ab Minute 3.
func test_harpy_brings_wood_from_the_start_while_she_lives() -> void:
	var w: Dictionary = _make_world(ShamanKind.HARPY)
	var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe, Vector2i(30, 30), 0, true)
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(50, 0, 50))
	var t: float = 0.0
	while t < Balance.HARPY_WOOD_INTERVAL - TICK:
		site.tick(TICK)
		t += TICK
	check(w.wpm.total_wood() == 0, "no wood before 0:30 (%.1f s)" % t)
	site.tick(TICK)
	t += TICK
	check(w.wpm.total_wood() == Balance.HARPY_WOOD_AMOUNT, "2 wood at 0:30 (%d)" % w.wpm.total_wood())
	var near: int = w.wpm.wood_in_radius(site.center_world(), 8.0)
	check(near == Balance.HARPY_WOOD_AMOUNT, "the wood lies at the circle")
	while t < 2.0 * Balance.HARPY_WOOD_INTERVAL - TICK:
		site.tick(TICK)
		t += TICK
	check(w.wpm.total_wood() == Balance.HARPY_WOOD_AMOUNT, "nothing more before 1:00")
	site.tick(TICK)
	t += TICK
	check(w.wpm.total_wood() == 2 * Balance.HARPY_WOOD_AMOUNT, "2 more at 1:00")
	# Dead: no wood, and the dead time does not count towards the next drop.
	shaman.take_damage(99999)
	check(not w.tribe.shaman_alive(), "she is dead")
	for i in range(int(Balance.SHAMAN_RESPAWN_TIME / TICK) - 4):
		site.tick(TICK)
	check(w.wpm.total_wood() == 2 * Balance.HARPY_WOOD_AMOUNT, "no wood while she is dead")
	_free_world(w)


func test_other_shamans_bring_no_wood() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.FOX_MAGE]:
		var w: Dictionary = _make_world(kind)
		var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe, Vector2i(30, 30), 0, true)
		w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(50, 0, 50))
		for i in range(int(240.0 / TICK)):
			site.tick(TICK)
		check(w.wpm.total_wood() == 0, "%s: no wood at the circle" % kind)
		_free_world(w)


func test_the_wood_clock_is_saved() -> void:
	var w: Dictionary = _make_world(ShamanKind.HARPY)
	var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe, Vector2i(30, 30), 0, true)
	site.age = 200.0
	site.wood_timer = 12.5
	var d: Dictionary = GameSnapshot._capture_building(site, {}, {})
	var s: Array = d.get("site", [])
	check(s.size() == 5 and float(s[3]) == 200.0 and float(s[4]) == 12.5,
		"the site saves its clock and the wood timer (%s)" % [s])
	_free_world(w)


# --- Fox mage ------------------------------------------------------------------

func test_fox_mage_ritual_chamber_twice_as_fast() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.FOX_MAGE]:
		var w: Dictionary = _make_world(kind)
		var chamber: RitualChamber = w.bm.place(CHAMBER_SCENE, w.tribe, Vector2i(30, 30), 0, true) \
			as RitualChamber
		check(_admit(w, chamber), "%s: the brave goes in" % kind)
		var step: Dictionary = _one_training_tick(w, chamber)
		var speed: float = 2.0 if kind == ShamanKind.FOX_MAGE else 1.0
		check(is_equal_approx(step.timer, MEASURE_TICK * speed), "%s: the timer runs %.0fx" % [kind, speed])
		check(is_equal_approx(step.mana, chamber.training_mana_rate() * MEASURE_TICK),
			"%s: 1.2 mana/s while a brave is inside" % kind)
		_free_world(w)
	check(is_equal_approx(Balance.RITUAL_CHAMBER_TRAINING_TIME / 2.0
		* Balance.TRAINING_MANA_PER_BUILDING * Balance.RITUAL_CHAMBER_MANA_MULT, 0.6),
		"a sacrifice of the fox mage costs 0.6 mana")


func test_fox_mage_mana_only_while_she_lives() -> void:
	var w: Dictionary = _make_world(ShamanKind.FOX_MAGE)
	for i in range(10):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(20 + i, 20)))
	var base_without: float = w.tribe.mana_population() * Balance.MANA_BASE_RATE
	check(is_equal_approx(w.tribe.mana_rate(), base_without), "no shaman yet: no bonus")
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(50, 0, 50))
	var base: float = w.tribe.mana_population() * Balance.MANA_BASE_RATE
	check(is_equal_approx(w.tribe.mana_rate(), base + Balance.FOX_MAGE_MANA_RATE),
		"alive: +1.5 mana/s (%.2f)" % w.tribe.mana_rate())
	shaman.take_damage(99999)
	check(is_equal_approx(w.tribe.mana_rate(), w.tribe.mana_population() * Balance.MANA_BASE_RATE),
		"dead: the bonus is gone")
	var classic: Tribe = Tribe.new(2)
	check(classic.shaman_mana_rate() == 0.0, "the classic shaman brings no mana")
	_free_world(w)


func test_fox_mage_death_pays_no_kill_bonus() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.FOX_MAGE]:
		var w: Dictionary = _make_world(kind)
		var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(50, 0, 50))
		var killer: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(51, 0, 50))
		var spell: DummySpell = DummySpell.new(&"dummy", 1000.0, 10)
		w.enemy.set_spells([spell] as Array[Spell])
		shaman.take_damage(9999, killer)
		check(shaman.state == Unit.State.DEAD, "%s: she died" % kind)
		if kind == ShamanKind.FOX_MAGE:
			check(spell.charges == 0 and spell.charge_mana == 0.0, "fox mage: the killer gets nothing")
		else:
			check(spell.charges > 0 or spell.charge_mana > 0.0, "classic: the killer gets the bonus")
		_free_world(w)


func test_fox_mage_returns_after_ten_seconds() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.FOX_MAGE]:
		var w: Dictionary = _make_world(kind)
		var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe, Vector2i(30, 30), 0, true)
		var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(50, 0, 50))
		site.tick(TICK)
		shaman.take_damage(99999)
		site.tick(TICK)
		var expected: float = 10.0 if kind == ShamanKind.FOX_MAGE else 20.0
		check(site.respawn_pending and is_equal_approx(site.respawn_remaining(), expected),
			"%s: back after %.0f s (%.1f)" % [kind, expected, site.respawn_remaining()])
		var t: float = 0.0
		while not w.tribe.shaman_alive() and t < 60.0:
			site.tick(TICK)
			t += TICK
		check(w.tribe.shaman_alive() and absf(t - expected) <= TICK,
			"%s: reincarnated after %.1f s" % [kind, t])
		_free_world(w)


# --- Werewolf (Schritt 3) --------------------------------------------------------

const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/temple.tscn")
const FIRE_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/firewarrior_camp.tscn")
const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")


func test_speed_table_for_werewolf_and_lamia() -> void:
	var wolf: Tribe = Tribe.new(0)
	wolf.shaman_kind = ShamanKind.WEREWOLF
	var lamia: Tribe = Tribe.new(0)
	lamia.shaman_kind = ShamanKind.LAMIA
	check(wolf.building_speed(&"warrior_camp") == 2.0 and wolf.building_speed(&"forester") == 2.0,
		"werewolf: barracks and forester twice as fast")
	check(wolf.building_speed(&"temple") == 1.0 and wolf.building_speed(&"workshop") == 1.0,
		"werewolf: the rest stays")
	check(lamia.building_speed(&"temple") == 2.0 and lamia.building_speed(&"firewarrior_camp") == 2.0,
		"lamia: temple and fire temple twice as fast")
	check(lamia.building_speed(&"warrior_camp") == 1.0 and lamia.building_speed(&"forester") == 1.0,
		"lamia: the rest stays")
	var forester: Building = FORESTER_SCENE.instantiate() as Building
	forester.tribe = wolf
	check(forester.work_speed() == 2.0, "the werewolf's forester plants twice as fast")
	forester.free()


func test_training_speed_for_werewolf_and_lamia() -> void:
	var cases: Array = [
		[ShamanKind.WEREWOLF, WARRIOR_CAMP_SCENE, 2.0], [ShamanKind.CLASSIC, WARRIOR_CAMP_SCENE, 1.0],
		[ShamanKind.LAMIA, TEMPLE_SCENE, 2.0], [ShamanKind.CLASSIC, TEMPLE_SCENE, 1.0],
		[ShamanKind.LAMIA, FIRE_CAMP_SCENE, 2.0], [ShamanKind.WEREWOLF, FIRE_CAMP_SCENE, 1.0],
	]
	for c in cases:
		var w: Dictionary = _make_world(c[0])
		var b: TrainingBuilding = w.bm.place(c[1], w.tribe, Vector2i(30, 30), 0, true) as TrainingBuilding
		check(_admit(w, b), "%s %s: the brave goes in" % [c[0], b.asset_kind()])
		var step: Dictionary = _one_training_tick(w, b)
		check(is_equal_approx(step.timer, MEASURE_TICK * float(c[2])),
			"%s %s: the timer runs %.0fx" % [c[0], b.asset_kind(), c[2]])
		check(is_equal_approx(step.mana, Balance.TRAINING_MANA_PER_BUILDING * MEASURE_TICK),
			"%s %s: mana per second unchanged" % [c[0], b.asset_kind()])
		_free_world(w)


func test_werewolf_life_speed_and_strength() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.WEREWOLF]:
		var w: Dictionary = _make_world(kind)
		var shaman: Shaman = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(50, 0, 50)) as Shaman
		var wolf: bool = kind == ShamanKind.WEREWOLF
		var hp: int = 300 if wolf else 240
		var speed: float = 4.6 if wolf else 4.0
		check(shaman.max_health == hp and shaman.health == hp, "%s: %d life, full" % [kind, hp])
		check(is_equal_approx(shaman.speed, speed), "%s: %.1f m/s" % [kind, shaman.speed])
		check(is_equal_approx(w.unit_manager.soa_speed[shaman._idx], speed),
			"%s: the move kernel walks her at %.1f m/s too" % [kind, speed])
		check(is_equal_approx(shaman.melee_strength(), 4.0 if wolf else 2.0),
			"%s: melee x%.1f" % [kind, shaman.melee_strength()])
		# Respawned: the new one gets the same.
		shaman.take_damage(99999)
		var again: Shaman = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(52, 0, 50)) as Shaman
		check(again.max_health == hp and again.health == hp and is_equal_approx(again.speed, speed),
			"%s: the reincarnated shaman has the same stats" % kind)
		_free_world(w)


func test_hurt_werewolf_keeps_her_life_on_apply() -> void:
	var shaman: Shaman = Shaman.new()
	shaman.apply_kind(ShamanKind.WEREWOLF)
	check(shaman.max_health == 300 and shaman.health == 300, "a fresh werewolf is full")
	shaman.health = 250
	shaman.apply_kind(ShamanKind.WEREWOLF)
	check(shaman.health == 250, "a hurt one stays hurt (a loaded save restores life afterwards)")
	shaman.free()


func test_werewolf_heals_even_in_a_fight() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.WEREWOLF]:
		var w: Dictionary = _make_world(kind)
		var shaman: Shaman = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(50, 0, 50)) as Shaman
		shaman.health = 200
		shaman._no_combat_timer = 0.0   # just fought
		shaman._tick_regen(1.0)
		var expected: int = 203 if kind == ShamanKind.WEREWOLF else 200
		check(shaman.health == expected, "%s: %d life after 1 s in combat (%d)" % [kind, expected, shaman.health])
		check(shaman._has_pending_buff_work() == (kind == ShamanKind.WEREWOLF),
			"%s: hurt, she %s the kernel hold" % [kind, "refuses" if kind == ShamanKind.WEREWOLF else "may take"])
		shaman.health = shaman.max_health
		check(not shaman._has_pending_buff_work(), "%s: at full life the hold is fine" % kind)
		# Out of combat both heal 5/s; the werewolf adds her 3.
		shaman.health = 200
		shaman._no_combat_timer = 100.0
		shaman._regen_frac = 0.0
		shaman._always_regen_frac = 0.0
		shaman._tick_regen(1.0)
		var out: int = 208 if kind == ShamanKind.WEREWOLF else 205
		check(shaman.health == out, "%s: %d life after 1 s out of combat (%d)" % [kind, out, shaman.health])
		_free_world(w)


# --- Lamia (Schritt 5b) ---------------------------------------------------------

func test_lamia_tribe_heals_faster_out_of_combat() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.LAMIA]:
		var w: Dictionary = _make_world(kind)
		var brave: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(40, 0, 40)) as Brave
		brave.health = 20
		brave._no_combat_timer = 0.0
		brave._tick_regen(1.0)
		check(brave.health == 20, "%s: no healing right after a fight" % kind)
		brave._no_combat_timer = 100.0
		brave._tick_regen(1.0)
		var expected: int = 28 if kind == ShamanKind.LAMIA else 25
		check(brave.health == expected, "%s: %d life after 1 s out of combat (%d)" % [kind, expected, brave.health])
		brave.counts_population = false   # what golems and vehicles are
		check(is_equal_approx(brave._out_of_combat_regen_rate(), Balance.REGEN_RATE),
			"%s: units outside the population get no bonus" % kind)
		brave.counts_population = true
		var enemy: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(60, 0, 60)) as Brave
		check(is_equal_approx(enemy._out_of_combat_regen_rate(), Balance.REGEN_RATE),
			"%s: the other tribe heals normally" % kind)
		_free_world(w)


func test_lamia_resists_conversion() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.LAMIA]:
		var w: Dictionary = _make_world(kind)
		var brave: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(40, 0, 40)) as Brave
		var preacher: Unit = w.unit_manager.spawn_unit(PREACHER_SCENE, 1, Vector3(42, 0, 40))
		check(brave.begin_conversion(preacher, 4.0), "%s: the sermon starts" % kind)
		var expected: float = 6.0 if kind == ShamanKind.LAMIA else 4.0
		check(is_equal_approx(brave.conversion_time, expected),
			"%s: conversion takes %.1f s (%.1f)" % [kind, expected, brave.conversion_time])
		_free_world(w)
