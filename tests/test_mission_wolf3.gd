extends TestBase

## Campaign mission I.3 "Unter eigenem Dach" (user spec 2026-12-23): who stands there at the
## start, the village goals, the patrol with its rests in plain sight, the signal fire, the
## mirror and the farewell with eight braves. Built without a scene like test_mission_wolf2.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")

const TICK: float = 0.1
const PLAYER: int = 0
const ENEMY: int = 1


func _make_world(brought: Dictionary = {"followers": 12, "warriors": 2}) -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldNebeltal.MAP_ID, 1337)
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
	var mission: MissionWolf3 = MissionWolf3.new()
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


## Huts and people as the first goals ask for.
func _fill_village(w: Dictionary) -> void:
	var village: Vector2i = w.m.sites["village"]
	for i in range(MissionWolf3.HUTS):
		w.d.place(HUT_SCENE, PLAYER, village + Vector2i(-16 + i * 7, -12))
	w.d.spawn_group(BRAVE_SCENE, PLAYER, village, MissionWolf3.FOLLOWERS - w.m.followers().size())


## The mission in its hunt, every cutscene skipped.
func _hunt_world(brought: Dictionary = {"followers": 12, "warriors": 2}) -> Dictionary:
	var w: Dictionary = _make_world(brought)
	w.d.start()
	w.d.skip_cutscene()
	_fill_village(w)
	_think(w)
	w.d.skip_cutscene()
	return w


func _count(units: Array[Unit], kind: StringName) -> int:
	var n: int = 0
	for u in units:
		if u.unit_kind() == kind:
			n += 1
	return n


# --- The start ----------------------------------------------------------------------------

func test_at_least_four_braves_at_the_start() -> void:
	for entry in [[{"followers": 1, "warriors": 0}, 4, 0], [{"followers": 6, "warriors": 6}, 4, 6],
			[{"followers": 10, "warriors": 3}, 7, 3], [{"followers": 28, "warriors": 0}, 28, 0]]:
		var w: Dictionary = _make_world(entry[0])
		check(_count(w.m.followers(), &"brave") == entry[1], "%s: %d braves" % [entry[0], entry[1]])
		check(_count(w.m.followers(), &"warrior") == entry[2], "%s: %d warriors" % [entry[0], entry[2]])
		_free_world(w)


func test_people_come_from_the_last_mission() -> void:
	var before: String = CampaignProgress.path
	CampaignProgress.path = "user://campaign_test_wolf3.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CampaignProgress.path))
	CampaignProgress.reset_cache()
	var direct: Dictionary = _make_world({})
	check(direct.m.followers().size() == MissionWolf3.DEFAULT_FOLLOWERS, "started directly: a dozen")
	_free_world(direct)
	CampaignProgress.mark_completed(&"wolf_2")
	CampaignProgress.set_carry(&"wolf_2", {"followers": 9, "warriors": 4})
	var w: Dictionary = _make_world({})
	check(_count(w.m.followers(), &"brave") == 5 and _count(w.m.followers(), &"warrior") == 4,
		"the saved of I.2 stand there")
	_free_world(w)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CampaignProgress.path))
	CampaignProgress.path = before
	CampaignProgress.reset_cache()


func test_world_and_limits() -> void:
	var w: Dictionary = _make_world()
	check(w.d.player.building_unlocked(&"hut"), "huts may be built")
	check(not w.d.player.building_unlocked(&"warrior_camp"), "no barracks yet")
	check(w.d.player.spells.size() == 1, "the fireball is still her only spell")
	check(MissionDirector.stands(w.m.circle) and MissionDirector.stands(w.m.totem), "circle and totem stand")
	check(w.d.tribes[ENEMY].units.is_empty(), "no enemy in the valley")
	check(MissionCatalog.weather(MissionCatalog.WOLF_3) == &"fog", "it begins in the fog")
	w.d.start()
	w.d.skip_cutscene()
	_sim(w, 3.0)
	check(w.m.phase == MissionWolf3.Phase.VILLAGE and w.d.result == 0, "the village phase runs")
	_free_world(w)


# --- The village ----------------------------------------------------------------------------

