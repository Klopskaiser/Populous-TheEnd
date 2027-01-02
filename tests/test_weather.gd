extends TestBase

## Weather (user spec 2026-12-22, plans/10q_weather.md): the running of the weather
## (Weather), its save game, the menu and mission hooks, the mixing of the look
## (WeatherView) and what it does to the rules.

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const CATAPULT_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const WATCHTOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")


func _make_world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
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
	um.building_manager = bm
	var fog: FogOfWar = FogOfWar.new()
	fog.setup(td.size, tribes, um, bm, true)
	FogOfWar.active = fog
	var weather: Weather = Weather.new()
	Weather.active = weather
	return {"td": td, "nav": nav, "tribes": tribes, "um": um, "bm": bm, "tm": tm, "wpm": wpm,
		"fog": fog, "weather": weather}


func _free_world(w: Dictionary) -> void:
	Weather.active = null
	FogOfWar.active = null
	w.weather.free()
	w.fog.free()
	w.tm.free()
	w.wpm.free()
	w.bm.free()
	w.um.free()


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, 5.0, z)


func _turn(w: Dictionary, kind: Weather.Kind) -> void:
	w.weather.set_weather(kind, 0.0)


func _sum(weights: PackedFloat32Array) -> float:
	var s: float = 0.0
	for v in weights:
		s += v
	return s


# --- Running ----------------------------------------------------------------------------

func test_off_is_sunny_and_without_effect() -> void:
	Weather.active = null
	check(Weather.current() == Weather.Kind.SUNNY and Weather.sight_loss() == 0.0
		and Weather.ranged_damage(10) == 10 and Weather.tree_factor() == 1.0
		and Weather.burn_duration() == Balance.BURN_DURATION and not Weather.limits_targeting(),
		"no weather node: nothing changes")
	var weather: Weather = Weather.new()
	Weather.active = weather
	weather.setup(Weather.OFF, 1)
	for i in range(2000):
		weather.tick(1.0)
	check(weather.effect_kind == Weather.Kind.SUNNY and weather.weights[0] == 1.0,
		"OFF stays sunny for ever")
	weather.setup(&"hagel", 1)
	check(weather.choice == Weather.OFF, "an unknown weather is none")
	Weather.active = null
	weather.free()


func test_fixed_weather_starts_at_once() -> void:
	for i in range(Weather.IDS.size()):
		var weather: Weather = Weather.new()
		weather.setup(Weather.IDS[i], 5)
		check(int(weather.effect_kind) == i and weather.weights[i] == 1.0 and not weather.is_fading(),
			"%s from the first second" % Weather.IDS[i])
		weather.tick(1000.0)
		check(int(weather.effect_kind) == i, "%s stays" % Weather.IDS[i])
		weather.free()


func test_fade_and_change_of_rules() -> void:
	var weather: Weather = Weather.new()
	weather.setup(&"sunny", 1)
	var seen: Array = []
	weather.effect_changed.connect(func(kind: Weather.Kind) -> void: seen.append(kind))
	weather.set_weather(Weather.Kind.STORM, 20.0)
	weather.tick(9.0)
	check(weather.is_fading() and seen.is_empty() and weather.effect_kind == Weather.Kind.SUNNY,
		"before the middle the old rules hold")
	check(weather.weights[3] > 0.2 and weather.weights[3] < 0.5, "while the storm is already coming up")
	weather.tick(1.5)
	check(seen == [Weather.Kind.STORM] and weather.effect_kind == Weather.Kind.STORM,
		"past the middle the new ones, told once")
	# A third weather in the middle of the fade: no jump, still adding up to 1.
	var before: PackedFloat32Array = weather.weights.duplicate()
	weather.set_weather(Weather.Kind.FOG, 10.0)
	check(weather.weights == before, "a new change starts where the old one stood")
	weather.tick(4.0)
	check_near(_sum(weather.weights), 1.0, "the shares add up to 1", 0.0001)
	weather.tick(7.0)
	check(weather.weights == PackedFloat32Array([0.0, 1.0, 0.0, 0.0]) and not weather.is_fading(),
		"and it arrives")
	weather.free()


