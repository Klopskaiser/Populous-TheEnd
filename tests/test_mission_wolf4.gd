extends TestBase

## Campaign mission I.4 "Die Hintertür" (user spec 2026-12-23): the near-sighted army at the
## fords, the woodcutter, the stolen knowledge of the barracks, the alarm with its five
## minutes, the march without fog, the way out. Built without a scene like test_mission_wolf3.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")

const TICK: float = 0.1
const PLAYER: int = 0
const ENEMY: int = 1


func _make_world(brought: Dictionary = {"followers": 8, "warriors": 0}) -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldFurtwacht.MAP_ID, 1337)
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
	var mission: MissionWolf4 = MissionWolf4.new()
	mission.brought = brought
	var director: MissionDirector = MissionDirector.new()
	director.setup(mission, td, nav, tribes, um, bm, tc, gs, null)
	var fog: FogOfWar = FogOfWar.new()
	fog.setup(td.size, tribes, um, bm, true)
	director.fog = fog
	var winners: Array[int] = []
	gs.match_ended.connect(func(id: int) -> void: winners.append(id))
	director.build()
	return {"td": td, "nav": nav, "tribes": tribes, "um": um, "bm": bm, "tc": tc, "gs": gs,
		"wpm": wpm, "fog": fog, "d": director, "m": mission, "winners": winners}


func _free_world(w: Dictionary) -> void:
	w.d.free()
	w.fog.free()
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


## The mission after the talk with the woodcutter.
func _sneak_world() -> Dictionary:
	var w: Dictionary = _started_world()
	w.d.bring_back(w.d.shaman(), w.m.woodcutter.position + Vector3(3.0, 0.0, 3.0))
	_think(w)
	w.d.skip_cutscene()
	return w


func _tear_down_hall(w: Dictionary) -> void:
	w.m.hall.take_damage(999999)
	_think(w)
	w.d.skip_cutscene()


func _march_now(w: Dictionary) -> void:
	w.m.alarm_left = 0.1
	_think(w)


func _count(units: Array[Unit], kind: StringName) -> int:
	var n: int = 0
	for u in units:
		if u.unit_kind() == kind:
			n += 1
	return n


# --- The start ------------------------------------------------------------------------------

func test_the_start() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf4 = w.m
	check(m.followers().size() == 8, "the eight of the village came along")
	check(m.army().size() == 40 and _count(m.army(), &"warrior") == 30, "forty men hold the fords")
	check(m.columns[0].size() == 20 and m.columns[1].size() == 20, "half of them at each ford")
	check(MissionDirector.is_alive(m.guard) and not (m.guard in m.army()), "one guard in the right base")
	check(w.d.player.building_unlocked(&"hut") and not w.d.player.building_unlocked(&"warrior_camp"),
		"huts yes, barracks no")
	var kinds: Array[String] = []
	for b in w.d.tribes[ENEMY].buildings:
		kinds.append(String(b.asset_kind()))
	check(kinds.size() == 10, "all buildings of both bases stand (%s)" % [kinds])
	var foe: Unit = m.army()[0]
	check(foe.aggro_radius() <= MissionWolf4.AGGRO, "they attack from close by only")
	check(w.fog.sight_of(foe) <= MissionWolf4.SIGHT, "and see less far")
	check(w.fog.sight_of(w.d.shaman()) > MissionWolf4.SIGHT, "she sees as far as ever")
	_sim(w, 5.0)
	check(not m.is_alarmed() and w.d.result == 0, "nobody notices the camp")
	_free_world(w)


func test_few_followers_are_filled_up() -> void:
	var w: Dictionary = _make_world({"followers": 3, "warriors": 2})
	check(_count(w.m.followers(), &"brave") == 8 and _count(w.m.followers(), &"warrior") == 2,
		"at least eight braves")
	_free_world(w)


# --- The woodcutter and the trail --------------------------------------------------------------

