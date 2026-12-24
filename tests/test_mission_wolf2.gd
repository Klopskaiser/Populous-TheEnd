extends TestBase

## Campaign mission I.2 "Funkenflug" (user spec 2026-12-22): the opening (played and
## skipped), the cages, the catapults, the barracks, the jump stone and both defeats. Built
## without a scene like test_mission; time is stepped by hand.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")

const TICK: float = 0.1
const PLAYER: int = 0
const ENEMY: int = 1


func _make_world() -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldSpanwelt.MAP_ID, 1337)
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(PLAYER), Tribe.new(ENEMY)]
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, null, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.wood_pile_manager = wpm
	tc.spell_context = ctx
	var gs: Node = GameStateScript.new()
	gs.tribes = tribes
	gs.start_win_tracking()
	var mission: MissionWolf2 = MissionWolf2.new()
	var director: MissionDirector = MissionDirector.new()
	director.setup(mission, td, nav, tribes, um, bm, tc, gs, null)
	var winners: Array[int] = []
	gs.match_ended.connect(func(id: int) -> void: winners.append(id))
	director.build()
	return {"td": td, "nav": nav, "tribes": tribes, "um": um, "bm": bm, "tc": tc, "gs": gs,
		"wpm": wpm, "d": director, "m": mission, "winners": winners}


func _free_world(w: Dictionary) -> void:
	w.d.free()
	w.gs.free()
	w.tc.free()
	w.bm.free()
	w.um.free()
	w.wpm.free()


## The mission past its opening (skipped).
func _started_world() -> Dictionary:
	var w: Dictionary = _make_world()
	w.d.start()
	w.d.skip_cutscene()
	return w


func _play_out(w: Dictionary) -> void:
	for i in range(4000):
		if not w.d.in_cutscene() and w.d._line_queue.is_empty() and not w.d._line_active:
			return
		w.d.advance(0.25)


func _sim(w: Dictionary, seconds: float) -> void:
	for i in range(int(ceil(seconds / TICK))):
		w.um.tick_units(TICK)
		w.um.tick(TICK)
		w.bm.tick(TICK)
		w.d.tick(TICK)
		w.d.advance(TICK)


func _think(w: Dictionary, seconds: float = 1.0) -> void:
	for i in range(int(ceil(seconds / TICK))):
		w.d.tick(TICK)


func _kill(u: Unit) -> void:
	if MissionDirector.is_alive(u):
		u.garrison_housed = false
		u.take_damage(999999)


func _burn_catapults(w: Dictionary) -> void:
	for siege in w.m.catapults:
		siege.ignite(siege.position)
	_sim(w, 5.0)


# --- Opening ------------------------------------------------------------------------------

func test_world() -> void:
	var w: Dictionary = _make_world()
	var m: MissionWolf2 = w.m
	check(m.cages.size() == 4 and m.catapults.size() == 2, "four cages, two catapults")
	check(m.escort.size() == 6 and m.helpers.size() == 4, "six soldiers, four workers at the fire")
	check(m.barracks_guards.size() == 3, "three guard the barracks")
	check(m.tower != null and m.tower.crew_count() == 2, "the tower on the hill is manned")
	check(w.d.player.spells.size() == 1 and w.d.player.get_spell(&"fireball") != null,
		"the fireball is her only spell")
	check(not w.d.shaman().in_world, "she is not on the map yet")
	for siege in m.catapults:
		check(siege.boarded_count() == 2 and siege.bound_to_tribe, "each catapult has its two men")
	_sim(w, 5.0)
	check(w.um.orphans_returned == 0 and not w.d.shaman().in_world,
		"nobody fetches her back before her time")
	for key in MissionWolf2.CAGES:
		check(w.nav.find_path(w.d.cell_pos(m.sites["wagon"]), w.d.cell_pos(m.sites[key])
			+ Vector3(4.0, 0.0, 4.0)).size() > 0, "a way from the fire to %s" % key)
	_free_world(w)


