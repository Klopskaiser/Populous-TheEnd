class_name MissionWolf4 extends MissionScript

## Campaign I, mission 4 "Die Hintertür" on the Furtwacht (user spec 2026-12-23,
## docs/kampagne/08_mission_1_4_hintertuer.md).
##
## A river, two fords, and behind each of them half an army she could never beat. She may
## build huts, but nobody knows how to build a barracks: that knowledge lies in the
## Technikerhütte (a training hall) in the right camp on the other bank.
##   1. Find the woodcutter. He tells her of the trail behind the spring.
##   2. Go over the mountain and tear the hall down. From then on she can build barracks.
##   3. Beat the army.
##   4. Leave through the half dug out stone in their camp, with those who stand by her,
##      STONE_CARRIES at most.
## The ALARM starts a clock of five minutes: the hall falls, or a fighter has had one of
## hers in sight for NOTICE_TIME, or the army comes to harm. An alarm before the theft
## takes nothing away: the hall still gives the knowledge when it falls later (user spec).
## When the clock is out the army marches into her camp and hunts everybody; the fog of war
## hides nothing from it any more. Until then the harpy's people see less far than usual.
## Side goal: reach the hall unnoticed.
## Lost when she is dead and no follower is alive. Alone she comes back at her site.
## Tribe 1 are the harpy's people: no shaman, no AI, driven here.

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const CIRCLE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const HALL_SCENE: PackedScene = preload("res://scenes/buildings/training_hall.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BARRACKS_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/firewarrior_camp.tscn")

const ENEMY: int = 1
const FIREBALL: StringName = &"fireball"
const HUT: StringName = &"hut"
const BARRACKS: StringName = &"warrior_camp"

enum Phase { INTRO, SEARCH, SNEAK, STAND, LEAVE, DONE }

# --- Mission values ---------------------------------------------------------------------
## At least this many braves come along, however few were handed on.
const MIN_BRAVES: int = 8
## The army, half of it behind each ford.
const ARMY_WARRIORS: int = 30
const ARMY_FIREWARRIORS: int = 10
## At the alarm and again when it marches it is filled up to this share of her followers, if
## they are that many: an army she grew far past must stay one she could not simply overrun.
const ARMY_PER_FOLLOWER: float = 0.5
const HALL_HP: int = 150
## How far the harpy's people see and from where they attack on their own, until they march.
const SIGHT: float = 6.0
const AGGRO: float = 5.0
## So long one of hers has to stay in a fighter's sight before he raises the alarm.
const NOTICE_TIME: float = 3.0
const ALARM_TIME: float = 300.0
const LAST_CALL: float = 60.0
## The woodcutter talks once she is this close, or one of her people is.
const TALK_WOLF: float = 13.0
const TALK_FOLLOWER: float = 8.0
## He fells what stands this near to the middle of his glade.
const FELL_RADIUS: float = 10.0
const HALL_REACH: float = 9.0
const WORKERS: int = 5
const WORKER_FLEE: float = 7.0
## The lone guard walks between the hall and the stone and stands a while at each end.
const GUARD_REST: float = 9.0
const GUARD_SPEED: float = 2.2
const POST_LEASH: float = 3.5
const ORDER_INTERVAL: float = 3.0
## The last of the army are shown to the player.
const SEEK_LEFT: int = 5
const SEEK_SIGHT: float = 8.0
const STONE_REACH: float = 6.0
const GLOW_TIME: float = 15.0
const GATHER_RADIUS: float = 15.0
## No more than this many come along, the ones closest to the stone (user report 2026-12-24:
## 280 of 600 did, the next mission would be won before it starts).
const STONE_CARRIES: int = 20
const THINK_INTERVAL: float = 0.5
# --- Views ------------------------------------------------------------------------------
const NEAR_WOLF: float = 5.5
const NEAR_MAN: float = 6.5
const ARRIVAL_SIGHT: float = 34.0
const TRAIL_CLEAR: float = 4.0

const GOAL_WOODCUTTER: StringName = &"woodcutter"
const GOAL_HALL: StringName = &"hall"
const GOAL_UNSEEN: StringName = &"unseen"
const GOAL_ARMY: StringName = &"army"
const GOAL_LEAVE: StringName = &"leave"

var phase: Phase = Phase.INTRO
var sites: Dictionary = {}
## Who came along from I.3; set before build_world, else read from the campaign progress.
var brought: Dictionary = {}
var circle: Building = null
var hall: Building = null
var woodcutter: Unit = null
var guard: Unit = null
var workers: Array[Unit] = []
## The two halves of the army, west ford first.
var columns: Array = [[] as Array[Unit], [] as Array[Unit]]
var stone: DecorProp = null
var stone_pos: Vector3 = Vector3.ZERO
## The hall has fallen: she knows how to build a barracks.
var learned: bool = false
## Seconds until the army marches; below 0 nobody has raised the alarm.
var alarm_left: float = -1.0
var marching: bool = false
## How long a fighter has had one of hers in sight.
var noticed: float = 0.0
var glow: float = 0.0
var saved: int = 0
var saved_warriors: int = 0

var _posts: Dictionary = {}          # unit instance id -> post (Vector3)
var _army_health: int = 0
var _think: float = 0.0
var _order: float = 0.0
var _guard_leg: int = 0
var _guard_rest: float = 0.0
var _told: bool = false
var _was_dead: bool = false


