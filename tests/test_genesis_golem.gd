extends TestBase

## Zauber 15 "Genesisgolem beschwören" (Nutzervorgabe 2026-11-17). Diese Datei
## nagelt die Vorgabe fest (Werte in Balance.GENESIS_GOLEM_*): 5 m und 1000 LP beim
## Erscheinen, keine Lebenszeit; Wachstum nur durch eigene Braves (seit 2026-11-22 je Brave genau
## einem Genesisgolem zugeteilt, er heilt 30 + 30 ueber 5 s; ab 100 m gehaertet), 9 Stufen
## zu 10/12/14/17/20/23/27/31/36 Braves, je +5 m, +40 LP, +2 LP/s; Schaden des
## frischen Daemonengolems, Reichweite des frischen Golems, Anstieg 2/3 des
## Daemonengolems; ab Stufe 5 Kollision, Einebnen, Luftschlag; Baeume mit einem
## Schlag faellen, Holz +50 %, Braves holen es wie von einem Stapel; 30 s unberuehrt
## -> 15 Holz/s fuer 2 %/s Wachstum bis 200 m (+2 LP und +0,15 LP/s je Meter); ab
## Stufe 8 Holz durch Trampeln. Kills bringen kein Wachstum.

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const GOLEM_SCENE: PackedScene = preload("res://scenes/units/golem.tscn")
const DEMON_SCENE: PackedScene = preload("res://scenes/units/demon_golem.tscn")
const GENESIS_SCENE: PackedScene = preload("res://scenes/units/genesis_golem.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const AIRSHIP_SCENE: PackedScene = preload("res://scenes/units/airship.tscn")

const TICK: float = 0.1


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var t0: Tribe = Tribe.new(0)
	var t1: Tribe = Tribe.new(1)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [t0, t1] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.tree_manager = tm
	ctx.wood_pile_manager = wpm
	tc.spell_context = ctx
	t0.set_spells(Spell.create_player_set())
	t1.set_spells(Spell.create_default_set())
	return {"td": td, "nav": nav, "t0": t0, "t1": t1, "um": um, "bm": bm,
		"tm": tm, "wpm": wpm, "commands": tc, "ctx": ctx}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tm.free()
	w.wpm.free()
	w.bm.free()
	w.um.free()


func _tick_world(w: Dictionary) -> void:
	w.bm.tick(TICK)
	for u in w.um.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK)
	w.um.tick(TICK)
	w.wpm.tick(TICK)


func _genesis(w: Dictionary, tribe_id: int, at: Vector3) -> GenesisGolem:
	return w.um.spawn_unit(GENESIS_SCENE, tribe_id, at) as GenesisGolem


func _to_stage(g: GenesisGolem, s: int) -> void:
	g.credit_brave(float(GenesisGolem.braves_for_stage(s)) - g.brave_xp)


# --- Zauber ---------------------------------------------------------------------------

func test_spell_is_the_players_alone_and_costs_what_the_demon_golem_costs() -> void:
	var w: Dictionary = _make_world()
	var spell: Spell = w.t0.get_spell(&"genesis_golem")
	check(spell != null and spell is GenesisGolemSpell, "the player's set carries the Genesis golem")
	check(w.t1.get_spell(&"genesis_golem") == null, "the default set (the AI's) does not")
	var demon: Spell = w.t0.get_spell(&"demon_golem")
	check(is_equal_approx(spell.charge_cost, 720.0) and is_equal_approx(demon.charge_cost, 580.0)
		and spell.max_charges == demon.max_charges
		and is_equal_approx(spell.cast_range, demon.cast_range),
		"720 against the demon's 580 (user spec 2026-12-29, before 650 / 600); charges and range of the demon golem")
	spell.charges = 1
	check(spell.cast(w.t0, Vector3(50, 5, 50), w.ctx), "the cast succeeds")
	var found: GenesisGolem = null
	for u in w.um.units:
		if u is GenesisGolem:
			found = u
	check(found != null and found.tribe_id == 0, "a Genesis golem of the caster stands there")
	if found != null:
		check_near(found.height_m(), 5.0, "5 m tall")
		check(found.health == 1000 and found.max_health == 1000, "1000 health")
		check(not found.has_lifetime(), "no lifetime")
		check(found.unit_kind() == &"golem" and found.display_name() == "Genesisgolemin",
			"a golem by kind, the Genesis golem by name")
	_free_world(w)


func test_he_has_his_own_model_in_the_golems_build() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	check(g.model_file() == "models/units/golem_genesis.glb", "his own model")
	check(g.model_scale().is_equal_approx(Vector3(Golem.MODEL_SCALE_Y, Golem.MODEL_SCALE_Y, Golem.MODEL_SCALE_Y)),
		"his refined model (2026-12-07) scaled evenly like the golem's (until then squashed: 10 % lower than wide)")
	check_near(g.walk_clip_speed(), 2.691 * Golem.MODEL_SCALE_Y, "the walk clip's stride is his model's (2,691 m since 2026-12-23)")
	check_near(g.sit_hand_back(), Balance.GOLEM_FINE_SIT_HAND_BACK, "his zones hang on the refined models' measures (2026-12-07)")
	check_near(g.sit_kick_from(), 1.44, "the seated kick from his own hip (user spec 2026-12-07)")
	check_near(g.sit_kick_to(), 0.993 + 0.14, "to just beyond his toe")
	check_near(g.kick_anim_toe(), 2.415, "standing: his toe")
	check_near(g.kick_anim_back(), 1.607, "and his leg")
	check_near(g.body_footprint_scale(), 1.0, "target circle unchanged (measured 2026-12-07: 0,95 does not fit him)")
	check(g.sit_area_factor(&"sit_wipe") == 0.9 and g.sit_area_factor(&"sit_clap") == 0.9 and g.sit_area_factor(&"sit_hand_slam") == 1.1,
		"the golem's own sit area factors are his too (2026-12-07)")
	_free_world(w)