func _check_play_begins(w: Dictionary, how: String) -> void:
	var m: MissionWolf2 = w.m
	var wolf: Unit = w.d.shaman()
	check(m.phase == MissionWolf2.Phase.FREE, "the game is on (%s)" % how)
	check(MissionDirector.living(m.escort).is_empty(), "the six soldiers are dead (%s)" % how)
	check(wolf != null and wolf.in_world and wolf.health == wolf.max_health,
		"she stands there unhurt (%s)" % how)
	check(MissionDirector.flat_distance(wolf.position, m.wagon.position) < 4.0, "in front of her cage (%s)" % how)
	check(m.followers().size() == 4, "four follow her at once (%s)" % how)
	for u in m.followers():
		check(u.in_world and u.tribe_id == PLAYER, "they stand on the map (%s)" % how)
	check(m.prisoners_left() == 24, "six in each cage (%s)" % how)
	check(m.carriers.is_empty(), "no worker walks free any more (%s)" % how)
	check(w.d.player.get_spell(&"fireball").charges == 1, "one fireball (%s)" % how)
	check(w.d.marker_pos.distance_to(m.cages[0].center_world()) < 0.5, "the marker is over cage 1 (%s)" % how)
	check(MissionDirector.flat_distance(wolf.position, m.cages[0].center_world()) < 26.0,
		"cage 1 is very near (%s)" % how)
	check(w.d.objective(MissionWolf2.GOAL_CAGES) != null
		and w.d.objective(MissionWolf2.GOAL_CATAPULTS) != null
		and w.d.objective(MissionWolf2.GOAL_BARRACKS).optional, "the goals are listed (%s)" % how)
	check(w.d.objective(MissionWolf2.GOAL_STONE) == null, "the stone comes later (%s)" % how)


func test_opening_skipped() -> void:
	var w: Dictionary = _started_world()
	_check_play_begins(w, "skipped")
	_free_world(w)


func test_opening_played() -> void:
	var w: Dictionary = _make_world()
	var hints: Array = []
	w.d.spell_hint.connect(func(id: StringName, on: bool) -> void: hints.append([id, on]))
	w.d.start()
	var seconds: float = 0.0
	while w.d.in_cutscene() and seconds < 200.0:
		_sim(w, 1.0)
		seconds += 1.0
	check(seconds > 45.0 and seconds < 110.0, "the opening lasts about a minute and a half (%d s)" % int(seconds))
	for i in range(1, 10):
		check(StringName("w2_intro_%d" % i) in w.d.spoken, "line %d is spoken" % i)
	_check_play_begins(w, "played")
	check(hints == [[&"fireball", true]], "the fireball pulses")
	w.d.player.get_spell(&"fireball").consume_charge()
	_think(w)
	check(hints.size() == 2 and hints[1] == [&"fireball", false], "until the first one is thrown")
	_free_world(w)


## User report 2026-12-23: the wagon ran over workers, its escort jittered and fell behind.
func test_ride_keeps_its_escort_and_a_clear_lane() -> void:
	var w: Dictionary = _make_world()
	var m: MissionWolf2 = w.m
	w.d.start()
	var tick: float = 1.0 / 30.0
	var far: float = 0.0
	var run_over: int = 0
	var backward: int = 0
	var rides: int = 0
	var last: Array[Vector3] = []
	var seconds: float = 0.0
	while w.d.in_cutscene() and seconds < 200.0:
		w.um.tick_units(tick)
		w.um.tick(tick)
		w.bm.tick(tick)
		w.d.tick(tick)
		w.d.advance(tick)
		seconds += tick
		if not m.wagon.rolling:
			last.clear()
			continue
		rides += 1
		var front: Vector3 = m.wagon.front()
		var now: Array[Vector3] = []
		for i in range(m.escort.size()):
			var pos: Vector3 = m.escort[i].position
			now.append(pos)
			far = maxf(far, MissionDirector.flat_distance(pos, m._escort_spot(i)))
			if last.size() == m.escort.size() and (pos - last[i]).dot(front) < -0.05 \
					and pos.distance_to(last[i]) < 1.0:
				backward += 1
		last = now
		for u in w.um.units:
			if u in m.escort or u.state == Unit.State.DEAD:
				continue
			var rel: Vector3 = u.position - m.wagon.position
			if absf(rel.dot(front)) < 1.6 and absf(rel.dot(Vector3(front.z, 0.0, -front.x))) < 1.15:
				run_over += 1
	check(rides > 400, "the wagon was on its way (%d ticks)" % rides)
	check(far < 2.2, "every soldier stays at his place beside it (%.1f m off)" % far)
	check(backward == 0, "nobody darts back (%d steps)" % backward)
	check(run_over == 0, "nobody is run over (%d ticks)" % run_over)
	_free_world(w)