func mission_id() -> StringName:
	return MissionCatalog.WOLF_4


func allowed_buildings() -> Array[StringName]:
	return [HUT]


func allowed_spells() -> Array[StringName]:
	return [FIREBALL]


func carry_over() -> Dictionary:
	return {"followers": saved, "warriors": saved_warriors}


func lines() -> Dictionary:
	return {
		&"w4_intro_1": {"speaker": "Erzählerin",
			"text": "Eine Welt weiter. Ein Fluss, zwei Furten, und drüben steht die Harpie."},
		&"w4_intro_2": {"speaker": "Arbeiter",
			"text": "Das sind ja Dutzende. Und hinter der anderen Furt noch einmal so viele."},
		&"w4_intro_3": {"speaker": "Wölfin",
			"text": "Gegen die kommen wir nicht an. Bleibt vom Wasser weg, dann sehen sie uns nicht."},
		&"w4_intro_4": {"speaker": "Arbeiter",
			"text": "Hört ihr das? Dort am Fuß des Berges schlägt jemand Holz. Ganz allein."},
		&"w4_hint_sight": {"speaker": "Hinweis",
			"text": "Die Wachen sehen hier nicht weit. Bleibt ihr zu lange in ihrer Nähe, "
				+ "schlagen sie Alarm."},
		&"w4_talk_1": {"speaker": "Holzfäller",
			"text": "Tut mir nichts! Ich schlage nur Holz für ihre Gruben."},
		&"w4_talk_2": {"speaker": "Wölfin", "text": "Was sucht sie in den Gruben?"},
		&"w4_talk_3": {"speaker": "Holzfäller",
			"text": "Alte Steine. Überall lässt sie danach graben. Meine Leute haben sie auch "
				+ "geholt, und keiner ist zurückgekommen."},
		&"w4_talk_4": {"speaker": "Wölfin", "text": "Wie kommen wir auf die andere Seite?"},
		&"w4_talk_5": {"speaker": "Holzfäller",
			"text": "Nicht über die Furten. Seht ihr die Quelle? Dahinter führt ein Pfad über den "
				+ "Berg. Den bewacht niemand."},
		&"w4_talk_6": {"speaker": "Holzfäller",
			"text": "Er endet in ihrer rechten Basis. Dort steht eine einzige Wache, und in der "
				+ "Technikerhütte liegen alle ihre Baupläne."},
		&"w4_talk_7": {"speaker": "Wölfin",
			"text": "Dann gehen wir durch die Hintertür. Komm mit uns."},
		&"w4_woodcutter_dead": {"speaker": "Arbeiter",
			"text": "Er zeigt auf den Berg, hinter die Quelle. Da oben muss ein Pfad sein!"},
		&"w4_pass": {"speaker": "Wölfin",
			"text": "Von hier oben sieht man alles. Und keiner von ihnen schaut herauf."},
		&"w4_hall_1": {"speaker": "Arbeiter",
			"text": "Die Baupläne! So also baut man eine Kaserne."},
		&"w4_hall_2": {"speaker": "Wölfin",
			"text": "Und das hier? Drei große Steine, und darüber der Mond."},
		&"w4_hall_3": {"speaker": "Arbeiter",
			"text": "Danach graben sie? Es sieht aus wie ein Gebet."},
		&"w4_horn": {"speaker": "Hauptmann",
			"text": "Die Technikerhütte ist gefallen! Alle Mann sammeln, wir holen sie uns!"},
		&"w4_seen": {"speaker": "Hauptmann",
			"text": "Da drüben! Die Entlaufenen! Blast das Horn, alle Mann sammeln!"},
		&"w4_five": {"speaker": "Arbeiter",
			"text": "Sie sammeln sich. Uns bleiben fünf Minuten, dann kommen sie alle."},
		&"w4_hint_still": {"speaker": "Hinweis",
			"text": "Die Technikerhütte steht noch. Auch jetzt lernst du den Bau der Kaserne, "
				+ "wenn sie fällt."},
		&"w4_hint_barracks": {"speaker": "Hinweis",
			"text": "Neu bei den Gebäuden: die Kaserne. Schicke Anhänger hinein, und sie "
				+ "kommen als Krieger heraus."},
		&"w4_last_call": {"speaker": "Arbeiter", "text": "Noch eine Minute! An die Furten!"},
		&"w4_march": {"speaker": "Hauptmann",
			"text": "Vorwärts! Wir wissen, wo sie sind. Keiner entkommt!"},
		&"w4_half": {"speaker": "Arbeiter", "text": "Sie wanken! Haltet durch!"},
		&"w4_reborn": {"speaker": "Arbeiter", "text": "Der Steinkreis leuchtet! Sie ist zurück."},
		&"w4_won_1": {"speaker": "Arbeiter",
			"text": "Sie sind geschlagen. Wir haben eine ganze Armee geschlagen!"},
		&"w4_won_2": {"speaker": "Wölfin",
			"text": "Das war nur, was sie hiergelassen hat. Sie reist zwischen den Welten wie ich. "
				+ "Wenn sie davon hört, kommt sie selbst."},
		&"w4_won_3": {"speaker": "Wölfin",
			"text": "In ihrer Basis steht ein halb ausgegrabener Stein. Er summt. Aber mehr als "
				+ "zwanzig von uns trägt er nicht."},
		&"w4_won_4": {"speaker": "Arbeiter",
			"text": "Dann verstecken sich die anderen in den Bergen. Dort findet sie keiner."},
		&"w4_won_hall": {"speaker": "Wölfin",
			"text": "Die Technikerhütte steht noch. Ohne ihre Pläne gehen wir hier nicht weg."},
		&"w4_glow": {"speaker": "Wölfin", "text": "Er wacht auf. Wer mitkommt, dicht heran!"},
		&"w4_end_1": {"speaker": "Arbeiter", "text": "Und was machen wir mit der Zeichnung?"},
		&"w4_end_2": {"speaker": "Wölfin",
			"text": "Wir suchen diese drei Steine. Ich will wissen, was sie damit vorhat."},
		&"w4_end_3": {"speaker": "Erzählerin",
			"text": "Bisher ist sie geflohen oder ihrer Neugier gefolgt. Jetzt weiß sie, wonach "
				+ "sie sucht."},
	}


