extends TestBase

## Campaign mission I.6 "Der weite Sprung" (user spec 2026-12-24): the wagon and its guards, twenty
## seconds the right way, the clock of the harpy, the short cut over the line, the talk and the
## battle; then the deer, the raids, the power at the totem and the jump. Built without a scene like test_mission_wolf5.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")

const TICK: float = 0.1
const PLAYER: int = 0
const ENEMY: int = 1


func _make_world(brought: Dictionary = {"followers": 30, "warriors": 26}) -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldKahleHoehe.MAP_ID, 1337)
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(PLAYER), Tribe.new(ENEMY)]
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	var am: AnimalManager = AnimalManager.new()
	am.setup(td, nav, um, bm, tm, 4242)
	var gs: Node = GameStateScript.new()
	gs.tribes = tribes
	gs.start_win_tracking()
	var mission: MissionWolf6 = MissionWolf6.new()
	mission.brought = brought
	var director: MissionDirector = MissionDirector.new()
	director.setup(mission, td, nav, tribes, um, bm, tc, gs, tm)
	director.build()
	director.start()
	director.skip_cutscene()
	return {"td": td, "nav": nav, "tribes": tribes, "um": um, "bm": bm, "tc": tc, "gs": gs,
		"wpm": wpm, "tm": tm, "am": am, "d": director, "m": mission}


func _free_world(w: Dictionary) -> void:
	w.d.free()
	w.gs.free()
	w.am.free()
	w.tc.free()
	w.bm.free()
	w.um.free()
	w.wpm.free()
	w.tm.free()


## The mission goes with its world (2026-12-25: a lambda on the harpy kept both alive at exit).
func test_the_mission_is_freed() -> void:
	var w: Dictionary = _make_world()
	var mission: WeakRef = weakref(w.m)
	var harpy: WeakRef = weakref(w.m.harpy)
	check(harpy.get_ref() != null, "the harpy is on the map")
	_free_world(w)
	w.clear()
	check(mission.get_ref() == null, "the mission is freed with its world")
	check(harpy.get_ref() == null, "and her script too")


func _sim(w: Dictionary, seconds: float) -> void:
	for i in range(int(ceil(seconds / TICK))):
		w.um.tick_units(TICK)
		w.um.tick(TICK)
		w.bm.tick(TICK)
		w.am.tick(TICK)
		w.d.tick(TICK)
		w.d.advance(TICK)


func _think(w: Dictionary, seconds: float = 1.0) -> void:
	w.nav.refresh_islands()
	for i in range(int(ceil(seconds / TICK))):
		w.d.tick(TICK)


func _kill(units: Array) -> void:
	for u: Variant in units:
		if MissionDirector.is_alive(u):
			u.garrison_housed = false
			u.take_damage(999999)


func _of(w: Dictionary, kind: StringName) -> Array[Unit]:
	return w.m.followers().filter(func(u: Unit) -> bool: return u.unit_kind() == kind)


## Past the ambush.
func _with_stones(brought: Dictionary = {"followers": 30, "warriors": 26}) -> Dictionary:
	var w: Dictionary = _make_world(brought)
	_kill(w.m.guards)
	_think(w)
	return w


## In the settlement, she reads the stones.
func _settled(brought: Dictionary = {"followers": 30, "warriors": 26}) -> Dictionary:
	var w: Dictionary = _with_stones(brought)
	w.m._settle_down()
	w.d.skip_cutscene()
	return w


func test_the_ambush() -> void:
	var w: Dictionary = _make_world()
	var m: MissionWolf6 = w.m
	check(m.phase == MissionWolf6.Phase.AMBUSH, "the ambush begins")
	check(m.guards.size() == 20 and m.guards.filter(func(u: Unit) -> bool: return u.unit_kind() == &"warrior").size() == 12,
		"twenty guards, twelve of them warriors")
	check(_of(w, &"warrior").size() == 26 and _of(w, &"brave").size() == 10, "26 warriors, never fewer than ten braves")
	var gap: float = w.d.shaman_distance(m.wagon.position)
	check(gap > 17.0 and gap < 23.0, "the wagon is 20 m ahead (%.1f)" % gap)
	check(not w.tribes[0].holds_fire and not w.tribes[1].holds_fire, "the fight is on")
	check(w.d.marker_shown() and w.d.objective(MissionWolf6.GOAL_WAGON) != null, "the wagon is the goal")
	var nearest: float = INF
	for brave in _of(w, &"brave"):
		for guard in m.guards:
			nearest = minf(nearest, MissionDirector.flat_distance(brave.position, guard.position))
	check(nearest > MissionWolf6.GUARD_ALARM, "the braves stand out of the guards' reach (%.1f m)" % nearest)
	_free_world(w)


