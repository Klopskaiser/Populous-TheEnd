extends TestBase

## Zauber 14 "Dämonengolem beschwören" (Nutzervorgabe 2026-11-16): der zweite
## Golem. Diese Datei nagelt die Vorgabe fest (Werte in Balance.DEMON_GOLEM_*):
## (seit 2026-11-18: mit der ersten Wachstumsstufe beschworen, 5 m und 520 LP; die Stufen zaehlen ab 2 m)
## 2 m gross und 500 LP beim Erscheinen, keine Stufen, keine Lebenszeit; je
## Wachstumsstufe +1 m, +5 LP, +0,15 LP/s, +1 Ziel und Schaden (Handschlag +0,75,
## Tritt +0,8, Trommeln +1,2) auf den halben Startschaden des Golems; die Stufe kostet
## 4 Kills und alle 10 Stufen einen mehr; bei 150 m zerfaellt er. Alle Angriffe
## 15 % schneller als beim Golem gleicher Groesse. Ab 20 m Luftschiffe, ab 30 m das
## Riesenpaket. Nie gehaertet. Kill: 10 LP sofort und 15 ueber 5 s, stapelbar.
## Der Zauber steht nur im Satz des menschlichen Spielers.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const GOLEM_SCENE: PackedScene = preload("res://scenes/units/golem.tscn")
const DEMON_SCENE: PackedScene = preload("res://scenes/units/demon_golem.tscn")

const TICK: float = 0.1


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world(height: float = 5.0) -> Dictionary:
	var td: TerrainData = _flat_terrain(height)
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


func _demon(w: Dictionary, tribe_id: int, at: Vector3) -> DemonGolem:
	return w.um.spawn_unit(DEMON_SCENE, tribe_id, at) as DemonGolem


## Lets him grow to `metres` (credits kills until he is that tall).
func _grow_to(d: DemonGolem, metres: float) -> void:
	while d.height_m() < metres - 0.001 and d.state != Unit.State.DEAD:
		d._credit_kill()


# --- Zauber ---------------------------------------------------------------------------

func test_spell_is_the_players_alone_and_costs_what_the_golem_costs() -> void:
	var w: Dictionary = _make_world()
	var spell: Spell = w.t0.get_spell(&"demon_golem")
	check(spell != null and spell is DemonGolemSpell, "the player's set carries the demon golem")
	check(w.t1.get_spell(&"demon_golem") == null, "the default set (the tests' base) does not")
	var golem: Spell = w.t0.get_spell(&"golem")
	check(is_equal_approx(spell.charge_cost, 600.0) and is_equal_approx(golem.charge_cost, 800.0)
		and spell.max_charges == golem.max_charges
		and is_equal_approx(spell.cast_range, golem.cast_range),
		"600 against the golem's 800 (2026-12-11 back from 650 / 850); same charges and range")
	check(Spell.create_default_set().size() + 6 == Spell.create_player_set().size(),
		"the full set (every tribe in the game, the AI too since 2026-11-21) is the default set plus the demon and the Genesis golem, tree growth (2026-12-06), the angel golem (2026-12-19), Göttervision and Stampede (2026-12-22)")
	spell.charges = 1
	check(spell.cast(w.t0, Vector3(50, 5, 50), w.ctx), "the cast succeeds")
	check(spell.charges == 0, "one charge spent")
	var found: DemonGolem = null
	for u in w.um.units:
		if u is DemonGolem:
			found = u
	check(found != null and found.tribe_id == 0, "a demon golem of the caster appeared")
	if found != null:
		check(found is Golem and found.unit_kind() == &"golem", "he IS a golem (rules, sidebar row)")
		check(found.display_name() == "Dämonengolemin", "with his own name")
		check(found.terrain_ctx == w.ctx, "and got the spell context (levelling the ground later)")
		check(found.health == 520 and found.max_health == 520, "520 LP (500 + his first step's 20)")
		check_near(found.height_m(), 5.0, "5 m tall (user spec 2026-11-18: summoned with his first step)")
		check(found.growth_steps == 1, "growth step 1")
	_free_world(w)


func test_lone_demon_golem_is_no_follower() -> void:
	var w: Dictionary = _make_world()
	_demon(w, 1, Vector3(50, 5, 50))
	check(GameStateScript.is_tribe_defeated(w.t1), "a tribe with nothing but a demon golem is out")
	_free_world(w)


# --- Wachstum -------------------------------------------------------------------------

