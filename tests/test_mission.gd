extends TestBase

## Campaign missions (user spec 2026-12-20): the mission mode of MatchConfig, the
## director's goals, lines and cutscenes, and mission I.1 "Gejagt" from the opening to
## the totem. The world is built without a scene (like test_survival): GameState is an
## own instance, time is stepped by hand.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")

const TICK: float = 0.1
const PLAYER: int = 0
const ENEMY: int = 1


func _make_world(with_trees: bool = false) -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldDornwildnis.MAP_ID, 1337)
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
	var gs: Node = GameStateScript.new()
	gs.tribes = tribes
	gs.start_win_tracking()
	for tribe in tribes:
		tribe.set_spells(Spell.create_player_set())
	var mission: MissionWolf1 = MissionWolf1.new()
	var director: MissionDirector = MissionDirector.new()
	var tm: TreeManager = null
	if with_trees:   # the forest, as Main puts it down before the mission builds
		tm = TreeManager.new()
		tm.setup(td, nav)
		tm.spawn_trees(600, 1337)
	var am: AnimalManager = AnimalManager.new()
	am.setup(td, nav, um, bm, tm, 1337)
	director.setup(mission, td, nav, tribes, um, bm, tc, gs, tm)
	var winners: Array[int] = []
	gs.match_ended.connect(func(id: int) -> void: winners.append(id))
	return {"td": td, "nav": nav, "tribes": tribes, "um": um, "bm": bm, "tc": tc, "gs": gs,
		"wpm": wpm, "d": director, "m": mission, "winners": winners, "tm": tm, "am": am}


func _free_world(w: Dictionary) -> void:
	w.d.free()
	w.am.free()
	w.gs.free()
	w.tc.free()
	w.bm.free()
	w.um.free()
	w.wpm.free()
	if w.tm != null:
		w.tm.free()


## World with the mission built, both hunts behind her and the hunters on her track: she
## stands in her den, the flight begins.
func _started_world() -> Dictionary:
	var w: Dictionary = _hungry_world()
	for i in range(2):
		_kill_quarry(w)
		_play_out(w)
	return w


## World with the mission built and the opening cutscene played to its end.
func _hungry_world() -> Dictionary:
	var w: Dictionary = _make_world()
	w.d.build()
	w.d.start()
	_play_out(w)
	return w


## The wolf strikes the marked deer down (from where she stands).
func _kill_quarry(w: Dictionary) -> void:
	w.am.hurt(w.m.quarry, 999999, _wolf(w))
	_think(w)


## Steps lines and cutscenes until nothing is left to show.
func _play_out(w: Dictionary) -> void:
	for i in range(4000):
		if not w.d.in_cutscene() and w.d._line_queue.is_empty() and not w.d._line_active:
			return
		w.d.advance(0.25)


func _sim(w: Dictionary, seconds: float) -> void:
	var steps: int = int(ceil(seconds / TICK))
	for i in range(steps):
		w.um.tick_units(TICK)
		w.um.tick(TICK)
		w.bm.tick(TICK)
		w.d.tick(TICK)
		w.d.advance(TICK)


## Only the mission's own step (no fighting): enough for its decisions.
func _think(w: Dictionary, seconds: float = 1.0) -> void:
	var steps: int = int(ceil(seconds / TICK))
	for i in range(steps):
		w.d.tick(TICK)


func _put(unit: Unit, pos: Vector3) -> void:
	unit.position = pos
	unit.waypoint_queue.clear()


func _wolf(w: Dictionary) -> Unit:
	return w.tribes[PLAYER].shaman


## Kills the village guard for good: the towers first, so their crews are in the world.
func _kill_village_guard(w: Dictionary) -> void:
	for tower in w.m.gate_towers:
		tower.take_damage(999999)
	for i in range(3):
		w.bm.tick(TICK)
	for u in w.m.village_guard:
		if MissionDirector.is_alive(u):
			u.garrison_housed = false
			u.take_damage(999999)


# --- Catalog and match configuration ---------------------------------------------------

func test_mission_config() -> void:
	var config: MatchConfig = MatchConfig.mission(MissionCatalog.WOLF_1)
	check(config.mode == MatchConfig.Mode.MISSION, "the mode is MISSION")
	check(config.mission_id == MissionCatalog.WOLF_1, "the mission id is kept")
	check(config.map_id == WorldDornwildnis.MAP_ID, "the mission brings its own world")
	check(config.tribe_count() == 2, "two tribes: the wolf and the harpy's people")
	check(config.has_shaman(PLAYER), "the player has a shaman")
	check(not config.has_shaman(ENEMY), "the harpy is not on this world")
	check(config.shaman_choice(PLAYER) == ShamanKind.WEREWOLF, "she is the werewolf")
	check(config.fog_of_war, "missions play with fog of war")
	check(not config.can_save(), "a mission is not saved yet")
	check(config.mode_label() == "Mission: Gejagt", "the mode label names the mission")
	var copy: MatchConfig = MatchConfig.from_dict(config.to_dict())
	check(copy.mode == MatchConfig.Mode.MISSION and copy.mission_id == MissionCatalog.WOLF_1,
		"mode and mission id survive to_dict/from_dict")
	var unknown: MatchConfig = MatchConfig.mission(&"no_such_mission")
	check(MissionCatalog.has(unknown.mission_id), "an unknown id falls back to a real mission")
	check(int(MatchConfig.Mode.MISSION) == 7, "MISSION is appended last (saved mode numbers stay)")