# --- The world ----------------------------------------------------------------------------

func build_world() -> Vector2i:
	sites = WorldFurtwacht.sites(d.td)
	var camp: Vector2i = sites["camp"]
	_clear_the_land()

	# She and whoever came along from the village.
	circle = d.place(CIRCLE_SCENE, MissionDirector.PLAYER, sites["circle"] - Vector2i.ONE)
	d.spawn(SHAMAN_SCENE, MissionDirector.PLAYER, camp)
	if brought.is_empty():
		brought = CampaignProgress.carry(CampaignCatalog.key_for_mission(MissionCatalog.WOLF_3))
	var warriors: int = int(brought.get("warriors", 0))
	d.spawn_group(BRAVE_SCENE, MissionDirector.PLAYER, camp + Vector2i(1, -4),
		maxi(MIN_BRAVES, int(brought.get("followers", 0)) - warriors))
	d.spawn_group(WARRIOR_SCENE, MissionDirector.PLAYER, camp + Vector2i(-6, -3), warriors)

	# The harpy's people: near-sighted until they march.
	var foe: Tribe = d.tribes[ENEMY]
	foe.sight_cap = SIGHT
	foe.aggro_cap = AGGRO
	_build_right_base()
	_build_left_base()
	for i in range(columns.size()):
		var post: Vector2i = sites["post_%d" % (i + 1)]
		@warning_ignore("integer_division")
		_enlist(i, WARRIOR_SCENE, post + Vector2i(0, 1), ARMY_WARRIORS / 2)
		@warning_ignore("integer_division")
		_enlist(i, FIREWARRIOR_SCENE, post + Vector2i(0, -5), ARMY_FIREWARRIORS / 2)
		d.place_fireplace(post + Vector2i(-9, -5), 3, 0.6)
		d.place_prop(&"sword_rack", post + Vector2i(8, -6), 0.4)
		d.place_prop(&"wood_stack", post + Vector2i(11, -3), 1.2)
	_army_health = _health_of_army()

	woodcutter = d.spawn(BRAVE_SCENE, ENEMY, sites["glade"])
	d.place_prop(&"wood_stack", sites["glade"] + Vector2i(4, -3), 0.5)
	if d.tree_manager != null:
		for offset in [Vector2i(-6, -4), Vector2i(-7, 2), Vector2i(-2, -7), Vector2i(5, 5), Vector2i(-4, 6)]:
			d.tree_manager.spawn_tree(sites["glade"] + offset, TreeResource.MAX_STAGE)

	if d.is_inside_tree() and DisplayServer.get_name() != "headless":
		d.add_child(WorldFurtwacht.create_fall(d.td))
	var keep: Array[Vector3] = []
	for key in sites:
		keep.append(d.cell_pos(sites[key]))
	d.place_fallen_logs(9, 1311, keep)
	d.set_defeat_text("Die Wölfin und alle ihre Anhänger sind gefallen.")
	return camp


func _clear_the_land() -> void:
	d.clear_trees(sites["camp"], WorldFurtwacht.CAMP_R - 3.0)
	d.clear_trees(sites["right_base"], WorldFurtwacht.RIGHT_BASE_R)
	d.clear_trees(sites["left_base"], WorldFurtwacht.LEFT_BASE_R)
	d.clear_trees(sites["glade"], 4.5)
	d.clear_trees(sites["circle"], 5.0)
	for i in range(1, 3):
		d.clear_trees(sites["post_%d" % i], 13.0)
		d.clear_trees(sites["ford_%d" % i], 20.0)
		d.clear_trees(sites["landing_%d" % i], 7.0)
	var points: PackedVector2Array = WorldFurtwacht.trail_points(d.td)
	for i in range(1, points.size()):
		for k in range(8):
			d.clear_trees(Vector2i(points[i - 1].lerp(points[i], float(k) / 8.0)), TRAIL_CLEAR)