## Nutzervorgabe 2026-11-18: alle 2 Stufen 2 Kills mehr bis zur Stufe ueber 60 m (20., 62 m),
## danach alle 2 Stufen 2 weniger.
func test_growth_step_costs_four_kills_two_more_every_two_steps_then_fewer_past_sixty_metres() -> void:
	check(DemonGolem.slow_step() == 20 and is_equal_approx(DemonGolem.height_for_steps(20), 62.0),
		"the 20th step takes him past 60 m (62 m)")
	# Summoned with step 1 (user spec 2026-11-18): the thresholds moved on by one step.
	check(DemonGolem.kills_for_step(2) == 4 and DemonGolem.kills_for_step(3) == 4,
		"steps 2-3 (the first two after the summoning) cost 4 kills each")
	check(DemonGolem.kills_for_step(4) == 6 and DemonGolem.kills_for_step(5) == 6,
		"steps 4-5 cost 6")
	check(DemonGolem.kills_for_step(6) == 8 and DemonGolem.kills_for_step(20) == 22
		and DemonGolem.kills_for_step(21) == 22, "6-7 cost 8 ... 20-21 cost 22")
	check(DemonGolem.kills_for_step(22) == 20 and DemonGolem.kills_for_step(23) == 20
		and DemonGolem.kills_for_step(24) == 18, "then 22-23 cost 20, 24-25 cost 18")
	check(DemonGolem.kills_for_step(40) == 2, "... 40 costs 2")
	check(DemonGolem.kills_for_steps(1) == 0 and DemonGolem.kills_for_steps(3) == 8
		and DemonGolem.kills_for_steps(5) == 20 and DemonGolem.kills_for_steps(11) == 80
		and DemonGolem.kills_for_steps(21) == 260,
		"summed from his first step: 8 after two more, 20 after four, 80 to 32 m, 260 to 62 m")
	check(DemonGolem.steps_for_kills(0) == 1 and DemonGolem.steps_for_kills(3) == 1
		and DemonGolem.steps_for_kills(4) == 2 and DemonGolem.steps_for_kills(8) == 3
		and DemonGolem.steps_for_kills(79) == 10 and DemonGolem.steps_for_kills(80) == 11,
		"the step count follows the kills")
	check(DemonGolem.max_steps() == 40 and DemonGolem.kills_for_steps(39) == 476
		and DemonGolem.kills_for_steps(40) == 478, "119 m after 476 kills, 120 m after 478")


func test_every_step_adds_three_metres_fifteen_health_and_forty_five_hundredths_regen() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	check(d.level == 0 and d.growth_steps == 1, "no levels; summoned with growth step 1")
	check(d.max_health == 520 and d.health == 520, "520 LP")
	check_near(d.regen_per_second(), 6.5, "the golems' base 6 and his first step's 0,5 health per second")
	for i in range(3):
		d._credit_kill()
	check(d.growth_steps == 1 and is_equal_approx(d.height_m(), 5.0), "three kills: still 5 m")
	d._credit_kill()
	check(d.growth_steps == 2, "the fourth kill is a growth step")
	check_near(d.height_m(), 8.0, "exactly three metres taller (no percentage)")
	check(d.max_health == 540, "+20 health limit (user spec 2026-11-18)")
	check_near(d.regen_per_second(), 7.0, "+0,5 health per second")
	check(d.level == 0, "and still no level")
	check(d.is_stretching() or d._stretch_queued, "he stretches when he grows")
	_grow_to(d, 25.0)
	check(d.growth_steps == 8 and is_equal_approx(d.height_m(), 26.0) and d.max_health == 500 + 20 * 8,
		"26 m: step 8, 660 LP")
	check_near(d.regen_per_second(), 10.0, "6 + 4 health per second")
	check(d.kills == DemonGolem.kills_for_steps(8) and d.kills == 46, "after exactly the kills the table gives (46)")
	_free_world(w)


func test_he_falls_apart_at_one_hundred_and_twenty_metres() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	_grow_to(d, 119.0)
	check(d.state != Unit.State.DEAD and is_equal_approx(d.height_m(), 119.0), "119 m (step 39): alive")
	_grow_to(d, 120.0)
	check(d.state == Unit.State.DEAD, "reaching 120 m he falls apart")
	check(d.kills == 478, "after 478 kills (480 before he was summoned with his first step)")
	_free_world(w)


func test_no_lifetime() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	check(not d.has_lifetime(), "the lifetime does not run")
	for i in range(int(400.0 / TICK)):
		d.tick(TICK)
	check(d.state != Unit.State.DEAD, "still standing after 400 s (a golem lasts 180)")
	_free_world(w)


# --- Schaden, Ziele ---------------------------------------------------------------------

