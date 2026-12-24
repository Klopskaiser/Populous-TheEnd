class_name MissionWolf3 extends MissionScript

## Campaign I, mission 3 "Unter eigenem Dach" in the Nebeltal (user spec 2026-12-23,
## docs/kampagne/07_mission_1_3_dorf.md).
##
## Nobody hunts her any more. With the people she brought along (CampaignProgress.carry of
## I.2, at least MIN_BRAVES braves) she builds a village, hidden by the morning fog:
##   1. Five huts and fifty followers.
## Then the fog lifts and a patrol of warriors sees the village. It marches across the
## valley to light the signal fire at the other end, with short rests at campfires the
## player sees from the start:
##   2. Kill the patrol before one of them reaches the signal fire.
## The trail passes an old totem. When she comes near it she sees herself in days to come
## (MirrorVision); without that she sees it on her way out, it is never missed.
##   3. Go to the totem. Eight loyal braves come along, the village stays.
## Side goal: no follower falls in the fight with the patrol.
## Lost when the signal burns or no follower is left. She herself comes back at her
## reincarnation site. Tribe 1 are the harpy's people: no shaman, no AI, driven here.

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const CIRCLE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const TOTEM_SCENE: PackedScene = preload("res://scenes/buildings/totem.tscn")

const ENEMY: int = 1
const FIREBALL: StringName = &"fireball"
const HUT: StringName = &"hut"

enum Phase { INTRO, VILLAGE, SIGHTED, HUNT, FAREWELL, DONE }

# --- Mission values ---------------------------------------------------------------------
const HUTS: int = 5
const FOLLOWERS: int = 50
## At least this many braves stand there at the start, however few came along (user spec).
const MIN_BRAVES: int = 4
## Started without a won I.2 (direct start): so many came along.
const DEFAULT_FOLLOWERS: int = 12
## Warriors of the patrol, and one more for every PATROL_PER_WARRIORS brought along.
const PATROL_SIZE: int = 6
const PATROL_PER_WARRIORS: int = 2
## Slower than her people (4 m/s): whoever sets out catches up.
const PATROL_SPEED: float = 2.9
const RESTS: Array[StringName] = [&"rest_1", &"rest_2", &"rest_3"]
const REST_TIME: float = 25.0
## They count as arrived this close to a place of the trail.
const TRAIL_REACH: float = 5.0
const SIGNAL_REACH: float = 5.0
## What the player sees around a rest still ahead, and around the signal fire.
const REST_SIGHT: float = 11.0
const SIGHT_INTERVAL: float = 2.0
## The last of the patrol show themselves.
const SEEK_LEFT: int = 2
const SEEK_SIGHT: float = 7.0
const MIRROR_REACH: float = 13.0
## The ground around the totem lies in sight this long before the world stops for the
## mirror: a frozen world lights nothing up any more.
const MIRROR_LEAD: float = 1.0
const MIRROR_SIGHT: float = 34.0
## Around the campfire they rest this far from it; the marker stands beside the fire.
const REST_RING: float = 2.3
const MARKER_ASIDE: Vector3 = Vector3(0.0, 0.0, -4.5)
## What she sees of the valley on her arrival.
const ARRIVAL_SIGHT: float = 42.0
const TOTEM_REACH: float = 7.0
## Braves who go with her (user spec: eight, all braves).
const COMPANIONS: int = 8
const THINK_INTERVAL: float = 0.5
const FOG_LIFT_TIME: float = 12.0
# --- Views ----------------------------------------------------------------------------------
const NEAR_WOLF: float = 5.5
const NEAR_PATROL: float = 6.5
## Trees make room along the trail and around its places.
const TRAIL_CLEAR: float = 3.5
const PLACE_CLEAR: float = 9.0

const GOAL_HUTS: StringName = &"huts"
const GOAL_PEOPLE: StringName = &"people"
const GOAL_PATROL: StringName = &"patrol"
const GOAL_UNHARMED: StringName = &"unharmed"
const GOAL_LEAVE: StringName = &"leave"

var phase: Phase = Phase.INTRO
var sites: Dictionary = {}
## Who came along from I.2 ({"followers", "warriors"}); set before build_world, else read
## from the campaign progress.
var brought: Dictionary = {}
var circle: Building = null
var totem: Building = null
var patrol: Array[Unit] = []
## Where the campfires of the rests burn, in the order of RESTS (empty before the hunt).
var fires: Array[Vector3] = []
var signal_pos: Vector3 = Vector3.ZERO
## The place of WorldNebeltal.TRAIL the patrol walks to, and the seconds it still rests.
var leg: int = 0
var rest_left: float = 0.0
var mirror_seen: bool = false
var companions: Array[Unit] = []