## The hall with the plans, the stone they are digging out, one guard, a few workers.
func _build_right_base() -> void:
	var at: Vector2i = sites["right_base"]
	stone_pos = d.cell_pos(sites["stone"])
	stone = d.place_prop_at(&"jump_stone", stone_pos, 1.1)
	d.block_ground(stone_pos, 2)
	hall = d.place(HALL_SCENE, ENEMY, sites["hall"] - Vector2i(2, 2), HALL_HP)
	d.place(HUT_SCENE, ENEMY, at + Vector2i(10, -9))
	d.place(HUT_SCENE, ENEMY, at + Vector2i(11, 4))
	d.place(HUT_SCENE, ENEMY, at + Vector2i(-8, 8))
	d.place_prop(&"wood_stack", at + Vector2i(-10, -13), 0.3)
	d.place_prop(&"wood_stack", at + Vector2i(-19, -6), 1.4)
	d.place_fireplace(at + Vector2i(-6, 1), 2, 1.1)
	guard = d.spawn(WARRIOR_SCENE, ENEMY, sites["hall"] + Vector2i(-2, 6))
	guard.set_walk_speed(GUARD_SPEED)
	workers = d.spawn_group(BRAVE_SCENE, ENEMY, sites["stone"] + Vector2i(1, 3), WORKERS)


func _build_left_base() -> void:
	var at: Vector2i = sites["left_base"]
	d.place(BARRACKS_SCENE, ENEMY, at + Vector2i(-2, -3))
	d.place(TEMPLE_SCENE, ENEMY, at + Vector2i(8, -10))
	d.place(HUT_SCENE, ENEMY, at + Vector2i(-13, -11))
	d.place(HUT_SCENE, ENEMY, at + Vector2i(-14, 0))
	d.place(HUT_SCENE, ENEMY, at + Vector2i(-6, 9))
	d.place(HUT_SCENE, ENEMY, at + Vector2i(5, 9))
	d.place_fireplace(at + Vector2i(1, 5), 3, 0.2)
	d.place_prop(&"sword_rack", at + Vector2i(6, 1), 0.0)


## `count` soldiers of column `index`, who stand where they were put.
func _enlist(index: int, scene: PackedScene, cell: Vector2i, count: int) -> void:
	for u in d.spawn_group(scene, ENEMY, cell, count):
		(columns[index] as Array[Unit]).append(u)
		_posts[u.get_instance_id()] = u.position


# --- The course -----------------------------------------------------------------------------

func start() -> void:
	var camp: Vector3 = d.cell_pos(sites["camp"])
	var wolf: Unit = d.shaman()
	var wolf_pos: Vector3 = wolf.position if wolf != null else camp
	var west: Vector3 = d.cell_pos(sites["post_1"])
	var east: Vector3 = d.cell_pos(sites["post_2"])
	var glade: Vector3 = d.cell_pos(sites["glade"])
	d.reveal(camp, ARRIVAL_SIGHT)
	d.play_cutscene([
		{"call": func() -> void:
			d.see(camp, ARRIVAL_SIGHT, 40.0)
			d.see(west, 26.0, 34.0)
			d.see(east, 26.0, 34.0)
			d.see(glade, 13.0, 45.0)},
		{"cam": camp, "boom": 42.0, "time": 0.1},
		{"title": 4.0},
		{"cam": east + Vector3(0.0, 0.0, 9.0), "boom": 34.0, "time": 2.6},
		{"say": &"w4_intro_1"},
		{"cam": west + Vector3(0.0, 0.0, 9.0), "boom": 34.0, "time": 2.4},
		{"say": &"w4_intro_2"},
		{"cam": wolf_pos, "boom": NEAR_WOLF, "time": 2.2},
		{"say": &"w4_intro_3"},
		{"cam": glade, "boom": 17.0, "time": 2.2},
		{"say": &"w4_intro_4"},
		{"call": _begin_search},
	])


func _begin_search() -> void:
	if phase != Phase.INTRO:
		return
	phase = Phase.SEARCH
	d.add_objective(GOAL_WOODCUTTER, "Sprich mit dem Holzfäller am Fuß des Berges")
	d.set_marker(d.cell_pos(sites["glade"]))
	d.say(&"w4_hint_sight")


func tick(delta: float) -> void:
	if phase == Phase.INTRO or phase == Phase.DONE:
		return
	_think += delta
	if _think < THINK_INTERVAL:
		return
	var elapsed: float = _think
	_think = 0.0
	if d.shaman() == null and followers().is_empty():
		phase = Phase.DONE
		d.lose("Die Wölfin und alle ihre Anhänger sind gefallen.")
		return
	_tick_wolf()
	if phase == Phase.SEARCH:
		_tick_woodcutter()
	if phase == Phase.SNEAK:
		_tick_way()
	if phase == Phase.LEAVE:
		_tick_stone(elapsed)
		return
	_tick_army(elapsed)
	_tick_base(elapsed)


## Everybody of the player but her, alive (also those inside the huts).
func followers() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in d.player.units:
		if MissionDirector.is_alive(u) and u != d.player.shaman and u.counts_population:
			out.append(u)
	return out


## The living soldiers of both columns.
func army() -> Array[Unit]:
	var out: Array[Unit] = []
	for column in columns:
		out.append_array(MissionDirector.living(column))
	return out


func army_size() -> int:
	return columns[0].size() + columns[1].size()


func is_alarmed() -> bool:
	return alarm_left >= 0.0


