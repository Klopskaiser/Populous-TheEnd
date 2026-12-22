class_name MissionWolf1 extends MissionScript

## Campaign I, mission 1 "Gejagt" on the Dornwildnis (user spec 2026-12-20).
##
## The werewolf is alone: no tribe, no spell, no reincarnation circle; she does not
## know what she is. Hunters of the harpy drive her out of her den.
##   1. Flee: get across the Dornkamm. The hunting party is too strong to stand
##      against; the Holzweg is watched by a horn post, the Wildwechsel is not.
##   2. Bring the village Federhang to its knees: tear down its hunting hall and beat
##      everybody who still carries a weapon there. Side goal: tear down the lumber
##      hut at the Holzweg; while it stands the hall arms up to two more hunters.
##   3. Walk to the totem above the village. There magic floods her and she jumps one
##      world further (story; the jump is no spell in the bar).
## Lost when she dies. Tribe 1 are the harpy's people: no shaman, no AI, driven here.
## They take her for a monster: the unarmed run from her, only the armed fight.

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const HALL_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const TOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const LUMBER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const DEPOT_SCENE: PackedScene = preload("res://scenes/buildings/wood_depot.tscn")
const TOTEM_SCENE: PackedScene = preload("res://scenes/buildings/totem.tscn")

const ENEMY: int = 1

enum Phase { INTRO, FLEE, VILLAGE, TOTEM, DONE }

# --- Mission values (tuned for one werewolf: about 35 damage/s, 300 life) ---------------
## She tears a building down alone: in this mission RAID_MULT times as fast as an
## ordinary raider (user spec 2026-12-22), so 18 life/s instead of
## Balance.RAID_DPS_PER_RAIDER (6). The mission's buildings also stand on far less life
## than in a skirmish.
const RAID_MULT: float = 3.0
const HALL_HP: int = 240       # 13 s
const TOWER_HP: int = 90       # 5 s
const LUMBER_HP: int = 120     # 7 s
## The hunting party at the den: too many to stand against.
const HUNTER_WARRIORS: int = 3
const HUNTER_FIREWARRIORS: int = 2
## How far the party starts from the den, and where it halts during the opening.
const HUNTER_START_DIST: float = 46.0
const HUNTER_HOLD_DIST: float = 34.0
## The party hunts her while she is this close; farther away it loses her track.
const HUNT_SIGHT: float = 40.0
## A guard this far from its post walks back once it has nothing to fight.
const POST_LEASH: float = 5.0
## While hall and lumber hut stand the hall arms a new hunter: the first after
## REINFORCE_FIRST seconds beyond the ridge, then every REINFORCE_INTERVAL, at most
## REINFORCE_MAX. They take post at the gate and at the hall in turn. One warrior she
## beats easily, two at once are a hard fight, three kill her: every post stays at two.
const REINFORCE_FIRST: float = 150.0
const REINFORCE_INTERVAL: float = 90.0
const REINFORCE_MAX: int = 2
## The harpy's people take her for a monster: whoever carries no weapon (braves) runs
## from her in panic when she comes this close, for this long. Only the armed fight.
const FEAR_RADIUS: float = 10.0
const FEAR_TIME: float = 6.0
## North of the ridge's widest flank (WorldDornwildnis.RIDGE_HALF) by this much counts as
## across. Since the ridge became a broad mountain chain (2026-12-21) its flank alone is
## the margin; the pass ends lie PASS_END - RIDGE_HALF further out.
const CROSS_MARGIN: float = 0.0
## The crossing shows the village in a cutscene only if no enemy is this close.
const CUTSCENE_SAFE_DIST: float = 40.0
## At the totem.
const TOTEM_REACH: float = 7.0
## Close views of the cutscenes (user request 2026-12-22), metres: below 8 m the camera
## tilts to a view from the side (CameraRig.near_boom).
const NEAR_WOLF: float = 5.0
const NEAR_HUNTERS: float = 5.5
const NEAR_TOTEM: float = 6.0
## How far the view lifts on its way between the wolf and the hunters (metres).
const NEAR_ARC: float = 14.0
## Trees cleared around the hunters' halt, so nothing hides them (metres).
const HOLD_CLEARING: float = 7.0
## At the end she walks up to this far from the middle of the totem (metres).
const TOTEM_STAND: float = 3.0
## Script decisions run this often, seconds.
const THINK_INTERVAL: float = 0.5
const HINT_HOLZWEG_DIST: float = 28.0
const HINT_CAMP_DIST: float = 24.0
const HINT_GATE_DIST: float = 26.0
const HURT_FRACTION: float = 0.35
## The last armed of the village show themselves (bug report 2026-12-21: the guard goal
## seemed stuck although she had beaten "all four"; the one left sat on a tower or had
## been thrown out of one into the fog). Once the hall is down, or only this many are
## left, the player sees around each of them, and with the hall down the goal marker
## stands over the nearest one.
const SEEK_LEFT: int = 2
const SEEK_RADIUS: float = 7.0
const SEEK_INTERVAL: float = 2.0
## Decor of the world (2026-12-21): bushes per thorn thicket (THICKET_MIN .. +3) and
## fallen logs in the woods.
const THICKET_MIN: int = 4
const FALLEN_LOGS: int = 14

