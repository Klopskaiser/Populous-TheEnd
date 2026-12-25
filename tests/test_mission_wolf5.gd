extends TestBase

## Campaign mission I.5 "Der Dornenring" (user spec 2026-12-24): the way out of the thorns, the
## hill that starts the harpy's army, the plans in the village, the breach, the captain on his
## knees and the question about him, the jump with thirty. Built without a scene like
## test_mission_wolf4, but with the trees: the hedges are the mission.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const RAM_SCENE: PackedScene = preload("res://scenes/units/fire_ram.tscn")

const TICK: float = 0.1
const FRAME: float = 1.0 / 30.0
const PLAYER: int = 0
const ENEMY: int = 1


func _make_world(brought: Dictionary = {"followers": 20, "warriors": 0}) -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldDornenwelt.MAP_ID, 1337)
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
	var gs: Node = GameStateScript.new()
	gs.tribes = tribes
	gs.start_win_tracking()
	var mission: MissionWolf5 = MissionWolf5.new()
	mission.brought = brought
	var director: MissionDirector = MissionDirector.new()
	director.setup(mission, td, nav, tribes, um, bm, tc, gs, tm)
	var winners: Array[int] = []
	gs.match_ended.connect(func(id: int) -> void: winners.append(id))
	director.build()
	return {"td": td, "nav": nav, "tribes": tribes, "um": um, "bm": bm, "tc": tc, "gs": gs,
		"wpm": wpm, "tm": tm, "d": director, "m": mission, "winners": winners}


func _free_world(w: Dictionary) -> void:
	w.d.free()
	w.gs.free()
	w.tc.free()
	w.bm.free()
	w.um.free()
	w.wpm.free()
	w.tm.free()


## The mission past its opening (skipped).
func _started_world(brought: Dictionary = {"followers": 20, "warriors": 0}) -> Dictionary:
	var w: Dictionary = _make_world(brought)
	w.d.start()
	w.d.skip_cutscene()
	return w


func _sim(w: Dictionary, seconds: float, step: float = TICK) -> void:
	for i in range(int(ceil(seconds / step))):
		w.um.tick_units(step)
		w.um.tick(step)
		w.bm.tick(step)
		w.d.tick(step)
		w.d.advance(step)


func _think(w: Dictionary, seconds: float = 1.0) -> void:
	w.nav.refresh_islands()
	for i in range(int(ceil(seconds / TICK))):
		w.d.tick(TICK)


func _climb_hill(w: Dictionary) -> void:
	w.d.bring_back(w.d.shaman(), w.d.cell_pos(w.m.sites["hill"]))
	_think(w)
	w.d.skip_cutscene()


## A gap in the magic ring at its southern end, as a ram would leave it.
func _open_ring(w: Dictionary) -> void:
	var at: Vector3 = w.d.cell_pos(w.m.sites["ring_south"] + Vector2i(0, -7))
	for bush: TreeResource in w.tm.thorns_near(at, 6.5, at):
		w.tm._remove_tree(bush)   # no axe fells them
	_think(w)


func _kill_army(w: Dictionary) -> void:
	for u: Unit in w.m.fighters():
		u.garrison_housed = false
		u.take_damage(999999)
	_think(w)
	check(w.d.in_cutscene(), "the end of the battle is shown")
	w.d.skip_cutscene()


func test_the_start() -> void:
	var w: Dictionary = _started_world({"followers": 280, "warriors": 4})
	var m: MissionWolf5 = w.m
	check(m.followers().size() == 20, "twenty come along at most, however old the campaign state (%d)" % m.followers().size())
	check(m.followers().filter(func(u: Unit) -> bool: return u.unit_kind() == &"warrior").size() == 4, "her warriors too")
	check(w.d.objective(MissionWolf5.GOAL_WAY) != null and w.d.objective(MissionWolf5.GOAL_HILL) != null, "way and hill are the first goals")
	check(not w.d.player.building_unlocked(&"workshop") and w.d.player.building_unlocked(&"warrior_camp"), "no workshop yet")
	check(m.huts.size() == 5 and m.towers.size() == 2 and m.barracks != null and m.temple != null and m.lodge != null, "the camp stands")
	for i in range(m.huts.size()):
		var hut: Hut = m.huts[i]
		check(hut.upgrade_stage == Balance.HUT_MAX_UPGRADE_STAGE and hut.crew_count() == MissionWolf5.HUT_CREWS[i], "hut %d is full grown and manned" % (i + 1))
		check(hut.rally_training_building() == (m.temple if i == 4 else m.barracks), "its braves go straight into training")
	for tower in m.towers:
		check(tower.crew_count() == 2, "two fire warriors on the tower")
	check(m.army_size() == MissionWolf5.ARMY_START, "fifty people in the camp (%d)" % m.army_size())
	check(w.tribes[ENEMY].housing_capacity() == MissionWolf5.ARMY_FULL, "room for three hundred")
	check(MissionCatalog.WOLF_5 in MissionCatalog.ids(), "the campaign menu offers it")
	check(CampaignCatalog.key_for_mission(MissionCatalog.WOLF_5) == &"wolf_5", "a win is recorded, so mission 6 can ask for it")
	_free_world(w)
	w = _make_world({"followers": 1, "warriors": 0})
	check(w.m.followers().size() == MissionWolf5.MIN_PEOPLE, "never fewer than twelve")
	_free_world(w)