func test_village_goals() -> void:
	var w: Dictionary = _make_world()
	w.d.start()
	w.d.skip_cutscene()
	_think(w)
	check(w.d.objective(MissionWolf3.GOAL_PEOPLE).count == 12, "the people are counted without her")
	var village: Vector2i = w.m.sites["village"]
	var site: Building = w.tc.place_building(w.d.player, HUT_SCENE, village + Vector2i(-16, 6))
	check(site != null, "a hut can be placed")
	_think(w)
	check(w.d.objective(MissionWolf3.GOAL_HUTS).count == 0, "a building site is no hut yet")
	_fill_village(w)
	_think(w)
	check(w.d.objective_done(MissionWolf3.GOAL_HUTS) and w.d.objective_done(MissionWolf3.GOAL_PEOPLE), "both goals are met")
	check(w.m.phase == MissionWolf3.Phase.SIGHTED and w.d.in_cutscene(), "and the patrol appears")
	check(w.m.patrol.size() == 7, "six warriors and one for the two brought along")
	_free_world(w)


# --- The patrol -------------------------------------------------------------------------------

func test_the_patrol_rests_in_plain_sight() -> void:
	var w: Dictionary = _hunt_world()
	var m: MissionWolf3 = w.m
	check(m.phase == MissionWolf3.Phase.HUNT and m.fires.size() == 3, "the hunt is on, three fires burn")
	_think(w)
	for i in range(3):
		check(w.fog.is_visible(PLAYER, m.fires[i]), "rest %d lies in plain sight from the start" % (i + 1))
	check(w.fog.is_visible(PLAYER, m.signal_pos), "so does the signal fire")
	check(w.d.marker_pos.distance_to(m.fires[0]) < 5.0, "the marker is over the first rest")
	# The way to the first rest, then the rest itself.
	for i in range(80):
		if m.is_resting():
			break
		_sim(w, 1.0)
	check(m.is_resting() and WorldNebeltal.TRAIL[m.leg] == &"rest_1", "they rest at the first fire")
	var spots: Array[Vector3] = []
	_sim(w, 6.0)
	for u in m.patrol:
		spots.append(u.position)
		check(MissionDirector.flat_distance(u.position, m.fires[0]) < 9.0, "all of them sit by the fire")
	_sim(w, 10.0)
	for i in range(spots.size()):
		check(MissionDirector.flat_distance(m.patrol[i].position, spots[i]) < 2.0, "and stay there")
	_sim(w, 12.0)
	check(not m.is_resting() and m.leg > 1, "then they march on")
	check(w.d.marker_pos.distance_to(m.fires[1]) < 5.0, "the marker moves to the next rest")
	check(w.d.bar_share > 0.1 and w.d.bar_share < 0.6, "the bar shows how far they are (%.2f)" % w.d.bar_share)
	_free_world(w)


func test_whoever_is_attacked_stands_and_fights() -> void:
	var w: Dictionary = _hunt_world()
	var m: MissionWolf3 = w.m
	_sim(w, 3.0)
	var first: Unit = m.patrol[0]
	var braves: Array[Unit] = []
	for u in m.followers():
		if u.unit_kind() == &"brave" and u.in_world and u.state != Unit.State.GARRISON and braves.size() < 4:
			w.d.bring_back(u, first.position + Vector3(2.0, 0.0, 0.5 * float(braves.size()) - 2.0))
			braves.append(u)
	w.tc.order_attack(braves, first)
	_sim(w, 1.0)
	check(braves.size() == 4 and first.state == Unit.State.ATTACK, "it stops to fight")
	check(w.d.was_said(&"w3_engaged"), "and the captain calls out")
	for u in braves:
		_kill(u)
	_sim(w, 3.0)
	check(first.state == Unit.State.MOVE and m.phase == MissionWolf3.Phase.HUNT, "the fight won, it marches on")
	_free_world(w)


func test_the_signal_fire_loses_the_mission() -> void:
	var w: Dictionary = _hunt_world()
	w.d.bring_back(w.m.patrol[0], w.m.signal_pos + Vector3(2.0, 0.0, 0.0))
	_think(w)
	_play_out(w)
	check(w.d.result == -1, "one man at the signal fire is enough")
	_free_world(w)


# --- The mirror and the farewell ----------------------------------------------------------------