func test_damage_starts_at_half_the_golems_and_grows_per_step() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	# The base (2 m) is half the golem's plus the start bonus; he is summoned one step on.
	check_near(d.damage_exact(Golem.ATTACK_SLAM), 15.5 + 2.25, "slam 15,5 (half of 25, +3) + his first step")
	check_near(d.damage_exact(Golem.ATTACK_KICK), 24.5 + 2.4, "kick 24,5 (half of 45, +2) + his first step")
	check_near(d.damage_exact(Golem.ATTACK_DRUM), 24.0 + 3.6, "drum 24 (half of 42, +3) + his first step")
	check(d.attack_damage(Golem.ATTACK_SLAM) == 18 and d.attack_damage(Golem.ATTACK_KICK) == 27
		and d.attack_damage(Golem.ATTACK_DRUM) == 28, "rounded when it lands: 18 / 27 / 28")
	check(d.level_damage_bonus(&"slam") == 0 and d.level_damage_bonus(&"drum") == 0, "no level bonus")
	_grow_to(d, 32.0)   # ten growth steps
	check(d.growth_steps == 10, "32 m: ten steps")
	check_near(d.damage_exact(Golem.ATTACK_SLAM), 15.5 + 2.25 * 10, "slam +2,25 a step")
	check_near(d.damage_exact(Golem.ATTACK_KICK), 24.5 + 2.4 * 10, "kick +2,4 a step")
	check_near(d.damage_exact(Golem.ATTACK_DRUM), 24.0 + 3.6 * 10, "drum +3,6 a step for all three hits")
	check(d.attack_damage(Golem.ATTACK_SLAM) == 38 and d.attack_damage(Golem.ATTACK_KICK) == 49
		and d.attack_damage(Golem.ATTACK_DRUM) == 60, "38 / 49 / 60")
	var sum: int = 0
	for hit in range(Golem.DRUM_HITS.size()):
		sum += d.drum_hit_damage(hit)
	check(sum == d.attack_damage(Golem.ATTACK_DRUM), "the three hits add up to the drum's damage")
	check(d.drum_hit_damage(0) == 20 and d.drum_hit_damage(2) == 20, "20 / 20 / 20")
	# With +1,2 the drum stays the stronger attack on a single healthy target at
	# every size (user spec 2026-11-16; with +1 the slam overtook it from ~22 m).
	var drum_ahead: bool = true
	for steps in range(0, DemonGolem.max_steps()):
		d.growth_steps = steps
		var drum: float = d.damage_exact(Golem.ATTACK_DRUM) / d.cooldown_for(Golem.ATTACK_DRUM)
		var slam: float = d.damage_exact(Golem.ATTACK_SLAM) / d.cooldown_for(Golem.ATTACK_SLAM)
		drum_ahead = drum_ahead and drum > slam
	check(drum_ahead, "the drum beats the slam per single target from 2 m to 119 m")
	_free_world(w)


func test_trample_and_stomp_damage_follow_the_height_like_the_golems() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	check(d.trample_damage() == 2 and d.attack_damage(Golem.ATTACK_STOMP) == 4, "5 m: 2 and 4")
	_grow_to(d, 50.0)
	check(d.trample_damage() == 19 and d.attack_damage(Golem.ATTACK_STOMP) == 38,
		"50 m: height / (80/30) = 19 (user spec 2026-11-23: 30 at 80 m), the stomp twice that")
	_free_world(w)


## Ziele: Start 3, je Stufe +2 bis 62 m (Nutzervorgabe 2026-11-23, vorher +3), danach +1 alle 2 Stufen.
func test_targets_start_at_three_and_two_more_every_step() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	check(d.max_targets() == 5, "3 + his first step's 2 at the summoning")
	check(d.max_targets_of(Golem.ATTACK_SLAM) == 5 and d.max_targets_of(Golem.ATTACK_KICK) == 3
		and d.max_targets_of(Golem.ATTACK_DRUM) == 6 and d.max_targets_of(Golem.ATTACK_STOMP) == 10,
		"shares like the golem's: slam 5, kick 3, drum 6, stomp 10")
	_grow_to(d, 26.0)
	check(d.max_targets() == 19, "26 m (8 steps): 19")
	check(d.max_targets_of(Golem.ATTACK_KICK) == 11 and d.max_targets_of(Golem.ATTACK_DRUM) == 23
		and d.max_targets_of(Golem.ATTACK_STOMP) == 38, "kick 11, drum 23, stomp 38")
	# Past 60 m only one more every two steps (user spec 2026-11-18).
	_grow_to(d, 62.0)
	check(d.growth_steps == 20 and d.max_targets() == 43, "62 m (step 20): 43")
	_grow_to(d, 65.0)
	check(d.max_targets() == 43, "65 m (step 21): still 43")
	_grow_to(d, 68.0)
	check(d.max_targets() == 44, "68 m (step 22): 44")
	_grow_to(d, 119.0)
	check(d.max_targets() == 52, "119 m (step 39): 52 (was 72)")
	_free_world(w)


# --- Heilung --------------------------------------------------------------------------

