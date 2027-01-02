extends TestBase

## Phase 7: AI state machine, AI behaviour through TribeCommands (symmetry —
## the AI cannot cheat), MatchConfig and the N-tribe win condition. The
## GameState script is instantiated directly (autoloads are absent in the
## headless test runner).

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const SITE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const WARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const FIREWARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/firewarrior_camp.tscn")
const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/temple.tscn")
const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const WATCHTOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const WOOD_DEPOT_SCENE: PackedScene = preload("res://scenes/buildings/wood_depot.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


## Standalone world with two tribes (0 = enemy/player stand-in, 1 = AI).
func _make_world(height: float = 5.0) -> Dictionary:
	var td: TerrainData = _flat_terrain(height)
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	return {
		"td": td, "nav": nav, "tribes": tribes,
		"unit_manager": um, "building_manager": bm,
		"tree_manager": tm, "wood_pile_manager": wpm, "commands": tc,
	}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _make_ai(w: Dictionary, tribe: Tribe, anchor: Vector2i) -> AIController:
	var ai: AIController = AIController.new()
	ai.setup(tribe, w.commands, w.unit_manager, w.building_manager,
		w.tree_manager, w.nav, anchor)
	return ai


# --- State machine (pure) ------------------------------------------------------------

func test_state_transitions() -> void:
	var low: Dictionary = AIState.make_snapshot(5, 5, 0, 1, 0, true)
	check(AIState.next_state(AIState.State.BUILD, low) == AIState.State.BUILD,
		"low population/buildings keeps BUILD")

	var built: Dictionary = AIState.make_snapshot(AIState.POP_FOR_TRAIN, 12, 0,
		AIState.MIN_HUTS_FOR_TRAIN, AIState.MIN_CAMPS_FOR_TRAIN, true)
	check(AIState.next_state(AIState.State.BUILD, built) == AIState.State.TRAIN,
		"essentials standing + population -> TRAIN (base finishes in parallel)")

	var army_ready: Dictionary = AIState.make_snapshot(30, 15, AIState.ARMY_ATTACK_SIZE,
		AIState.TARGET_HUTS, AIState.TARGET_CAMPS, true)
	check(AIState.next_state(AIState.State.TRAIN, army_ready) == AIState.State.ATTACK,
		"army at target + shaman alive -> ATTACK")

	var no_shaman: Dictionary = AIState.make_snapshot(30, 15, AIState.ARMY_ATTACK_SIZE,
		AIState.TARGET_HUTS, AIState.TARGET_CAMPS, false)
	check(AIState.next_state(AIState.State.TRAIN, no_shaman) == AIState.State.TRAIN,
		"dead shaman blocks the attack")

	var lost_huts: Dictionary = AIState.make_snapshot(30, 15, 5,
		0, AIState.TARGET_CAMPS, true)
	check(AIState.next_state(AIState.State.TRAIN, lost_huts) == AIState.State.BUILD,
		"losing every hut sends TRAIN back to BUILD")

	var decimated: Dictionary = AIState.make_snapshot(20, 10, AIState.ARMY_RETREAT_SIZE - 1,
		AIState.TARGET_HUTS, AIState.TARGET_CAMPS, true)
	check(AIState.next_state(AIState.State.ATTACK, decimated) == AIState.State.TRAIN,
		"decimated army falls back to TRAIN (base intact)")

	var decimated_no_base: Dictionary = AIState.make_snapshot(20, 10, 0, 0, 0, false)
	check(AIState.next_state(AIState.State.ATTACK, decimated_no_base) == AIState.State.BUILD,
		"decimated army + wrecked base falls back to BUILD")

	var attacking: Dictionary = AIState.make_snapshot(30, 10, AIState.ARMY_ATTACK_SIZE,
		AIState.TARGET_HUTS, AIState.TARGET_CAMPS, true)
	check(AIState.next_state(AIState.State.ATTACK, attacking) == AIState.State.ATTACK,
		"healthy attack keeps running")


## Seenland early-game lag: several AIs must not tick in the SAME frame —
## stagger_offset phase-shifts each 1-Hz tick so the per-second work spreads
## across the second (still exactly one tick per second per AI).
func test_ai_tick_stagger() -> void:
	var w: Dictionary = _make_world()
	var ais: Array[AIController] = []
	for i in range(3):
		var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
		ai.stagger_offset(float(i) / 3.0)
		ais.append(ai)
	# Feed 30-Hz deltas through the production _process path and record the
	# frame of each AI's first tick (visible via _tick_count).
	var first_frame: Array[int] = [-1, -1, -1]
	for f in range(120):
		for i in range(3):
			ais[i]._process(1.0 / 30.0)
			if first_frame[i] < 0 and ais[i]._tick_count > 0:
				first_frame[i] = f
	check(first_frame[0] >= 0 and first_frame[1] >= 0 and first_frame[2] >= 0,
		"every staggered AI ticked within the first 4 s")
	check(first_frame[0] != first_frame[1] and first_frame[1] != first_frame[2]
		and first_frame[0] != first_frame[2],
		"staggered AIs tick in three different frames (%s)" % [first_frame])
	# Still 1 Hz each: after 120 frames (4 s) every AI ticked 3-4 times.
	for i in range(3):
		check(ais[i]._tick_count >= 3 and ais[i]._tick_count <= 4,
			"AI %d keeps its 1-Hz cadence (%d ticks in 4 s)" % [i, ais[i]._tick_count])
	for ai in ais:
		ai.free()
	_free_world(w)


func test_training_mix() -> void:
	check(AIState.next_training_kind(0, 0, 0) == &"warrior",
		"empty army trains a warrior first (biggest share)")
	check(AIState.next_training_kind(6, 0, 0) == &"firewarrior",
		"warrior surplus -> firewarrior next")
	check(AIState.next_training_kind(5, 3, 0) == &"preacher",
		"warrior+firewarrior covered -> preacher next")
	var order: Array[StringName] = AIState.training_kind_order(6, 0, 0)
	check(order.size() == 3 and order[0] == &"firewarrior",
		"training_kind_order sorts all three kinds by deficit")


# --- Symmetry: the AI cannot cheat ----------------------------------------------------

func test_symmetry_no_cheat() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]

	# Invalid plot (out of bounds) -> no building, no side effects.
	var before: int = ai_tribe.buildings.size()
	var built: Building = w.commands.place_building(ai_tribe, HUT_SCENE, Vector2i(-10, -10))
	check(built == null, "place_building on an invalid cell fails for the AI")
	check(ai_tribe.buildings.size() == before, "failed placement adds no building")

	# Occupied plot -> second placement fails.
	var cell: Vector2i = Vector2i(60, 60)
	var first: Building = w.commands.place_building(ai_tribe, HUT_SCENE, cell)
	check(first != null, "valid placement works")
	check(w.commands.place_building(ai_tribe, HUT_SCENE, cell) == null,
		"occupied plot rejects the second building")

	# No stored charge -> cast fails; a charge without a living shaman too.
	ai_tribe.set_spells(Spell.create_default_set())
	check(not w.commands.cast_spell(ai_tribe, &"fireball", Vector3(60, 5, 60)),
		"cast without stored charge fails")
	var spell: Spell = ai_tribe.get_spell(&"fireball")
	spell.charges = 1
	check(not w.commands.cast_spell(ai_tribe, &"fireball", Vector3(60, 5, 60)),
		"cast without living shaman fails")
	check(spell.charges == 1, "failed cast keeps the charge")

	_free_world(w)


# --- BUILD tick -----------------------------------------------------------------------

func test_no_new_site_without_braves_or_free_technicians() -> void:
	var w: Dictionary = _make_world()
	var anchor: Vector2i = Vector2i(64, 64)
	var ai: AIController = _make_ai(w, w.tribes[1], anchor)
	var pos: Vector3 = w.nav.cell_to_world(anchor)
	w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, pos)
	ai.tick_ai()
	check(w.tribes[1].buildings.is_empty(), "warriors alone cannot start a site")
	var tech: Technician = w.unit_manager.spawn_unit(
		preload("res://scenes/units/technician.tscn"), 1, pos)
	tech.order_move(pos + Vector3.RIGHT * 10.0)
	ai.tick_ai()
	check(w.tribes[1].buildings.is_empty(), "a busy technician does not count")
	tech._stop_all()
	ai.tick_ai()
	check(w.tribes[1].buildings.size() == 1, "one free technician allows a site again")
	ai.free()
	_free_world(w)


func test_build_tick_places_construction_site() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	w.building_manager.place(SITE_SCENE, ai_tribe, anchor, 0, true)
	for i in range(10):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(6, i - 4)))
	# Plots need wood in reach — give the base a small grove.
	for i in range(4):
		w.tree_manager.spawn_tree(anchor + Vector2i(10 + 3 * i, 10), TreeResource.MAX_STAGE)
	var ai: AIController = _make_ai(w, ai_tribe, anchor)

	var buildings_before: int = ai_tribe.buildings.size()
	ai.tick_ai()
	check(ai.state == AIState.State.BUILD, "fresh base starts in BUILD")
	check(ai_tribe.buildings.size() == buildings_before + 1,
		"BUILD tick places a construction site via TribeCommands")
	var site: Building = ai_tribe.buildings[ai_tribe.buildings.size() - 1]
	check(site.under_construction, "the new building is a construction site")
	check(site is Hut, "the first building is a hut")

	ai.tick_ai()
	check(ai_tribe.buildings.size() == buildings_before + 1,
		"10 braves support only one construction site at a time")

	# More braves allow parallel sites: the next tick opens a second one
	# (a warrior camp — the first camp follows right after the first hut).
	for i in range(10):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(-6, i - 4)))
	ai.tick_ai()
	check(ai_tribe.buildings.size() == buildings_before + 2,
		"20 braves support a second parallel construction site")
	var second: Building = ai_tribe.buildings[ai_tribe.buildings.size() - 1]
	check(second is WarriorCamp,
		"the first training camp goes up right after the first hut")
	ai.tick_ai()
	check(ai_tribe.buildings.size() == buildings_before + 2,
		"the parallel-site cap holds (no third site with 20 braves)")

	ai.free()
	_free_world(w)


## Seenland early-game lag: a failed plot search backs off for a few ticks
## instead of re-running the expensive double ring scan every second.
func test_plot_search_cooldown_after_failure() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
	w.unit_manager.spawn_unit(BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(64, 64)))
	# 10h: "keine Baeume" ist KEIN Fehlschlag mehr — die letzte Rueckfallebene baut
	# auch auf kahlem Boden (Holz wird herangetragen). Fuer einen echten Fehlschlag
	# muss can_place_at ueberall scheitern: alles unter die Wasserlinie.
	for vz in range(w.td.size + 1):
		for vx in range(w.td.size + 1):
			w.td.set_vertex_height(vx, vz, 1.0)   # unter TerrainData.SEA_LEVEL
	w.nav.update_region(Rect2i(0, 0, w.td.size, w.td.size))
	AIController.dbg_plot_scans = 0
	ai.tick_ai()
	check(AIController.dbg_plot_scans == 1, "first tick runs the plot search")
	for i in range(AIController.PLOT_FAIL_COOLDOWN_TICKS):
		ai.tick_ai()
	check(AIController.dbg_plot_scans == 1,
		"the search is skipped during the cooldown")
	ai.tick_ai()
	check(AIController.dbg_plot_scans == 2,
		"after the cooldown the search runs again")
	ai.free()
	_free_world(w)


## On maps where can_place_at fails over huge areas (water) the ring scan is
## capped: it must not sweep all ~2800 cells of the 30-ring every tick.
func test_plot_search_scan_cap() -> void:
	var w: Dictionary = _make_world(1.0)   # below sea level -> nothing placeable
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
	w.unit_manager.spawn_unit(BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(64, 64)))
	AIController.dbg_plot_cells = 0
	ai.tick_ai()
	check(AIController.dbg_plot_cells <= AIController.MAX_PLOT_SCAN_CELLS + 1,
		"the ring scan stops at the cell cap (%d cells)" % AIController.dbg_plot_cells)
	ai.free()
	_free_world(w)


## 10g ERSETZT test_plot_reachable_success_cache: der Positiv-Cache
## (_reachable_plots) ist entfallen, weil die Pruefung jetzt ein Insel-Lookup ist
## und den zu cachen teurer waere als der Lookup. Die beiden Tests hier pruefen
## dafuer das WICHTIGERE: dass die Pruefung dieselbe Frage stellt wie die
## Nachkontrolle, und dass ein Bann wieder ablaeuft.
func test_plot_reachability_accepts_flat_ground() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
	check(ai._plot_reachable(Vector2i(70, 64), Vector2i(2, 2), 0),
		"flacher Bauplatz ist erreichbar")
	ai.free()
	_free_world(w)


## WICHTIG fuer eigene Insel-Tests: NavGrid._ensure_islands ist gegen
## ISLAND_REFRESH_MS gedrosselt. Wer vor der Terrainaenderung schon etwas
## Insel-basiertes abfragt, bekommt danach VERALTETE Labels — deshalb hier eine
## frische Welt und kein Aufruf vor dem Graben.
func test_plot_reachability_rejects_a_cut_off_patch() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(20, 20))
	for vz in range(w.td.size + 1):
		for vx in range(w.td.size + 1):
			var inner: bool = vx >= 74 and vx <= 86 and vz >= 74 and vz <= 86
			var outer: bool = vx >= 70 and vx <= 90 and vz >= 70 and vz <= 90
			if outer and not inner:
				w.td.set_vertex_height(vx, vz, 1.0)   # unter der Wasserlinie
	w.nav.update_region(Rect2i(Vector2i(68, 68), Vector2i(24, 24)))
	check(w.nav.island_at(Vector2i(78, 78)) != w.nav.island_at(Vector2i(20, 20)),
		"der Graben trennt wirklich (Testvoraussetzung)")
	check(not ai._plot_reachable(Vector2i(78, 78), Vector2i(2, 2), 0),
		"eine abgeschnittene Insel ist NICHT erreichbar")
	ai.free()
	_free_world(w)


func test_plot_ban_expires_so_a_landbridge_reopens_the_ground() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
	var cell: Vector2i = Vector2i(90, 90)
	ai._ban_plot(cell)
	check(ai._plot_banned(cell), "frisch gebannt")
	ai._tick_count += Balance.AI_PLOT_BAN_TICKS
	check(not ai._plot_banned(cell),
		"der Bann laeuft ab - eine Landbruecke kann das Land anschliessen "
			+ "(vor 10g galt er die ganze Sitzung)")
	ai.free()
	_free_world(w)


## The expansion anchor (nearest tree to the base) is cached for a few ticks
## and drops out when the tree disappears.
func test_expansion_anchor_cache() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
	var tree: TreeResource = w.tree_manager.spawn_tree(Vector2i(90, 64), 3)
	var anchor: Vector2i = ai._expansion_anchor()
	check(anchor == Vector2i(90, 64), "anchor is the nearest tree's cell")
	# A nearer tree appears — the cached anchor is kept during the TTL...
	w.tree_manager.spawn_tree(Vector2i(80, 64), 3)
	check(ai._expansion_anchor() == Vector2i(90, 64),
		"within the TTL the cached anchor is reused")
	# ...and re-picked after it.
	for i in range(AIController.EXPANSION_ANCHOR_TTL_TICKS + 1):
		ai._expansion_anchor()
	check(ai._expansion_anchor() == Vector2i(80, 64),
		"after the TTL the anchor is re-picked (nearer grove wins)")
	# A vanished anchor tree forces an immediate re-pick.
	w.tree_manager._remove_tree(w.tree_manager._occupied[Vector2i(80, 64)])
	w.tree_manager._remove_tree(tree)
	check(ai._expansion_anchor() == Vector2i(-1, -1),
		"without trees the anchor is empty again")
	ai.free()
	_free_world(w)


# --- Defence ---------------------------------------------------------------------

func test_defense_militia() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	w.building_manager.place(SITE_SCENE, ai_tribe, anchor, 0, true)
	for i in range(5):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(6, i)))
	# One enemy warrior walks into the village.
	var enemy: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0,
		w.nav.cell_to_world(anchor + Vector2i(2, 6)))
	var ai: AIController = _make_ai(w, ai_tribe, anchor)

	ai.tick_ai()
	var attacking: int = 0
	for unit in ai_tribe.units:
		if unit.state == Unit.State.ATTACK:
			attacking += 1
	check(attacking > 0,
		"a lone raider triggers the brave militia (explicit attack order)")
	check(is_instance_valid(enemy), "the enemy itself is untouched by the order")

	ai.free()
	_free_world(w)


func test_defense_hopeless_no_suicide() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	for i in range(10):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 0,
			w.nav.cell_to_world(anchor + Vector2i(2 + (i % 3), 4 + i / 3)))
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
		w.nav.cell_to_world(anchor + Vector2i(-4, 0)))
	var ai: AIController = _make_ai(w, ai_tribe, anchor)

	ai.tick_ai()
	check(brave.state != Unit.State.ATTACK,
		"hopeless odds: the lone brave is not sent into a suicide defence")

	ai.free()
	_free_world(w)


# --- Wood piles: only near the site -------------------------------------------------

func test_wood_pile_only_near_site() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var site_cell: Vector2i = Vector2i(60, 60)
	var hut: Building = w.commands.place_building(tribe, HUT_SCENE, site_cell)
	check(hut != null, "construction site placed")
	var brave: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
		w.nav.cell_to_world(site_cell + Vector2i(4, 0))) as Brave
	brave.order_build(hut)

	# A far pile (way beyond JOB_TREE_RADIUS — e.g. in an enemy base) must be
	# ignored; with a tree nearby the brave chops instead.
	w.wood_pile_manager.deposit(w.nav.cell_to_world(Vector2i(120, 120)), 3)
	w.tree_manager.spawn_tree(Vector2i(66, 66), TreeResource.MAX_STAGE)
	check(brave._try_fetch_wood(), "a wood source is found")
	check(brave.task == Brave.Task.CHOP,
		"the distant pile is ignored — the nearby tree wins")

	# A pile near the site takes priority again (leftovers get used first).
	w.wood_pile_manager.deposit(w.nav.cell_to_world(Vector2i(70, 60)), 3)
	check(brave._try_fetch_wood(), "a wood source is found again")
	check(brave.task == Brave.Task.PICKUP,
		"a pile near the site is preferred over the tree")

	ai_cleanup_brave(brave)
	_free_world(w)


## Releases claims so freeing the world does not warn (tree claims etc.).
func ai_cleanup_brave(brave: Brave) -> void:
	brave._interrupt_tasks()


# --- Fragile construction sites (spells wreck them outright) --------------------------

func test_fragile_construction_site() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var site: Building = w.commands.place_building(tribe, HUT_SCENE, Vector2i(60, 60))
	check(site != null and site.under_construction, "construction site placed")
	# A bare plot (no wood built in) takes no damage at all (2026-11-23) ...
	site.apply_destruction_stages(1)
	check(site.health > 0 and site in tribe.buildings, "a bare plot ignores the hit")
	# ... from the first built-in wood on it is a fragile scaffold.
	for c in site._flatten_remaining.keys():
		site.work_flatten(c, 100.0)
	site.wood_delivered = 1
	site.add_build_progress(0.01)
	site.apply_destruction_stages(1)
	check(site.health == 0, "one staged spell hit levels a construction site")
	check(not site.under_construction,
		"the wreck is no longer under construction (workers drop it)")
	check(not (site in tribe.buildings), "the wreck left the tribe registry")

	# A finished building still takes staged damage normally.
	var hut: Building = w.building_manager.place(HUT_SCENE, tribe, Vector2i(80, 80), 0, true)
	hut.apply_destruction_stages(1)
	check(hut.health > 0 and hut.destruction_stage() == 1,
		"a finished building only drops one stage per hit")

	_free_world(w)


# --- Gradually bigger waves ------------------------------------------------------------

func test_attack_wave_growth() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
	check(ai.attack_wave_size == AIState.ARMY_ATTACK_SIZE,
		"the first wave uses the base attack size")
	ai.state = AIState.State.ATTACK
	ai.tick_ai()   # empty tribe -> falls back, wave grows
	check(ai.state != AIState.State.ATTACK, "empty tribe falls out of ATTACK")
	check(ai.attack_wave_size == AIState.ARMY_ATTACK_SIZE + AIState.ATTACK_WAVE_GROWTH,
		"the next wave target grew after the attack ended")

	# The snapshot carries the dynamic target into the state machine.
	var snap: Dictionary = AIState.make_snapshot(30, 10, AIState.ARMY_ATTACK_SIZE,
		AIState.TARGET_HUTS, AIState.TARGET_CAMPS, true)
	snap["army_target"] = AIState.ARMY_ATTACK_SIZE + AIState.ATTACK_WAVE_GROWTH
	check(AIState.next_state(AIState.State.TRAIN, snap) == AIState.State.TRAIN,
		"the old army size no longer triggers the bigger wave")
	snap["army"] = snap["army_target"]
	check(AIState.next_state(AIState.State.TRAIN, snap) == AIState.State.ATTACK,
		"reaching the grown target triggers the attack")

	ai.free()
	_free_world(w)


# --- Endless scaling & expansion --------------------------------------------------------

func test_endless_building_scaling() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(64, 64))
	# Full base: TARGET_HUTS huts + one camp of each kind, all pre-built.
	for i in range(AIState.TARGET_HUTS):
		w.building_manager.place(HUT_SCENE, tribe, Vector2i(40 + 6 * i, 40), 0, true)
	# The base wood rack is new in 10e and comes right after the first camp —
	# without it every check below would just ask for the rack.
	w.building_manager.place(preload("res://scenes/buildings/wood_depot.tscn"),
		tribe, Vector2i(36, 44), 0, true)
	w.building_manager.place(WARRIOR_CAMP_SCENE, tribe, Vector2i(40, 50), 0, true)
	w.building_manager.place(preload("res://scenes/buildings/firewarrior_camp.tscn"),
		tribe, Vector2i(48, 50), 0, true)
	w.building_manager.place(preload("res://scenes/buildings/temple.tscn"),
		tribe, Vector2i(56, 50), 0, true)
	# A forester too (phase 7d): with no trees near the base the AI wants one
	# before expanding, so the "full base" must include it for this check.
	w.building_manager.place(preload("res://scenes/buildings/forester.tscn"),
		tribe, Vector2i(56, 58), 0, true)
	# Since 2026-12-20 every AI builds a ritual chamber after the temple: the golem
	# spells only charge while one stands (Tribe.SPELL_PREREQUISITES). Since 2026-12-21 the
	# chamber needs a finished watchtower, so the tower comes first.
	check(ai._next_building_scene(ai.build_tick_cache()) == AIController.WATCHTOWER_SCENE,
		"after the temple the AI builds the watchtower as the key to the chamber")
	w.building_manager.place(AIController.WATCHTOWER_SCENE, tribe, Vector2i(64, 50), 0, true)
	check(ai._next_building_scene(ai.build_tick_cache()) == AIController.RITUAL_CHAMBER_SCENE,
		"then the ritual chamber as the golem key")
	check(w.building_manager.place(AIController.RITUAL_CHAMBER_SCENE,
		tribe, Vector2i(64, 58), 0, true) != null, "chamber placed")
	# 10h Teil 2: jede noch ausbaubare Huette ohne Regal bekommt zuerst eines — das
	# finanziert ihre Ausbaustufen ohne einen einzigen KI-Befehl. Steht VOR den
	# Werkstaetten (Wohnraum vor Fahrzeugen), also hier abarbeiten.
	check(ai._next_building_scene(ai.build_tick_cache()) == AIController.WOOD_DEPOT_SCENE,
		"vor den Werkstaetten kommen die Huetten-Regale (10h Teil 2)")
	for i in range(Balance.AI_MAX_HUT_RACKS):
		var needy: Building = ai._hut_needing_rack(ai.build_tick_cache())
		if needy == null:
			break
		if _place_rack_for(w, tribe, needy) == null:
			break
	# And the workshop (phase 7f): it follows right after the temple.
	var shop: Building = w.building_manager.place(
		preload("res://scenes/buildings/workshop.tscn"), tribe, Vector2i(64, 50), 0, true)
	# 10g Teil 4: eine Werkstatt OHNE Holzregal bekommt zuerst eines — ein Regal im
	# Absorptionsradius zaehlt als ihr Bestand (Workshop.stock_wood) und beendet ihren
	# Holzhol-Zyklus. Das steht bewusst VOR der naechsten Werkstatt.
	check(ai._next_building_scene(ai.build_tick_cache()) == AIController.WOOD_DEPOT_SCENE,
		"nach der Werkstatt kommt ihr Holzregal (10g Teil 4)")
	_place_rack_for(w, tribe, shop)
	# The workshop (catapults AND fire rams since 2026-12-11 — the fire-ram
	# workshop is retired) is followed by the two defensive watchtowers (phase 7h),
	# then the training hall the wharf needs (prerequisite) and the expensive
	# airship wharf — the full base includes all of them before the endless
	# scaling kicks in.
	check(ai._next_building_scene(ai.build_tick_cache()) == AIController.WATCHTOWER_SCENE,
		"after the workshop the AI builds a watchtower (no fire-ram workshop any more)")
	for i in range(Balance.AI_TARGET_WATCHTOWERS):
		w.building_manager.place(preload("res://scenes/buildings/watchtower.tscn"),
			tribe, Vector2i(40 + 4 * i, 64), 0, true)
	check(ai._next_building_scene(ai.build_tick_cache()) == AIController.TRAINING_HALL_SCENE,
		"after the towers the AI builds the training hall for the wharf")
	w.building_manager.place(preload("res://scenes/buildings/training_hall.tscn"),
		tribe, Vector2i(72, 50), 0, true)
	check(ai._next_building_scene(ai.build_tick_cache()) == AIController.AIRSHIP_WHARF_SCENE,
		"then the airship wharf")
	var wharf: Building = w.building_manager.place(
		preload("res://scenes/buildings/airship_wharf.tscn"), tribe, Vector2i(72, 60), 0, true)
	_place_rack_for(w, tribe, wharf)
	check(ai._next_building_scene(ai.build_tick_cache()) == null,
		"full base without housing pressure: nothing to build")

	# 10g: extra camps no longer follow the HUT COUNT but the BRAVE STREAM — an
	# unmanned hut delivers nothing, so two more empty huts must NOT raise the camp
	# target. Manning them does, because growth_per_minute() then rises.
	w.building_manager.place(HUT_SCENE, tribe, Vector2i(40, 58), 0, true)
	w.building_manager.place(HUT_SCENE, tribe, Vector2i(48, 58), 0, true)
	# Gepruefte Absicht ist "kein zusaetzliches LAGER", nicht "gar nichts": die zwei
	# frischen Huetten wollen seit 10h Teil 2 ein Holzregal, und das ist richtig.
	var next_scene: PackedScene = ai._next_building_scene(ai.build_tick_cache())
	check(next_scene != AIController.WARRIOR_CAMP_SCENE
			and next_scene != AIController.FIREWARRIOR_CAMP_SCENE
			and next_scene != AIController.TEMPLE_SCENE,
		"unbemannte Zusatzhuetten heben das Lagerziel NICHT (Strom statt Huettenzahl)")

	# Housing pressure: population at 80% capacity -> a new hut, forever.
	var braves: Array[Brave] = []
	var need: int = int(float(tribe.housing_capacity()) * Balance.AI_HOUSING_PRESSURE)
	for i in range(need):
		var brave: Brave = Brave.new()
		braves.append(brave)
		tribe.add_unit(brave)
	check(ai._next_building_scene(ai.build_tick_cache()) == AIController.HUT_SCENE,
		"housing pressure always asks for another hut")

	for brave in braves:
		brave.free()
	ai.free()
	_free_world(w)