var _think: float = 0.0
var _sight: float = 0.0
var _lost_before: int = 0
var _wolf_alive: bool = true
var _wolf_deaths: int = 0
var _farewell_said: bool = false
var _mirror: MirrorVision = null
var _mirror_lit: float = -1.0      # seconds since the ground there was lit up


func mission_id() -> StringName:
	return MissionCatalog.WOLF_3


func allowed_buildings() -> Array[StringName]:
	return [HUT]


func allowed_spells() -> Array[StringName]:
	return [FIREBALL]


func carry_over() -> Dictionary:
	return {"followers": companions.size(), "warriors": 0}


func lines() -> Dictionary:
	return {
		&"w3_intro_1": {"speaker": "Erzählerin",
			"text": "Eine Welt weiter. Nebel, Wald, und niemand, der sie jagt."},
		&"w3_intro_2": {"speaker": "Wölfin",
			"text": "Es ist still. Ich rieche keinen Rauch und kein Eisen."},
		&"w3_intro_3": {"speaker": "Arbeiter",
			"text": "Holz, Wasser, guter Boden. Hier könnten wir wohnen. So richtig, mit Dächern."},
		&"w3_intro_4": {"speaker": "Wölfin", "text": "Dann baut. Ich passe auf."},
		&"w3_hint_hut": {"speaker": "Hinweis",
			"text": "Wähle links die Hütte und setze sie auf ebenen Boden. Die Leute holen das "
				+ "Holz aus dem Wald und bauen."},
		&"w3_hint_crew": {"speaker": "Hinweis",
			"text": "In einer fertigen Hütte wachsen neue Anhänger heran, solange Leute darin wohnen."},
		&"w3_hint_room": {"speaker": "Hinweis",
			"text": "Alle Hütten sind voll. Mit etwas Holz werden sie größer, oder du baust noch eine."},
		&"w3_half": {"speaker": "Arbeiter",
			"text": "Heute Nacht hat ein Kind gelacht. Das habe ich seit der Grube nicht gehört."},
		&"w3_reborn": {"speaker": "Arbeiter",
			"text": "Der Steinkreis leuchtet! Er gibt sie uns zurück."},
		&"w3_sight_1": {"speaker": "Arbeiter",
			"text": "Der Nebel reißt auf. Man sieht bis zu den Hügeln!"},
		&"w3_sight_2": {"speaker": "Hauptmann",
			"text": "Halt. Dächer. Und Rauch, wo keiner sein darf. Das sind die Entlaufenen."},
		&"w3_sight_3": {"speaker": "Hauptmann",
			"text": "Zu viele für uns. Zum Signalfeuer am Talausgang! Wenn es brennt, kommt das Fort."},
		&"w3_sight_4": {"speaker": "Arbeiter",
			"text": "Sie sind weit marschiert, sie müssen rasten. An den alten Feuerstellen "
				+ "holen wir sie ein!"},
		&"w3_sight_5": {"speaker": "Wölfin", "text": "Keiner von ihnen verlässt dieses Tal."},
		&"w3_rest": {"speaker": "Arbeiter", "text": "Sie rasten! Jetzt!"},
		&"w3_last_rest": {"speaker": "Arbeiter",
			"text": "Ihre letzte Rast. Danach ist es nicht mehr weit zum Signalfeuer!"},
		&"w3_engaged": {"speaker": "Hauptmann", "text": "Die Bestie! Haltet sie auf!"},
		&"w3_signal": {"speaker": "Hauptmann", "text": "Es brennt! Jetzt kommen sie alle."},
		&"w3_mirror_1": {"speaker": "Wölfin",
			"text": "Ein Totem. Es summt wie das über Federhang. Da steht jemand darin."},
		&"w3_mirror_2": {"speaker": "Wölfin",
			"text": "Das bin ich. Der Himmel gehorcht mir. Und so viele, die mir folgen."},
		&"w3_mirror_3": {"speaker": "Erzählerin",
			"text": "Was sie sieht, ist noch nicht geschehen. Aber sie wird es nicht mehr vergessen."},
		&"w3_stay_1": {"speaker": "Arbeiter",
			"text": "Es ist vorbei. Niemand weiß, dass wir hier sind. Bleib bei uns. Du hast "
				+ "jetzt ein Zuhause."},
		&"w3_stay_2": {"speaker": "Wölfin",
			"text": "Es ist ein gutes Dorf. Aber da ist mehr in mir, und hier werde ich es nie "
				+ "finden. Ich will sehen, was da draußen liegt."},
		&"w3_end_1": {"speaker": "Arbeiter",
			"text": "Dann gehst du nicht allein. Wir kommen mit dir."},
		&"w3_end_2": {"speaker": "Arbeiter", "text": "Wohin geht es denn?"},
		&"w3_end_3": {"speaker": "Wölfin", "text": "Das weiß ich nicht. Ist das nicht schön?"},
		&"w3_end_4": {"speaker": "Erzählerin",
			"text": "Zum ersten Mal springt sie, weil sie es will. Wo sie landet, weiß niemand."},
	}


