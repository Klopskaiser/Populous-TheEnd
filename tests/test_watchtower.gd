extends TestBase

## Headless tests for phase 7h: the watchtower (Wachturm). Two crew slots for
## combat units / the shaman (never braves); ranged crew fight from the tower
## with +3 m range; crew are a protected reserve (no fireball/conversion target)
## until ejected by a storm, ranged stage-2 fire (killed) or a disabling spell.
##
## Phase 10j note: the positions below sit near the MAP CENTRE, not near the origin.
## The world is a disc inscribed in the square grid, so the old (10, 10) corner area
## is the void — a unit placed there falls out of the world and every motion
## assertion fails. These are relative-motion tests; only the origin moved.

const TICK: float = 0.1
const MAX_TICKS: int = 1500

const TOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")


## Minimal spell that always releases (for the shaman cast-range test).
class StubSpell extends Spell:
	func execute(_tribe: Tribe, _target: Vector3, _ctx: SpellContext) -> bool:
		return true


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
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe0, tribe1] as Array[Tribe], null, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	return {"td": td, "nav": nav, "tribe0": tribe0, "tribe1": tribe1,
		"unit_manager": um, "bm": bm, "wpm": wpm}


func _free_world(w: Dictionary) -> void:
	w.bm.free()
	w.unit_manager.free()
	w.wpm.free()


func _run(w: Dictionary, units: Array, done: Callable) -> int:
	for i in range(MAX_TICKS):
		if done.call():
			return i
		for u in units:
			if is_instance_valid(u) and u.state != Unit.State.DEAD:
				u.tick(TICK)
		w.unit_manager.tick(TICK)
		w.bm.tick(TICK)
	return MAX_TICKS


func _tower(w: Dictionary, tribe: Tribe) -> Watchtower:
	return w.bm.place(TOWER_SCENE, tribe, Vector2i(30, 30), 0, true) as Watchtower


# --- Crew capacity & eligibility --------------------------------------------

func test_crew_capacity_and_eligibility() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(31, 0, 33))
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(32, 0, 33))
	var warrior2: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(33, 0, 33))
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(34, 0, 33))
	var pop_before: int = w.tribe0.population()
	check(tower.admit_crew(warrior), "warrior admitted")
	check(tower.admit_crew(fire), "firewarrior admitted (2/2)")
	check(tower.crew_count() == 2, "tower full at 2 crew")
	check(not tower.admit_crew(warrior2), "third crew member rejected (full)")
	check(not tower.admit_crew(brave), "brave rejected (not crew-eligible)")
	check(warrior.garrison_housed and fire.garrison_housed, "admitted crew is housed")
	check(not warrior.is_targetable() and not fire.is_targetable(),
		"housed crew is a protected reserve (non-targetable)")
	check(warrior.position.y > tower.center_world().y + 3.0,
		"crew stands visibly up on the platform")
	check(w.tribe0.population() == pop_before, "population unchanged while garrisoned")
	# Eject: both step out alive, back in the world; population still constant.
	tower.eject_occupants(false)
	check(tower.crew.is_empty(), "crew empty after eject")
	check(warrior in w.unit_manager.units and fire in w.unit_manager.units,
		"ejected crew back in the world")
	check(warrior.state != Unit.State.DEAD and fire.state != Unit.State.DEAD,
		"ejected crew alive")
	check(warrior.is_targetable() and fire.is_targetable(),
		"ejected crew is targetable again")
	check(not warrior.garrison_housed and warrior.garrison_target == null,
		"ejected crew no longer housed")
	check(w.tribe0.population() == pop_before, "population constant across garrison in/out")
	_free_world(w)


## Shift+right-click after a waypoint route: the unit walks its waypoints FIRST
## and only then garrisons — the follow-up order must not be executed early.
func test_queued_garrison_runs_after_route() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)   # footprint at (30,30)
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(50, 0, 50))
	fire.order_move(Vector3(52, 0, 52))          # start the route
	fire.order_move(Vector3(54, 0, 56), true)    # queued waypoint
	# Arm the follow-up (as the SelectionManager does on Shift+right-click).
	fire.route_end_action = (func(u: Unit) -> void: u.order_garrison(tower)).bind(fire)
	# One tick in: still walking, NOT garrisoning yet.
	fire.tick(TICK)
	w.unit_manager.tick(TICK)
	check(fire.garrison_target == null and not fire.garrison_housed,
		"does not garrison while still walking the waypoint route")
	check(fire.state == Unit.State.MOVE, "walks the route first")
	# Runs to completion: garrisons only after the route is done.
	var housed: int = _run(w, [fire], func() -> bool: return fire.garrison_housed)
	check(housed < MAX_TICKS, "garrisons the tower after finishing the waypoints")
	check(fire in tower.crew, "firewarrior ends up as tower crew")
	_free_world(w)


func test_sidebar_eject_single_crew() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(31, 0, 33))
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(32, 0, 33))
	tower.admit_crew(warrior)
	tower.admit_crew(fire)
	check(tower.crew.size() == 2, "two crew garrisoned")
	# Eject only slot 0 (the sidebar per-slot eject) — the other stays inside.
	tower.eject_crew(0)
	check(tower.crew.size() == 1, "one crew member ejected, one remains")
	check(warrior.state != Unit.State.DEAD and warrior.is_targetable() \
		and not warrior.garrison_housed, "ejected crew is alive, targetable, not housed")
	check(fire in tower.crew and fire.garrison_housed, "the other crew member stays garrisoned")
	_free_world(w)