## Ein Kill heilt die Lebensobergrenze des Opfers, halb sofort (abgerundet), halb
## ueber 5 s (Nutzervorgabe 2026-11-17).
func test_a_kill_heals_the_victims_health_half_at_once_half_over_five_seconds() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	d.health = 100
	d._credit_kill(60)
	check(d.health == 130, "a brave (60): 30 at once (got %d)" % d.health)
	check_near(d.pending_kill_heal(), 30.0, "30 still to come", 0.001)
	for i in range(55):
		d._tick_kill_heal(TICK)
	check(d.health == 160, "all 60 after 5 s (got %d)" % d.health)
	d.health = 100
	d._credit_kill(65)
	check(d.health == 132, "odd (technician 65): 32 at once, rounded down (got %d)" % d.health)
	check_near(d.pending_kill_heal(), 33.0, "the other 33 over time", 0.001)
	check(DemonGolem.kill_heal_for(240) == Vector2i(120, 120), "a shaman: 120 + 120")
	check(DemonGolem.kill_heal_for(-1) == Vector2i(10, 15), "no health (building, vehicle, ritual): the old 10 + 15")
	check(Golem.kill_hp_of(w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(60, 5, 60))) == Balance.BRAVE_HP,
		"a brave's limit is read from the unit")
	_free_world(w)


func test_a_victim_he_tramples_heals_him_by_its_health() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	_grow_to(d, 30.0)
	d._heal_stacks.clear()
	d._heal_frac = 0.0
	d.health = 100
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(50.5, 5, 50))
	victim.health = 1
	d._tick_pos = d.position
	d.position += Vector3(0.3, 0, 0)
	d._tick_trample(TICK)
	check(victim.state == Unit.State.DEAD or victim.doomed or not is_instance_valid(victim), "the brave dies underfoot")
	check(d.health == 100 + Balance.BRAVE_HP / 2, "half of the brave's 60 at once (got %d)" % d.health)
	check_near(d.pending_kill_heal(), float(Balance.BRAVE_HP - Balance.BRAVE_HP / 2), "the rest over time", 0.001)
	_free_world(w)


## (Die Heilung wird hier direkt getickt: im ganzen Tick liefe nach 8 s ohne Kampf
## auch die normale Erholung jeder Einheit mit.)
func test_a_kill_without_health_heals_ten_at_once_and_fifteen_over_five_seconds_stacking() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	d.health = 100
	d._credit_kill()
	check(d.health == 110, "ten at once")
	check(d.max_health == 520, "a kill alone does not raise the limit")
	for i in range(25):
		d._tick_kill_heal(TICK)
	check(d.health >= 116 and d.health <= 118, "about 7,5 more after 2,5 s (got %d)" % d.health)
	for i in range(30):
		d._tick_kill_heal(TICK)
	check(d.health == 125, "fifteen over the five seconds, then it ends (got %d)" % d.health)
	for i in range(30):
		d._tick_kill_heal(TICK)
	check(d.health == 125, "nothing more afterwards")
	# Two kills right after one another: both run side by side.
	d.health = 100
	d._credit_kill()
	d._credit_kill()
	check(d.health == 120, "twice ten at once")
	for i in range(10):
		d._tick_kill_heal(TICK)
	check(d.health >= 125 and d.health <= 127, "two shares in the first second: about 6 (got %d)" % d.health)
	for i in range(50):
		d._tick_kill_heal(TICK)
	check(d.health == 150, "and thirty over the five seconds (got %d)" % d.health)
	# The limit holds.
	d.health = d.max_health - 3
	d._credit_kill()
	for i in range(60):
		d._tick_kill_heal(TICK)
	check(d.health == d.max_health, "healing ends at the health limit")
	_free_world(w)


func test_regeneration_heals_in_a_fight_up_to_the_limit() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	_grow_to(d, 20.0)   # 6 steps: 6 + 3 health per second
	d._heal_stacks.clear()
	d._heal_frac = 0.0
	d.health = 100
	for i in range(100):
		d._tick_level_regen(TICK)
	check(d.health >= 189 and d.health <= 191, "6 + 6 steps x 0,5 = 9/s: about 90 in 10 s (got %d)" % d.health)
	_free_world(w)


# --- Groesse, Flaechen, Tempo -----------------------------------------------------------

