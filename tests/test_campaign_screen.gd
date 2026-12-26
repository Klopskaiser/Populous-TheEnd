extends TestBase

## The campaign menu (user spec 2026-12-22): catalog of the six campaigns, missions that
## unlock one after the other, and the screen's page logic (looks: diag_campaign_look.gd).

const PROGRESS_FILE: String = "user://campaign_test.cfg"
const WOLF: StringName = ShamanKind.WEREWOLF


## Fresh progress in a file of its own: the player's stays untouched.
func _use_test_progress() -> void:
	CampaignProgress.path = PROGRESS_FILE
	CampaignProgress.unlock_all = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS_FILE))
	CampaignProgress.reset_cache()


func _restore_progress() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS_FILE))
	CampaignProgress.path = CampaignProgress.DEFAULT_PATH
	CampaignProgress.unlock_all = CampaignProgress.DEBUG_UNLOCK_ALL
	CampaignProgress.reset_cache()


func test_catalog() -> void:
	check(CampaignCatalog.ORDER.size() == 6, "six main campaigns")
	for id in ShamanKind.SELECTABLE:
		check(CampaignCatalog.ORDER.has(id) and CampaignCatalog.CAMPAIGNS.has(id), "%s has a campaign" % id)
	var keys: Dictionary = {}
	for campaign in CampaignCatalog.ORDER:
		var count: int = CampaignCatalog.mission_count(campaign)
		var is_placeholder: bool = count == 1 and CampaignCatalog.is_placeholder(campaign, 0)
		check(count == CampaignCatalog.MISSIONS_PER_CAMPAIGN or is_placeholder,
			"%s: six missions or one placeholder (%d)" % [campaign, count])
		for i in range(count):
			var key: StringName = CampaignCatalog.key(campaign, i)
			check(not keys.has(key), "key %s is unique" % key)
			keys[key] = true
			check(CampaignCatalog.title(campaign, i) != "" and CampaignCatalog.world_name(campaign, i) != "",
				"%s has a title and a world" % key)
			check(DiscPlanet.LOOKS.has(CampaignCatalog.look(campaign, i)), "%s has a world of its own on the map" % key)
			if CampaignCatalog.is_built(campaign, i) and not CampaignCatalog.is_placeholder(campaign, i):
				check(MissionCatalog.has(CampaignCatalog.mission_id(campaign, i)), "%s points to a built mission" % key)
	check(CampaignCatalog.is_open(WOLF), "the werewolf's campaign is open")
	for id in MissionCatalog.ids():
		check(CampaignCatalog.key_for_mission(id) != &"", "built mission %s is on the map" % id)
	check(CampaignCatalog.key_for_mission(&"") == &"", "no mission, no key")


func test_missions_unlock_one_after_the_other() -> void:
	_use_test_progress()
	check(CampaignProgress.is_unlocked(WOLF, 0), "the first mission is open")
	check(not CampaignProgress.is_unlocked(WOLF, 1), "the second is not")
	check(CampaignProgress.current_index(WOLF) == 0, "the screen starts at the first")
	CampaignProgress.mark_completed(CampaignCatalog.key(WOLF, 0))
	check(CampaignProgress.is_unlocked(WOLF, 1) and not CampaignProgress.is_unlocked(WOLF, 2),
		"winning it opens exactly the next")
	check(CampaignProgress.current_index(WOLF) == 1, "and the screen moves on")
	CampaignProgress.reset_cache()
	check(CampaignProgress.is_completed(CampaignCatalog.key(WOLF, 0)), "the progress is read back from the file")
	check(not CampaignProgress.is_unlocked(WOLF, 6) and not CampaignProgress.is_unlocked(WOLF, -1), "nothing past the ends")
	for i in range(CampaignCatalog.mission_count(WOLF)):
		CampaignProgress.mark_completed(CampaignCatalog.key(WOLF, i))
	check(CampaignProgress.current_index(WOLF) == 5, "all won: the last one")
	_restore_progress()