func test_order_garrison_full_flow() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(30, 0, 40))
	fire.order_garrison(tower)
	check(fire.state == Unit.State.GARRISON, "firewarrior walks to garrison the tower")
	var housed: int = _run(w, [fire], func() -> bool: return fire.garrison_housed)
	check(housed < MAX_TICKS, "firewarrior reaches the tower and is admitted")
	check(fire in tower.crew, "firewarrior is now tower crew")
	check(not fire.is_targetable(), "housed crew is a protected reserve")
	check(fire.position.y > tower.center_world().y + 3.0, "crew stands on the platform")
	_free_world(w)


# --- Range bonus: firewarrior ------------------------------------------------

## Count launches, leaving projectiles in flight so the target cannot be knocked away.
func test_firewarrior_interval_on_ground_tower_and_deck() -> void:
	for station in ["ground", "tower", "deck"]:
		var w := _make_world()
		var um: UnitManager = w.unit_manager
		var at: Vector3 = w.nav.cell_to_world(Vector2i(31, 31))
		var fw := um.spawn_unit(FIREWARRIOR_SCENE, 0, at)
		var enemy := um.spawn_unit(BRAVE_SCENE, 1, at + Vector3.BACK * 7.0)
		var tower: Watchtower
		match station:
			"ground":
				fw.order_attack(enemy)
			"tower":
				tower = _tower(w, w.tribe0)
				check(tower.admit_crew(fw), "firewarrior admitted")
			"deck":
				fw.order_crew(um.spawn_unit(preload("res://scenes/units/airship.tscn"), 0, at))
		um._rebuild_grid()
		var shots: Array[int] = []
		for frame in 100:
			var before := um.projectiles.size()
			if tower != null:
				tower.tick(1.0 / 30.0)
			um.tick_units(1.0 / 30.0)
			if um.projectiles.size() > before:
				shots.append(frame)
		check(shots.size() == 3 and shots[1] - shots[0] == 42 and shots[2] - shots[1] == 42,
			"%s fires every 1.4 seconds at 30 Hz, shots %s" % [station, shots])
		_free_world(w)


func test_firewarrior_fires_within_range_bonus() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(fire)
	# Tower centre is (31,31). FIRE_RANGE (7) + 3 = 10: a target at dist 9 is hit.
	var target: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(40, 0, 31))
	var hp: int = target.health
	_run(w, [], func() -> bool: return target.health < hp)
	check(target.health < hp, "tower firewarrior hits a target within FIRE_RANGE + 3")
	_free_world(w)


func test_firewarrior_holds_fire_beyond_range_bonus() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(fire)
	# Target at dist 12 > FIRE_RANGE + 3 (10): out of reach, never fired at.
	var target: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(43, 0, 31))
	var hp: int = target.health
	for i in range(60):
		w.unit_manager.tick(TICK)
		w.bm.tick(TICK)
	check(target.health == hp, "no fire on a target beyond FIRE_RANGE + 3")
	_free_world(w)


func test_crew_fires_at_base_and_stays_pinned() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(fire)
	var slot: Vector3 = fire.position
	# An enemy right at the tower foot: the crew fireballs it (no melee), and the
	# firewarrior does not leave its platform slot.
	var foe: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(33, 0, 31))
	var hp: int = foe.health
	_run(w, [], func() -> bool: return foe.health < hp)
	check(foe.health < hp, "tower firewarrior fireballs an enemy at the tower base")
	check(fire.position == slot, "the firewarrior does not move while firing")
	_free_world(w)


# --- Range bonus: warrior does NOTHING ---------------------------------------

func test_warrior_in_tower_never_attacks() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(warrior)
	# Enemy right at the tower foot: a warrior crew member must not act.
	var foe: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(32, 0, 31))
	var hp: int = foe.health
	for i in range(60):
		w.unit_manager.tick(TICK)
		w.bm.tick(TICK)
	check(foe.health == hp, "a garrisoned warrior deals no damage (protected reserve only)")
	_free_world(w)


# --- Range bonus: preacher ---------------------------------------------------

func test_preacher_listener_limit_on_ground_tower_and_deck() -> void:
	for station in ["ground", "tower", "deck"]:
		var w := _make_world()
		var um: UnitManager = w.unit_manager
		var at: Vector3 = w.nav.cell_to_world(Vector2i(31, 31))
		var preacher := um.spawn_unit(PREACHER_SCENE, 0, at)
		var tower: Watchtower
		if station == "tower":
			tower = _tower(w, w.tribe0)
			check(tower.admit_crew(preacher), "preacher admitted")
		elif station == "deck":
			preacher.order_crew(um.spawn_unit(preload("res://scenes/units/airship.tscn"), 0, at))
		var enemies: Array[Unit] = []
		for i in range(Balance.PREACHER_MAX_TARGETS + 2):
			var offset := Vector3.BACK.rotated(Vector3.UP, TAU * i / (Balance.PREACHER_MAX_TARGETS + 2))
			enemies.append(um.spawn_unit(BRAVE_SCENE, 1, at + offset * 3.5))
		um._rebuild_grid()
		for frame in 30:
			if tower != null:
				tower.tick(1.0 / 30.0)
			um.tick_units(1.0 / 30.0)
		var listeners := 0
		for enemy in enemies:
			if enemy.state == Unit.State.SIT and enemy.converting_preacher == preacher:
				listeners += 1
		check(listeners == Balance.PREACHER_MAX_TARGETS, "%s has %d listeners" % [station, listeners])
		_free_world(w)


func test_preacher_converts_within_range_bonus() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var preacher: Unit = w.unit_manager.spawn_unit(PREACHER_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(preacher)
	# CONVERT_RANGE (5) + 3 = 8: a brave at dist 7 gets converted to tribe 0.
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(38, 0, 31))
	var converted: int = _run(w, [brave], func() -> bool: return brave.tribe_id == 0)
	check(converted < MAX_TICKS, "tower preacher converts an enemy within CONVERT_RANGE + 3")
	check(brave.tribe_id == 0, "the brave now belongs to the tower's tribe")
	_free_world(w)