const GOAL_CROSS: StringName = &"cross"
const GOAL_HALL: StringName = &"hall"
const GOAL_GUARDS: StringName = &"guards"
const GOAL_LUMBER: StringName = &"lumber"
const GOAL_TOTEM: StringName = &"totem"

var phase: Phase = Phase.INTRO
var sites: Dictionary = {}
var hunters: Array[Unit] = []
var village_guard: Array[Unit] = []
var village_braves: Array[Unit] = []
var hall: Building = null
var lumber: Building = null
var totem: Building = null
var gate_towers: Array[Watchtower] = []
var horn_post: Watchtower = null
var reinforcements: int = 0

var _guard_total: int = 0
var _posts: Dictionary = {}          # unit instance id -> post (Vector3)
var _hunter_post: Vector3 = Vector3.ZERO
var _hold_pos: Vector3 = Vector3.ZERO
var _hall_post: Vector3 = Vector3.ZERO
var _think: float = 0.0
var _party_hunting: bool = false
var _reinforce_timer: float = REINFORCE_FIRST
var _seek_timer: float = 0.0
## Armed of the harpy's people outside the village guard, alive at the last think
## (instance id -> true): one of them falling does not move the guard goal, and she
## says so once (bug report 2026-12-21: a horn post firewarrior was taken for a guard).
var _outsiders: Dictionary = {}


func mission_id() -> StringName:
	return MissionCatalog.WOLF_1


func lines() -> Dictionary:
	return {
		&"w1_intro_1": {"speaker": "Erzählerin",
			"text": "Die Dornwildnis. Solange sie denken kann, lebt die Wölfin hier allein."},
		&"w1_intro_2": {"speaker": "Wölfin",
			"text": "Rauch im Wind. Schon wieder Fremde in meinem Wald."},
		&"w1_intro_3": {"speaker": "Jäger",
			"text": "Da ist der Bau! Die Harpie will das Fell der Bestie. Treibt sie heraus!"},
		&"w1_intro_4": {"speaker": "Wölfin",
			"text": "Zu viele. Über den Dornkamm, durch den Wildwechsel im Nordwesten. "
				+ "Den kennen sie nicht."},
		&"w1_holzweg": {"speaker": "Wölfin",
			"text": "Der Holzweg. Dahinter steht ihr Hornposten mit Feuerwerfern. "
				+ "Da komme ich nicht ungesehen durch."},
		&"w1_first_blood": {"speaker": "Wölfin",
			"text": "Sie bluten wie jedes andere Tier."},
		&"w1_hurt": {"speaker": "Wölfin",
			"text": "Weg hier. Die Wunden schließen sich, wenn ich Ruhe habe."},
		&"w1_ridge_1": {"speaker": "Wölfin",
			"text": "Da oben am Hang. Federhang nennen sie es. Von dort kommen die Jäger."},
		&"w1_ridge_2": {"speaker": "Wölfin",
			"text": "Solange ihre Jagdhalle steht, habe ich keine Ruhe. Dann hole ich sie mir."},
		&"w1_camp": {"speaker": "Wölfin",
			"text": "Ihre Holzfällerhütte. Ohne Holz keine Speere, ohne Speere keine neuen Jäger."},
		&"w1_lumber_down": {"speaker": "Jäger",
			"text": "Die Hütte am Holzweg ist eingerissen! Das war die Bestie!"},
		&"w1_reinforce": {"speaker": "Jagdmeister",
			"text": "Noch ein Speer aus der Halle! Die Bestie ist diesseits des Kamms."},
		&"w1_gate": {"speaker": "Wölfin",
			"text": "Feuerwerfer auf den Tortürmen. Hinten am Hang führt ein Steig ins Dorf."},
		&"w1_hall_down": {"speaker": "Wölfin",
			"text": "Die Halle liegt. Jetzt die, die noch Speere tragen."},
		&"w1_not_guard": {"speaker": "Wölfin",
			"text": "Der stand nicht in Federhang. Die Wachen des Dorfes stehen an den "
				+ "Tortürmen, am Tor und an der Halle."},
		&"w1_tower_crew": {"speaker": "Wölfin",
			"text": "Oben auf dem Turm sitzt noch einer. An den komme ich nur, "
				+ "wenn ich den Turm einreiße."},
		&"w1_village_down": {"speaker": "Dorfbewohner",
			"text": "Gnade! Wir legen die Speere nieder. Nimm, was du willst, nur geh!"},
		&"w1_totem_call": {"speaker": "Wölfin",
			"text": "Das Ding auf dem Hügel über dem Dorf. Es summt. Es zieht an mir."},
		&"w1_end_1": {"speaker": "Wölfin",
			"text": "Was ist das? Es brennt in mir, und es tut nicht weh."},
		&"w1_end_2": {"speaker": "Erzählerin",
			"text": "Am Totem der Harpie durchflutet sie eine Kraft, für die sie kein Wort hat."},
		&"w1_end_3": {"speaker": "Wölfin",
			"text": "Der Himmel ist voller Inseln. Eine ist ganz nah. Ich muss nur springen."},
		&"w1_end_4": {"speaker": "Erzählerin",
			"text": "So verlässt die Wölfin zum ersten Mal ihre Welt. Eine Welt weit trägt "
				+ "sie der Sprung, weiter nicht."},
	}