# --- The world ----------------------------------------------------------------------------

func build_world() -> Vector2i:
	sites = WorldNebeltal.sites(d.td)
	var village: Vector2i = sites["village"]
	d.clear_trees(village, WorldNebeltal.VILLAGE_R - 6.0)
	_clear_the_trail()

	circle = d.place(CIRCLE_SCENE, MissionDirector.PLAYER, sites["circle"] - Vector2i.ONE)
	totem = d.place(TOTEM_SCENE, ENEMY, sites["totem"] - Vector2i.ONE)

	# She and behind her whoever came along from the last world.
	d.spawn(SHAMAN_SCENE, MissionDirector.PLAYER, village)
	if brought.is_empty():
		brought = CampaignProgress.carry(CampaignCatalog.key_for_mission(MissionCatalog.WOLF_2))
	var warriors: int = int(brought.get("warriors", 0))
	d.spawn_group(BRAVE_SCENE, MissionDirector.PLAYER, village + Vector2i(1, -5), braves_at_start(brought))
	d.spawn_group(WARRIOR_SCENE, MissionDirector.PLAYER, village + Vector2i(-6, -4), warriors)

	# The signal fire at the valley mouth: stacked and dark.
	signal_pos = d.cell_pos(sites["signal"])
	for i in range(3):
		var a: float = 0.4 + float(i) * TAU / 3.0
		d.place_prop_at(&"wood_stack", signal_pos + Vector3(cos(a), 0.0, sin(a)) * 2.6, a)

	var keep: Array[Vector3] = []
	for key in sites:
		keep.append(d.cell_pos(sites[key]))
	d.place_fallen_logs(10, 1223, keep)
	d.set_defeat_text("Kein Anhänger ist mehr am Leben.")
	return village


## How many braves stand there at the start.
static func braves_at_start(from: Dictionary) -> int:
	var all: int = int(from.get("followers", DEFAULT_FOLLOWERS))
	return maxi(MIN_BRAVES, all - int(from.get("warriors", 0)))


## Warriors in the patrol: those brought along are worth it, without them it stays fair.
static func patrol_size(from: Dictionary) -> int:
	@warning_ignore("integer_division")
	return PATROL_SIZE + int(from.get("warriors", 0)) / PATROL_PER_WARRIORS


func _clear_the_trail() -> void:
	var before: Vector3 = d.cell_pos(sites["entry"])
	for key in WorldNebeltal.TRAIL:
		var at: Vector3 = d.cell_pos(sites[key])
		var steps: int = int(ceil(before.distance_to(at) / 3.0))
		for i in range(steps):
			d.clear_trees(d.nav.world_to_cell(before.lerp(at, float(i) / float(steps))), TRAIL_CLEAR)
		before = at
	for key in [&"rest_1", &"rest_2", &"rest_3", &"signal", &"totem", &"circle"]:
		d.clear_trees(sites[key], PLACE_CLEAR)
	d.clear_trees(sites["mirror"], 14.0)


# --- The course -----------------------------------------------------------------------------