func test_the_army_grows_from_the_hill_on() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf5 = w.m
	# Labels from before the thorns grew, as right after loading: the ring is no less closed.
	w.nav._islands_computed_ms = Time.get_ticks_msec()
	w.nav._run_label.fill(0)
	w.nav._islands_dirty = true
	check(w.nav.same_island(w.d.cell_pos(m.sites["ring_south"]), w.d.cell_pos(m.sites["muster"])), "stale labels say it is open")
	for i in range(20):
		w.d.tick(TICK)
	check(m.phase == MissionWolf5.Phase.WILDS, "but nobody has broken in")
	_sim(w, 40.0)
	check(m.army_size() == 50 and not m.growing, "before the hill nobody joins them (%d)" % m.army_size())
	var brave: Unit = m.followers()[0]
	w.d.bring_back(brave, w.d.cell_pos(m.sites["hill"]))
	_think(w)
	check(not m.growing, "a follower on the hill does not start it")
	_climb_hill(w)
	check(m.phase == MissionWolf5.Phase.SIEGE and m.growing, "she does")
	check(w.d.objective_done(MissionWolf5.GOAL_HILL), "the hill is climbed")
	check(w.d.objective(MissionWolf5.GOAL_PLANS) != null and w.d.objective(MissionWolf5.GOAL_RING) != null, "village and ring are the next goals")
	_sim(w, 90.0)
	var grown: int = m.army_size() - 50
	check(grown >= 12 and grown <= 24, "about fourteen a minute (%d in 90 s)" % grown)
	check(w.d.bar_text.begins_with("Das Heer der Harpie wächst"), "the bar says so: %s" % w.d.bar_text)
	var archers: int = m.fighters().filter(func(u: Unit) -> bool: return u.unit_kind() == &"firewarrior").size()
	check(archers > 13 and archers < m.fighters().size() / 2, "a third of them shoot (%d of %d)" % [archers, m.fighters().size()])
	check(m.phase == MissionWolf5.Phase.SIEGE, "the ring still holds")
	_free_world(w)


func test_the_plans_may_be_found_first() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf5 = w.m
	w.d.bring_back(m.followers()[0], w.d.cell_pos(m.sites["old_workshop"] + Vector2i(0, 6)))
	_think(w)
	check(m.has_plans and w.d.objective_done(MissionWolf5.GOAL_PLANS), "a follower finds the plans before the hill")
	check(w.d.in_cutscene(), "shown in a scene")
	w.d.skip_cutscene()
	check(w.d.player.building_unlocked(&"workshop"), "the workshop can be built")
	check(not m.growing, "and the army still sleeps")
	var shop: Workshop = w.d.place(WORKSHOP_SCENE, PLAYER, m.sites["yard"]) as Workshop
	check(shop.product_kinds() == ([&"fireram"] as Array[StringName]), "it builds rams only: %s" % [shop.product_kinds()])
	w.d.player.set_produces(&"siege", true)
	check(shop.pick_product() == &"fireram" and not w.d.player.produces(&"siege"), "no switch brings the catapult back")
	_think(w)
	check(w.d.objective(MissionWolf5.GOAL_RAM).count == 1, "half of the goal")
	w.d.bring_back(m.followers()[1], w.d.cell_pos(m.sites["ring_south"]))
	_think(w)
	check(w.d.was_said(&"w5_ring"), "at the ring she says that it takes something new")
	w.um.spawn_unit(RAM_SCENE, PLAYER, w.d.cell_pos(m.sites["yard"] + Vector2i(0, 9)))
	_think(w)
	check(m.has_ram and w.d.objective_done(MissionWolf5.GOAL_RAM), "with the ram it is reached")
	_free_world(w)