func _tick_wolf() -> void:
	if d.shaman() == null:
		_was_dead = true
	elif _was_dead:
		_was_dead = false
		d.say_once(&"w4_reborn")


## One of the player's people on the map within `radius` metres of `pos`, the nearest one.
func intruder_near(pos: Vector3, radius: float) -> Unit:
	var best: Unit = null
	var best_d: float = radius
	for u in d.player.units:
		if MissionDirector.is_alive(u) and u.in_world:
			var dist: float = MissionDirector.flat_distance(u.position, pos)
			if dist <= best_d:
				best_d = dist
				best = u
	return best


# --- The woodcutter -----------------------------------------------------------------------------

func _tick_woodcutter() -> void:
	if not MissionDirector.is_alive(woodcutter):
		d.say_once(&"w4_woodcutter_dead")
		_show_the_way()
		return
	# The marked glade counts as much as the man: he may stand behind a tree at its edge.
	if d.shaman_distance(woodcutter.position) <= TALK_WOLF \
			or intruder_near(woodcutter.position, TALK_FOLLOWER) != null \
			or intruder_near(d.cell_pos(sites["glade"]), TALK_FOLLOWER) != null:
		_talk()
		return
	var man: Brave = woodcutter as Brave
	if man.state == Unit.State.IDLE or man.task == Brave.Task.DELIVER:
		_send_to_work(man, sites["glade"])


## A worker of the harpy fells what stands near `cell` and carries it to the middle. Left to
## himself he would bring it to the nearest hut of his tribe, across the river in the right
## base, and be put to work there (user report 2026-12-24: the talk came minutes late).
func _send_to_work(man: Brave, cell: Vector2i) -> void:
	var middle: Vector3 = d.cell_pos(cell)
	if man.carried_wood > 0:
		man.carry_hold = true   # else he takes no order where to put it
		d.commands.order_drop_wood([man] as Array[Unit], middle)
		return
	if d.tree_manager == null:
		return
	var best: TreeResource = null
	var best_d: float = FELL_RADIUS
	for tree in d.tree_manager.trees:
		if is_instance_valid(tree) and tree.is_fellable():
			var dist: float = MissionDirector.flat_distance(tree.position, middle)
			if dist < best_d:
				best_d = dist
				best = tree
	if best != null:
		d.commands.order_chop([man] as Array[Unit], best)


func _talk() -> void:
	var man: Vector3 = woodcutter.position
	var wolf: Unit = d.shaman()
	var other: Unit = wolf if wolf != null and d.shaman_distance(man) < 20.0 \
		else intruder_near(man, TALK_FOLLOWER)
	var near: Vector3 = other.position if other != null else man
	var spring: Vector3 = WorldFurtwacht.water_point(d.td, Vector3(4.0, 8.0, 0.0), 0.0)
	var points: PackedVector2Array = WorldFurtwacht.trail_points(d.td)
	var ridge: Vector3 = Vector3(points[3].x, d.td.get_height(points[3].x, points[3].y), points[3].y)
	phase = Phase.SNEAK   # nothing else may start it a second time
	# One of hers from the first word on: nobody lays hands on him, and he stops his work.
	woodcutter.convert_to_tribe(d.player)
	d.commands.order_move([woodcutter] as Array[Unit], man)
	d.play_cutscene([
		{"cam": man, "boom": NEAR_MAN, "time": 1.4, "yaw": d.open_yaw(man, 0.0)},
		{"say": &"w4_talk_1"},
		{"cam": near, "boom": NEAR_WOLF, "time": 1.0, "yaw": d.open_yaw(near, 0.0)},
		{"say": &"w4_talk_2"},
		{"cam": man, "boom": NEAR_MAN, "time": 1.0, "yaw": d.open_yaw(man, 0.0)},
		{"say": &"w4_talk_3"},
		{"say": &"w4_talk_4"},
		{"call": func() -> void:
			d.see(spring, 24.0, 60.0)
			_show_the_trail(60.0)},
		{"cam": spring, "boom": 34.0, "time": 2.4, "yaw": 0.0},
		{"say": &"w4_talk_5"},
		{"cam": ridge, "boom": 38.0, "time": 2.4, "yaw": 0.0},
		{"wait": 0.6},
		{"call": func() -> void: d.see(hall.center_world(), 20.0, 40.0)},
		{"cam": hall.center_world(), "boom": 30.0, "time": 2.6, "yaw": 0.0},
		{"say": &"w4_talk_6"},
		{"cam": near, "boom": NEAR_WOLF + 1.0, "time": 1.8, "yaw": d.open_yaw(near, 0.0)},
		{"say": &"w4_talk_7"},
		{"call": _show_the_way},
	])


func _show_the_trail(seconds: float) -> void:
	for p in WorldFurtwacht.trail_points(d.td):
		var at: Vector3 = Vector3(p.x, d.td.get_height(p.x, p.y), p.y)
		d.reveal(at, 11.0)
		d.see(at, 11.0, seconds)


func _show_the_way() -> void:
	phase = Phase.STAND if learned else Phase.SNEAK
	d.complete(GOAL_WOODCUTTER)
	if learned:
		return
	_show_the_trail(4.0)
	d.reveal(hall.center_world(), 16.0)
	d.add_objective(GOAL_HALL, "Zerstöre die Technikerhütte in der rechten Basis")
	if not is_alarmed():
		d.add_objective(GOAL_UNSEEN, "Erreiche sie, ohne bemerkt zu werden", true)
	d.set_marker(d.cell_pos(sites["trail_foot"]))
	_told = true