func test_the_guards_keep_to_the_wagon() -> void:
	var w: Dictionary = _make_world()
	var m: MissionWolf6 = w.m
	for u in w.tribes[0].units.duplicate():   # far off, nobody to fight
		w.d.bring_back(u, w.d.cell_pos(m.sites["hollow"]))
	_sim(w, 20.0)
	check(absf(m.wagon.travelled - MissionWolf6.WAGON_AHEAD - 30.0) < 2.0, "it rolls 1.5 m a second (%.1f)" % m.wagon.travelled)
	var far: float = 0.0
	for u in m.guards:
		far = maxf(far, MissionDirector.flat_distance(u.position, m.wagon.position))
	check(far < 13.0, "every guard is still beside it (%.1f m)" % far)
	_free_world(w)


func test_warriors_take_the_wagon() -> void:
	var w: Dictionary = _make_world({"followers": 30, "warriors": 20})
	var m: MissionWolf6 = w.m
	w.tc.order_move(_of(w, &"warrior"), m.wagon.position, false, true)
	var t: float = 0.0
	while m.phase == MissionWolf6.Phase.AMBUSH and t < 60.0:
		_sim(w, 1.0)
		t += 1.0
	check(m.phase == MissionWolf6.Phase.RETREAT, "twenty warriors beat the guards (%d s, %d left)" % [int(t), _of(w, &"warrior").size()])
	check(w.d.objective_done(MissionWolf6.GOAL_WAGON), "and the goal is reached")
	_free_world(w)


func test_the_wagon_at_the_gate_is_the_end() -> void:
	var w: Dictionary = _make_world({"followers": 10, "warriors": 0})
	w.m.wagon.put_at(w.m.wagon.path_length())
	_think(w)
	check(w.d.result == -1, "lost with the wagon at the gate")
	_free_world(w)
	w = _make_world()
	_kill([w.d.shaman()])
	_think(w)
	check(w.d.result == -1, "lost with the wolf before the settlement")
	_free_world(w)
	w = _settled()
	_kill(w.m.followers())
	_think(w)
	check(w.d.result == -1, "lost with the last follower while she reads")
	_free_world(w)


func test_twenty_seconds_the_right_way() -> void:
	var w: Dictionary = _with_stones()
	var m: MissionWolf6 = w.m
	check(m.phase == MissionWolf6.Phase.RETREAT, "she has the stones")
	_sim(w, 12.0)
	check(m.walked == 0.0, "standing about does not count")
	w.d.bring_back(w.d.shaman(), w.d.cell_pos(m.sites["road_3"]))
	_sim(w, 2.0)
	m.walked = 0.0
	w.tc.order_move([w.d.shaman()] as Array[Unit], w.d.cell_pos(m.sites["landing"]))
	_sim(w, 5.0)
	check(m.walked <= 1.0, "nor does the wrong way (%.0f)" % m.walked)
	w.tc.order_move([w.d.shaman()] as Array[Unit], w.d.cell_pos(m.sites["hollow"]))
	var t: float = 0.0
	while m.phase == MissionWolf6.Phase.RETREAT and t < 60.0:
		_sim(w, 1.0)
		t += 1.0
	check(t >= 18.0 and t <= 30.0, "after about twenty seconds the scene begins (%.0f)" % t)
	check(w.d.in_cutscene(), "as a scene")
	w.d.skip_cutscene()
	check(m.phase == MissionWolf6.Phase.BUILD and not w.d.shaman().in_world, "she sits over the stones")
	_free_world(w)