func test_expansion_toward_wood() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
	# No trees near the base, a grove far away: the plot search expands there.
	for i in range(4):
		w.tree_manager.spawn_tree(Vector2i(100 + 3 * (i % 2), 100 + 3 * (i / 2)),
			TreeResource.MAX_STAGE)
	var cell: Vector2i = ai._find_plot(Vector2i(4, 4))
	check(cell.x >= 0, "an expansion plot is found at the distant wood")
	check(Vector2(cell - Vector2i(100, 100)).length() < 40.0,
		"the plot sits near the distant grove, not near the empty base")

	ai.free()
	_free_world(w)


## Phase 10j: an anchor sitting right at the disc's rim must still find somewhere to
## build. The void costs no search budget — unlike water it can NEVER become buildable,
## so scanning it is pure waste, and on the corner-anchor maps the rim is only ~15 cells
## from the base while the AI runs the OPEN profile (radius 40). Without the filter a
## large share of every ring burned AI_MAX_PLOT_SCAN_CELLS on cells that could never be
## a plot, and the search came back empty.
##
## Deliberately NOT asserted: that a rim search scans FEWER cells. Skipping the void
## lets the sweep reach further out, so it legitimately inspects more real cells. The
## outcome the filter exists for is that a plot is found at all.
func test_plot_search_still_succeeds_from_an_anchor_at_the_rim() -> void:
	var w: Dictionary = _make_world()
	var mid: int = w.td.size / 2
	var last: int = mid
	while w.td.in_disc(Vector2i(last + 1, mid)):
		last += 1
	var anchor: Vector2i = Vector2i(last - 1, mid)
	var ai: AIController = _make_ai(w, w.tribes[1], anchor)
	for i in range(4):
		w.tree_manager.spawn_tree(Vector2i(last - 8 + i % 2, mid - 3 + i),
			TreeResource.MAX_STAGE)
	ai.dbg_plot_cells = 0
	# NB: _find_plot's first argument is the FOOTPRINT — the anchors come from
	# setup()/`_settlement_anchors`, not from here.
	var cell: Vector2i = ai._find_plot(Vector2i(2, 2))
	check(cell.x >= 0, "a rim anchor still finds a plot (%s)" % cell)
	check(w.td.in_disc(cell), "and it is on real ground, not out in the void")
	check(ai.dbg_plot_cells <= Balance.AI_MAX_PLOT_SCAN_CELLS + 1,
		"the scan cap still holds (%d cells)" % ai.dbg_plot_cells)
	ai.free()
	_free_world(w)


# --- TRAIN tick -----------------------------------------------------------------------

func test_train_tick_enrolls_braves() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	var camp: TrainingBuilding = w.building_manager.place(
		WARRIOR_CAMP_SCENE, ai_tribe, anchor, 0, true) as TrainingBuilding
	check(camp != null and camp.is_usable(), "pre-built warrior camp is usable")
	for i in range(12):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(8, i - 6)))
	var ai: AIController = _make_ai(w, ai_tribe, anchor)

	ai._tick_train(ai.build_tick_cache())
	check(camp.incoming.size() == AIState.train_batch(12),
		"TRAIN tick enrols a batch of braves at the camp")
	var training: int = 0
	for unit in ai_tribe.units:
		if unit.state == Unit.State.TRAIN:
			training += 1
	check(training == AIState.train_batch(12), "enrolled braves are in TRAIN state")

	# The economy floor is respected: never train below MIN_ECONOMY_BRAVES.
	var braves_left: int = 0
	for unit in ai_tribe.units:
		if unit is Brave and unit.state != Unit.State.TRAIN:
			braves_left += 1
	check(braves_left >= AIState.min_economy_braves(12) - AIState.train_batch(12),
		"a minimum economy crew stays out of training")

	ai.free()
	_free_world(w)


## Nutzervorgabe 2026-11-23: die KI schickt nicht mehr so viele Leute an EIN
## Ausbildungsgebaeude (AI_TRAIN_QUEUE_PER_CAMP), verteilt auf alle Lager einer Art
## und plant lieber ein weiteres Lager, wenn alle Schlangen eine Weile voll stehen.
func test_ai_keeps_training_lines_short_and_builds_another_camp() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	var camp: TrainingBuilding = w.building_manager.place(
		WARRIOR_CAMP_SCENE, ai_tribe, anchor, 0, true) as TrainingBuilding
	for i in range(80):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(10 + i % 10, i / 10 - 4)))
	var ai: AIController = _make_ai(w, ai_tribe, anchor)
	for t in range(6):
		ai._tick_train(ai.build_tick_cache())
	check(camp.queue_limit == Balance.AI_TRAIN_QUEUE_PER_CAMP, "the AI caps its own line")
	check(camp.queue_load() == Balance.AI_TRAIN_QUEUE_PER_CAMP,
		"six batches, but only %d braves at the one camp (got %d)"
			% [Balance.AI_TRAIN_QUEUE_PER_CAMP, camp.queue_load()])
	# The line stays full: after AI_CAMP_BACKLOG_TICKS ticks the AI wants a second camp.
	var backlog: Dictionary = {}
	for t in range(Balance.AI_CAMP_BACKLOG_TICKS):
		ai._tick_count += 1
		backlog = ai._camp_backlog(ai.build_tick_cache())
	check(backlog.get(&"warrior_camp", false), "full lines for a while = backlog")
	var counts: Dictionary = {"warrior_camp": 1, "firewarrior_camp": 1, "temple": 1,
		"brave_stream": 0.0}
	check(AIState.missing_camp_kind(counts) == &"", "without backlog: one camp each is enough")
	counts["camp_backlog"] = backlog
	check(AIState.missing_camp_kind(counts) == &"warrior_camp", "with backlog: another barracks")
	# A second barracks: the batch spreads over both lines, each capped.
	var camp2: TrainingBuilding = w.building_manager.place(
		WARRIOR_CAMP_SCENE, ai_tribe, anchor + Vector2i(0, 14), 0, true) as TrainingBuilding
	for t in range(4):
		ai._tick_train(ai.build_tick_cache())
	check(camp2.queue_load() > 0 and camp2.queue_load() <= Balance.AI_TRAIN_QUEUE_PER_CAMP
		and camp.queue_load() <= Balance.AI_TRAIN_QUEUE_PER_CAMP,
		"the second line fills too, both capped (%d / %d)" % [camp.queue_load(), camp2.queue_load()])
	# While that camp is still a site, the backlog does not ask for a third.
	ai._tick_count += 1
	ai._camp_full_ticks.clear()
	var site: Building = w.building_manager.place(
		WARRIOR_CAMP_SCENE, ai_tribe, anchor + Vector2i(16, 14), 0, false)
	for t in range(Balance.AI_CAMP_BACKLOG_TICKS):
		ai._tick_count += 1
		backlog = ai._camp_backlog(ai.build_tick_cache())
	check(not backlog.get(&"warrior_camp", false), "a barracks under construction: no further one")
	check(site != null, "(site placed)")
	ai.free()
	_free_world(w)


## Naturhain (Nutzervorgabe 2026-12-29): Hirschkrieger im Kriegeranteil, Braves nur paarweise.
func _grove_world(braves: int) -> Dictionary:
	var w: Dictionary = _make_world()
	var anchor: Vector2i = Vector2i(64, 64)
	w["camp"] = w.building_manager.place(WARRIOR_CAMP_SCENE, w.tribes[1], anchor, 0, true)
	w["grove"] = w.building_manager.place(AIController.NATURE_GROVE_SCENE, w.tribes[1],
		anchor + Vector2i(0, 14), 0, true)
	for i in range(braves):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(10 + i % 10, i / 10 - 4)))
	w["ai"] = _make_ai(w, w.tribes[1], anchor)
	return w


func test_ai_sends_braves_to_the_grove_in_pairs() -> void:
	var w: Dictionary = _grove_world(80)
	var ai: AIController = w.ai
	var grove: TrainingBuilding = w.grove
	for t in range(8):
		ai._tick_train(ai.build_tick_cache())
		check(grove.queue_load() % 2 == 0, "tick %d: only pairs at the grove (%d)" % [t, grove.queue_load()])
	check(grove.queue_load() == Balance.AI_TRAIN_QUEUE_PER_CAMP,
		"the grove's line fills up to the AI's limit (%d)" % grove.queue_load())
	check((w.camp as TrainingBuilding).queue_load() > 0, "the barracks keeps training warriors")
	ai.free()
	_free_world(w)


func test_ai_sends_the_missing_partner_to_the_grove() -> void:
	var w: Dictionary = _grove_world(30)
	var ai: AIController = w.ai
	var grove: TrainingBuilding = w.grove
	ai._tick_grove_pairs(ai.build_tick_cache())
	check(grove.queue_load() == 0, "nobody there: nobody sent")
	(w.tribes[1].units[0] as Brave).order_train(grove)
	check(grove.queue_load() == 1, "setup: one alone (a hut's rally point)")
	ai._tick_grove_pairs(ai.build_tick_cache())
	check(grove.queue_load() == 2, "his partner follows at once")
	ai._tick_grove_pairs(ai.build_tick_cache())
	check(grove.queue_load() == 2, "and nobody else")
	ai.free()
	_free_world(w)
	# Without a surplus over the economy crew he waits, but not for good.
	w = _grove_world(Balance.AI_MIN_ECONOMY_BRAVES)
	ai = w.ai
	grove = w.grove
	(w.tribes[1].units[0] as Brave).order_train(grove)
	for t in range(Balance.AI_GROVE_LONE_TICKS - 1):
		ai._tick_grove_pairs(ai.build_tick_cache())
	check(grove.queue_load() == 1, "no surplus: the economy crew stays")
	ai._tick_grove_pairs(ai.build_tick_cache())
	check(grove.queue_load() == 2, "after AI_GROVE_LONE_TICKS the partner comes anyway")
	ai.free()
	_free_world(w)


func test_ai_trains_stag_warriors_and_marches_with_them() -> void:
	var w: Dictionary = _grove_world(40)
	var ai: AIController = w.ai
	for t in range(60 * 30):
		if t % 30 == 0:
			ai._tick_train(ai.build_tick_cache())
		w.unit_manager.tick_units(1.0 / 30.0)
		w.unit_manager.tick(1.0 / 30.0)
		w.building_manager.tick(1.0 / 30.0)
	var cache: AIController.TickCache = ai.build_tick_cache()
	var stags: int = cache.kind_counts[&"stag_warrior"]
	check(stags > 0 and cache.kind_counts[&"warrior"] > 0,
		"both kinds come out (%s)" % str(cache.kind_counts))
	var marching: int = 0
	for u in cache.army:
		if u is StagWarrior:
			marching += 1
	check(marching == stags and cache.army_count == stags + int(cache.kind_counts[&"warrior"]),
		"they count as army and march with it")
	ai.free()
	_free_world(w)


func test_ai_notices_that_one_grove_is_not_enough() -> void:
	var w: Dictionary = _grove_world(30)
	var ai: AIController = w.ai
	for i in range(6 * Balance.AI_GROVE_LAG):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, w.nav.cell_to_world(Vector2i(80 + i % 10, 80 + i / 10)))
	var backlog: Dictionary = {}
	for t in range(Balance.AI_CAMP_BACKLOG_TICKS):
		ai._tick_count += 1
		backlog = ai._camp_backlog(ai.build_tick_cache())
	check(not backlog.get(&"nature_grove", false), "an idle grove lacks braves, not a second grove")
	for i in range(Balance.NATURE_GROVE_BRAVES_PER_UNIT):
		(w.tribes[1].units[i] as Brave).order_train(w.grove)
	for t in range(Balance.AI_CAMP_BACKLOG_TICKS):
		ai._tick_count += 1
		backlog = ai._camp_backlog(ai.build_tick_cache())
	check(backlog.get(&"nature_grove", false), "it works and still falls behind: another one")
	for i in range(Balance.NATURE_GROVE_BRAVES_PER_UNIT):
		(w.tribes[1].units[i] as Brave).order_move(w.nav.cell_to_world(Vector2i(70, 90)))
	check((w.grove as TrainingBuilding).queue_load() == 0, "setup: the line is empty again")
	ai._tick_count += 1
	ai._camp_backlog(ai.build_tick_cache())
	check(int(ai._camp_full_ticks[&"nature_grove"]) == Balance.AI_CAMP_BACKLOG_TICKS - 1,
		"a short gap in the line does not start the count over")
	ai.free()
	_free_world(w)


func test_ai_hut_rallies_include_the_grove() -> void:
	var w: Dictionary = _grove_world(4)
	var ai: AIController = w.ai
	for i in range(4):
		w.building_manager.place(HUT_SCENE, w.tribes[1], Vector2i(30 + i * 5, 50), 0, true)
	ai.state = AIState.State.TRAIN
	ai._tick_count = Balance.AI_HUT_RALLY_TICK_INTERVAL
	var cache: AIController.TickCache = ai.build_tick_cache()
	ai._tick_hut_rallies(cache)
	var to_grove: int = 0
	var to_camp: int = 0
	for hut in cache.huts:
		to_grove += 1 if hut.rally_training_building() == w.grove else 0
		to_camp += 1 if hut.rally_training_building() == w.camp else 0
	check(to_grove > 0 and to_camp == 0, "no stag warrior yet: the warriors' huts feed the grove")
	for i in range(4):
		w.unit_manager.spawn_unit(NatureGrove.STAG_WARRIOR_SCENE, 1,
			w.nav.cell_to_world(Vector2i(80, 80 + i)))
	ai._tick_hut_rallies(ai.build_tick_cache())
	to_grove = 0
	for hut in cache.huts:
		to_grove += 1 if hut.rally_training_building() == w.grove else 0
	check(to_grove == 0, "their part filled: back to the barracks")
	ai.free()
	_free_world(w)


# --- Win condition ---------------------------------------------------------------------

func _usable_hut() -> Building:
	var hut: Building = HUT_SCENE.instantiate() as Building
	hut.under_construction = false
	return hut


func test_defeat_condition() -> void:
	var tribe: Tribe = Tribe.new(0)
	check(GameStateScript.is_tribe_defeated(tribe),
		"empty tribe counts as defeated")

	var brave: Brave = Brave.new()
	tribe.add_unit(brave)
	check(not GameStateScript.is_tribe_defeated(tribe),
		"a living unit keeps the tribe alive")
	brave.state = Unit.State.DEAD
	check(GameStateScript.is_tribe_defeated(tribe),
		"a dead unit does not keep the tribe alive")
	tribe.remove_unit(brave)

	# Phase 10d: buildings no longer save a tribe. A hut only produces WITH crew,
	# and crew members are units themselves — with zero units every hut is idle
	# forever, so it must not keep a dead tribe in the match.
	var hut: Building = _usable_hut()
	tribe.add_building(hut)
	check(GameStateScript.is_tribe_defeated(tribe),
		"a usable hut cannot save a tribe without units (10d: no crew, no spawns)")
	tribe.remove_building(hut)
	hut.free()

	var site: Building = SITE_SCENE.instantiate() as Building
	site.under_construction = false
	tribe.add_building(site)
	check(GameStateScript.is_tribe_defeated(tribe),
		"a reincarnation site cannot save a tribe without units either (10d)")
	tribe.remove_building(site)
	site.free()

	var camp: Building = WARRIOR_CAMP_SCENE.instantiate() as Building
	camp.under_construction = false
	tribe.add_building(camp)
	check(GameStateScript.is_tribe_defeated(tribe),
		"a training building alone cannot save a tribe without units")
	tribe.remove_building(camp)
	camp.free()
	brave.free()


func test_n_tribe_win_condition() -> void:
	var gs: Node = GameStateScript.new()
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1), Tribe.new(2)]
	var braves: Array[Brave] = []
	for tribe in tribes:
		var brave: Brave = Brave.new()
		braves.append(brave)
		tribe.add_unit(brave)
	gs.tribes = tribes

	var defeated: Array[int] = []
	var winner: Array[int] = []
	gs.tribe_defeated.connect(func(id: int) -> void: defeated.append(id))
	gs.match_ended.connect(func(id: int) -> void: winner.append(id))
	gs.start_win_tracking()

	gs.check_defeats()
	check(defeated.is_empty(), "nobody defeated at match start")

	# First AI falls -> defeated, but the match keeps running (2 tribes left).
	braves[1].state = Unit.State.DEAD
	gs.check_defeats()
	check(defeated == ([1] as Array[int]), "tribe 1 is defeated")
	check(winner.is_empty() and not gs.match_over,
		"two survivors -> the match keeps running")

	# Second AI falls -> only the player remains: victory.
	braves[2].state = Unit.State.DEAD
	gs.check_defeats()
	check(gs.match_over, "one survivor ends the match")
	check(winner == ([0] as Array[int]), "the player is the winner")

	# Player defeated while AIs live -> immediate loss.
	var gs2: Node = GameStateScript.new()
	var tribes2: Array[Tribe] = [Tribe.new(0), Tribe.new(1), Tribe.new(2)]
	var braves2: Array[Brave] = []
	for tribe in tribes2:
		var brave: Brave = Brave.new()
		braves2.append(brave)
		tribe.add_unit(brave)
	gs2.tribes = tribes2
	var winner2: Array[int] = []
	gs2.match_ended.connect(func(id: int) -> void: winner2.append(id))
	gs2.start_win_tracking()
	braves2[0].state = Unit.State.DEAD
	gs2.check_defeats()
	check(gs2.match_over, "player defeat ends the match immediately")
	check(winner2.size() == 1 and winner2[0] != 0,
		"an AI tribe is reported as winner")

	for brave in braves:
		brave.free()
	for brave in braves2:
		brave.free()
	gs.free()
	gs2.free()


# --- MatchConfig ------------------------------------------------------------------------

func test_match_config() -> void:
	check(MatchConfig.skirmish(1).tribe_count() == 2, "1 AI -> 2 tribes")
	check(MatchConfig.skirmish(3).tribe_count() == 4, "3 AIs -> 4 tribes")
	check(MatchConfig.skirmish(99).ai_count == MatchConfig.MAX_AI,
		"AI count is clamped to MAX_AI")
	check(MatchConfig.skirmish(0).tribe_count() == 2,
		"AI count is clamped to MIN_AI")
	check(MatchConfig.start_mission().tribe_count() == 2,
		"start mission runs with 2 tribes")
	check(MatchConfig.debug_battle().tribe_count() == 2,
		"debug battle runs with 2 tribes")


# --- Spell heuristics (7c) ----------------------------------------------------------------

## Arms exactly one spell with a stored charge (all others stay empty), so a
## successful cast proves the heuristic picked that spell.
func _arm_only(tribe: Tribe, id: StringName) -> void:
	if tribe.spells.is_empty():
		tribe.set_spells(Spell.create_default_set())
	for s in tribe.spells:
		s.charges = 1 if s.id == id else 0


func _pending_spell_id(tribe: Tribe) -> StringName:
	var shaman = tribe.shaman
	if shaman == null or not is_instance_valid(shaman) \
			or (shaman as Shaman).pending_spell == null:
		return &""
	return (shaman as Shaman).pending_spell.id


func test_ai_casts_volcano_on_building_cluster() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(43, 38), 0, true)
	w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(43, 43), 0, true)
	_arm_only(ai_tribe, &"volcano")
	ai._cast_spells()
	# Worth it (2026-12-05): 1600 mana are not spent on two bare huts.
	check(_pending_spell_id(ai_tribe) == &"",
		"two huts alone are not worth a volcano")
	w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(47, 38), 0, true)
	w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(47, 43), 0, true)
	for i in range(4):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(46.0 + float(i), 5, 42))
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"volcano",
		"a village (four huts and their warriors) -> volcano")
	ai.free()
	_free_world(w)


func test_ai_casts_sink_on_coastal_building() -> void:
	var w: Dictionary = _make_world(3.5)   # low coastal shelf
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 3.5, 40))
	w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(43, 38), 0, true)
	_arm_only(ai_tribe, &"sink")
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"",
		"a single bare hut is not worth a sink (2026-12-05)")
	w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(43, 42), 0, true)
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"sink",
		"coastal enemy buildings -> sink (flooding)")
	ai.free()
	_free_world(w)


func test_ai_casts_flatten_on_slope_building() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[0],
		Vector2i(43, 38), 0, true)
	# Terrain step right next to the hut: a flatten there breaks the foundation
	# (step must exceed the sturdier 2.0 m break threshold + margin).
	for vz in range(37, 44):
		for vx in range(48, 55):
			w.td.set_vertex_height(vx, vz, 8.0)
	check(hut.health > 0, "hut standing before the cast")
	_arm_only(ai_tribe, &"flatten")
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"flatten",
		"building next to a height step -> flatten (foundation break)")
	var edge: float = (ai_tribe.shaman as Shaman).pending_target.x - FlattenSpell.HALF_EXTENT
	check(edge > hut.cell.x and edge < hut.cell.x + hut.footprint.x,
		"the western edge of the spell cuts through the hut foundation")
	ai.free()
	_free_world(w)


func test_ai_casts_firestorm_on_big_cluster() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	# The shaman stands OUTSIDE the rain's spread radius (7,2 m) of the cluster:
	# since 2026-09-06 the firestorm burns friends too and the AI holds it when
	# an own unit — herself included — would stand in it.
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(34, 5, 40))
	for i in range(6):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 0,
			Vector3(44 + 0.6 * float(i % 3), 5, 40 + 0.6 * float(i % 2)))
	_arm_only(ai_tribe, &"firestorm")
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"firestorm",
		"big enemy cluster -> firestorm before fireball")
	ai.free()
	_free_world(w)