func test_catalog_entries_are_complete() -> void:
	for id in MissionCatalog.ids():
		check(MissionCatalog.title(id) != "", "%s has a title" % id)
		check(MissionCatalog.map_id(id) in MapGenerator.mission_map_ids(),
			"%s plays on a mission world" % id)
		check(MissionCatalog.create(id).mission_id() == id, "%s has its script" % id)
		check(MissionCatalog.shamans(id).size() == MissionCatalog.tribe_count(id),
			"%s names a shaman choice per tribe" % id)


# --- Goals, lines, voice (pure) ----------------------------------------------------------

func test_objective_texts() -> void:
	var o: MissionObjective = MissionObjective.new(&"x", "Besiege die Wachen")
	check(o.label() == "Besiege die Wachen", "no progress, plain text")
	o.count = 2
	o.total = 5
	check(o.label() == "Besiege die Wachen (2/5)", "progress behind the text")
	check(MissionHud.goal_text(o) == "• Besiege die Wachen (2/5)", "an open goal has a dot")
	o.state = MissionObjective.State.DONE
	check(MissionHud.goal_text(o).begins_with("✔"), "a reached goal is ticked")
	var side: MissionObjective = MissionObjective.new(&"y", "Reiße die Hütte nieder", true)
	check(MissionHud.goal_text(side).ends_with("(Nebenziel)"), "a side goal is named as such")
	check(MissionHud.goal_color(side) != MissionHud.goal_color(MissionObjective.new(&"z", "a")),
		"a side goal is dimmer")


func test_voice_placeholder_timing() -> void:
	check(MissionVoice.reading_time("Kurz.") == MissionVoice.TEXT_MIN_SECONDS,
		"a short line still stands a moment")
	check(MissionVoice.reading_time("x".repeat(120)) > MissionVoice.reading_time("x".repeat(60)),
		"a longer line stands longer")
	check(MissionVoice.recording_path(&"wolf_1", &"no_such_line") == "",
		"no recording: the text stands alone")
	var lines: Dictionary = MissionWolf1.new().lines()
	check(lines.size() >= 15, "the mission has its lines")
	for id in lines:
		var entry: Dictionary = lines[id]
		check(String(entry.get("text", "")) != "" and String(entry.get("speaker", "")) != "",
			"line %s has a speaker and a text" % id)
		check(String(id).begins_with("w1_"), "line %s is named after its mission" % id)


## Bug report 2026-12-23 (the game froze in a cutscene): the voices are files, the system's
## speech synthesis stays off. New lines: tools/stimmen/LIESMICH.md.
func test_every_line_is_spoken_from_a_file() -> void:
	check(not ProjectSettings.get_setting("audio/general/text_to_speech", false),
		"the system voice stays off")
	for mission: StringName in MissionCatalog.ids():   # a draft may still be silent
		var lines: Dictionary = MissionCatalog.create(mission).lines()
		for id: StringName in lines:
			var path: String = MissionVoice.recording_path(mission, id)
			check(path != "", "%s has a voice file" % id)
			if path == "":
				continue
			var length: float = AssetLibrary.stream(path).get_length()
			var reading: float = MissionVoice.reading_time(lines[id]["text"])
			check(length > 0.5 and length < reading * 2.0 + 1.0,
				"%s lasts %.1f s (reading %.1f s)" % [id, length, reading])


func test_director_goals_and_signals() -> void:
	var w: Dictionary = _make_world()
	var d: MissionDirector = w.d
	var changes: Array[int] = [0]
	d.objectives_changed.connect(func() -> void: changes[0] += 1)
	var o: MissionObjective = d.add_objective(&"a", "Erstes Ziel")
	check(d.add_objective(&"a", "doppelt") == o, "the same id is not added twice")
	d.add_objective(&"b", "Nebenziel", true)
	check(d.objectives.size() == 2 and changes[0] == 2, "two goals, two notices")
	d.set_progress(&"a", 1, 3)
	d.set_progress(&"a", 1, 3)
	check(changes[0] == 3, "unchanged progress gives no notice")
	d.complete(&"a")
	d.complete(&"a")
	d.fail(&"b")
	check(d.objective_done(&"a") and not d.objective_done(&"b"), "done and failed are told apart")
	check(d.objective(&"b").state == MissionObjective.State.FAILED, "the side goal failed")
	check(changes[0] == 5, "settling a goal twice gives one notice")
	_free_world(w)


## Stands in for the CameraRig (what MissionDirector uses of it).
class FakeRig extends Node3D:
	var input_locked: bool = false
	var dist: float = 45.0
	var highest: float = 0.0
	func boom() -> float:
		return dist
	func set_view(pos: Vector3, p_boom: float) -> void:
		position = pos
		dist = p_boom
		highest = maxf(highest, p_boom)


## Close views (2026-12-22): a cam step may turn the view and lift it on the way; the
## player's own direction comes back afterwards, also when the cutscene is skipped.
func test_cutscene_turns_and_lifts_the_view() -> void:
	check_near(MissionDirector.look_yaw(Vector3.ZERO, Vector3(0, 0, -5)), 0.0, "north is no turn")
	check_near(MissionDirector.look_yaw(Vector3.ZERO, Vector3(-5, 0, 0)), PI * 0.5, "west is a quarter turn")
	for skipped: bool in [false, true]:
		var w: Dictionary = _make_world()
		var d: MissionDirector = w.d
		var rig: FakeRig = FakeRig.new()
		d.camera = rig
		rig.rotation.y = 1.0
		d.play_cutscene([
			{"cam": Vector3(10, 0, 10), "boom": 5.0, "time": 1.0},
			{"cam": Vector3(40, 0, 10), "boom": 5.0, "time": 1.0, "arc": 14.0, "yaw": -0.5},
			{"wait": 1.0}])
		for i in range(11):
			d.advance(0.1)
		rig.highest = 0.0
		for i in range(12):
			d.advance(0.1)
		check(rig.highest > 17.0 and rig.highest <= 19.01, "the view lifts on the way (%.1f m)" % rig.highest)
		check_near(rig.dist, 5.0, "and comes down close again")
		check_near(rig.rotation.y, -0.5, "turned as asked")
		if skipped:
			d.skip_cutscene()
		else:
			for i in range(40):
				d.advance(0.1)
		check(not d.in_cutscene() and not rig.input_locked, "the cutscene is over")
		check_near(rig.rotation.y, 1.0, "the player's direction is back (skipped: %s)" % skipped)
		check_near(rig.dist, 45.0, "and the distance")
		d.camera = null
		rig.free()
		_free_world(w)