func test_breach_battle_and_the_captain() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf5 = w.m
	_open_ring(w)
	check(m.phase == MissionWolf5.Phase.BATTLE and m.growing, "a breach before the hill starts the army and the battle")
	check(w.d.objective(MissionWolf5.GOAL_HILL) == null and w.d.objective_done(MissionWolf5.GOAL_RING), "the hill is off the list")
	check(m._sortie.size() > 5 and m._sortie.size() < m.fighters().size() / 2, "a part of them runs out (%d)" % m._sortie.size())
	# The captain falls to his knees while the battle goes on.
	var captain: Unit = m.captain
	captain.take_damage(100)
	check(captain.health == MissionWolf5.CAPTAIN_HP - 100 and not captain.at_mercy, "he fights like anybody")
	captain.take_damage(999999)
	check(captain.at_mercy and captain.state == Unit.State.SIT and captain.health == 1, "beaten he kneels")
	check(not captain.is_targetable(), "nobody goes for him any more")
	captain.take_damage(50)
	captain.ignite(captain.position + Vector3.RIGHT)
	_sim(w, 3.0)
	check(MissionDirector.is_alive(captain) and captain.state == Unit.State.SIT, "nothing hurts him, he stays down")
	_kill_army(w)
	check(m.phase == MissionWolf5.Phase.TALK and w.d.objective_done(MissionWolf5.GOAL_ARMY), "no soldier left: beaten")
	_sim(w, 35.0)
	check(m.fighters().is_empty(), "nobody is trained any more (%d)" % m.fighters().size())
	check(not w.d.in_cutscene(), "he talks to her only")
	w.d.bring_back(w.d.shaman(), captain.position + Vector3(4.0, 0.0, 4.0))
	_think(w)
	check(w.d.in_cutscene(), "she is there: he talks")
	w.d.skip_cutscene()
	check(not w.d.in_choice() and not w.d.in_cutscene(), "nothing to decide yet")
	_sim(w, 3.0)
	check(captain.at_mercy and captain.state == Unit.State.SIT, "he waits on his knees")
	check(m._hinted and w.d.objective(MissionWolf5.GOAL_FORESTER) != null, "he has sent her to the lodge")
	w.d.bring_back(w.d.shaman(), m.lodge.center_world() + Vector3(0.0, 0.0, 5.0))
	_think(w)
	check(m.phase == MissionWolf5.Phase.TALK and not m.has_forester, "standing before the lodge gives nothing")
	m.lodge.take_damage(999999)
	_think(w)
	check(m.has_forester and w.d.objective_done(MissionWolf5.GOAL_FORESTER), "torn down it holds the plans")
	check(w.d.in_cutscene(), "and she sees that he lied")
	# The scene plays: he runs, she comes after him and stands before him.
	var wolf: Unit = w.d.shaman()
	var knelt: Vector3 = captain.position
	var pace: float = wolf.speed
	var before: Vector3 = wolf.position
	var jumps: int = 0
	var fastest: float = 0.0
	for i in range(3600):
		if w.d.in_choice():
			break
		_sim(w, FRAME, FRAME)   # as fine as the game: a coarse step loses metres at every waypoint
		if MissionDirector.flat_distance(wolf.position, before) > 1.5:
			jumps += 1
		before = wolf.position
		fastest = maxf(fastest, wolf.speed)
	check(w.d.was_said(&"w5_lodge_2") and w.d.was_said(&"w5_flight") and w.d.was_said(&"w5_beg_lie"), "the lie, the report, his excuse")
	check(w.d.in_choice(), "only now the player decides")
	check(MissionDirector.flat_distance(captain.position, knelt) > 10.0, "he got away a bit (%.1f m)" % MissionDirector.flat_distance(captain.position, knelt))
	check(captain.state == Unit.State.SIT and MissionDirector.is_alive(captain), "he kneels again")
	check(w.d.shaman_distance(captain.position) <= MissionWolf5.CHASE_BESIDE * 2.0, "she stands beside him (%.1f m)" % w.d.shaman_distance(captain.position))
	check(jumps == 1 and fastest >= MissionWolf5.CHASE_SPEED, "she comes into the picture once and runs the rest (%d)" % jumps)
	check(is_equal_approx(wolf.speed, pace), "and walks at her own speed again")
	w.d.choose(1)
	w.d.skip_cutscene()
	check(w.d.answer(MissionWolf5.QUESTION) == MissionWolf5.SPARE, "spared")
	var from: Vector3 = captain.position
	_think(w)
	check(m.phase == MissionWolf5.Phase.LEAVE, "then she takes up the scent")
	_sim(w, 4.0)
	check(MissionDirector.is_alive(captain) and MissionDirector.flat_distance(captain.position, from) > 3.0, "he runs away")
	check(not captain.is_targetable(), "unharmed")
	_free_world(w)