func start() -> void:
	var village: Vector3 = d.cell_pos(sites["village"])
	var wolf: Unit = d.shaman()
	var wolf_pos: Vector3 = wolf.position if wolf != null else village
	d.reveal(village, ARRIVAL_SIGHT)
	d.play_cutscene([
		{"call": func() -> void: d.see(village, ARRIVAL_SIGHT, 30.0)},
		{"cam": village, "boom": 48.0, "time": 0.1},
		{"title": 4.0},
		{"say": &"w3_intro_1"},
		{"cam": wolf_pos, "boom": NEAR_WOLF, "time": 2.6},
		{"say": &"w3_intro_2"},
		{"cam": wolf_pos + Vector3(0.5, 0.0, -2.0), "boom": 9.0, "time": 1.4},
		{"say": &"w3_intro_3"},
		{"cam": wolf_pos, "boom": NEAR_WOLF, "time": 1.2},
		{"say": &"w3_intro_4"},
		{"call": _begin_village},
	])


func _begin_village() -> void:
	if phase != Phase.INTRO:
		return
	phase = Phase.VILLAGE
	d.add_objective(GOAL_HUTS, "Baue fünf Hütten")
	d.add_objective(GOAL_PEOPLE, "Wachse auf fünfzig Anhänger")
	_count_village()
	d.say(&"w3_hint_hut")


func tick(delta: float) -> void:
	if phase == Phase.INTRO or phase == Phase.DONE:
		return
	_think += delta
	if _think < THINK_INTERVAL:
		return
	var elapsed: float = _think
	_think = 0.0
	if followers().is_empty():
		phase = Phase.DONE
		d.lose("Kein Anhänger ist mehr am Leben.")
		return
	_watch_the_wolf()
	match phase:
		Phase.VILLAGE:
			_tick_village()
		Phase.HUNT:
			_tick_mirror(elapsed)
			_tick_patrol(elapsed)
		Phase.FAREWELL:
			_tick_farewell(elapsed)


## Everybody of the player but her, alive (also those inside the huts).
func followers() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in d.player.units:
		if MissionDirector.is_alive(u) and u != d.player.shaman and u.counts_population:
			out.append(u)
	return out


## Finished huts of the player.
func huts() -> Array[Hut]:
	var out: Array[Hut] = []
	for b in d.player.buildings:
		if MissionDirector.stands(b) and b is Hut and not b.under_construction:
			out.append(b)
	return out


## She falls: the circle gives her back, and somebody says so once.
func _watch_the_wolf() -> void:
	var alive: bool = d.shaman() != null
	if _wolf_alive and not alive:
		_wolf_deaths += 1
	elif alive and not _wolf_alive:
		d.say_once(&"w3_reborn")
	_wolf_alive = alive


# --- Phase 1: the village ---------------------------------------------------------------------

func _count_village() -> void:
	for entry in [[GOAL_HUTS, huts().size(), HUTS], [GOAL_PEOPLE, followers().size(), FOLLOWERS]]:
		if d.objective_done(entry[0]):
			continue
		d.set_progress(entry[0], mini(entry[1], entry[2]), entry[2])
		if entry[1] >= entry[2]:
			d.complete(entry[0])


func _tick_village() -> void:
	_count_village()
	var people: int = followers().size()
	if not huts().is_empty():
		d.say_once(&"w3_hint_crew")
	@warning_ignore("integer_division")
	if people >= FOLLOWERS / 2:
		d.say_once(&"w3_half")
	if d.objective_done(GOAL_HUTS) and not d.objective_done(GOAL_PEOPLE) \
			and d.player.population() >= d.player.housing_capacity():
		d.say_once(&"w3_hint_room")
	if d.objective_done(GOAL_HUTS) and d.objective_done(GOAL_PEOPLE):
		_patrol_appears()


# --- Phase 2: the patrol ------------------------------------------------------------------------

func _patrol_appears() -> void:
	phase = Phase.SIGHTED
	d.set_weather(Weather.Kind.SUNNY, FOG_LIFT_TIME)
	patrol = d.spawn_group(WARRIOR_SCENE, ENEMY, sites["entry"], patrol_size(brought))
	for u in patrol:
		u.set_walk_speed(PATROL_SPEED)
	# The old fireplaces, wherever the player's village leaves room for them.
	for i in range(RESTS.size()):
		var fire: Vector3 = d.place_fireplace(sites[RESTS[i]] + Vector2i(2, 2), 3, 0.5 + float(i))
		fires.append(fire if fire != Vector3.INF else d.cell_pos(sites[RESTS[i]]))
	var village: Vector3 = d.cell_pos(sites["village"])
	var halt: Vector3 = d.cell_pos(sites["pass"])
	d.play_cutscene([
		{"call": func() -> void:
			d.see(village, 62.0, 9.0)
			d.see(halt, 24.0, 30.0)
			d.commands.order_move(MissionDirector.living(patrol), halt)},
		{"cam": village, "boom": 60.0, "time": 1.8},
		{"say": &"w3_sight_1"},
		{"cam": halt, "boom": 20.0, "time": 2.4},
		{"wait": 1.5},
		{"cam": halt, "boom": NEAR_PATROL, "time": 1.8,
			"yaw": MissionDirector.look_yaw(village, halt, 20.0)},
		{"say": &"w3_sight_2"},
		{"say": &"w3_sight_3"},
		{"call": func() -> void: _show_the_trail(20.0)},
		{"cam": signal_pos, "boom": 26.0, "time": 2.4, "yaw": 0.0},
		{"cam": fires[1], "boom": 22.0, "time": 2.0},
		{"say": &"w3_sight_4"},
		{"say": &"w3_sight_5"},
		{"call": _begin_hunt},
	])