func test_everything_that_hangs_on_the_size_uses_the_golems_formula() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	check_near(d.size_factor(), 5.0 / Balance.GOLEM_HEIGHT, "size factor = height in fresh golems")
	check_near(d.reach(), Balance.GOLEM_REACH * Golem.limb_factor_for(d.size_factor()),
		"reach from the limb factor of his size")
	check(d.reach() > Balance.GOLEM_REACH, "a little longer than a fresh golem's (5 m against 4,7 m: %.2f m)" % d.reach())
	check_near(d.current_speed(), Golem.speed_for_size(d.size_factor()) * 1.15,
		"the golem's speed at 5 m, 15 % faster")
	check(d.current_speed() > Balance.GOLEM_SPEED, "faster than a fresh golem")
	check_near(d.aggro_radius(), Balance.MELEE_AGGRO_RADIUS * d.size_factor(), "aggro 8 m x size, as the golem's")
	_grow_to(d, 80.0)
	check_near(d.height_m(), 80.0, "80 m after 26 steps")
	var full: Golem = GOLEM_SCENE.instantiate() as Golem
	while not full.is_full_size():
		full._credit_kill()
	# From 30 m on all golems take the same share of their body width (2026-11-18); since 2026-12-07 his
	# width is the golem's (body_scale 1 for all; until then 25 % more), so is his reach.
	check_near(d.reach(), full.reach(), "80 m: the 80-m golem's reach (same width since 2026-12-07)", 0.05)
	check_near(d.current_speed(), full.current_speed() * 1.15, "its speed, 15 % faster", 0.05)
	# The lane runs to the toe of each one's own model: since 2026-12-07 both have the refined one, scaled
	# evenly; his toe reaches 2,400 instead of 2,391 and his leg 1,614 instead of 1,582 (4-m model).
	check_near(d._kick_extent().x, full._kick_extent().x * Balance.DEMON_GOLEM_KICK_ANIM_TOE / Balance.GOLEM_FINE_KICK_ANIM_TOE,
		"the length of the kick's lane: his model's toe", 0.01)
	check_near(d._kick_extent().y, full._kick_extent().y * Balance.DEMON_GOLEM_KICK_ANIM_BACK / Balance.GOLEM_FINE_KICK_ANIM_BACK,
		"and behind: his model's leg", 0.01)
	check(d.trample_damage() == full.trample_damage() and d.trample_damage() == 30, "its trample damage (30, user spec 2026-11-23)")
	check_near(d.stance_switch_time(), full.stance_switch_time() * 0.85, "its stance switch, 15 % shorter", 0.01)
	check_near(d.turn_rate(), full.turn_rate() * 1.15, "and its turn rate, 15 % faster (user spec 2026-11-18)", 0.01)
	# Below 30 m his areas grow as the golem's do beyond level 7; from 30 m with the body.
	check_near(d._base_reach_factor(), pow(d.size_factor(), DemonGolem.area_exponent()), "own area factor = size ^ 0,25")
	check_near(d._base_slam_scale(), pow(d.size_factor(), DemonGolem.slam_exponent()), "own slam scale = size ^ 0,47")
	check_near(d.slam_radius(), full.slam_radius(),
		"80 m: the 80-m golem's slam (%.1f m; same width since 2026-12-07)" % d.slam_radius(), 0.01)
	check_near(d.ground_radius(Golem.ATTACK_DRUM), d.slam_radius() * (float(Golem.stand_attack(Golem.ATTACK_DRUM)["area"]) / Golem.SLAM_RADIUS),
		"the drum's circle 10 % larger, as the golem's")
	full.free()
	_free_world(w)


## Until 2026-12-07 he was a quarter stockier (DEMON_GOLEM_WIDTH_FACTOR); since then he has the golem's build.
func test_he_has_the_golems_build() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	var g: Golem = GOLEM_SCENE.instantiate() as Golem
	check_near(d.body_half_width(), g.body_half_width(), "body box as the golem's (2026-12-07; before 25 % wider)")
	check_near(d.body_half_depth(), g.body_half_depth(), "and as deep")
	check(d.model_scale().is_equal_approx(Vector3(Golem.MODEL_SCALE_Y, Golem.MODEL_SCALE_Y, Golem.MODEL_SCALE_Y)),
		"his refined model (2026-12-07) scaled evenly like the golem's (until then 25 % wider than the squashed build)")
	check_near(d.walk_clip_speed(), 2.635 * Golem.MODEL_SCALE_Y, "the walk clip's stride is his model's (2,635 m since 2026-12-07)")
	check_near(d.sit_hand_back(), Balance.GOLEM_FINE_SIT_HAND_BACK, "his zones hang on the refined models' measures (2026-12-07)")
	check_near(d.sit_kick_from(), 1.405, "the seated kick from his own hip (user spec 2026-12-07)")
	check_near(d.sit_kick_to(), 1.027 + 0.14, "to just beyond his jeans shoe's toe")
	check_near(d.crab_air_back(), Balance.GOLEM_FINE_CRAB_AIR_BACK, "the crab headbutt's too")
	check_near(d.body_width_scale(), d.model_scale().x, "the balance counts his body as wide as his model (body_scale 1, 2026-12-07)")
	check_near(d.selection_ring_scale(), g.selection_ring_scale() * d.size_factor() / g.size_factor(), "his selection ring as the golem's at his size")
	check_near(d.body_footprint_scale(), 1.0, "target circle and sit areas unchanged (only the golem's shrank, 2026-12-06; open for his new model)")
	check(d.sit_area_factor(&"sit_wipe") == 0.9 and d.sit_area_factor(&"sit_clap") == 0.9 and d.sit_area_factor(&"sit_hand_slam") == 1.1,
		"the golem's own sit area factors are his too (user spec 2026-12-07)")
	check_near(d.model_scale().y, g.model_scale().y, "the height scale is the golem's")
	check_near(d.trample_radius(), g.body_half_width() * d.size_factor(), "the trample radius follows")
	check(d.model_file() == "models/units/golem_demon.glb" and g.model_file() == "models/units/golem.glb",
		"each has its own model")
	check_near(d._shown_size, d.size_factor(), "he appears at his own size (no shrinking from 4,7 m)")
	g.free()
	_free_world(w)