# --- The world ----------------------------------------------------------------------------

func build_world() -> Vector2i:
	sites = WorldDornwildnis.sites(d.td)
	var den: Vector2i = sites["den"]
	var village: Vector2i = sites["village"]
	var camp: Vector2i = sites["camp"]
	var gate_top: Vector2i = sites["gate_top"]

	# Clearings: the den, the lumber camp, the village terrace.
	d.clear_trees(den, 9.0)
	d.clear_trees(camp, WorldDornwildnis.CAMP_R)
	d.clear_trees(village, WorldDornwildnis.VILLAGE_R + 2.0)

	# The wolf, alone in her den.
	var wolf: Unit = d.spawn(SHAMAN_SCENE, MissionDirector.PLAYER, den)
	if wolf != null:
		wolf.raid_damage_mult = RAID_MULT

	# The hunting party, on its way from the Holzweg.
	var den_pos: Vector3 = d.cell_pos(den)
	var to_road: Vector3 = d.cell_pos(sites["road_south"]) - den_pos
	to_road.y = 0.0
	to_road = to_road.normalized()
	_hold_pos = den_pos + to_road * HUNTER_HOLD_DIST
	_hunter_post = d.cell_pos(sites["road_south"])
	var hunter_cell: Vector2i = d.nav.world_to_cell(den_pos + to_road * HUNTER_START_DIST)
	hunters = d.spawn_group(WARRIOR_SCENE, ENEMY, hunter_cell, HUNTER_WARRIORS)
	hunters.append_array(d.spawn_group(FIREWARRIOR_SCENE, ENEMY, hunter_cell,
		HUNTER_FIREWARRIORS))

	# Wood gatherers at the far end of the Wildwechsel.
	d.spawn_group(BRAVE_SCENE, ENEMY, sites["trail_north"], 2)

	# The horn post behind the Holzweg.
	horn_post = d.place(TOWER_SCENE, ENEMY, sites["road_north"] - Vector2i(1, 1),
		TOWER_HP) as Watchtower
	d.man_tower(horn_post, FIREWARRIOR_SCENE, 2)

	# The lumber camp: the hut, a pile, the workers and their overseer.
	lumber = d.place(LUMBER_SCENE, ENEMY, camp + Vector2i(-1, -2), LUMBER_HP)
	d.place(DEPOT_SCENE, ENEMY, camp + Vector2i(5, 3))
	# The workers fell trees at the edge of the clearing, out of the hut's earshot.
	d.spawn_group(BRAVE_SCENE, ENEMY, camp + Vector2i(9, -8), 3)
	_post(d.spawn(WARRIOR_SCENE, ENEMY, camp + Vector2i(-5, 4)))

	# Federhang: hunting hall, three huts, the totem on its knoll.
	hall = d.place(HALL_SCENE, ENEMY, village + Vector2i(-2, 2), HALL_HP)
	d.place(HUT_SCENE, ENEMY, village + Vector2i(10, 6))
	d.place(HUT_SCENE, ENEMY, village + Vector2i(2, -20))
	d.place(HUT_SCENE, ENEMY, village + Vector2i(-20, -2))
	totem = d.place(TOTEM_SCENE, ENEMY, sites["totem"] - Vector2i(1, 1))
	village_braves = d.spawn_group(BRAVE_SCENE, ENEMY, village + Vector2i(7, -6), 3)
	village_braves.append_array(d.spawn_group(BRAVE_SCENE, ENEMY, village + Vector2i(-9, -5), 3))

	# The gate: two towers with a firewarrior each and a warrior between them; one
	# more warrior at the hall.
	for side in [-1.0, 1.0]:
		var at: Vector2 = Vector2(gate_top) + WorldDornwildnis.ALONG * 6.0 * side
		var tower: Watchtower = d.place(TOWER_SCENE, ENEMY,
			Vector2i(int(round(at.x)) - 1, int(round(at.y)) - 1), TOWER_HP) as Watchtower
		if tower != null:
			gate_towers.append(tower)
			# Thrown out of a fallen tower, the crew holds the gate at its door.
			for crew in d.man_tower(tower, FIREWARRIOR_SCENE, 1):
				village_guard.append(crew)
				_posts[crew.get_instance_id()] = tower.edge_spawn_position()
	village_guard.append(_post(d.spawn(WARRIOR_SCENE, ENEMY, gate_top)))
	_hall_post = d.cell_pos(village + Vector2i(4, -3))
	village_guard.append(_post(d.spawn(WARRIOR_SCENE, ENEMY, village + Vector2i(4, -3))))
	_guard_total = village_guard.size()

	# Fireplaces (2026-12-21, look only): the hunters' rest at the Holzweg, the
	# lumbermen's fire and the village fire between the huts.
	d.place_fireplace(sites["road_south"] + Vector2i(4, 4), 2, 0.6)
	d.place_fireplace(camp + Vector2i(-6, -5), 1, 2.2)
	d.place_fireplace(village + Vector2i(7, -12), 3, 0.3)

	# The Dornwildnis lives up to its name (2026-12-21): thorn thickets out in the
	# forest (braves clear them, fire burns them; off every way of the mission) and
	# fallen logs between the trees (look only).
	var spots: Array[Vector2i] = WorldDornwildnis.thicket_spots(d.td)
	for i in range(spots.size()):
		d.place_thorns(spots[i], THICKET_MIN + i % 4, 7000 + i)
	var keep: Array[Vector3] = []
	for key in sites:
		keep.append(d.cell_pos(sites[key]))
	d.place_fallen_logs(FALLEN_LOGS, 811, keep)
	d.clear_trees(d.nav.world_to_cell(_hold_pos), HOLD_CLEARING)

	d.set_defeat_text("Die Wölfin ist gefallen.")
	return den