## Spell ward (phase 10m, user spec 2026-12-07): the same big cluster under a MANNED
## enemy watchtower is no spell target — the AI orders nothing onto it (not once, not
## every tick), and as soon as the crew leaves it casts again.
func test_ai_respects_the_watchtower_spell_ward() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(34, 5, 40))
	for i in range(6):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 0,
			Vector3(44 + 0.6 * float(i % 3), 5, 40 + 0.6 * float(i % 2)))
	var tower: Watchtower = w.building_manager.place(WATCHTOWER_SCENE, w.tribes[0],
		Vector2i(47, 35), 0, true) as Watchtower
	var guard: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(48, 5, 38))
	check(tower.admit_crew(guard), "the enemy tower is manned")
	_arm_only(ai_tribe, &"firestorm")
	for s in ai_tribe.spells:
		if s.id == &"fireball":
			s.charges = s.max_charges   # a full fireball stock would be spent anywhere
	for i in range(5):
		ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"", "nothing is cast into the ward")
	check(not ai._spell_worth(&"firestorm", Vector3(44.6, 5, 40.3), 7.0),
		"a warded point is never worth a spell")
	check(int(ai.dbg_ward_skips.get(&"firestorm", 0)) >= 1, "the ward skip is counted")
	tower.eject_crew(0)
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) != &"", "crew gone: the AI casts on the cluster again")
	ai.free()
	_free_world(w)


## Ward breaking (phase 10m tactic): enemy hut near the AI, a manned enemy tower
## warding it a little further off. Returns the world plus its pieces.
func _ward_break_world() -> Dictionary:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(40, 40))
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(60, 40), 0, true)
	var tower: Watchtower = w.building_manager.place(WATCHTOWER_SCENE, w.tribes[0],
		Vector2i(66, 40), 0, true) as Watchtower
	var guard: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(67, 5, 43))
	w["ai"] = ai
	w["hut"] = hut
	w["tower"] = tower
	w["guard"] = guard
	return w


func test_ai_wave_goes_for_the_warding_tower() -> void:
	var w: Dictionary = _ward_break_world()
	var ai: AIController = w.ai
	var tower: Watchtower = w.tower
	check(ai._attack_target_position().is_equal_approx(w.hut.center_world()),
		"unmanned tower: the wave goes for the nearest building (the hut)")
	check(ai._ward_tower == null, "no ward to break")
	check(tower.admit_crew(w.guard), "the tower is manned")
	check(w.commands.spell_ward_at(w.tribes[1], w.hut.center_world()) == tower,
		"the hut lies in the tower's ward")
	check(ai._attack_target_position().is_equal_approx(tower.center_world()),
		"manned: the wave goes for the warding tower first")
	check(ai._ward_tower == tower, "and remembers it")
	ai.free()
	_free_world(w)


func test_ai_storms_the_warding_tower() -> void:
	var w: Dictionary = _ward_break_world()
	var ai: AIController = w.ai
	var tower: Watchtower = w.tower
	tower.admit_crew(w.guard)
	var near: Array[Unit] = []
	for i in range(7):
		near.append(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1,
			Vector3(52.0 + 0.7 * float(i), 5, 46)))
	var far: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(40, 5, 46))
	var catapult: Unit = w.unit_manager.spawn_unit(
		preload("res://scenes/units/siege_engine.tscn"), 1, Vector3(36, 5, 36))
	var army: Array[Unit] = near.duplicate()
	army.append(far)
	army.append(catapult)
	var cache = AIController.TickCache.new()
	cache.army = army
	ai._attack_order_countdown = 0
	ai._tick_attack(cache)
	var stormers: int = 0
	for u in near:
		if u.attack_building == tower:
			stormers += 1
	check(stormers == Balance.AI_WARD_STORM_UNITS,
		"the nearest %d melee fighters storm the tower (%d)" % [Balance.AI_WARD_STORM_UNITS, stormers])
	check(far.attack_building != tower, "a fighter beyond the storm radius only marches")
	check(catapult.attack_building == tower, "the catapult locks onto the tower from afar")
	check(ai.dbg_ward_storms == Balance.AI_WARD_STORM_UNITS + 1, "storm orders counted")
	# The next refresh adds nobody: the storm slots are taken.
	ai._attack_order_countdown = 0
	ai._tick_attack(cache)
	var again: int = 0
	for u in near:
		if u.attack_building == tower:
			again += 1
	check(again == Balance.AI_WARD_STORM_UNITS, "no extra stormers once the slots are full")
	# Crew gone: no ward, no storm orders any more.
	tower.eject_crew(0)
	check(ai._storm_warding_tower(near, army, tower).is_empty(),
		"an unmanned tower is no ward to break")
	ai.free()
	_free_world(w)


## The spell raid swaps a warded target building for the warding tower too.
func test_ai_raid_target_breaks_the_ward() -> void:
	var w: Dictionary = _ward_break_world()
	var ai: AIController = w.ai
	var tower: Watchtower = w.tower
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(44, 5, 40))
	check(ai._raid_target_building().is_equal_approx(w.hut.center_world()),
		"unmanned: the raid goes for the hut")
	tower.admit_crew(w.guard)
	check(ai._raid_target_building().is_equal_approx(tower.center_world()),
		"manned: the raid goes for the warding tower")
	check(ai._raid_ward_tower == tower, "and remembers it")
	ai._end_raid(false)
	check(ai._raid_ward_tower == null, "a finished raid forgets the tower")
	ai.free()
	_free_world(w)


## Worth it (user spec 2026-12-05): five braves are no target for 700 mana — unless
## every spell is full and the income is being lost anyway.
func test_ai_spares_the_firestorm_for_a_small_troop() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(34, 5, 40))
	for i in range(5):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			Vector3(44 + 0.6 * float(i % 3), 5, 40 + 0.6 * float(i % 2)))
	_arm_only(ai_tribe, &"firestorm")
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"", "five braves are not worth a firestorm")
	check(int(ai.dbg_spell_skips.get(&"firestorm", 0)) >= 1, "the skip is counted")
	for sp in ai_tribe.spells:
		sp.charges = sp.max_charges
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) != &"",
		"everything full: the AI spends a charge on the small troop after all")
	ai.free()
	_free_world(w)


func test_spell_worth_rules() -> void:
	var fb: float = AIState.spell_worth_needed(Balance.SPELL_FIREBALL_CHARGE_COST, false, false)
	check(fb <= AIState.unit_spell_value(&"brave"), "a fireball is worth a single brave")
	var fs: float = AIState.spell_worth_needed(Balance.SPELL_FIRESTORM_CHARGE_COST, false, false)
	check(fs > 5.0 * AIState.unit_spell_value(&"brave"), "a firestorm is not worth five braves")
	check(fs <= 7.0 * AIState.unit_spell_value(&"warrior"), "a firestorm is worth seven soldiers")
	check(AIState.spell_worth_needed(800.0, false, true) < AIState.spell_worth_needed(800.0, false, false),
		"at home a smaller target suffices")
	check(AIState.spell_worth_needed(800.0, true, false) < AIState.spell_worth_needed(800.0, false, true),
		"everything full: smaller still")
	var lt: float = AIState.spell_worth_needed(Balance.SPELL_LIGHTNING_CHARGE_COST, false, false)
	check(AIState.unit_spell_value(&"shaman") >= lt, "lightning is worth the enemy shaman")
	check(AIState.unit_spell_value(&"warrior") < lt, "lightning is not worth a lone warrior")
	check(AIState.unit_spell_value(&"golem", 5) > AIState.unit_spell_value(&"golem", 1),
		"a big golem is worth more than a small one")
	check(AIState.building_spell_value(&"hut", 3) > AIState.building_spell_value(&"hut", 0),
		"an upgraded hut is worth more")
	check(AIState.building_spell_value(&"major", 0, true) < AIState.building_spell_value(&"major"),
		"a construction site counts less")
	var vo: float = AIState.spell_worth_needed(Balance.SPELL_VOLCANO_CHARGE_COST, false, false)
	check(2.0 * AIState.building_spell_value(&"hut") < vo, "a volcano is not worth two huts")


## Target tribe (user spec 2026-12-05): distance decides, but a tribe another AI already
## attacks counts as farther, the present target and a recent attacker as nearer.
func test_target_tribe_score() -> void:
	var player: float = AIState.target_tribe_score(1.41, 1, false, false)
	var other_ai: float = AIState.target_tribe_score(2.0, 0, false, false)
	check(other_ai < player,
		"the opposite AI beats the nearer player that another AI already attacks")
	check(AIState.target_tribe_score(1.41, 0, false, false) < other_ai,
		"without a rival the nearer tribe wins")
	check(AIState.target_tribe_score(1.0, 0, true, false) < AIState.target_tribe_score(1.0, 0, false, false),
		"the present target is kept")
	check(AIState.target_tribe_score(1.0, 0, false, true) < AIState.target_tribe_score(1.0, 0, false, false),
		"a recent attacker draws the wave")


## The controller publishes its target and avoids the victim another AI already has.
func test_ai_avoids_ganging_up() -> void:
	var td: TerrainData = _flat_terrain(5.0)
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1), Tribe.new(2)]
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	# The AI (tribe 2) at x 70; the player (tribe 0) at x 40, tribe 1 at x 110 —
	# the player is the nearer one.
	bm.place(HUT_SCENE, tribes[0], Vector2i(40, 64), 0, true)
	bm.place(HUT_SCENE, tribes[1], Vector2i(110, 64), 0, true)
	var ai: AIController = AIController.new()
	ai.setup(tribes[2], tc, um, bm, tm, nav, Vector2i(70, 64))
	ai._update_target_tribe({})
	check(tribes[2].ai_target_tribe == 0, "alone, the AI goes for the nearest tribe")
	# Tribe 1 is an AI too and already attacks the player: a fresh review switches.
	tribes[1].ai_target_tribe = 0
	ai._target_review = 0
	tribes[2].ai_target_tribe = -1
	ai._update_target_tribe({})
	check(tribes[2].ai_target_tribe == 1, "the AI leaves the player to the other AI")
	var aim: Vector3 = ai._attack_target_position()
	check(aim.x > 100.0, "the wave goes for the chosen tribe's village")
	ai.free()
	tc.free()
	tm.free()
	wpm.free()
	bm.free()
	um.free()


## Feuerregen kennt keine Freunde (2026-09-06): steht eine eigene Einheit im
## Zielgebiet, laesst die KI die Salve aus und wirft den Feuerball.
func test_ai_holds_the_firestorm_when_own_units_stand_in_it() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	for i in range(5):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			Vector3(44 + 0.6 * float(i % 3), 5, 40 + 0.6 * float(i % 2)))
	w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(45, 5, 41))   # own man in the melee
	_arm_only(ai_tribe, &"firestorm")
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"",
		"no firestorm onto the own warrior (fireball is not armed here)")
	ai.free()
	_free_world(w)


## Golem (2026-09-06): mit Ladung und einem Feindgebaeude in Zauberreichweite
## beschwoert die KI den Golem zwischen Schamanin und Gebaeude; ein beschworener
## Golem zaehlt im Wellen-Cache als Armee.
func test_ai_summons_a_golem_at_an_enemy_building() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(46, 40), 0, true)
	check(hut != null, "enemy hut in spell range")
	_arm_only(ai_tribe, &"golem")
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"", "a lone hut is not worth a golem (2026-12-05)")
	w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(46, 44), 0, true)
	w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(46, 36), 0, true)
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"golem", "the AI summons a golem at the village")
	var golem: Unit = w.unit_manager.spawn_unit(
		preload("res://scenes/units/golem.tscn"), 1, Vector3(38, 5, 40))
	var cache: AIController.TickCache = ai.build_tick_cache()
	check(golem in cache.army and cache.army_count >= 1, "a golem marches with the wave")
	ai.free()
	_free_world(w)


# --- KI und Golems (Nutzervorgabe 2026-11-21, AIGolems) ------------------------

const GOLEM_SCENE: PackedScene = preload("res://scenes/units/golem.tscn")
const GENESIS_SCENE: PackedScene = preload("res://scenes/units/genesis_golem.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")


## Arms exactly the spell `id` in the FULL set (all three golems, as in the game since 2026-11-21).
func _arm_only_full(tribe: Tribe, id: StringName) -> void:
	tribe.set_spells(Spell.create_player_set())
	for s in tribe.spells:
		s.charges = 1 if s.id == id else 0


func test_golem_decisions_are_pure_and_follow_the_spec() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = w.unit_manager.spawn_unit(GOLEM_SCENE, 0, Vector3(30, 5, 30)) as Golem
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(20, 5, 20))
	check(AIGolems.power_of(brave) == 1, "anyone else counts as one man")
	check(AIGolems.power_of(g) == roundi(float(g.health) / Balance.AI_GOLEM_POWER_HP),
		"a golem counts by its health (%d)" % AIGolems.power_of(g))
	check(AIGolems.power_of(g) >= 5, "a fresh golem is worth several soldiers")
	check(not AIGolems.wants_summon(0, 2, false, false), "a skirmish is no reason to summon")
	check(AIGolems.wants_summon(0, Balance.AI_GOLEM_SUMMON_MIN_ENEMIES, false, false), "a big fight is")
	check(AIGolems.wants_summon(0, 0, true, false), "an enemy golem is")
	check(AIGolems.wants_summon(0, 0, false, true), "an enemy building is (as since 2026-09-06)")
	check(not AIGolems.wants_summon(Balance.AI_GOLEM_MAX, 99, true, true), "never beyond AI_GOLEM_MAX")
	check(AIGolems.summon_order(true)[0] == &"genesis_golem", "at home the Genesis golem first")
	# Since 2026-12-21 the angel golem leads out in the field (only while the AI sacrifices,
	# AIGolems.may_summon_angel), then the demon golem.
	check(AIGolems.summon_order(false)[0] == &"angel_golem" and AIGolems.summon_order(false)[1] == &"demon_golem",
		"out in the field the angel golem, then the demon golem")
	check(AIGolems.summon_order(false).size() == 4, "all four golems")
	check(AIGolems.sit_decision(false, true, Balance.AI_GOLEM_SIT_MIN_ENEMIES, 0) == 1, "many foes in reach: sit")
	check(AIGolems.sit_decision(false, false, 99, 0) == 0, "too small to sit: nothing")
	check(AIGolems.sit_decision(false, true, Balance.AI_GOLEM_SIT_MIN_ENEMIES - 1, 0) == 0, "too few: stay up")
	check(AIGolems.sit_decision(true, true, 1, 99) == 0, "seated with a foe in reach: stay")
	check(AIGolems.sit_decision(true, true, 0, Balance.AI_GOLEM_STAND_TICKS - 1) == 0, "calm only briefly: stay")
	check(AIGolems.sit_decision(true, true, 0, Balance.AI_GOLEM_STAND_TICKS) == -1, "calm long enough: get up")
	# (Who marches with the wave: AIGolems.joins_wave, test_ai_pulls_back_a_dying_golem_... below.)
	_free_world(w)


## Ein feindlicher Golem bei der Schamanin: Blitz (doppelter Schaden), ohne Blitz Feuerregen —
## aber nie auf eigene Einheiten.
func test_ai_strikes_an_enemy_golem_with_lightning_or_firestorm() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	w.unit_manager.spawn_unit(GOLEM_SCENE, 0, Vector3(47, 5, 40))
	_arm_only(ai_tribe, &"lightning")
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"lightning", "lightning on the enemy golem")
	var w2: Dictionary = _make_world()
	var ai2: AIController = _make_ai(w2, w2.tribes[1], Vector2i(40, 40))
	w2.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	w2.unit_manager.spawn_unit(GOLEM_SCENE, 0, Vector3(50, 5, 40))   # beyond the salvo's spread from the shaman
	_arm_only(w2.tribes[1], &"firestorm")
	ai2._cast_spells()
	check(_pending_spell_id(w2.tribes[1]) == &"firestorm", "without lightning: the firestorm on it")
	ai2.free()
	_free_world(w2)
	var w3: Dictionary = _make_world()
	var ai3: AIController = _make_ai(w3, w3.tribes[1], Vector2i(40, 40))
	w3.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	w3.unit_manager.spawn_unit(GOLEM_SCENE, 0, Vector3(50, 5, 40))
	w3.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(50.5, 5, 41))   # own man at its feet
	_arm_only(w3.tribes[1], &"firestorm")
	ai3._cast_spells()
	check(_pending_spell_id(w3.tribes[1]) == &"", "no firestorm onto the own warrior")
	ai3.free()
	_free_world(w3)
	ai.free()
	_free_world(w)


## Eigene Golems: im grossen Gefecht draussen zuerst der Daemonengolem, daheim unter Angriff zuerst der
## Genesisgolem, gegen einen feindlichen Golem ebenso — und nie mehr als AI_GOLEM_MAX.
func test_ai_summons_its_own_golems_in_fights() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(100, 100))   # the shaman is far from home
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	for i in range(Balance.AI_GOLEM_SUMMON_MIN_ENEMIES):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(46 + float(i % 3), 5, 40 + float(i / 3)))
	ai_tribe.set_spells(Spell.create_player_set())
	for s in ai_tribe.spells:
		s.charges = 1 if s.id in [&"golem", &"demon_golem", &"genesis_golem"] else 0
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"demon_golem", "a big fight in the field: the demon golem")
	ai.free()
	_free_world(w)

	var h: Dictionary = _make_world()
	var home: AIController = _make_ai(h, h.tribes[1], Vector2i(40, 40))
	h.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	h.unit_manager.spawn_unit(GOLEM_SCENE, 0, Vector3(47, 5, 40))
	h.tribes[1].set_spells(Spell.create_player_set())
	for s in h.tribes[1].spells:
		s.charges = 1 if s.id in [&"golem", &"demon_golem", &"genesis_golem"] else 0
	home._cast_spells(null, home._detect_threat())
	check(_pending_spell_id(h.tribes[1]) == &"genesis_golem", "an enemy golem at home: the Genesis golem")
	home.free()
	_free_world(h)

	var c: Dictionary = _make_world()
	var capped: AIController = _make_ai(c, c.tribes[1], Vector2i(100, 100))
	c.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	for i in range(Balance.AI_GOLEM_MAX):
		c.unit_manager.spawn_unit(GOLEM_SCENE, 1, Vector3(20 + 8.0 * float(i), 5, 20))
	for i in range(Balance.AI_GOLEM_SUMMON_MIN_ENEMIES):
		c.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(46 + float(i % 3), 5, 40 + float(i / 3)))
	_arm_only_full(c.tribes[1], &"demon_golem")
	capped._cast_spells()
	check(_pending_spell_id(c.tribes[1]) == &"", "AI_GOLEM_MAX golems alive: no further one")
	capped.free()
	_free_world(c)


## Gegengolem nur gegen ebenbuertige (Nutzervorgabe 2026-12-05): gegen einen groesseren feindlichen Golem
## bekaeme der eigene nur massiv Schaden und machte wenig.
func test_ai_summons_no_weaker_golem_against_a_bigger_one() -> void:
	check(AIGolems.summon_holds_its_own(&"genesis_golem", Balance.GOLEM_HP),
		"a fresh Genesis golem matches a fresh golem")
	check(not AIGolems.summon_holds_its_own(&"demon_golem", Balance.GOLEM_HP),
		"a fresh demon golem is no match for a fresh golem")
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(100, 100))   # in the field
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	var g: Golem = w.unit_manager.spawn_unit(GOLEM_SCENE, 0, Vector3(47, 5, 40)) as Golem
	ai_tribe.set_spells(Spell.create_player_set())
	for s in ai_tribe.spells:
		s.charges = 1 if s.id == &"demon_golem" else 0
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"", "no demon golem (500) against an 800 golem")
	g.health = 400
	ai._cast_spells()
	check(_pending_spell_id(ai_tribe) == &"demon_golem", "against a smaller golem the demon golem goes in")
	ai.free()
	_free_world(w)


## Blitz zuerst (Nutzervorgabe 2026-12-05): nur wenn ein feindlicher Golem die KI angreift (in ihrem Gebiet
## steht) UND eine grosse Bedrohung ist, laedt sie ausschliesslich Blitz, bis er voll ist.
func test_ai_charges_lightning_first_against_a_big_golem_attack() -> void:
	check(AIGolems.lightning_priority(Balance.AI_LIGHTNING_PRIORITY_GOLEM_HP), "a big golem: priority")
	check(not AIGolems.lightning_priority(Balance.AI_LIGHTNING_PRIORITY_GOLEM_HP - 1),
		"a smaller golem is no big threat")
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	ai_tribe.set_spells(Spell.create_player_set())
	var g: Golem = w.unit_manager.spawn_unit(GOLEM_SCENE, 0, Vector3(47, 5, 40)) as Golem
	g.health = Balance.AI_LIGHTNING_PRIORITY_GOLEM_HP - 100
	ai._note_golem_threat(ai._detect_threat())
	check(ai._lightning_priority_ticks == 0, "a small golem in the village: no priority")
	g.health = Balance.AI_LIGHTNING_PRIORITY_GOLEM_HP
	ai._note_golem_threat(ai._detect_threat())
	check(ai._lightning_priority_ticks > 0, "a big golem attacks: lightning comes first")
	ai._tick_spell_charging()
	var active: Array[StringName] = []
	for s in ai_tribe.spells:
		if s.active:
			active.append(s.id)
	check(active == ([&"lightning"] as Array[StringName]), "only lightning charges")
	ai_tribe.get_spell(&"lightning").charges = ai_tribe.get_spell(&"lightning").max_charges
	ai._tick_spell_charging()
	check(not ai_tribe.get_spell(&"lightning").active, "lightning full: the normal plan again")
	# Gone from the village: the priority runs out.
	g.position = Vector3(110, 5, 110)
	g._sync_soa_pos()
	for i in range(Balance.AI_LIGHTNING_PRIORITY_TICKS):
		ai._note_golem_threat(ai._detect_threat())
	check(ai._lightning_priority_ticks == 0, "the priority ends after the golem left")
	ai.free()
	_free_world(w)


## Ein feindlicher Golem im Dorf zaehlt nach seinem Leben; die Feuerkrieger nehmen ihn gezielt aufs Korn,
## die Miliz geht auf den naechsten Feind zu Fuss — nie auf den Golem.
func test_ai_defends_against_an_enemy_golem() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(64, 64))
	var golem: Golem = w.unit_manager.spawn_unit(GOLEM_SCENE, 0, Vector3(66, 5, 64)) as Golem
	var raider: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(70, 5, 64))
	var threat: Dictionary = ai._detect_threat()
	check(int(threat.get("count", 0)) == AIGolems.power_of(golem) + 1,
		"the golem weighs by its health (%d)" % int(threat.get("count", 0)))
	check(threat.get("golem") == golem and threat.get("foot") == raider, "golem and foot enemy are told apart")
	var gunner: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 1, Vector3(60, 5, 60))
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(60, 5, 62))
	var braves: Array[Unit] = []
	for i in range(12):
		braves.append(w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(56 + float(i % 4), 5, 56 + float(i / 4))))
	var cache: AIController.TickCache = ai.build_tick_cache()
	ai._attack_order_countdown = 0
	ai._tick_defend(cache, threat)
	check(gunner.attack_target == golem, "the firewarrior takes on the golem")
	check(warrior.attack_target != golem, "the warrior attack-moves with the rest")
	var on_golem: int = 0
	var on_raider: int = 0
	for b in braves:
		if b.attack_target == golem:
			on_golem += 1
		elif b.attack_target == raider:
			on_raider += 1
	check(on_golem == 0, "no militia brave is sent against the golem")
	check(on_raider > 0, "the militia goes for the raider (%d)" % on_raider)
	ai.free()
	_free_world(w)