func test_mission_changeable_draws_its_own_course() -> void:
	var courses: Array = []
	for run in range(2):
		var weather: Weather = Weather.new()
		var kinds: Array = []
		weather.setup(Weather.CHANGEABLE, 77, false)
		kinds.append(int(weather.effect_kind))
		weather.effect_changed.connect(func(kind: Weather.Kind) -> void: kinds.append(int(kind)))
		seed(run)   # the global stream has no say
		var probe: int = randi()
		seed(run)
		for i in range(4 * 3600):
			weather.tick(1.0)
		check(randi() == probe, "the global random stream is untouched")
		courses.append(kinds)
		weather.free()
	check(courses[0] == courses[1], "same seed, same course")
	var kinds: Array = courses[0]
	check(kinds.size() >= 4 * 3600 / 300 and kinds.size() <= 4 * 3600 / 180 + 1,
		"a change every 3 to 5 minutes (%d in 4 hours)" % kinds.size())
	var repeats: int = 0
	for i in range(1, kinds.size()):
		repeats += int(kinds[i] == kinds[i - 1])
	check(repeats == 0, "never the same weather twice in a row")
	for kind in range(4):
		check(kind in kinds, "%s takes part" % Weather.NAMES[kind])


func test_skirmish_weather_shares_at_start_and_over_time() -> void:
	var weather := Weather.new()
	var starts := [0, 0, 0, 0]
	var elapsed := [0, 0, 0, 0]
	const SAMPLES := 12000
	for i in range(SAMPLES):
		weather.setup(Weather.CHANGEABLE, i, true)
		starts[weather.effect_kind] += 1
	# Count time under each rule, including the transitions, rather than counting changes.
	weather.setup(Weather.CHANGEABLE, 77, true)
	const STEPS := 288000
	for i in range(STEPS):
		weather.tick(10.0)
		elapsed[weather.effect_kind] += 1
	var expected := [2.0 / 3.0, 1.0 / 12.0, 1.0 / 6.0, 1.0 / 12.0]
	for kind in range(Weather.IDS.size()):
		check_near(float(starts[kind]) / SAMPLES, expected[kind], Weather.NAMES[kind] + " at start", 0.015)
		check_near(float(elapsed[kind]) / STEPS, expected[kind], Weather.NAMES[kind] + " over time", 0.015)
	weather.free()


func test_skirmish_sun_can_continue_without_another_fade() -> void:
	var weather := Weather.new()
	weather.setup(Weather.CHANGEABLE, 123, true)
	var continued := false
	for i in range(100):
		var before := weather.target_kind
		weather.tick(weather._next_in)
		if before != Weather.Kind.SUNNY:
			check(weather.target_kind == Weather.Kind.SUNNY, "bad weather clears after one interval")
		elif weather.target_kind == before:
			continued = true
			check(not weather.is_fading(), "continued sunshine starts no fade")
	check(continued, "sunshine can last longer than one interval")
	weather.free()


# --- Save game, menu, missions --------------------------------------------------------------

func test_save_round_trip() -> void:
	var a: Weather = Weather.new()
	a.setup(Weather.CHANGEABLE, 4242)
	while not a.is_fading():
		a.tick(1.0)
	a.tick(6.0)
	var b: Weather = Weather.new()
	b.load_state(bytes_to_var(var_to_bytes(a.save_state())))
	check(GameSnapshot._norm(a.save_state()) == GameSnapshot._norm(b.save_state()), "saved = restored")
	var same: bool = true
	for i in range(3000):
		a.tick(1.0)
		b.tick(1.0)
		same = same and a.weights == b.weights and a.effect_kind == b.effect_kind
	check(same, "and it goes on exactly alike, mid-fade included")
	b.load_state({"choice": "hagel", "target": 9, "weights": [1, 2]})
	check(b.choice == Weather.OFF and _sum(b.weights) == 1.0, "a damaged state loads as something sane")
	a.free()
	b.free()


func test_match_config() -> void:
	var config: MatchConfig = MatchConfig.skirmish(1)
	check(config.weather == Weather.OFF, "skirmish: off by default")
	config.weather = &"storm"
	check(MatchConfig.from_dict(config.to_dict()).weather == &"storm", "the choice is saved")
	var old: Dictionary = config.to_dict()
	old.erase("weather")
	check(MatchConfig.from_dict(old).weather == Weather.OFF, "an old save has no weather")
	var survival: MatchConfig = MatchConfig.survival()
	survival.weather = &"storm"
	check(survival.effective_weather() == Weather.OFF and config.effective_weather() == &"storm",
		"only skirmish and missions have weather")
	for id in MissionCatalog.ids():
		check(Weather.is_choice(MissionCatalog.weather(id))
			and MatchConfig.mission(id).weather == MissionCatalog.weather(id), "%s: a known start weather" % id)