# --- Stufen aus Braves ----------------------------------------------------------------

func test_stages_cost_the_listed_braves() -> void:
	var want: Array[int] = [0, 10, 22, 36, 53, 73, 96, 123, 154]
	for s in range(want.size()):
		check(GenesisGolem.braves_for_stage(s) == want[s],
			"stage %d after %d braves (%d)" % [s, want[s], GenesisGolem.braves_for_stage(s)])
	check(GenesisGolem.max_stage() == 8, "eight stages")
	check(GenesisGolem.stage_for_xp(9.99) == 0 and GenesisGolem.stage_for_xp(10.0) == 1,
		"the tenth brave brings stage 1")
	check(GenesisGolem.stage_for_xp(1000.0) == 8, "no stage beyond 8")


func test_every_stage_adds_three_and_a_half_metres_forty_health_two_regen() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	for i in range(10):
		g.credit_brave(1.0)
	check(g.stage == 1, "stage 1 after ten braves")
	check_near(g.height_m(), 8.5, "8,5 m")
	check(g.max_health == 1040 and g.health == 1040, "1040 health (%d/%d)" % [g.health, g.max_health])
	check_near(g.regen_per_second(), 8.0, "6 + 2 health per second")
	_to_stage(g, 8)
	check(g.stage == 8, "stage 8")
	check_near(g.height_m(), 33.0, "33 m at the last stage")
	check(g.max_health == 1320, "1320 health")
	check_near(g.regen_per_second(), 22.0, "6 + 16 health per second")
	g.credit_brave(500.0)
	check_near(g.height_m(), 33.0, "the stages end at 33 m")
	_free_world(w)


func test_braves_are_assigned_to_one_genesis_golem_each() -> void:
	var w: Dictionary = _make_world()
	var a: GenesisGolem = _genesis(w, 0, Vector3(40, 5, 50))
	var b: GenesisGolem = _genesis(w, 0, Vector3(70, 5, 50))
	var foe: GenesisGolem = _genesis(w, 1, Vector3(100, 5, 50))
	GenesisGolem.credit_brave_to_tribe(w.t0)
	check(a.brave_xp + b.brave_xp == 1.0 and (a.brave_xp == 1.0 or b.brave_xp == 1.0),
		"one brave counts for one golem only, whole (%.2f / %.2f)" % [a.brave_xp, b.brave_xp])
	for i in range(19):
		GenesisGolem.credit_brave_to_tribe(w.t0)
	check(a.brave_xp == 10.0 and b.brave_xp == 10.0, "the one with fewer braves gets the next: 10 each")
	check(a.stage == 1 and b.stage == 1, "twenty braves: both on stage 1")
	check(foe.brave_xp == 0.0, "another tribe's braves do not count")
	var c: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 80))
	for i in range(5):
		GenesisGolem.credit_brave_to_tribe(w.t0)
	check(c.brave_xp == 5.0 and a.brave_xp == 10.0, "a newly summoned one catches up first")
	_free_world(w)


func test_an_assigned_brave_heals_ten_at_once_and_ten_over_five_seconds() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	g.health = 500
	g.credit_brave(1.0)
	check(g.health == 510, "10 at once (user spec 2026-12-11, before 15, before that 30) (%d)" % g.health)
	check_near(g.pending_kill_heal(), 10.0, "10 still to come", 0.001)
	for i in range(int(5.0 / TICK) + 2):
		g._tick_kill_heal(TICK)
	check_near(float(g.health) + g._heal_frac, 520.0, "and 10 over 5 s (%d)" % g.health, 0.001)
	check_near(g.pending_kill_heal(), 0.0, "nothing left", 0.001)
	g.health = 500
	g._heal_frac = 0.0
	GenesisGolem.credit_brave_to_tribe(w.t0)
	GenesisGolem.credit_brave_to_tribe(w.t0)
	check(g.health == 520 and is_equal_approx(g.pending_kill_heal(), 20.0), "it stacks (%d)" % g.health)
	_free_world(w)


## Stufenheilung (Nutzervorgabe 2026-12-11): ein Stufenaufstieg heilt GOLEM_STAGE_HEAL (100) sofort,
## zusaetzlich zu den +40 der hoeheren Obergrenze und zur Heilung des Braves selbst.
func test_a_stage_up_heals_a_hundred_at_once() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	g.health = 500
	for i in range(9):
		g.credit_brave(1.0)
	check(g.stage == 0 and g.health == 590, "nine braves: 10 each at once, no stage yet (%d)" % g.health)
	g.credit_brave(1.0)
	check(g.stage == 1, "the tenth brave brings stage 1")
	check(Balance.GOLEM_STAGE_HEAL == 100 and g.health == 590 + 40 + 100 + 10,
		"stage-up: +40 limit, +100 stage heal, +10 for the brave (%d)" % g.health)
	_free_world(w)


func test_a_brave_from_a_hut_feeds_him() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(80, 5, 80))
	var hut: Hut = w.bm.place(HUT_SCENE, w.t0, Vector2i(48, 48), 0, true) as Hut
	check(hut != null, "a hut stands")
	if hut != null:
		hut._spawn_brave()
		check_near(g.brave_xp, 1.0, "the hut's brave is one point of experience")
	_free_world(w)