## Ein KI-Golem ab 30 m setzt sich, wenn genug Feinde in Reichweite seiner Sitzangriffe stehen, und steht
## wieder auf, wenn AI_GOLEM_STAND_TICKS Takte lang keiner mehr darin steht. Ein eigener Golem zaehlt in der
## Armee nach seinem Leben.
func test_ai_golem_sits_among_many_foes_and_gets_up_again() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(20, 20))
	var g: Golem = w.unit_manager.spawn_unit(GOLEM_SCENE, 1, Vector3(64, 5, 64)) as Golem
	while not g.can_sit():
		g._credit_kill()
	g._stretch_queued = false
	g.health = g.max_health
	g.tick(0.1)
	var cache: AIController.TickCache = ai.build_tick_cache()
	check(cache.golems.has(g) and cache.army_count == AIGolems.power_of(g),
		"the golem is in the cache and counts by its health (%d)" % cache.army_count)
	var foes: Array[Unit] = []
	for i in range(Balance.AI_GOLEM_SIT_MIN_ENEMIES - 1):
		foes.append(w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(60 + float(i), 5, 75)))
	ai.golem_ai.tick(cache.golems)
	check(not g.is_sit_locked(), "too few foes in reach: she stays up")
	foes.append(w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(70, 5, 75)))
	ai.golem_ai.tick(cache.golems)
	check(g._wants_sit, "%d foes in reach: she sits down" % foes.size())
	for f in foes:
		f.take_damage(99999)
	for i in range(Balance.AI_GOLEM_STAND_TICKS - 1):
		ai.golem_ai.tick(cache.golems)
	check(g._wants_sit, "calm only briefly: she stays seated")
	ai.golem_ai.tick(cache.golems)
	check(not g._wants_sit, "calm for AI_GOLEM_STAND_TICKS ticks: she gets up")
	ai.free()
	_free_world(w)


# --- Elimination (phase 10d) ---------------------------------------------------

## The defeat chain: last follower dies -> the circle self-destructs -> the
## shaman dies -> the tribe is out and everything it still owned is razed.
func test_last_shaman_death_eliminates_tribe_and_razes_everything() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var site: Building = w.building_manager.place(
		SITE_SCENE, tribe, Vector2i(30, 30), 0, true)
	var hut: Building = w.building_manager.place(
		HUT_SCENE, tribe, Vector2i(40, 40), 0, true)
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(35, 0, 35))
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(36, 0, 36))
	w.building_manager.tick(0.5)
	check(site.health > 0 and hut.health > 0, "the base stands while followers live")

	# Last follower falls -> the circle gives itself up.
	brave.take_damage(9999)
	w.building_manager.tick(0.5)
	check(site.health <= 0, "the circle self-destructs without followers")
	check(hut.health > 0, "the hut is still standing at this point")

	# The shaman falls too -> defeated, and eliminate() razes the rest.
	shaman.take_damage(9999)
	var gs: Node = GameStateScript.new()
	gs.tribes = w.tribes
	gs.start_win_tracking()
	gs.check_defeats()
	check(tribe.eliminated, "the tribe is out of the match")
	check(hut.health <= 0, "its remaining buildings were razed")
	check(tribe.buildings.is_empty(), "and deregistered from the tribe")
	gs.free()
	_free_world(w)


## An eliminated tribe accepts nothing any more — from the UI or the AI.
func test_eliminated_tribe_rejects_all_commands() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var brave: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(40, 0, 40)) as Brave
	tribe.set_spells(Spell.create_default_set())
	for spell in tribe.spells:
		spell.charges = 2
	var hut: Building = w.building_manager.place(
		HUT_SCENE, tribe, Vector2i(50, 50), 0, true)

	tribe.eliminate()
	check(tribe.eliminated, "the tribe is flagged as eliminated")
	check(hut.health <= 0, "eliminate() razed the base")
	for spell in tribe.spells:
		check(spell.charges == 0, "spell charges are void")

	# Every command path refuses.
	check(w.commands.place_building(tribe, HUT_SCENE, Vector2i(60, 60)) == null,
		"no more building placement")
	check(not w.commands.cast_spell(tribe, &"blast", Vector3(45, 5, 45)),
		"no more spell casts")
	check(not w.commands.set_spell_active(tribe, &"blast", false),
		"no more spell toggling")
	var before: Vector3 = brave.position
	w.commands.order_move([brave] as Array[Unit], Vector3(60, 5, 60))
	check(brave.state != Unit.State.MOVE and brave.position == before,
		"no more move orders")
	_free_world(w)


func test_eliminated_ai_stops_ticking() -> void:
	# Same base setup as test_build_tick_places_construction_site: the AI needs a
	# reincarnation anchor, braves and wood in reach before it builds anything.
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	w.building_manager.place(SITE_SCENE, tribe, anchor, 0, true)
	for i in range(10):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(6, i - 4)))
	for i in range(4):
		w.tree_manager.spawn_tree(anchor + Vector2i(10 + 3 * i, 10), TreeResource.MAX_STAGE)
	var ai: AIController = _make_ai(w, tribe, anchor)

	var before: int = tribe.buildings.size()
	ai.tick_ai()
	check(tribe.buildings.size() > before, "a living AI builds")
	var while_alive: int = tribe.buildings.size()

	tribe.eliminated = true
	for i in range(20):
		ai.tick_ai()
	check(tribe.buildings.size() == while_alive,
		"an eliminated AI issues no further orders")
	ai.free()
	_free_world(w)


# --- Tick cache (phase 10e, 2.0) -------------------------------------------------

## The scaling guarantee: one pass over tribe.units and one over tribe.buildings
## per tick_ai(), no matter how many subsystems run. The world below is built so
## that NO branch returns early — otherwise a non-migrated list rebuild could
## hide behind a skipped subsystem.
func test_ai_tick_cache_walks_units_once_per_tick() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	w.building_manager.place(SITE_SCENE, tribe, anchor, 0, true)
	# Covered branches: build, forester staffing, workshop staffing, watchtower
	# manning, training (all three camp kinds) and defence.
	w.building_manager.place(HUT_SCENE, tribe, anchor + Vector2i(4, 0), 0, true)
	w.building_manager.place(WARRIOR_CAMP_SCENE, tribe, anchor + Vector2i(-6, 0), 0, true)
	w.building_manager.place(FIREWARRIOR_CAMP_SCENE, tribe, anchor + Vector2i(0, 8), 0, true)
	w.building_manager.place(TEMPLE_SCENE, tribe, anchor + Vector2i(0, -8), 0, true)
	w.building_manager.place(FORESTER_SCENE, tribe, anchor + Vector2i(8, 8), 0, true)
	w.building_manager.place(WORKSHOP_SCENE, tribe, anchor + Vector2i(-12, 8), 0, true)
	w.building_manager.place(WATCHTOWER_SCENE, tribe, anchor + Vector2i(8, -8), 0, true)
	for i in range(20):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(6, i - 10)))
	for i in range(4):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(-4, i)))
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, w.nav.cell_to_world(anchor))
	for i in range(4):
		w.tree_manager.spawn_tree(anchor + Vector2i(10 + 3 * i, 10), TreeResource.MAX_STAGE)
	# An enemy inside DEFEND_RADIUS so the defence branch runs too.
	w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, w.nav.cell_to_world(anchor + Vector2i(8, 0)))
	var ai: AIController = _make_ai(w, tribe, anchor)
	ai.state = AIState.State.ATTACK

	AIController.dbg_unit_passes = 0
	AIController.dbg_building_passes = 0
	AIController.dbg_cache_builds = 0
	ai.tick_ai()
	check(AIController.dbg_cache_builds == 1, "exactly one cache per tick")
	check(AIController.dbg_unit_passes == 1,
		"tribe.units is walked ONCE per tick (war: %d)" % AIController.dbg_unit_passes)
	check(AIController.dbg_building_passes == 1,
		"tribe.buildings is walked ONCE per tick (war: %d)"
			% AIController.dbg_building_passes)
	ai.free()
	_free_world(w)


## The consuming idle pool: a brave handed to the foresters must not be handed
## to the training camps in the same tick as well.
func test_tick_cache_hands_out_each_idle_brave_once() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	var braves: Array[Unit] = []
	for i in range(6):
		braves.append(w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(6, i - 3))))
	var ai: AIController = _make_ai(w, tribe, anchor)
	var cache: AIController.TickCache = ai.build_tick_cache()
	check(cache.idle_left() == 6, "all six braves start idle in the pool")
	var first: Array[Unit] = cache.take_idle(4)
	check(first.size() == 4, "four are handed out")
	check(cache.idle_left() == 2, "the pool shrank accordingly")
	var second: Array[Unit] = cache.take_idle(4)
	check(second.size() == 2, "only the remaining two are left")
	for unit in second:
		check(not (unit in first), "no brave is handed out twice")
	check(cache.take_idle(1).is_empty(), "the drained pool stays empty")
	ai.free()
	_free_world(w)


## A brave that left IDLE between cache build and read (recruited onto a site by
## the BuildingManager, pulled into a hut) is skipped instead of being ordered.
func test_tick_cache_skips_braves_that_left_idle() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	var braves: Array[Unit] = []
	for i in range(3):
		braves.append(w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(6, i))))
	var ai: AIController = _make_ai(w, tribe, anchor)
	var cache: AIController.TickCache = ai.build_tick_cache()
	braves[0].state = Unit.State.BUILD   # taken by another system meanwhile
	check(cache.idle_left() == 2, "the busy brave no longer counts as available")
	var taken: Array[Unit] = cache.take_idle(3)
	check(taken.size() == 2, "only the two still-idle braves are handed out")
	check(not (braves[0] in taken), "the busy brave is skipped")
	ai.free()
	_free_world(w)


# --- Scaling rules (pure, phase 10e 2.1) -----------------------------------------

func test_min_economy_braves_scales_with_population() -> void:
	check(AIState.min_economy_braves(10) == Balance.AI_MIN_ECONOMY_BRAVES,
		"a small tribe keeps the floor")
	check(AIState.min_economy_braves(200) == 70, "200 pop -> 35 percent = 70 workers")
	check(AIState.min_economy_braves(400) > AIState.min_economy_braves(200),
		"the workforce keeps growing with the tribe")


func test_parallel_site_count_scales_with_braves() -> void:
	check(AIState.parallel_site_count(0) == 1, "there is always at least one site")
	check(AIState.parallel_site_count(8) == 1, "8 braves -> 1 site (unchanged)")
	check(AIState.parallel_site_count(20) == 2, "20 braves -> 2 sites (unchanged)")
	check(AIState.parallel_site_count(5000) == Balance.AI_MAX_PARALLEL_SITES,
		"the cap holds")


func test_wood_crew_count_leaves_the_early_game_alone() -> void:
	# Aus Balance abgeleitet: die Schwelle ist in 10h von 12 auf 9 gesunken, und eine
	# feste Zahl haette hier erneut gebrochen.
	check(AIState.wood_crew_count(Balance.AI_BRAVES_PER_WOOD_CREW - 1) == 0,
		"unter AI_BRAVES_PER_WOOD_CREW Braves gibt es KEINEN Trupp - das Fruehspiel "
			+ "bleibt unberuehrt")
	check(AIState.wood_crew_count(Balance.AI_BRAVES_PER_WOOD_CREW) == 1,
		"der erste Trupp entsteht bei %d Braves" % Balance.AI_BRAVES_PER_WOOD_CREW)
	check(AIState.wood_crew_count(500) == Balance.AI_MAX_WOOD_CREWS, "the cap holds")


func test_train_batch_scales_with_braves() -> void:
	check(AIState.train_batch(20) == Balance.AI_TRAIN_BATCH_MIN,
		"the early batch stays at the old value")
	check(AIState.train_batch(500) == Balance.AI_TRAIN_BATCH_MAX, "the cap holds")
	check(AIState.train_batch(120) > AIState.train_batch(40), "and it grows between")


func test_army_mix_favours_preachers() -> void:
	# 100 assignments with running counters: the resulting mix must approach the
	# configured shares, and preachers must clearly beat their old 20 percent.
	var counts: Dictionary = {&"warrior": 0, &"firewarrior": 0, &"preacher": 0}
	for i in range(100):
		counts[AIState.next_training_kind(counts[&"warrior"],
			counts[&"firewarrior"], counts[&"preacher"])] += 1
	var preacher_share: float = float(counts[&"preacher"]) / 100.0
	check(absf(preacher_share - Balance.AI_ARMY_SHARE_PREACHER) < 0.05,
		"the preacher share matches the target mix (ist %.2f)" % preacher_share)
	check(counts[&"warrior"] > counts[&"preacher"], "warriors still lead the mix")
	check(counts[&"preacher"] > 20, "clearly more preachers than the old 20 percent")


## sort_custom is not stable in Godot and the 30/30 mix produces exact deficit
## ties: without the explicit tiebreak the order (and the army mix) would jitter.
func test_army_mix_order_is_deterministic() -> void:
	var first: Array[StringName] = AIState.training_kind_order(6, 0, 0)
	for i in range(20):
		check(AIState.training_kind_order(6, 0, 0) == first,
			"a tied deficit resolves the same way every time")


func test_first_attack_comes_later() -> void:
	var snap: Dictionary = AIState.make_snapshot(30, 15,
		AIState.ARMY_ATTACK_SIZE - 1, 3, 3, true)
	check(AIState.next_state(AIState.State.TRAIN, snap) == AIState.State.TRAIN,
		"one unit short of the wave size the AI keeps training")
	var ready: Dictionary = AIState.make_snapshot(30, 15,
		AIState.ARMY_ATTACK_SIZE, 3, 3, true)
	check(AIState.next_state(AIState.State.TRAIN, ready) == AIState.State.ATTACK,
		"at the wave size it attacks")
	check(AIState.ARMY_ATTACK_SIZE >= 12, "and that size is higher than before")


func test_vehicle_caps_scale_with_population() -> void:
	var base: Dictionary = AIState.vehicle_caps(0)
	check(int(base[&"catapults"]) == Tribe.MAX_CATAPULTS_DEFAULT,
		"without braves the tribe defaults hold")
	var big: Dictionary = AIState.vehicle_caps(400)
	check(int(big[&"catapults"]) > Tribe.MAX_CATAPULTS_DEFAULT,
		"a big tribe may field more catapults")
	check(int(big[&"fire_rams"]) > Tribe.MAX_FIRE_RAMS_DEFAULT, "and more fire rams")
	check(int(big[&"airships"]) > Tribe.MAX_AIRSHIPS_DEFAULT, "and more airships")


## The caps only take effect once the controller writes them onto the tribe,
## and it must clamp against the tribe's own hard limits.
func test_ai_raises_the_tribe_vehicle_caps() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	check(tribe.max_catapults == Tribe.MAX_CATAPULTS_DEFAULT, "starts at the default")
	for i in range(60):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(10, i - 30)))
	var ai: AIController = _make_ai(w, tribe, anchor)
	ai.tick_ai()
	check(tribe.max_catapults > Tribe.MAX_CATAPULTS_DEFAULT,
		"the AI raises its catapult cap with the tribe size")
	check(tribe.max_catapults <= Tribe.MAX_CATAPULTS_LIMIT, "but never past the limit")
	check(tribe.max_airships <= Tribe.MAX_AIRSHIPS_LIMIT, "airships stay in bounds too")
	ai.free()
	_free_world(w)


# --- Build order (pure) ------------------------------------------------------------

## Minimal counts dictionary for the pure build order.
func _counts(over: Dictionary = {}) -> Dictionary:
	var base: Dictionary = {
		"hut": 0, "hut_sites": 0, "warrior_camp": 0, "firewarrior_camp": 0,
		"temple": 0, "forester": 0, "workshop": 0, "fireram_workshop": 0,
		"airship_wharf": 0, "watchtower": 0, "wood_depot": 0, "forward_depot": 0,
		"braves": 0, "population": 0, "housing_capacity": 0,
		"wood_thin": false, "grove_far": false,
	}
	for key in over:
		base[key] = over[key]
	return base


func test_build_order_places_wood_depot_after_first_camp() -> void:
	check(AIState.next_building_kind(_counts()) == &"hut", "the first hut comes first")
	check(AIState.next_building_kind(_counts({"hut": 1})) == &"warrior_camp",
		"then the first training camp")
	check(AIState.next_building_kind(_counts({"hut": 1, "warrior_camp": 1}))
		== &"wood_depot",
		"then the base wood rack (new in 10e: the AI never built one before)")


func test_build_order_prioritises_housing_under_pressure() -> void:
	var pressed: Dictionary = _counts({
		"hut": AIState.TARGET_HUTS, "warrior_camp": 1, "wood_depot": 1,
		"firewarrior_camp": 1, "temple": 1,
		"population": 34, "housing_capacity": 40,
	})
	check(AIState.next_building_kind(pressed) == &"hut",
		"under housing pressure the AI builds another hut")
	# Regression guard for the trap: Hut.housing_capacity() is 0 while the hut is
	# still a construction site. Without the "housing_capacity > 0" guard the
	# branch would be TRUE from the very first tick (population >= 0) and the AI
	# would build ONLY huts and never a warrior camp.
	var no_capacity: Dictionary = pressed.duplicate()
	no_capacity["housing_capacity"] = 0
	check(AIState.next_building_kind(no_capacity) != &"hut",
		"capacity 0 must NOT trigger the housing branch")
	# And the site cap keeps it from filling every parallel slot with huts.
	var capped: Dictionary = pressed.duplicate()
	capped["hut_sites"] = Balance.AI_MAX_HUT_SITES
	check(AIState.next_building_kind(capped) != &"hut",
		"with AI_MAX_HUT_SITES sites open the housing branch stands down")


func test_build_order_scales_workshops_with_braves() -> void:
	var full: Dictionary = _counts({
		"hut": AIState.TARGET_HUTS, "warrior_camp": 1, "firewarrior_camp": 1,
		"temple": 1, "wood_depot": 1, "workshop": 1, "training_hall": 1,
		"training_hall_ready": 1,
		"airship_wharf": 1, "watchtower": Balance.AI_TARGET_WATCHTOWERS,
		"braves": 0,
	})
	check(AIState.next_building_kind(full) == &"",
		"a small full base has nothing left to build")
	full["braves"] = 120
	check(AIState.next_building_kind(full) == &"workshop",
		"a big tribe wants a second workshop")


## User report 2026-12-05 "the AI never builds airships": the wharf was the last rung
## and a growing tribe never got there. From AI_FIRST_SHOPS_POP followers the first
## shop of every vehicle kind comes before more camps.
func test_build_order_gets_a_wharf_once_established() -> void:
	var growing: Dictionary = _counts({
		"hut": AIState.TARGET_HUTS, "warrior_camp": 1, "firewarrior_camp": 1,
		"temple": 1, "wood_depot": 1, "workshop": 1, "training_hall": 1,
		"training_hall_ready": 1,
		"population": Balance.AI_FIRST_SHOPS_POP, "housing_capacity": 1000,
		"brave_stream": 200.0,   # the camps lag far behind: missing_camp_kind fires
	})
	check(AIState.missing_camp_kind(growing) != &"", "setup: the camps are short")
	check(AIState.next_building_kind(growing) == &"airship_wharf",
		"an established tribe builds its first wharf before more camps")
	growing["airship_wharf"] = 1
	check(AIState.next_building_kind(growing) != &"airship_wharf",
		"the second wharf waits for the camps as before")
	var young: Dictionary = growing.duplicate()
	young["airship_wharf"] = 0
	young["population"] = Balance.AI_FIRST_SHOPS_POP - 1
	check(AIState.next_building_kind(young) != &"airship_wharf",
		"a young tribe still puts its camps first")


func test_build_order_asks_for_a_forward_depot_at_a_remote_grove() -> void:
	var remote: Dictionary = _counts({
		"hut": 1, "warrior_camp": 1, "wood_depot": 1, "grove_far": true,
	})
	check(AIState.next_building_kind(remote) == &"wood_depot",
		"a distant grove earns a forward rack")
	remote["forward_depot"] = 1
	check(AIState.next_building_kind(remote) != &"wood_depot",
		"one forward rack is enough")


# --- Wood logistics (phase 10e 2.2) -----------------------------------------------

## The core fix: before 10e the AI issued NO gathering orders at all. Wood only
## arrived through BuildingManager._recruit_workers within 30 m of a site, so a
## grove 60 m away was simply never touched.
func test_ai_sends_wood_crew_to_remote_grove() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(40, 40)
	w.building_manager.place(SITE_SCENE, tribe, anchor, 0, true)
	for i in range(20):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(4, i - 10)))
	# The ONLY trees stand 60 m away.
	for z in range(4):
		for x in range(4):
			w.tree_manager.spawn_tree(anchor + Vector2i(58 + x * 2, z * 2),
				TreeResource.MAX_STAGE)
	# An unfunded construction site creates the wood demand.
	w.building_manager.place(HUT_SCENE, tribe, anchor + Vector2i(-8, 0), 0, false)
	var ai: AIController = _make_ai(w, tribe, anchor)
	# The logistics tick is throttled to every AI_WOOD_TICK_INTERVAL-th tick.
	for i in range(Balance.AI_WOOD_TICK_INTERVAL + 1):
		ai._tick_count += 1
		ai._tick_wood_logistics(ai.build_tick_cache())
	var tasked: int = 0
	for unit in tribe.units:
		if unit is Brave and (unit as Brave).has_chop_area():
			tasked += 1
	check(tasked >= Balance.AI_WOOD_CREW_SIZE,
		"a full crew got an area order for the remote grove (ist %d)" % tasked)
	for unit in tribe.units:
		if unit is Brave and (unit as Brave).has_chop_area():
			var area: Rect2 = (unit as Brave).chop_area
			check(area.get_center().x > w.nav.cell_to_world(anchor).x + 30.0,
				"the assigned area lies out at the remote grove")
			break
	for unit in tribe.units:
		if unit is Brave:
			(unit as Brave)._interrupt_tasks()
	ai.free()
	_free_world(w)


## Crew membership is derived from has_chop_area(), never from State.IDLE:
## right after order_chop_area the brave has not ticked yet and is still IDLE.
func test_wood_crew_survives_the_tick_it_was_created_in() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(40, 40)
	w.building_manager.place(SITE_SCENE, tribe, anchor, 0, true)
	for i in range(20):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			w.nav.cell_to_world(anchor + Vector2i(4, i - 10)))
	for z in range(4):
		for x in range(4):
			w.tree_manager.spawn_tree(anchor + Vector2i(58 + x * 2, z * 2),
				TreeResource.MAX_STAGE)
	w.building_manager.place(HUT_SCENE, tribe, anchor + Vector2i(-8, 0), 0, false)
	var ai: AIController = _make_ai(w, tribe, anchor)
	for i in range(Balance.AI_WOOD_TICK_INTERVAL + 1):
		ai._tick_count += 1
		ai._tick_wood_logistics(ai.build_tick_cache())
	var crews: int = ai._wood_crews.size()
	check(crews > 0, "a crew was formed")
	# Immediately another logistics tick: the crew must NOT be discarded.
	for i in range(Balance.AI_WOOD_TICK_INTERVAL):
		ai._tick_count += 1
		ai._tick_wood_logistics(ai.build_tick_cache())
	check(ai._wood_crews.size() >= crews,
		"the fresh crew survives the next prune (IDLE would have dropped it)")
	for unit in tribe.units:
		if unit is Brave:
			(unit as Brave)._interrupt_tasks()
	ai.free()
	_free_world(w)


func test_grove_candidates_prefer_dense_and_near() -> void:
	var w: Dictionary = _make_world()
	var from: Vector3 = w.nav.cell_to_world(Vector2i(20, 20))
	# A dense grove nearby and a single lonely tree far away.
	for z in range(4):
		for x in range(4):
			w.tree_manager.spawn_tree(Vector2i(30 + x * 2, 20 + z * 2),
				TreeResource.MAX_STAGE)
	w.tree_manager.spawn_tree(Vector2i(100, 100), TreeResource.MAX_STAGE)
	var groves: Array[Rect2] = w.tree_manager.grove_candidates(from, 4)
	check(not groves.is_empty(), "at least one grove is found")
	var best: Vector2 = groves[0].get_center()
	check(best.distance_to(Vector2(from.x, from.z)) < 40.0,
		"the dense nearby grove ranks first")
	check(groves[0].size.x <= Balance.HARVEST_AREA_MAX_SIDE,
		"a grove rect fits inside the area-order clamp")
	_free_world(w)


# --- Plot layout (phase 10e 2.3) --------------------------------------------------

func test_ai_plot_keeps_spacing_between_buildings() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	w.building_manager.place(SITE_SCENE, tribe, anchor, 0, true)
	w.building_manager.place(HUT_SCENE, tribe, anchor + Vector2i(6, 0), 0, true)
	for i in range(20):
		w.tree_manager.spawn_tree(anchor + Vector2i(-12 + (i % 5) * 2, -12 + (i / 5) * 2),
			TreeResource.MAX_STAGE)
	var ai: AIController = _make_ai(w, tribe, anchor)
	var cell: Vector2i = ai._find_plot(Balance.HUT_FOOTPRINT, ai.build_tick_cache())
	check(cell.x >= 0, "a plot was found")
	var fp: Vector2i = Balance.HUT_FOOTPRINT
	if ai._plot_orientation % 2 == 1:
		fp = Vector2i(fp.y, fp.x)
	var r: Rect2i = Rect2i(cell, fp).grow(Balance.AI_PLOT_SPACING)
	var blocked: int = 0
	for z in range(r.position.y, r.position.y + r.size.y):
		for x in range(r.position.x, r.position.x + r.size.x):
			if w.nav.is_cell_blocked_by_building(Vector2i(x, z)):
				blocked += 1
	check(blocked == 0,
		"no other building stands inside the spacing ring (%d Zellen belegt)" % blocked)
	ai.free()
	_free_world(w)