## The decisions of a won mission stay in the campaign file beside progress and followers; a
## replay replaces them.
func test_decisions_are_kept() -> void:
	_use_test_progress()
	check(CampaignProgress.choice(&"wolf_5", &"captain") == &"", "never decided: empty")
	CampaignProgress.mark_completed(&"wolf_5")
	CampaignProgress.set_carry(&"wolf_5", {"followers": 50})
	CampaignProgress.set_choices(&"wolf_5", {&"captain": &"kill"})
	CampaignProgress.set_choices(&"wolf_4", {})
	CampaignProgress.reset_cache()
	check(CampaignProgress.choice(&"wolf_5", &"captain") == &"kill", "read back from the file")
	check(CampaignProgress.is_completed(&"wolf_5") and CampaignProgress.carry(&"wolf_5") == {"followers": 50},
		"progress and followers are untouched")
	CampaignProgress.set_choices(&"wolf_5", {&"captain": &"spare"})
	CampaignProgress.reset_cache()
	check(CampaignProgress.choice(&"wolf_5", &"captain") == &"spare", "a replay replaces the answer")
	check(CampaignProgress.choice(&"wolf_4", &"captain") == &"", "another mission knows nothing of it")
	_restore_progress()


func test_debug_switch_opens_everything() -> void:
	_use_test_progress()
	CampaignProgress.unlock_all = true
	check(CampaignProgress.is_unlocked(WOLF, 1) and CampaignProgress.is_unlocked(WOLF, 5), "every mission is open")
	check(not CampaignProgress.is_unlocked(WOLF, 6), "still nothing past the end")
	check(not CampaignProgress.is_completed(&"wolf_1"), "nothing counts as won")
	var screen: CampaignScreen = CampaignScreen.new()
	var started: Array[StringName] = []
	screen.mission_requested.connect(func(id: StringName) -> void: started.append(id))
	screen.open()
	screen.select_mission(1)
	check(not screen._start.disabled, "the second mission can be started")
	screen._start.pressed.emit()
	check(started == [MissionCatalog.WOLF_2], "and the button asks for it")
	screen.free()
	_restore_progress()


func test_screen_pages() -> void:
	_use_test_progress()
	var screen: CampaignScreen = CampaignScreen.new()
	var started: Array[StringName] = []
	screen.mission_requested.connect(func(id: StringName) -> void: started.append(id))
	screen.open()
	check(screen.campaign == WOLF and screen.index == 0, "opens at the first mission of the werewolf")
	check(screen._start.text == "Mission starten" and not screen._start.disabled, "which can be started")
	check(screen._title.text == MissionCatalog.title(MissionCatalog.WOLF_1), "its title comes from MissionCatalog")
	screen._start.pressed.emit()
	check(started == [MissionCatalog.WOLF_1], "the button asks for the mission")
	screen._pearls.picked.emit(1)
	check(screen.index == 1 and screen._system.current == 1 and screen._system.is_flying(), "a pearl flies to its world")
	check(screen._start.disabled and screen._start.text == "Gesperrt", "the second mission is locked")
	screen.start_mission()
	check(started.size() == 1, "and cannot be started")
	screen.select_mission(99)
	check(screen.index == 5, "the selection stays on the string")
	CampaignProgress.mark_completed(CampaignCatalog.key(WOLF, 0))
	screen.open()
	check(screen.index == 1, "after a win it opens at the next mission")
	if not CampaignCatalog.is_built(WOLF, 1):
		check(screen._start.disabled and screen._start.text == "In Vorbereitung", "unlocked, but not built yet")
	screen.free()
	_restore_progress()