func test_kills_do_not_make_him_grow() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	g.health = 900
	for i in range(60):
		g._credit_kill()
	check(g.kills == 60, "kills are counted")
	check(g.stage == 0 and is_equal_approx(g.height_m(), 5.0), "but bring no growth")
	check(g.health == 900 and g.max_health == 1000, "and no health")
	_free_world(w)


# --- Werte ----------------------------------------------------------------------------

func test_start_values_damage_of_the_demon_reach_of_the_golem() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40, 5, 50))
	var golem: Golem = w.um.spawn_unit(GOLEM_SCENE, 0, Vector3(60, 5, 50)) as Golem
	var demon: DemonGolem = w.um.spawn_unit(DEMON_SCENE, 0, Vector3(80, 5, 50)) as DemonGolem
	# The demon golem's base (2 m) damage: 15,5 / 24,5 / 24 — since 2026-11-18 the demon golem himself is
	# summoned one growth step on (5 m), the genesis golem keeps these values.
	var base: Dictionary = {Golem.ATTACK_SLAM: 15.5, Golem.ATTACK_KICK: 24.5, Golem.ATTACK_DRUM: 24.0}
	for kind in base:
		check_near(g.damage_exact(kind), float(base[kind]), "%s: the demon golem's base damage" % kind)
	check(demon.damage_exact(Golem.ATTACK_SLAM) > g.damage_exact(Golem.ATTACK_SLAM),
		"(a freshly summoned demon golem starts one step above it)")
	check_near(g.reach(), golem.reach(), "the fresh golem's reach")
	check_near(g.slam_radius(), golem.slam_radius(), "the fresh golem's slam circle")
	check_near(g.reach_factor(), golem.reach_factor(), "and lane width")
	check(g.max_targets() == golem.max_targets(), "the fresh golem's targets (%d)" % g.max_targets())
	check(g.trample_damage() == 2, "trample damage 2 (4,7 m / (80/30), user spec 2026-11-23)")
	_free_world(w)


func test_attack_values_grow_two_thirds_as_fast_as_the_demons() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	_to_stage(g, 8)   # 28 m grown -> 18,67 m count for the attack values
	# Per metre as before the demon golem took 3 m a step (his gain per step / 3).
	var m: float = 28.0 * 2.0 / 3.0
	check_near(g.damage_exact(Golem.ATTACK_SLAM), 15.5 + 0.75 * m, "slam +0,5 a metre")
	check_near(g.damage_exact(Golem.ATTACK_KICK), 24.5 + 0.8 * m, "kick +0,53 a metre")
	check_near(g.damage_exact(Golem.ATTACK_DRUM), 24.0 + 1.2 * m, "drum +0,8 a metre")
	check(g.max_targets() == 5 + 12, "four ninths of a target a metre (user spec 2026-11-23, before two thirds): %d" % g.max_targets())
	var cf: float = 1.0 + 28.0 / Balance.GOLEM_HEIGHT * 2.0 / 3.0
	check_near(g.combat_factor(), cf, "attack size factor %.2f" % cf)
	check_near(g._base_limb_factor(), Golem.limb_factor_for(cf), "his own limb factor from it")
	check(g.body_scaled(), "33 m: from 30 m on the reach grows with the body (2026-11-18)")
	check_near(g.reach(), Balance.GOLEM_REACH * Balance.GOLEM_BODY_LIMB_FACTOR_AT_ANCHOR * g.body_anchor_ratio(),
		"the golem's share of the body (%.1f m)" % g.reach())
	check(g.trample_damage() == int(round(Balance.GOLEM_HEIGHT * cf / Balance.GOLEM_TRAMPLE_HEIGHT_PER_DAMAGE)) and g.trample_damage() == 9,
		"trample damage from the attack size (%d)" % g.trample_damage())
	check_near(g.trample_radius(), Balance.GOLEM_BODY_HALF_WIDTH * 33.0 / Balance.GOLEM_HEIGHT,
		"the body itself is 33 m")
	_free_world(w)


func test_from_stage_four_collision_levelling_and_air_strike() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	_to_stage(g, 3)
	check(not g.flattens() and not g.can_strike_air()
		and not g.tramples_structures(), "stage 3: none of it")
	check(g.tramples() and g.ignores_unit_collision(),
		"but he tramples and walks through units from stage 1 (user spec 2026-11-23 / 2026-12-12)")
	_to_stage(g, 4)
	check(g.tramples() and g.ignores_unit_collision() and g.can_strike_air(),
		"stage 4: walks through units, tramples, strikes airships")
	check(not g.flattens(), "but he levels the ground only from 30 m on (2026-11-18)")
	_to_stage(g, 7)
	check(g.height_m() < Balance.GENESIS_GOLEM_STRAIGHT_HEIGHT and not g.walks_straight(),
		"stage 7 (%.1f m): no straight lines yet" % g.height_m())
	_to_stage(g, 8)
	check(g.flattens(), "stage 8, 33 m: he levels")
	check(g.walks_straight(), "from 30 m he walks straight lines (user spec 2026-12-07)")
	check(not g.is_giant(), "but not the rest of the giant's package")
	check(not g.is_full_size(), "not hardened at 33 m")
	_free_world(w)