func test_ai_plot_entrance_faces_the_base() -> void:
	# Pure geometry: orientation 0..3 = S/E/N/W, cell.y IS the z axis.
	var fp: Vector2i = Vector2i(4, 4)
	check(AIController._orientation_toward(Vector2i(20, 10), fp, Vector2i(20, 40)) == 0,
		"anchor to the south -> entrance south")
	check(AIController._orientation_toward(Vector2i(20, 10), fp, Vector2i(60, 12)) == 1,
		"anchor to the east -> entrance east")
	check(AIController._orientation_toward(Vector2i(20, 40), fp, Vector2i(20, 10)) == 2,
		"anchor to the north -> entrance north")
	check(AIController._orientation_toward(Vector2i(60, 10), fp, Vector2i(20, 12)) == 3,
		"anchor to the west -> entrance west")


## Self-healing (10d + 10e): a site whose approach lies on another island is
## scrapped instantly (build_progress 0 = full refund) AND its cell is banned,
## because without the ban the AI would re-place and re-scrap it every tick.
func test_ai_discards_a_site_with_no_walkable_approach() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(20, 20)
	# An island far away, cut off by water (height below sea level everywhere
	# between): place a site there and let the AI judge it.
	for vz in range(w.td.size + 1):
		for vx in range(w.td.size + 1):
			# Ring-shaped moat around a dry patch at (75..85): the patch stays
			# walkable but is cut off from the mainland.
			var inner: bool = vx >= 74 and vx <= 86 and vz >= 74 and vz <= 86
			var outer: bool = vx >= 70 and vx <= 90 and vz >= 70 and vz <= 90
			if outer and not inner:
				w.td.set_vertex_height(vx, vz, 1.0)   # below sea level
	w.nav.update_region(Rect2i(Vector2i(68, 68), Vector2i(24, 24)))
	var far_cell: Vector2i = Vector2i(78, 78)
	var site: Building = w.building_manager.place(HUT_SCENE, tribe, far_cell, 0, false)
	var ai: AIController = _make_ai(w, tribe, anchor)
	check(site != null, "the isolated site was placed (test precondition)")
	check(w.nav.island_at(far_cell) != w.nav.island_at(anchor),
		"the moat really separates the patch from the base (test precondition)")
	var kept: bool = ai._accept_or_scrap_site(site, far_cell)
	check(not kept, "a site with no walkable approach is not accepted")
	check(ai._unreachable_plots.has(far_cell),
		"and its cell is banned (otherwise place/scrap loops forever)")
	ai.free()
	_free_world(w)


# --- Spells (phase 10e 2.4) --------------------------------------------------------

## Enemy preachers convert the AI's army away and cannot even be attacked in
## melee while converting: they now outrank the building ladder.
func test_ai_prioritises_enemy_preachers_with_spells() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 1,
		w.nav.cell_to_world(anchor))
	var preacher: Unit = w.unit_manager.spawn_unit(
		preload("res://scenes/units/preacher.tscn"), 0,
		w.nav.cell_to_world(anchor + Vector2i(5, 0)))
	# An enemy building in range too — the preacher must still win.
	w.building_manager.place(HUT_SCENE, w.tribes[0], anchor + Vector2i(0, 8), 0, true)
	var ai: AIController = _make_ai(w, tribe, anchor)
	_arm_only(tribe, &"lightning")
	ai._cast_spells()
	check(_pending_spell_id(tribe) == &"lightning",
		"the AI casts lightning")
	var target: Vector3 = (shaman as Shaman).pending_target
	check(target.distance_to(preacher.position) < 1.0,
		"and it aims at the enemy PREACHER, not at the building")
	ai.free()
	_free_world(w)


# --- Reincarnation circle is no AI target (10g) --------------------------------------
# Before 10g the three AI target functions took every enemy building, so the circle
# — sitting on the base anchor, usually the nearest — absorbed both the spell
# heuristic (lightning/volcano/sink burn charges on an invulnerable ring) and the
# whole attack wave, while the enemy FOLLOWERS lived on undisturbed.

func test_ai_attack_target_skips_the_reincarnation_site() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(20, 20)
	var ai: AIController = _make_ai(w, ai_tribe, anchor)
	# Enemy circle NEAR the AI, a normal enemy hut far away.
	var site: Building = w.building_manager.place(SITE_SCENE, w.tribes[0],
		Vector2i(30, 30), 0, true)
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[0],
		Vector2i(70, 70), 0, true)
	var target: Vector3 = ai._attack_target_position()
	check(target.distance_to(site.center_world()) > 1.0,
		"die Angriffswelle marschiert nicht auf den Kreis")
	check(target.distance_to(hut.center_world()) < 1.0,
		"sie nimmt das naechste ANGREIFBARE Gebaeude")
	ai.free()
	_free_world(w)


func test_ai_marches_at_enemy_units_when_only_the_circle_is_left() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(20, 20))
	w.building_manager.place(SITE_SCENE, w.tribes[0], Vector2i(30, 30), 0, true)
	var follower: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(60, 5, 60))
	var target: Vector3 = ai._attack_target_position()
	check(target.distance_to(follower.position) < 1.0,
		"nur noch der Kreis steht -> die KI geht auf die ANHAENGER los (10d-Siegkette)")
	ai.free()
	_free_world(w)


func test_ai_spell_heuristic_ignores_the_reincarnation_site() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(20, 20))
	var site: Building = w.building_manager.place(SITE_SCENE, w.tribes[0],
		Vector2i(30, 30), 0, true)
	check(ai._nearest_enemy_building(site.center_world(), 40.0) == null,
		"der Kreis ist kein Zauberziel")
	check(ai._enemy_buildings_near(site.center_world(), 40.0) == 0,
		"der Kreis zaehlt nicht in die Vulkan-Ballung")
	# Control: a normal building is found again.
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[0],
		Vector2i(34, 34), 0, true)
	check(ai._nearest_enemy_building(site.center_world(), 40.0) == hut,
		"eine normale Huette bleibt Zauberziel")
	check(ai._enemy_buildings_near(site.center_world(), 40.0) == 1,
		"und zaehlt in die Ballung")
	ai.free()
	_free_world(w)


# --- Teil 7: Wohnraum und Ausbildung vor Werkstaetten (10g) --------------------------
# Nutzerreport: "6 Werkstaetten aber wenig Fahrzeuge und haette besser Huetten bauen
# sollen" und "nie mehr als 1 Trainingsgebaeude von jedem". Ursache war die
# REIHENFOLGE: der Zusatz-Lager-Zweig stand als LETZTER hinter bis zu 12
# Werkstaetten, und kein Lagerziel hing am Bravestrom.

func test_camp_targets_scale_with_the_brave_stream() -> void:
	var low: Dictionary = AIState.camp_targets(0.0)
	check(int(low[&"warrior_camp"]) == 1 and int(low[&"temple"]) == 1,
		"ohne Strom bleibt je Art ein Lager")
	# 100 Braves/min, Mix 40/30/30 (Ausbildung seit 2026-11-21 2 / 3 / 4 s): Kaserne 40/min
	# bei 30/min Durchsatz -> 2, Feuertempel 30/min bei 20 -> 2, Tempel 30/min bei 15 -> 2.
	var high: Dictionary = AIState.camp_targets(100.0)
	check(int(high[&"warrior_camp"]) == 2, "Kaserne skaliert mit dem Strom")
	check(int(high[&"firewarrior_camp"]) == 2, "Feuertempel skaliert mit dem Strom")
	check(int(high[&"temple"]) == 2, "Tempel skaliert mit dem Strom")
	# 150 Braves/min: Tempel 45/min bei 15 -> 3, Kaserne 60/min bei 30 -> 2 — der langsame
	# Tempel braucht am meisten.
	var higher: Dictionary = AIState.camp_targets(150.0)
	check(int(higher[&"temple"]) == 3 and int(higher[&"warrior_camp"]) == 2,
		"der langsame Tempel braucht am meisten (%d / %d)" % [int(higher[&"temple"]), int(higher[&"warrior_camp"])])


func test_camp_targets_are_capped_per_kind() -> void:
	var huge: Dictionary = AIState.camp_targets(10000.0)
	for kind in [&"warrior_camp", &"firewarrior_camp", &"temple"]:
		check(int(huge[kind]) == Balance.AI_MAX_CAMPS_PER_KIND,
			"%s auf AI_MAX_CAMPS_PER_KIND gedeckelt" % kind)


func test_training_hut_share_stays_below_one() -> void:
	# Der gefaehrlichste Wert des Plans: bei 1,0 hat der Stamm keine freien Braves
	# mehr - keine Bauarbeiter, keine Holztrupps, keine Werkstattbesatzung.
	for army in [0, 1, 5, 50, 500]:
		var s: float = AIState.training_hut_share(AIState.State.ATTACK, army, 12)
		check(s < 1.0, "Anteil bleibt unter 1,0 (Armee %d)" % army)
	check(AIState.training_hut_share(AIState.State.BUILD, 0, 12) \
		== Balance.AI_TRAINING_HUT_SHARE_BUILD, "im Aufbau der niedrige Anteil")


func test_training_hut_share_rises_when_the_army_lags() -> void:
	var lagging: float = AIState.training_hut_share(AIState.State.TRAIN, 0, 12)
	var ready: float = AIState.training_hut_share(AIState.State.TRAIN, 12, 12)
	check(lagging > ready, "je weiter die Armee zurueckliegt, desto mehr Huetten")


func test_build_order_puts_extra_camps_before_workshops() -> void:
	# Ein grosser Bravestrom bei nur einem Lager je Art: die Bauordnung muss ein
	# LAGER liefern, nicht eine Werkstatt.
	var counts: Dictionary = {
		"hut": 6, "hut_sites": 0, "warrior_camp": 1, "firewarrior_camp": 1,
		"temple": 1, "forester": 1, "workshop": 0, "fireram_workshop": 0,
		"airship_wharf": 0, "watchtower": 0, "wood_depot": 1, "forward_depot": 0,
		"braves": 120, "population": 40, "housing_capacity": 200,
		"wood_thin": false, "grove_far": false, "brave_stream": 100.0,
	}
	var kind: StringName = AIState.next_building_kind(counts)
	check(kind == &"warrior_camp" or kind == &"firewarrior_camp" or kind == &"temple",
		"bei hohem Strom kommt ein Ausbildungslager, keine Werkstatt (war: %s)" % kind)


func test_build_order_still_builds_the_first_workshop() -> void:
	# Regressionswaechter: das Tor darf die Werkstaetten nicht ganz abschalten -
	# die ERSTE je Art ist nie gegattert, auch wenn die Lager zurueckliegen.
	var counts: Dictionary = {
		"hut": 6, "hut_sites": 0, "warrior_camp": 4, "firewarrior_camp": 4,
		"temple": 4, "forester": 1, "workshop": 0, "fireram_workshop": 0,
		"airship_wharf": 0, "watchtower": 0, "wood_depot": 1, "forward_depot": 0,
		"braves": 120, "population": 40, "housing_capacity": 200,
		"wood_thin": false, "grove_far": false, "brave_stream": 100.0,
	}
	check(AIState.next_building_kind(counts) == &"workshop",
		"bei gesaettigten Lagern kommt die Werkstatt")
	# Und selbst mit zurueckliegenden Lagern: die erste Werkstatt geht durch.
	counts["warrior_camp"] = 1
	counts["firewarrior_camp"] = 1
	counts["temple"] = 1
	counts["brave_stream"] = 0.0
	check(AIState.next_building_kind(counts) == &"workshop",
		"die erste Werkstatt ist nie gegattert")


func test_build_order_blocks_a_second_workshop_while_camps_lag() -> void:
	var counts: Dictionary = {
		"hut": 6, "hut_sites": 0, "warrior_camp": 1, "firewarrior_camp": 1,
		"temple": 1, "forester": 1, "workshop": 1, "fireram_workshop": 0,
		"airship_wharf": 0, "watchtower": 0, "wood_depot": 1, "forward_depot": 0,
		"braves": 120, "population": 40, "housing_capacity": 200,
		"wood_thin": false, "grove_far": false, "brave_stream": 100.0,
	}
	check(AIState.next_building_kind(counts) != &"workshop",
		"keine zweite Werkstatt, solange die Ausbildung hinterherhinkt")


func test_build_order_builds_a_hut_on_low_absolute_headroom() -> void:
	# Der zweite Wohnraum-Auslöser: 190 von 200 Plaetzen belegt sind nur 95 %, aber
	# der Prozentdruck (0,7) ist erfuellt - also ein Fall, der schon vorher zog.
	# Entscheidend ist der umgekehrte: viel Luft in Prozent, wenig in Plaetzen.
	var counts: Dictionary = {
		"hut": 1, "hut_sites": 0, "warrior_camp": 1, "firewarrior_camp": 1,
		"temple": 1, "forester": 1, "workshop": 0, "fireram_workshop": 0,
		"airship_wharf": 0, "watchtower": 0, "wood_depot": 1, "forward_depot": 0,
		"braves": 5, "population": 2, "housing_capacity": 10,
		"wood_thin": false, "grove_far": false, "brave_stream": 0.0,
	}
	# 2 von 10 = 20 % (Prozentdruck NICHT erfuellt), aber nur 8 Plaetze frei.
	check(counts["population"] < int(float(counts["housing_capacity"])
		* Balance.AI_HOUSING_PRESSURE), "Prozentdruck ist hier bewusst NICHT erfuellt")
	check(AIState.next_building_kind(counts) == &"hut",
		"wenig freie Plaetze in absoluten Zahlen loesen trotzdem eine Huette aus")


func test_ai_points_some_hut_rallies_at_training_buildings() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(40, 40)
	var ai: AIController = _make_ai(w, tribe, anchor)
	w.building_manager.place(SITE_SCENE, tribe, anchor, 0, true)
	w.building_manager.place(WARRIOR_CAMP_SCENE, tribe, Vector2i(50, 40), 0, true)
	var huts: Array[Building] = []
	for i in range(4):
		huts.append(w.building_manager.place(HUT_SCENE, tribe,
			Vector2i(30 + i * 5, 50), 0, true))
	ai.state = AIState.State.TRAIN
	ai._tick_count = Balance.AI_HUT_RALLY_TICK_INTERVAL   # Drossel treffen
	ai._tick_hut_rallies(ai.build_tick_cache())
	var routed: int = 0
	for hut in huts:
		if hut.rally_training_building() != null:
			routed += 1
	check(routed > 0, "mindestens eine Huette leitet ihren Strom ins Lager")
	check(routed < huts.size(), "aber NIE alle - sonst hat der Stamm keine freien Braves")
	check(AIController.dbg_hut_rallies == routed, "Zaehler stimmt mit der Zuordnung")
	ai.free()
	_free_world(w)


func test_surplus_rallies_stop_when_workers_are_committed() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var camp: TrainingBuilding = w.building_manager.place(WARRIOR_CAMP_SCENE,
		tribe, Vector2i(50, 40), 0, true) as TrainingBuilding
	for i in range(6):
		w.building_manager.place(HUT_SCENE, tribe, Vector2i(30 + i * 5, 50), 0, true)
	var workers: Array[Unit] = []
	for i in range(12):
		workers.append(w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(30 + i, 5, 36)))
	ai.state = AIState.State.TRAIN
	ai._tick_count = Balance.AI_HUT_RALLY_TICK_INTERVAL
	ai._arena_span_cache = Balance.AI_DISTANT_BASE - 1.0
	ai._arena_span_tick = ai._tick_count
	ai._tick_hut_rallies(ai.build_tick_cache())
	check(AIController.dbg_hut_rallies == 5, "surplus and no army: five of six huts train")
	w.commands.order_train(camp, workers.slice(0, 4))
	var cache: AIController.TickCache = ai.build_tick_cache()
	check(cache.braves_in_training == 4, "braves walking to camp are already committed")
	ai._tick_count += Balance.AI_HUT_RALLY_TICK_INTERVAL
	ai._tick_hut_rallies(cache)
	check(AIController.dbg_hut_rallies == 3, "at the economy floor: normal routing again")
	ai.free()
	_free_world(w)


func test_distant_base_allows_growth_after_forming_a_guard() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	ai.apply_personality(AIPersonality.economic())
	w.building_manager.place(WARRIOR_CAMP_SCENE, tribe, Vector2i(50, 40), 0, true)
	for i in range(6):
		w.building_manager.place(HUT_SCENE, tribe, Vector2i(30 + i * 5, 50), 0, true)
	ai.state = AIState.State.TRAIN
	ai.attack_wave_size = ai.personality.first_wave
	ai._tick_count = Balance.AI_HUT_RALLY_TICK_INTERVAL
	ai._arena_span_cache = Balance.AI_DISTANT_BASE
	ai._arena_span_tick = ai._tick_count
	var cache: AIController.TickCache = ai.build_tick_cache()
	cache.population = Balance.AI_DISTANT_BUILDUP_POP - 1
	cache.army_count = ai.personality.guard_size(cache.population) - 1
	cache.brave_count = cache.population - cache.army_count
	ai._tick_hut_rallies(cache)
	check(AIController.dbg_hut_rallies == 5, "even far from the enemy, fill the guard first")
	cache.army_count += 1
	cache.brave_count -= 1
	ai._tick_hut_rallies(cache)
	check(AIController.dbg_hut_rallies < 3, "guard ready: leave more huts to the economy")
	cache.population += 1
	cache.brave_count += 1
	ai._tick_hut_rallies(cache)
	check(AIController.dbg_hut_rallies >= 3, "village established: reinforce the army again")
	ai.free()
	_free_world(w)


func test_ai_hut_rallies_need_a_usable_camp() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var hut: Building = w.building_manager.place(HUT_SCENE, tribe, Vector2i(30, 50), 0, true)
	ai.state = AIState.State.TRAIN
	ai._tick_count = Balance.AI_HUT_RALLY_TICK_INTERVAL
	ai._tick_hut_rallies(ai.build_tick_cache())
	check(hut.rally_training_building() == null,
		"ohne Lager wird keine Huette umgeleitet")
	ai.free()
	_free_world(w)


func test_ai_does_not_reassign_hut_rallies_every_tick() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	w.building_manager.place(WARRIOR_CAMP_SCENE, tribe, Vector2i(50, 40), 0, true)
	for i in range(4):
		w.building_manager.place(HUT_SCENE, tribe, Vector2i(30 + i * 5, 50), 0, true)
	ai.state = AIState.State.TRAIN
	ai._tick_count = Balance.AI_HUT_RALLY_TICK_INTERVAL
	ai._tick_hut_rallies(ai.build_tick_cache())
	var before: int = AIController.dbg_hut_rallies
	# Ein Tick, der die Drossel NICHT trifft, darf nichts anfassen.
	AIController.dbg_hut_rallies = -1
	ai._tick_count += 1
	ai._tick_hut_rallies(ai.build_tick_cache())
	check(AIController.dbg_hut_rallies == -1,
		"zwischen den Drossel-Ticks wird nicht neu zugeordnet")
	AIController.dbg_hut_rallies = before
	ai.free()
	_free_world(w)


func test_set_rally_point_keeps_a_point_on_an_own_building() -> void:
	# Die Kernfalle: rally_training_building() vergleicht die Rally-ZELLE mit dem
	# Grundriss des Lagers, und ein Grundriss ist im NavGrid SOLID. Ein Snapping auf
	# die naechste begehbare Zelle wuerde den Punkt aus dem Lager schieben und die
	# ganze Umleitung lautlos kaputtmachen.
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var camp: Building = w.building_manager.place(WARRIOR_CAMP_SCENE, tribe,
		Vector2i(50, 40), 0, true)
	var hut: Building = w.building_manager.place(HUT_SCENE, tribe, Vector2i(30, 50), 0, true)
	check(w.commands.set_rally_point(tribe, hut, camp.center_world()),
		"Rally Point auf das Lager wird angenommen")
	check(hut.rally_training_building() == camp,
		"und liegt danach WIRKLICH im Grundriss des Lagers")
	# Ein Punkt im freien Gelaende wird dagegen auf eine begehbare Zelle gesnappt.
	check(w.commands.set_rally_point(tribe, hut, Vector3(60, 5, 60)), "freier Punkt ok")
	check(hut.rally_training_building() == null, "und zeigt dann auf kein Lager mehr")
	_free_world(w)


func test_set_rally_point_rejects_a_foreign_building() -> void:
	var w: Dictionary = _make_world()
	var enemy_hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[0],
		Vector2i(30, 50), 0, true)
	check(not w.commands.set_rally_point(w.tribes[1], enemy_hut, Vector3(40, 5, 40)),
		"fremde Gebaeude nimmt der Befehl nicht an")
	_free_world(w)


# --- Teil 1: aktive Bauarbeiter-Zuweisung + Budget (10g) ------------------------------
# Vor 10g rief der AIController order_build NIE auf: Bauarbeiter kamen allein aus
# BuildingManager._recruit_workers (30 m, nur idle), waehrend Bauplaetze bis 40 Zellen
# draussen liegen und Training/Faell-Trupps/Werkstaetten den Idle-Pool vorher leerten.

func test_site_worker_target_scales_with_footprint_while_grading() -> void:
	var small: int = AIState.site_worker_target(1, true, 0)
	var hut: int = AIState.site_worker_target(16, true, 8)
	var camp: int = AIState.site_worker_target(64, true, 20)
	check(small == Balance.AI_SITE_WORKERS_MIN, "1x1 bekommt die Mindestbesatzung")
	check(hut > small, "der groessere Grundriss bekommt mehr Haende")
	check(camp > hut, "und der 8x8 noch mehr")
	check(camp <= Balance.AI_SITE_WORKERS_MAX, "gedeckelt auf AI_SITE_WORKERS_MAX")


func test_site_worker_target_drops_after_the_foundation() -> void:
	var grading: int = AIState.site_worker_target(64, true, 20)
	var building: int = AIState.site_worker_target(64, false, 20)
	check(building < grading, "nach dem Fundament braucht es weniger Haende")
	check(building <= Balance.AI_SITE_WORKERS_BUILD_MAX, "eigener, kleinerer Deckel")


func test_site_worker_target_leaves_room_for_the_passive_recruiter() -> void:
	for cells in [1, 16, 25, 36, 64]:
		for flat in [true, false]:
			check(AIState.site_worker_target(cells, flat, 100) <= Building.MAX_WORKERS - 2,
				"laesst dem passiven Rekrutierer zwei Plaetze (%d, %s)" % [cells, str(flat)])


func test_builder_budget_is_capped_by_the_actual_demand() -> void:
	check(AIState.builder_budget(200, 400, 3) == 3, "Budget folgt dem Bedarf")
	check(AIState.builder_budget(200, 400, 0) == 0, "kein Bedarf, kein Budget")


func test_builder_budget_never_exceeds_the_economy_crew() -> void:
	for pop in [10, 50, 200, 600]:
		var eco: int = AIState.min_economy_braves(pop)
		check(AIState.builder_budget(pop * 2, pop, 9999) <= eco,
			"Budget bleibt in der Wirtschaftsmannschaft (pop %d)" % pop)


func test_builder_budget_leaves_the_early_game_a_wood_crew() -> void:
	var b: int = AIState.builder_budget(10, 12, 9999)
	check(b == Balance.AI_MIN_BUILDER_BRAVES, "Bodensatz greift im Fruehspiel")
	check(10 - b >= Balance.AI_WOOD_CREW_SIZE, "ein Faell-Trupp bleibt moeglich")


func test_site_is_supplied_accepts_a_wood_starved_site() -> void:
	check(AIState.site_is_supplied(0, true, 0),
		"holzlose Baustelle gehoert der Holzlogistik, nicht dem Bautrupp-Tor")
	check(not AIState.site_is_supplied(0, false, 0), "handlose Baustelle blockiert das Tor")
	check(AIState.site_is_supplied(Balance.AI_SITE_SUPPLIED_WORKERS, false, 0),
		"ab AI_SITE_SUPPLIED_WORKERS gilt sie als versorgt")