func test_the_settlement() -> void:
	var w: Dictionary = _settled()
	var m: MissionWolf6 = w.m
	check(m.foresters.size() == 2 and m.foresters.all(func(b: Building) -> bool: return not b.under_construction), "two lodges stand")
	var wood: int = 0
	for pile in w.wpm.piles:
		wood += pile.amount
	check(wood == 17, "wood for a hut and the barracks (%d)" % wood)
	var hollow: Vector3 = w.d.cell_pos(m.sites["hollow"])
	check(m.followers().all(func(u: Unit) -> bool: return MissionDirector.flat_distance(u.position, hollow) < 40.0), "everybody is there")
	check(w.d.player.buildings.any(func(b: Building) -> bool: return b is ReincarnationSite), "the circle stands")
	check(not w.tribes[0].holds_fire, "the truce is over")
	var braves: Array[Unit] = _of(w, &"brave")
	w.tc.order_forester(braves.slice(0, 2), m.foresters[0])
	w.tc.order_forester(braves.slice(2, 4), m.foresters[1])
	_sim(w, 25.0)
	check(w.d.objective_done(MissionWolf6.GOAL_FORESTERS), "both lodges are manned")
	check(w.d.objective(MissionWolf6.GOAL_CLUMP) == null, "nobody has seen the trees behind the rocks")
	w.d.bring_back(braves[5], w.d.cell_pos(m.sites["clump"]))
	_think(w)
	check(w.d.objective(MissionWolf6.GOAL_CLUMP) != null, "now they have")
	for tree in w.tm.trees.duplicate():
		if MissionDirector.flat_distance(tree.position, w.d.cell_pos(m.sites["clump"])) < WorldKahleHoehe.CLUMP_R:
			w.tm._remove_tree(tree)
			break
	_think(w)
	check(w.d.objective_done(MissionWolf6.GOAL_CLUMP), "the first tree felled is enough")
	_free_world(w)


## Watched or skipped, the scene of the arrival leaves the same wood.
func test_the_arrival_costs_no_wood() -> void:
	var w: Dictionary = _with_stones()
	w.m._settle_down()
	var t: float = 0.0
	while w.d.in_cutscene() and t < 60.0:
		_sim(w, 1.0)
		t += 1.0
	_sim(w, 5.0)
	check(w.m.foresters.all(func(b: Building) -> bool: return not b.under_construction), "the lodges are finished (%.0f s)" % t)
	var wood: int = 0
	for pile in w.wpm.piles:
		wood += pile.amount
	check(wood == 17, "all the wood is still there (%d)" % wood)
	_free_world(w)


func test_the_clock() -> void:
	var w: Dictionary = _with_stones()
	var m: MissionWolf6 = w.m
	m.clock = MissionWolf6.RAGE_AT - 0.5
	_think(w)
	check(m.raged and w.d.in_cutscene(), "after three minutes she rages")
	w.d.skip_cutscene()
	m.clock = MissionWolf6.HOLD_AT - 1.0
	_think(w, 5.0)
	check(is_equal_approx(m.clock, MissionWolf6.HOLD_AT), "the clock waits for whoever has not gone down yet")
	m._settle_down()
	w.d.skip_cutscene()
	var before: float = m.clock
	_think(w, 5.0)
	check(m.clock > before + 4.0, "and goes on in the settlement")
	m.clock = MissionWolf6.ARRIVAL - 0.5
	_think(w)
	check(m.phase == MissionWolf6.Phase.TALK and not m.early, "at seven minutes they are there")
	w.d.skip_cutscene()
	check(m.phase == MissionWolf6.Phase.BATTLE and w.d.shaman().in_world, "she is ready that very moment")
	_free_world(w)


func test_the_short_cut() -> void:
	var w: Dictionary = _settled()
	var m: MissionWolf6 = w.m
	var foot: Vector3 = w.d.cell_pos(m.sites["trail_foot"])
	w.d.bring_back(_of(w, &"brave")[0], foot)
	_think(w)
	check(m.phase == MissionWolf6.Phase.BUILD, "a brave does not bring her")
	w.d.bring_back(_of(w, &"warrior")[0], foot)
	_think(w)
	check(m.phase == MissionWolf6.Phase.TALK and m.early, "a warrior does")
	check(w.d.in_cutscene(), "with the scene")
	w.d.skip_cutscene()
	check(m.raged and w.d.shaman().in_world, "she is there and the wolf is ready")
	_check_army(w)
	_free_world(w)