## The tower preacher channels via the standard begin_conversion/SIT path:
## the target visibly SITS DOWN first (user bug report: nobody ever sat),
## and ejecting the preacher mid-channel breaks the trance — the target
## stands back up unconverted.
func test_tower_preacher_sit_then_eject_breaks_trance() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var preacher: Unit = w.unit_manager.spawn_unit(PREACHER_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(preacher)
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(38, 0, 31))
	var sat: int = _run(w, [brave],
		func() -> bool: return brave.state == Unit.State.SIT)
	check(sat < MAX_TICKS, "the target sits down under the tower preacher (SIT)")
	check(brave.converting_preacher == preacher, "pacified by the tower preacher")
	check(preacher.station_channeling, "the stationed preacher is channeling")
	# Eject the preacher mid-channel (only the brave keeps ticking, so the
	# ejected preacher cannot re-convert from the ground).
	tower.eject_occupants(false)
	check(not preacher.station_channeling, "the eject drops the channel flag")
	for i in range(20):
		brave.tick(TICK)
		w.unit_manager.tick(TICK)
		w.bm.tick(TICK)
	check(brave.tribe_id == 1, "no conversion happened (channel was broken)")
	check(brave.state != Unit.State.SIT, "the target stood back up after the eject")
	_free_world(w)


## The tower preacher chants while converting (Spieltest 5: it was silent). The
## audio itself needs the scene tree, so headless we assert the throttled chant
## PATH ran — the preacher's preach-sound timer is armed once channeling starts.
func test_tower_preacher_chants_while_converting() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var preacher: Preacher = w.unit_manager.spawn_unit(
		PREACHER_SCENE, 0, Vector3(31, 0, 32)) as Preacher
	tower.admit_crew(preacher)
	check(preacher._preach_sound_timer == 0.0, "chant timer starts unarmed")
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(37, 0, 31))
	var sat: int = _run(w, [brave],
		func() -> bool: return brave.state == Unit.State.SIT)
	check(sat < MAX_TICKS, "the tower preacher engages a target")
	check(preacher._preach_sound_timer > 0.0,
		"the chant (sound) path runs while the tower preacher channels")
	_free_world(w)


# --- Sermon vs. the rest of the tower (user report 2026-09-05) ----------------

## A tower firewarrior must NOT shoot a sitting convert: the ground firewarrior
## and the airship deck already skip SIT, the tower did not — and every ball on a
## sitter reset the conversion, so a tower with preacher AND firewarriors on it
## knocked its own sermon over again and again.
func test_tower_firewarrior_spares_sitting_converts() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(fire)
	var foe: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(33, 0, 31))
	foe._set_state(Unit.State.SIT)
	var hp: int = foe.health
	for i in range(60):
		w.unit_manager.tick(TICK)
		w.bm.tick(TICK)
	check(foe.health == hp, "a sitting convert at the tower foot is not fired at")
	# Control: the same brave standing up IS shot at — the gunner was not idle.
	foe._set_state(Unit.State.IDLE)
	var fired: int = _run(w, [], func() -> bool: return foe.health < hp)
	check(fired < MAX_TICKS, "…but once it stands up the fireballs come")
	_free_world(w)


## A brave storming a tower gets pacified by the tower preacher and then loses
## the sermon (a fireball reset here). It must RESUME the assault, not freeze:
## braves are no combatants, so their idle tick re-engages nothing — before this
## fix a brave whose conversion was interrupted stood next to the tower for good,
## never attacking, never converted (user report: "they just sat there").
func test_brave_released_from_sermon_resumes_the_assault() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var preacher: Unit = w.unit_manager.spawn_unit(PREACHER_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(preacher)
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(45, 0, 31))
	brave.order_attack_building(tower)
	var sat: int = _run(w, [brave], func() -> bool: return brave.state == Unit.State.SIT)
	check(sat < MAX_TICKS, "the storming brave is pacified on its way in")
	check(brave.attack_building == tower, "the building order survives the sermon")
	brave.reset_conversion()   # what a fireball hit does to a sitter
	check(brave.state == Unit.State.ATTACK, "released: it resumes the assault")
	check(brave.attack_building == tower, "…on the same tower")
	# And a released unit WITHOUT a building order simply goes idle as before.
	var loner: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(36, 0, 31))
	var sat2: int = _run(w, [loner], func() -> bool: return loner.state == Unit.State.SIT)
	check(sat2 < MAX_TICKS, "a bystander is pacified too")
	loner.reset_conversion()
	check(loner.state == Unit.State.IDLE, "released without an order: idle, as before")
	# End to end: left alone with the preacher, the storming brave gets converted
	# after all — which is the outcome the report was missing.
	var converted: int = _run(w, [brave], func() -> bool: return brave.tribe_id == 0)
	check(converted < MAX_TICKS, "the resumed assault walks it back into the sermon and it converts")
	_free_world(w)


# --- Range bonus: shaman casts from the tower --------------------------------

func test_shaman_casts_from_tower_with_range_bonus() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(shaman)
	check(shaman.garrison_housed, "shaman garrisoned")
	var spell: StubSpell = StubSpell.new()
	spell.cast_range = 9.0
	spell.charges = 1
	# Tower centre (31,31); cast_range + 3 = 12. A target at dist 11 succeeds.
	var ok: bool = (shaman as Shaman).order_cast(spell, Vector3(42, 5, 31), null)
	check(ok, "shaman casts at cast_range + 3 from the tower")
	check(spell.charges == 0, "the charge was consumed on the successful cast")
	check(shaman.garrison_housed and shaman in tower.crew,
		"shaman never leaves the tower to cast")
	# A target beyond cast_range + 3 (dist 13) fails without spending a charge.
	spell.charges = 1
	var far: bool = (shaman as Shaman).order_cast(spell, Vector3(44, 5, 31), null)
	check(not far, "cast beyond cast_range + 3 fails")
	check(spell.charges == 1, "a failed cast keeps the charge")
	check(shaman in tower.crew, "shaman still stationed after an out-of-range cast")
	_free_world(w)