## Up the trail, then the marker moves on to the hall.
func _tick_way() -> void:
	if not _told or learned:
		return
	if d.marker_reached and d.marker_pos.distance_to(hall.center_world()) > 5.0:
		d.set_marker(hall.center_world())
	if intruder_near(d.cell_pos(sites["trail_mid"]), 6.0) != null:
		d.say_once(&"w4_pass")


# --- The right base ------------------------------------------------------------------------------

func _tick_base(delta: float) -> void:
	if not learned:
		if not MissionDirector.stands(hall):
			_hall_falls()
			return
		var goal: MissionObjective = d.objective(GOAL_UNSEEN)
		if goal != null and goal.is_open() and not is_alarmed() and noticed <= 0.0 \
				and intruder_near(hall.center_world(), HALL_REACH) != null:
			d.complete(GOAL_UNSEEN)
	if not marching and MissionDirector.is_alive(guard) and guard.state == Unit.State.IDLE:
		_guard_rest -= delta
		if _guard_rest <= 0.0:
			_guard_rest = GUARD_REST
			_guard_leg = 1 - _guard_leg
			var to: Vector2i = sites["hall"] + Vector2i(-2, 6) if _guard_leg == 0 \
				else sites["stone"] + Vector2i(4, 1)
			d.commands.order_move([guard] as Array[Unit], d.cell_pos(to))
	for u in MissionDirector.living(workers):
		if intruder_near(u.position, WORKER_FLEE) != null:
			_run_away(u)


## The workers do not fight: they run into the woods in the north.
func _run_away(worker: Unit) -> void:
	workers.erase(worker)
	d.commands.order_move([worker] as Array[Unit],
		d.cell_pos(sites["right_base"] + Vector2i(-24, -34)))


## The plans are hers. Whoever has not raised the alarm yet does so now.
func _hall_falls() -> void:
	learned = true
	phase = Phase.STAND
	var at: Vector3 = d.cell_pos(sites["hall"])
	d.complete(GOAL_WOODCUTTER)
	d.add_objective(GOAL_HALL, "Zerstöre die Technikerhütte in der rechten Basis")
	d.complete(GOAL_HALL)
	if d.objective(GOAL_UNSEEN) != null and d.objective(GOAL_UNSEEN).is_open():
		d.complete(GOAL_UNSEEN)   # brought down from afar
	d.clear_marker()
	d.unlock_building(BARRACKS)
	var steps: Array = [
		{"call": func() -> void: d.see(at, 18.0, 30.0)},
		{"cam": at, "boom": 13.0, "time": 1.6, "yaw": 0.0},
		{"say": &"w4_hall_1"},
		{"say": &"w4_hall_2"},
		{"say": &"w4_hall_3"},
	]
	if not is_alarmed():
		var post: Vector3 = d.cell_pos(sites["post_2"])
		steps.append_array([
			{"call": func() -> void: d.see(post, 22.0, 20.0)},
			{"cam": post, "boom": 30.0, "time": 1.8, "yaw": 0.0},
			{"say": &"w4_horn"},
			{"call": raise_alarm},
		])
	d.play_cutscene(steps)
	d.say(&"w4_hint_barracks")


# --- The army ------------------------------------------------------------------------------------

func _health_of_army() -> int:
	var sum: int = 0
	for u in army():
		sum += u.health
	return sum


func _tick_army(delta: float) -> void:
	var men: Array[Unit] = army()
	if is_alarmed():
		d.set_progress(GOAL_ARMY, army_size() - men.size(), army_size())
		if men.is_empty():
			_army_beaten()
			return
	else:
		_watch(men, delta)
		if not is_alarmed():
			_return_to_posts(men)
			return
	if marching:
		_hunt(men, delta)
		return
	_return_to_posts(men)
	if not d.in_cutscene():
		alarm_left = maxf(alarm_left - delta, 0.0)   # a cutscene costs her no time
	var seconds: int = int(ceil(alarm_left))
	@warning_ignore("integer_division")
	d.set_bar("Die Armee greift an in %d:%02d" % [seconds / 60, seconds % 60], alarm_left / ALARM_TIME)
	if alarm_left <= LAST_CALL:
		d.say_once(&"w4_last_call")
	if alarm_left <= 0.0:
		_march(men)


## Has anybody noticed them? Fighters only, workers and buildings see nothing.
func _watch(men: Array[Unit], delta: float) -> void:
	var health: int = _health_of_army()
	if health < _army_health:
		_notice()   # somebody hurt them: no need to look twice
		return
	_army_health = health
	var seen: bool = false
	for u in men:
		if intruder_near(u.position, SIGHT) != null:
			seen = true
			break
	if not seen and MissionDirector.is_alive(guard):
		seen = intruder_near(guard.position, SIGHT) != null
	var before: float = noticed
	noticed = clampf(noticed + (delta if seen else -delta), 0.0, NOTICE_TIME)
	if noticed >= NOTICE_TIME:
		_notice()
	elif noticed > 0.0:
		d.set_bar("Eine Wache wird aufmerksam", noticed / NOTICE_TIME)
	elif before > 0.0:
		d.clear_bar()


