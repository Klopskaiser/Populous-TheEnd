class_name MissionWolf2 extends MissionScript

## Campaign I, mission 2 "Funkenflug" on the Spanwelt (user spec 2026-12-22,
## docs/kampagne/06_mission_1_2_funkenflug.md).
##
## Opening: her first jump drops the werewolf right onto the muster ground of a work camp.
## The soldiers cage her and roll her past sawmills and forced labourers to the great
## fire. The flames wake the fireball in her: the door flies off, the blast kills her six
## guards. Four workers follow her at once, the overseers lock the others up.
##   1. Break the four cages open (one fireball each, six followers in each).
##   2. Set the two catapults alight.
##   3. Then lead the followers to the jump stone; whoever stands near it when it is awake
##      comes along to the next world.
## Side goal: the barracks. Its guards beaten it belongs to the player and trains warriors
## like any other barracks, as many as there are braves (user spec 2026-12-23).
## Lost when she dies, or when no follower is alive any more, free or caged.
## Mana: the ordinary income per head, and every opened cage gives a fireball at once.
## Tribe 1 are the harpy's people: no shaman, no AI, driven here.

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const CAGE_SCENE: PackedScene = preload("res://scenes/buildings/prison_cage.tscn")
const BARRACKS_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const TOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const MILL_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")

const ENEMY: int = 1
const FIREBALL: StringName = &"fireball"

enum Phase { INTRO, FREE, STONE, DONE }

# --- Mission values ---------------------------------------------------------------------
const TOWER_HP: int = 90
const MILL_HP: int = 150
const CAGES: Array[StringName] = [&"cage_1", &"cage_2", &"cage_3", &"cage_4"]
const PRISONERS: int = 6
## Warriors at each cage, in the order of CAGES.
const CAGE_GUARDS: Array[int] = [1, 3, 2, 3]
const TOWER_CREW: int = 2
const CATAPULTS: Array[StringName] = [&"catapult_1", &"catapult_2"]
const CATAPULT_CREW: int = 2
const BARRACKS_GUARDS: int = 3
## The soldiers around the cage wagon; the first fireball kills them all.
const ESCORT: int = 6
## Workers who follow her at once.
const HELPERS: int = 4
## Forced labourers along the Fahrweg (opening only).
const CARRIERS: int = 10
## Two patrols walk between the places once the first cage is open.
const PATROL_SIZE: int = 2
const PATROL_ROUTES: Array = [
	[&"road_2", &"road_3", &"ramp_mid", &"mill_c", &"ramp_mid", &"road_3"],
	[&"ramp_north", &"hill_foot", &"mill_c", &"hill_foot"],
]
## They set out this long after the first cage: time to look around with the first ten.
const PATROL_DELAY: float = 45.0
## The pursuers out of the pit after the horn: slower than her people (4 m/s).
const PURSUERS: int = 8
const PURSUER_SPEED: float = 2.9
const PURSUER_ORDER_INTERVAL: float = 4.0
## They never step out right beside her.
const PURSUER_MIN_DIST: float = 45.0
## At the jump stone: she wakes it from this close, it takes GLOW_TIME, and whoever is
## within GATHER_RADIUS then comes along.
const STONE_REACH: float = 6.0
const GLOW_TIME: float = 20.0
const GATHER_RADIUS: float = 15.0
const POST_LEASH: float = 5.0
const THINK_INTERVAL: float = 0.5
const FEW_LEFT: int = 3
const HINT_DIST: float = 24.0
const HINT_STONE_DIST: float = 20.0
# --- Opening ------------------------------------------------------------------------------
const FALL_HEIGHT: float = 11.0
const FALL_TIME: float = 1.25
const RING_WIDE: float = 9.0
const RING_CLOSE: float = 2.3
const NEAR_WOLF: float = 5.0
const NEAR_WAGON: float = 6.5
const RIDE_BOOM: float = 13.0
## The ride is shown from here on (metres of the wagon's path), then again shortly before
## the fire.
const RIDE_FROM: float = 26.0
const LAST_LEG: float = 15.0
## A worker stops and stares while the wagon is this close.
const STARE_DIST: float = 9.0
## The wagon and the soldiers beside it need this much room to either side of the way.
## Workers who stand in it step aside while the wagon is still LANE_AHEAD metres off.
const LANE_HALF: float = 3.2
const LANE_AHEAD: float = 14.0
const LANE_BEHIND: float = 3.0
## A worker who watches the wagon goes on once it is this far past it, or this far off
## before it got there.
const WATCH_PAST: float = 13.0
const WATCH_AHEAD: float = 18.0
## The escort walks towards a point this far ahead of its place and makes up for every
## metre it is behind (or ahead) with ESCORT_CATCH_UP m/s.
const ESCORT_LEAD: float = 1.5
const ESCORT_CATCH_UP: float = 2.0
const ESCORT_MAX_SPEED: float = 7.0
## The workers at the great fire, degrees off the side the wagon comes from.
const HELPER_ANGLES: Array[float] = [60.0, -60.0, 105.0, -105.0]
# --- Decor --------------------------------------------------------------------------------
## The clear-cut reaches this far from the centre; the forest stands beyond.
const CLEARING_R: float = 104.0
const STUMPS: int = 420
const STUMP_CLEAR: float = 7.0

const GOAL_CAGES: StringName = &"cages"
const GOAL_CATAPULTS: StringName = &"catapults"
const GOAL_STONE: StringName = &"stone"
const GOAL_BARRACKS: StringName = &"barracks"