## Phase 10b: the tower cast has no wind-up, so incantation and effect coincide
## — she still speaks it (its critical priority guarantees it a slot).
func test_instant_tower_cast_emits_voice() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(shaman)
	var spell: StubSpell = StubSpell.new()
	spell.cast_range = 9.0
	spell.charges = 1
	check(not shaman._voice_played, "nothing spoken before the order")
	check((shaman as Shaman).order_cast(spell, Vector3(38, 5, 31), null),
		"tower cast accepted")
	check(shaman._voice_played, "the incantation is spoken from the tower too")
	check(spell.charges == 0, "and the spell fires in the same call (no wind-up)")
	_free_world(w)


## An out-of-range tower cast is refused before anything happens — no charge,
## and no incantation either.
func test_failed_tower_cast_stays_silent() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(shaman)
	var spell: StubSpell = StubSpell.new()
	spell.cast_range = 9.0
	spell.charges = 1
	check(not (shaman as Shaman).order_cast(spell, Vector3(44, 5, 31), null),
		"cast beyond cast_range + 3 fails")
	check(not shaman._voice_played, "a refused cast speaks no incantation")
	_free_world(w)


# --- Crew protection ---------------------------------------------------------

func test_garrisoned_crew_is_protected() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(fire)
	# The crew is visible but a protected reserve: an enemy scan cannot target it.
	var enemy: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 33))
	check(not fire.is_targetable(), "garrisoned crew is non-targetable")
	check(enemy._scan_for_enemy(30.0) == null,
		"garrisoned crew is not a valid target (fireball/melee scan misses it)")
	check(not fire.begin_conversion(enemy, 1.0), "garrisoned crew cannot be converted")
	# After a storm eject it is targetable again.
	tower.begin_storm()
	check(fire in w.unit_manager.units, "ejected crew back in the world")
	check(fire.is_targetable(), "ejected crew is targetable again")
	check(enemy._scan_for_enemy(30.0) == fire, "ejected crew is targetable again")
	_free_world(w)


## Bug (Nutzerreport 2026-09-08): stationierte Einheiten konnten in Panik
## geraten (Insektenschwarm) und kamen NIE wieder heraus. Ursache: die
## Turmbesatzung ist die einzige Gebaeudereserve, die in der Welt REGISTRIERT
## bleibt (sichtbar auf der Plattform), also findet sie die ungefilterte
## Radiusabfrage des Schwarms — aber Unit.tick gibt ihr keinen eigenen Tick,
## also lief _tick_panic nie und _panic_time stand fuer immer.
func test_garrisoned_crew_never_panics() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(fire)
	check(fire.state == Unit.State.GARRISON and fire.garrison_housed,
		"der Feuerkrieger ist stationiert")
	fire.start_panic(Vector3(31, 0, 34))   # wie SwarmCloud._panic_nearby
	check(fire.state == Unit.State.GARRISON,
		"stationierte Besatzung nimmt keine Panik an (State %d)" % fire.state)
	for i in range(int(Unit.PANIC_DURATION / TICK) + 20):
		w.unit_manager.tick_units(TICK)
		w.unit_manager.tick(TICK)
		w.bm.tick(TICK)
	check(fire.state == Unit.State.GARRISON, "und bleibt es auch danach")
	check(fire in tower.crew, "sie bleibt Besatzung des Turms")
	_free_world(w)


func test_tower_protects_only_while_housed() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var u: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, tower.edge_spawn_position())
	u.order_garrison(tower)
	var hp: int = u.health
	u.take_damage(1)
	u.scorch(u.position)
	check(u.health == hp - 1 and u.is_burning(), "still vulnerable on approach")
	check(tower.admit_crew(u), "burning shaman admitted")
	check(not u.is_burning(), "entering the tower puts out an existing fire")
	u.ignite(u.position)
	u.scorch(u.position)
	u.lava_contact(u.position)
	u.take_damage(hp)
	u.start_roll(Vector3.RIGHT)
	u.throw_airborne(Vector3.UP, 10, true)
	u.tick(TICK)
	check(u.health == hp - 1 and not u.is_burning(), "no damage or fire on the platform")
	check(u.state == Unit.State.GARRISON and u.garrison_housed, "no roll or throw on the platform")
	tower.eject_crew(0)
	u.lava_contact(u.position)
	check(u.health == hp - 1 - u.lava_contact_damage() and u.is_burning(),
		"lava hurts and ignites immediately after leaving")
	_free_world(w)


func test_fire_ram_burns_the_tower_but_spares_its_crew() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var centre: Vector3 = tower.center_world()
	var ram: FireRam = w.unit_manager.spawn_unit(preload("res://scenes/units/fire_ram.tscn"),
		1, centre - Vector3(0, 0, 4)) as FireRam
	var crew: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, tower.edge_spawn_position())
	check(tower.admit_crew(crew), "firewarrior admitted")
	var ground: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, centre - Vector3(0, 0, 2))
	var contact: float = FlameBurst.CHECK_INTERVAL * FlameBurst.CONTACT_FACTOR
	var checks_per_stage: int = ceili(Balance.LAVA_BUILDING_STAGE_TIME / contact)
	for i in range(checks_per_stage):
		ram._apply_flames()
	check(ground.is_burning() and ground.health < ground.max_health, "jet hits the ground unit")
	check(tower.destruction_stage() == 1 and crew.garrison_housed, "jet damages the tower")
	check(crew.health == crew.max_health and not crew.is_burning(), "jet spares the crew")
	ram._burst_struck.clear()   # second burst reaches the ejection stage
	for i in range(checks_per_stage):
		ram._apply_flames()
	check(tower.destruction_stage() == 2 and not crew.garrison_housed, "second burst ejects the crew")
	ram._apply_flames()
	check(crew.health == crew.max_health - FireRam.BURST_DAMAGE and crew.is_burning(),
		"the same jet can hit the crew once outside")
	_free_world(w)