func test_mirror_during_the_hunt() -> void:
	var w: Dictionary = _hunt_world()
	w.d.bring_back(w.d.shaman(), w.m.totem.center_world() + Vector3(0.0, 0.0, 9.0))
	_think(w, 2.5)
	check(w.m.mirror_seen and w.d.in_cutscene() and w.d._cut_freeze, "the world holds its breath")
	w.d.skip_cutscene()
	check(w.m.phase == MissionWolf3.Phase.HUNT, "then the hunt goes on")
	_think(w)
	check(not w.d.in_cutscene(), "she sees it once")
	_free_world(w)


func _beat_patrol(w: Dictionary) -> void:
	for u in w.m.patrol:
		_kill(u)
	_think(w)


func test_farewell_with_eight_braves() -> void:
	var w: Dictionary = _hunt_world()
	var m: MissionWolf3 = w.m
	# Warriors stand nearest to the totem: they stay behind all the same.
	for u in m.followers():
		if u.unit_kind() == &"warrior":
			w.d.bring_back(u, m.totem.center_world() + Vector3(4.0, 0.0, 6.0))
	_beat_patrol(w)
	check(w.d.objective_done(MissionWolf3.GOAL_PATROL) and w.d.objective_done(MissionWolf3.GOAL_UNHARMED),
		"the patrol is beaten without a loss")
	_think(w)
	check(w.d.was_said(&"w3_stay_1"), "the people ask her to stay")
	w.d.skip_cutscene()
	check(w.d.marker_pos.distance_to(m.totem.center_world()) < 1.0, "the marker is over the totem")
	w.d.bring_back(w.d.shaman(), m.totem.center_world() + Vector3(0.0, 0.0, 5.0))
	_think(w, 2.5)
	check(m.mirror_seen, "the mirror is never missed")
	_play_out(w)
	_think(w)
	check(m.phase == MissionWolf3.Phase.DONE, "then she leaves")
	check(m.companions.size() == 8 and _count(m.companions, &"brave") == 8, "eight go with her, all braves")
	_play_out(w)
	check(w.d.result == 1 and w.winners == [PLAYER], "won")
	check(m.carry_over() == {"followers": 8, "warriors": 0}, "eight braves go into the next mission")
	for u in m.companions:
		check(not u.in_world, "gone with her")
	_free_world(w)


func test_companions_come_out_of_the_huts() -> void:
	var w: Dictionary = _hunt_world({"followers": 4, "warriors": 0})
	var m: MissionWolf3 = w.m
	var left: Array[Unit] = []
	for u in m.followers():
		left.append(u)
	for hut in m.huts():
		for i in range(2):
			hut.admit_crew(left.pop_back())
	for i in range(left.size() - 1):
		_kill(left[i])
	check(m.followers().size() == 11, "ten in the huts, one outside")
	check(m.choose_companions().size() == 8, "enough come out to go with her")
	_free_world(w)


func test_side_goal_and_her_own_death() -> void:
	var w: Dictionary = _hunt_world()
	_kill(w.d.shaman())
	_think(w)
	check(w.d.result == 0, "she falls: the circle gives her back")
	check(w.d.objective(MissionWolf3.GOAL_UNHARMED).is_open(), "her own death is no lost follower")
	_kill(w.m.followers()[0])
	_think(w)
	check(w.d.objective(MissionWolf3.GOAL_UNHARMED).state == MissionObjective.State.FAILED, "a follower is")
	_sim(w, Balance.SHAMAN_RESPAWN_TIME + 3.0)
	check(w.d.shaman() != null and w.d.was_said(&"w3_reborn"), "she is back")
	_free_world(w)


func test_lost_without_followers() -> void:
	var w: Dictionary = _make_world()
	w.d.start()
	w.d.skip_cutscene()
	for u in w.m.followers():
		_kill(u)
	_think(w)
	check(w.d.result == -1, "nobody left: lost")
	_free_world(w)


func test_bar_of_the_display() -> void:
	var w: Dictionary = _hunt_world()
	var hud: MissionHud = MissionHud.new()
	hud.setup(w.d)
	hud._ready()
	check(not hud._bar_box.visible, "no bar before the mission sets it")
	w.d.set_bar("Weg", 0.4)
	check(hud._bar_box.visible and is_equal_approx(hud._bar.value, 0.4), "the bar is up")
	w.d.objectives_changed.emit()
	check(is_instance_valid(hud._bar) and hud._goal_box.get_child(-1) == hud._bar_box, "it stays below the goals")
	w.d.clear_bar()
	check(not hud._bar_box.visible, "and goes away")
	hud.free()
	_free_world(w)