func test_cutscene_steps_and_skip() -> void:
	var w: Dictionary = _make_world()
	var d: MissionDirector = w.d
	d._lines = {&"one": {"speaker": "A", "text": "Eins."}, &"two": {"speaker": "B", "text": "Zwei."}}
	var calls: Array[String] = []
	var shown: Array[String] = []
	d.line_shown.connect(func(_s: String, text: String, _t: float) -> void: shown.append(text))
	var steps: Array = [
		{"call": func() -> void: calls.append("a")},
		{"say": &"one"},
		{"wait": 1.0},
		{"call": func() -> void: calls.append("b")},
		{"say": &"two"},
		{"call": func() -> void: calls.append("c")},
	]
	d.play_cutscene(steps)
	check(d.in_cutscene() and calls == ["a"] and shown == ["Eins."],
		"the first call runs and the first line shows at once")
	d.advance(MissionVoice.TEXT_MIN_SECONDS + MissionDirector.LINE_GAP + 0.01)
	check(calls == ["a"], "the wait holds the next call back")
	d.advance(1.01)
	check(calls == ["a", "b"] and shown == ["Eins.", "Zwei."], "then call and second line")
	d.advance(60.0)
	check(not d.in_cutscene() and calls == ["a", "b", "c"], "the cutscene ends after its last step")
	# Skipping runs every remaining call, shows no further line.
	calls.clear()
	shown.clear()
	d.play_cutscene(steps)
	d.skip_cutscene()
	check(not d.in_cutscene() and calls == ["a", "b", "c"], "skipped: all calls still happen")
	check(shown == ["Eins."], "skipped: no further line")
	# Lines outside a cutscene queue up one after the other.
	shown.clear()
	d.say(&"one")
	d.say(&"two")
	check(d.say_once(&"one") == false, "say_once does not repeat a line")
	d.advance(0.01)
	check(shown == ["Eins."], "the first queued line shows")
	d.advance(0.5)
	check(shown == ["Eins."], "the second waits for the first")
	d.advance(10.0)
	d.advance(0.01)
	check(shown == ["Eins.", "Zwei."], "then the second")
	_free_world(w)


## A decision (user spec 2026-12-24): the scene waits for the answer however long it takes,
## goes on with that answer's steps only, and skipping stops at the question.
func test_decision_waits_and_branches() -> void:
	var w: Dictionary = _make_world()
	var d: MissionDirector = w.d
	d._lines = {&"one": {"speaker": "A", "text": "Eins."}, &"two": {"speaker": "B", "text": "Zwei."}}
	var calls: Array[String] = []
	var asked: Array = []
	var made: Array = []
	d.choice_asked.connect(func(q: String, a: Array[String]) -> void: asked.append([q, a]))
	d.choice_made.connect(func(id: StringName, a: StringName) -> void: made.append([id, a]))
	var steps: Array = [
		{"say": &"one"},
		{"call": func() -> void: calls.append("before")},
		{"ask": &"captain", "question": "Was nun?", "answers": [
			{"id": &"kill", "text": "Töten", "steps": [{"call": func() -> void: calls.append("kill")}]},
			{"id": &"spare", "text": "Laufen lassen", "steps": [
				{"say": &"two"}, {"call": func() -> void: calls.append("spare")}]}]},
		{"call": func() -> void: calls.append("after")},
	]
	d.play_cutscene(steps)
	check(not d.in_choice() and d.answer(&"captain") == &"", "nothing is decided yet")
	d.skip_cutscene()
	check(d.in_choice() and d.in_cutscene() and calls == ["before"], "skipping stops at the question")
	check(asked == [["Was nun?", ["Töten", "Laufen lassen"]]], "it is put to the player once")
	d.advance(500.0)
	d.skip_cutscene()
	d.choose(2)
	d.choose(-1)
	check(d.in_choice() and made.is_empty(), "no time limit, no skipping, no third answer")
	d.choose(1)
	check(not d.in_choice() and d.answer(&"captain") == &"spare" and made == [[&"captain", &"spare"]], "decided")
	check(d.in_cutscene() and calls == ["before"], "the line of that answer plays")
	d.advance(60.0)
	check(calls == ["before", "spare", "after"] and not d.in_cutscene(), "then its call and the rest, not the other branch")
	# On its own, asked again: the new answer replaces the old one. A line waits behind it.
	d.ask(&"captain", "Und jetzt?", [{"id": &"kill", "text": "A"}, {"id": &"spare", "text": "B"}])
	d.say(&"one")
	d.advance(5.0)
	check(d.in_choice() and not d._line_active, "the line waits for the answer")
	d.choose(0)
	d.advance(0.01)
	check(d.answer(&"captain") == &"kill" and not d.in_cutscene() and d._line_active, "overwritten, the game goes on")
	_free_world(w)