func test_hardened_from_one_hundred_metres() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	_to_stage(g, 8)
	g.grow_by_wood(15.0 * 100.0)   # 100 s of eating: 33 m x 1,01^100 = 89 m
	check(g.height_m() > 80.0 and g.height_m() < 99.0, "(%.1f m)" % g.height_m())
	check(not g.is_full_size(), "below 100 m: not hardened")
	g.grow_by_wood(100000.0)
	check_near(g.height_m(), 100.0, "100 m")
	check(g.is_full_size(), "hardened at 100 m (user spec 2026-11-22)")
	check(is_equal_approx(g.burn_damage_per_second(), Balance.GOLEM_BURN_DPS), "fire 5/s")
	check(g.lightning_damage(Balance.LIGHTNING_UNIT_DAMAGE) == Balance.LIGHTNING_UNIT_DAMAGE, "plain lightning")
	check(g.siege_shock_damage(Balance.SIEGE_SHOT_SHOCK_DAMAGE, 0.0) <= Balance.GOLEM_SIEGE_DAMAGE_FULL_SIZE,
		"the catapult capped")
	var grown: float = g.wood_growth_m
	check(g.max_health == g.max_health_cap() and g.max_health_cap() == 1320 + int(floor(20.0 * grown + 0.000001)),
		"no golem full-size health bonus (%d)" % g.max_health)
	check_near(g.regen_per_second(), 22.0 + 1.0 * grown, "no golem full-size regen bonus")
	_free_world(w)


# --- Holz ------------------------------------------------------------------------------

func test_harvest_yield_is_half_as_much_again_rounded_down() -> void:
	check(GenesisGolem.harvest_yield(4) == 6, "4 -> 6")
	check(GenesisGolem.harvest_yield(3) == 4, "3 -> 4")
	check(GenesisGolem.harvest_yield(1) == 1, "1 -> 1")
	check(GenesisGolem.harvest_yield(0) == 0, "a sapling -> 0")


func test_right_click_on_a_tree_fells_it_with_one_blow() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40.5, 5, 40.5))
	var tree: TreeResource = w.tm.spawn_tree(Vector2i(50, 40), TreeResource.MAX_STAGE)
	var yield_wood: int = tree.wood_yield()
	check(w.commands.order_chop([g] as Array[Unit], tree) == 1, "the order is taken")
	for i in range(200):
		_tick_world(w)
		if not is_instance_valid(tree) or tree.felled_flag:
			break
	check(not is_instance_valid(tree) or tree.felled_flag, "the tree is down")
	check(g.trees_felled == 1, "one tree felled")
	check(g.total_wood() == GenesisGolem.harvest_yield(yield_wood),
		"he holds its wood plus half (%d)" % g.total_wood())
	check(not g.is_harvesting(), "and the order is done")
	_free_world(w)


func test_area_order_fells_every_tree_in_it() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40.5, 5, 40.5))
	for x in [46, 49, 52]:
		w.tm.spawn_tree(Vector2i(x, 46), TreeResource.MAX_STAGE)
	var outside: TreeResource = w.tm.spawn_tree(Vector2i(70, 70), TreeResource.MAX_STAGE)
	check(w.commands.order_chop_area([g] as Array[Unit], Rect2(44, 44, 12, 6)) == 1,
		"the Genesis golem takes the B order")
	for i in range(600):
		_tick_world(w)
		if not g.is_harvesting():
			break
	check(g.trees_felled == 3, "all three felled (%d)" % g.trees_felled)
	check(is_instance_valid(outside) and not outside.felled_flag, "the tree outside stands")
	check(g.total_wood() == 3 * GenesisGolem.harvest_yield(4), "18 wood")
	_free_world(w)


func test_area_order_fells_a_cluster_with_one_ground_blow() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40.5, 5, 46.5))
	# A 3 x 3 block (2026-11-18: with a lane for each leg the kick fells small clusters itself).
	for x in range(46, 49):
		for z in range(46, 49):
			w.tm.spawn_tree(Vector2i(x, z), TreeResource.MAX_STAGE)
	check(w.commands.order_chop_area([g] as Array[Unit], Rect2(44, 44, 8, 6)) == 1, "the B order is taken")
	var most_at_once: int = 0
	var crouched: bool = false
	var kinds: Dictionary = {}
	for i in range(900):
		var before: int = g.trees_felled
		_tick_world(w)
		most_at_once = maxi(most_at_once, g.trees_felled - before)
		crouched = crouched or g.stance == Golem.STANCE_CROUCH
		if g._pending_attack != &"":
			kinds[g._pending_attack] = true
		if not g.is_harvesting():
			break
	check(g.trees_felled == 9, "all nine felled (%d)" % g.trees_felled)
	check(most_at_once >= 2, "several trees fall with one blow (%d at once)" % most_at_once)
	check(crouched and (kinds.has(Golem.ATTACK_SLAM) or kinds.has(Golem.ATTACK_DRUM)),
		"he bends down for a ground blow (%s)" % str(kinds.keys()))
	check(g.total_wood() == 9 * GenesisGolem.harvest_yield(4), "54 wood")
	_free_world(w)


func test_a_single_tree_order_keeps_the_plain_blow() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40.5, 5, 46.5))
	var tree: TreeResource = w.tm.spawn_tree(Vector2i(46, 46), TreeResource.MAX_STAGE)
	var beside: TreeResource = w.tm.spawn_tree(Vector2i(47, 46), TreeResource.MAX_STAGE)
	check(w.commands.order_chop([g] as Array[Unit], tree) == 1, "the order is taken")
	var crouched: bool = false
	for i in range(400):
		_tick_world(w)
		crouched = crouched or g.stance == Golem.STANCE_CROUCH
		if not g.is_harvesting():
			break
	check(g.trees_felled == 1 and not crouched, "one tree, with a kick from the stand")
	check(is_instance_valid(beside) and not beside.felled_flag, "the tree beside it stands")
	_free_world(w)