func test_the_captain_dies_and_thirty_jump() -> void:
	var w: Dictionary = _started_world({"followers": 20, "warriors": 5})
	var m: MissionWolf5 = w.m
	_open_ring(w)
	_kill_army(w)
	check(m.captain.at_mercy, "the last one gives up")
	m.lodge.take_damage(999999)
	_think(w)
	check(m.has_forester, "torn down before he talks the lodge gives its plans too")
	w.d.bring_back(w.d.shaman(), m.captain.position + Vector3(4.0, 0.0, 4.0))
	_think(w)
	check(w.d.in_cutscene(), "he talks all the same")
	w.d.skip_cutscene()
	check(w.d.in_choice(), "with nothing left to lie about he runs at once, skipping stops at the question")
	check(w.d.shaman_distance(m.captain.position) <= MissionWolf5.CHASE_BESIDE * 2.0 and m.captain.state == Unit.State.SIT, "caught, also when skipped")
	check(not w.d.was_said(&"w5_captain_5") and not m._lied, "no stone offered")
	w.d.choose(0)
	w.d.skip_cutscene()
	check(not MissionDirector.is_alive(m.captain) and w.d.answer(MissionWolf5.QUESTION) == MissionWolf5.KILL, "killed")
	_think(w)
	w.d.skip_cutscene()
	check(m.phase == MissionWolf5.Phase.LEAVE and w.d.objective(MissionWolf5.GOAL_LEAVE) != null, "gather at the pits")
	w.d.bring_back(w.d.shaman(), m.pits)
	_think(w, 3.0)
	check(m.gathering == 0.0 and m.gathered().is_empty(), "alone she does not leave while others live")
	w.d.spawn_group(MissionWolf5.BRAVE_SCENE, PLAYER, w.nav.world_to_cell(m.pits), 60)
	_think(w, 3.0)
	check(m.gathering > 0.0 and m.gathered().size() == MissionWolf5.CARRIES, "thirty at most (%d)" % m.gathered().size())
	w.d.bring_back(w.d.shaman(), w.d.cell_pos(m.sites["muster"]))
	_think(w)
	check(m.gathering == 0.0, "away from the pits it stops")
	w.d.bring_back(w.d.shaman(), m.pits)
	_think(w, MissionWolf5.GATHER_TIME + 2.0)
	check(m.phase == MissionWolf5.Phase.DONE, "they jump")
	w.d.skip_cutscene()
	check(w.d.result == 1 and w.winners == ([PLAYER] as Array[int]), "won")
	check(m.carry_over()["followers"] == MissionWolf5.CARRIES, "handed on: %s" % [m.carry_over()])
	check(m.victory_text().begins_with("30 Anhänger"), m.victory_text())
	_free_world(w)


func test_defeat_and_a_lone_wolf() -> void:
	var w: Dictionary = _started_world()
	for u: Unit in w.m.followers():
		u.take_damage(999999)
	_think(w)
	check(w.d.result == -1, "before the breach nobody is left to build the ram: lost")
	_free_world(w)
	w = _started_world()
	_open_ring(w)
	for u: Unit in w.m.followers():
		u.take_damage(999999)
	_think(w, 4.0)
	check(w.d.result == 0, "after it she alone may go on")
	check(w.m._sortie.size() > 25, "and all of them come for her (%d)" % w.m._sortie.size())
	var ram: Unit = w.um.spawn_unit(load("res://scenes/units/fire_ram.tscn"), 0, w.m.breach)
	check(not MissionWolf5.is_prey(ram) and w.m.intruder_near(w.m.breach, INF) == w.d.shaman(),
		"a ram nobody drives does not draw them away from her")
	w.d.shaman().take_damage(999999)
	_think(w)
	check(w.d.result == -1, "she too: lost")
	_free_world(w)