## The other look (user spec 2026-12-25, options menu): model and strides change, no value of the game.
func test_the_ballerina_look_changes_only_the_model() -> void:
	var w: Dictionary = _make_world()
	var old: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	GameSettings.preview_demon_ballerina(true)
	var d: DemonGolem = _demon(w, 0, Vector3(80, 5, 80))
	check(d.model_file() == "models/units/golem_demon_ballerina.glb", "switched on: the ballerinas")
	check(old.model_file() == "models/units/golem_demon.glb", "who stands already keeps her model")
	GameSettings.preview_demon_ballerina(false)
	check(d.model_file() == "models/units/golem_demon_ballerina.glb", "and so does she when it is switched off")
	check_near(d.walk_clip_speed(), 2.668 * Golem.MODEL_SCALE_Y, "her own walk stride")
	check_near(d.crab_clip_speed(), 1.033 * Golem.MODEL_SCALE_Y, "and crab stride")
	check(d.max_health == old.max_health and d.speed == old.speed, "same health and speed")
	check_near(d.slam_radius(), old.slam_radius(), "same slam")
	check_near(d.sit_kick_to(), old.sit_kick_to(), "same seated kick")
	check_near(d.kick_front_share(), old.kick_front_share(), "same standing kick")
	var a: Node3D = AssetLibrary.instantiate_model(old.model_file())
	var b: Node3D = AssetLibrary.instantiate_model(d.model_file())
	check(a != null and b != null, "both models are there")
	if a != null and b != null:
		var pa: AnimationPlayer = a.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var pb: AnimationPlayer = b.find_child("AnimationPlayer", true, false) as AnimationPlayer
		check(b.find_child("Flag", true, false) is MeshInstance3D, "the tribe colour has its place")
		for clip in pa.get_animation_list():
			check(pb.has_animation(clip), "she has the clip %s" % clip)
			if pb.has_animation(clip):
				check_near(pb.get_animation(clip).length, pa.get_animation(clip).length, "%s as long" % clip, 0.001)
		a.free()
		b.free()
	_free_world(w)


# --- Tempo der Angriffe ---------------------------------------------------------------

func test_all_attacks_are_fifteen_percent_faster_than_a_golems_of_the_same_size() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	check_near(d.strike_cooldown(), (1.8 + 1.2 * (5.0 - 4.725) / (80.0 - 4.725)) * 0.85,
		"5 m: the golem's line, 15 % shorter")
	_grow_to(d, 80.0)
	var full: Golem = GOLEM_SCENE.instantiate() as Golem
	while not full.is_full_size():
		full._credit_kill()
	check_near(d.strike_cooldown(), 2.55, "80 m: 3 s minus 15 %")
	for kind in [Golem.ATTACK_KICK, Golem.ATTACK_SLAM, Golem.ATTACK_DRUM, Golem.ATTACK_STOMP]:
		check_near(d.cooldown_for(kind), full.cooldown_for(kind) * 0.85,
			"cooldown of %s 15 %% shorter than the 80-m golem's" % kind, 0.001)
		check_near(d.current_windup(kind), full.current_windup(kind) * 0.85,
			"wind-up of %s 15 %% shorter" % kind, 0.01)
	check_near(d.stance_switch_time(), full.stance_switch_time() * 0.85, "the stance switch 15 % shorter", 0.001)
	check_near(d.current_speed(), full.current_speed() * 1.15, "and he walks 15 % faster", 0.001)
	_grow_to(d, 119.0)
	check_near(d.strike_cooldown(), (1.8 + 1.2 * (119.0 - 4.725) / (80.0 - 4.725)) * 0.85,
		"beyond 80 m the cooldown goes on rising at the same rate (119 m: 3,08 s)")
	check_near(d.strike_cooldown(), lerpf(1.8, 3.0, (minf(d.height_m(), 120.0) - 4.725) / (80.0 - 4.725)) * 0.85,
		"and stays 15 % under the golem's line at 119 m too (user spec 2026-12-21)")
	full.free()
	_free_world(w)