var phase: Phase = Phase.INTRO
var sites: Dictionary = {}
var cages: Array[PrisonCage] = []
var catapults: Array[CrewedVehicle] = []
var tower: Watchtower = null
var barracks: WarriorCamp = null
var barracks_guards: Array[Unit] = []
var escort: Array[Unit] = []
var helpers: Array[Unit] = []
var carriers: Array[Unit] = []
var patrols: Array = []              # one Array[Unit] per route
var pursuers: Array[Unit] = []
var wagon: CageWagon = null
var stone_pos: Vector3 = Vector3.ZERO
var stone: DecorProp = null
## Seconds the stone has been awake.
var glow: float = 0.0
## Saved at the end: followers (warriors among them) who came along.
var saved: int = 0
var saved_warriors: int = 0

var _posts: Dictionary = {}          # unit instance id -> post (Vector3)
var _carry_legs: Dictionary = {}     # worker instance id -> [from, to, loaded]
var _watching: Dictionary = {}       # instance ids of workers who made way or stopped for the wagon
var _route_index: Array[int] = [0, 0]
var _patrols_out: bool = false
var _patrol_timer: float = -1.0      # runs once the first cage is open
var _open_cages: int = 0
var _burnt: int = 0
var _think: float = 0.0
var _pursuer_timer: float = 0.0
var _hinting: bool = false
var _charges: int = 0
var _faller: CagedFigure = null
var _fall_time: float = -1.0
var _cheer: Array[CagedFigure] = []
var _broken_out: bool = false


func mission_id() -> StringName:
	return MissionCatalog.WOLF_2


func allowed_spells() -> Array[StringName]:
	return [FIREBALL]


func carry_over() -> Dictionary:
	return {"followers": saved, "warriors": saved_warriors}


func lines() -> Dictionary:
	return {
		&"w2_intro_1": {"speaker": "Erzählerin", "text": "Der erste Sprung ist nie ein guter."},
		&"w2_intro_2": {"speaker": "Wölfin", "text": "Nicht so hoch. Nicht so …"},
		&"w2_intro_3": {"speaker": "Aufseher",
			"text": "Die Bestie aus der Dornwildnis! Fällt uns vom Himmel vor die Füße!"},
		&"w2_intro_4": {"speaker": "Aufseher",
			"text": "Schürt das große Feuer. Heute Abend gibt es Braten."},
		&"w2_intro_5": {"speaker": "Arbeiter",
			"text": "Seht nicht hin. Sonst sitzen wir daneben."},
		&"w2_intro_6": {"speaker": "Wölfin",
			"text": "Es brennt wie am Totem. Wie das in mir."},
		&"w2_intro_7": {"speaker": "Wölfin", "text": "Raus. Hier."},
		&"w2_intro_8": {"speaker": "Arbeiter",
			"text": "Sie hat das Feuer! Hol die anderen aus den Käfigen, und wir folgen dir, "
				+ "wohin du willst."},
		&"w2_intro_9": {"speaker": "Aufseher", "text": "Sperrt sie ein! Alle!"},
		&"w2_hint_aim": {"speaker": "Hinweis",
			"text": "Klick links in der Leiste auf den Feuerball und dann auf den Käfig. "
				+ "Den Gefangenen darin geschieht nichts."},
		&"w2_cage_open": {"speaker": "Arbeiter",
			"text": "Wir sind frei! Am Sägewerk oben sitzen noch mehr von uns."},
		&"w2_patrol": {"speaker": "Aufseher",
			"text": "Der erste Käfig ist offen! Streifen raus, findet sie!"},
		&"w2_catapult": {"speaker": "Arbeiter",
			"text": "Ein Katapult! Bleibt auseinander, bis es brennt."},
		&"w2_tower": {"speaker": "Wölfin",
			"text": "Der Turm da oben. In seiner Nähe erstickt mein Feuer. Er muss zuerst weg."},
		&"w2_barracks": {"speaker": "Arbeiter",
			"text": "Eine Kaserne. Drei Wachen, und drinnen Schwerter für jeden von uns."},
		&"w2_barracks_done": {"speaker": "Arbeiter",
			"text": "Die Kaserne gehört uns! Schick uns hinein, dann kämpfen wir an deiner Seite."},
		&"w2_stone_dark": {"speaker": "Wölfin",
			"text": "Ein Stein, der summt wie das Totem. Aber er schläft noch, und es fehlen welche."},
		&"w2_few": {"speaker": "Wölfin",
			"text": "Bleibt hinter mir. Ich verliere keinen mehr von euch."},
		&"w2_horn": {"speaker": "Aufseher",
			"text": "Sie laufen davon! Alle Mann aus der Grube, ihnen nach!"},
		&"w2_stone_call": {"speaker": "Wölfin",
			"text": "Der Stein auf dem Hügel ruft mich. Kommt, alle, zum Stein!"},
		&"w2_glow": {"speaker": "Wölfin",
			"text": "Er wacht auf. Dicht heran, alle, und bleibt bei mir!"},
		&"w2_end_1": {"speaker": "Arbeiter", "text": "Wohin gehen wir?"},
		&"w2_end_2": {"speaker": "Wölfin", "text": "Weg von hier. Haltet euch aneinander fest."},
		&"w2_end_3": {"speaker": "Erzählerin",
			"text": "Eine Welt weiter. Diesmal springt sie nicht allein."},
	}


# --- The world ----------------------------------------------------------------------------