func test_his_aggro_radius_is_half_the_other_golems() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	check_near(g.aggro_radius(), 0.5 * Golem.AGGRO_RADIUS * g.size_factor(), "half at the start (%.2f m)" % g.aggro_radius())
	_to_stage(g, 9)
	check_near(g.aggro_radius(), 0.5 * minf(Golem.AGGRO_RADIUS * g.size_factor(), Balance.GOLEM_AGGRO_MAX),
		"and at 41 m (%.2f m)" % g.aggro_radius())
	_free_world(w)


func test_a_building_he_brings_down_gives_half_its_cost_in_wood() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(52, 52), 0, true)
	var cost: int = hut.wood_cost
	check(GenesisGolem.building_wood(hut) == cost / 2, "half the cost, rounded down (%d of %d)" % [cost / 2, cost])
	g._strike_building(hut, Golem._stage_hp(hut))
	check(g.total_wood() == 0, "a blow that leaves it standing brings nothing")
	for i in range(6):
		if is_instance_valid(hut) and hut.health > 0:
			g._strike_building(hut, Golem._stage_hp(hut))
	check(not is_instance_valid(hut) or hut.health <= 0, "the hut is down")
	check(g.total_wood() == cost / 2, "and half its cost is his (%d)" % g.total_wood())
	check(g._wood_idle == 0.0, "new wood restarts the idle clock")
	_free_world(w)


## User spec 2026-12-07: a vehicle he wrecks gives him half its wood cost, rounded down.
func test_a_vehicle_he_wrecks_gives_half_its_wood_cost() -> void:
	var w: Dictionary = _make_world()
	var cat: CrewedVehicle = w.um.spawn_unit(load("res://scenes/units/siege_engine.tscn"), 1,
		Vector3(54, 5, 50)) as CrewedVehicle
	var ram: CrewedVehicle = w.um.spawn_unit(load("res://scenes/units/fire_ram.tscn"), 1,
		Vector3(50, 5, 54)) as CrewedVehicle
	var ship: Airship = w.um.spawn_unit(load("res://scenes/units/airship.tscn"), 1,
		Vector3(46, 5, 50)) as Airship
	var own_cat: CrewedVehicle = w.um.spawn_unit(load("res://scenes/units/siege_engine.tscn"), 0,
		Vector3(50, 5, 46)) as CrewedVehicle
	check(cat.build_wood() == Balance.WORKSHOP_CATAPULT_WOOD and ram.build_wood() == Balance.FIRERAM_WOOD
		and ship.build_wood() == Balance.WHARF_AIRSHIP_WOOD, "every vehicle knows its wood cost")
	check(GenesisGolem.vehicle_wood(5) == 2 and GenesisGolem.vehicle_wood(3) == 1
		and GenesisGolem.vehicle_wood(7) == 3, "half, rounded down: 5 -> 2, 3 -> 1, 7 -> 3")
	# A crew for the ship: an empty one is nobody's target.
	var b: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(47, 5, 50))
	b.order_crew(ship)
	var ticks: int = 0
	while not b.siege_boarded and ticks < 300:
		_tick_world(w)
		ticks += 1
	check(ship.auto_attackable(), "(the airship is manned)")
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	_to_stage(g, 8)
	g._crush_vehicle(cat)
	var want: int = GenesisGolem.vehicle_wood(Balance.WORKSHOP_CATAPULT_WOOD)
	check(g.total_wood() == want, "the wrecked catapult brings %d (has %d)" % [want, g.total_wood()])
	g._crush_vehicle(ram)
	check(ram.state != Unit.State.DEAD and g.total_wood() == want,
		"a hit the fire ram survives brings nothing")
	while is_instance_valid(ram) and ram.state != Unit.State.DEAD:
		g._crush_vehicle(ram)
	want += GenesisGolem.vehicle_wood(Balance.FIRERAM_WOOD)
	check(g.total_wood() == want, "the burnt-down fire ram brings %d more" % GenesisGolem.vehicle_wood(Balance.FIRERAM_WOOD))
	ship.position = Vector3(g.position.x + 1.0, ship.position.y, g.position.z)
	for i in range(Balance.AIRSHIP_HULL_HITS):
		check(g._land_swat(ship), "the air strike %d lands" % (i + 1))
	check(not is_instance_valid(ship) or ship.state == Unit.State.DEAD, "the airship is down")
	want += GenesisGolem.vehicle_wood(Balance.WHARF_AIRSHIP_WOOD)
	check(g.total_wood() == want, "the airship brings %d more (has %d of %d)"
		% [GenesisGolem.vehicle_wood(Balance.WHARF_AIRSHIP_WOOD), g.total_wood(), want])
	g._crush_vehicle(own_cat)
	check(g.total_wood() == want, "an own vehicle brings nothing")
	_free_world(w)


func test_a_move_order_ends_the_harvest() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40.5, 5, 40.5))
	var tree: TreeResource = w.tm.spawn_tree(Vector2i(60, 40), TreeResource.MAX_STAGE)
	g.order_harvest_tree(tree)
	_tick_world(w)
	g.order_move(Vector3(30, 5, 30))
	check(not g.is_harvesting(), "a move order from outside ends it")
	_free_world(w)