## Even a forced death must release the crew slot so the corpse can decay.
func test_crew_killed_inside_the_tower_decays() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(31, 0, 32))
	tower.admit_crew(fire)
	fire.health = 0
	fire._die()
	w.bm.tick(TICK)
	check(not fire.garrison_housed,
		"der Tod loest die Stationierung — sonst tickt die Leiche nie")
	check(not (fire in tower.crew), "der Turm hat sie aus der Besatzung geworfen")
	var depth_start: float = fire.corpse_sink_depth()
	for i in range(int((Unit.CORPSE_DURATION + Unit.CORPSE_SINK_DURATION) / TICK) + 10):
		w.unit_manager.tick_units(TICK)
		w.unit_manager.tick(TICK)
	check(fire.corpse_sink_depth() > depth_start,
		"die Leiche versinkt wirklich (Verfall laeuft)")
	_free_world(w)


# --- 7g integration ----------------------------------------------------------

func test_tower_raider_cap_is_five() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	check(tower.max_melee_raiders() == 5, "watchtower caps melee raiders at 5")
	var admitted: int = 0
	for i in range(8):
		var r: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(31 + i, 0, 34))
		if tower.admit_raider(r):
			admitted += 1
	check(admitted == 5, "only 5 raiders fit (vs. 15 for a hut)")
	check(tower.raiders.size() == 5, "5 raiders inside the tower")
	_free_world(w)


func test_storm_ejects_crew_alive() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 32))
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 1, Vector3(32, 0, 32))
	tower.admit_crew(warrior)
	tower.admit_crew(fire)
	check(tower.has_occupants(), "crew counts as storm occupants")
	tower.begin_storm()
	check(tower.crew.is_empty(), "storm throws the crew out")
	check(warrior.state != Unit.State.DEAD and fire.state != Unit.State.DEAD,
		"crew ejected ALIVE by the storm")
	check(warrior in w.unit_manager.units and fire in w.unit_manager.units,
		"ejected crew back in the world")
	_free_world(w)


func test_ranged_stage2_hurts_crew() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 32))
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 1, Vector3(32, 0, 32))
	tower.admit_crew(warrior)
	tower.admit_crew(fire)
	var pop_before: int = w.tribe1.population()
	# Stage 1 leaves the crew inside, working (user spec 2026-12-28); the next stage'
	# worth of RANGED fire hurls it out. Derived from max_health, not hardcoded.
	var stage: int = int(ceil(Building.STAGE_DAMAGE * float(tower.max_health)))
	tower.take_damage(stage, Building.DMG_RANGED)
	check(tower.destruction_stage() == 1 and tower.crew.size() == 2, "stage 1: the crew stays")
	check(tower.wards_spells() and warrior.garrison_housed, "and the ward holds")
	check(tower.holds_occupants_after(0) and not tower.holds_occupants_after(1), "one stage more is too much")
	tower.take_damage(stage, Building.DMG_RANGED)
	check(tower.destruction_stage() == 2, "tower at stage 2")
	check(tower.crew.is_empty(), "crew ejected")
	check(warrior.state == Unit.State.ROLL and fire.state == Unit.State.ROLL,
		"ranged stage-2 fire hurls the crew into a tumble")
	var ticks: int = 0
	while ticks < 100 \
			and (warrior.state == Unit.State.ROLL or fire.state == Unit.State.ROLL):
		if warrior.state == Unit.State.ROLL:
			warrior.tick(TICK)
		if fire.state == Unit.State.ROLL:
			fire.tick(TICK)
		ticks += 1
	# 65-HP firewarrior now SURVIVES the 60-damage eject (hurt); the warrior
	# (120) survives too — no tower crew is weak enough to die from it anymore.
	check(fire.state != Unit.State.DEAD
			and fire.health <= fire.max_health - Building.EJECT_RANGED_DAMAGE,
		"the firewarrior survives the eject, hurt by one brave life")
	check(warrior.state != Unit.State.DEAD
			and warrior.health <= warrior.max_health - Building.EJECT_RANGED_DAMAGE,
		"the tougher warrior survives the eject, hurt by one brave life")
	check(w.tribe1.population() == pop_before,
		"no crew died — population unchanged")
	_free_world(w)


func test_spell_stage2_ejects_crew_alive() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 32))
	tower.admit_crew(warrior)
	# Generic (spell) damage crossing stage 2 keeps the living eject.
	tower.take_damage(int(ceil(Building.STAGE_DAMAGE * float(tower.max_health))) * 2,
		Building.DMG_GENERIC)
	check(tower.destruction_stage() == 2, "tower at stage 2")
	check(tower.crew.is_empty(), "crew ejected")
	check(warrior.state != Unit.State.DEAD and warrior in w.unit_manager.units,
		"a disabling spell ejects the crew ALIVE")
	_free_world(w)


# --- Cost & placement --------------------------------------------------------