func build_world() -> Vector2i:
	sites = WorldSpanwelt.sites(d.td)
	var muster: Vector2i = sites["muster"]
	_clear_the_land()

	# She is on her way: off the map until she breaks out of the cage wagon.
	var wolf: Unit = d.spawn(SHAMAN_SCENE, MissionDirector.PLAYER, muster)
	d.take_out(wolf)

	# The muster ground: barracks, the wagon, the soldiers around the middle.
	d.place(HUT_SCENE, ENEMY, muster + Vector2i(6, 7))
	d.place(HUT_SCENE, ENEMY, muster + Vector2i(9, -3))
	d.place(HUT_SCENE, ENEMY, muster + Vector2i(-2, -13))
	for i in range(ESCORT):
		escort.append(d.spawn(WARRIOR_SCENE, ENEMY, _ring_cell(d.cell_pos(muster), i, RING_WIDE)))
	for i in range(PATROL_ROUTES.size()):
		patrols.append(d.spawn_group(WARRIOR_SCENE, ENEMY,
			muster + Vector2i(-12 + i * 5, 10), PATROL_SIZE))
	wagon = CageWagon.create(d.td, _wagon_path())
	d.add_child(wagon)

	# The Fahrweg: two sawmills, stacks, forced labourers.
	for key in [&"mill_a", &"mill_b", &"mill_c"]:
		d.place(MILL_SCENE, ENEMY, sites[key] - Vector2i(1, 2), MILL_HP)
	_place_stacks()
	_place_carriers()

	# The pit floor: the great fire and the workers who feed it.
	var fire: Vector3 = d.cell_pos(sites["fire"])
	d.place_prop_at(&"great_fire", fire)
	d.block_ground(fire, 3)
	for i in range(HELPERS):
		# Never on the side the wagon comes from.
		var way: Vector3 = (d.cell_pos(sites["wagon"]) - fire) * Vector3(1.0, 0.0, 1.0)
		helpers.append(d.spawn(BRAVE_SCENE, ENEMY, d.nav.world_to_cell(
			fire + way.normalized().rotated(Vector3.UP, deg_to_rad(HELPER_ANGLES[i])) * 7.0)))

	# The cages and their guards, the watchtower on the hill.
	for i in range(CAGES.size()):
		var cage: PrisonCage = d.place(CAGE_SCENE, ENEMY, sites[CAGES[i]] - Vector2i.ONE) as PrisonCage
		cage.imprison(BRAVE_SCENE, 0, MissionDirector.PLAYER)
		cage.opened.connect(_on_cage_opened)
		cages.append(cage)
		for g in d.spawn_group(WARRIOR_SCENE, ENEMY, sites[CAGES[i]] + _guard_side(i), CAGE_GUARDS[i]):
			_post(g)
	tower = d.place(TOWER_SCENE, ENEMY, sites["tower_3"] - Vector2i.ONE, TOWER_HP) as Watchtower
	for crew in d.man_tower(tower, FIREWARRIOR_SCENE, TOWER_CREW):
		_posts[crew.get_instance_id()] = tower.edge_spawn_position()

	# The catapults: nobody else can man them, and they stay until they burn.
	for key in CATAPULTS:
		var siege: CrewedVehicle = d.spawn(SIEGE_SCENE, ENEMY, sites[key]) as CrewedVehicle
		siege.bound_to_tribe = true
		catapults.append(siege)
		for u in d.spawn_group(BRAVE_SCENE, ENEMY, sites[key], CATAPULT_CREW):
			u.order_crew(siege)
			siege.on_crew_boarded(u)

	# The barracks.
	var at: Vector2i = sites["barracks"]
	barracks = d.place(BARRACKS_SCENE, ENEMY, at - Vector2i(2, 2)) as WarriorCamp
	barracks_guards = d.spawn_group(WARRIOR_SCENE, ENEMY, at + Vector2i(1, 6), BARRACKS_GUARDS)
	for g in barracks_guards:
		_post(g)
	d.place_fireplace(at + Vector2i(-7, 4), 2, 0.8)
	d.place_fireplace(sites["gate"] + Vector2i(12, -4), 2, 2.0)

	# The jump stone sleeps on its hill.
	stone_pos = d.cell_pos(sites["stone"])
	stone = d.place_prop_at(&"jump_stone", stone_pos, 0.5)
	d.block_ground(stone_pos, 2)

	d.set_defeat_text("Die Wölfin ist gefallen.")
	return muster


## Clear-felled: the forest stands only at the rim, stumps where it was.
func _clear_the_land() -> void:
	@warning_ignore("integer_division")
	var centre: Vector2i = Vector2i(d.td.size / 2, d.td.size / 2)
	d.clear_trees(centre, CLEARING_R)
	for key in sites:
		d.clear_trees(sites[key], 14.0)
	var keep: Array[Vector3] = []
	for key in sites:
		keep.append(d.cell_pos(sites[key]))
	var path: PackedVector3Array = _wagon_path()
	for i in range(1, path.size()):
		for k in range(1, 6):
			keep.append(path[i - 1].lerp(path[i], float(k) / 6.0))
	var spots: Array[Vector3] = []
	var mid: Vector3 = d.cell_pos(centre)
	for i in range(STUMPS):
		var r: float = sqrt(GroundDecor.hash01(i, 1, 4471)) * (CLEARING_R + 6.0)
		var a: float = GroundDecor.hash01(i, 2, 4471) * TAU
		var p: Vector3 = mid + Vector3(cos(a), 0.0, sin(a)) * r
		var ok: bool = d.nav.is_cell_free_ground(d.nav.world_to_cell(p)) \
			and d.td.get_height(p.x, p.z) > WorldSpanwelt.LAND - 1.5
		for q in keep:
			if MissionDirector.flat_distance(p, q) < STUMP_CLEAR:
				ok = false
				break
		if ok:
			spots.append(p)
	d.place_prop_field(&"tree_stump", spots, 4471)