func _begin_hunt() -> void:
	if phase != Phase.SIGHTED:
		return
	phase = Phase.HUNT
	_lost_before = d.player.units_lost - _wolf_deaths
	d.add_objective(GOAL_PATROL, "Schlage die Patrouille, bevor sie das Signalfeuer erreicht")
	d.add_objective(GOAL_UNHARMED, "Verliere dabei keinen Anhänger", true)
	d.set_progress(GOAL_PATROL, 0, patrol.size())
	d.reveal(d.cell_pos(sites["totem"]), 12.0)
	leg = 1   # they stand at the pass
	_mark_ahead()
	_order_on(MissionDirector.living(patrol))


## The place the patrol walks to: a rest is where its campfire burns.
func trail_pos(index: int) -> Vector3:
	var key: StringName = WorldNebeltal.TRAIL[index]
	var rest: int = RESTS.find(key)
	return fires[rest] if rest >= 0 and rest < fires.size() else d.cell_pos(sites[key])


func is_resting() -> bool:
	return rest_left > 0.0


## The rests still ahead and the signal fire lie in plain sight for `seconds`.
func _show_the_trail(seconds: float) -> void:
	for i in range(maxi(leg, 1), WorldNebeltal.TRAIL.size()):
		if WorldNebeltal.TRAIL[i] in RESTS or i == WorldNebeltal.TRAIL.size() - 1:
			d.see(trail_pos(i), REST_SIGHT, seconds)


## The marker stands over the next rest, after the last one over the signal fire.
func _mark_ahead() -> void:
	for i in range(leg, WorldNebeltal.TRAIL.size()):
		if WorldNebeltal.TRAIL[i] in RESTS or i == WorldNebeltal.TRAIL.size() - 1:
			d.set_marker(trail_pos(i) + MARKER_ASIDE)
			return


## They march on, ready to fight whoever they meet on the way.
func _order_on(men: Array[Unit]) -> void:
	if not men.is_empty():
		d.commands.order_move(men, trail_pos(leg), false, true)


func _tick_patrol(delta: float) -> void:
	var men: Array[Unit] = MissionDirector.living(patrol)
	d.set_progress(GOAL_PATROL, patrol.size() - men.size(), patrol.size())
	if d.player.units_lost - _wolf_deaths > _lost_before:
		d.fail(GOAL_UNHARMED)
	if men.is_empty():
		_patrol_beaten()
		return
	d.set_bar("Weg der Patrouille zum Signalfeuer", trail_share(men))
	var free: Array[Unit] = []
	var there: bool = false
	for u in men:
		if MissionDirector.flat_distance(u.position, signal_pos) <= SIGNAL_REACH:
			_signal_burns()
			return
		if u.state == Unit.State.IDLE or u.state == Unit.State.MOVE:
			free.append(u)
			if MissionDirector.flat_distance(u.position, trail_pos(leg)) <= TRAIL_REACH:
				there = true
		else:
			d.say_once(&"w3_engaged")
	_sight -= delta
	if _sight <= 0.0:
		_sight = SIGHT_INTERVAL
		_show_the_trail(SIGHT_INTERVAL + THINK_INTERVAL)
		if men.size() <= SEEK_LEFT:
			for u in men:
				d.see(u.position, SEEK_SIGHT, SIGHT_INTERVAL + THINK_INTERVAL)
	if is_resting():
		rest_left -= delta
		if is_resting():
			_order_stragglers(free)
			return
		_march_on(free)
	elif there:
		if WorldNebeltal.TRAIL[leg] in RESTS:
			rest_left = REST_TIME
			_sit_round(free)
			d.say_once(&"w3_last_rest" if WorldNebeltal.TRAIL[leg] == RESTS.back() else &"w3_rest")
		else:
			_march_on(free)
	else:
		_order_stragglers(free)