## The whole army stands before the settlement, on ground from which it can walk in.
func _check_army(w: Dictionary) -> void:
	var m: MissionWolf6 = w.m
	var men: Array[Unit] = MissionDirector.living(m.army)
	check(men.size() == 35, "thirty-five people, crews included (%d)" % men.size())
	var line: Vector3 = w.d.cell_pos(m.sites["line"])
	var hollow: Vector3 = w.d.cell_pos(m.sites["hollow"])
	w.nav.refresh_islands()
	var far: float = 0.0
	var cut: int = 0
	for u in men + MissionDirector.living(m.engines) + ([m.harpy.shaman()] as Array[Unit]):
		far = maxf(far, MissionDirector.flat_distance(u.position, line))
		if not w.nav.same_island(u.position, hollow):
			cut += 1
	check(far < 50.0, "all of them near the line (%.0f m)" % far)
	check(cut == 0, "and none cut off (%d)" % cut)
	for engine in m.engines:
		check(engine.active_crew_count() == 2, "%s has its crew aboard (%d)" % [engine.unit_kind(), engine.active_crew_count()])
	for i in range(m.engines.size()):
		for j in range(i):
			check(MissionDirector.flat_distance(m.engines[i].position, m.engines[j].position) > 4.0, "the engines do not stand in each other")


func test_the_march() -> void:
	var w: Dictionary = _settled({"followers": 30, "warriors": 20})
	var m: MissionWolf6 = w.m
	m.clock = MissionWolf6.RAGE_AT
	_think(w)
	w.d.skip_cutscene()
	_sim(w, 100.0)
	var camp: Vector3 = w.d.cell_pos(m.sites["camp"])
	var there: int = 0
	for u in MissionDirector.living(m.army):
		if MissionDirector.flat_distance(u.position, camp) < 25.0:
			there += 1
	check(there >= 31, "after 100 s they stand in the camp (%d of 35)" % there)
	check(m.phase == MissionWolf6.Phase.BUILD, "nobody has come down yet")
	for engine in m.engines:
		check(engine.active_crew_count() == 2, "%s kept its crew on the way" % engine.unit_kind())
	_free_world(w)


func test_the_battle_and_its_end() -> void:
	var w: Dictionary = _settled()
	var m: MissionWolf6 = w.m
	m.raged = true
	m._meet(false)
	check(w.tribes[1].holds_fire or w.d.in_cutscene(), "first they talk")
	_sim(w, 3.0)
	check(m.followers().size() == 36, "nobody is hurt while they talk")
	w.d.skip_cutscene()
	_check_army(w)
	check(m.phase == MissionWolf6.Phase.BATTLE and not w.tribes[1].holds_fire, "then they fight")
	_sim(w, 25.0)
	var men: Array[Unit] = MissionDirector.living(m.army)
	check(men.size() < 35 or m.followers().size() < 36, "they have reached each other (%d against %d)" % [men.size(), m.followers().size()])
	_kill(men.slice(MissionWolf6.ROUT_LEFT))
	_think(w)
	check(m.harpy.shaman() == null or m.harpy.shaman().at_mercy, "with her army gone she gives up")
	_think(w, 4.0)
	if w.d.shaman() == null:   # she may have fallen in the fight
		_sim(w, Balance.SHAMAN_RESPAWN_TIME + 3.0)
	check(m.phase == MissionWolf6.Phase.DEER and w.d.in_cutscene(), "the battle is won, but it is not over")
	check(w.d.result == 0, "nor is the mission")
	_free_world(w)


## User report 2026-12-25: after the talk the wolf stood behind her people all of a sudden.
func test_she_runs_back_after_the_talk() -> void:
	var w: Dictionary = _settled()
	var m: MissionWolf6 = w.m
	m.raged = true
	m._meet(false)
	var last: Vector3 = Vector3.INF
	var leap: float = 0.0
	var start: float = 0.0
	var t: float = 0.0
	while m.phase == MissionWolf6.Phase.TALK and t < 120.0:
		_sim(w, 0.1)
		t += 0.1
		if m.harpy.shaman() == null or w.d.shaman() == null or not w.d.shaman().in_world:
			continue
		var gap: float = w.d.shaman_distance(m.harpy.shaman().position)
		if gap < 14.0 and start == 0.0:
			start = gap   # she has stepped out before the harpy
			last = w.d.shaman().position
		if start > 0.0:
			leap = maxf(leap, w.d.shaman_distance(last))
			last = w.d.shaman().position
	check(m.phase == MissionWolf6.Phase.BATTLE and start > 0.0, "they talked (%.0f s)" % t)
	check(leap < 1.0, "she never leaps (%.1f m in a tenth of a second)" % leap)
	check(w.d.shaman_distance(m.harpy.shaman().position) >= MissionWolf6.STEP_BACK_GAP,
		"and is out of reach when the fight begins (%.0f m)" % w.d.shaman_distance(m.harpy.shaman().position))
	_free_world(w)


