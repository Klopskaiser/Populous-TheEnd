extends TestBase

## Boni der Schamaninnen (Phase 10n, Nutzervorgabe 2026-12-11), Schritt 4 und 5:
## Harpie (Werkstatt, Feuerrammenwerkstatt, Werft, Dampfmaschinenhalle und Ausbildungshalle doppelt so
## schnell, ab Beginn alle 30 s 2 Holz am Reinkarnationsplatz, solange sie lebt) und
## Fuchsmagierin (Ritualkammer doppelt so schnell, +1,5 Mana/s solange sie lebt,
## Wiederbelebung nach 10 s). Die klassische Schamanin bleibt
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
const STEAM_FACTORY_SCENE: PackedScene = preload("res://scenes/buildings/steam_factory.tscn")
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
	check(harpy.building_speed(&"steam_factory") == 2.0 and fox.building_speed(&"steam_factory") == 1.0
		and harpy.building_speed(&"sawmill") == 1.0, "harpy: the steam factory too, not the sawmill")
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
	for scene in [WORKSHOP_SCENE, RAM_WORKSHOP_SCENE, WHARF_SCENE, STEAM_FACTORY_SCENE]:
		for kind in [ShamanKind.CLASSIC, ShamanKind.HARPY]:
			var w: Dictionary = _make_world(kind)
			var ws: Workshop = w.bm.place(scene, w.tribe, Vector2i(30, 30), 0, true) as Workshop
			var worker_scene: PackedScene = TECHNICIAN_SCENE if ws is AirshipWharf or ws is SteamFactory \
				else BRAVE_SCENE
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


func test_fox_mage_death_pays_the_kill_bonus_like_every_shaman() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.FOX_MAGE]:
		var w: Dictionary = _make_world(kind)
		var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(50, 0, 50))
		var killer: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(51, 0, 50))
		var spell: DummySpell = DummySpell.new(&"dummy", 1000.0, 10)
		w.enemy.set_spells([spell] as Array[Spell])
		shaman.take_damage(9999, killer)
		check(shaman.state == Unit.State.DEAD, "%s: she died" % kind)
		check(spell.charges > 0 or spell.charge_mana > 0.0, "%s: the killer gets the bonus" % kind)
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
		var speed: float = 4.8 if wolf else 4.0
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


func _tick_units(w: Dictionary, seconds: float) -> void:
	for i in range(int(round(seconds / FINE_TICK))):
		w.unit_manager.tick_units(FINE_TICK)


func test_werewolf_heals_by_kills() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.WEREWOLF]:
		var w: Dictionary = _make_world(kind)
		var wolf: bool = kind == ShamanKind.WEREWOLF
		var shaman: Shaman = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(50, 0, 50)) as Shaman
		shaman.health = 100
		shaman._no_combat_timer = 0.0
		shaman._tick_regen(1.0)
		check(shaman.health == 100, "%s: no healing in a fight without a kill" % kind)
		var foe: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(70, 0, 50))
		foe.take_damage(9999, shaman)
		check(foe.state == Unit.State.DEAD, "%s: the foe is dead" % kind)
		check(shaman.health == (110 if wolf else 100), "%s: %d life right after the kill" % [kind, shaman.health])
		check(shaman._has_pending_buff_work() == wolf, "%s: refuses the kernel hold only while healing" % kind)
		for i in range(25):
			shaman._no_combat_timer = 0.0
			shaman._tick_regen(0.1)
		check(shaman.health == (115 if wolf else 100), "%s: %d life after 2,5 s" % [kind, shaman.health])
		for i in range(40):
			shaman._no_combat_timer = 0.0
			shaman._tick_regen(0.1)
		check(shaman.health == (120 if wolf else 100), "%s: %d life in the end (20 a kill)" % [kind, shaman.health])
		check(not shaman._has_pending_buff_work(), "%s: healed out, the hold is fine again" % kind)
		_free_world(w)


func test_werewolf_kill_heals_stack_and_only_count_her_own_kills() -> void:
	var w: Dictionary = _make_world(ShamanKind.WEREWOLF)
	var um: UnitManager = w.unit_manager
	var shaman: Shaman = um.spawn_unit(SHAMAN_SCENE, 0, Vector3(50, 0, 50)) as Shaman
	shaman.health = 100
	for i in range(3):
		um.spawn_unit(BRAVE_SCENE, 1, Vector3(70 + i, 0, 50)).take_damage(9999, shaman)
	check(shaman.health == 130, "three kills: 30 at once (%d)" % shaman.health)
	for i in range(60):
		shaman._no_combat_timer = 0.0
		shaman._tick_regen(0.1)
	check(shaman.health == 160, "and 30 side by side over 5 s (%d)" % shaman.health)
	var warrior: Unit = um.spawn_unit(WARRIOR_SCENE, 0, Vector3(80, 0, 50))
	um.spawn_unit(BRAVE_SCENE, 1, Vector3(81, 0, 50)).take_damage(9999, warrior)
	um.spawn_unit(BRAVE_SCENE, 0, Vector3(82, 0, 50)).take_damage(9999, shaman)
	um.spawn_unit(BRAVE_SCENE, 1, Vector3(83, 0, 50)).take_damage(9999)
	check(shaman.health == 160 and shaman._kill_heals.is_empty(),
		"kills of others, of own people and by nobody do not heal her")
	# Struck by her, dying later (fall, burn): still hers.
	var foe: Unit = um.spawn_unit(BRAVE_SCENE, 1, Vector3(84, 0, 50))
	foe.take_damage(5, shaman)
	foe.take_damage(9999)
	check(shaman.health == 170, "a foe that dies of the aftermath counts (%d)" % shaman.health)
	shaman.health = shaman.max_health - 3
	um.spawn_unit(BRAVE_SCENE, 1, Vector3(85, 0, 50)).take_damage(9999, shaman)
	check(shaman.health == shaman.max_health, "never past her life cap")
	_free_world(w)