## The campaigns after the werewolf's are open with one placeholder (user request 2026-12-23):
## the shaman and her world can be seen, the button asks for the old start mission.
func test_placeholder_campaigns() -> void:
	_use_test_progress()
	var screen: CampaignScreen = CampaignScreen.new()
	var started: Array[StringName] = []
	screen.mission_requested.connect(func(id: StringName) -> void: started.append(id))
	screen.open()
	for campaign in CampaignCatalog.ORDER.slice(1):
		started.clear()
		check(not (screen._medallions[campaign] as Button).disabled, "%s can be chosen" % campaign)
		(screen._medallions[campaign] as Button).pressed.emit()
		check(screen.campaign == campaign and screen._stage._player != null, "%s stands on the stage" % campaign)
		check(screen._system._planets.size() == 1, "%s: her world is on the map" % campaign)
		check(screen._start.text == "Startmission starten" and not screen._start.disabled, "%s: the button names the start mission" % campaign)
		screen._start.pressed.emit()
		check(started == [CampaignCatalog.PLACEHOLDER], "%s: and asks for it" % campaign)
	screen.free()
	_restore_progress()


## The journey leads from the outer rim inwards (user spec 2026-12-22): the wolf starts on
## the outermost of the 30 orbits all campaigns share, the gaps shrink towards the sun.
func test_orbits_lead_inwards() -> void:
	check(CampaignCatalog.orbit(WOLF, 0) == CampaignCatalog.ORBITS, "the first mission lies on the rim")
	for campaign in CampaignCatalog.ORDER:
		for i in range(CampaignCatalog.mission_count(campaign)):
			var orbit: int = CampaignCatalog.orbit(campaign, i)
			check(orbit >= 1 and orbit <= CampaignCatalog.ORBITS, "%s %d: orbit %d exists" % [campaign, i + 1, orbit])
	for i in range(1, CampaignCatalog.mission_count(WOLF)):
		check(CampaignCatalog.orbit(WOLF, i) <= CampaignCatalog.orbit(WOLF, i - 1), "mission %d leads no way back out" % (i + 1))
	var gap: float = 0.0
	for orbit in range(2, CampaignCatalog.ORBITS + 1):
		var next: float = SolarSystemView.orbit_radius(orbit) - SolarSystemView.orbit_radius(orbit - 1)
		check(next > gap and next > DiscPlanet.RADIUS * 2.0, "orbit %d: room between the worlds, more than further in" % orbit)
		gap = next
	check(SolarSystemView.orbit_radius(1) - DiscPlanet.RADIUS > SolarSystemView.SUN_RADIUS * 1.3, "the last world keeps clear of the sun")


## One world is one place: the same look and name mean the same orbit.
func test_a_world_has_one_orbit() -> void:
	var orbit_of: Dictionary = {}
	var world_on: Dictionary = {}
	for campaign in CampaignCatalog.ORDER:
		for i in range(CampaignCatalog.mission_count(campaign)):
			var world: String = CampaignCatalog.world_name(campaign, i)
			var orbit: int = CampaignCatalog.orbit(campaign, i)
			check(orbit_of.get(world, orbit) == orbit, "%s stays on its orbit" % world)
			check(world_on.get(orbit, world) == world, "orbit %d carries one world" % orbit)
			orbit_of[world] = orbit
			world_on[orbit] = world


## Two missions on the same world share the planet: no flight between them, and it is lit as
## soon as one of them is open.
func test_missions_share_a_world() -> void:
	var view: SolarSystemView = SolarSystemView.new()
	var looks: Array[StringName] = [&"nebeltal", &"dornenwelt", &"nebeltal"]
	view.setup(looks, [30, 29, 30] as Array[int], [true, true, false] as Array[bool], 0)
	check(view._planets[0] == view._planets[2] and view._planets[0] != view._planets[1], "one planet for both missions")
	check(not view._locked[0] and view._locked[1], "lit while one of its missions is open")
	view.fly_to(2)
	check(view.current == 2 and not view.is_flying(), "no flight on the same world")
	view.fly_to(1)
	check(view.current == 1 and view.is_flying(), "but one to the next")
	view.setup(looks, [5, 4, 5] as Array[int], [false, false, false] as Array[bool], 1)
	check(view._planets.size() == 3 and view._lines.size() == CampaignCatalog.ORBITS, "a second campaign replaces the worlds, not the orbits")
	view.free()