# --- The second half ---------------------------------------------------------------------------

## The battle is won, the deer waits.
func _after_battle(brought: Dictionary = {"followers": 30, "warriors": 26}) -> Dictionary:
	var w: Dictionary = _settled(brought)
	w.m.raged = true
	w.m._meet(false)
	w.d.skip_cutscene()
	_kill(MissionDirector.living(w.m.army).slice(MissionWolf6.ROUT_LEFT))
	_think(w, 5.0)
	w.d.skip_cutscene()
	return w


## At the totem, the deer's way left out.
func _at_the_totem(brought: Dictionary = {"followers": 30, "warriors": 26}) -> Dictionary:
	var w: Dictionary = _after_battle(brought)
	w.d.bring_back(w.d.shaman(), w.m._stand())
	_think(w)
	w.d.skip_cutscene()
	return w


func test_a_fallen_wolf_comes_back_before_it_goes_on() -> void:
	var w: Dictionary = _settled()
	var m: MissionWolf6 = w.m
	m.raged = true
	m._meet(false)
	w.d.skip_cutscene()
	_kill(MissionDirector.living(m.army).slice(MissionWolf6.ROUT_LEFT))
	_kill([w.d.shaman()])
	_sim(w, 6.0)
	check(m.phase == MissionWolf6.Phase.BATTLE and w.d.result == 0, "without her the story waits")
	_sim(w, Balance.SHAMAN_RESPAWN_TIME + 3.0)
	check(m.phase == MissionWolf6.Phase.DEER, "back at the circle, it goes on")
	_free_world(w)


func test_the_deer_leads_her_to_the_totem() -> void:
	var w: Dictionary = _after_battle()
	var m: MissionWolf6 = w.m
	check(m.guide != null and w.d.objective(MissionWolf6.GOAL_DEER) != null, "the deer is the goal")
	check(w.d.objective(MissionWolf6.GOAL_HUTS) == null, "huts not built no longer count")
	check(w.d.shaman_distance(m.guide.animal.position) < 16.0, "it stands near her")
	check(not m._stones.visible, "she has the stones")
	check(m.raiders.size() == 19, "two raids are on their way (%d)" % m.raiders.size())
	var warrior: Unit = _of(w, &"warrior")[0]
	var t: float = 0.0
	while m.phase == MissionWolf6.Phase.DEER and t < 90.0:
		w.tc.order_move([w.d.shaman(), warrior] as Array[Unit], m.guide.animal.position)
		_sim(w, 1.0)
		t += 1.0
	check(m.phase == MissionWolf6.Phase.TOTEM, "it brings her to the totem (%.0f s)" % t)
	w.d.skip_cutscene()
	check(m._stones.visible, "she puts the stones down")
	check(w.d.objective_done(MissionWolf6.GOAL_DEER) and w.d.objective(MissionWolf6.GOAL_POWER) != null, "now she needs power")
	if MissionDirector.is_alive(warrior):
		var hollow: Vector3 = w.d.cell_pos(m.sites["hollow"])
		var far: float = MissionDirector.flat_distance(warrior.position, hollow)
		_sim(w, 8.0)
		check(MissionDirector.flat_distance(warrior.position, hollow) < far - 10.0, "who came along goes back")
	_free_world(w)


## User report 2026-12-25: people stood before the deer. They run to the circle first.
func test_nobody_hides_the_deer() -> void:
	for watched in [true, false]:
		var w: Dictionary = _settled()
		var m: MissionWolf6 = w.m
		m.raged = true
		m._meet(false)
		w.d.skip_cutscene()
		_kill(MissionDirector.living(m.army).slice(MissionWolf6.ROUT_LEFT))
		_think(w, 4.0)
		check(m.phase == MissionWolf6.Phase.DEER and w.d.in_cutscene(), "the scene has begun")
		var i: int = 0
		for u in m._free_people():   # all of them right where the deer will stand
			w.d.bring_back(u, m._deer_spot() + Vector3(float(i % 6) - 2.5, 0.0, float(i / 6) - 2.5))
			i += 1
		check(i > 20, "a crowd (%d)" % i)
		m._gather()
		if watched:
			var t: float = 0.0
			while m.guide == null and t < 60.0:
				_sim(w, 0.5)
				t += 0.5
		else:
			w.d.skip_cutscene()
		check(m.guide != null, "the deer is there")
		var nearest: float = INF
		for u in m._free_people():
			nearest = minf(nearest, MissionDirector.flat_distance(u.position, m.guide.animal.position))
		check(nearest > 7.0, "nobody stands near it (%.1f m)" % nearest)
		_free_world(w)