func test_decision_keys() -> void:
	check(ChoicePanel.index_of_key(KEY_1) == 0 and ChoicePanel.index_of_key(KEY_3) == 2, "keys 1 to 3")
	check(ChoicePanel.index_of_key(KEY_KP_2) == 1, "also on the number pad")
	for k: Key in [KEY_0, KEY_4, KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_4]:
		check(ChoicePanel.index_of_key(k) == -1, "%s answers nothing" % OS.get_keycode_string(k))


# --- Mission I.1 "Gejagt" ----------------------------------------------------------------

func test_wolf1_world_and_limits() -> void:
	var w: Dictionary = _make_world()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	var anchor: Vector2i = d.build()
	var player: Tribe = w.tribes[PLAYER]
	var wolf: Unit = _wolf(w)
	check(anchor == m.sites["den"], "the camera starts over the den")
	check(wolf != null and player.units.size() == 1, "the wolf is alone")
	check(player.shaman_kind == ShamanKind.WEREWOLF and wolf.max_health == 300,
		"she is the werewolf (300 life)")
	check(MissionDirector.flat_distance(wolf.position, d.cell_pos(m.sites["den"])) < 3.0,
		"she starts in her den")
	check(player.spells.is_empty(), "she has no spell at all")
	check(player.mission_limits and not player.building_unlocked(&"hut"),
		"she can build nothing")
	check(player.buildings.is_empty(), "no reincarnation circle: her death is final")
	check(w.tribes[ENEMY].building_unlocked(&"hut"), "the limit is the player's alone")
	check(w.gs.is_defeat_exempt(ENEMY), "the harpy's people never drop out of the match")
	# The harpy's people.
	check(m.hunters.is_empty(), "no hunter yet: nobody knows of her")
	check(m.village_guard.size() == 4, "four armed in the village (2 towers, gate, hall)")
	check(m.village_braves.size() == 6, "six villagers")
	check(w.tribes[ENEMY].shaman == null, "no enemy shaman on this world")
	var village: Vector3 = d.cell_pos(m.sites["village"])
	check(MissionDirector.stands(m.hall) and m.hall.max_health == MissionWolf1.HALL_HP,
		"the hunting hall stands on mission life")
	check(MissionDirector.flat_distance(m.hall.center_world(), village) < 10.0,
		"the hall stands in the village")
	check(MissionDirector.stands(m.totem)
		and MissionDirector.flat_distance(m.totem.center_world(), d.cell_pos(m.sites["totem"])) < 5.0,
		"the totem stands on its knoll")
	check(MissionDirector.stands(m.lumber)
		and MissionDirector.flat_distance(m.lumber.center_world(), d.cell_pos(m.sites["camp"])) < 8.0,
		"the lumber hut stands in the camp")
	check(m.gate_towers.size() == 2 and m.gate_towers[0].crew_count() == 1,
		"two manned gate towers")
	check(m.horn_post != null and m.horn_post.crew_count() == 2
		and m.is_across(m.horn_post.center_world()), "the horn post stands behind the Holzweg")
	for b in w.tribes[ENEMY].buildings:
		if b is Hut:
			check(absf(d.td.get_height(b.center_world().x, b.center_world().z)
				- WorldDornwildnis.VILLAGE_HEIGHT) < 0.6, "a hut stands on the terrace")
	check(not m.is_across(wolf.position), "the den lies south-west of the ridge")
	check(m.is_across(village), "the village lies beyond it")
	_free_world(w)


## New start (user spec 2026-12-23): hungry in her den, a deer on the clearing.
func test_wolf1_opening() -> void:
	var w: Dictionary = _make_world()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	d.build()
	d.start()
	check(d.in_cutscene() and m.phase == MissionWolf1.Phase.INTRO, "the mission opens with a cutscene")
	check(d.objectives.is_empty(), "no goal before the opening is over")
	check(m.quarry != null and m.quarry.is_alive()
		and MissionDirector.flat_distance(m.quarry.position, d.cell_pos(m.sites["clearing"])) < 2.0,
		"a deer grazes on the clearing")
	var gap: float = MissionDirector.flat_distance(m.quarry.position, _wolf(w).position)
	check(gap > m.quarry.flee_radius() and gap < 40.0, "near the den, not scared yet (%.0f m)" % gap)
	_think(w, 2.0)
	check(m.phase == MissionWolf1.Phase.INTRO, "the mission waits for the opening")
	_play_out(w)
	check(d.spoken == [&"w1_intro_1", &"w1_intro_2", &"w1_intro_3", &"w1_hint_hunt"],
		"three opening lines and how to hunt, in order")
	check(m.phase == MissionWolf1.Phase.HUNGER, "then she hunts")
	check(d.objective(MissionWolf1.GOAL_DEER) != null and d.objectives.size() == 1, "one goal: the deer")
	check(d.marker_shown(), "the deer is marked")
	check(m.hunters.is_empty(), "nobody hunts her yet")
	_free_world(w)
	# Skipped, the world ends up the same.
	w = _make_world()
	w.d.build()
	w.d.start()
	w.d.skip_cutscene()
	check(w.m.phase == MissionWolf1.Phase.HUNGER and w.d.objective(MissionWolf1.GOAL_DEER) != null,
		"a skipped opening still starts the hunt")
	_free_world(w)


## She runs the deer down with an ordinary order: it outruns her at first and then tires.
func test_wolf1_she_can_catch_the_deer() -> void:
	var w: Dictionary = _hungry_world()
	var m: MissionWolf1 = w.m
	check(w.tc.order_attack_animal([_wolf(w)] as Array[Unit], m.quarry) == 1, "she takes the order")
	var seconds: float = 0.0
	while m.phase == MissionWolf1.Phase.HUNGER and seconds < 90.0:
		w.am.tick(TICK)
		_sim(w, TICK)
		seconds += TICK
	check(m.phase == MissionWolf1.Phase.WITNESS, "the deer is hers")
	check(seconds > 6.0 and seconds < 60.0, "after a chase (%.0f s)" % seconds)
	_free_world(w)