func test_the_woodcutter_joins() -> void:
	var w: Dictionary = _started_world()
	var man: Unit = w.m.woodcutter
	w.d.bring_back(w.d.shaman(), man.position + Vector3(3.0, 0.0, 3.0))
	_think(w)
	check(w.d.in_cutscene() and w.d.was_said(&"w4_talk_1"), "he talks to her")
	w.d.skip_cutscene()
	check(man.tribe == w.d.player and w.m.followers().size() == 9, "and comes along")
	check(w.m.phase == MissionWolf4.Phase.SNEAK and w.d.objective_done(MissionWolf4.GOAL_WOODCUTTER),
		"the way is known")
	check(w.d.objective(MissionWolf4.GOAL_HALL).is_open() and w.d.objective(MissionWolf4.GOAL_UNSEEN).is_open(),
		"the hall, and unseen")
	_free_world(w)


## User report 2026-12-24: the talk came minutes late, because after every load he carried
## his wood to the huts of the right base, 116 m away, and was put to work there.
func test_the_woodcutter_stays_at_his_glade() -> void:
	var w: Dictionary = _make_world()
	var tm: TreeManager = TreeManager.new()
	tm.setup(w.td, w.nav)
	w.d.tree_manager = tm
	w.um.tree_manager = tm
	var glade: Vector3 = w.d.cell_pos(w.m.sites["glade"])
	for offset in [Vector2i(-6, -4), Vector2i(-7, 2), Vector2i(5, 5)]:
		tm.spawn_tree(w.m.sites["glade"] + offset, TreeResource.MAX_STAGE)
	var man: Brave = w.m.woodcutter as Brave
	man.tree_manager = tm
	man.wood_pile_manager = w.wpm
	w.d.start()
	w.d.skip_cutscene()
	var farthest: float = 0.0
	var loads: int = 0
	var carried: int = 0
	for i in range(60):
		_sim(w, 1.0)
		farthest = maxf(farthest, MissionDirector.flat_distance(man.position, glade))
		if man.carried_wood == 0 and carried > 0:
			loads += 1
		carried = man.carried_wood
	check(loads >= 2, "he fells and puts his wood down (%d loads)" % loads)
	check(farthest <= MissionWolf4.TALK_WOLF, "and never leaves the glade (%.1f m)" % farthest)
	_free_world(w)
	tm.free()


func test_the_glade_is_enough_for_the_talk() -> void:
	var w: Dictionary = _started_world()
	var glade: Vector3 = w.d.cell_pos(w.m.sites["glade"])
	w.d.bring_back(w.m.woodcutter, glade + Vector3(18.0, 0.0, 0.0))
	w.d.bring_back(w.d.shaman(), glade + Vector3(-5.0, 0.0, 0.0))
	_think(w)
	check(w.d.was_said(&"w4_talk_1"), "at the marked place he talks, wherever he stands just now")
	_free_world(w)


func test_a_dead_woodcutter_blocks_nothing() -> void:
	var w: Dictionary = _started_world()
	_kill(w.m.woodcutter)
	_think(w)
	check(w.m.phase == MissionWolf4.Phase.SNEAK and w.d.was_said(&"w4_woodcutter_dead"), "he still shows the way")
	_free_world(w)


# --- The theft -------------------------------------------------------------------------------------

func test_the_hall_gives_the_barracks_and_the_alarm() -> void:
	var w: Dictionary = _sneak_world()
	var told: Array[StringName] = []
	w.d.building_unlocked.connect(func(kind: StringName) -> void: told.append(kind))
	w.d.bring_back(w.m.followers()[0], w.m.hall.center_world() + Vector3(0.0, 0.0, -6.0))
	_kill(w.m.guard)
	_think(w)
	check(w.d.objective_done(MissionWolf4.GOAL_UNSEEN), "reached unseen")
	check(not w.m.is_alarmed(), "the dead guard alone raises no alarm")
	_tear_down_hall(w)
	check(w.m.learned and w.d.player.building_unlocked(&"warrior_camp"), "she knows how to build a barracks")
	check(told == ([&"warrior_camp"] as Array[StringName]), "the building list is told")
	check(w.d.objective_done(MissionWolf4.GOAL_HALL), "goal met")
	check(w.m.is_alarmed() and w.m.alarm_left > 295.0, "the five minutes run")
	check(w.d.objective(MissionWolf4.GOAL_ARMY).is_open(), "now the army is the goal")
	_free_world(w)