## The captain is dead before he can talk: she thinks of the lodge herself.
func test_without_the_captain_the_lodge_is_still_a_goal() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf5 = w.m
	_open_ring(w)
	m.captain.spare_life = false
	m.captain.take_damage(999999)
	_kill_army(w)
	check(w.d.objective(MissionWolf5.GOAL_FORESTER) != null and w.d.objective(MissionWolf5.GOAL_CAPTAIN) == null, "the lodge is the goal")
	m.lodge.take_damage(999999)
	_think(w)
	check(m.has_forester and w.d.in_cutscene(), "it holds the plans")
	w.d.skip_cutscene()
	_think(w)
	check(m.phase == MissionWolf5.Phase.LEAVE and not w.d.was_said(&"w5_lodge_1"), "nobody lied to her")
	_free_world(w)


## He offers the stone, but something takes him before she has looked: the lie comes out, nobody runs.
func test_the_liar_is_gone_when_the_lodge_falls() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf5 = w.m
	_open_ring(w)
	_kill_army(w)
	w.d.bring_back(w.d.shaman(), m.captain.position + Vector3(4.0, 0.0, 4.0))
	_think(w)
	w.d.skip_cutscene()
	m.captain.strike_down()
	m.lodge.take_damage(999999)
	_think(w)
	check(w.d.was_said(&"w5_lodge_1") or w.d.in_cutscene(), "she finds the plans")
	w.d.skip_cutscene()
	check(not w.d.in_choice() and w.d.answer(MissionWolf5.QUESTION) == &"", "nobody left to decide about")
	_think(w)
	check(m.phase == MissionWolf5.Phase.LEAVE, "she goes on")
	_free_world(w)


## No hut fits into the landing before thorns are cleared (user spec 2026-12-24).
func test_the_landing_is_too_tight_to_build() -> void:
	var w: Dictionary = _started_world()
	var at: Vector2i = w.m.sites["landing"]
	var home: Vector3 = w.d.shaman().position
	var plots: int = 0
	w.nav.refresh_islands()
	for z in range(-14, 15):
		for x in range(-14, 15):
			for turn in range(4):
				var cell: Vector2i = at + Vector2i(x, z)
				if w.nav.is_cell_free_ground(cell) and w.nav.same_island(w.d.cell_pos(cell), home) \
						and w.tc.can_place_at(cell, Balance.HUT_FOOTPRINT, turn):
					plots += 1
	check(plots == 0, "no clear plot for a hut in the landing (%d)" % plots)
	for u: Unit in w.m.followers():
		check(w.nav.same_island(u.position, home), "everybody stands inside with her (%s, she %s)" % [u.position, home])
	_free_world(w)


## A deadly blow in mid-air: he lands first, then he kneels.
func test_a_spared_unit_kneels_after_its_fall() -> void:
	var w: Dictionary = _started_world()
	var captain: Unit = w.m.captain
	captain.throw_airborne(Vector3(0.0, 9.0, 0.0))
	captain.take_damage(999999)
	check(captain.at_mercy and not captain.doomed and captain.state == Unit.State.THROWN, "he flies on, alive")
	for i in range(80):
		w.um.tick_units(TICK)
		captain.kneel()
	check(MissionDirector.is_alive(captain) and captain.state == Unit.State.SIT, "and kneels where he comes down (%s)" % Unit.State.keys()[captain.state])
	# The same for the bruises of the tumble itself, which are no blow.
	captain.at_mercy = false
	captain.rise_from_mercy()
	captain._set_state(Unit.State.IDLE)
	captain.start_roll(Vector3(2.0, 0.0, 0.0), 3.0, 2.0)
	for i in range(80):
		w.um.tick_units(TICK)
	check(MissionDirector.is_alive(captain) and captain.at_mercy, "a deadly tumble brings him to his knees as well")
	_free_world(w)


## Every line the mission speaks is in its list.
func test_every_spoken_line_exists() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/missions/mission_wolf_5.gd")
	var lines: Dictionary = MissionWolf5.new().lines()
	var regex: RegEx = RegEx.create_from_string("&\"(w5_[a-z0-9_]+)\"")
	for hit in regex.search_all(source):
		var id: StringName = StringName(hit.get_string(1))
		check(lines.has(id) or id == MissionWolf5.QUESTION, "line %s" % id)