func _place_stacks() -> void:
	var road: Vector3 = d.cell_pos(sites["road_2"]) - d.cell_pos(sites["road_1"])
	var yaw: float = atan2(-road.z, road.x)
	for entry in [[&"mill_a", Vector2i(-9, -7)], [&"mill_a", Vector2i(-13, -6)],
			[&"mill_b", Vector2i(9, -8)], [&"mill_b", Vector2i(-5, -9)], [&"mill_b", Vector2i(-9, -8)],
			[&"mill_c", Vector2i(8, -1)], [&"mill_c", Vector2i(8, 4)], [&"road_3", Vector2i(-8, 3)]]:
		var cell: Vector2i = sites[entry[0]] + entry[1]
		d.place_prop(&"wood_stack", cell, yaw)
	var fire: Vector3 = d.cell_pos(sites["fire"])
	for i in range(3):
		var a: float = 0.3 + float(i) * 0.7
		d.place_prop_at(&"wood_stack", fire + Vector3(cos(a), 0.0, -sin(a)) * 9.5, a)


## Forced labourers who carry wood between the mills and the way into the pit.
func _place_carriers() -> void:
	for i in range(CARRIERS):
		var from: Vector3 = d.cell_pos(sites[[&"mill_a", &"mill_b"][i % 2]] + Vector2i(0, -5))
		var to: Vector3 = d.cell_pos(sites[[&"road_1", &"road_2", &"road_3"][i % 3]] + Vector2i(-3, 4))
		var start: Vector3 = from.lerp(to, 0.15 + 0.7 * GroundDecor.hash01(i, 3, 91))
		var u: Unit = d.spawn(BRAVE_SCENE, ENEMY, d.nav.world_to_cell(start))
		if u != null:
			carriers.append(u)
			_carry_legs[u.get_instance_id()] = [from, to, i % 2 == 0]


## The way of the cage wagon, from the muster ground to the great fire.
func _wagon_path() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	out.append(d.cell_pos(sites["muster"]) + Vector3(-5.0, 0.0, 3.0))
	for key in [&"road_1", &"road_2", &"road_3", &"road_4", &"wagon"]:
		out.append(d.cell_pos(sites[key]))
	return out


## The guards of cage `i` stand on the side where people come from.
func _guard_side(i: int) -> Vector2i:
	return [Vector2i(3, 2), Vector2i(3, 4), Vector2i(-3, 4), Vector2i(4, 3)][i]


func _ring_cell(middle: Vector3, i: int, radius: float) -> Vector2i:
	var a: float = TAU * float(i) / float(ESCORT)
	return d.nav.world_to_cell(middle + Vector3(cos(a), 0.0, sin(a)) * radius)


## Remembers where `unit` stands as its post (it walks back there after a fight).
func _post(unit: Unit) -> void:
	if unit != null:
		_posts[unit.get_instance_id()] = unit.position


# --- The opening ------------------------------------------------------------------------------

func start() -> void:
	var muster: Vector3 = d.cell_pos(sites["muster"])
	var fire: Vector3 = d.cell_pos(sites["fire"])
	var at_fire: Vector3 = d.cell_pos(sites["wagon"])
	var cage: Vector3 = cages[0].center_world()
	var wagon_pos: Callable = func() -> Vector3: return wagon.position
	d.play_cutscene([
		{"call": func() -> void: _light_up()},
		{"cam": fire, "boom": 58.0, "time": 0.1},
		{"title": 4.0},
		{"say": &"w2_intro_1"},
		{"cam": muster, "boom": 15.0, "time": 2.4},
		{"flash": 0.7},
		{"call": _fall_in},
		{"say": &"w2_intro_2"},
		{"call": _close_ring},
		{"cam": muster, "boom": NEAR_WAGON, "time": 1.6},
		{"say": &"w2_intro_3"},
		{"call": _cage_her},
		{"cam": wagon.position, "boom": NEAR_WAGON, "time": 0.01,
			"yaw": MissionDirector.look_yaw(wagon.position + wagon.front() * 5.0, wagon.position, 25.0)},
		{"say": &"w2_intro_4"},
		{"call": _ride},
		{"cam": muster, "track": wagon_pos, "boom": RIDE_BOOM, "time": 0.01, "yaw": 0.35},
		{"wait": 5.0},
		{"say": &"w2_intro_5"},
		{"wait": 4.0},
		{"call": _roll_to_the_fire},
		{"cam": at_fire, "track": wagon_pos, "boom": NEAR_WOLF, "time": 0.01,
			"yaw": MissionDirector.look_yaw(fire, d.cell_pos(sites["road_4"]), 20.0)},
		{"say": &"w2_intro_6"},
		{"cam": fire, "boom": 9.0, "time": 1.6, "yaw": MissionDirector.look_yaw(at_fire, fire, -15.0)},
		{"wait": 1.0},
		{"call": _gather_the_fire},
		{"cam": at_fire, "boom": NEAR_WOLF, "time": 0.8,
			"yaw": MissionDirector.look_yaw(fire, at_fire, 15.0)},
		{"wait": 0.5},
		{"call": _break_out},
		{"flash": 0.5},
		{"cam": at_fire, "boom": 12.0, "time": 1.2},
		{"say": &"w2_intro_7"},
		{"say": &"w2_intro_8"},
		{"call": _lock_the_others_up},
		{"cam": cage, "boom": 17.0, "time": 2.0, "yaw": 0.0},
		{"say": &"w2_intro_9"},
		{"call": _begin_play},
	])


## The opening shows places nobody of the player stands at.
func _light_up() -> void:
	d.see(d.cell_pos(sites["muster"]), 26.0, 45.0)
	d.see(d.cell_pos(sites["fire"]), 36.0, 100.0)
	for key in [&"road_1", &"road_2", &"road_3", &"mill_a", &"mill_b"]:
		d.see(d.cell_pos(sites[key]), 24.0, 80.0)