func test_cost_and_footprint() -> void:
	var w: Dictionary = _make_world()
	check(Watchtower.WOOD_COST == Balance.WATCHTOWER_WOOD_COST,
		"der Wachturm uebernimmt WATCHTOWER_WOOD_COST (%d) aus Balance"
			% Balance.WATCHTOWER_WOOD_COST)
	var site: Building = w.bm.place(TOWER_SCENE, w.tribe0, Vector2i(30, 30), 0, false)
	check(site != null and site.wood_cost == Balance.WATCHTOWER_WOOD_COST,
		"und die Bau-Pipeline setzt ihn mit demselben Preis")
	check(site.footprint == Vector2i(2, 2), "2x2 footprint")
	check(w.nav.is_cell_blocked_by_building(Vector2i(30, 30)), "footprint is reserved")
	check(w.nav.is_cell_blocked_by_building(Vector2i(31, 31)), "whole footprint reserved")
	_free_world(w)


# --- Preacher assaults a tower: melee, don't try to convert the housed crew --

## A preacher assaulting a garrisoned watchtower tears it down in melee — its
## crew can't be converted while housed, so the door defender is fought, not
## pacified.
func test_preacher_melees_watchtower_defender() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	var preacher: Preacher = w.unit_manager.spawn_unit(
		PREACHER_SCENE, 0, Vector3(31, 5, 33)) as Preacher
	var foe: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 5, 34))
	preacher.attack_building = tower
	preacher._engage_assault_foe(foe)
	check(preacher.state == Unit.State.ATTACK,
		"the preacher melees the tower defender instead of converting it")
	_free_world(w)


## Control: assaulting a NON-tower building still converts its (ejected) defender.
func test_preacher_converts_non_tower_defender() -> void:
	var w: Dictionary = _make_world()
	var hut: Building = w.bm.place(HUT_SCENE, w.tribe1, Vector2i(30, 30), 0, true) as Building
	var preacher: Preacher = w.unit_manager.spawn_unit(
		PREACHER_SCENE, 0, Vector3(34, 5, 33)) as Preacher
	var foe: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(34, 5, 34))
	preacher.attack_building = hut
	preacher._engage_assault_foe(foe)
	check(preacher.state == Unit.State.CAST,
		"a non-tower building's defender is still converted")
	_free_world(w)


# --- Assault on a MANNED tower (bugfix 2026-07-18) -----------------------------

## The garrisoned crew is a protected reserve INSIDE the tower — it must not
## count as an entrance threat: attackers can neither engage it (_begin_attack
## refuses non-targetable units) nor would they ever approach, dead-locking
## every melee/preacher assault on a manned tower (user bug report).
func test_manned_tower_crew_is_no_entrance_threat() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	tower.admit_crew(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 5, 33)))
	check(tower.crew_count() == 1, "tower is manned")
	check(not tower.has_entrance_threat(),
		"housed crew does not count as an entrance threat")
	_free_world(w)


## Symptom check: a preacher ordered onto a manned enemy tower must actually
## walk toward it (the bug left it standing in place with a walk animation).
func test_preacher_approaches_manned_tower() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	tower.admit_crew(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 5, 33)))
	var preacher: Preacher = w.unit_manager.spawn_unit(
		PREACHER_SCENE, 0, Vector3(20, 5, 20)) as Preacher
	preacher.order_attack_building(tower)
	var start: Vector3 = preacher.position
	for i in range(80):
		preacher.tick(TICK)
		w.unit_manager.tick(TICK)
		w.bm.tick(TICK)
	var moved: float = Vector2(preacher.position.x - start.x,
		preacher.position.z - start.z).length()
	check(moved > 2.0, "preacher approaches the manned tower (moved %.1f m)" % moved)
	_free_world(w)


## Full pipeline: ordered warriors approach the manned enemy tower, the storm
## throws the crew out, the doorway is fought clear and the tower is razed.
func test_ordered_warriors_raze_manned_tower() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	var crew: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 5, 33))
	tower.admit_crew(crew)
	var squad: Array[Unit] = []
	for i in range(4):
		var wr: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(24 + i, 5, 24))
		wr.order_attack_building(tower)
		squad.append(wr)
	var all_units: Array = squad + [crew]
	var razed: int = _run(w, all_units, func() -> bool: return tower.health <= 0)
	check(razed < MAX_TICKS, "ordered warriors raze the manned watchtower")
	check(tower not in w.bm.buildings, "razed tower deregistered")
	_free_world(w)
## Same free-shot bug as Unit._begin_attack (user report 2026-09-02): losing
## every target wiped the gunner's reload, so the next enemy that walked into
## reach ate an instant fireball. The reload keeps RUNNING while idle, but it is
## never reset. Measured before the fix: 0.73 balls/s against a max of 0.67.
func test_tower_gunner_keeps_its_reload_without_a_target() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe0)
	var fire: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 0, Vector3(32, 0, 33))
	check(tower.admit_crew(fire), "the firewarrior mans the tower")
	tower._fire_cd[fire] = 1.4          # half-spent reload, no enemy anywhere
	w.bm.tick(0.05)
	var left: float = float(tower._fire_cd.get(fire, -1.0))
	check(left > 1.0,
		"the reload survives having no target (%.2f of 1.4 left)" % left)
	check(left < 1.4, "and it keeps counting down while idle")
	_free_world(w)


# --- Spell ward (phase 10m, user spec 2026-12-07) -----------------------------
# A MANNED tower (any crew) bans every enemy spell whose target point lies within
# Balance.WATCHTOWER_SPELL_WARD_RADIUS (firewarrior reach from the tower, 12 m).
# Refused orders and casts called off on the way spend no charge and no mana.

## Spell with a delayed effect (the heavy spells): counts its executions.
class DelayedStubSpell extends Spell:
	var executed: int = 0
	func _init() -> void:
		id = &"delayed_stub"
		effect_delay = 0.5
	func execute(_tribe: Tribe, _target: Vector3, _ctx: SpellContext) -> bool:
		executed += 1
		return true