## A map with six worlds on `orbits` (the looks do not matter here).
func _make_view(orbits: Array[int]) -> SolarSystemView:
	var view: SolarSystemView = SolarSystemView.new()
	var looks: Array[StringName] = []
	var locked: Array[bool] = []
	for i in range(orbits.size()):
		looks.append(&"kahle_hoehe")
		locked.append(false)
	view.setup(looks, orbits, locked, 0)
	return view


## The next world stands now left, now ahead, now right, now far along its orbit (user spec
## 2026-12-22), and stays in the neighbourhood however long the menu is open.
func test_neighbours_stand_differently() -> void:
	var view: SolarSystemView = _make_view([30, 29, 28, 27, 26, 25])
	var left: int = 0
	var right: int = 0
	var far: int = 0
	for i in range(1, 6):
		var shares: Array[float] = []
		for time in [0.0, 400.0, 3000.0]:
			var outer: Vector3 = view._place(31 - i, time)
			var inner: Vector3 = view._place(30 - i, time)
			shares.append((inner.x - outer.x) * inner.y / (outer.y - inner.y))
		check(absf(shares[2] - shares[0]) < 0.8, "world %d stays near its neighbour (%.2f, %.2f)" % [i + 1, shares[0], shares[2]])
		left += 1 if shares[0] > 0.3 else 0
		right += 1 if shares[0] < 0.0 else 0
		far += 1 if absf(shares[0]) > 1.2 else 0
	check(left >= 1 and right >= 1 and far >= 1, "left %d, right %d, far away %d" % [left, right, far])
	view.free()


## No world hangs in the camera while it rests at another, not even on the narrow orbits
## next to the sun.
func test_camera_rests_clear_of_the_neighbours() -> void:
	for outermost in [30, 24, 18, 12, 6]:
		var orbits: Array[int] = []
		for i in range(6):
			orbits.append(outermost - i)
		var view: SolarSystemView = _make_view(orbits)
		var closest: float = INF
		for index in range(6):
			view.current = index
			for k in range(12):
				view._time = 31.0 * k
				view._update_scene()
				for i in range(6):
					if i != index:
						closest = minf(closest, view._camera.position.distance_to(view._planets[i].position))
		check(closest > DiscPlanet.RADIUS + 2.0, "orbits from %d: nearest neighbour %.1f from the camera" % [outermost, closest])
		view.free()


## A flight can be sent elsewhere on the way: the camera goes on from its place with its
## speed, never jumps, never dives through a world, and arrives in a few seconds.
func test_flights_can_be_redirected() -> void:
	_fly_along([[0.0, 1]])
	_fly_along([[0.0, 5]])
	_fly_along([[0.0, 1], [1.2, 0]])
	_fly_along([[0.0, 5], [4.5, 0]])
	_fly_along([[0.0, 2], [0.6, 0], [0.9, 4], [2.5, 3]])
	_fly_along([[0.0, 3], [0.9, 1], [1.7, 5], [2.0, 4], [3.1, 0], [3.2, 2]])


## Flies by `orders` ([second, world]) and checks the camera frame by frame.
func _fly_along(orders: Array) -> void:
	var view: SolarSystemView = _make_view([30, 29, 28, 27, 26, 25])
	view.advance(1.0 / 60.0)
	var last: Vector3 = view._camera.position
	view.advance(1.0 / 60.0)
	var speed: Vector3 = view._camera.position - last
	last = view._camera.position
	var change: float = 0.0
	var fastest: float = 0.0
	var clear: float = INF
	var frame: int = 0
	var next: int = 0
	while next < orders.size() or view.is_flying():
		if next < orders.size() and frame / 60.0 >= float(orders[next][0]):
			view.fly_to(orders[next][1])
			next += 1
		view.advance(1.0 / 60.0)
		var moved: Vector3 = view._camera.position - last
		last = view._camera.position
		change = maxf(change, moved.distance_to(speed))
		fastest = maxf(fastest, moved.length())
		speed = moved
		for planet in view._planets:
			clear = minf(clear, last.distance_to(planet.position))
		frame += 1
		if frame > 1200:
			break
	var last_order: float = float(orders[orders.size() - 1][0])
	check(frame / 60.0 - last_order < 5.0, "%s: arrives after %.1f s" % [orders, frame / 60.0 - last_order])
	check(change < 0.25, "%s: speed changes softly (%.2f of %.2f per frame)" % [orders, change, fastest])
	check(clear > DiscPlanet.RADIUS + 1.0, "%s: passes the worlds at %.1f" % [orders, clear])
	var goal: Vector3 = view._planets[view.current].position
	check(absf(last.distance_to(goal) - SolarSystemView.CAM_DISTANCE) < 1.0, "%s: and rests at its world" % [orders])
	view.free()