func _wolf_figure(anim: StringName) -> CagedFigure:
	return CagedFigure.create(&"shaman_werewolf", anim, Unit.TRIBE_COLORS[MissionDirector.PLAYER],
		Balance.SHAMAN_SPRITE_SCALE)


## A flash high above the camp, and down she comes.
func _fall_in() -> void:
	_faller = _wolf_figure(&"airborne")
	_faller.position = d.cell_pos(sites["muster"]) + Vector3.UP * FALL_HEIGHT
	d.add_child(_faller)
	_fall_time = 0.0


func _close_ring() -> void:
	var middle: Vector3 = d.cell_pos(sites["muster"])
	for i in range(escort.size()):
		if MissionDirector.is_alive(escort[i]):
			var a: float = TAU * (float(i) + 0.5) / float(escort.size())
			d.commands.order_move([escort[i]] as Array[Unit],
				middle + Vector3(cos(a), 0.0, sin(a)) * RING_CLOSE)


func _cage_her() -> void:
	_drop_faller()
	wagon.lock_in(&"shaman_werewolf", &"sit", Unit.TRIBE_COLORS[MissionDirector.PLAYER],
		Balance.SHAMAN_SPRITE_SCALE)
	wagon.put_at(0.0)
	_place_escort()


func _drop_faller() -> void:
	_fall_time = -1.0
	if _faller != null:
		_faller.queue_free()
		_faller = null


func _ride() -> void:
	wagon.put_at(RIDE_FROM)
	wagon.rolling = true
	_place_escort()
	_clear_the_lane()


func _roll_to_the_fire() -> void:
	wagon.put_at(wagon.path_length() - LAST_LEG)
	wagon.rolling = true
	_place_escort()
	_clear_the_lane()


## The place of escort `i` beside the rolling wagon.
func _escort_spot(i: int) -> Vector3:
	var front: Vector3 = wagon.front()
	var side: Vector3 = Vector3(front.z, 0.0, -front.x) * (2.1 if i % 2 == 0 else -2.1)
	@warning_ignore("integer_division")
	return wagon.position + side + front * (float(i / 2) * 1.7 - 1.7)


## The camera cut to another place: the escort is there already.
func _place_escort() -> void:
	for i in range(escort.size()):
		d.bring_back(escort[i], _escort_spot(i))
		if _walks(escort[i]):
			escort[i].set_path(PackedVector3Array())   # not one step more on the old route


## The escort walks beside the wagon. Its places move all the time, so it gets no orders
## (every order plans a new route from the middle of the cell, the soldiers dart back and
## wait for it): it walks straight towards its place, as fast as it takes to keep up.
func _march_escort() -> void:
	var front: Vector3 = wagon.front()
	for i in range(escort.size()):
		var u: Unit = escort[i]
		if not _walks(u):
			continue
		var spot: Vector3 = _escort_spot(i)
		var behind: float = (spot - u.position).dot(front)
		u.set_walk_speed(clampf(CageWagon.SPEED + behind * ESCORT_CATCH_UP, 0.5, ESCORT_MAX_SPEED))
		u.set_path(PackedVector3Array([spot + front * ESCORT_LEAD]))


## The wagon stands: each soldier to his place beside it.
func _halt_escort() -> void:
	for i in range(escort.size()):
		if _walks(escort[i]):
			escort[i].set_walk_speed(Balance.WARRIOR_SPEED)
			escort[i].set_path(PackedVector3Array([_escort_spot(i)]))


## On its feet and free to walk (not tumbling, not dead).
func _walks(u: Unit) -> bool:
	return MissionDirector.is_alive(u) and u.state in [Unit.State.IDLE, Unit.State.MOVE]


## Where somebody at `pos` has to step so that the wagon can pass; INF when out of its way.
func _step_aside(pos: Vector3) -> Vector3:
	var on_way: Vector3 = wagon.nearest_on_way(pos, LANE_BEHIND, LANE_AHEAD)
	var off: Vector3 = Vector3(pos.x - on_way.x, 0.0, pos.z - on_way.z)
	if off.length() >= LANE_HALF:
		return Vector3.INF
	var side: Vector3 = off.normalized() if off.length() > 0.2 \
		else Vector3(wagon.front().z, 0.0, -wagon.front().x)
	for dir in [side, -side]:
		var goal: Vector3 = on_way + dir * (LANE_HALF + 1.0)
		if d.nav.is_cell_walkable(d.nav.world_to_cell(goal)):
			return goal
	return Vector3.INF


## The camera cut to another stretch of the way: nobody stands on it.
func _clear_the_lane() -> void:
	_watching.clear()
	for u in carriers:
		if MissionDirector.is_alive(u):
			var goal: Vector3 = _step_aside(u.position)
			if goal != Vector3.INF:
				d.bring_back(u, goal)


## She sees the flames, and it answers.
func _gather_the_fire() -> void:
	wagon.put_at(wagon.path_length())
	wagon.rolling = false
	_place_escort()
	if wagon.occupant != null:
		wagon.occupant.play(&"cast")


## The first fireball: the door flies off, the blast takes the whole escort with it.
func _break_out() -> void:
	if _broken_out:
		return
	_broken_out = true
	_drop_faller()
	wagon.burst(d.unit_manager)
	for u in escort:
		if MissionDirector.is_alive(u):
			var away: Vector3 = Vector3(u.position.x - wagon.position.x, 0.0,
				u.position.z - wagon.position.z).normalized()
			u.throw_airborne(away * 6.0 + Vector3.UP * 7.0)
			u.take_damage(99999)   # dead in the air, the body tumbles on
	d.bring_back(d.shaman(), wagon.position + wagon.front() * 2.2)
	# The workers at the fire jump for joy (figures, until they join her).
	for u in helpers:
		if not MissionDirector.is_alive(u):
			continue
		var f: CagedFigure = CagedFigure.create(&"brave", &"jump",
			Unit.TRIBE_COLORS[MissionDirector.PLAYER], 1.0, float(_cheer.size()) * 0.37)
		f.position = u.position
		d.add_child(f)
		_cheer.append(f)
		d.take_out(u)
		u.convert_to_tribe(d.player)