## _make_world plus TribeCommands and a SpellContext that both know the buildings.
func _ward_world() -> Dictionary:
	var w: Dictionary = _make_world()
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(w.nav, w.bm, w.unit_manager)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = w.td
	ctx.nav_grid = w.nav
	ctx.unit_manager = w.unit_manager
	ctx.building_manager = w.bm
	tc.spell_context = ctx
	w["tc"] = tc
	w["ctx"] = ctx
	return w


func _free_ward_world(w: Dictionary) -> void:
	w.tc.free()
	_free_world(w)


## A stub spell (id &"spell") as the tribe's only spell, one charge, partly filled.
func _arm_stub(tribe: Tribe, cast_range: float = 9.0) -> StubSpell:
	var spell: StubSpell = StubSpell.new()
	spell.cast_range = cast_range
	spell.charges = 1
	spell.charge_mana = 10.0
	tribe.set_spells([spell] as Array[Spell])
	return spell


## A point `dist` metres east of the tower centre (flat ground, y 5).
func _east_of(tower: Watchtower, dist: float) -> Vector3:
	var c: Vector3 = tower.center_world()
	return Vector3(c.x + dist, 5.0, c.z)


func test_ward_needs_a_manned_usable_tower() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	var pt: Vector3 = _east_of(tower, 6.0)
	check(w.bm.spell_ward_at(0, pt) == null, "an unmanned tower wards nothing")
	var crew_kinds: Array = [WARRIOR_SCENE, FIREWARRIOR_SCENE, PREACHER_SCENE, SHAMAN_SCENE]
	for scene in crew_kinds:
		var u: Unit = w.unit_manager.spawn_unit(scene, 1, Vector3(31, 0, 33))
		check(tower.admit_crew(u), "crew admitted (%s)" % u.unit_kind())
		check(w.bm.spell_ward_at(0, pt) == tower, "any crew wards (%s)" % u.unit_kind())
		tower.eject_crew(0)
		check(w.bm.spell_ward_at(0, pt) == null,
			"the ward drops as soon as the crew is out (%s)" % u.unit_kind())
	# The second damage stage throws the crew out — the ward goes with it.
	var guard: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 33))
	tower.admit_crew(guard)
	check(w.bm.spell_ward_at(0, pt) == tower, "manned again")
	tower.take_damage(int(ceil(Building.STAGE_DAMAGE * float(tower.max_health))) * 2,
		Building.DMG_GENERIC)
	check(w.bm.spell_ward_at(0, pt) == null, "a damaged (unusable) tower wards nothing")
	# A construction site can take no crew at all.
	var site: Watchtower = w.bm.place(TOWER_SCENE, w.tribe1, Vector2i(50, 50)) as Watchtower
	var u2: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(51, 0, 53))
	check(not site.admit_crew(u2), "a construction site takes no crew")
	check(not site.wards_spells(), "and wards nothing")
	_free_world(w)


func test_ward_radius_boundary_and_tribes() -> void:
	var w: Dictionary = _make_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	tower.admit_crew(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 33)))
	var r: float = Balance.WATCHTOWER_SPELL_WARD_RADIUS
	check(is_equal_approx(r, Balance.FIREWARRIOR_FIRE_RANGE + Balance.WATCHTOWER_RANGE_BONUS),
		"ward radius = firewarrior reach from the tower (%.1f m)" % r)
	check(w.bm.spell_ward_at(0, _east_of(tower, r - 0.05)) == tower, "just inside: warded")
	check(w.bm.spell_ward_at(0, _east_of(tower, r + 0.05)) == null, "just outside: free")
	check(w.bm.spell_ward_at(1, _east_of(tower, 3.0)) == null, "an own tower never wards")
	check(w.bm.spell_ward_at(2, _east_of(tower, 3.0)) == tower,
		"every other tribe is warded (a third tribe too)")
	check(w.bm.spell_ward_at(0, tower.center_world()) == tower,
		"the manned tower itself is no spell target")
	_free_world(w)


func test_cast_order_into_ward_is_refused_without_cost() -> void:
	var w: Dictionary = _ward_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	tower.admit_crew(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 33)))
	var shaman: Shaman = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0,
		_east_of(tower, 20.0)) as Shaman
	var spell: StubSpell = _arm_stub(w.tribe0)
	var state_before: Unit.State = shaman.state
	check(not w.tc.cast_spell(w.tribe0, &"spell", _east_of(tower, 8.0)),
		"a cast order into the ward is refused")
	check(spell.charges == 1 and is_equal_approx(spell.charge_mana, 10.0),
		"no charge and no mana spent")
	check(shaman.state == state_before and shaman.pending_spell == null,
		"the shaman is not interrupted")
	check(w.tc.cast_spell(w.tribe0, &"spell", _east_of(tower, 14.0)),
		"just beyond the ward the same order is accepted")
	_free_ward_world(w)


func test_cast_called_off_when_the_tower_is_manned_on_the_way() -> void:
	var w: Dictionary = _ward_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	var shaman: Shaman = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0,
		_east_of(tower, 35.0)) as Shaman
	var spell: StubSpell = _arm_stub(w.tribe0)
	check(w.tc.cast_spell(w.tribe0, &"spell", _east_of(tower, 8.0)),
		"order accepted while the tower is empty")
	for i in range(3):
		shaman.tick(TICK)
	check(shaman.state == Unit.State.CAST and not shaman._casting, "she is on her way")
	tower.admit_crew(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 33)))
	shaman.tick(TICK)
	check(shaman.state == Unit.State.IDLE and shaman.pending_spell == null,
		"the cast is called off once the tower is manned")
	check(spell.charges == 1 and is_equal_approx(spell.charge_mana, 10.0),
		"no charge and no mana lost")
	# The crew leaves: the very same cast goes through.
	tower.eject_crew(0)
	check(w.tc.cast_spell(w.tribe0, &"spell", _east_of(tower, 8.0)),
		"with the crew gone the cast is allowed again")
	var ticks: int = _run(w, [shaman], func() -> bool: return spell.charges == 0)
	check(ticks < MAX_TICKS, "and it is released (%d ticks)" % ticks)
	_free_ward_world(w)