func test_wolf1_a_brave_sees_the_kill_and_runs() -> void:
	var w: Dictionary = _hungry_world()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	var first: Animal = m.quarry
	_kill_quarry(w)
	check(d.objective_done(MissionWolf1.GOAL_DEER), "the first deer is down")
	check(m.phase == MissionWolf1.Phase.WITNESS and d.in_cutscene(), "a cutscene shows who saw it")
	var ran: bool = false
	var brave: Unit = null
	var gap: float = 0.0
	for i in range(1200):
		if not d.in_cutscene():
			break
		_sim(w, TICK)
		if MissionDirector.is_alive(m.witness):
			brave = m.witness
			if m.witness.state == Unit.State.PANIC:
				ran = true
			gap = maxf(gap, MissionDirector.flat_distance(m.witness.position, _wolf(w).position))
	check(ran, "the brave runs in panic")
	check(gap > MissionWolf1.WITNESS_DIST + 4.0, "away from her (%.0f m)" % gap)
	check(_wolf(w).state == Unit.State.IDLE, "she does not go after him")
	check(m.phase == MissionWolf1.Phase.SECOND and m.witness == null
		and not w.tribes[ENEMY].units.has(brave), "he got away, she is still hungry")
	check(w.tribes[ENEMY].units_lost == 0, "nobody died")
	check(d.objective(MissionWolf1.GOAL_SECOND) != null, "one more deer")
	check(m.quarry != first and m.quarry.is_alive(), "there is another one")
	gap = MissionDirector.flat_distance(m.quarry.position, _wolf(w).position)
	check(gap > 20.0 and gap < 45.0, "a walk away (%.0f m)" % gap)
	_free_world(w)


func test_wolf1_the_hunters_interrupt_the_second_hunt() -> void:
	var w: Dictionary = _hungry_world()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	_kill_quarry(w)
	_play_out(w)
	_think(w, 5.0)
	check(m.phase == MissionWolf1.Phase.SECOND, "nobody comes while the deer grazes in peace")
	m.quarry.state = Animal.State.FLEE
	_think(w, MissionWolf1.GUARDS_AFTER + 1.0)
	check(m.phase == MissionWolf1.Phase.HUNTERS and d.in_cutscene(), "she chases it: the hunters turn up")
	check(d.objective(MissionWolf1.GOAL_SECOND) == null, "the second deer is off the list")
	check(m.hunters.size() == MissionWolf1.HUNTER_WARRIORS + MissionWolf1.HUNTER_FIREWARRIORS,
		"the hunting party is complete")
	var gap: float = INF
	for h in m.hunters:
		gap = minf(gap, MissionDirector.flat_distance(h.position, _wolf(w).position))
	check(gap > MissionWolf1.HUNTER_MIN_DIST, "with a head start for her (%.0f m)" % gap)
	_play_out(w)
	check(d.was_said(&"w1_hunters_1"), "they say why they hunt her")
	check(m.phase == MissionWolf1.Phase.FLEE and d.objective(MissionWolf1.GOAL_CROSS) != null,
		"then she has to flee")
	check(d.cutscenes_played == 3, "three cutscenes so far")
	_free_world(w)
	# All cutscenes skipped, the world ends up the same.
	w = _make_world()
	w.d.build()
	w.d.start()
	for i in range(2):
		w.d.skip_cutscene()
		_kill_quarry(w)
	w.d.skip_cutscene()
	check(w.m.phase == MissionWolf1.Phase.FLEE and w.d.objective(MissionWolf1.GOAL_CROSS) != null,
		"skipped, the flight starts all the same")
	check(w.d.objective_done(MissionWolf1.GOAL_SECOND), "a second kill counts")
	var marching: int = 0
	for h in w.m.hunters:
		if h.state == Unit.State.MOVE:
			marching += 1
	check(marching == 5, "and the party is on its way (%d)" % marching)
	_free_world(w)


## The brave stands where he can run, wherever she makes her kill, and no tree hides a close view.
func test_wolf1_witness_has_room_and_views_are_open() -> void:
	var w: Dictionary = _make_world(true)
	w.d.build()
	var d: MissionDirector = w.d
	for key in ["den", "clearing", "road_south", "trail_south"]:
		var at: Vector3 = d.cell_pos(w.m.sites[key])
		var spot: Vector3 = w.m._find_witness_spot(at)
		check(absf(MissionDirector.flat_distance(spot, at) - MissionWolf1.WITNESS_DIST) < 1.5,
			"%s: he stands a stone's throw away" % key)
		var out: Vector3 = (spot - at).normalized()
		check(w.am.line_free(spot, spot + out * 5.0), "%s: with open ground behind him" % key)
	var open: Vector3 = d.cell_pos(w.m.sites["clearing"])
	check_near(d.open_yaw(open, 0.3), 0.3, "nothing in the way: the view asked for")
	var cell: Vector2i = d.nav.world_to_cell(open + Vector3(0, 0, 4))
	d.tree_manager.spawn_tree(cell, 2)
	var yaw: float = d.open_yaw(open, 0.0)
	check(absf(yaw) >= 0.4 and absf(yaw) < 1.3, "a tree before the camera: it turns aside (%.1f)" % yaw)
	_free_world(w)