func test_mission_script_changes_the_weather() -> void:
	var director: MissionDirector = MissionDirector.new()
	director.set_weather(Weather.Kind.STORM, 0.0)   # without a weather node: nothing happens
	var weather: Weather = Weather.new()
	director.weather = weather
	director.set_weather(Weather.Kind.STORM, 10.0)
	check(weather.target_kind == Weather.Kind.STORM and weather.is_fading(), "a storm comes up")
	weather.tick(10.0)
	check(weather.effect_kind == Weather.Kind.STORM, "and is there")
	weather.free()
	director.free()


# --- Look -----------------------------------------------------------------------------------

func test_look_mixing() -> void:
	check(WeatherView.LOOKS.size() == Weather.IDS.size(), "a look per kind")
	var sunny: Dictionary = WeatherView.mixed_look(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
	check(sunny["tint"] == Color.WHITE and sunny["ambient"] == Color.WHITE and sunny["sun_energy"] == 1.0
		and sunny["fog"] == 0.0 and sunny["rain"] == 0.0 and sunny["wet"] == 0.0 and sunny["wind"] == 1.0,
		"sunny leaves the map as it is")
	var half: Dictionary = WeatherView.mixed_look(PackedFloat32Array([0.5, 0.0, 0.0, 0.5]))
	var storm: Dictionary = WeatherView.LOOKS[Weather.Kind.STORM]
	check_near(half["rain"], 0.5 * float(storm["rain"]), "half a storm, half the rain")
	check_near(half["slant"], float(storm["slant"]), "but with the storm's slant")
	check((half["fog_color"] as Color).is_equal_approx(storm["fog_color"]), "and its haze colour")
	var peak: float = 0.0
	for i in range(101):
		var v: float = WeatherView.flash_curve(float(i) / 100.0)
		check(v >= 0.0 and v <= 1.0, "the flash stays within 0..1")
		peak = maxf(peak, v)
	check(peak > 0.9 and WeatherView.flash_curve(0.0) == 0.0 and WeatherView.flash_curve(1.0) == 0.0,
		"the flash comes and goes")


## The light of the blue star (user spec 2026-12-25): cooler than white, never plainly blue,
## and as bright as white light would be.
func test_star_light() -> void:
	var maps: PackedStringArray = MapGenerator.map_ids()
	maps.append_array(PackedStringArray([WorldDornwildnis.MAP_ID, WorldSpanwelt.MAP_ID,
		WorldKahleHoehe.MAP_ID]))
	for map_id in maps:
		var look: WorldLook = WorldLook.for_map(map_id)
		var sun: Color = look.sun_color
		check(sun.r < sun.g and sun.g < sun.b, "%s: a bluish sun" % map_id)
		var light: float = sun.srgb_to_linear().get_luminance() * look.sun_energy
		check(light > 0.93 and light < 1.05, "%s: as bright as a white sun (%.2f)" % [map_id, light])
		check(look.sprite_tint.get_luminance() > 0.92, "%s: sprites stay bright" % map_id)
		for weather_look in WeatherView.LOOKS:
			var mixed: Color = sun * (weather_look["sun"] as Color)
			check(mixed.r > 0.65 * mixed.b, "%s: not plainly blue in any weather" % map_id)


# --- What it does to the rules ----------------------------------------------------------

func test_sight() -> void:
	var w: Dictionary = _make_world()
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, _at(20, 20))
	var shaman: Unit = w.um.spawn_unit(SHAMAN_SCENE, 0, _at(100, 20))
	var hut: Building = w.bm.place(HUT_SCENE, w.tribes[0], Vector2i(20, 90), 0, true)
	var tower: Building = w.bm.place(WATCHTOWER_SCENE, w.tribes[0], Vector2i(90, 90), 0, true)
	var c: Vector3 = tower.center_world()
	var edge: float = float(hut.footprint_rect().end.x)
	var hz: float = hut.center_world().z
	for row in [[Weather.Kind.SUNNY, 0.0], [Weather.Kind.FOG, 3.0], [Weather.Kind.RAIN, 0.0],
			[Weather.Kind.STORM, 3.0], [Weather.Kind.SUNNY, 0.0]]:
		_turn(w, row[0])
		w.fog.refresh_all()
		var name: String = Weather.NAMES[row[0]]
		var less: float = row[1]
		check_near(FogOfWar.sight_of(brave), Balance.FOG_SIGHT_UNIT - less, "%s: unit" % name)
		check_near(FogOfWar.sight_of(shaman), Balance.FOG_SIGHT_SHAMAN - less, "%s: shaman" % name)
		# The grid itself, two cells either side of the changed radius.
		check(w.fog.is_visible(0, _at(26, 20)), "%s: a brave sees 6 m" % name)
		check(w.fog.is_visible(0, _at(28.9, 20)) == (less == 0.0), "%s: 9 m only in clear air" % name)
		check(w.fog.is_visible(0, _at(114.5, 20)) == (less == 0.0), "%s: shaman 14.5 m" % name)
		check(w.fog.is_visible(0, _at(c.x - 13.5, c.z)) == (less == 0.0), "%s: watchtower 13.5 m" % name)
		check(w.fog.is_visible(0, _at(c.x - 11.0, c.z)), "%s: watchtower 11 m" % name)
		check(w.fog.is_visible(0, _at(edge + 7.0, hz)) == (less == 0.0), "%s: hut 7 m from its wall" % name)
		check(w.fog.is_visible(0, _at(edge + 3.0, hz)), "%s: hut 3 m" % name)
	_free_world(w)