func test_braves_take_his_wood_like_from_a_pile() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	g.add_wood(12)
	check(g.total_wood() == 12, "12 wood")
	var pile: WoodPile = g._wood_pile
	check(pile != null and w.wpm.piles.has(pile), "a pile lies at his feet")
	check(pile != null and not pile.visible, "but it is not shown: his wood is a number only")
	if pile != null:
		check(pile.amount == WoodPile.MAX_AMOUNT and g.wood == 12 - WoodPile.MAX_AMOUNT,
			"the pile is full, the rest he carries")
		check(g._flat_dist(pile.position, g.position) > g.trample_radius(),
			"in front of his body, not under it")
		g._wood_idle = 20.0
		check(w.wpm.take_from_pile(pile, 3) == 3, "a brave takes three")
		g._tick_wood_store()
		check(g._wood_idle == 0.0, "taking resets the idle clock")
		check(g.total_wood() == 9, "9 left")
		check(g._wood_pile.amount == WoodPile.MAX_AMOUNT, "the pile is topped up again")
	_free_world(w)


func test_unused_wood_is_eaten_after_thirty_seconds_for_growth() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	_to_stage(g, 8)
	g.add_wood(150)
	for i in range(int(29.5 / TICK)):
		g._tick_wood_growth(TICK)
	check(g.total_wood() == 150 and g.wood_growth_m == 0.0, "nothing eaten for 30 s")
	for i in range(int(10.5 / TICK)):
		g._tick_wood_growth(TICK)
	check(g.total_wood() == 0, "then 15 a second: all 150 in 10 s (%d left)" % g.total_wood())
	var want: float = 33.0 * pow(1.01, 10.0)
	check_near(g.height_m(), want, "1 %% a second (user spec 2026-11-18, before 2 %%): %.2f m" % want, 0.05)
	var grown: float = g.wood_growth_m
	check(g.max_health == 1320 + int(floor(20.0 * grown + 0.000001)), "+20 health a metre (%d)" % g.max_health)
	check_near(g.regen_per_second(), 22.0 + 1.0 * grown, "+1 regen a metre (user spec 2026-11-22)")
	_free_world(w)


func test_wood_growth_ends_at_one_hundred_metres() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	_to_stage(g, 8)
	g.grow_by_wood(100000.0)
	check_near(g.height_m(), 100.0, "100 m at most")
	g.credit_brave(1.0)
	check_near(g.height_m(), 100.0, "and stays there")
	_free_world(w)


func test_from_stage_seven_trampling_fells_trees() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50.5, 5, 50.5))
	_to_stage(g, 6)
	var tree: TreeResource = w.tm.spawn_tree(Vector2i(51, 50), TreeResource.MAX_STAGE)
	g._tick_trample_wood(TICK, g.position - Vector3(0.3, 0, 0))
	check(is_instance_valid(tree) and not tree.felled_flag, "stage 6: the tree stands")
	_to_stage(g, 7)
	g._trample_wood_timer = 0.0
	g._tick_trample_wood(TICK, g.position - Vector3(0.3, 0, 0))
	check(not is_instance_valid(tree) or tree.felled_flag, "stage 7: trampled down")
	check(g.total_wood() == GenesisGolem.harvest_yield(4), "and its wood is his (%d)" % g.total_wood())
	_free_world(w)


func test_status_text_names_him_his_stage_and_wood() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	g.add_wood(7)
	var text: String = g.status_text()
	check(text.contains("Genesisgolem") and text.contains("Stufe 0/8")
		and text.contains("noch 10 Braves") and text.contains("Holz: 7")
		and text.contains("Ziele: %d" % g.max_targets()), text)
	check(text.contains("Heilung: 6.0 LP/s") and text.contains("Tempo: %.1f m/s" % g.current_speed())
		and text.contains("Größe: 5.0 m") and text.contains("Leben: 1000/1000"), "the golems' common lines: %s" % text)
	_free_world(w)


func test_a_real_brave_fetches_wood_from_him() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50.5, 5, 50.5))
	g.add_wood(12)
	var brave: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, Vector3(56.5, 5, 50.5)) as Brave
	check(w.commands.order_pickup([brave] as Array[Unit], g._wood_pile) == 1, "the brave takes the job")
	for i in range(150):
		_tick_world(w)
		if brave.carried_wood > 0:
			break
	check(brave.carried_wood > 0, "the brave carries wood from him (%d)" % brave.carried_wood)
	check(g.total_wood() == 12 - brave.carried_wood, "taken from his store (%d left)" % g.total_wood())
	_free_world(w)


## Holz abliefern (Nutzervorgabe 2026-11-23): er traegt sein Holz zu einer Baustelle, legt vor ihrer Tuer ab,
## was ihr fehlt, und behaelt den Rest. Ohne Holz oder ohne Bedarf nimmt er den Auftrag nicht an.
func test_he_carries_his_wood_to_a_site_that_needs_it() -> void:
	var w: Dictionary = _make_world()
	var site: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(80, 50), 0, false)
	check(site != null and site.wood_needed_total() > 0, "(a hut site that lacks wood)")
	var need: int = site.wood_needed_total()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40, 5, 52))
	check(not g.order_deliver_wood(site), "without wood: no delivery")
	g.add_wood(need + 6)
	check(g.order_deliver_wood(site), "with wood: he sets off")
	var ticks: int = 0
	while g.deliver_target != null and ticks < 1200:
		_tick_world(w)
		ticks += 1
	var door: Vector3 = site.delivery_point()
	var there: int = site.wood_delivered + w.wpm.wood_in_radius(door, Building.ABSORB_RADIUS)
	check(g.deliver_target == null and there >= need,
		"he put down at the door what it lacked (%d of %d, after %.0f s)" % [there, need, float(ticks) * TICK])
	check(g.total_wood() == 6, "and keeps the rest (%d)" % g.total_wood())
	check(not g.order_deliver_wood(null), "no building: nothing")
	_free_world(w)