# --- The alarm ----------------------------------------------------------------------------------

func test_noticed_after_three_seconds() -> void:
	var w: Dictionary = _sneak_world()
	var brave: Unit = w.m.followers()[0]
	var home: Vector3 = brave.position
	var near: Vector3 = w.m.guard.position + Vector3(4.0, 0.0, 0.0)
	w.d.bring_back(brave, near)
	_think(w, 1.6)
	check(w.m.noticed > 0.0 and not w.m.is_alarmed(), "a glance is not enough")
	w.d.bring_back(brave, home)
	_think(w, 3.0)
	check(w.m.noticed == 0.0 and not w.m.is_alarmed(), "gone again: forgotten")
	w.d.bring_back(brave, near)
	_think(w, 4.0)
	check(w.m.is_alarmed(), "three seconds are")
	check(w.d.objective(MissionWolf4.GOAL_UNSEEN).state == MissionObjective.State.FAILED, "the side goal is lost")
	check(not w.d.player.building_unlocked(&"warrior_camp"), "nothing learned yet")
	_free_world(w)


func test_workers_raise_no_alarm() -> void:
	var w: Dictionary = _sneak_world()
	_kill(w.m.guard)
	w.d.bring_back(w.m.followers()[0], w.m.workers[0].position + Vector3(2.0, 0.0, 0.0))
	_think(w, 6.0)
	check(not w.m.is_alarmed(), "workers run, they do not call")
	_free_world(w)


func test_the_hall_still_teaches_after_an_alarm() -> void:
	var w: Dictionary = _sneak_world()
	w.m._notice()
	_sim(w, 4.0)
	var left: float = w.m.alarm_left
	check(w.m.is_alarmed() and w.d.objective(MissionWolf4.GOAL_HALL).is_open(), "alarm, the hall stays the goal")
	_tear_down_hall(w)
	check(w.m.learned and w.d.player.building_unlocked(&"warrior_camp"), "the barracks is hers all the same")
	check(w.m.alarm_left <= left and w.m.alarm_left > 0.0, "the clock is not set back")
	_free_world(w)


func test_the_hall_teaches_even_during_the_march() -> void:
	var w: Dictionary = _sneak_world()
	w.m.raise_alarm()
	_march_now(w)
	_tear_down_hall(w)
	check(w.m.marching and w.d.player.building_unlocked(&"warrior_camp"), "still hers")
	_free_world(w)


func test_the_army_grows_with_her_people() -> void:
	var w: Dictionary = _sneak_world()
	w.d.spawn_group(MissionWolf4.BRAVE_SCENE, PLAYER, w.m.sites["camp"], 100 - w.m.followers().size())
	_kill(w.m.army()[0])
	w.m.raise_alarm()
	check(w.m.army_size() == 50, "a hundred followers: fifty men in all (%d)" % w.m.army_size())
	check(w.m.army().size() == 49, "the fallen stay fallen")
	_free_world(w)


func test_the_march() -> void:
	var w: Dictionary = _sneak_world()
	w.m.raise_alarm()
	check(w.fog.is_visible(ENEMY, w.d.cell_pos(w.m.sites["camp"])) == false, "before: the camp is hidden from them")
	_march_now(w)
	check(w.m.marching, "they march")
	var foe: Unit = w.m.army()[0]
	check(foe.aggro_radius() > MissionWolf4.AGGRO and w.fog.sight_of(foe) > MissionWolf4.SIGHT, "eyes wide open")
	_sim(w, 2.0)
	check(w.fog.is_visible(ENEMY, w.d.cell_pos(w.m.sites["camp"])), "no fog for them any more")
	var before: float = foe.position.z
	_sim(w, 6.0)
	check(foe.position.z > before + 6.0, "they come south")
	_free_world(w)