func test_site_is_supplied_releases_the_gate_after_the_grace_period() -> void:
	check(not AIState.site_is_supplied(0, false, Balance.AI_SITE_SUPPLY_GRACE_TICKS - 1),
		"innerhalb der Gnadenfrist blockiert sie noch")
	check(AIState.site_is_supplied(0, false, Balance.AI_SITE_SUPPLY_GRACE_TICKS),
		"danach gibt sie das Tor frei - Verklemmungsschutz")


func test_ai_puts_workers_on_its_own_construction_site() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(40, 40)
	var ai: AIController = _make_ai(w, tribe, anchor)
	var site: Building = w.building_manager.place(WARRIOR_CAMP_SCENE, tribe,
		Vector2i(46, 40), 0, false)
	check(site.under_construction, "Baustelle steht")
	for i in range(6):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1, w.nav.cell_to_world(anchor + Vector2i(i, 2)))
	ai._tick_build_crews(ai.build_tick_cache())
	check(site.workers.size() >= Balance.AI_SITE_SUPPLIED_WORKERS,
		"die KI setzt Arbeiter auf die eigene Baustelle (war strukturell nie der Fall)")
	for worker in site.workers:
		check(worker.job == site, "und sie haengen wirklich an dieser Baustelle")
	ai.free()
	_free_world(w)


func test_ai_staffs_a_site_the_recruiter_cannot_reach() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(30, 30)
	var ai: AIController = _make_ai(w, tribe, anchor)
	var site: Building = w.building_manager.place(WARRIOR_CAMP_SCENE, tribe,
		Vector2i(75, 30), 0, false)
	var far: float = w.nav.cell_to_world(anchor).distance_to(site.center_world())
	check(far > BuildingManager.RECRUIT_RADIUS,
		"Baustelle liegt ausserhalb des Rekrutierungsradius (%.0f m)" % far)
	for i in range(6):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1, w.nav.cell_to_world(anchor + Vector2i(i, 2)))
	ai._tick_build_crews(ai.build_tick_cache())
	check(site.workers.size() > 0, "die KI schickt trotzdem Arbeiter hin")
	ai.free()
	_free_world(w)


func test_ai_skips_wood_stalled_sites_when_staffing() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var site: Building = w.building_manager.place(WARRIOR_CAMP_SCENE, tribe,
		Vector2i(46, 40), 0, false)
	site.mark_wood_stalled()
	for i in range(6):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(40 + i, 42)))
	ai._tick_build_crews(ai.build_tick_cache())
	check(site.workers.is_empty(),
		"holzlose Baustelle wird nicht bestueckt (Arbeiter gingen sofort wieder)")
	check(ai._site_worker_want(site) == 0, "sie ist kein Bestueckungsziel")
	ai.free()
	_free_world(w)


func test_ai_skips_a_site_being_demolished() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var site: Building = w.building_manager.place(WARRIOR_CAMP_SCENE, tribe,
		Vector2i(46, 40), 0, false)
	site.build_progress = 0.5
	site.begin_demolish()
	check(site.demolishing and site.under_construction,
		"Abriss mit Baustufe bleibt under_construction - steht also in cache.sites")
	check(ai._site_worker_want(site) == 0, "der Abriss ist kein Bestueckungsziel")
	ai.free()
	_free_world(w)


func test_ai_does_not_reorder_braves_already_on_a_site() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var site: Building = w.building_manager.place(WARRIOR_CAMP_SCENE, tribe,
		Vector2i(46, 40), 0, false)
	for i in range(8):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(40 + i, 42)))
	ai._tick_build_crews(ai.build_tick_cache())
	var first: Array = []
	for worker in site.workers:
		first.append(worker)
	check(not first.is_empty(), "erste Zuweisung erfolgt")
	ai._tick_count += 1
	ai._tick_build_crews(ai.build_tick_cache())
	for worker in first:
		check(worker.job == site, "bestehender Arbeiter bleibt an seiner Baustelle")
	ai.free()
	_free_world(w)


func test_ai_opens_no_second_site_while_the_first_has_no_workers() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(40, 40)
	var ai: AIController = _make_ai(w, tribe, anchor)
	w.building_manager.place(SITE_SCENE, tribe, anchor, 0, true)
	var site: Building = w.building_manager.place(WARRIOR_CAMP_SCENE, tribe,
		Vector2i(46, 40), 0, false)
	check(site.workers.is_empty(), "Baustelle ohne Arbeiter")
	var cache: AIController.TickCache = ai.build_tick_cache()
	ai._prune_site_notes(cache)
	check(not ai._all_sites_supplied(cache), "Tor ist zu")
	ai._tick_count += Balance.AI_SITE_SUPPLY_GRACE_TICKS
	check(ai._all_sites_supplied(ai.build_tick_cache()),
		"nach AI_SITE_SUPPLY_GRACE_TICKS baut die KI wieder")
	ai.free()
	_free_world(w)


func test_site_notes_do_not_leak() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var site: Building = w.building_manager.place(WARRIOR_CAMP_SCENE, tribe,
		Vector2i(46, 40), 0, false)
	ai._prune_site_notes(ai.build_tick_cache())
	check(ai._site_notes.size() == 1, "eine Notiz je Baustelle")
	site.finish_construction()
	ai._prune_site_notes(ai.build_tick_cache())
	check(ai._site_notes.is_empty(),
		"fertige Baustelle -> Notiz weg (die Buchfuehrung kann nicht lecken)")
	ai.free()
	_free_world(w)


func test_potential_growth_ignores_the_housing_cap() -> void:
	# Der Fehler, den die Diagnose aufdeckte: growth_per_minute() liefert am
	# Wohnraumdeckel 0, wodurch der Bravestrom genau dann kollabierte, wenn der
	# Stamm die meisten Braves hatte - die Lagerziele fielen auf eines je Art
	# zurueck und die KI baute stattdessen Werkstaetten.
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var hut: Hut = w.building_manager.place(HUT_SCENE, tribe, Vector2i(50, 50), 0, true) as Hut
	for i in range(hut.crew_capacity()):
		var b: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, hut.center_world())
		hut.admit_crew(b)
	check(hut.potential_growth_per_minute() > 0.0, "mit Besatzung ist das Potenzial > 0")
	# Bevoelkerung ueber die Kapazitaet druecken.
	while tribe.population() < tribe.housing_capacity() + 2:
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	check(hut.growth_per_minute() == 0.0, "die AKTUELLE Rate ist am Deckel korrekt 0")
	check(hut.potential_growth_per_minute() > 0.0,
		"das Potenzial bleibt - darauf plant die KI ihre Lager")
	_free_world(w)


# --- Teil 5: Arena-Enge, Bedrohungserkennung, zwei Baumuster (10g) --------------------
# Nutzerreport: "auf kleinen Karten greift sie sofort mit den Braves an".
# Ursache: DEFEND_RADIUS war fix 32 m, die Basisabstaende sind es nicht.
# MapGenerator._circle_anchors setzt die Anker auf einen Kreis mit Radius
# 0,2 * size — Insel 128 mit 4 Staemmen: naechste Nachbarbasis 36,2 Zellen. Damit
# war _detect_threat DAUERHAFT wahr: Holzlogistik nie, _tick_attack nie, und
# _tick_defend warf alle idle Braves auf den Nachbarn.

func test_is_cramped_matches_the_island_four_tribe_spacing() -> void:
	check(AIState.is_cramped(36.2), "Insel/4 Staemme (36,2 Zellen) ist eng")
	check(AIState.is_cramped(51.2), "Insel/2 Staemme (51,2) noch eng")
	check(not AIState.is_cramped(82.0), "Plateau (82, Eckanker) ist offen")
	check(not AIState.is_cramped(140.0), "Seenland offen")


func test_defend_radius_shrinks_on_a_cramped_arena() -> void:
	var island: float = AIState.defend_radius(36.2)
	var plateau: float = AIState.defend_radius(82.0)
	var big: float = AIState.defend_radius(200.0)
	check(island < 36.2 * 0.5,
		"auf der Insel reicht der Radius nicht mehr zur Nachbarbasis (%.1f)" % island)
	check(island >= Balance.AI_DEFEND_RADIUS_MIN, "aber nicht unter das Minimum")
	check(plateau > island, "je weiter die Basen, desto groesser der Radius")
	check(is_equal_approx(big, Balance.AI_DEFEND_RADIUS_MAX),
		"auf grossen Karten der alte Wert 32")


func test_cramped_profile_keeps_the_base_compact() -> void:
	check(AIState.plot_search_radius(36.2) < AIState.plot_search_radius(140.0),
		"engere Arena, kleinerer Suchradius (40 Zellen reichen sonst an der "
			+ "Nachbarbasis vorbei)")
	check(AIState.settlement_anchor_limit(36.2) < AIState.settlement_anchor_limit(140.0),
		"und weniger Siedlungsanker")
	check(AIState.target_watchtowers(36.2) > AIState.target_watchtowers(140.0),
		"dafuer mehr Wachtuerme - Kontakt kommt sofort")


func test_cramped_profile_forbids_forward_depots() -> void:
	check(not AIState.forward_depots_allowed(36.2),
		"AI_FORWARD_DEPOT_DISTANCE ist 35 - bei 36 Zellen zur Nachbarbasis waere "
			+ "das Lager vor deren Tuer")
	check(AIState.forward_depots_allowed(140.0), "auf grossen Karten erlaubt")


func test_cramped_profile_attacks_earlier_with_a_smaller_army() -> void:
	check(AIState.army_attack_size(36.2) < AIState.army_attack_size(140.0),
		"enge Arena: kleinere erste Welle, die KI braucht FRUEH echte Armee")
	check(AIState.pop_for_train(36.2) < AIState.pop_for_train(140.0),
		"und frueher Ausbildung statt weiter aufbauen")


func test_militia_takes_at_most_half_the_idle_pool() -> void:
	check(AIState.militia_count(20) <= 10, "hoechstens die Haelfte")
	check(AIState.militia_count(0) == 0, "ohne idle Braves keine Miliz")
	check(AIState.militia_count(1) == 1,
		"aber ein Raeuber IM Dorf wird auch von einem Ein-Brave-Stamm beantwortet")


func test_arena_span_uses_the_nearest_enemy_reincarnation_site() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(30, 30))
	w.building_manager.place(SITE_SCENE, w.tribes[0], Vector2i(66, 30), 0, true)
	var span: float = ai._arena_span()
	check(span > 30.0 and span < 42.0, "Abstand zum Feindanker gemessen (%.1f)" % span)
	check(AIState.is_cramped(span), "und als eng erkannt")
	ai.free()
	_free_world(w)


func test_arena_span_falls_back_to_the_map_when_no_enemy_stands() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(30, 30))
	check(not AIState.is_cramped(ai._arena_span()),
		"ohne feindliches Gebaeude gilt die Arena als offen")
	ai.free()
	_free_world(w)


func test_enemy_at_its_own_base_is_not_a_threat() -> void:
	# DER Kernfix. Zwei Anker 36 Zellen auseinander, Feindeinheiten an DEREN Anker:
	# vorher lag deren Basis im fixen 32-m-Radius und galt als Dauerbedrohung.
	var w: Dictionary = _make_world()
	var mine: Vector2i = Vector2i(30, 30)
	var theirs: Vector2i = Vector2i(66, 30)
	var ai: AIController = _make_ai(w, w.tribes[1], mine)
	w.building_manager.place(SITE_SCENE, w.tribes[1], mine, 0, true)
	w.building_manager.place(SITE_SCENE, w.tribes[0], theirs, 0, true)
	for i in range(5):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(theirs + Vector2i(1, i)))
	check(ai._detect_threat().is_empty(),
		"Nachbarn an ihrem EIGENEN Anker sind keine Bedrohung")
	ai.free()
	_free_world(w)


func test_enemy_inside_our_territory_is_a_threat() -> void:
	# Gegenkontrolle zum vorigen Test.
	var w: Dictionary = _make_world()
	var mine: Vector2i = Vector2i(30, 30)
	var theirs: Vector2i = Vector2i(66, 30)
	var ai: AIController = _make_ai(w, w.tribes[1], mine)
	w.building_manager.place(SITE_SCENE, w.tribes[1], mine, 0, true)
	w.building_manager.place(SITE_SCENE, w.tribes[0], theirs, 0, true)
	w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, w.nav.cell_to_world(mine + Vector2i(2, 2)))
	check(not ai._detect_threat().is_empty(),
		"ein Gegner IN unserem Gebiet ist sehr wohl eine Bedrohung")
	ai.free()
	_free_world(w)


func test_scout_does_not_recall_the_wave_under_fog() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(30, 30))
	w.building_manager.place(SITE_SCENE, w.tribes[0], Vector2i(95, 30), 0, true)
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(30, 5, 30))
	var troops: Array[Unit] = []
	for x in [31, 32, 33, 60, 61, 62]:
		troops.append(w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(x, 5, 32)))
	w.unit_manager.spawn_unit(preload("res://scenes/units/siege_engine.tscn"),
		0, Vector3(34, 5, 34))
	check(ai._detect_threat().is_empty(), "an abandoned catapult is no threat")
	w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(28, 5, 32))
	ai.fog = FogOfWar.new()
	ai.fog.setup(w.td.size, w.tribes, w.unit_manager, w.building_manager, true)
	ai.fog.reveal_start_sites()
	ai.fog.refresh_all()
	ai.state = AIState.State.ATTACK
	for delay in [1, 2]:
		ai._attack_order_countdown = delay
		for i in range(delay):
			ai.tick_ai()
		check(ai._attack_order_countdown == AIController.ATTACK_ORDER_TICKS,
			"only one countdown per tick, start %d" % delay)
		for i in range(troops.size()):
			var route: Array[Vector3] = troops[i].waypoint_queue
			check(not route.is_empty() and (route[0].x < 40 if i < 2 else route[0].x > 80),
				"only the two closest fighters intercept the scout, fighter %d" % i)
		check(not shaman.waypoint_queue.is_empty() and shaman.waypoint_queue[0].x > 80,
			"the shaman stays with the wave headed for the remembered site")
	for i in range(Balance.AI_ATTACK_ABORT_ENEMIES - 1):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(28, 5, 33 + i))
	ai.fog.refresh_all()
	ai._attack_order_countdown = 1
	ai.tick_ai()
	check(not shaman.waypoint_queue.is_empty() and shaman.waypoint_queue[0].x < 40,
		"a real invasion calls the shaman back")
	check(not troops.back().waypoint_queue.is_empty() and troops.back().waypoint_queue[0].x < 40,
		"the front line comes back too")
	ai.fog.free()
	ai.free()
	_free_world(w)


func test_expansion_anchor_avoids_enemy_territory() -> void:
	var w: Dictionary = _make_world()
	var mine: Vector2i = Vector2i(30, 30)
	var theirs: Vector2i = Vector2i(66, 30)
	var ai: AIController = _make_ai(w, w.tribes[1], mine)
	w.building_manager.place(SITE_SCENE, w.tribes[0], theirs, 0, true)
	ai._arena_span()   # fuellt _enemy_anchors
	# Der einzige Baum steht beim Feind.
	w.tree_manager.spawn_tree(theirs + Vector2i(3, 0), TreeResource.MAX_STAGE)
	check(ai._expansion_anchor().x < 0,
		"die KI expandiert nicht in Feindgebiet, auch wenn dort das Holz steht")
	ai.free()
	_free_world(w)


# --- Teil 2: Erreichbarkeit als EINE Wahrheit + Nachkontrolle (10g) -------------------
# Vorher urteilte die Vorpruefung ueber die PLOTMITTE (A* ab base_anchor), die
# Nachpruefung ueber den ANLAUFPUNKT (approach_island) — zwei verschiedene Fragen,
# also setzte die KI Bauplaetze, die sie sofort wieder abriss. Und NACH der
# Platzierung prueste nichts mehr.

func test_approach_cell_for_matches_the_live_delivery_point() -> void:
	var w: Dictionary = _make_world()
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[1],
		Vector2i(50, 50), 0, true)
	var statik: Vector2i = Building.approach_cell_for(w.nav, hut.cell, hut.footprint,
		hut.orientation)
	var live: Vector2i = w.nav.world_to_cell(hut.delivery_point())
	check(statik == live,
		"die statische Anlaufzelle stimmt mit delivery_point() ueberein (%s vs %s)"
			% [str(statik), str(live)])
	_free_world(w)


func test_approach_cell_for_reports_none_when_the_plot_is_enclosed() -> void:
	var w: Dictionary = _make_world()
	# Alles unter Wasser setzen: kein Ring findet mehr eine begehbare Zelle.
	for vz in range(w.td.size + 1):
		for vx in range(w.td.size + 1):
			w.td.set_vertex_height(vx, vz, 1.0)
	w.nav.update_region(Rect2i(0, 0, w.td.size, w.td.size))
	check(Building.approach_cell_for(w.nav, Vector2i(50, 50), Vector2i(4, 4), 0).x < 0,
		"ohne begehbare Anlaufzelle liefert sie (-1, -1) - diesen Fall liess die "
			+ "alte Mitten-Pruefung durch")
	_free_world(w)


func test_home_islands_include_the_base() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(40, 40))
	var homes: Dictionary = ai._home_islands()
	check(not homes.is_empty(), "die Basisinsel ist dabei")
	check(homes.has(w.nav.island_at(Vector2i(40, 40))), "und zwar genau sie")
	ai.free()
	_free_world(w)


func test_site_guard_needs_two_strikes() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(20, 20))
	for vz in range(w.td.size + 1):
		for vx in range(w.td.size + 1):
			var inner: bool = vx >= 74 and vx <= 86 and vz >= 74 and vz <= 86
			var outer: bool = vx >= 70 and vx <= 90 and vz >= 70 and vz <= 90
			if outer and not inner:
				w.td.set_vertex_height(vx, vz, 1.0)
	w.nav.update_region(Rect2i(Vector2i(68, 68), Vector2i(24, 24)))
	var site: Building = w.building_manager.place(HUT_SCENE, tribe,
		Vector2i(78, 78), 0, false)
	check(site != null and site.under_construction, "abgeschnittene Baustelle steht")
	# Erster Guard-Lauf: nur ein Strike, noch kein Abriss.
	ai._tick_count = Balance.AI_SITE_GUARD_INTERVAL
	ai._tick_site_guard(ai.build_tick_cache())
	check(is_instance_valid(site) and site.health > 0,
		"ein einzelner Fehlschlag verwirft nichts (Insel-Labels duerfen veralten)")
	ai._tick_count += Balance.AI_SITE_GUARD_INTERVAL
	ai._tick_site_guard(ai.build_tick_cache())
	check(not is_instance_valid(site) or site.health <= 0,
		"beim zweiten Strike wird die Baustelle ohne Baufortschritt verworfen")
	ai.free()
	_free_world(w)


func test_site_guard_abandons_instead_of_demolishing_a_half_built_site() -> void:
	# F8/F9: begin_demolish() macht daraus einen ARBEITER-Job und schaltet
	# _tick_decay ab. Ohne erreichbare Arbeiter blockiert das den Slot FUER IMMER —
	# schlimmer als der Bug. Verfallen bringt zudem 100 % statt 75 % zurueck.
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(20, 20))
	for vz in range(w.td.size + 1):
		for vx in range(w.td.size + 1):
			var inner: bool = vx >= 74 and vx <= 86 and vz >= 74 and vz <= 86
			var outer: bool = vx >= 70 and vx <= 90 and vz >= 70 and vz <= 90
			if outer and not inner:
				w.td.set_vertex_height(vx, vz, 1.0)
	w.nav.update_region(Rect2i(Vector2i(68, 68), Vector2i(24, 24)))
	var site: Building = w.building_manager.place(HUT_SCENE, tribe,
		Vector2i(78, 78), 0, false)
	site.build_progress = 0.4
	check(site.has_build_stage(), "Baustelle MIT Baufortschritt")
	for i in range(Balance.AI_SITE_GUARD_STRIKES):
		ai._tick_count += Balance.AI_SITE_GUARD_INTERVAL
		ai._tick_site_guard(ai.build_tick_cache())
	check(is_instance_valid(site) and not site.demolishing,
		"sie wird NICHT abgerissen - der Verfall raeumt sie ab")
	check(ai._site_worker_want(site) == 0, "und sie wird nicht mehr bestueckt")
	check(ai._all_sites_supplied(ai.build_tick_cache()),
		"sie blockiert das Bau-Tor nicht mehr")
	ai.free()
	_free_world(w)


func test_scrapping_a_dead_site_does_not_pause_construction() -> void:
	# Latenter Fehler seit 10e: jeder Selbstabriss loeste den Rebuild-Cooldown aus
	# und pausierte den eigenen Bau 15 Ticks.
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(20, 20))
	for vz in range(w.td.size + 1):
		for vx in range(w.td.size + 1):
			var inner: bool = vx >= 74 and vx <= 86 and vz >= 74 and vz <= 86
			var outer: bool = vx >= 70 and vx <= 90 and vz >= 70 and vz <= 90
			if outer and not inner:
				w.td.set_vertex_height(vx, vz, 1.0)
	w.nav.update_region(Rect2i(Vector2i(68, 68), Vector2i(24, 24)))
	var site: Building = w.building_manager.place(HUT_SCENE, tribe,
		Vector2i(78, 78), 0, false)
	ai._rebuild_ticks = 0
	ai._accept_or_scrap_site(site, Vector2i(78, 78))
	check(ai._rebuild_ticks == 0,
		"ein Selbstabriss pausiert den eigenen Bau nicht")
	ai.free()
	_free_world(w)


# --- Teil 3: Fahrzeuge bemannen und Ausgang freimachen (10g) --------------------------
# Nutzerreport: "es werden keine Fahrzeuge gebaut. Manchmal mehrere Werkstaetten aber
# da kam nie was raus." Workshop._finish_catapult bemannt EINMALIG mit <= AUTO_CREW
# idle BRAVES im 12-m-Radius, _tick_auto_recrew zieht Militaer nur aus 3 m. Steht
# niemand da, sperrt das fertige Fahrzeug den Ausgang dauerhaft (exit_blocked gattert
# can_start_production) — und die KI rief order_crew nur fuer Luftschiffe.

const SIEGE_SCENE_T3: PackedScene = preload("res://scenes/units/siege_engine.tscn")


func test_target_crew_is_enough_to_fire_plus_one() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(40, 40))
	var engine: Unit = w.unit_manager.spawn_unit(SIEGE_SCENE_T3, 1, Vector3(50, 5, 50))
	var target: int = ai._target_crew(engine as CrewedVehicle)
	check(target == engine.min_fire_crew + Balance.AI_VEHICLE_EXTRA_CREW,
		"Zielbesatzung = Feuerbesatzung + 1 (die Nachladezeit skaliert mit der Crew)")
	check(target <= engine.max_crew, "aber nie ueber max_crew")
	ai.free()
	_free_world(w)


func test_ai_crews_a_blocking_vehicle_with_military() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var engine: Unit = w.unit_manager.spawn_unit(SIEGE_SCENE_T3, 1, Vector3(50, 5, 50))
	check(engine.boarded_count() < engine.min_move_crew, "Fahrzeug ist unbemannt")
	# Krieger UND Braves in Reichweite: das Militaer muss gewinnen.
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(51, 5, 50))
	for i in range(3):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(51 + i, 5, 51))
	ai._tick_vehicle_crews(ai.build_tick_cache(), false)
	check(warrior.siege_engine == engine,
		"der Krieger wird auf das Fahrzeug geschickt, nicht ein Brave")
	check(AIController.dbg_vehicles_crewed > 0, "der Zaehler laeuft mit")
	ai.free()
	_free_world(w)


func test_ai_never_crews_a_preacher() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var engine: Unit = w.unit_manager.spawn_unit(SIEGE_SCENE_T3, 1, Vector3(50, 5, 50))
	var preacher: Unit = w.unit_manager.spawn_unit(
		preload("res://scenes/units/preacher.tscn"), 1, Vector3(51, 5, 50))
	ai._tick_vehicle_crews(ai.build_tick_cache(), false)
	check(preacher.siege_engine == null,
		"Prediger bleiben draussen - in State.CREW bekehren sie nichts, und die KI "
			+ "zielt bewusst auf 30 % Prediger")
	check(engine.boarded_count() == 0, "also bleibt das Fahrzeug unbemannt")
	ai.free()
	_free_world(w)