func test_wagon_rolls_along_the_road() -> void:
	var w: Dictionary = _make_world()
	var wagon: CageWagon = w.m.wagon
	check(wagon.path_length() > 90.0, "a long way from the muster ground to the fire")
	wagon.rolling = true
	for i in range(100):
		wagon.tick(TICK)
	check_near(wagon.travelled, CageWagon.SPEED * 10.0, "at its pace", 0.01)
	wagon.put_at(wagon.path_length() - 1.0)
	wagon.rolling = true
	for i in range(20):
		wagon.tick(TICK)
	check(wagon.at_end() and not wagon.rolling, "it stops at the fire")
	check(MissionDirector.flat_distance(wagon.position, w.d.cell_pos(w.m.sites["fire"])) < 7.0, "close to the flames")
	_free_world(w)


# --- The course ------------------------------------------------------------------------------

func test_a_fireball_opens_the_first_cage() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf2 = w.m
	var wolf: Unit = w.d.shaman()
	var cage: PrisonCage = m.cages[0]
	check(not m._patrols_out, "no patrol before the first cage")
	w.d.bring_back(wolf, cage.center_world() + Vector3(0.0, 0.0, 8.0))
	var charges: int = w.d.player.get_spell(&"fireball").charges
	check(w.tc.cast_spell(w.d.player, &"fireball", cage.center_world()), "she aims at the cage")
	for i in range(60):
		_sim(w, TICK)
		if cage.is_open:
			break
	check(cage.is_open, "it bursts")
	check(w.d.player.get_spell(&"fireball").charges == charges, "and she has the fireball back at once")
	_think(w)
	check(m.followers().size() == 10, "ten followers (%d)" % m.followers().size())
	check(w.d.objective(MissionWolf2.GOAL_CAGES).count == 1, "one of four")
	check(not m._patrols_out, "a while to look around")
	_think(w, MissionWolf2.PATROL_DELAY + 1.0)
	check(m._patrols_out, "then the patrols set out")
	_free_world(w)


func test_goals_open_the_way_to_the_stone() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf2 = w.m
	for cage in m.cages:
		cage.break_open()
	_think(w)
	check(w.d.objective_done(MissionWolf2.GOAL_CAGES), "all four cages are open")
	check(m.phase == MissionWolf2.Phase.FREE, "the catapults are still there")
	for u in w.tribes[ENEMY].units.duplicate():
		if not (u is CrewedVehicle):
			_kill(u)
	_burn_catapults(w)
	check(w.d.objective_done(MissionWolf2.GOAL_CATAPULTS), "both catapults burnt")
	check(m.phase == MissionWolf2.Phase.STONE and w.d.objective(MissionWolf2.GOAL_STONE) != null,
		"now to the stone")
	check(m.pursuers.size() == MissionWolf2.PURSUERS, "eight come after them")
	for u in m.pursuers:
		check_near(u.speed, MissionWolf2.PURSUER_SPEED, "slower than her people")
		_kill(u)
	# At the stone with two of her people near and one far off.
	var people: Array[Unit] = m.followers()
	check(people.size() == 28, "everybody is alive (%d)" % people.size())
	w.d.bring_back(w.d.shaman(), m.stone_pos + Vector3(3.0, 0.0, 0.0))
	_think(w, MissionWolf2.GLOW_TIME + 2.0)
	check(m.glow == 0.0 and m.phase == MissionWolf2.Phase.STONE, "alone she does not wake it")
	w.d.bring_back(people[0], m.stone_pos + Vector3(0.0, 0.0, 6.0))
	w.d.bring_back(people[1], m.stone_pos + Vector3(0.0, 0.0, -6.0))
	_think(w)
	check(m.glow > 0.0, "with them she wakes the stone")
	w.d.bring_back(w.d.shaman(), m.stone_pos + Vector3(40.0, 0.0, 40.0))
	_think(w)
	check(m.glow == 0.0, "it falls asleep when she leaves")
	w.d.bring_back(w.d.shaman(), m.stone_pos + Vector3(3.0, 0.0, 0.0))
	_think(w, MissionWolf2.GLOW_TIME + 1.0)
	check(m.phase == MissionWolf2.Phase.DONE and m.saved == 2, "two come along (%d)" % m.saved)
	_play_out(w)
	check(w.winners.size() == 1 and w.winners[0] == PLAYER, "won")
	check(m.victory_text() == "2 Anhänger gerettet.", "the end names them")
	check(m.carry_over() == {"followers": 2, "warriors": 0}, "and they go into the next mission")
	_free_world(w)


func test_the_stone_sleeps_before() -> void:
	var w: Dictionary = _started_world()
	w.d.bring_back(w.d.shaman(), w.m.stone_pos + Vector3(3.0, 0.0, 0.0))
	_think(w, 3.0)
	check(w.m.glow == 0.0 and w.m.phase == MissionWolf2.Phase.FREE, "dark until both goals are done")
	check(w.d.was_said(&"w2_stone_dark"), "she says so")
	_free_world(w)