## Remembers where `unit` stands as its post (it walks back there after a fight).
func _post(unit: Unit) -> Unit:
	if unit != null:
		_posts[unit.get_instance_id()] = unit.position
	return unit


# --- The course -----------------------------------------------------------------------------

func start() -> void:
	var den_pos: Vector3 = d.cell_pos(sites["den"])
	var wolf: Unit = d.shaman()
	var wolf_pos: Vector3 = wolf.position if wolf != null else den_pos
	d.play_cutscene([
		{"cam": den_pos, "boom": 30.0, "time": 0.1},
		{"title": 4.0},
		{"cam": wolf_pos, "boom": NEAR_WOLF, "time": 2.5},
		{"say": &"w1_intro_1"},
		{"say": &"w1_intro_2"},
		{"call": _hunters_approach},
		# They come towards the camera.
		{"cam": _hold_pos, "boom": NEAR_HUNTERS, "time": 3.0, "arc": NEAR_ARC,
			"yaw": MissionDirector.look_yaw(den_pos, _hold_pos, 30.0)},
		{"say": &"w1_intro_3"},
		{"cam": wolf_pos, "boom": NEAR_WOLF, "time": 2.2, "arc": NEAR_ARC, "yaw": 0.0},
		{"say": &"w1_intro_4"},
		{"call": _begin_flight},
	])