func test_ai_uses_braves_for_vehicles_only_on_surplus() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	w.unit_manager.spawn_unit(SIEGE_SCENE_T3, 1, Vector3(50, 5, 50))
	# Wenige Braves, kein Militaer: army_count 0 liegt unter
	# AI_VEHICLE_MILITARY_SCARCE, also DUERFEN Braves ran (Mangel-Regel).
	for i in range(3):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(51 + i, 5, 51))
	check(ai._braves_may_crew(ai.build_tick_cache()),
		"bei Militaer-Mangel duerfen Braves ans Fahrzeug")
	# Genug Militaer, aber kein Brave-Ueberschuss: dann nicht.
	for i in range(Balance.AI_VEHICLE_MILITARY_SCARCE + 2):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(60 + i, 5, 60))
	check(not ai._braves_may_crew(ai.build_tick_cache()),
		"mit Armee und ohne Brave-Ueberschuss bleiben die Braves in der Wirtschaft")
	ai.free()
	_free_world(w)


func test_ai_sets_a_workshop_muster_point_off_the_pad() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var shop: Building = w.building_manager.place(WORKSHOP_SCENE, tribe,
		Vector2i(50, 50), 0, true)
	var ent: Vector3 = shop.entrance_world()
	# BuildingManager setzt den Rally Point auf die EINGANGSZELLE, und
	# Workshop._dispatch_point verwirft alles innerhalb EXIT_CLEAR_RADIUS + 0.5.
	check(Vector2(shop.rally_point.x - ent.x, shop.rally_point.z - ent.z).length()
			<= Workshop.EXIT_CLEAR_RADIUS + 0.5,
		"der Standard-Rally-Point liegt auf dem Bauplatz (Testvoraussetzung)")
	ai._set_workshop_musters(ai.build_tick_cache())
	check(Vector2(shop.rally_point.x - ent.x, shop.rally_point.z - ent.z).length()
			> Workshop.EXIT_CLEAR_RADIUS + 0.5,
		"die KI setzt einen Sammelpunkt, den _dispatch_point auch benutzt")
	ai.free()
	_free_world(w)


func test_tick_cache_hands_out_each_idle_warrior_once() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(40, 40))
	for i in range(3):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(50 + i, 5, 50))
	var cache: AIController.TickCache = ai.build_tick_cache()
	check(cache.idle_warrior_left() == 3, "drei idle Krieger im Pool")
	var first: Array[Unit] = cache.take_idle_warrior(2)
	check(first.size() == 2, "zwei entnommen")
	check(cache.idle_warrior_left() == 1, "einer bleibt")
	var second: Array[Unit] = cache.take_idle_warrior(5)
	check(second.size() == 1, "nur der letzte kommt noch")
	for u in second:
		check(not (u in first), "kein Krieger wird zweimal ausgegeben")
	ai.free()
	_free_world(w)


## Places a wood rack inside `shop`'s ABSORB_RADIUS, i.e. a rack that counts as that
## shop's stock (10g Teil 4). Used by the build-ladder test to satisfy the
## "a shop without a rack gets one first" branch.
func _place_rack_for(w: Dictionary, tribe: Tribe, shop: Building) -> Building:
	var drop: Vector3 = shop.delivery_point()
	var cell: Vector2i = w.nav.world_to_cell(drop)
	for offset in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2),
			Vector2i(3, 0), Vector2i(0, 3)]:
		var rack: Building = w.building_manager.place(AIController.WOOD_DEPOT_SCENE,
			tribe, cell + offset, 0, true)
		if rack != null:
			return rack
	return null


# --- Teil 2: Regale an den Huetten als Ausbau-Depots (10h) ----------------------------
# Nutzerwunsch: "es muessen auch Holzlager in der Naehe von Huetten errichtet werden
# und zumindest immer mal wieder mit Holz bestueckt werden, wenn die Huetten noch
# ausbaubar sind."
#
# Warum Regale und nicht Just-in-time: Building._tick_upgrade_absorb holt das Holz per
# take_from_radius(delivery_point(), ABSORB_RADIUS) SELBST. Ein Regal in dieser
# Reichweite finanziert damit jede Ausbaustufe mit NULL KI-Befehlen, waehrend JIT je
# Ausbau einen Befehl und eine Laufstrecke kostet — bei HUT_UPGRADE_DELAY 90 s, vier
# Stufen und bis zu AI_MAX_HUTS Huetten ein Dauerstrom.

func test_ai_wants_a_rack_for_an_upgradable_hut() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var hut: Building = w.building_manager.place(HUT_SCENE, tribe, Vector2i(50, 50), 0, true)
	check((hut as Hut).upgrade_stage < Balance.HUT_MAX_UPGRADE_STAGE,
		"die Huette ist noch ausbaubar (Testvoraussetzung)")
	check(ai._hut_needing_rack(ai.build_tick_cache()) == hut,
		"sie wird als regalbedueftig erkannt")
	ai.free()
	_free_world(w)


func test_ai_wants_no_rack_for_a_fully_upgraded_hut() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var hut: Hut = w.building_manager.place(HUT_SCENE, tribe, Vector2i(50, 50), 0, true) as Hut
	hut.upgrade_stage = Balance.HUT_MAX_UPGRADE_STAGE
	check(ai._hut_needing_rack(ai.build_tick_cache()) == null,
		"ein Wohnpalast braucht kein Ausbau-Regal mehr")
	ai.free()
	_free_world(w)


func test_a_rack_in_reach_satisfies_the_hut() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var hut: Building = w.building_manager.place(HUT_SCENE, tribe, Vector2i(50, 50), 0, true)
	check(_place_rack_for(w, tribe, hut) != null, "Regal an der Huette gesetzt")
	check(ai._hut_needing_rack(ai.build_tick_cache()) == null,
		"mit Regal im Absorptionsradius ist sie versorgt")
	ai.free()
	_free_world(w)


func test_rack_plot_lands_inside_the_hut_absorb_radius() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var hut: Building = w.building_manager.place(HUT_SCENE, tribe, Vector2i(50, 50), 0, true)
	var cell: Vector2i = ai._find_rack_plot(hut, ai.build_tick_cache(), 0.0)
	check(cell.x >= 0, "ein Regalplatz wird gefunden")
	var drop: Vector3 = hut.delivery_point()
	var pos: Vector3 = w.nav.cell_to_world(cell)
	var d: float = Vector2(pos.x - drop.x, pos.z - drop.z).length()
	check(d <= Building.ABSORB_RADIUS,
		"und liegt im Absorptionsradius (%.1f m) - sonst zaehlt er nicht" % d)
	check(d >= Balance.AI_SHOP_RACK_MIN_DIST, "aber nicht auf dem Lieferpunkt selbst")
	ai.free()
	_free_world(w)


func test_starved_hut_rack_becomes_a_supply_target() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(40, 40))
	var hut: Building = w.building_manager.place(HUT_SCENE, tribe, Vector2i(50, 50), 0, true)
	var rack: WoodDepot = _place_rack_for(w, tribe, hut) as WoodDepot
	check(rack != null, "Regal gesetzt")
	check(rack.stored_wood() < Balance.AI_HUT_RACK_STOCK, "es ist leer")
	var starved: Array[Building] = ai._starved_hut_racks(ai.build_tick_cache())
	check(rack in starved, "ein leeres Huetten-Regal wird Nachschub-Ziel")
	rack.store_wood(Balance.AI_HUT_RACK_STOCK)
	check(not (rack in ai._starved_hut_racks(ai.build_tick_cache())),
		"mit einem Ausbau an Bord nicht mehr")
	ai.free()
	_free_world(w)


# --- Bauplatz ohne Baeume in Reichweite (10h, statt "breitere Expansion") -------------
# Nutzervorgabe: "die Expansion ist nicht zwingend, es ist okay wenn sie nahe dran
# Gebaeude bauen. Es soll nur verhindert werden, dass die KI keine weiteren Gebaeude
# baut, weil ihr Bauplatz schon voll ist."
#
# Mit einer Sonde gemessen: die Ursache war NICHT ein voller Bauplatz, sondern die
# Baum-Anforderung. _find_supplied_plot verlangt MIN_TREES_NEAR_PLOT Baeume in
# PLOT_TREE_RADIUS — eine abgeholzte Basis hatte damit KEINEN gueltigen Bauplatz und
# die KI blieb komplett stehen (mit Baeumen (47, 47), ohne Baeume (-1, -1)).
#
# Die Anforderung war richtig, solange Holz nur vor Ort geholt werden konnte. Seit
# 10g Teil 4 / 10h wird es herangetragen, also ist sie nur noch eine PRAEFERENZ.

func test_ai_still_finds_a_plot_without_trees_in_reach() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(40, 40)
	var ai: AIController = _make_ai(w, tribe, anchor)
	w.building_manager.place(SITE_SCENE, tribe, anchor, 0, true)
	# Kein einziger Baum auf der Karte.
	check(w.tree_manager.trees.is_empty(), "abgeholzte Welt (Testvoraussetzung)")
	var cell: Vector2i = ai._find_plot(Vector2i(4, 4), ai.build_tick_cache(),
		Vector2i(-1, -1))
	check(cell.x >= 0,
		"die KI findet trotzdem einen Bauplatz - sonst baut sie nie wieder etwas")
	ai.free()
	_free_world(w)


func test_trees_near_the_plot_stay_the_preferred_choice() -> void:
	# Gegenkontrolle: solange Baeume da sind, gewinnt der belaubte Bauplatz — die
	# Rueckfallebene laeuft nur, wenn sonst GAR NICHTS geht.
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(40, 40)
	var ai: AIController = _make_ai(w, tribe, anchor)
	w.building_manager.place(SITE_SCENE, tribe, anchor, 0, true)
	for i in range(6):
		w.tree_manager.spawn_tree(anchor + Vector2i(8 + i, 6), TreeResource.MAX_STAGE)
	var cell: Vector2i = ai._find_plot(Vector2i(4, 4), ai.build_tick_cache(),
		Vector2i(-1, -1))
	check(cell.x >= 0, "Bauplatz gefunden")
	check(ai._trees_near_cell(cell) >= AIController.MIN_TREES_NEAR_PLOT,
		"und er hat Baeume in Reichweite - die Praeferenz gilt weiter")
	ai.free()
	_free_world(w)


# --- Building assault: the refresh must not cancel it (Nutzerreport 2026-08-05) ------

## Reported as "the AI cannot attack the wood depot". The cause is general:
## Unit.order_move() clears attack_building on purpose, and _tick_attack re-issues
## the attack-move to the whole army every ATTACK_ORDER_TICKS — so every assault
## an AI unit began was cancelled seconds later and no building ever fell.
func test_attack_refresh_keeps_units_on_their_building() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var foe: Tribe = w.tribes[0]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	var depot: Building = w.building_manager.place(
		WOOD_DEPOT_SCENE, foe, Vector2i(50, 50), 0, true)
	check(depot != null and depot.is_attackable(),
		"the enemy wood depot is an attackable building")
	var warrior: Unit = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, ai_tribe.id, w.nav.cell_to_world(Vector2i(50, 53)))
	warrior.order_attack_building(depot)
	check(warrior.attack_building == depot, "the warrior is assaulting the depot")

	# The AI is in ATTACK and refreshes its march order.
	ai.state = AIState.State.ATTACK
	var cache = ai.build_tick_cache()
	ai._attack_order_countdown = 1
	ai._tick_attack(cache)
	check(warrior.attack_building == depot,
		"the order refresh leaves a unit that is tearing a building down alone")

	# A unit that is merely marching DOES get the refresh.
	var marcher: Unit = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, ai_tribe.id, w.nav.cell_to_world(Vector2i(41, 41)))
	check(marcher.attack_building == null, "the second warrior has no building target")
	ai._attack_order_countdown = 1
	ai._tick_attack(ai.build_tick_cache())
	check(marcher.state == Unit.State.MOVE or marcher.state == Unit.State.ATTACK,
		"the marching warrior received the attack-move")
	ai.free()
	_free_world(w)


## End to end: an AI warrior next to an enemy wood depot brings it down while the
## AI keeps ticking its attack orders.
func test_ai_actually_destroys_a_wood_depot() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var foe: Tribe = w.tribes[0]
	var ai: AIController = _make_ai(w, ai_tribe, Vector2i(40, 40))
	w.unit_manager.building_manager = w.building_manager
	var depot: Building = w.building_manager.place(
		WOOD_DEPOT_SCENE, foe, Vector2i(50, 50), 0, true)
	var hp0: int = depot.health
	for i in range(3):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, ai_tribe.id,
			w.nav.cell_to_world(Vector2i(50 + i, 53)))
	ai.state = AIState.State.ATTACK
	var elapsed: float = 0.0
	while elapsed < 60.0 and is_instance_valid(depot) and depot.health > 0:
		for u in w.unit_manager.units.duplicate():
			if is_instance_valid(u):
				u.tick(0.05)
		w.building_manager.tick(0.05)
		ai._attack_order_countdown = 1
		ai._tick_attack(ai.build_tick_cache())
		elapsed += 0.05
	check(not is_instance_valid(depot) or depot.health <= 0,
		"the depot falls (hp %d -> %d after %.0f s)"
			% [hp0, depot.health if is_instance_valid(depot) else 0, elapsed])
	ai.free()
	_free_world(w)


# --- Zauber-Ladeauswahl der KI (Phase 10k) ------------------------------------

func _spell_entry(id: String, cost: float, full: bool = false) -> Dictionary:
	return {"id": StringName(id), "cost": cost, "full": full}


## Grundfall: bei kleinem Einkommen bleiben nur die billigen Zauber aktiv, sonst
## verteilt die KI ihr Mana auf zwoelf Zauber und erreicht keinen davon.
func test_ai_charges_only_what_fits_the_time_budget() -> void:
	var spells: Array = [
		_spell_entry("fireball", 30.0), _spell_entry("swarm", 100.0),
		_spell_entry("lightning", 200.0), _spell_entry("volcano", 1600.0),
	]
	# 11 Mana/s (100 Anhaenger), Budget 120 s -> 1320 Mana teilbar.
	var picked: Array[StringName] = AIState.spells_to_charge(spells, 11.0, 120.0)
	check(&"fireball" in picked, "the cheap fireball is always in")
	check(not (&"volcano" in picked), "a 1600er volcano does not fit at 11 Mana/s")
	# Reiche Einkommen holen mehr herein.
	var rich: Array[StringName] = AIState.spells_to_charge(spells, 35.0, 120.0)
	check(rich.size() >= picked.size(),
		"more income keeps at least as many spells charging")


## Die Kernregel gegen Verschwendung: es gibt kein Mana-Banking, Einkommen ohne
## Abnehmer verfaellt. Sind die billigen Zauber voll, MUSS ein teurer anlaufen.
func test_ai_switches_to_expensive_spells_when_the_cheap_ones_are_full() -> void:
	var spells: Array = [
		_spell_entry("fireball", 30.0, true), _spell_entry("swarm", 100.0, true),
		_spell_entry("volcano", 1600.0, false),
	]
	var picked: Array[StringName] = AIState.spells_to_charge(spells, 11.0, 120.0)
	check(picked.size() == 1 and picked[0] == &"volcano",
		"with everything cheap full the volcano charges, however slowly")
	check(not (&"fireball" in picked),
		"a FULL spell is never kept on (it would only shrink the others' share)")


## Ist alles voll, gibt es nichts zu laden — und das ist kein Fehler.
func test_ai_charges_nothing_when_every_spell_is_full() -> void:
	var spells: Array = [
		_spell_entry("fireball", 30.0, true), _spell_entry("volcano", 1600.0, true),
	]
	check(AIState.spells_to_charge(spells, 35.0, 120.0).is_empty(),
		"everything full: nothing to charge")


## Der Boden: reicht das Einkommen fuer keinen einzigen Zauber im Budget, laedt
## die KI trotzdem den billigsten — nichts zu laden waere Totalverlust.
func test_ai_always_charges_the_cheapest_even_when_nothing_fits() -> void:
	var spells: Array = [
		_spell_entry("volcano", 1600.0), _spell_entry("firestorm", 775.0),
	]
	var picked: Array[StringName] = AIState.spells_to_charge(spells, 1.0, 120.0)
	check(picked.size() == 1, "exactly one spell is kept")
	check(picked[0] == &"firestorm", "and it is the cheapest candidate")
	# Auch ohne jedes Einkommen darf die Auswahl nicht leer sein.
	var broke: Array[StringName] = AIState.spells_to_charge(spells, 0.0, 120.0)
	check(broke.size() == 1 and broke[0] == &"firestorm",
		"even at zero income the cheapest stays selected")


## Deterministisch bei gleichen Kosten (sort_custom ist nicht stabil).
func test_ai_spell_choice_is_deterministic_on_equal_costs() -> void:
	var a: Array = [_spell_entry("bbb", 100.0), _spell_entry("aaa", 100.0)]
	var first: Array[StringName] = AIState.spells_to_charge(a, 5.0, 120.0)
	var b: Array = [_spell_entry("aaa", 100.0), _spell_entry("bbb", 100.0)]
	var second: Array[StringName] = AIState.spells_to_charge(b, 5.0, 120.0)
	check(first == second, "equal costs resolve by id, not by input order")


## The AI's march refresh leaves units that are INSIDE a building alone. Since an
## explicit order recalls a demolisher (2026-09-05), re-issuing the attack-move
## to them every ATTACK_ORDER_TICKS would have yanked the AI's own raiders back
## out of the building they were tearing down.
func test_marching_only_skips_demolishers_inside() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[0], Vector2i(64, 64))
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[1], Vector2i(40, 40), 0, true)
	var inside: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(38, 0, 40))
	var marching: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(20, 0, 20))
	var storming: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(25, 0, 25))
	storming.order_attack_building(hut)
	check(hut.admit_raider(inside), "one warrior is inside the building")
	var out: Array[Unit] = ai._marching_only([inside, marching, storming] as Array[Unit])
	check(out.size() == 1 and out[0] == marching,
		"only the plain marcher gets the refresh; storming and inside units keep their assault")
	ai.free()
	_free_world(w)


func test_attack_move_preachers_split_a_group() -> void:
	var w: Dictionary = _make_world()
	var squad: Array[Unit] = []
	var foes: Array[Unit] = []
	for i in 3:
		var p: Unit = w.unit_manager.spawn_unit(preload("res://scenes/units/preacher.tscn"),
			0, Vector3(50, 5, 49 + i))
		p.order_move(Vector3(81, 5, 49 + i), false, true)
		squad.append(p)
	for i in 12:
		foes.append(w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			Vector3(52 + (i % 3) * 0.5, 5, 49 + floori(i / 3.0) * 0.5)))
	w.tribes[1].holds_fire = true
	for tick in 30:
		w.unit_manager.tick_units(1.0 / 30.0)
		w.unit_manager.tick(1.0 / 30.0)
	for p in squad:
		var count: int = 0
		for foe in foes:
			if foe.converting_preacher == p:
				count += 1
		check(count == 4, "three preachers share twelve nearby enemies equally")
	_free_world(w)


func test_attack_move_limits_preachers_at_resistant_target() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[0], Vector2i(64, 64))
	var squad: Array[Unit] = []
	for i in 8:
		var p: Unit = w.unit_manager.spawn_unit(preload("res://scenes/units/preacher.tscn"),
			0, Vector3(50, 5, 48 + i * 0.5))
		p.order_move(Vector3(81, 5, p.position.z), false, true)
		squad.append(p)
	var foe: Unit = w.unit_manager.spawn_unit(preload("res://scenes/units/stag_warrior.tscn"),
		1, Vector3(53, 5, 50))
	w.tribes[1].holds_fire = true
	for tick in 135:
		w.unit_manager.tick_units(1.0 / 30.0)
		w.unit_manager.tick(1.0 / 30.0)
		if tick == 30:
			check(ai._marching_only(squad).size() == 5, "one preacher and two reserves stay")
			check(foe._sermon_preacher != null, "one active warm-up")
	check(foe.state == Unit.State.SIT, "the reserves do not interrupt the warm-up")
	check(ai._marching_only(squad).size() == 7, "both reserves resume the march")
	ai.free()
	_free_world(w)


func test_waiting_preacher_prefers_new_target_and_frees_slot() -> void:
	var w: Dictionary = _make_world()
	var scene: PackedScene = preload("res://scenes/units/preacher.tscn")
	var squad: Array[Preacher] = []
	for i in 4:
		squad.append(w.unit_manager.spawn_unit(scene, 0, Vector3(50, 5, 49 + i)) as Preacher)
	var foe: Unit = w.unit_manager.spawn_unit(preload("res://scenes/units/stag_warrior.tscn"),
		1, Vector3(53, 5, 50))
	squad[0]._try_engage_unit()
	squad[0]._refresh_conversion()
	squad[1]._try_engage_unit()
	squad[2]._try_engage_unit()
	check(not squad[3]._try_engage_unit(), "a fourth preacher keeps moving")
	var free_foe: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(50, 5, 43))
	squad[1]._refresh_conversion()
	check(squad[1]._convert_target == free_foe, "free target takes priority over waiting")
	check(squad[3]._try_engage_unit() and squad[3]._waiting_for == foe,
		"the vacated reserve slot can be reused")
	check(foe.sermon_warming_for(squad[0]), "the first preacher keeps the warm-up")
	_free_world(w)


## A preacher mid-sermon (State.CAST) is left alone by the attack-wave refresh:
## re-issuing order_move every ATTACK_ORDER_TICKS broke every AI conversion
## (2026-09-06). The preacher resumes the march itself once it is done.
func test_marching_only_skips_casting_preacher() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[0], Vector2i(64, 64))
	var preaching: Unit = w.unit_manager.spawn_unit(
		preload("res://scenes/units/preacher.tscn"), 0, Vector3(30, 0, 30))
	var marching: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(20, 0, 20))
	preaching._set_state(Unit.State.CAST)
	var out: Array[Unit] = ai._marching_only([preaching, marching] as Array[Unit])
	check(out.size() == 1 and out[0] == marching,
		"the casting preacher is skipped, the marcher gets the refresh")
	ai.free()
	_free_world(w)


## Bugmeldung 2026-11-16 (Seenland, Endspiel: "Holz wird gebunkert, Huetten werden
## nicht mehr gebaut"): in einem dichten Dorf sind die inneren Ringe voller Plaetze,
## die zwar platzierbar sind, aber zu nah an anderen Gebaeuden liegen. Jeder davon
## zaehlte zum Aufgabe-Zaehler (20), jede Suche endete knapp vor dem freien Boden —
## fuer immer. Jetzt haben Abstands-Absagen eine eigene, groessere Grenze, und Ringe,
## die schon leer durchsucht wurden, werden beim naechsten Mal uebersprungen: nach
## wenigen Suchen erreicht der Basis-Anker den freien Boden.
func test_plot_search_gets_past_a_dense_village() -> void:
	var w: Dictionary = _make_world()
	var anchor: Vector2i = Vector2i(64, 64)
	# Dichtes Dorf: ein 1x1-Lager alle 4 Zellen bis 10 Zellen um den Anker — jeder
	# 4x4-Platz darin hat ein Gebaeude innerhalb von 2 Zellen.
	var placed: int = 0
	for dz in range(-10, 11, 4):
		for dx in range(-10, 11, 4):
			if w.building_manager.place(WOOD_DEPOT_SCENE, w.tribes[1], anchor + Vector2i(dx, dz), 0, true) != null:
				placed += 1
	check(placed >= 30, "a dense village of %d racks around the anchor" % placed)
	# Baeume ringsum ausserhalb des Dorfs (die Suche will Holz in der Naehe).
	for r in [17, 19]:
		for cell in AIController.ring_cells(anchor, r):
			if (cell.x + cell.y) % 2 == 0 and w.nav.is_cell_walkable(cell):
				w.tree_manager.spawn_tree(cell, TreeResource.MAX_STAGE)
	var ai: AIController = _make_ai(w, w.tribes[1], anchor)
	var fp: Vector2i = AIController.BUILD_FOOTPRINTS[&"hut"]
	var found: Vector2i = Vector2i(-1, -1)
	var tries: int = 0
	while found.x < 0 and tries < 6:
		found = ai._find_supplied_plot(anchor, fp, Balance.AI_PLOT_SPACING)
		tries += 1
	check(found.x >= 0, "the base anchor finds a plot beyond the village (after %d searches: %s)" % [tries, str(found)])
	if found.x >= 0:
		check(maxi(absi(found.x - anchor.x), absi(found.y - anchor.y)) > 10,
			"outside the dense rings (%s)" % str(found))
		check(ai._plot_has_clearance(found, fp, Balance.AI_PLOT_SPACING), "with the full spacing kept")
	var key: Vector4i = AIController.ring_memory_key(anchor, fp, Balance.AI_PLOT_SPACING, true)
	var ring: int = int(ai._ring_start.get(key, 0)) / AIController.RING_STRIDE
	check(ring > Balance.AI_PLOT_MIN_RADIUS,
		"the rings searched in vain are remembered (from ring %d on)" % ring)
	check(ai._search_start(anchor, AIController.BUILD_FOOTPRINTS[&"airship_wharf"],
		Balance.AI_PLOT_SPACING, true) / AIController.RING_STRIDE == ring,
		"where no hut fits, no wharf fits either: the bigger footprint starts there too")
	check(ai._search_start(anchor, AIController.BUILD_FOOTPRINTS[&"watchtower"],
		Balance.AI_PLOT_SPACING, true) == Balance.AI_PLOT_MIN_RADIUS * AIController.RING_STRIDE,
		"a smaller one still looks at the inner rings")
	ai._on_building_destroyed(w.tribes[1].buildings[0])
	check(ai._ring_start.is_empty(), "losing an own building forgets them (ground may be free again)")
	ai.free()
	_free_world(w)