## A ring around the campfire, not in it.
func _sit_round(men: Array[Unit]) -> void:
	for i in range(men.size()):
		var a: float = TAU * float(i) / float(men.size()) + 0.3
		d.commands.order_move([men[i]] as Array[Unit],
			trail_pos(leg) + Vector3(cos(a), 0.0, sin(a)) * REST_RING, false, true)


func _march_on(free: Array[Unit]) -> void:
	leg = mini(leg + 1, WorldNebeltal.TRAIL.size() - 1)
	_mark_ahead()
	_order_on(free)


## Whoever stands about after a fight goes on to where the others are.
func _order_stragglers(free: Array[Unit]) -> void:
	var idle: Array[Unit] = []
	for u in free:
		if u.state == Unit.State.IDLE \
				and MissionDirector.flat_distance(u.position, trail_pos(leg)) > TRAIL_REACH:
			idle.append(u)
	_order_on(idle)


## How far the foremost of `men` has got from the pass to the signal fire, 0 .. 1.
func trail_share(men: Array[Unit]) -> float:
	var total: float = 0.0
	var beyond: float = 0.0
	for i in range(1, WorldNebeltal.TRAIL.size()):
		var length: float = MissionDirector.flat_distance(trail_pos(i - 1), trail_pos(i))
		total += length
		if i > leg:
			beyond += length
	var nearest: float = INF
	for u in men:
		nearest = minf(nearest, MissionDirector.flat_distance(u.position, trail_pos(leg)))
	return clampf(1.0 - (beyond + nearest) / total, 0.0, 1.0)


func _signal_burns() -> void:
	phase = Phase.DONE
	d.fail(GOAL_PATROL)
	d.clear_marker()
	d.clear_bar()
	d.play_cutscene([
		{"call": func() -> void:
			d.see(signal_pos, 22.0, 20.0)
			d.place_prop_at(&"great_fire", signal_pos)},
		{"cam": signal_pos, "boom": 14.0, "time": 1.6},
		{"say": &"w3_signal"},
		{"call": func() -> void: d.lose("Das Signalfeuer brennt. Die Harpie weiß, wo das Dorf liegt.")},
	], false, false)


# --- The mirror -----------------------------------------------------------------------------------

## In the hunt: once she comes past the totem and has her hands free.
func _tick_mirror(delta: float) -> void:
	var wolf: Unit = d.shaman()
	if mirror_seen or wolf == null or not wolf.in_world \
			or (wolf.state != Unit.State.IDLE and wolf.state != Unit.State.MOVE):
		return
	if d.shaman_distance(totem.center_world()) <= MIRROR_REACH:
		_approach_mirror(delta)


## First the ground around the totem lights up, a moment later the world stops.
func _approach_mirror(delta: float) -> void:
	if _mirror_lit < 0.0:
		_mirror_lit = 0.0
		d.see(totem.center_world(), MIRROR_SIGHT, 60.0)
		return
	_mirror_lit += delta
	if _mirror_lit >= MIRROR_LEAD:
		_show_mirror()


## The world holds its breath while she looks at what she may become.
func _show_mirror() -> void:
	mirror_seen = true
	var at: Vector3 = totem.center_world()
	var self_pos: Vector3 = d.cell_pos(sites["mirror"]).lerp(at, 0.45)
	self_pos.y = d.td.get_height(self_pos.x, self_pos.z)
	var wolf: Unit = d.shaman()
	d.play_cutscene([
		{"cam": wolf.position, "boom": NEAR_WOLF, "time": 1.0},
		{"say": &"w3_mirror_1"},
		{"flash": 0.8},
		{"call": func() -> void: _raise_mirror(self_pos)},
		{"cam": self_pos + Vector3(0.0, 0.0, 1.0), "boom": 9.0, "time": 0.01, "yaw": 0.0},
		{"wait": 1.6},
		{"say": &"w3_mirror_2"},
		{"cam": self_pos + Vector3(0.0, 0.0, -3.0), "boom": 19.0, "time": 3.0},
		{"say": &"w3_mirror_3"},
		{"flash": 0.8},
		{"call": _drop_mirror},
	], true)