## Opening: the party walks up to its halt, in the player's sight for the cutscene.
func _hunters_approach() -> void:
	d.commands.order_move(MissionDirector.living(hunters), _hold_pos)
	d.see(_hold_pos, 16.0, 14.0)


func _begin_flight() -> void:
	if phase != Phase.INTRO:
		return
	phase = Phase.FLEE
	d.add_objective(GOAL_CROSS, "Entkomme den Jägern über den Dornkamm")
	var trail: Vector3 = d.cell_pos(sites["trail_south"])
	d.reveal(trail, 14.0)
	d.set_marker(trail)
	_think = THINK_INTERVAL


func tick(delta: float) -> void:
	if phase == Phase.INTRO or phase == Phase.DONE:
		return
	_think += delta
	if _think < THINK_INTERVAL:
		return
	var elapsed: float = _think
	_think = 0.0
	var wolf: Unit = d.shaman()
	if wolf == null:
		return   # she fell: GameState's defeat rule ends the mission
	_tick_hunters(wolf)
	_tick_fear(wolf)
	_tick_posts()
	_tick_hints(wolf)
	match phase:
		Phase.FLEE:
			if is_across(wolf.position):
				_reach_far_side(wolf)
		Phase.VILLAGE:
			_tick_village(elapsed, wolf)
		Phase.TOTEM:
			if MissionDirector.stands(totem) \
					and d.shaman_distance(totem.center_world()) <= TOTEM_REACH:
				_reach_totem()


## North-east of the Dornkamm (the village side)?
func is_across(pos: Vector3) -> bool:
	var half: float = float(d.td.size) * 0.5
	var rel: Vector2 = Vector2(pos.x - half, pos.z - half)
	var u: float = rel.dot(WorldDornwildnis.ALONG)
	var across: float = rel.dot(WorldDornwildnis.SW) - WorldDornwildnis.ridge_offset(u)
	return across < -(WorldDornwildnis.RIDGE_HALF + CROSS_MARGIN)


## The party hunts her while it has her track: south-west of the ridge and within
## HUNT_SIGHT of one of its members. Once she is across, or too far ahead, it gives up
## and goes back to watch the southern end of the Holzweg (it does not follow her
## over the Dornkamm; whoever she wakes there later fights on the ordinary aggro).
func _tick_hunters(wolf: Unit) -> void:
	var party: Array[Unit] = MissionDirector.living(hunters)
	if party.is_empty():
		return
	var hunting: bool = false
	if phase == Phase.FLEE and wolf.is_targetable():
		for h in party:
			if MissionDirector.flat_distance(h.position, wolf.position) <= HUNT_SIGHT:
				hunting = true
				break
	if hunting:
		for h in party:
			if h.state == Unit.State.IDLE or h.state == Unit.State.MOVE:
				d.commands.order_attack([h] as Array[Unit], wolf)
	elif _party_hunting:
		d.commands.order_move(party, _hunter_post, false, true)
	else:
		for h in party:
			if h.state == Unit.State.IDLE \
					and MissionDirector.flat_distance(h.position, _hunter_post) > POST_LEASH:
				d.commands.order_move([h] as Array[Unit], _hunter_post, false, true)
	_party_hunting = hunting


## The unarmed run from the monster.
func _tick_fear(wolf: Unit) -> void:
	if not wolf.is_targetable():
		return   # inside a building nobody sees her
	for u in d.tribes[ENEMY].units:
		if u.unit_kind() != &"brave" or not MissionDirector.is_alive(u) \
				or u.state == Unit.State.PANIC or not u.is_targetable():
			continue
		if MissionDirector.flat_distance(u.position, wolf.position) <= FEAR_RADIUS:
			u.start_panic(wolf.position, FEAR_TIME)


## Guards that have nothing to fight walk back to their post.
func _tick_posts() -> void:
	for u in d.tribes[ENEMY].units:
		if not MissionDirector.is_alive(u) or u.state != Unit.State.IDLE:
			continue
		var post: Variant = _posts.get(u.get_instance_id())
		if post == null:
			continue
		if MissionDirector.flat_distance(u.position, post) > POST_LEASH:
			d.commands.order_move([u] as Array[Unit], post, false, true)