## The horn: the overseers chase the others into the cages.
func _lock_the_others_up() -> void:
	for i in range(carriers.size()):
		if MissionDirector.is_alive(carriers[i]):
			var cage: PrisonCage = cages[i % cages.size()]
			d.commands.order_move([carriers[i]] as Array[Unit], cage.center_world())
	cages[0].imprison(BRAVE_SCENE, PRISONERS, MissionDirector.PLAYER)


func _begin_play() -> void:
	if phase != Phase.INTRO:
		return
	phase = Phase.FREE
	for u in carriers:
		d.dismiss(u)
	carriers.clear()
	_carry_legs.clear()
	for f in _cheer:
		f.queue_free()
	_cheer.clear()
	var wolf: Unit = d.shaman()
	for i in range(helpers.size()):
		d.bring_back(helpers[i], helpers[i].position)
		if wolf != null and MissionDirector.is_alive(helpers[i]):
			d.commands.order_move([helpers[i]] as Array[Unit],
				wolf.position + Vector3(-1.5, 0.0, 2.0) + TribeCommands.group_slot_offset(i))
	for cage in cages:
		cage.imprison(BRAVE_SCENE, PRISONERS, MissionDirector.PLAYER)
	if wolf != null:
		wolf.health = wolf.max_health
	var spell: Spell = d.player.get_spell(FIREBALL)
	spell.charges = 0
	spell.charge_mana = 0.0
	_give_fireball()

	d.add_objective(GOAL_CAGES, "Sprenge die Käfige auf")
	d.add_objective(GOAL_CATAPULTS, "Zünde die Katapulte an")
	d.add_objective(GOAL_BARRACKS, "Erobere die Kaserne im Südwesten", true)
	d.set_progress(GOAL_CAGES, 0, cages.size())
	d.set_progress(GOAL_CATAPULTS, 0, catapults.size())
	d.reveal(cages[0].center_world(), 8.0)
	d.set_marker(cages[0].center_world())
	d.spell_hint.emit(FIREBALL, true)
	_hinting = true
	d.say(&"w2_hint_aim")


## One more fireball in store, up to the usual maximum.
func _give_fireball() -> void:
	var spell: Spell = d.player.get_spell(FIREBALL)
	spell.charges = mini(spell.charges + 1, spell.max_charges)
	_charges = spell.charges
	d.player._emit_spell_charges()


# --- The course -----------------------------------------------------------------------------

func tick(delta: float) -> void:
	if phase == Phase.INTRO:
		_tick_opening(delta)
		return
	if phase == Phase.DONE:
		return
	_watch_first_cast()
	_think += delta
	if _think < THINK_INTERVAL:
		return
	var elapsed: float = _think
	_think = 0.0
	var wolf: Unit = d.shaman()
	if wolf == null:
		phase = Phase.DONE
		d.lose("Die Wölfin ist gefallen.")
		return
	if followers().is_empty() and prisoners_left() == 0:
		phase = Phase.DONE
		d.lose("Kein Anhänger ist mehr am Leben.")
		return
	_tick_posts()
	_tick_patrols(elapsed)
	_tick_catapults()
	_tick_barracks()
	_tick_hints()
	match phase:
		Phase.FREE:
			if _open_cages == cages.size() and _burnt == catapults.size():
				_open_the_way()
		Phase.STONE:
			_tick_pursuers(elapsed, wolf)
			_tick_stone(elapsed)


## Everybody of the player but her, alive.
func followers() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in d.player.units:
		if MissionDirector.is_alive(u) and u != d.player.shaman and not (u is CrewedVehicle):
			out.append(u)
	return out


func prisoners_left() -> int:
	var n: int = 0
	for cage in cages:
		if is_instance_valid(cage):
			n += cage.prisoners_left()
	return n


## The fireball's button stops pulsing once she has thrown one herself.
func _watch_first_cast() -> void:
	if not _hinting:
		return
	var now: int = d.player.get_spell(FIREBALL).charges
	if now < _charges:
		_hinting = false
		d.spell_hint.emit(FIREBALL, false)
	_charges = now


func _tick_opening(delta: float) -> void:
	var rolled: bool = wagon.rolling
	wagon.tick(delta)
	if wagon.rolling:
		_march_escort()
	elif rolled:
		_halt_escort()
	if _fall_time >= 0.0 and _faller != null:
		_fall_time += delta
		var t: float = minf(_fall_time / FALL_TIME, 1.0)
		_faller.position.y = d.cell_pos(sites["muster"]).y + FALL_HEIGHT * (1.0 - t * t)
		if t >= 1.0:
			_fall_time = -1.0
			_faller.play(&"sit")
			if d.is_inside_tree() and DisplayServer.get_name() != "headless":
				ImpactBurst.create(d, _faller.position, ImpactBurst.Style.STONE, 1.4, d.td)
	_think += delta
	if _think < 0.3:
		return
	_think = 0.0
	for u in carriers:
		_tick_carrier(u)