## Whatever the player does instead of hunting, the story goes on.
func test_wolf1_hunger_has_no_dead_end() -> void:
	# The deer dies by another hand: there is another one, the goal stays.
	var w: Dictionary = _hungry_world()
	var first: Animal = w.m.quarry
	w.am.hurt(first, 999999)
	_think(w)
	check(w.m.phase == MissionWolf1.Phase.HUNGER and w.m.quarry != first and w.m.quarry.is_alive(),
		"not her kill: another deer")
	# She walks into a pass: the hunters do not wait for her to eat.
	_put(_wolf(w), w.d.cell_pos(w.m.sites["trail"]))
	_think(w)
	check(w.m.phase == MissionWolf1.Phase.HUNTERS, "in the pass the hunters turn up")
	_play_out(w)
	check(w.d.objective(MissionWolf1.GOAL_DEER) == null and w.d.objectives.size() == 1, "one goal: flee")
	_free_world(w)
	# In the Holzweg itself they come from behind.
	w = _hungry_world()
	_put(_wolf(w), w.d.cell_pos(w.m.sites["road"]))
	_think(w)
	var gap: float = INF
	for h in w.m.hunters:
		gap = minf(gap, MissionDirector.flat_distance(h.position, _wolf(w).position))
	check(w.m.hunters.size() == 5 and gap > 20.0, "never right on top of her (%.0f m)" % gap)
	_free_world(w)
	# She does nothing at all in the second hunt.
	w = _hungry_world()
	_kill_quarry(w)
	_play_out(w)
	_think(w, MissionWolf1.GUARDS_LATEST + 1.0)
	check(w.m.phase == MissionWolf1.Phase.HUNTERS, "they come in the end anyway")
	_free_world(w)


func test_wolf1_hunters_hunt_and_lose_her() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf1 = w.m
	var wolf: Unit = _wolf(w)
	# Close by: every hunter goes for her.
	for h in m.hunters:
		_put(h, wolf.position + Vector3(12, 0, 0))
		h._set_state(Unit.State.IDLE)
	_think(w)
	var attacking: int = 0
	for h in m.hunters:
		if h.state == Unit.State.ATTACK:
			attacking += 1
	check(attacking == m.hunters.size(), "the party attacks her when she is near (%d)" % attacking)
	# Far away: they walk back to the southern end of the Holzweg.
	for h in m.hunters:
		_put(h, wolf.position + Vector3(MissionWolf1.HUNT_SIGHT + 20.0, 0, 0))
		h._set_state(Unit.State.IDLE)
	_think(w)
	var returning: int = 0
	for h in m.hunters:
		if h.state == Unit.State.MOVE:
			returning += 1
	check(returning == m.hunters.size(), "without her track the party goes back to its post")
	_free_world(w)


func test_wolf1_crossing_opens_the_village_goals() -> void:
	var w: Dictionary = _started_world()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	var wolf: Unit = _wolf(w)
	_think(w)
	check(not d.objective_done(MissionWolf1.GOAL_CROSS), "in the den she is not across")
	# Through the Wildwechsel; the two gatherers at its end are no danger.
	_put(wolf, d.cell_pos(m.sites["trail_north"]))
	_think(w)
	check(d.objective_done(MissionWolf1.GOAL_CROSS), "beyond the ridge the first goal is reached")
	check(m.phase == MissionWolf1.Phase.VILLAGE, "the village phase begins")
	check(d.in_cutscene(), "nobody at her heels: the crossing shows the village")
	_play_out(w)
	check(d.objective(MissionWolf1.GOAL_HALL) != null and d.objective(MissionWolf1.GOAL_GUARDS) != null,
		"two main goals for the village")
	var side: MissionObjective = d.objective(MissionWolf1.GOAL_LUMBER)
	check(side != null and side.optional, "the lumber hut is a side goal")
	check(d.objective(MissionWolf1.GOAL_GUARDS).label().ends_with("(0/4)"),
		"the guard goal counts the armed")
	check(d.spoken.has(&"w1_ridge_1") and d.spoken.has(&"w1_ridge_2"), "she says what she sees")
	_free_world(w)
	# With the party at her heels there is no trip with the camera.
	w = _started_world()
	wolf = _wolf(w)
	_put(wolf, w.d.cell_pos(w.m.sites["trail_north"]))
	_put(w.m.hunters[0], wolf.position + Vector3(10, 0, 0))
	_think(w)
	check(not w.d.in_cutscene() and w.d.objective(MissionWolf1.GOAL_HALL) != null,
		"hunted, she gets her goals without a cutscene")
	_free_world(w)


func test_wolf1_lumber_hut_and_reinforcements() -> void:
	var w: Dictionary = _started_world()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	_put(_wolf(w), d.cell_pos(m.sites["back_foot"]))
	_think(w)
	_play_out(w)
	var guards: int = m.village_guard.size()
	_think(w, MissionWolf1.REINFORCE_FIRST - 5.0)
	check(m.reinforcements == 0, "the first hunter takes his time")
	_think(w, 7.0)
	check(m.reinforcements == 1 and m.village_guard.size() == guards + 1,
		"while hall and lumber hut stand a new hunter joins the gate")
	check(d.objective(MissionWolf1.GOAL_GUARDS).total == guards + 1, "the goal counts him")
	m.lumber.take_damage(999999)
	_think(w)
	check(d.objective_done(MissionWolf1.GOAL_LUMBER), "the lumber hut is down: side goal reached")
	_think(w, MissionWolf1.REINFORCE_INTERVAL * 2.0)
	check(m.reinforcements == 1, "without the lumber hut no hunter follows")
	_free_world(w)