## The rock under a world with a sea must not stick out through the falling water (user, 2026-12-24).
func test_rock_stays_behind_the_falling_water() -> void:
	for look in DiscPlanet.LOOKS:
		if not bool(DiscPlanet.look_of(look)["sea"]):
			continue
		var planet: DiscPlanet = DiscPlanet.new()
		planet._begin(look)
		planet._build_ground()
		var mesh: Mesh = (planet._spin_root.get_child(0) as MeshInstance3D).mesh
		var gap: float = INF
		var rim: float = -INF
		for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var r: float = Vector2(v.x, v.z).length() / DiscPlanet.RADIUS
			gap = minf(gap, DiscPlanet.fall_radius(v.y) - r)
			if r > 0.999:
				rim = maxf(rim, v.y)
		check(gap > 0.004, "%s: rock behind the water, gap %.4f" % [look, gap])
		check(rim < 0.0, "%s: the sea covers the rim, highest ground %.2f" % [look, rim])
		planet.free()


func test_pearls_lie_on_the_board() -> void:
	var pearls: MissionPearls = MissionPearls.new()
	pearls.size = pearls.custom_minimum_size
	var colors: Array[Color] = []
	var states: Array[int] = []
	for i in range(6):
		colors.append(Color.WHITE)
		states.append(MissionPearls.State.OPEN)
	pearls.setup(colors, states, PackedStringArray(["a", "b", "c", "d", "e", "f"]), 0)
	for i in range(6):
		var at: Vector2 = pearls.pearl_position(i)
		check(Rect2(Vector2.ZERO, pearls.size).has_point(at), "pearl %d is on the board" % i)
		check(pearls.pearl_at(at) == i, "and a click on it finds it")
	check(pearls.pearl_at(Vector2(4, 4)) == -1, "the corner of the board is no pearl")
	pearls.free()