func _tick_hints(wolf: Unit) -> void:
	if d.tribes[ENEMY].units_lost > 0:
		d.say_once(&"w1_first_blood")
	if float(wolf.health) <= float(wolf.max_health) * HURT_FRACTION:
		d.say_once(&"w1_hurt")
	if phase == Phase.FLEE \
			and d.shaman_distance(d.cell_pos(sites["road_south"])) <= HINT_HOLZWEG_DIST:
		d.say_once(&"w1_holzweg")
	if phase == Phase.VILLAGE:
		if MissionDirector.stands(lumber) \
				and d.shaman_distance(lumber.center_world()) <= HINT_CAMP_DIST:
			d.say_once(&"w1_camp")
		if d.shaman_distance(d.cell_pos(sites["gate_foot"])) <= HINT_GATE_DIST:
			d.say_once(&"w1_gate")


# --- Phase 2: the village ---------------------------------------------------------------------

func _reach_far_side(wolf: Unit) -> void:
	phase = Phase.VILLAGE
	d.complete(GOAL_CROSS)
	d.clear_marker()
	var village_pos: Vector3 = d.cell_pos(sites["village"])
	if _enemy_within(wolf.position, CUTSCENE_SAFE_DIST):
		# Somebody is at her heels: no trip with the camera, just her thoughts.
		d.say(&"w1_ridge_1")
		d.say(&"w1_ridge_2")
		_open_village_goals()
		return
	d.play_cutscene([
		{"call": func() -> void: d.see(village_pos, 32.0, 12.0)},
		{"cam": village_pos, "boom": 62.0, "time": 2.2},
		{"say": &"w1_ridge_1"},
		{"say": &"w1_ridge_2"},
		{"call": _open_village_goals},
	])


func _open_village_goals() -> void:
	if d.objective(GOAL_HALL) != null:
		return
	d.add_objective(GOAL_HALL, "Reiße die Jagdhalle von Federhang nieder")
	d.add_objective(GOAL_GUARDS, "Besiege die Wachen von Federhang an Tortürmen, Tor und Halle")
	d.add_objective(GOAL_LUMBER, "Reiße die Holzfällerhütte am Holzweg nieder", true)
	_update_guard_progress()
	_tick_outsiders()
	# She knows the place from the ridge: the ground and what stands on it.
	d.reveal(d.cell_pos(sites["village"]), WorldDornwildnis.VILLAGE_R + 6.0)
	if MissionDirector.stands(lumber):
		d.reveal(lumber.center_world(), 10.0)
	if MissionDirector.stands(hall):
		d.set_marker(hall.center_world())
	_reinforce_timer = REINFORCE_FIRST


func _tick_village(delta: float, wolf: Unit) -> void:
	if d.objective(GOAL_HALL) == null:
		return   # the crossing cutscene still runs
	# Side goal.
	if not MissionDirector.stands(lumber) and not d.objective_done(GOAL_LUMBER):
		d.complete(GOAL_LUMBER)
		d.say_once(&"w1_lumber_down")
	# Main goals.
	var hall_down: bool = not MissionDirector.stands(hall)
	if hall_down and not d.objective_done(GOAL_HALL):
		d.complete(GOAL_HALL)
		d.clear_marker()
		if not armed_left().is_empty():
			d.say_once(&"w1_hall_down")
	_update_guard_progress()
	_tick_outsiders()
	var left: Array[Unit] = armed_left()
	if left.is_empty():
		d.complete(GOAL_GUARDS)
	if hall_down and left.is_empty():
		_village_falls()
		return
	if not left.is_empty() and (hall_down or left.size() <= SEEK_LEFT):
		_seek_last_guards(left, wolf, hall_down, delta)
	# A new hunter for the gate while hall and lumber hut stand.
	if not hall_down and MissionDirector.stands(lumber) and reinforcements < REINFORCE_MAX:
		_reinforce_timer -= delta
		if _reinforce_timer <= 0.0:
			_reinforce_timer = REINFORCE_INTERVAL
			_send_reinforcement()


## The village's armed that still stand against her: alive and still of the village.
func armed_left() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in MissionDirector.living(village_guard):
		if u.tribe_id == ENEMY:
			out.append(u)
	return out