func _raise_mirror(self_pos: Vector3) -> void:
	if not d.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	_mirror = MirrorVision.create(d.td, self_pos, Vector3.FORWARD, Unit.TRIBE_COLORS[MissionDirector.PLAYER])
	d.add_child(_mirror)


func _drop_mirror() -> void:
	if _mirror != null:
		_mirror.queue_free()
		_mirror = null


# --- The farewell ----------------------------------------------------------------------------------

func _patrol_beaten() -> void:
	phase = Phase.FAREWELL
	d.complete(GOAL_PATROL)
	if d.objective(GOAL_UNHARMED).is_open():
		d.complete(GOAL_UNHARMED)
	d.clear_marker()
	d.clear_bar()


## Once she is there (she may just be coming back at the circle): the people ask her to
## stay, then she goes to the totem.
func _tick_farewell(delta: float) -> void:
	var wolf: Unit = d.shaman()
	if wolf == null or d.in_cutscene():
		return
	if not _farewell_said:
		_farewell_said = true
		d.play_cutscene([
			{"cam": wolf.position, "boom": NEAR_WOLF + 1.5, "time": 1.4,
				"track": func() -> Vector3: return d._return_target()},
			{"say": &"w3_stay_1"},
			{"say": &"w3_stay_2"},
			{"call": func() -> void:
				d.add_objective(GOAL_LEAVE, "Geh zum alten Totem und zieh weiter")
				d.set_marker(totem.center_world())},
		])
		return
	if d.shaman_distance(totem.center_world()) > TOTEM_REACH:
		return
	if not mirror_seen:
		_approach_mirror(delta)
		return
	_leave()


## The braves who go with her: the nearest to the totem, and if too few are about, some
## come out of the huts.
func choose_companions() -> Array[Unit]:
	var at: Vector3 = totem.center_world()
	var out: Array[Unit] = []
	for hut in huts():
		while _braves_about().size() < COMPANIONS and hut.crew_count() > 0:
			hut.eject_crew(0)
	out = _braves_about()
	out.sort_custom(func(a: Unit, b: Unit) -> bool:
		return MissionDirector.flat_distance(a.position, at) < MissionDirector.flat_distance(b.position, at))
	return out.slice(0, COMPANIONS)


func _braves_about() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in followers():
		if u.unit_kind() == &"brave" and u.in_world:
			out.append(u)
	return out


func _leave() -> void:
	phase = Phase.DONE
	companions = choose_companions()
	d.complete(GOAL_LEAVE)
	d.clear_marker()
	var at: Vector3 = totem.center_world()
	var stand: Vector3 = at + Vector3(0.0, 0.0, 5.0)
	stand.y = d.td.get_height(stand.x, stand.z)
	d.play_cutscene([
		{"call": func() -> void:
			d.see(at, 24.0, 60.0)
			_gather_round(stand)},
		{"cam": stand, "boom": 13.0, "time": 1.8, "yaw": 0.0},
		{"say": &"w3_end_1"},
		{"say": &"w3_end_2"},
		{"cam": stand, "boom": NEAR_WOLF, "time": 1.6, "yaw": 0.25},
		{"say": &"w3_end_3"},
		{"flash": 0.6},
		{"call": _vanish},
		{"cam": stand, "boom": 16.0, "time": 1.2, "yaw": 0.0},
		{"say": &"w3_end_4"},
		{"call": func() -> void: d.win(victory_text())},
	], false, false)


## The eight walk up to her in a half circle; those far away start close by.
func _gather_round(stand: Vector3) -> void:
	for i in range(companions.size()):
		var a: float = PI * (float(i) + 0.5) / float(companions.size())
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		if MissionDirector.flat_distance(companions[i].position, stand) > 9.0:
			var from: Vector2i = d.nav.nearest_walkable_cell(d.nav.world_to_cell(stand + out * 8.0))
			d.bring_back(companions[i], d.nav.cell_to_world(from))
		d.commands.order_move([companions[i]] as Array[Unit], stand + out * 2.4)
	if d.shaman() != null:
		d.commands.order_move([d.shaman()] as Array[Unit], stand)


## Gone: off the map. They stay in the tribe, like the village.
func _vanish() -> void:
	for u in companions:
		d.take_out(u)
	d.take_out(d.shaman())


func victory_text() -> String:
	return "%d Treue gehen mit ihr. %d bleiben im Dorf." % [companions.size(),
		followers().size() - companions.size()]