func test_no_target_out_of_sight() -> void:
	var w: Dictionary = _make_world()
	var fw: Unit = w.um.spawn_unit(FIREWARRIOR_SCENE, 0, _at(60, 60))
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 1, _at(69, 60))
	var priest: Unit = w.um.spawn_unit(PREACHER_SCENE, 1, _at(69, 62))
	var engine: Unit = w.um.spawn_unit(CATAPULT_SCENE, 1, _at(69, 57))
	for kind in [Weather.Kind.SUNNY, Weather.Kind.RAIN, Weather.Kind.FOG, Weather.Kind.STORM]:
		_turn(w, kind)
		w.um._rebuild_grid()
		w.fog.refresh_all()
		var name: String = Weather.NAMES[kind]
		var clear: bool = kind == Weather.Kind.SUNNY or kind == Weather.Kind.RAIN
		check((foe in w.um.get_enemy_candidates(fw.position, 12.0, 0, 24)) == clear, "%s: candidates" % name)
		check((w.um.get_nearest_enemy_preacher(fw.position, 12.0, 0) == priest) == clear, "%s: preacher" % name)
		check((engine in w.um.get_enemy_vehicles_in_radius(fw.position, 12.0, 0)) == clear, "%s: vehicle" % name)
		check((fw._scan_for_enemy(12.0) != null) == clear, "%s: the firewarrior's own search" % name)
	# A scout of the tribe nearby lifts the veil for everybody.
	w.um.spawn_unit(BRAVE_SCENE, 0, _at(66, 60))
	w.um._rebuild_grid()
	w.fog.refresh_all()
	check(foe in w.um.get_enemy_candidates(fw.position, 12.0, 0, 24), "what a comrade sees may be shot at")
	check(FogOfWar.veil(-1) == null, "neutral searches are not limited")
	w.fog.enabled = false
	check(FogOfWar.veil(0) == null, "no fog of war: no limit")
	_free_world(w)


func test_an_order_reaches_out_of_sight() -> void:
	var w: Dictionary = _make_world()
	var fw: Unit = w.um.spawn_unit(FIREWARRIOR_SCENE, 0, _at(60, 60))
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 1, _at(69, 60))
	_turn(w, Weather.Kind.FOG)
	w.fog.refresh_all()
	fw.order_attack(foe)
	check(fw.attack_target == foe, "the ordered target is kept in the fog")
	_free_world(w)