## The wind-up is called off too: before the release no charge is gone.
func test_cast_called_off_in_the_wind_up() -> void:
	var w: Dictionary = _ward_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	var shaman: Shaman = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0,
		_east_of(tower, 13.0)) as Shaman
	var spell: StubSpell = _arm_stub(w.tribe0)
	check(w.tc.cast_spell(w.tribe0, &"spell", _east_of(tower, 8.0)), "order accepted")
	shaman.tick(TICK)
	check(shaman.cast_locked(), "in range: the wind-up runs")
	tower.admit_crew(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 33)))
	shaman.tick(TICK)
	check(shaman.state == Unit.State.IDLE and shaman.pending_spell == null,
		"the wind-up is called off by the ward")
	check(spell.charges == 1, "the charge is kept")
	_free_ward_world(w)


## A locked target (device / golem) that moves into a ward calls the cast off.
func test_locked_target_moving_into_ward_calls_the_cast_off() -> void:
	var w: Dictionary = _ward_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	tower.admit_crew(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 33)))
	var shaman: Shaman = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0,
		_east_of(tower, 40.0)) as Shaman
	var prey: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, _east_of(tower, 20.0))
	var spell: StubSpell = _arm_stub(w.tribe0)
	check(w.tc.cast_spell(w.tribe0, &"spell", prey.position, prey),
		"locked target outside the ward: accepted")
	prey.position = _east_of(tower, 5.0)
	prey._sync_soa_pos()
	shaman.tick(TICK)
	check(shaman.state == Unit.State.IDLE and shaman.pending_spell == null,
		"the target walked into the ward: the cast is called off")
	check(spell.charges == 1, "the charge is kept")
	check(not w.tc.cast_spell(w.tribe0, &"spell", prey.position, prey),
		"a new order on the warded target is refused")
	_free_ward_world(w)


## The instant tower cast (7h) is warded too — from her own tower into an enemy ward.
func test_tower_shaman_cannot_cast_into_an_enemy_ward() -> void:
	var w: Dictionary = _ward_world()
	var own: Watchtower = _tower(w, w.tribe0)
	var enemy: Watchtower = w.bm.place(TOWER_SCENE, w.tribe1, Vector2i(44, 30), 0,
		true) as Watchtower
	var ec: Vector3 = enemy.center_world()
	enemy.admit_crew(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(ec.x, 0, ec.z + 2.0)))
	var shaman: Shaman = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0,
		Vector3(31, 0, 32)) as Shaman
	check(own.admit_crew(shaman), "shaman mans her own tower")
	var spell: StubSpell = _arm_stub(w.tribe0)
	# 10 m from her tower (within her +3 m reach), 4 m from theirs (warded).
	var target: Vector3 = _east_of(own, 10.0)
	check(_flat(target, ec) < Balance.WATCHTOWER_SPELL_WARD_RADIUS, "target lies in the enemy ward")
	check(not w.tc.cast_spell(w.tribe0, &"spell", target), "refused via TribeCommands")
	check(not shaman.order_cast(spell, target, w.ctx), "refused by order_cast itself")
	check(spell.charges == 1, "no charge spent")
	check(not shaman._voice_played, "and no incantation spoken")
	check(shaman in own.crew, "she stays in her tower")
	_free_ward_world(w)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


## Festlegung E3: the ward is checked up to the release. A heavy spell whose charge
## went with the wind-up still lands even if the tower is manned in its delay.
func test_delayed_effect_lands_after_release() -> void:
	var w: Dictionary = _ward_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	var shaman: Shaman = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0,
		_east_of(tower, 13.0)) as Shaman
	var spell: DelayedStubSpell = DelayedStubSpell.new()
	spell.charges = 1
	w.tribe0.set_spells([spell] as Array[Spell])
	check(w.tc.cast_spell(w.tribe0, &"delayed_stub", _east_of(tower, 8.0)), "order accepted")
	var ticks: int = _run(w, [shaman], func() -> bool: return spell.charges == 0)
	check(ticks < MAX_TICKS and spell.executed == 0, "released, effect still pending")
	tower.admit_crew(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 33)))
	_run(w, [shaman], func() -> bool: return spell.executed > 0)
	check(spell.executed == 1, "the delayed effect lands despite the new crew")
	_free_ward_world(w)


## Targeting UI (headless logic): SpellTargeting.ward_at names the warding tower.
func test_targeting_reports_the_ward() -> void:
	var w: Dictionary = _ward_world()
	var tower: Watchtower = _tower(w, w.tribe1)
	var st: SpellTargeting = SpellTargeting.new()
	st.setup(w.tc, w.tribe0, null)
	check(st.ward_at(_east_of(tower, 5.0)) == null, "unmanned: no ward under the cursor")
	tower.admit_crew(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 33)))
	check(st.ward_at(_east_of(tower, 5.0)) == tower, "manned: the cursor point is warded")
	check(st.ward_at(_east_of(tower, 15.0)) == null, "outside the ring: free")
	check(w.tc.spell_wards_against(w.tribe0).size() == 1, "one ring to draw for tribe 0")
	check(w.tc.spell_wards_against(w.tribe1).is_empty(), "none against its owner")
	st.free()
	_free_ward_world(w)