## Trampeln (Nutzervorgabe 2026-11-23): er trampelt ab Stufe 1 und ab 30 m (Stufe 8) auch Gebaeude
## (halber Trampelschaden in Lebenspunkten) und Bodenfahrzeuge (ein Zerstoerungstreffer) — wie der Gigant.
func test_he_tramples_from_stage_one_and_buildings_and_vehicles_from_thirty_metres() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	check(not g.tramples(), "fresh (stage 0): no trampling yet")
	_to_stage(g, 1)
	check(g.tramples() and not g.tramples_structures() and g.ignores_unit_collision(),
		"stage 1: he tramples units and walks through them, not yet buildings or vehicles (2026-12-12)")
	_to_stage(g, 7)
	check(not g.tramples_structures(), "stage 7 (%.1f m): not yet" % g.height_m())
	_to_stage(g, 8)
	check(g.tramples_structures() and g.height_m() >= 30.0, "stage 8 (%.0f m): buildings and vehicles too" % g.height_m())
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(48, 48), 0, true)
	var cat: Unit = w.um.spawn_unit(load("res://scenes/units/siege_engine.tscn"), 1, Vector3(50.2, 5, 50.6))
	check(hut != null and cat != null, "(an enemy hut and an enemy catapult under him)")
	var hp: int = hut.health
	g._tick_pos = g.position
	g.position += Vector3(0.3, 0, 0)
	g._tick_trample(TICK)
	check(hut.health == hp - Golem.building_damage_for(g.trample_damage()),
		"the hut loses half his trample damage (%d)" % (hp - hut.health))
	check(not is_instance_valid(cat) or cat.state == Unit.State.DEAD or cat.doomed, "the catapult is wrecked")
	_free_world(w)

# --- Felling is a worker job; afterwards he walks home (user spec 2026-11-26) ---------

func test_enemies_nearby_do_not_break_off_the_felling() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40.5, 5, 40.5))
	for x in [46, 49, 52]:
		w.tm.spawn_tree(Vector2i(x, 46), TreeResource.MAX_STAGE)
	# Enemy warriors right next to the grove, well inside his aggro radius.
	var foes: Array[Unit] = []
	for i in range(3):
		foes.append(w.um.spawn_unit(WARRIOR_SCENE, 1, Vector3(48.5 + i, 5, 50.5)))
	check(w.commands.order_chop_area([g] as Array[Unit], Rect2(44, 44, 12, 6)) == 1,
		"the B order is taken")
	var fought: bool = false
	for i in range(600):
		_tick_world(w)
		if g.state == Unit.State.ATTACK:
			fought = true
		if not g.is_harvesting():
			break
	check(not fought, "he never turned on the enemies while felling")
	check(g.trees_felled == 3, "and felled the whole grove (%d)" % g.trees_felled)
	_free_world(w)


func test_attacked_while_felling_he_keeps_felling() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40.5, 5, 40.5))
	# Two trees in reach: he stands (IDLE) and fells — the state in which a hit used
	# to be answered at once.
	w.tm.spawn_tree(Vector2i(42, 40), TreeResource.MAX_STAGE)
	w.tm.spawn_tree(Vector2i(42, 41), TreeResource.MAX_STAGE)
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 1, Vector3(39.5, 5, 39.5))
	w.commands.order_chop_area([g] as Array[Unit], Rect2(41, 39, 3, 3))
	for i in range(30):
		_tick_world(w)
		if g.state == Unit.State.IDLE and g.is_harvesting():
			break
	check(g.state == Unit.State.IDLE and g.is_harvesting(), "the setup: he stands felling")
	g._maybe_retaliate(foe)
	check(g.state != Unit.State.ATTACK and g.is_harvesting(), "a hit is not answered")
	_free_world(w)


## Nutzervorgabe 2026-12-12: untaetig wehrt sie sich, wenn moeglich, auch gegen einen Gegner weit
## ausserhalb ihrer (halben) Aggroreichweite.
func test_a_hit_from_beyond_his_aggro_radius_is_answered() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40.5, 5, 40.5))
	var fw: Unit = w.um.spawn_unit(FIREWARRIOR_SCENE, 1, Vector3(50.5, 5, 40.5))
	check(g.position.distance_to(fw.position) > 2.0 * g.aggro_radius(), "the shooter stands far out")
	fw.order_attack(g)
	var hp: int = g.health
	for i in range(200):
		_tick_world(w)
		if g.health < hp:
			break
	check(g.health < hp, "the setup: he is hit")
	check(g.state == Unit.State.ATTACK and g.attack_target == fw, "and turns on the shooter")
	_free_world(w)


## Spawns `scene` units of `tribe_id` beside `vehicle` and boards them (ticks until aboard).
func _crew_up(w: Dictionary, vehicle, scene: PackedScene, tribe_id: int, count: int) -> Array[Unit]:
	var out: Array[Unit] = []
	for i in range(count):
		var u: Unit = w.um.spawn_unit(scene, tribe_id,
			Vector3(vehicle.position.x - 1.0, 5.0, vehicle.position.z + float(i)))
		u.order_crew(vehicle)
		out.append(u)
	for t in range(300):
		var all_in: bool = true
		for u in out:
			all_in = all_in and u.siege_boarded
		if all_in:
			break
		_tick_world(w)
	return out