func _notice() -> void:
	d.say(&"w4_seen")
	raise_alarm()
	if d.objective(GOAL_UNSEEN) != null:
		if d.objective(GOAL_UNSEEN).is_open():
			d.fail(GOAL_UNSEEN)
	if not learned:
		d.say(&"w4_hint_still")


## The clock starts, once. Nothing sets it back.
func raise_alarm() -> void:
	if is_alarmed():
		return
	alarm_left = ALARM_TIME
	noticed = 0.0
	d.say(&"w4_five")
	if MissionDirector.is_alive(guard):
		(columns[1] as Array[Unit]).append(guard)   # from now on he is one of the army
	_fill_up()
	d.add_objective(GOAL_ARMY, "Besiege die Armee der Harpie")
	d.set_progress(GOAL_ARMY, army_size() - army().size(), army_size())


## Counts the fallen too: whoever beat a part of the army already has earned that.
func _fill_up() -> void:
	var short: int = int(ceil(float(followers().size()) * ARMY_PER_FOLLOWER)) - army_size()
	if short > 0:
		_reinforce(short)


## More come out of the left base and line up with the western column.
func _reinforce(count: int) -> void:
	var post: Vector3 = d.cell_pos(sites["post_1"])
	var from: int = (columns[0] as Array[Unit]).size()
	@warning_ignore("integer_division")
	_enlist(0, WARRIOR_SCENE, sites["left_base"] + Vector2i(2, 16), count - count / 4)
	@warning_ignore("integer_division")
	_enlist(0, FIREWARRIOR_SCENE, sites["left_base"] + Vector2i(2, 20), count / 4)
	var men: Array[Unit] = (columns[0] as Array[Unit]).slice(from)
	for i in range(men.size()):
		@warning_ignore("integer_division")
		var spot: Vector3 = post + Vector3(float(i % 8) * 1.5 - 5.0, 0.0, -11.0 - float(i / 8) * 1.5)
		_posts[men[i].get_instance_id()] = spot


## Whoever stands idle away from his post goes back to it.
func _return_to_posts(men: Array[Unit]) -> void:
	for u in men:
		var post: Vector3 = _posts.get(u.get_instance_id(), u.position)
		if u.state == Unit.State.IDLE and MissionDirector.flat_distance(u.position, post) > POST_LEASH:
			d.commands.order_move([u] as Array[Unit], post)


## The clock is out: over both fords into her camp. Nothing is hidden from them any more.
func _march(men: Array[Unit]) -> void:
	marching = true
	d.clear_bar()
	_fill_up()
	var foe: Tribe = d.tribes[ENEMY]
	foe.sight_cap = INF
	foe.aggro_cap = INF
	if d.fog != null:
		var half: float = float(d.td.size) * 0.5
		d.fog.add_eye(ENEMY, Vector3(half, 0.0, half), half * 1.5, 1.0e9)
	d.say(&"w4_march")
	d.see(d.cell_pos(sites["ford_1"]), 18.0, 14.0)
	d.see(d.cell_pos(sites["ford_2"]), 18.0, 14.0)
	if MissionDirector.is_alive(guard):
		guard.set_walk_speed(Balance.WARRIOR_SPEED)
	for column in columns:
		var free: Array[Unit] = MissionDirector.living(column)
		if not free.is_empty():
			d.commands.order_move(free, d.cell_pos(sites["camp"]), false, true)
	_order = ORDER_INTERVAL
	if men.size() * 2 < army_size():
		d.say_once(&"w4_half")


## Whoever has nothing to do goes for the nearest of hers, wherever they hide; when nobody is
## about any more, for the huts they sit in.
func _hunt(men: Array[Unit], delta: float) -> void:
	if men.size() * 2 < army_size():
		d.say_once(&"w4_half")
	_order -= delta
	if _order > 0.0:
		return
	_order = ORDER_INTERVAL
	if men.size() <= SEEK_LEFT:
		for u in men:
			d.see(u.position, SEEK_SIGHT, ORDER_INTERVAL + THINK_INTERVAL)
	for column in columns:
		var idle: Array[Unit] = []
		var middle: Vector3 = Vector3.ZERO
		for u in MissionDirector.living(column):
			if u.state == Unit.State.IDLE:
				idle.append(u)
				middle += u.position
		if idle.is_empty():
			continue
		middle /= float(idle.size())
		var prey: Unit = intruder_near(middle, INF)
		if prey != null:
			d.commands.order_move(idle, prey.position, false, true)
			continue
		var house: Building = _nearest_house(middle)
		if house != null:
			d.commands.order_attack_building(idle, house)


func _nearest_house(pos: Vector3) -> Building:
	var best: Building = null
	var best_d: float = INF
	for b in d.player.buildings:
		if MissionDirector.stands(b) and b.is_attackable():
			var dist: float = MissionDirector.flat_distance(b.center_world(), pos)
			if dist < best_d:
				best_d = dist
				best = b
	return best