# --- The end ---------------------------------------------------------------------------------------

func test_victory_and_carry_over() -> void:
	var w: Dictionary = _sneak_world()
	var m: MissionWolf4 = w.m
	_tear_down_hall(w)
	w.d.spawn_group(MissionWolf4.WARRIOR_SCENE, PLAYER, m.sites["camp"], 3)
	for u in m.army():
		_kill(u)
	_think(w)
	w.d.skip_cutscene()
	check(m.phase == MissionWolf4.Phase.LEAVE and w.d.objective_done(MissionWolf4.GOAL_ARMY), "the army is beaten")
	check(w.d.objective(MissionWolf4.GOAL_LEAVE).is_open(), "now off to the stone")
	var left_behind: Unit = m.followers()[0]
	for u in m.followers():
		if u != left_behind:
			w.d.bring_back(u, m.stone_pos + Vector3(4.0, 0.0, 4.0))
	w.d.bring_back(w.d.shaman(), m.stone_pos + Vector3(0.0, 0.0, 4.0))
	_think(w, 10.0)
	check(m.glow > 5.0 and m.phase == MissionWolf4.Phase.LEAVE, "the stone wakes")
	_think(w, 7.0)
	_play_out(w)
	check(w.d.result == 1 and w.winners == [PLAYER], "won")
	check(m.carry_over() == {"followers": 11, "warriors": 3}, "who stood there comes along: %s" % [m.carry_over()])
	_free_world(w)


## User report 2026-12-24: 280 of 600 came along.
func test_the_stone_carries_only_twenty() -> void:
	var w: Dictionary = _sneak_world()
	var m: MissionWolf4 = w.m
	_tear_down_hall(w)
	var close: Array[Unit] = w.d.spawn_group(MissionWolf4.WARRIOR_SCENE, PLAYER, m.sites["camp"], 5)
	w.d.spawn_group(MissionWolf4.BRAVE_SCENE, PLAYER, m.sites["camp"], 30)
	for u in m.army():
		_kill(u)
	_think(w)
	_play_out(w)
	check(w.d.was_said(&"w4_won_4"), "what becomes of the others is told")
	for u in m.followers():
		w.d.bring_back(u, m.stone_pos + (Vector3(3.0, 0.0, 3.0) if u in close else Vector3(7.0, 0.0, 7.0)))
	w.d.bring_back(w.d.shaman(), m.stone_pos + Vector3(0.0, 0.0, 4.0))
	_think(w, 1.0)
	var goal: MissionObjective = w.d.objective(MissionWolf4.GOAL_LEAVE)
	check(goal.count == 20 and goal.total == 20, "the goal counts to twenty (%d/%d)" % [goal.count, goal.total])
	_think(w, 16.0)
	_play_out(w)
	check(w.d.result == 1, "won")
	check(m.carry_over() == {"followers": 20, "warriors": 5}, "twenty, the closest first: %s" % [m.carry_over()])
	_free_world(w)


func test_beaten_without_the_plans() -> void:
	var w: Dictionary = _sneak_world()
	w.m.raise_alarm()
	for u in w.m.army():
		_kill(u)
	_think(w)
	check(w.m.phase == MissionWolf4.Phase.SNEAK and w.d.was_said(&"w4_won_hall"), "the hall is still missing")
	_tear_down_hall(w)
	_think(w)
	w.d.skip_cutscene()
	check(w.m.phase == MissionWolf4.Phase.LEAVE and w.d.objective(MissionWolf4.GOAL_LEAVE) != null,
		"with the plans they may leave")
	_free_world(w)


func test_lost_when_nobody_is_left() -> void:
	var w: Dictionary = _started_world()
	_kill(w.d.shaman())
	_think(w)
	check(w.d.result == 0, "she alone comes back at the circle")
	for u in w.m.followers():
		_kill(u)
	_think(w)
	check(w.d.result == -1, "nobody left: lost")
	_free_world(w)