## Nutzervorgabe 2026-12-12 (Anlass: er stand da und wurde von Katapulten weit ausserhalb seiner
## Aggroreichweite beschossen): untaetig getroffen geht er auf die Besatzung des Katapults los.
func test_idle_hit_by_a_catapult_he_goes_for_its_crew() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40.5, 5, 40.5))
	var engine: Unit = w.um.spawn_unit(SIEGE_SCENE, 1, Vector3(54.5, 5, 40.5))
	var crew: Array[Unit] = _crew_up(w, engine, BRAVE_SCENE, 1, 2)
	check(crew[0].siege_boarded and crew[1].siege_boarded, "the setup: a crewed catapult")
	check(g.state == Unit.State.IDLE, "the setup: he stands idle")
	g._maybe_retaliate(engine)
	check(g.state == Unit.State.ATTACK and crew.has(g.attack_target), "he turns on the crew")
	_free_world(w)


## Ebenso gegen ein Luftschiff, von dessen Deck auf ihn geschossen wird — sobald er
## Luftschiffe schlagen kann (Stufe 4); vorher bleibt er stehen.
func test_idle_hit_from_an_airship_he_goes_for_it_once_he_can() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(40.5, 5, 40.5))
	var ship: Airship = w.um.spawn_unit(AIRSHIP_SCENE, 1, Vector3(52.5, 5, 40.5)) as Airship
	var fw: Unit = _crew_up(w, ship, FIREWARRIOR_SCENE, 1, 1)[0]
	check(fw.siege_boarded and fw.rides_airborne(), "the setup: a firewarrior on deck")
	g._maybe_retaliate(fw)
	check(g.state == Unit.State.IDLE and g._ordered_ship == null, "too small: he cannot reach it")
	_to_stage(g, Balance.GENESIS_GOLEM_GIANT_STAGE)
	check(g.can_strike_air(), "the setup: stage %d strikes the air" % Balance.GENESIS_GOLEM_GIANT_STAGE)
	g._maybe_retaliate(fw)
	check(g._ordered_ship == ship, "now he goes for the airship")
	_free_world(w)


func test_after_felling_he_walks_back_to_the_settlement() -> void:
	var w: Dictionary = _make_world()
	var hut: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(20, 20), 0, true)
	check(hut != null and w.t0.buildings.has(hut), "the setup: a hut of his tribe")
	var g: GenesisGolem = _genesis(w, 0, Vector3(60.5, 5, 60.5))
	for x in [66, 69]:
		w.tm.spawn_tree(Vector2i(x, 66), TreeResource.MAX_STAGE)
	w.commands.order_chop_area([g] as Array[Unit], Rect2(64, 64, 8, 6))
	var done: bool = false
	for i in range(800):
		_tick_world(w)
		if not g.is_harvesting():
			done = true
			break
	check(done and g.trees_felled == 2, "the grove is felled")
	check(g.state == Unit.State.MOVE, "and he sets off home at once")
	var home: Vector3 = hut.delivery_point()
	for i in range(1500):
		_tick_world(w)
		if g.state == Unit.State.IDLE:
			break
	check(g._flat_dist(g.position, home) <= g.trample_radius() + Balance.GENESIS_GOLEM_HOME_RADIUS + 2.0,
		"he ends up back at the hut (%.1f m from its door)" % g._flat_dist(g.position, home))
	_free_world(w)


func test_no_walk_home_when_shift_orders_wait() -> void:
	var w: Dictionary = _make_world()
	w.bm.place(HUT_SCENE, w.t0, Vector2i(20, 20), 0, true)
	var g: GenesisGolem = _genesis(w, 0, Vector3(60.5, 5, 60.5))
	var tree: TreeResource = w.tm.spawn_tree(Vector2i(66, 60), TreeResource.MAX_STAGE)
	var other: TreeResource = w.tm.spawn_tree(Vector2i(70, 66), TreeResource.MAX_STAGE)
	var trees: Array = [tree, other]
	g.queue_order((func(u: Unit) -> void: w.commands.order_chop([u] as Array[Unit], trees[0])).bind(g))
	g.queue_order((func(u: Unit) -> void: w.commands.order_chop([u] as Array[Unit], trees[1])).bind(g))
	check(g.order_queue.size() == 1, "the second tree waits in the queue")
	var other_ref: WeakRef = weakref(other)
	for i in range(800):
		_tick_world(w)
		if other_ref.get_ref() == null or other_ref.get_ref().felled_flag:
			break
	check(g.trees_felled == 2, "both trees are felled one after the other (%d)" % g.trees_felled)
	_free_world(w)


## Nutzervorgabe 2026-12-12: alle Golemins marschieren ab Stufe 1 durch Einheiten (vorher die
## Genesisgolemin erst ab Stufe 4) — der Schalter steht auch im Einheitenmanager.
func test_from_stage_one_he_walks_through_units() -> void:
	var w: Dictionary = _make_world()
	var g: GenesisGolem = _genesis(w, 0, Vector3(50, 5, 50))
	check(not g.ignores_unit_collision()
		and w.um.soa_flags[g._idx] & UnitManager.FLAG_NO_COLLISION == 0,
		"stage 0 still collides")
	_to_stage(g, Balance.GOLEM_TRAMPLE_STAGE)
	check(g.ignores_unit_collision() and g.tramples()
		and w.um.soa_flags[g._idx] & UnitManager.FLAG_NO_COLLISION != 0,
		"stage 1 walks through units and tramples (flag mirrored to the manager)")
	_free_world(w)