## Back and forth with wood; they make way for the cage and stare while it rolls by.
func _tick_carrier(u: Unit) -> void:
	if not MissionDirector.is_alive(u) or not _carry_legs.has(u.get_instance_id()):
		return
	if wagon.rolling and _watches(u):
		return
	if u.state != Unit.State.IDLE:
		return
	var leg: Array = _carry_legs[u.get_instance_id()]
	var goal: Vector3 = leg[1] if leg[2] else leg[0]
	if MissionDirector.flat_distance(u.position, goal) < 3.5:
		leg[2] = not leg[2]
		goal = leg[1] if leg[2] else leg[0]
	(u as Brave).carried_wood = 0   # an order would put the load down
	d.commands.order_move([u] as Array[Unit], goal
		+ TribeCommands.group_slot_offset(u.get_instance_id() % 6))
	(u as Brave).carried_wood = 2 if leg[2] else 0


## The wagon is near: the worker steps out of its way if it has to, then stands and looks
## until it is well past. True as long as it has nothing else to do.
func _watches(u: Unit) -> bool:
	var id: int = u.get_instance_id()
	var to_wagon: Vector3 = (wagon.position - u.position) * Vector3(1.0, 0.0, 1.0)
	if _watching.has(id):
		if to_wagon.length() > (WATCH_PAST if to_wagon.dot(wagon.front()) > 0.0 else WATCH_AHEAD):
			_watching.erase(id)
			return false
		if u.state == Unit.State.MOVE:
			return true   # on its way out of the lane: one order, not one every time
	var goal: Vector3 = _step_aside(u.position)
	if goal != Vector3.INF:
		_watching[id] = true
		_send_with_load(u, goal)
		return true
	if _watching.has(id):
		u.facing = to_wagon.normalized()
		return true
	if to_wagon.length() < STARE_DIST:
		_watching[id] = true
		if u.state == Unit.State.MOVE:
			_send_with_load(u, u.position)
		return true
	return false


## An order that does not make the worker put its wood down.
func _send_with_load(u: Unit, goal: Vector3) -> void:
	var wood: int = (u as Brave).carried_wood
	(u as Brave).carried_wood = 0
	d.commands.order_move([u] as Array[Unit], goal)
	(u as Brave).carried_wood = wood


## Guards that have nothing to fight walk back to their post.
func _tick_posts() -> void:
	for u in d.tribes[ENEMY].units:
		if not MissionDirector.is_alive(u) or u.state != Unit.State.IDLE:
			continue
		var post: Variant = _posts.get(u.get_instance_id())
		if post != null and MissionDirector.flat_distance(u.position, post) > POST_LEASH:
			d.commands.order_move([u] as Array[Unit], post, false, true)


## Each patrol walks its round, fighting whatever it meets.
func _tick_patrols(delta: float) -> void:
	if not _patrols_out:
		if _patrol_timer < 0.0:
			return
		_patrol_timer -= delta
		if _patrol_timer > 0.0:
			return
		_patrols_out = true
		d.say_once(&"w2_patrol")
	for i in range(patrols.size()):
		var men: Array[Unit] = MissionDirector.living(patrols[i])
		if men.is_empty():
			continue
		var route: Array = PATROL_ROUTES[i]
		var goal: Vector3 = d.cell_pos(sites[route[_route_index[i]]])
		var idle: Array[Unit] = []
		var there: bool = false
		for u in men:
			if u.state == Unit.State.IDLE:
				idle.append(u)
				if MissionDirector.flat_distance(u.position, goal) < 5.0:
					there = true
		if there:
			_route_index[i] = (_route_index[i] + 1) % route.size()
			goal = d.cell_pos(sites[route[_route_index[i]]])
		if not idle.is_empty():
			d.commands.order_move(idle, goal, false, true)


func _tick_catapults() -> void:
	var gone: int = 0
	for siege in catapults:
		if not MissionDirector.is_alive(siege):
			gone += 1
	if gone == _burnt:
		return
	_burnt = gone
	d.set_progress(GOAL_CATAPULTS, _burnt, catapults.size())
	if _burnt == catapults.size():
		d.complete(GOAL_CATAPULTS)
	_mark_next()


## Its guards beaten, the barracks belongs to her people, whole again: they may have
## started to storm it on their own. Torn down before that, there is nothing to win.
func _tick_barracks() -> void:
	if d.objective_done(GOAL_BARRACKS):
		return
	if not MissionDirector.stands(barracks):
		d.fail(GOAL_BARRACKS)
		return
	if not MissionDirector.living(barracks_guards).is_empty():
		return
	barracks.health = barracks.max_health   # before hand_over(), which builds the look anew
	d.building_manager.hand_over(barracks, d.player)
	barracks.rally_point = barracks.edge_spawn_position() + Vector3(0.0, 0.0, 4.0)
	d.reveal(barracks.center_world(), 10.0)
	d.complete(GOAL_BARRACKS)
	d.say_once(&"w2_barracks_done")


func _tick_hints() -> void:
	for siege in catapults:
		if MissionDirector.is_alive(siege) and d.shaman_distance(siege.position) <= HINT_DIST:
			d.say_once(&"w2_catapult")
	if MissionDirector.stands(tower) and tower.crew_count() > 0 \
			and d.shaman_distance(tower.center_world()) <= HINT_DIST:
		d.say_once(&"w2_tower")
	if MissionDirector.stands(barracks) and barracks.tribe_id == ENEMY \
			and d.shaman_distance(barracks.center_world()) <= HINT_DIST + 4.0:
		d.say_once(&"w2_barracks")
	if phase == Phase.FREE and d.shaman_distance(stone_pos) <= HINT_STONE_DIST:
		d.say_once(&"w2_stone_dark")
	if _open_cages > 0 and followers().size() <= FEW_LEFT:
		d.say_once(&"w2_few")