## An armed one who is no guard of the village fell: she says once whom the goal means.
func _tick_outsiders() -> void:
	var now: Dictionary = {}
	for u in d.tribes[ENEMY].units:
		if MissionDirector.is_alive(u) and u.unit_kind() != &"brave" \
				and not village_guard.has(u):
			now[u.get_instance_id()] = true
	for id in _outsiders:
		if not now.has(id):
			if not armed_left().is_empty():
				d.say_once(&"w1_not_guard")
			break
	_outsiders = now


func _update_guard_progress() -> void:
	d.set_progress(GOAL_GUARDS, _guard_total - armed_left().size(), _guard_total)


## The last armed show themselves: a glance through the fog around each, and (hall down)
## the goal marker over the nearest. One on a standing tower is out of her reach: she
## says that she has to tear the tower down.
func _seek_last_guards(left: Array[Unit], wolf: Unit, mark: bool, delta: float) -> void:
	var nearest: Unit = null
	var best: float = INF
	for u in left:
		var dist: float = MissionDirector.flat_distance(u.position, wolf.position)
		if dist < best:
			best = dist
			nearest = u
	if mark:
		d.set_marker(nearest.position)
	if nearest.garrison_housed:
		d.say_once(&"w1_tower_crew")
	_seek_timer -= delta
	if _seek_timer > 0.0:
		return
	_seek_timer = SEEK_INTERVAL
	for u in left:
		d.see(u.position, SEEK_RADIUS, SEEK_INTERVAL + THINK_INTERVAL)


func _send_reinforcement() -> void:
	var u: Unit = d.unit_manager.spawn_unit(WARRIOR_SCENE, ENEMY, hall.edge_spawn_position())
	if u == null:
		return
	reinforcements += 1
	_guard_total += 1
	village_guard.append(u)
	var post: Vector3 = d.cell_pos(sites["gate_top"]) if reinforcements % 2 == 1 else _hall_post
	_posts[u.get_instance_id()] = post
	d.commands.order_move([u] as Array[Unit], post, false, true)
	d.say_once(&"w1_reinforce")
	_update_guard_progress()


func _enemy_within(pos: Vector3, radius: float) -> bool:
	for u in d.tribes[ENEMY].units:
		if MissionDirector.is_alive(u) and u.is_targetable() \
				and u.unit_kind() != &"brave" \
				and MissionDirector.flat_distance(u.position, pos) <= radius:
			return true
	return false


# --- Phase 3: the totem -------------------------------------------------------------------------

func _village_falls() -> void:
	phase = Phase.TOTEM
	# Whoever is left in the village runs out of the gate.
	var runners: Array[Unit] = MissionDirector.living(village_braves)
	if not runners.is_empty():
		d.commands.order_move(runners, d.cell_pos(sites["gate_foot"]))
	d.say(&"w1_village_down")
	d.say(&"w1_totem_call")
	d.add_objective(GOAL_TOTEM, "Geh zum Totem über dem Dorf")
	if MissionDirector.stands(totem):
		d.set_marker(totem.center_world())


func _reach_totem() -> void:
	phase = Phase.DONE
	d.complete(GOAL_TOTEM)
	d.clear_marker()
	var at: Vector3 = totem.center_world()
	var wolf: Unit = d.shaman()
	var from: Vector3 = wolf.position if wolf != null else at + Vector3.BACK
	var out: Vector3 = Vector3(from.x - at.x, 0.0, from.z - at.z).normalized()
	var stand: Vector3 = at + out * TOTEM_STAND
	d.play_cutscene([
		{"call": func() -> void: d.see(at, 18.0, 40.0)},
		{"cam": at, "boom": 26.0, "time": 1.6},
		{"call": func() -> void:
			if d.shaman() != null:
				d.commands.order_move([d.shaman()] as Array[Unit], stand)},
		# Over her shoulder at the totem ...
		{"cam": stand, "boom": NEAR_TOTEM, "time": 2.4,
			"yaw": MissionDirector.look_yaw(stand, at, 35.0)},
		{"say": &"w1_end_1"},
		# ... and with the flash of light from the side, she and the totem.
		{"cam": stand, "boom": NEAR_WOLF, "time": 0.01,
			"yaw": MissionDirector.look_yaw(at, stand, -75.0)},
		{"flash": 1.2},
		{"say": &"w1_end_2"},
		{"say": &"w1_end_3"},
		{"flash": 1.8},
		{"say": &"w1_end_4"},
		{"call": func() -> void: d.win("Die Wölfin springt eine Welt weiter.")},
	], false, false)