func test_barracks_after_its_guards() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf2 = w.m
	_think(w)
	check(m.barracks.tribe_id == ENEMY, "guarded it is the enemy's")
	for u in m.barracks_guards:
		_kill(u)
	_think(w)
	check(m.barracks.tribe_id == PLAYER, "now it is hers")
	check(w.d.objective_done(MissionWolf2.GOAL_BARRACKS), "side goal done")
	var two: Array[Unit] = [m.followers()[0], m.followers()[1]]
	for u in two:
		w.d.bring_back(u, m.barracks.edge_spawn_position())
	w.tc.order_train(m.barracks, two)
	_sim(w, 20.0)
	var warriors: int = 0
	for u in m.followers():
		if u.unit_kind() == &"warrior":
			warriors += 1
	check(warriors == 2, "two came out with swords (%d)" % warriors)
	_free_world(w)


## A normal barracks: more recruits than the old armoury had swords, and it can fall.
func test_barracks_trains_without_limit() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf2 = w.m
	m.barracks.health = 40   # her people had begun to storm it
	for u in m.barracks_guards:
		_kill(u)
	_think(w)
	check(m.barracks.health == m.barracks.max_health, "it is whole when it changes hands")
	check(m.barracks.is_attackable() and m.barracks.training_mana_rate() == Balance.TRAINING_MANA_PER_BUILDING,
		"in all else an ordinary barracks")
	var door: Vector3 = m.barracks.edge_spawn_position()
	var recruits: Array[Unit] = []
	for i in range(16):
		recruits.append(w.um.spawn_unit(MissionWolf2.BRAVE_SCENE, PLAYER,
			door + Vector3(float(i % 4), 0.0, 1.0 + float(i / 4))))
	w.tc.order_train(m.barracks, recruits)
	check(m.barracks.incoming.size() == 16, "all sixteen line up (%d)" % m.barracks.incoming.size())
	for i in range(8):
		_sim(w, 10.0)
		if m.barracks.queue_load() == 0:
			break
	var warriors: int = 0
	for u in m.followers():
		if u.unit_kind() == &"warrior":
			warriors += 1
	check(warriors == 16, "sixteen warriors (%d)" % warriors)
	_free_world(w)


func test_barracks_torn_down_too_early() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf2 = w.m
	m.barracks.destroy()
	_think(w)
	check(w.d.objective(MissionWolf2.GOAL_BARRACKS).state == MissionObjective.State.FAILED,
		"the side goal is lost")
	check(m.phase == MissionWolf2.Phase.FREE, "the mission goes on")
	_free_world(w)


# --- Defeat ------------------------------------------------------------------------------------

func test_lost_when_she_dies() -> void:
	var w: Dictionary = _started_world()
	_kill(w.d.shaman())
	_think(w)
	check(w.d.result == -1, "without her it is lost although followers live")
	check(w.winners.size() == 1 and w.winners[0] == -1, "nobody wins")
	_free_world(w)


func test_lost_when_the_last_follower_dies() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf2 = w.m
	for u in m.followers():
		_kill(u)
	_think(w)
	check(w.d.result == 0, "prisoners are still alive: it goes on")
	for cage in m.cages:
		cage.break_open()
	for u in m.followers():
		_kill(u)
	_think(w)
	check(w.d.result == -1, "nobody left to save: lost")
	_free_world(w)


func test_progress_carries_the_saved_over() -> void:
	var before: String = CampaignProgress.path
	CampaignProgress.path = "user://campaign_test_wolf2.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CampaignProgress.path))
	CampaignProgress.reset_cache()
	CampaignProgress.mark_completed(&"wolf_2")
	CampaignProgress.set_carry(&"wolf_2", {"followers": 23, "warriors": 6})
	CampaignProgress.mark_completed(&"wolf_3")
	CampaignProgress.reset_cache()
	check(CampaignProgress.is_completed(&"wolf_2") and CampaignProgress.is_completed(&"wolf_3"), "both won")
	check(CampaignProgress.carry(&"wolf_2") == {"followers": 23, "warriors": 6}, "the saved are kept")
	check(CampaignProgress.carry(&"wolf_3").is_empty(), "nothing where nothing was handed on")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CampaignProgress.path))
	CampaignProgress.path = before
	CampaignProgress.reset_cache()