## 2026-12-29: eine Gebaeudeart ohne Bauplatz blockierte die Bauleiter fuer immer (volle Insel:
## die Werft fand keinen Platz, Saegewerk, Tierzucht und Naturhain kamen nie dran). Nach
## AI_NO_PLOT_TRIES vergeblichen Suchen laesst die Leiter sie eine Weile aus.
func test_ladder_passes_over_a_kind_without_a_plot() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
	var first: StringName = ai.next_building_kind(ai.build_tick_cache())
	for i in range(Balance.AI_NO_PLOT_TRIES - 1):
		ai._hold_kind(first)
	check(ai.next_building_kind(ai.build_tick_cache()) == first,
		"a few searches in vain: still %s, the search goes on ring by ring" % first)
	ai._hold_kind(first)
	var second: StringName = ai.next_building_kind(ai.build_tick_cache())
	check(second != first and second != &"", "then the next rung gets its turn (%s)" % second)
	ai._tick_count += Balance.AI_NO_PLOT_HOLD_TICKS
	check(ai.next_building_kind(ai.build_tick_cache()) == first,
		"after the pause the ladder asks for %s again" % first)
	ai._hold_kind(&"hut_rack")
	check(ai._no_plot_until.has(&"hut_rack"), "a rack without room is passed over at once")
	ai.free()
	_free_world(w)


## 2026-12-29: das Ringgedaechtnis gilt je Grundflaeche. Vorher uebersprang eine Huette die
## Ringe, in denen nur eine Werft (8 x 8) keinen Platz gefunden hatte.
func test_ring_memory_is_kept_per_footprint() -> void:
	var hut: Vector2i = AIController.BUILD_FOOTPRINTS[&"hut"]
	var wharf: Vector2i = AIController.BUILD_FOOTPRINTS[&"airship_wharf"]
	var anchor: Vector2i = Vector2i(64, 64)
	check(AIController.ring_memory_key(anchor, hut, 2, true)
		!= AIController.ring_memory_key(anchor, wharf, 2, true), "own memory per footprint")
	check(AIController.ring_memory_key(anchor, hut, 2, true)
		!= AIController.ring_memory_key(anchor, hut, 2, false), "and per tree demand")
	check(AIController.ring_memory_key(anchor, hut, 2, false)
		!= AIController.ring_memory_key(anchor, hut, 1, true), "and per spacing")


## 2026-12-29: auf dem weiten Plateau lief das Zellbudget im eigenen Dorf leer. Die Schnellpruefung
## darf nur verwerfen, was can_place_at ebenfalls verwirft.
func test_quick_plot_check_never_turns_down_a_good_plot() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
	w.building_manager.place(WOOD_DEPOT_SCENE, w.tribes[1], Vector2i(64, 64), 0, true)
	w.building_manager.place(WOOD_DEPOT_SCENE, w.tribes[1], Vector2i(70, 61), 0, true)
	var quick: int = 0
	var wrong: int = 0
	for fp in [Vector2i(4, 4), Vector2i(8, 8), Vector2i(1, 1)]:
		for dz in range(-12, 13):
			for dx in range(-12, 13):
				var cell: Vector2i = Vector2i(64 + dx, 64 + dz)
				if ai._plot_surely_blocked(cell, fp):
					quick += 1
					if ai.commands.can_place_at(cell, fp, 0):
						wrong += 1
	check(quick > 0 and wrong == 0, "%d cells turned down quickly, %d of them wrongly" % [quick, wrong])
	var near: Array[Vector2i] = [Vector2i(64, 64)]
	check(not AIController._anchor_is_apart(Vector2i(60, 62), near), "an anchor in the same village is no second one")
	check(AIController._anchor_is_apart(Vector2i(90, 64), near), "one further off is")
	ai.free()
	_free_world(w)


## 2026-12-29: eine Suche, die mitten in einem Ring aufgab, fing den Ring beim naechsten Mal von
## vorn an und gab an derselben Zelle wieder auf. Jetzt geht sie an der Zelle weiter.
func test_plot_search_goes_on_inside_a_ring() -> void:
	var w: Dictionary = _make_world(1.0)   # unter dem Meeresspiegel: nichts platzierbar
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
	var fp: Vector2i = AIController.BUILD_FOOTPRINTS[&"hut"]
	ai._plot_sweep = true
	ai._plot_anchor_cells = 10   # weniger als ein Ring
	var last: int = 0
	for i in range(4):
		ai._plot_budget = Balance.AI_MAX_PLOT_SCAN_CELLS
		ai._find_supplied_plot(Vector2i(64, 64), fp, 0)
		var now: int = ai._search_start(Vector2i(64, 64), fp, 0, true)
		check(now > last, "search %d gets further (%d after %d)" % [i + 1, now, last])
		last = now
	ai._plot_sweep = false
	ai.free()
	_free_world(w)


## Ein Anker darf in einer Suche nur seinen Anteil des Zellbudgets verbrauchen: der
## Basis-Anker frass vorher alles, und die Anker der Huettengruppen, an denen der
## freie Boden lag, bekamen keine einzige Zelle.
func test_plot_sweep_shares_the_cell_budget_between_anchors() -> void:
	var w: Dictionary = _make_world(1.0)   # unter dem Meeresspiegel: nichts platzierbar
	var ai: AIController = _make_ai(w, w.tribes[1], Vector2i(64, 64))
	ai._find_plot(AIController.BUILD_FOOTPRINTS[&"hut"], ai.build_tick_cache())
	check(ai._plot_anchor_cells > 0 and ai._plot_anchor_cells <= Balance.AI_MAX_PLOT_SCAN_CELLS,
		"each anchor gets a share (%d cells)" % ai._plot_anchor_cells)
	ai._plot_sweep = true
	ai._plot_budget = Balance.AI_MAX_PLOT_SCAN_CELLS
	ai._plot_anchor_cells = 100
	ai._ring_start.clear()
	AIController.dbg_plot_cells = 0
	ai._find_supplied_plot(Vector2i(64, 64), AIController.BUILD_FOOTPRINTS[&"hut"], 0)
	ai._plot_sweep = false
	check(AIController.dbg_plot_cells <= 101, "one anchor stops at its share (%d cells)" % AIController.dbg_plot_cells)
	ai.free()
	_free_world(w)


## KI und Golems (Nutzervorgabe 2026-11-23): ein Golem, der fern der Basis zu sterben droht, zieht sich
## heim zurueck und ist aus allen Maerschen heraus, bis er geheilt ist. Der Genesisgolem zieht mit der Welle,
## solange daheim Ruhe ist und er gesund ist; untaetig faellt er Holz und bringt es zu Baustellen.
func test_ai_pulls_back_a_dying_golem_and_puts_the_genesis_golem_to_work() -> void:
	check(AIGolems.retreat_decision(0.2, false, true) == 1, "far from home and nearly dead: home")
	check(AIGolems.retreat_decision(0.2, false, false) == 0, "at home she fights on")
	check(AIGolems.retreat_decision(0.5, true, true) == 0, "on the way, not healed yet: stays out")
	check(AIGolems.retreat_decision(Balance.AI_GOLEM_RETURN_HP_SHARE, true, true) == -1, "healed: back in")
	var w: Dictionary = _make_world()
	var anchor: Vector2i = Vector2i(30, 30)
	var ai: AIController = _make_ai(w, w.tribes[1], anchor)
	var home: Vector3 = w.nav.cell_to_world(anchor)
	var far: Vector3 = home + Vector3(ai._defend_radius() + 20.0, 0, ai._defend_radius() + 20.0)
	check(far.x < 120.0, "(the far spot lies on the map: %.0f)" % far.x)
	var g: Golem = w.unit_manager.spawn_unit(GOLEM_SCENE, 1, far) as Golem
	g.health = int(float(g.max_health) * 0.2)
	var cache = ai.build_tick_cache()
	ai.golem_ai.tick(cache.golems, cache, {})
	check(ai.golem_ai.is_retreating(g) and g.state == Unit.State.MOVE and not g.move_aggressive,
		"a dying golem far out marches home, without fighting on the way")
	check(not ai.golem_ai.joins_wave(g) and not ai._marching_only(cache.army).has(g),
		"and is left out of the wave and every march")
	g.health = g.max_health
	cache = ai.build_tick_cache()
	ai.golem_ai.tick(cache.golems, cache, {})
	check(not ai.golem_ai.is_retreating(g) and ai.golem_ai.joins_wave(g), "healed: back in the army")
	# The Genesis golem and the wave.
	var gen: GenesisGolem = w.unit_manager.spawn_unit(GENESIS_SCENE, 1, home + Vector3(6, 0, 0)) as GenesisGolem
	cache = ai.build_tick_cache()
	ai.golem_ai.tick(cache.golems, cache, {})
	check(ai.golem_ai.joins_wave(gen), "home quiet and he is healthy: he joins the wave")
	ai.golem_ai.tick(cache.golems, cache, {"count": 3})
	check(not ai.golem_ai.joins_wave(gen), "a threat at home: he stays and defends")
	gen.health = int(float(gen.max_health) * 0.5)
	ai.golem_ai.tick(cache.golems, cache, {})
	check(not ai.golem_ai.joins_wave(gen), "hurt: he stays home")
	gen.health = gen.max_health
	# Idle at home: he fells wood in a grove near the base.
	for i in range(12):
		w.tree_manager.spawn_tree(anchor + Vector2i(12 + 3 * (i % 4), -4 + 3 * (i / 4)), TreeResource.MAX_STAGE)
	ai._grove_cache_tick = -100000   # (fresh grove search)
	# Measured 2026-11-23: a winner stays in ATTACK with no target left — the wave gives no orders then,
	# so he must not wait for it.
	ai.state = AIState.State.ATTACK
	check(ai._attack_target_position() == Vector3.INF, "(attacking, but no enemy left to attack)")
	cache = ai.build_tick_cache()
	ai.golem_ai.tick(cache.golems, cache, {})
	check(gen.is_harvesting(), "idle, he is sent to fell wood (even in ATTACK without a target)")
	# Carrying wood, with a site that lacks some: he takes it there.
	var site: Building = w.building_manager.place(HUT_SCENE, w.tribes[1], anchor + Vector2i(-12, 6), 0, false)
	check(site != null and site.wood_needed_total() > 0, "(an own hut site that lacks wood)")
	gen.add_wood(Balance.AI_GENESIS_DELIVER_MIN)
	cache = ai.build_tick_cache()
	ai.golem_ai.tick(cache.golems, cache, {})
	check(gen.deliver_target == site and not gen.is_harvesting(), "with %d wood he carries it to the site" % gen.total_wood())
	ai.free()
	_free_world(w)


## A wave member in a duel with a living enemy is left alone by the march refresh
## (2026-12-07): Unit.order_move ends the attack, so every ATTACK_ORDER_TICKS each
## fight of the wave was broken off and re-planned. Once the foe is down it resumes
## the attack-move by itself.
func test_marching_only_skips_fighters() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = _make_ai(w, w.tribes[0], Vector2i(64, 64))
	var fighter: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(30, 0, 30))
	var foe: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(31, 0, 30))
	var marching: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(20, 0, 20))
	fighter._begin_attack(foe)
	check(fighter.state == Unit.State.ATTACK and fighter.attack_target == foe, "the fighter is in its duel")
	var out: Array[Unit] = ai._marching_only([fighter, marching] as Array[Unit])
	check(out.size() == 1 and out[0] == marching, "the fighter is skipped, the marcher gets the refresh")
	foe.state = Unit.State.DEAD
	out = ai._marching_only([fighter, marching] as Array[Unit])
	check(out.has(fighter), "a fighter whose foe is dead gets the refresh again")
	ai.free()
	_free_world(w)


## The AI leaves out casts its shaman cannot walk into range of (2026-12-07): across
## the water, beyond the spell's range from her own shore. Before, she stood at the
## shore in State.CAST and the AI built no landbridge meanwhile. A target just across
## a narrow strait stays castable.
func test_ai_skips_casts_out_of_the_shamans_reach() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	for vz in range(TerrainData.VERTS):
		for vx in range(TerrainData.VERTS):
			td.heights[vz * TerrainData.VERTS + vx] = 5.0 - 0.5 * maxf(0.0, 10.0 - absf(float(vx) - 64.0))
	w.nav.update_region(Rect2i(0, 0, td.size, td.size))
	w.nav._islands_computed_ms = -100000
	var tribe: Tribe = w.tribes[1]
	var ai: AIController = _make_ai(w, tribe, Vector2i(30, 40))
	tribe.set_spells(Spell.create_default_set())
	var shaman: Unit = w.unit_manager.spawn_unit(preload("res://scenes/units/shaman.tscn"), 1, Vector3(40, 5, 40))
	tribe.shaman = shaman
	check(not ai._shaman_reaches(&"lightning", Vector3(110, 5, 40)), "far across the water: out of reach")
	check(ai._shaman_reaches(&"lightning", Vector3(69, 5, 40)), "just across the strait: in reach from the shore")
	check(ai._shaman_reaches(&"lightning", Vector3(20, 5, 60)), "her own island: always")
	ai.free()
	_free_world(w)


func test_difficulty_limits_offensive_waves_and_regroups_after_loading() -> void:
	var w := _make_world()
	var t: Tribe = w.tribes[1]
	var ai := _make_ai(w, t, Vector2i(60, 60))
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(60, 5, 60))
	w.building_manager.place(HUT_SCENE, t, Vector2i(50, 50), 0, true)
	w.building_manager.place(WARRIOR_CAMP_SCENE, t, Vector2i(60, 50), 0, true)
	for i in range(35):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(60, 5, 62))
	for level in [MatchConfig.Difficulty.EASY, MatchConfig.Difficulty.MEDIUM, MatchConfig.Difficulty.HARD]:
		ai.difficulty = level
		ai.state = AIState.State.TRAIN
		ai._tick_count = 0
		ai.tick_ai()
		check((ai.state == AIState.State.ATTACK) == (level == MatchConfig.Difficulty.HARD),
			"only hard can attack immediately")
		ai._tick_count = 150
		check(ai._can_launch_attack() == (level != MatchConfig.Difficulty.EASY),
			"easy waits longer than medium")
	ai.difficulty = MatchConfig.Difficulty.MEDIUM
	ai._tick_count = 400
	t.shaman.take_damage(t.shaman.health)
	ai.tick_ai()
	var restored := _make_ai(w, t, ai.base_anchor)
	restored.difficulty = ai.difficulty
	restored.load_state(ai.save_state())
	check(not restored._can_launch_attack(), "losing the shaman starts a regroup, even after load")
	restored._tick_count += Balance.AI_REGROUP_TICKS[restored.difficulty]
	check(restored._can_launch_attack(), "the regroup ends")
	restored.free()
	ai.free()
	_free_world(w)


func test_difficulty_changes_training_at_the_same_population() -> void:
	for level in [MatchConfig.Difficulty.EASY, MatchConfig.Difficulty.MEDIUM, MatchConfig.Difficulty.HARD]:
		var w := _make_world()
		var t: Tribe = w.tribes[1]
		var ai := _make_ai(w, t, Vector2i(60, 60))
		ai.difficulty = level
		var camp: TrainingBuilding = w.building_manager.place(WARRIOR_CAMP_SCENE,
			t, ai.base_anchor, 0, true)
		for i in range(12):
			w.unit_manager.spawn_unit(BRAVE_SCENE, 1, camp.entrance_world())
		for i in range(8):
			w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, camp.entrance_world())
		ai._tick_train(ai.build_tick_cache())
		check(camp.incoming.size() == [0, 1, AIState.train_batch(12)][level],
			"training at 12 braves out of 20 on %s" % MatchConfig.DIFFICULTY_LABELS[level])
		ai.free()
		_free_world(w)


func test_ritual_golem_is_summoned_fed_and_then_sent_with_the_wave() -> void:
	var w := _make_world()
	var t: Tribe = w.tribes[1]
	var ai := _make_ai(w, t, Vector2i(60, 60))
	var ctx := SpellContext.new()
	ctx.terrain_data = w.td
	ctx.unit_manager = w.unit_manager
	ctx.nav_grid = w.nav
	ctx.building_manager = w.building_manager
	w.commands.spell_context = ctx
	t.set_spells(Spell.create_player_set())
	var shaman: Shaman = w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, Vector3(60, 5, 60))
	var chamber: RitualChamber = w.building_manager.place(AIController.RITUAL_CHAMBER_SCENE,
		t, Vector2i(64, 60), 0, true)
	for i in range(180):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1, chamber.entrance_world())
	var cache := ai.build_tick_cache()
	ai.difficulty = MatchConfig.Difficulty.EASY
	ai.golem_ai.plan_ritual(cache)
	check(ai.golem_ai.planned_spell == &"", "no deliberate giant on easy")
	ai.difficulty = MatchConfig.Difficulty.HARD
	t.ritual_feeds_golems = false
	ai.golem_ai.plan_ritual(cache)
	check(ai.golem_ai.planned_spell == &"", "respect the chamber's mana setting")
	t.ritual_feeds_golems = true
	ai.golem_ai.plan_ritual(cache)
	check(ai.golem_ai.planned_spell == &"demon_golem", "an established aggressor plans a demon")
	cache.braves_in_training = cache.brave_count - ai._min_economy(cache)
	check(not ai.golem_ai.ready_to_summon(cache), "braves committed to training cannot feed a golem")
	cache.braves_in_training = 0
	_arm_only(t, &"demon_golem")
	ai._cast_spells(cache, {"count": 10})
	check(_pending_spell_id(t) == &"", "no peacetime summon under attack")
	ai._cast_spells(cache)
	check(_pending_spell_id(t) == &"demon_golem", "the shaman casts at home before a fight")
	for i in range(40):
		shaman.tick(0.1)
	cache = ai.build_tick_cache()
	ai.golem_ai.plan_ritual(cache)
	var g := ai.golem_ai.raising
	check(g is DemonGolem and t.get_spell(&"demon_golem").charges == 0, "paid the real spell charge")
	if is_instance_valid(g):
		check(not ai.golem_ai.joins_wave(g) and ai.make_snapshot(cache).army == 0,
			"an immature golem neither triggers nor joins an offensive wave")
		ai.state = AIState.State.TRAIN
		ai._tick_ritual(cache, true)
		check(chamber.queue_load() == 0, "serious danger stops sacrifices")
		ai._tick_ritual(cache, false)
		check(chamber.queue_load() == 2, "feed even while gathering the army")
		for i in range(120):
			for u in chamber.incoming.duplicate():
				u.tick(0.1)
			chamber.tick(0.1)
		check(g.kills == 1 and t.ritual_sacrifices == 2, "two real sacrifices credit a kill")
		ai.golem_ai.plan_ritual(cache)
		ai._tick_count += Balance.AI_GOLEM_RAISE_STALL_TICKS
		ai.golem_ai.plan_ritual(cache)
		check(ai.golem_ai.joins_wave(g), "a stalled chamber cannot hold the golem forever")
		for i in range(100):
			if g.height_m() >= 15.0:
				break
			chamber.grant_reward()
		ai.difficulty = MatchConfig.Difficulty.MEDIUM
		ai.golem_ai.plan_ritual(cache)
		check(ai.golem_ai.joins_wave(g), "medium sends a 15m golem")
		ai.difficulty = MatchConfig.Difficulty.HARD
		ai.golem_ai.plan_ritual(cache)
		check(not ai.golem_ai.joins_wave(g), "hard keeps feeding after progress resumes")
		for i in range(150):
			if g.height_m() >= 30.0:
				break
			chamber.grant_reward()
		ai.golem_ai.plan_ritual(cache)
		check(g.height_m() >= 30.0 and ai.golem_ai.joins_wave(g), "giant released for the attack")
		w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(90, 60), 0, true)
		ai._tick_attack(cache)
		check(g.state == Unit.State.MOVE and g.move_aggressive, "the wave orders her into battle")
	ai.free()
	_free_world(w)


func test_ai_uses_loose_stock_once_and_repairs_disabled_huts() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var home := Vector2i(64, 64)
	var ai := _make_ai(w, tribe, home)
	var hut: Hut = w.building_manager.place(HUT_SCENE, tribe, home, 0, true)
	hut.health = hut.max_health / 2
	hut.repair_wood = hut.repair_wood_missing()
	var site: Building = w.building_manager.place(HUT_SCENE, tribe, home + Vector2i(9, 0), 0, false)
	for i in range(24):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 1, w.nav.cell_to_world(home + Vector2i(i % 6, 6 + i / 6)))
	var pile: WoodPile = w.wood_pile_manager.create_pile_at(w.nav.cell_to_world(Vector2i(34, 64)))
	w.wood_pile_manager.add_to_pile(pile, Brave.CARRY_CAPACITY)
	ai._tick_count = Balance.AI_WOOD_TICK_INTERVAL
	var cache := ai.build_tick_cache()
	ai._tick_wood_logistics(cache)
	check(not hut.is_usable() and hut.workers.size() == 4, "a paid disabled hut gets a repair crew")
	var crew := ai._supply_crew_for(site)
	check(not crew.is_empty() and crew.units.size() == 1, "one loose load is reserved by one carrier")
	check(ai._uncovered_wood(cache) == site.wood_needed_total() - Brave.CARRY_CAPACITY,
		"neither the site nor the pickup is counted twice")
	w.wood_pile_manager.deposit(w.nav.cell_to_world(Vector2i(44, 64)), 15)
	ai._collect_sources(cache)
	check(ai._uncovered_wood(cache) == 0, "reachable stock covers the rest without felling")
	ai.free()
	_free_world(w)


func test_ai_does_not_duplicate_a_planned_hut_rack_or_restock_a_finished_hut() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[1]
	var home := Vector2i(64, 64)
	var ai := _make_ai(w, tribe, home)
	var hut: Hut = w.building_manager.place(HUT_SCENE, tribe, home, 0, true)
	var plot := ai._find_rack_plot(hut, ai.build_tick_cache(), 0.0)
	var rack: WoodDepot = w.building_manager.place(WOOD_DEPOT_SCENE, tribe, plot, 0, false)
	check(rack != null and ai._hut_needing_rack(ai.build_tick_cache()) == null,
		"the rack under construction already reserves its hut")
	var cache := ai.build_tick_cache()
	check(cache.depots.is_empty(), "planned racks cannot supply wood")
	hut.upgrade_stage = Balance.HUT_MAX_UPGRADE_STAGE
	check(not ai._rack_serves_any_hut(cache, rack), "no refill for a fully upgraded hut")
	ai.free()
	_free_world(w)


func test_recalled_woodcutter_releases_tree_and_delivers_partial_load() -> void:
	var w := _make_world()
	var home := Vector2i(64, 64)
	var hut: Hut = w.building_manager.place(HUT_SCENE, w.tribes[1], home, 0, true)
	var tree: TreeResource = w.tree_manager.spawn_tree(Vector2i(74, 64), TreeResource.MAX_STAGE)
	var worker: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, hut.delivery_point())
	check(worker.order_chop_area(Rect2(72, 62, 5, 5)) and worker in tree.claimers, "tree claimed")
	worker.carried_wood = 1
	worker.retire_area_order()
	check(not worker in tree.claimers and worker.carried_wood == 1, "free the tree and keep the load")
	for i in range(90):
		worker.tick(1.0 / 30.0)
		if not worker.has_chop_area():
			break
	check(not worker.has_chop_area() and w.wood_pile_manager.total_wood() == 1, "finish one last delivery")
	_free_world(w)