func test_wolf1_village_falls_and_the_totem_ends_it() -> void:
	var w: Dictionary = _started_world()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	var wolf: Unit = _wolf(w)
	_put(wolf, d.cell_pos(m.sites["back_foot"]))
	_think(w)
	_play_out(w)
	# The hall alone is not enough.
	m.hall.take_damage(999999)
	_think(w)
	check(d.objective_done(MissionWolf1.GOAL_HALL), "the hall is down")
	check(m.phase == MissionWolf1.Phase.VILLAGE, "armed villagers are left: not over yet")
	_kill_village_guard(w)
	_think(w)
	check(d.objective_done(MissionWolf1.GOAL_GUARDS), "all armed are beaten")
	check(m.phase == MissionWolf1.Phase.TOTEM and d.objective(MissionWolf1.GOAL_TOTEM) != null,
		"the village is on its knees: the totem calls")
	check(w.winners.is_empty(), "not won before the totem")
	# At the totem.
	_put(wolf, m.totem.center_world() + Vector3(4, 0, 0))
	_think(w)
	check(d.objective_done(MissionWolf1.GOAL_TOTEM) and d.in_cutscene(), "the closing cutscene runs")
	_play_out(w)
	check(d.result == 1 and w.gs.match_over, "the mission is won")
	check(w.winners.size() == 1 and w.winners[0] == PLAYER, "match_ended names the player, once")
	check(d.spoken[-1] == &"w1_end_4", "the last word is the narrator's")
	var open: int = 0
	for o in d.objectives:
		if o.is_open() and not o.optional:
			open += 1
	check(open == 0, "no main goal is left open")
	_free_world(w)


## Bug report 2026-12-21: the guard goal seemed stuck. The last armed now show
## themselves once the hall is down: the marker stands over the nearest, a firewarrior
## still on his tower makes her say she has to tear it down, and one who is no longer
## of the village (converted) counts as beaten.
func test_wolf1_last_guards_are_shown() -> void:
	var w: Dictionary = _started_world()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	var wolf: Unit = _wolf(w)
	_put(wolf, d.cell_pos(m.sites["back_foot"]))
	_think(w)
	_play_out(w)
	m.hall.take_damage(999999)
	_think(w)
	# Everybody on the ground falls; one firewarrior keeps his tower.
	var on_tower: Unit = null
	for u in m.village_guard:
		if u.garrison_housed and on_tower == null:
			on_tower = u
			continue
		u.garrison_housed = false
		u.take_damage(999999)
	check(on_tower != null, "a firewarrior sits on a tower")
	_think(w)
	check(not d.objective_done(MissionWolf1.GOAL_GUARDS), "one armed is left")
	check(m.armed_left().size() == 1, "armed_left sees him")
	check(d.marker_pos != Vector3.INF \
		and MissionDirector.flat_distance(d.marker_pos, on_tower.position) < 0.5,
		"the marker stands over the last one")
	check(d.was_said(&"w1_tower_crew"), "she says she has to tear the tower down")
	# Converted to her side he no longer counts.
	on_tower.tribe_id = PLAYER
	_think(w)
	check(d.objective_done(MissionWolf1.GOAL_GUARDS), "nobody of the village is armed")
	check(m.phase == MissionWolf1.Phase.TOTEM, "the totem calls")
	_free_world(w)


## Bug report 2026-12-21: a horn post firewarrior was taken for a village guard. Who is
## no guard does not move the counter, and she says once whom the goal means.
func test_wolf1_outsider_kill_explains_the_goal() -> void:
	var w: Dictionary = _started_world()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	_put(_wolf(w), d.cell_pos(m.sites["back_foot"]))
	_think(w)
	_play_out(w)
	var outsider: Unit = null
	for u in w.tribes[ENEMY].units:
		if u.unit_kind() != &"brave" and not m.village_guard.has(u) and not m.hunters.has(u):
			outsider = u
			break
	check(outsider != null, "an armed one outside the village guard (horn post, camp)")
	outsider.garrison_housed = false
	outsider.take_damage(999999)
	_think(w)
	check(d.objective(MissionWolf1.GOAL_GUARDS).count == 0, "he does not count")
	check(d.was_said(&"w1_not_guard"), "she says whom the goal means")
	_free_world(w)


## Bug report 2026-12-22: the game frees a unit a while after its death. The first freed
## guard broke living(), no guard seemed left, and the goal was done with three alive.
func test_wolf1_freed_guard_leaves_the_others_standing() -> void:
	var w: Dictionary = _started_world()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	_put(_wolf(w), d.cell_pos(m.sites["back_foot"]))
	_think(w)
	_play_out(w)
	var total: int = m.village_guard.size()
	var fallen: Unit = null
	for u in m.village_guard:
		if not u.garrison_housed:
			fallen = u
			break
	check(fallen != null, "a guard stands on the ground")
	fallen.take_damage(999999)
	_think(w)
	check(d.objective(MissionWolf1.GOAL_GUARDS).count == 1, "one guard is beaten")
	w.um.remove_from_world(fallen)
	w.tribes[ENEMY].units.erase(fallen)
	fallen.free()
	_think(w)
	check(m.armed_left().size() == total - 1, "the others are still there")
	check(d.objective(MissionWolf1.GOAL_GUARDS).count == 1, "the counter stays at one")
	check(not d.objective_done(MissionWolf1.GOAL_GUARDS), "the guard goal stays open")
	m.hall.take_damage(999999)
	_think(w)
	check(m.phase == MissionWolf1.Phase.VILLAGE, "and without the hall the village still fights")
	_free_world(w)


## A torn down building is freed too.
func test_stands_and_is_alive_take_freed_objects() -> void:
	var b: Building = MissionWolf1.LUMBER_SCENE.instantiate() as Building
	var u: Unit = MissionWolf1.WARRIOR_SCENE.instantiate() as Unit
	b.free()
	u.free()
	check(not MissionDirector.stands(b), "a freed building does not stand")
	check(not MissionDirector.is_alive(u), "a freed unit is not alive")
	check(not MissionDirector.stands(null) and not MissionDirector.is_alive(null), "nor is nothing")