## A pause, then one of her other clips, in random order. The pause is one or both calm parts of the
## idle, and only now and then the lively one (user spec 2026-12-24).
func test_shaman_clips_take_turns() -> void:
	var stage: ShamanStage = ShamanStage.new()
	for kind in ShamanStage.MODELS:
		stage._rng.seed = 7
		stage.show_shaman(kind)
		check(stage._calm == ShamanStage.CALM_IDLES, "%s has both calm parts of the idle: %s" % [kind, stage._calm])
		check(stage._has_lively, "%s has the lively part" % kind)
		check(ShamanStage.CALM_IDLES.has(String(stage._player.current_animation)), "%s starts calm" % kind)
		# The clip that is running belongs to the first pause.
		var pause: Array[String] = [String(stage._player.current_animation)]
		var pauses: Array = []
		var extras: Array[String] = []
		var count: int = stage._extras.size()
		while extras.size() < count * 40:
			var clip: String = stage._next_clip()
			if ShamanStage.CALM_IDLES.has(clip) or clip == ShamanStage.LIVELY_IDLE:
				pause.append(clip)
			else:
				extras.append(clip)
				pauses.append(pause)
				pause = []
		var rounds: Dictionary = {}
		for i in range(40):
			var one: Array[String] = extras.slice(i * count, (i + 1) * count)
			rounds["%s" % [one]] = true
			for clip in stage._extras:
				check(one.count(clip) == 1, "%s: %s once per round" % [kind, clip])
		var kinds: Dictionary = {}
		var last_calm: String = ""
		var last_lively: int = -1
		var gaps: Dictionary = {}
		for i in range(pauses.size()):
			var parts: Array = pauses[i]
			kinds["%s" % [parts]] = true
			check(parts.size() == 1 or (parts.size() == 2 and parts[0] != parts[1]), "%s: one part or two: %s" % [kind, parts])
			if i > 0:
				check(extras[i] != extras[i - 1], "%s: no extra twice running" % kind)
			if parts.has(ShamanStage.LIVELY_IDLE):
				check(parts.size() == 1, "%s: the lively part is alone: %s" % [kind, parts])
				gaps[i - last_lively] = true
				last_lively = i
			else:
				check(parts[0] != last_calm, "%s: not the same calm part twice running" % kind)
				last_calm = parts[parts.size() - 1]
		check(rounds.size() > 2, "%s: the order changes" % kind)
		check(kinds.size() == 5, "%s: either calm part alone, both in either order, or the lively one (%s)" % [kind, kinds.keys()])
		check(gaps.keys().min() >= ShamanStage.LIVELY_EVERY.x and gaps.keys().max() <= ShamanStage.LIVELY_EVERY.y and gaps.size() > 1,
			"%s: the lively part comes only now and then, not on the beat (%s)" % [kind, gaps.keys()])
		for clip in ShamanStage.CALM_IDLES:
			check(stage._player.get_animation(clip).length < 10.0, "%s: %s is short, something happens every few seconds" % [kind, clip])
	stage.show_shaman(ShamanKind.LAMIA)
	check(stage._extras == (["gesture", "tail", "threat", "dance", "spring", "yawn", "strike"] as Array[String]),
		"the lamia has seven (user spec 2026-12-26): %s" % [stage._extras])
	stage.show_shaman(ShamanKind.HARPY)
	check(stage._extras == (["scratch", "gesture", "flutter", "stretch", "preen", "display", "snap", "doze"] as Array[String]), "the harpy has eight (user spec 2026-12-26): %s" % [stage._extras])
	stage.show_shaman(ShamanKind.FAIRY_QUEEN)
	check(stage._extras == (["wave", "pirouette", "gesture", "stretch", "preen", "arabesque", "tumble", "sneak"] as Array[String]), "the fairy queen has eight (user spec 2026-12-26): %s" % [stage._extras])
	stage.show_shaman(ShamanKind.FOX_MAGE)
	check(stage._extras == (["gesture", "toss", "pounce", "groom", "twirl", "ring", "curl", "peek"] as Array[String]), "the fox mage has eight (user spec 2026-12-26): %s" % [stage._extras])
	stage.show_shaman(ShamanKind.WEREWOLF)
	check(stage._extras == (["track", "gesture", "stretch", "itch", "swipe", "playbow", "whet", "chase"] as Array[String]), "the werewolf has eight (user spec 2026-12-26): %s" % [stage._extras])
	stage.show_shaman(ShamanKind.DRAGON_MAID)
	check(stage._extras == (["claws", "stalk", "gesture", "turn", "ember", "tail", "dance", "stretch"] as Array[String]),
		"the dragon maid has eight (user spec 2026-12-24): %s" % [stage._extras])
	stage.free()


## The small flame of the dragon maid follows her clip (user spec 2026-12-24).
func test_dragon_maid_ember() -> void:
	var stage: ShamanStage = ShamanStage.new()
	stage.show_shaman(ShamanKind.WEREWOLF)
	check(stage._figure.find_children("*", "BoneAttachment3D", true, false).is_empty(), "no flame for the others")
	stage.show_shaman(ShamanKind.DRAGON_MAID)
	var found: Array[Node] = stage._figure.find_children("*", "BoneAttachment3D", true, false)
	check(found.size() == 1 and found[0] is EmberBreath, "she has one flame")
	if found.size() == 1 and found[0] is EmberBreath:
		var ember: EmberBreath = found[0]
		check(stage._player.get_animation(EmberBreath.CLIP).length > EmberBreath.PUFF_TO + EmberBreath.PUFF_LIFE, "the smoke is gone before the clip ends")
		ember.show_at(-1.0)
		check(not ember._fire.visible and ember._smoke.visible_instance_count == 0, "nothing in the other clips")
		ember.show_at(2.3)
		check(ember._fire.visible and ember._light.visible, "fire in the middle")
		ember.show_at(3.2)
		check(not ember._fire.visible and not ember._light.visible and ember._smoke.visible_instance_count > 0, "then only smoke")
	stage.free()