func _army_beaten() -> void:
	d.complete(GOAL_ARMY)
	d.clear_bar()
	if not learned:
		# Beaten without the plans: the hall is still what she came for.
		if d.say_once(&"w4_won_hall"):
			_show_the_way()
			d.set_marker(hall.center_world())
		return
	if d.in_cutscene():
		return
	phase = Phase.LEAVE
	for u in MissionDirector.living(workers):
		_run_away(u)
	var wolf: Unit = d.shaman()
	var at: Vector3 = wolf.position if wolf != null else d.cell_pos(sites["camp"])
	var steps: Array = [
		{"cam": at, "boom": NEAR_WOLF + 2.0, "time": 1.4},
		{"say": &"w4_won_1"},
		{"say": &"w4_won_2"},
		{"call": func() -> void: d.see(stone_pos, 18.0, 20.0)},
		{"cam": stone_pos, "boom": 17.0, "time": 2.4, "yaw": 0.0},
		{"say": &"w4_won_3"},
	]
	if followers().size() > STONE_CARRIES:
		steps.append({"say": &"w4_won_4"})
	steps.append({"call": func() -> void:
		d.reveal(stone_pos, 14.0)
		d.add_objective(GOAL_LEAVE,
			"Führe bis zu %d deiner Leute zum Stein in der rechten Basis" % STONE_CARRIES)
		d.set_marker(stone_pos)})
	d.play_cutscene(steps)


# --- The way out -----------------------------------------------------------------------------------

## The followers close enough to the stone to come along: the closest STONE_CARRIES of them.
func gathered() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in followers():
		if u.in_world and MissionDirector.flat_distance(u.position, stone_pos) <= GATHER_RADIUS:
			out.append(u)
	if out.size() > STONE_CARRIES:
		out.sort_custom(func(a: Unit, b: Unit) -> bool:
			return MissionDirector.flat_distance(a.position, stone_pos) \
				< MissionDirector.flat_distance(b.position, stone_pos))
		out.resize(STONE_CARRIES)
	return out


## The stone wakes while she stands by it with one of hers (alone only when nobody is left);
## those gathered after GLOW_TIME come along.
func _tick_stone(delta: float) -> void:
	if d.objective(GOAL_LEAVE) == null or d.in_cutscene():
		return
	var here: Array[Unit] = gathered()
	var all: int = followers().size()
	d.set_progress(GOAL_LEAVE, here.size(), mini(all, STONE_CARRIES))
	var near: float = d.shaman_distance(stone_pos)
	if glow <= 0.0:
		if near > STONE_REACH or (here.is_empty() and all > 0):
			return
		d.say_once(&"w4_glow")
	elif near > GATHER_RADIUS:
		glow = 0.0
		d.clear_bar()
		if stone != null:
			stone.set_glowing(false)
		return
	if stone != null:
		stone.set_glowing(true)
	glow = minf(glow + delta, GLOW_TIME)
	d.set_bar("Der Stein erwacht", glow / GLOW_TIME)
	if glow >= GLOW_TIME and (not here.is_empty() or all == 0):
		_leave(here)


func _leave(comers: Array[Unit]) -> void:
	phase = Phase.DONE
	saved = comers.size()
	for u in comers:
		if u.unit_kind() == &"warrior":
			saved_warriors += 1
	d.complete(GOAL_LEAVE)
	d.clear_marker()
	d.clear_bar()
	d.play_cutscene([
		{"call": func() -> void:
			d.see(stone_pos, 22.0, 60.0)
			_gather_round(comers)},
		{"cam": stone_pos, "boom": 16.0, "time": 1.8, "yaw": 0.0},
		{"say": &"w4_end_1"},
		{"cam": stone_pos, "boom": 9.0, "time": 1.8, "yaw": -0.25},
		{"say": &"w4_end_2"},
		{"flash": 0.6},
		{"call": func() -> void:
			for u in comers:
				d.take_out(u)
			d.take_out(d.shaman())
			if stone != null:
				stone.set_glowing(false)},
		{"cam": stone_pos, "boom": 18.0, "time": 1.2, "yaw": 0.0},
		{"say": &"w4_end_3"},
		{"call": func() -> void: d.win(victory_text())},
	], false, false)


## Her people in rings around the stone, she in front of it.
func _gather_round(comers: Array[Unit]) -> void:
	var list: Array[Unit] = MissionDirector.living(comers)
	var placed: int = 0
	var radius: float = 3.0
	while placed < list.size():
		var room: int = mini(int(TAU * radius / 1.15), list.size() - placed)
		for i in range(room):
			var a: float = TAU * float(i) / float(room) + radius
			d.commands.order_move([list[placed + i]] as Array[Unit],
				stone_pos + Vector3(cos(a), 0.0, sin(a)) * radius)
		placed += room
		radius += 1.3
	if d.shaman() != null:
		d.commands.order_move([d.shaman()] as Array[Unit], stone_pos + Vector3(0.0, 0.0, 1.9))


func victory_text() -> String:
	var out: String = "%d Anhänger ziehen mit ihr weiter" % saved
	if saved == 1:
		out = "Ein Anhänger zieht mit ihr weiter"
	elif saved == 0:
		out = "Die Wölfin zieht allein weiter"
	if saved_warriors > 0:
		out += ", darunter %d Krieger" % saved_warriors if saved_warriors > 1 else ", darunter ein Krieger"
	return out + "."