## Fireplaces (2026-12-21, look only): three campfires with log seats, each on walkable
## ground and outside every building footprint.
func test_wolf1_fireplaces() -> void:
	var w: Dictionary = _started_world()
	var d: MissionDirector = w.d
	var fires: int = 0
	var seats: int = 0
	var free: bool = true
	for p in d.props:
		var cell: Vector2i = d.nav.world_to_cell(p["pos"])
		if p["kind"] == &"campfire":
			fires += 1
			if not d.nav.is_cell_walkable(cell) or not d.commands.can_place_at(cell, Vector2i.ONE):
				free = false
		elif p["kind"] == &"log_seat":
			seats += 1
	check(fires == 3, "three campfires (hunters, lumbermen, village)")
	check(seats >= 4, "log seats around them (%d)" % seats)
	check(free, "every campfire on free, walkable ground")
	_free_world(w)


## 2026-12-21: thorn thickets in the forest and fallen logs between the trees; neither
## lies on a way of the mission.
func test_wolf1_thickets_and_logs() -> void:
	var w: Dictionary = _make_world(true)
	w.d.build()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	var thorns: int = 0
	var too_close: int = 0
	for t in d.tree_manager.trees:
		if t.type != TreeResource.TreeType.THORN:
			continue
		thorns += 1
		for key in m.sites:
			if Vector2(t.position.x, t.position.z).distance_to(Vector2(m.sites[key])) \
					< WorldDornwildnis.THICKET_KEEP_CLEAR - 8.0:
				too_close += 1
	check(thorns >= 20, "thorn thickets in the forest (%d bushes)" % thorns)
	check(too_close == 0, "no thicket at a named place (%d too close)" % too_close)
	var logs: int = 0
	for p in d.props:
		if p["kind"] == &"fallen_log":
			logs += 1
			check(absf(float(p["tilt"])) < 0.5, "a log lies along the ground, not on end")
	check(logs >= 8, "fallen logs in the woods (%d)" % logs)
	for leg in [["den", "road_south"], ["road_north", "gate_foot"], ["den", "trail_south"],
			["trail_north", "back_foot"]]:
		var path: PackedVector3Array = d.nav.find_path(d.cell_pos(m.sites[leg[0]]),
			d.cell_pos(m.sites[leg[1]]))
		check(not path.is_empty(), "the way %s -> %s stays open" % leg)
	_free_world(w)


## User request 2026-12-21: the marker goes out once she has been there, and stays out
## for the same goal; a goal elsewhere lights it again.
func test_marker_goes_out_where_she_has_been() -> void:
	var w: Dictionary = _started_world()
	var d: MissionDirector = w.d
	var m: MissionWolf1 = w.m
	check(d.marker_shown(), "the flight marks the Wildwechsel")
	var at: Vector3 = d.marker_pos
	_put(_wolf(w), at + Vector3(3, 0, 0))
	_think(w, 0.2)
	check(not d.marker_shown() and d.marker_reached, "she was there: the marker is out")
	d.set_marker(at + Vector3(4, 0, 2))
	check(not d.marker_shown(), "the same goal does not light it again")
	d.set_marker(d.cell_pos(m.sites["village"]))
	check(d.marker_shown(), "a goal elsewhere does")
	_free_world(w)


func test_wolf1_tower_crew_has_a_post() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf1 = w.m
	var posted: int = 0
	for u in m.village_guard:
		if u.garrison_housed and m._posts.has(u.get_instance_id()):
			posted += 1
	check(posted == m.gate_towers.size(), "every tower firewarrior holds the gate at its door")
	_free_world(w)


func test_wolf1_is_lost_when_she_dies() -> void:
	var w: Dictionary = _started_world()
	_wolf(w).take_damage(999999)
	w.gs.check_defeats()
	check(w.gs.match_over and w.winners.size() == 1 and w.winners[0] != PLAYER,
		"her death ends the mission as a defeat")
	check(w.d.is_over(), "the director stops")
	var before: float = w.d.time
	_think(w)
	check(w.d.time == before, "nothing runs on after the end")
	_free_world(w)


## She storms the mission's buildings alone, three times as fast as an ordinary raider
## (user spec 2026-12-22, this mission only): the lumber hut falls in about 7 s.
func test_wolf1_she_tears_a_building_down_alone() -> void:
	var w: Dictionary = _started_world()
	var m: MissionWolf1 = w.m
	var wolf: Unit = _wolf(w)
	check(is_equal_approx(wolf.raid_damage_mult, MissionWolf1.RAID_MULT), "she tears down faster here")
	var other: Unit = MissionWolf1.SHAMAN_SCENE.instantiate() as Unit
	check(is_equal_approx(other.raid_damage_mult, 1.0), "a shaman elsewhere does not")
	other.free()
	# Nobody around: the camp's people are put out of the way.
	for u in w.tribes[ENEMY].units.duplicate():
		if MissionDirector.flat_distance(u.position, m.lumber.center_world()) < 40.0:
			u.take_damage(999999)
	_put(wolf, m.lumber.center_world() + Vector3(5, 0, 5))
	w.tc.order_attack_building([wolf] as Array[Unit], m.lumber)
	var seconds: float = 0.0
	while MissionDirector.stands(m.lumber) and seconds < 60.0:
		_sim(w, 1.0)
		seconds += 1.0
	check(not MissionDirector.stands(m.lumber), "the lumber hut falls to her alone")
	check(seconds >= 6.0 and seconds <= 14.0, "in about 7 s plus the way (%.0f s)" % seconds)
	check(MissionDirector.is_alive(wolf) and wolf.is_targetable(), "and she comes out alive")
	_free_world(w)