## The picture is larger than the part that takes the mouse (the harpy's wings, user spec 2026-12-23).
func test_stage_margin_lets_the_mouse_through() -> void:
	var stage: ShamanStage = ShamanStage.new()
	stage.size = Vector2(430, 760) + Vector2(2.0 * ShamanStage.MARGIN.x, ShamanStage.MARGIN.y)
	var margin: Vector2 = ShamanStage.MARGIN
	check(stage._has_point(margin + Vector2(1, 1)) and stage._has_point(margin + Vector2(429, 759)), "her part takes the mouse")
	check(not stage._has_point(margin - Vector2(1, -1)) and not stage._has_point(margin + Vector2(431, 100)), "not left and right of it")
	check(not stage._has_point(margin + Vector2(100, -1)), "not above it")
	stage.free()


func _mouse_button(pressed: bool) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	return event


func _mouse_motion(pixels: float, held: bool) -> InputEventMouseMotion:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = Vector2(pixels, 0.0)
	event.velocity = Vector2(pixels * 10.0, 0.0)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	return event


## Dragging turns the shaman with her rock (user spec 2026-12-23).
func test_drag_turns_shaman() -> void:
	var stage: ShamanStage = ShamanStage.new()
	stage.show_shaman(WOLF)
	check(stage.mouse_filter == Control.MOUSE_FILTER_STOP, "the stage takes the mouse")
	check(stage._figure.get_parent() == stage._turntable, "she stands on the turntable")
	stage._gui_input(_mouse_motion(80.0, false))
	check(is_zero_approx(stage._turntable.rotation.y), "moving without the button does nothing")
	stage._gui_input(_mouse_button(true))
	stage._gui_input(_mouse_motion(80.0, true))
	check(is_equal_approx(stage._turntable.rotation.y, 80.0 * ShamanStage.DRAG_TURN), "a drag to the right turns her to the right")
	stage._gui_input(_mouse_button(false))
	var let_go: float = stage._turntable.rotation.y
	stage._process(0.05)
	check(stage._turntable.rotation.y > let_go, "let go while moving she turns on")
	for i in range(200):
		stage._process(0.05)
	check(stage._spin == 0.0, "and comes to rest")
	let_go = stage._turntable.rotation.y
	stage._gui_input(_mouse_button(true))
	stage._gui_input(_mouse_motion(50.0, false))
	check(is_equal_approx(stage._turntable.rotation.y, let_go) and not stage._dragging, "a release outside the window ends the drag")
	stage.turn_by(1.0)
	stage.show_shaman(ShamanKind.LAMIA)
	check(is_zero_approx(stage._turntable.rotation.y), "another shaman starts in the usual view")
	stage.free()


## Every model carries what the stage needs (tools/einheiten/menue.py).
func test_shaman_models() -> void:
	for kind in ShamanStage.MODELS:
		var figure: Node3D = AssetLibrary.instantiate_model(ShamanStage.MODELS[kind])
		check(figure != null, "%s: model is there" % kind)
		if figure == null:
			continue
		var players: Array[Node] = figure.find_children("*", "AnimationPlayer", true, false)
		check(players.size() == 1, "%s: one AnimationPlayer" % kind)
		if not players.is_empty():
			for clip in [ShamanStage.CLIP_IDLE, ShamanStage.CLIP_GESTURE]:
				check((players[0] as AnimationPlayer).has_animation(clip), "%s: clip %s" % [kind, clip])
		figure.free()