# --- Schwellen ------------------------------------------------------------------------

func test_airships_from_twenty_metres_the_giants_package_from_thirty() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	check(not d.can_strike_air() and not d.is_giant() and not d.walks_straight(), "5 m (summoned): none of it")
	check(d.tramples() and d.ignores_unit_collision(),
		"but he tramples and walks through units from his first step (user spec 2026-11-23 / 2026-12-12)")
	check(w.um.soa_flags[d._idx] & UnitManager.FLAG_NO_COLLISION != 0,
		"the manager knows about the collision switch from the start")
	_grow_to(d, 17.0)
	check(not d.can_strike_air(), "17 m: no airships yet")
	_grow_to(d, 20.0)
	check(d.can_strike_air(), "20 m: he strikes at airships")
	check(not d.is_giant(), "but the rest still waits")
	_grow_to(d, 29.0)
	check(not d.is_giant() and not d.walks_straight(), "29 m: not yet")
	_grow_to(d, 30.0)
	check(is_equal_approx(d.height_m(), 32.0) and d.is_giant(), "32 m (the step past 30): the giant's package")
	check(d.ignores_unit_collision() and d.tramples(), "he walks through units and tramples")
	check(d.walks_straight(), "walks straight")
	check((w.um.soa_flags[d._idx] & UnitManager.FLAG_NO_COLLISION) != 0,
		"the manager knows about the collision switch")
	_free_world(w)


func test_giant_demon_tramples_what_stands_under_him() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	var small: DemonGolem = _demon(w, 0, Vector3(80, 5, 50))
	_grow_to(d, 30.0)
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(50.5, 5, 50))
	var spared: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(80.2, 5, 50))
	var hp: int = victim.health
	# He "walks": the position moves between two ticks.
	d._tick_pos = d.position
	d.position += Vector3(0.3, 0, 0)
	d._tick_trample(TICK)
	check(victim.health == hp - d.trample_damage(), "the 32-m demon tramples (%d damage)" % d.trample_damage())
	small._tick_pos = small.position
	small.position += Vector3(0.3, 0, 0)
	small._tick_trample(TICK)
	check(spared.health == spared.max_health - small.trample_damage(),
		"the freshly summoned 5-m demon tramples too, with his own smaller damage (%d; since 2026-11-23)" % small.trample_damage())
	_free_world(w)


# --- Schwaechen -----------------------------------------------------------------------

func test_he_is_never_hardened() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	_grow_to(d, 119.0)
	check(not d.is_full_size(), "never 'full-grown', not even beyond 80 m")
	check(d.lightning_damage(240) == 480, "lightning still strikes twice as hard")
	check(d.burn_damage_per_second() > Balance.GOLEM_BURN_DPS, "fire still burns at the full rate")
	check(d.siege_shock_damage(15, 0.0) == Balance.GOLEM_SIEGE_DAMAGE_MAX,
		"a catapult's direct hit does the full 80 (no cap at 40)")
	check(is_equal_approx(d.regen_per_second(), 6.0 + 0.5 * d.growth_steps), "and no extra regeneration")
	check(d.is_conversion_immune() and d.is_hypnosis_immune() and d.is_panic_immune(),
		"the golem's immunities stay")
	_free_world(w)


func test_status_text_names_him_and_his_growth() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	var text: String = d.status_text()
	check(text.contains("Dämonengolem") and text.contains("5.0 m"), "name and size")
	check(text.contains("Heilung: 6.5 LP/s") and text.contains("Tempo:"), "healing and walking speed (%s)" % text)
	check(text.contains("noch 4 Kills bis 8 m"), "kills to the next growth step")
	check(text.contains("Dämonengolemin   Stufe 1/40") and not text.contains("Wachstumsstufe"),
		"his growth step as the stage, x/40 (user spec 2026-12-21)")
	check(not text.contains("Lebenszeit"), "no lifetime")
	check(text.contains("Ziele: %d" % d.max_targets()), "his target cap")
	_free_world(w)


# --- Unterhalt (Nutzervorgabe 2026-11-16) ---------------------------------------------