func test_the_power() -> void:
	var w: Dictionary = _at_the_totem()
	var m: MissionWolf6 = w.m
	check(m.phase == MissionWolf6.Phase.TOTEM, "she stands at the totem")
	var people: int = m.followers().size()
	check(people > 30 and absf(m.power_rate() - (float(people + 1) * Balance.MANA_BASE_RATE + 1.0)) < 0.01,
		"her people and the totem give it (%.2f a second from %d)" % [m.power_rate(), people])
	m.power = 0.0
	_think(w, 10.0)
	check(absf(m.power - m.power_rate() * 10.0) < 4.0, "ten seconds bring that much (%.0f)" % m.power)
	w.d.bring_back(w.d.shaman(), w.d.cell_pos(m.sites["hollow"]))
	_think(w)
	var before: float = m.power
	_think(w, 5.0)
	check(m.power == before and w.d.marker_shown(), "away from it nothing comes, the way back is marked")
	w.d.bring_back(w.d.shaman(), m._stand())
	_kill(m.followers())
	m.power = 0.0
	_think(w, 10.0)
	check(w.d.result == 0 and m.power > 9.0, "alone it goes on slowly (%.0f)" % m.power)
	_kill([w.d.shaman()])
	_think(w)
	check(w.d.result == -1, "and with her it is lost")
	_free_world(w)


func test_the_raids() -> void:
	var w: Dictionary = _at_the_totem()
	var m: MissionWolf6 = w.m
	_kill(m.raiders)
	m.raids = 0
	var sizes: Array[int] = []
	for i in range(8):
		sizes.append(m._next_raid())
	check(sizes == ([8, 11, 14, 17, 20, 23, 24, 24] as Array[int]), "each a little larger, up to a limit (%s)" % [sizes])
	m.raids = 0
	m._raid_wait = 0.0
	m.power = -100000.0
	_sim(w, 8.0)
	check(m.raiders.size() == 8, "the first leaves the gate (%d)" % m.raiders.size())
	m._raid_wait = 100000.0
	var hollow: Vector3 = w.d.cell_pos(m.sites["hollow"])
	var men: Array[Unit] = m.raiders.duplicate()
	var t: float = 0.0
	while t < 160.0 and MissionDirector.living(men).all(func(u: Unit) -> bool: return MissionDirector.flat_distance(u.position, hollow) > 45.0):
		_sim(w, 2.0)
		t += 2.0
	check(t > 80.0 and t < 150.0, "two minutes later it is at the settlement (%.0f s)" % t)
	check(w.d.was_said(&"w6_raid"), "they were announced")
	_free_world(w)


## Raiders without anybody left in the settlement come for her.
func test_the_raids_turn_to_her() -> void:
	var w: Dictionary = _at_the_totem()
	var m: MissionWolf6 = w.m
	var man: Unit = m.raiders[0]
	_kill(m.raiders.slice(1))
	w.d.bring_back(man, w.d.cell_pos(m.sites["cleft"]))
	man.order_move(man.position)
	man._set_state(Unit.State.IDLE)
	m.raiders = [man]
	m._lead_raiders()
	var goal: Vector3 = man.waypoint_queue[-1]
	check(MissionDirector.flat_distance(goal, w.d.cell_pos(m.sites["totem"])) > 60.0, "near her, but he goes for the settlement")
	_kill(m.followers())
	man._set_state(Unit.State.IDLE)
	m._lead_raiders()
	check(MissionDirector.flat_distance(man.waypoint_queue[-1], w.d.shaman().position) < 6.0, "with the settlement gone he comes for her")
	_free_world(w)