## Damage of one fireball on a warrior standing at its muzzle.
func _fireball_damage(w: Dictionary) -> int:
	var fw: Unit = w.um.spawn_unit(FIREWARRIOR_SCENE, 0, _at(40, 40))
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 1, _at(44, 40))
	var before: int = foe.health
	var ball: Fireball = Fireball.new()
	ball.setup(fw, foe, _at(44, 40) + Vector3(0.0, 0.8, 0.0))
	ball.position = _at(44, 40) + Vector3(0.0, 0.8, 0.0)
	ball._impact()
	var lost: int = before - foe.health
	ball.free()
	w.um.unregister(fw)
	w.um.unregister(foe)
	fw.free()
	foe.free()
	return lost


## Damage of one stone landing on a warrior.
func _stone_damage(w: Dictionary, weathered: bool) -> int:
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 1, _at(80, 80))
	w.um._rebuild_grid()
	var before: int = foe.health
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(0, _at(70, 80), _at(80, 80), null, w.um, w.td, w.bm)
	shot.weathered = weathered
	shot._shockwave(_at(80, 80), SiegeShot.SHOCK_RADIUS, false)
	var lost: int = before - foe.health
	shot.free()
	w.um.unregister(foe)
	foe.free()
	return lost


func test_ranged_damage() -> void:
	var w: Dictionary = _make_world()
	var ball: int = _fireball_damage(w)
	var stone: int = _stone_damage(w, true)
	check(ball > 0 and stone > 0, "both hit in clear weather (%d, %d)" % [ball, stone])
	for kind in [Weather.Kind.FOG, Weather.Kind.RAIN, Weather.Kind.STORM]:
		_turn(w, kind)
		var name: String = Weather.NAMES[kind]
		var wet: bool = kind != Weather.Kind.FOG
		var factor: float = 0.8 if wet else 1.0
		check(_fireball_damage(w) == roundi(ball * factor), "%s: fireball" % name)
		check(_stone_damage(w, true) == roundi(stone * factor), "%s: stone" % name)
		check(_stone_damage(w, false) == stone, "%s: the volcano's bomb is magic" % name)
		check(Weather.ranged_damage(Balance.FLAK_BOLT_DAMAGE)
			== roundi(Balance.FLAK_BOLT_DAMAGE * factor), "%s: bolt" % name)
	check(Weather.ranged_damage(1) == 1 and Weather.ranged_damage(0) == 0, "never down to nothing, nothing stays nothing")
	_free_world(w)


func test_burning() -> void:
	var w: Dictionary = _make_world()
	var lost: Dictionary = {}
	for kind in [Weather.Kind.SUNNY, Weather.Kind.FOG, Weather.Kind.RAIN, Weather.Kind.STORM]:
		_turn(w, kind)
		var u: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, _at(60, 60))
		u.health = 100000
		u.scorch(_at(58, 60))
		var seconds: float = 0.0
		while u.is_burning() and seconds < 20.0:
			u._tick_burning(0.05)
			seconds += 0.05
		lost[kind] = 100000 - u.health
		var want: float = Balance.BURN_DURATION * (0.5 if kind >= Weather.Kind.RAIN else 1.0)
		check_near(seconds, want, "%s: burns %.1f s" % [Weather.NAMES[kind], want], 0.11)
		w.um.unregister(u)
		u.free()
	check(absi(lost[Weather.Kind.RAIN] * 2 - lost[Weather.Kind.SUNNY]) <= 2
		and lost[Weather.Kind.FOG] == lost[Weather.Kind.SUNNY],
		"half the time at the same rate: half the damage (%s)" % str(lost))
	_free_world(w)


func test_trees_like_the_rain() -> void:
	var w: Dictionary = _make_world()
	for kind in [Weather.Kind.SUNNY, Weather.Kind.FOG, Weather.Kind.STORM, Weather.Kind.RAIN]:
		_turn(w, kind)
		check(Weather.tree_factor() == (1.5 if kind == Weather.Kind.RAIN else 1.0),
			"%s: tree factor" % Weather.NAMES[kind])
	_free_world(w)
	# Growth and spreading in a real wood, sunny against rain, same seed.
	var counts: Array = []
	for kind in [Weather.Kind.SUNNY, Weather.Kind.RAIN]:
		var v: Dictionary = _make_world()
		_turn(v, kind)
		v.tm.spawn_trees(60, 3)
		var start: int = v.tm.trees.size()
		for i in range(600):
			v.tm.tick(0.5)
		counts.append(v.tm.trees.size() - start)
		_free_world(v)
	check(counts[1] > counts[0], "more young trees in the rain (%d against %d)" % [counts[1], counts[0]])