func _on_cage_opened(_cage: PrisonCage, _freed: Array[Unit]) -> void:
	if phase == Phase.INTRO:
		return
	_open_cages += 1
	_give_fireball()
	d.set_progress(GOAL_CAGES, _open_cages, cages.size())
	if _open_cages == 1:
		d.say_once(&"w2_cage_open")
		_patrol_timer = PATROL_DELAY
		for cage in cages:
			if MissionDirector.stands(cage):
				d.reveal(cage.center_world(), 9.0)
	if _open_cages == cages.size():
		d.complete(GOAL_CAGES)
	_mark_next()


## The marker stands over the nearest cage still shut, or the nearest catapult.
func _mark_next() -> void:
	if phase != Phase.FREE:
		return
	var best: float = INF
	var at: Vector3 = Vector3.INF
	var spots: Array[Vector3] = []
	for cage in cages:
		if is_instance_valid(cage) and not cage.is_open:
			spots.append(cage.center_world())
	for siege in catapults:
		if MissionDirector.is_alive(siege):
			spots.append(siege.position)
	for p in spots:
		var dist: float = d.shaman_distance(p)
		if dist < best:
			best = dist
			at = p
	if at != Vector3.INF:
		d.set_marker(at)
	else:
		d.clear_marker()


# --- The way out --------------------------------------------------------------------------------

func _open_the_way() -> void:
	phase = Phase.STONE
	d.say(&"w2_horn")
	d.say(&"w2_stone_call")
	d.add_objective(GOAL_STONE, "Führe deine Anhänger zum Sprungstein")
	d.reveal(stone_pos, 14.0)
	d.set_marker(stone_pos)
	# Out of the pit, or from the muster ground when she is down there herself.
	var from: Vector2i = sites["fire"] + Vector2i(0, 4)
	if d.shaman_distance(d.cell_pos(from)) < PURSUER_MIN_DIST:
		from = sites["muster"]
	pursuers = d.spawn_group(WARRIOR_SCENE, ENEMY, from, PURSUERS)
	for u in pursuers:
		u.set_walk_speed(PURSUER_SPEED)


func _tick_pursuers(delta: float, wolf: Unit) -> void:
	_pursuer_timer -= delta
	if _pursuer_timer > 0.0:
		return
	_pursuer_timer = PURSUER_ORDER_INTERVAL
	var men: Array[Unit] = []
	for u in MissionDirector.living(pursuers):
		if u.state == Unit.State.IDLE or u.state == Unit.State.MOVE:
			men.append(u)
	if not men.is_empty():
		d.commands.order_move(men, wolf.position, false, true)


## Awake while she stands by it with a follower; whoever is close after GLOW_TIME comes.
func _tick_stone(delta: float) -> void:
	var here: Array[Unit] = gathered()
	d.set_progress(GOAL_STONE, here.size(), followers().size())
	var near: float = d.shaman_distance(stone_pos)
	if glow <= 0.0:
		if near > STONE_REACH or here.is_empty():
			return
		glow = 0.001
		d.say_once(&"w2_glow")
	elif near > GATHER_RADIUS:
		glow = 0.0
		if stone != null:
			stone.set_glowing(false)
		return
	if stone != null:
		stone.set_glowing(true)
	glow = minf(glow + delta, GLOW_TIME)
	if glow >= GLOW_TIME and not here.is_empty():
		_jump(here)


## The followers close enough to come along.
func gathered() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in followers():
		if u.in_world and MissionDirector.flat_distance(u.position, stone_pos) <= GATHER_RADIUS:
			out.append(u)
	return out


func _jump(comers: Array[Unit]) -> void:
	phase = Phase.DONE
	saved = comers.size()
	for u in comers:
		if u.unit_kind() == &"warrior":
			saved_warriors += 1
	d.complete(GOAL_STONE)
	d.clear_marker()
	var chasers: Array[Unit] = MissionDirector.living(pursuers)
	if not chasers.is_empty():
		d.commands.order_move(chasers, d.cell_pos(sites["gate"]))
	d.play_cutscene([
		{"call": func() -> void:
			d.see(stone_pos, 22.0, 60.0)
			_join_hands(comers)},
		{"cam": stone_pos, "boom": 16.0, "time": 1.8, "yaw": 0.3},
		{"say": &"w2_end_1"},
		{"cam": stone_pos, "boom": 8.5, "time": 2.0, "yaw": -0.2},
		{"say": &"w2_end_2"},
		{"flash": 0.6},
		{"call": func() -> void: _vanish(comers)},
		{"flash": 1.4},
		{"say": &"w2_end_3"},
		{"call": func() -> void: d.win(victory_text())},
	], false, false)


## Her people in rings around the stone, she in front of it.
func _join_hands(comers: Array[Unit]) -> void:
	var list: Array[Unit] = MissionDirector.living(comers)
	var placed: int = 0
	var ring: int = 0
	while placed < list.size():
		var radius: float = 3.0 + 1.3 * float(ring)
		var room: int = mini(int(TAU * radius / 1.15), list.size() - placed)
		for i in range(room):
			var a: float = TAU * float(i) / float(room) + 0.3 * float(ring)
			d.commands.order_move([list[placed + i]] as Array[Unit],
				stone_pos + Vector3(cos(a), 0.0, sin(a)) * radius)
		placed += room
		ring += 1
	if d.shaman() != null:
		d.commands.order_move([d.shaman()] as Array[Unit], stone_pos + Vector3(0.0, 0.0, 1.9))


## Gone: off the map. They stay in the tribe, so the match is not lost for want of units.
func _vanish(comers: Array[Unit]) -> void:
	for u in comers:
		d.take_out(u)
	d.take_out(d.shaman())
	if stone != null:
		stone.set_glowing(false)


func victory_text() -> String:
	var out: String = "%d Anhänger gerettet" % saved
	if saved_warriors > 0:
		out += ", darunter %d Krieger" % saved_warriors if saved_warriors > 1 else ", darunter ein Krieger"
	return out + "."