# --- Lamia (Schritt 5b) ---------------------------------------------------------

func test_lamia_tribe_heals_two_a_second_always() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.LAMIA]:
		var w: Dictionary = _make_world(kind)
		var um: UnitManager = w.unit_manager
		var lamia: bool = kind == ShamanKind.LAMIA
		var brave: Unit = um.spawn_unit(BRAVE_SCENE, 0, Vector3(40, 0, 40))
		var shaman: Unit = um.spawn_unit(SHAMAN_SCENE, 0, Vector3(44, 0, 40))
		var golem_like: Unit = um.spawn_unit(BRAVE_SCENE, 0, Vector3(48, 0, 40))
		golem_like.counts_population = false   # what golems and vehicles are
		var enemy: Unit = um.spawn_unit(BRAVE_SCENE, 1, Vector3(60, 0, 60))
		for u in [brave, shaman, golem_like, enemy]:
			u.health = 20
			u._no_combat_timer = 0.0
		for i in range(30):   # 3 s of a fight
			w.tribe.tick(0.1)
			w.enemy.tick(0.1)
			for u in [brave, shaman, golem_like, enemy]:
				u._no_combat_timer = 0.0
				u._tick_regen(0.1)
		var expected: int = 26 if lamia else 20
		check(absi(brave.health - expected) <= (1 if lamia else 0),
			"%s: a brave has %d life after 3 s of fighting (%d)" % [kind, expected, brave.health])
		check(shaman.health == brave.health, "%s: the shaman herself the same (%d)" % [kind, shaman.health])
		check(golem_like.health == 20, "%s: golems and vehicles get none" % kind)
		check(enemy.health == 20, "%s: nor the other tribe" % kind)
		brave.health = 20
		brave._no_combat_timer = 100.0
		for i in range(40):   # 4 s of rest
			w.tribe.tick(0.1)
			brave._tick_regen(0.1)
		var rest: int = 48 if lamia else 40
		check(absi(brave.health - rest) <= 1, "%s: %d life after 4 s of rest (%d)" % [kind, rest, brave.health])
		brave.health = brave.max_health
		w.tribe.tick(1.0)
		check(brave.health == brave.max_health, "%s: never past the life cap" % kind)
		var dead: Unit = um.spawn_unit(BRAVE_SCENE, 0, Vector3(52, 0, 40))
		dead.take_damage(9999)
		w.tribe.tick(5.0)
		check(dead.health == 0, "%s: the dead stay dead" % kind)
		_free_world(w)


## The point of healing in the tribe's tick: units held by the melee kernel heal as well.
func test_lamia_heals_units_in_the_melee_hold() -> void:
	var w: Dictionary = _make_world(ShamanKind.LAMIA)
	var um: UnitManager = w.unit_manager
	var a: Unit = um.spawn_unit(WARRIOR_SCENE, 0, Vector3(50, 0, 50))
	var b: Unit = um.spawn_unit(WARRIOR_SCENE, 1, Vector3(51, 0, 50))
	b.max_health = 100000
	b.health = 100000
	a.max_health = 100000
	a.health = 50000
	a._begin_attack(b)
	_tick_units(w, 0.3)
	a._attack_cooldown = 0.8
	a._enter_soa_hold()
	check(um.soa_hold[a._idx] >= 0.0, "the hurt warrior is held by the melee kernel")
	check(not a._has_pending_buff_work(), "the healing does not cost it the hold")
	var before: int = a.health
	w.tribe.tick(1.0)
	check(a.health == before + 2, "and it still heals 2 a second (%d)" % (a.health - before))
	_free_world(w)


func test_lamia_no_longer_resists_conversion() -> void:
	for kind in [ShamanKind.CLASSIC, ShamanKind.LAMIA]:
		var w: Dictionary = _make_world(kind)
		var brave: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(40, 0, 40)) as Brave
		var preacher: Unit = w.unit_manager.spawn_unit(PREACHER_SCENE, 1, Vector3(42, 0, 40))
		check(brave.begin_conversion(preacher, 4.0), "%s: the sermon starts" % kind)
		check(is_equal_approx(brave.conversion_time, 4.0),
			"%s: conversion takes 4 s (%.1f)" % [kind, brave.conversion_time])
		_free_world(w)