# --- Bolts of the storm (user spec 2026-12-23) ------------------------------------------

func _strike_world() -> Dictionary:
	var w: Dictionary = _make_world()
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = w.td
	ctx.nav_grid = w.nav
	ctx.unit_manager = w.um
	ctx.building_manager = w.bm
	ctx.tree_manager = w.tm
	ctx.wood_pile_manager = w.wpm
	w.weather.strike_ctx = ctx
	return w


func test_storm_bolts_fall_at_random() -> void:
	var w: Dictionary = _strike_world()
	var hits: Array = []
	w.weather.struck.connect(func(at: Vector3) -> void: hits.append(at))
	for kind in [Weather.Kind.SUNNY, Weather.Kind.FOG, Weather.Kind.RAIN]:
		_turn(w, kind)
		for i in range(600):
			w.weather.tick(0.5)
	check(hits.is_empty(), "only the storm throws bolts")
	_turn(w, Weather.Kind.STORM)
	for i in range(7200):
		w.weather.tick(0.5)
	check(hits.size() >= 3600 / 18 and hits.size() <= 3600 / 8 + 1, "one every 8 to 18 s (%d in an hour)" % hits.size())
	var inside: bool = true
	var quarters: Dictionary = {}
	var middle: float = float(w.td.size) * 0.5 * TerrainData.CELL_SIZE
	for at in hits:
		inside = inside and w.td.has_ground(at.x, at.z)
		quarters[Vector2i(int(at.x > middle), int(at.z > middle))] = true
	check(inside and quarters.size() == 4, "all over the disc, never beside it")
	_free_world(w)


func test_storm_bolt_strikes_like_the_spell() -> void:
	var w: Dictionary = _strike_world()
	for tribe in [0, 1]:
		var x: float = 40.0 + 30.0 * tribe
		var victim: Unit = w.um.spawn_unit(WARRIOR_SCENE, tribe, _at(x, 40))
		var beside: Unit = w.um.spawn_unit(WARRIOR_SCENE, tribe, _at(x + 1.2, 40))
		var hut: Building = w.bm.place(HUT_SCENE, w.tribes[tribe], Vector2i(int(x), 80), 0, true)
		w.um._rebuild_grid()
		victim.health = 1000
		w.weather.strike_at(_at(x, 40))
		check(1000 - victim.health == LightningSpell.UNIT_DAMAGE, "tribe %d: the spell's damage" % tribe)
		check(beside.is_airborne(), "tribe %d: whoever stands beside is hurled" % tribe)
		var before: int = hut.destruction_stage()
		w.weather.strike_at(hut.center_world())
		check(hut.destruction_stage() == before + LightningSpell.BUILDING_STAGES,
			"tribe %d: the hut loses the spell's stages" % tribe)
	w.weather.strike_at(_at(100, 100))   # nothing there: no error, only the bolt
	_free_world(w)


func test_storm_bolts_survive_the_save() -> void:
	var w: Dictionary = _strike_world()
	w.weather.setup(&"storm", 9)
	for i in range(50):
		w.weather.tick(1.0)
	var copy: Weather = Weather.new()
	copy.load_state(bytes_to_var(var_to_bytes(w.weather.save_state())))
	copy.strike_ctx = w.weather.strike_ctx
	var a: Array = []
	var b: Array = []
	w.weather.struck.connect(func(at: Vector3) -> void: a.append(at))
	copy.struck.connect(func(at: Vector3) -> void: b.append(at))
	for i in range(200):
		w.weather.tick(1.0)
		copy.tick(1.0)
	check(a.size() > 5 and a == b, "the same bolts after loading (%d)" % a.size())
	copy.free()
	# A mission without a start weather whose script brought the storm must be saved as well.
	var m: Weather = Weather.new()
	check(m.is_idle(), "plain sun: nothing to save")
	m.set_weather(Weather.Kind.STORM, 0.0)
	check(not m.is_idle(), "a storm by script is saved")
	m.free()
	_free_world(w)