## Only the script's part of it, nobody fights: without a screen the camera takes no time.
func test_the_settlement_falls_bit_by_bit() -> void:
	var w: Dictionary = _at_the_totem()
	var m: MissionWolf6 = w.m
	m.phase = MissionWolf6.Phase.JUMP
	m._last_army()
	var all: int = m._fall_all
	check(all > 30 and MissionDirector.living(m.raiders).size() == MissionWolf6.LAST_ARMY, "%d to fall, a whole army before the gaps" % all)
	_think(w, MissionWolf6.FALL_DELAY)
	check(m._falling.size() == all, "first they have to get there")
	_think(w, MissionWolf6.FALL_TIME * 0.5)
	check(absi(m._falling.size() * 2 - all) <= 4, "after half the time half of it stands (%d of %d)" % [m._falling.size(), all])
	_think(w, MissionWolf6.FALL_TIME * 0.5 + 0.3)
	check(m.followers().is_empty() and w.d.shaman() != null, "at the end nobody but her")
	_free_world(w)


func test_the_last_army_storms_in() -> void:
	var w: Dictionary = _at_the_totem()
	var m: MissionWolf6 = w.m
	m.phase = MissionWolf6.Phase.JUMP
	m._last_army()
	var hollow: Vector3 = w.d.cell_pos(m.sites["hollow"])
	var from: Array = m.raiders.map(func(u: Unit) -> float: return MissionDirector.flat_distance(u.position, hollow))
	_sim(w, 4.0)
	var nearer: int = 0
	for i in range(from.size()):
		var u: Variant = m.raiders[i]
		if not MissionDirector.is_alive(u) or MissionDirector.flat_distance(u.position, hollow) < from[i] - 8.0 \
				or m.followers().any(func(o: Unit) -> bool: return MissionDirector.flat_distance(o.position, u.position) < 4.0):
			nearer += 1   # on the way, or already at somebody's throat
	check(nearer > from.size() * 3 / 4, "they storm in (%d of %d)" % [nearer, from.size()])
	_free_world(w)


func test_the_jump() -> void:
	for watched in [true, false]:
		var w: Dictionary = _at_the_totem()
		var m: MissionWolf6 = w.m
		var hut: Building = w.d.place(MissionWolf6.HUT_SCENE, PLAYER, m.sites["hollow"])
		check(hut != null, "a hut stands")
		m.power = MissionWolf6.POWER_NEEDED
		_think(w)
		check(m.phase == MissionWolf6.Phase.JUMP and w.d.in_cutscene(), "with 1000 mana the last scene begins")
		var wolf: Unit = w.d.shaman()
		if watched:
			var t: float = 0.0
			while w.d.result == 0 and t < 90.0:
				_sim(w, 1.0)
				t += 1.0
			check(t < 60.0, "the scene comes to its end (%.0f s)" % t)
		else:
			w.d.skip_cutscene()
		check(w.d.result == 1 and m.phase == MissionWolf6.Phase.DONE, "won")
		check(m.followers().is_empty() and w.d.player.buildings.all(func(b: Building) -> bool: return not b.is_attackable()),
			"nobody and nothing is left of the settlement")
		check(MissionDirector.is_alive(wolf) and not wolf.in_world, "she alone is gone, alive")
		check(m._stones.visible and MissionDirector.flat_distance(m.harpy.shaman().position, m._stones.position) < 7.0
			and not m.harpy.shaman().in_flight(), "the harpy stands at the stones")
		check(CampaignCatalog.key_for_mission(MissionCatalog.WOLF_6) == &"wolf_6", "the win is recorded in the campaign")
		_free_world(w)


func test_nobody_picks_a_fight_in_a_truce() -> void:
	var w: Dictionary = _settled()
	var hollow: Vector3 = w.d.cell_pos(w.m.sites["hollow"])
	_truce_case(w, hollow, true)
	_truce_case(w, hollow, false)
	_free_world(w)


func _truce_case(w: Dictionary, at: Vector3, on: bool) -> void:
	w.m._truce(on)
	var foe: Unit = w.um.spawn_unit(MissionWolf6.WARRIOR_SCENE, ENEMY, at + Vector3(2, 0, 0))
	var ours: Unit = _of(w, &"warrior")[0]
	w.d.bring_back(ours, at)
	var full: int = foe.health + ours.health
	for i in range(30):
		w.um.tick_units(TICK)
		w.um.tick(TICK)
	var hurt: bool = not is_instance_valid(foe) or not is_instance_valid(ours) or foe.health + ours.health < full
	check(hurt != on, "side by side %s" % ("in peace" if on else "at each other's throats"))
	_kill([foe])