## Solange er lebt, kostet er 5 Mana je Sekunde vom laufenden Einkommen — wie die
## Foersterei, vor dem Aufladen der Zauber; ohne Schuld, die nach seinem Tod weiterliefe.
## Unterhalt aller Golems (Nutzervorgabe 2026-11-18): 8 % des Brutto-Einkommens (Genesis 5 %) + 2 Mana/s.
func test_every_golem_costs_a_share_of_the_income_plus_two_per_second() -> void:
	var w: Dictionary = _make_world()
	for i in range(60):
		w.um.spawn_unit(BRAVE_SCENE, 0, Vector3(30 + float(i % 10), 5, 30 + float(i / 10)))
	var income: float = w.t0.mana_rate()
	var want: float = income * 0.08 + 2.0
	check(income > want, "60 braves earn more than the upkeep (%.1f)" % income)
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	check_near(d.mana_upkeep_rate(), want, "8 %% of %.1f + 2 = %.2f mana per second" % [income, want], 0.0001)
	w.t0.tick(0.1)
	d.tick(0.1)
	check_near(w.t0.upkeep_rate(), want, "he claims it")
	check_near(w.t0.charging_income(), income - want, "the spells get that much less", 0.001)
	check_near(w.t0.upkeep_debt(), want * 0.1, "for the 0,1 s", 0.0001)
	w.t0.tick(0.1)   # pays the 0,5 from this tick's income
	check_near(w.t0.upkeep_debt(), 0.0, "paid off at once from the income")
	d.take_damage(100000)
	w.t0.tick(0.1)
	d.tick(0.1)
	check_near(w.t0.upkeep_rate(), 0.0, "dead, he costs nothing")
	check_near(w.t0.upkeep_debt(), 0.0, "and leaves no debt behind")
	# The golem costs as much; the genesis golem 5 % + 2.
	var g: Golem = w.um.spawn_unit(GOLEM_SCENE, 0, Vector3(70, 5, 70)) as Golem
	var gen: Golem = w.um.spawn_unit(load("res://scenes/units/genesis_golem.tscn"), 0, Vector3(90, 5, 90)) as Golem
	income = w.t0.mana_rate()
	check_near(g.mana_upkeep_rate(), income * 0.08 + 2.0, "the golem: 8 % + 2", 0.0001)
	check_near(gen.mana_upkeep_rate(), income * 0.05 + 2.0, "the genesis golem: 5 % + 2", 0.0001)
	w.t0.tick(0.1)
	g.tick(0.1)
	gen.tick(0.1)
	check_near(w.t0.upkeep_rate(), income * 0.13 + 4.0, "both claim theirs", 0.001)
	# Bonus mana (the ritual chamber's) is no income: it goes straight into a spell and does not count.
	var before: float = g.mana_upkeep_rate()
	w.t0.get_spell(&"golem").add_charge_mana(20.0)
	check_near(g.mana_upkeep_rate(), before, "bonus mana does not raise the upkeep")
	_free_world(w)


func test_a_poor_tribe_pays_what_it_earns_and_no_more() -> void:
	var w: Dictionary = _make_world()
	for i in range(10):
		w.um.spawn_unit(BRAVE_SCENE, 0, Vector3(30 + float(i), 5, 30))
	var income: float = w.t0.mana_rate()
	check(income < income * 0.08 + Balance.GOLEM_MANA_UPKEEP_FLAT, "10 braves earn less than the upkeep (%.2f)" % income)
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	w.t0.tick(0.1)
	d.tick(0.1)
	check_near(w.t0.upkeep_rate(), income, "he takes the whole income", 0.0001)
	check_near(w.t0.charging_income(), 0.0, "nothing is left for the spells")
	check_near(w.t0.upkeep_debt(), income * 0.1, "and books only what was earned", 0.0001)
	_free_world(w)


## Beim Aufleveln (Wachstumsstufe) heilt er 90 sofort und 135 ueber 5 s — zusaetzlich
## zur Heilung des Kills, der die Stufe gebracht hat (Nutzervorgabe 2026-11-16,
## 2026-11-17 verdreifacht).
func test_a_growth_step_heals_ninety_at_once_and_one_hundred_thirty_five_over_five_seconds() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _demon(w, 0, Vector3(50, 5, 50))
	for i in range(DemonGolem.kills_for_step(2) - 1):
		d._credit_kill()
	d._heal_stacks.clear()
	d._heal_frac = 0.0
	d.health = 100
	d._credit_kill()
	check(d.growth_steps == 2 and d.max_health == 540, "this kill is a growth step (limit 540)")
	check(d.health == 200, "90 for the growth and 10 for the kill at once (got %d)" % d.health)
	check_near(d.pending_kill_heal(), 150.0, "135 + 15 still to come", 0.001)
	for i in range(25):
		d._tick_kill_heal(TICK)
	check(d.health >= 274 and d.health <= 276, "half of the 150 after 2,5 s (got %d)" % d.health)
	for i in range(40):
		d._tick_kill_heal(TICK)
	check(d.health == 350, "all of it after 5 s: 100 + 100 + 150 (got %d)" % d.health)
	# The limit holds here as well.
	while d.kills < DemonGolem.kills_for_steps(3) - 1:
		d._credit_kill()
	d.health = d.max_health - 5
	d._credit_kill()
	check(d.growth_steps == 3 and d.health == d.max_health, "never past the (raised) limit")
	for i in range(60):
		d._tick_kill_heal(TICK)
	check(d.health == d.max_health, "not over time either")
	_free_world(w)
