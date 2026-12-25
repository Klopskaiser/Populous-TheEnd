class_name MissionWolf5 extends MissionScript

## Campaign I, mission 5 "Der Dornenring" on the Dornenwelt (user spec 2026-12-24,
## docs/kampagne/09_mission_1_5_drei_steine.md).
##
## She has landed in the wilderness, thorns all around, and only behind the last ring lies the
## excavation.
##   1. Cut or burn a way out, then climb the hill (she herself). From there one sees where to
##      go, and from then on the harpy's army GROWS: five huts send their braves straight into
##      the barracks and the fire temple, up to ARMY_FULL people after about 18 minutes.
##   2. Find the plans of the workshop in the overgrown village. It builds fire rams only.
##   3. Burn a breach into the ring of magic thorns. Where is the player's choice.
##   4. Beat the army. The captain is not killed but goes to his knees.
##   5. He talks. For his life he offers a stone that he says lies under the forester's lodge. A
##      lie: torn down, it holds only the lodge's plans. Meanwhile he runs, she catches up with
##      him, and only then the player decides about his life.
##   6. Gather at the pits: the ground is full of mana, CARRIES people come along.
## No course is forced: the plans may be found before the hill, and a breach before the hill
## starts the army as well.
## Lost when she is dead and no follower is alive; before the breach already without a follower,
## for nobody could build the ram any more. After it the whole army comes for her when she is
## alone. With followers she comes back at her site.
## Tribe 1 are the harpy's people: no shaman, no AI, no economy, driven here.
##
## In the campaign menu since 2026-12-24, its strength confirmed by the user. What it hands on
## (carry_over, the answer to `w5_captain`) goes on to mission 6, which takes the people along.
##   godot --path . -- mission=wolf_5

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const CIRCLE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BARRACKS_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/firewarrior_camp.tscn")
const TOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")

const ENEMY: int = 1
const FIREBALL: StringName = &"fireball"
const WORKSHOP: StringName = &"workshop"

enum Phase { INTRO, WILDS, SIEGE, BATTLE, TALK, LEAVE, DONE }

# --- Mission values ---------------------------------------------------------------------
## Who comes along from I.4: at least and at most so many (old campaign states hold more).
const MIN_PEOPLE: int = 12
const MAX_PEOPLE: int = 20
## Wild trees this world has room for beside its hedges. The bushes are trees too: without
## room of their own they would use up the map's cap, and no wood would grow back.
const TREE_ROOM: int = 900
## Bushes growing wild between the ruins.
const RUIN_BUSHES: int = 16
## The camp when she sees it from the hill: everybody in it, crews and captain included.
const ARMY_START: int = 50
## The huts stop at this many.
const ARMY_FULL: int = 300
const FIREWARRIOR_SHARE: float = 0.3
const TOWER_CREW: int = 2
## Braves in the five huts (each brings two people a minute). The last hut feeds the fire
## temple, the others the barracks: 14 a minute in all.
const HUT_CREWS: Array[int] = [1, 1, 1, 2, 2]
const CAPTAIN_HP: int = 400
## Recruits line up in blocks of this many, one block after the other.
const BLOCK: int = 36
## This share of the standing army runs out through the breach at once.
const SORTIE_SHARE: float = 0.25
const ORDER_INTERVAL: float = 3.0
const POST_LEASH: float = 6.0
## The last of the army are shown to the player.
const SEEK_LEFT: int = 8
const SEEK_SIGHT: float = 8.0
## So near the hilltop she has to come, one of hers to the plans, she or one of hers to the ring.
const HILL_REACH: float = 7.0
const RUINS_SIGHT: float = 20.0
const PLANS_REACH: float = 8.0
const RING_REACH: float = 9.0
const CAPTAIN_REACH: float = 13.0
## She stands at the pits, her people around her.
const PITS_REACH: float = 12.0
const GATHER_RADIUS: float = 15.0
const GATHER_TIME: float = 15.0
## No more than this many come along, the ones closest to her (user spec 2026-12-24).
const CARRIES: int = 30
const THINK_INTERVAL: float = 0.5
# --- Views ------------------------------------------------------------------------------
const NEAR_WOLF: float = 5.5
const ABOVE_WINDOW: float = 2.6
const NEAR_MAN: float = 6.5
const NEAR_CHASE: float = 11.0
const NEAR_PIT: float = 14.0
## Where the crane of each pit stands, seen from the pit's middle, and how far away.
const CRANE_SIDES: Array[Vector2] = [Vector2(-0.45, -1.0), Vector2(0.35, -1.0), Vector2(1.0, -0.35)]
const CRANE_DIST: float = 8.2
## The stack of timber at each pit, in cells from its middle (away from the captain's post).
const STACKS: Array[Vector2i] = [Vector2i(-8, 5), Vector2i(8, 6), Vector2i(-8, 5)]
# --- The captain's flight -----------------------------------------------------------------
## She comes into the picture so many metres behind him, runs this fast, and this many seconds
## later she stands CHASE_BESIDE metres beside him, as the camera sees it: neither hides the other.
const CHASE_GAP: float = 9.0
const CHASE_SPEED: float = 9.0
const CHASE_TIME: float = 2.1
const CHASE_BESIDE: float = 2.0

const GOAL_WAY: StringName = &"way"
const GOAL_HILL: StringName = &"hill"
const GOAL_PLANS: StringName = &"plans"
const GOAL_RAM: StringName = &"ram"
const GOAL_RING: StringName = &"ring"
const GOAL_ARMY: StringName = &"army"
const GOAL_CAPTAIN: StringName = &"captain"
const GOAL_FORESTER: StringName = &"forester"
const GOAL_LEAVE: StringName = &"leave"

const QUESTION: StringName = &"w5_captain"
const KILL: StringName = &"kill"
const SPARE: StringName = &"spare"

var phase: Phase = Phase.INTRO
var sites: Dictionary = {}
## What plant() set: {"thorn": count, "magic": count}.
var bushes: Dictionary = {}
## Who came along from I.4; set before build_world, else read from the campaign progress.
var brought: Dictionary = {}
var huts: Array[Building] = []
var barracks: Building = null
var temple: Building = null
var towers: Array[Building] = []
var lodge: Building = null
var captain: Unit = null
## The army grows (from the hill on, or from an early breach).
var growing: bool = false
## Mission time the growth began.
var growing_since: float = 0.0
var has_plans: bool = false
var has_ram: bool = false
## The plans of the forester's lodge are hers (she builds one from I.6 on).
var has_forester: bool = false
## Where somebody first got through the ring.
var breach: Vector3 = Vector3.INF
var gathering: float = 0.0
var saved: int = 0
var saved_warriors: int = 0
var pits: Vector3 = Vector3.ZERO
## The empty sockets in the three pits (none without a screen).
var sockets: Array[DecorProp] = []

var _think: float = 0.0
var _order: float = 0.0
var _sortie: Array[Unit] = []
var _peak: int = 0
var _was_dead: bool = false
var _talked: bool = false
## The captain (or, without him, she herself) has pointed to the lodge.
var _hinted: bool = false
## He has told her about the stone under the lodge.
var _lied: bool = false
var _lodge_fell: bool = false
## Where he runs to, where he knelt before, and where he was seen last.
var _exit: Vector3 = Vector3.ZERO
var _knelt: Vector3 = Vector3.ZERO
var _last_seen: Vector3 = Vector3.ZERO
var _chase_yaw: float = 0.0
## Where he was when she came into the picture.
var _chased_from: Vector3 = Vector3.ZERO
## Her own walk speed while she chases him.
var _pace: float = 0.0


func mission_id() -> StringName:
	return MissionCatalog.WOLF_5


func allowed_buildings() -> Array[StringName]:
	return [&"hut", &"warrior_camp"]


func allowed_spells() -> Array[StringName]:
	return [FIREBALL]


func carry_over() -> Dictionary:
	return {"followers": saved, "warriors": saved_warriors}


func lines() -> Dictionary:
	return {
		&"w5_intro_1": {"speaker": "Wölfin",
			"text": "Das ist nicht der Ort auf der Zeichnung. Das ist nur Gestrüpp."},
		&"w5_intro_2": {"speaker": "Arbeiter", "text": "Hier passt nicht einmal eine Hütte hin."},
		&"w5_hint_thorns": {"speaker": "Hinweis",
			"text": "Gefällte Dornen geben Holz. Feuer ist schneller, lässt aber nichts übrig."},
		&"w5_hill_1": {"speaker": "Wölfin",
			"text": "Dornen, so weit ich sehe. Und dahinter warten sie schon auf uns."},
		&"w5_hill_2": {"speaker": "Arbeiter", "text": "Da unten stand einmal ein Dorf."},
		&"w5_hill_3": {"speaker": "Wölfin",
			"text": "Sie rufen immer mehr Leute zusammen. Je länger wir warten, desto mehr werden es."},
		&"w5_ruins": {"speaker": "Arbeiter",
			"text": "Hier hat jemand gewohnt. Das große Haus dort war eine Werkstatt."},
		&"w5_plans": {"speaker": "Arbeiter",
			"text": "Räder, ein Kessel, ein Rohr. Das Ding speit Feuer!"},
		&"w5_hint_workshop": {"speaker": "Hinweis",
			"text": "Neu bei den Gebäuden: die Werkstatt. Schicke Anhänger hinein, und sie bauen "
				+ "eine Feuerramme."},
		&"w5_ring": {"speaker": "Wölfin",
			"text": "Keine Axt kommt hier durch, und mein Feuer auch nicht. Wir brauchen etwas Neues."},
		&"w5_hint_ram": {"speaker": "Hinweis",
			"text": "Besetze die Feuerramme und klicke mit rechts auf die magischen Dornen. Wer vor "
				+ "der Flamme steht, verbrennt mit."},
		&"w5_breach": {"speaker": "Hauptmann", "text": "Sie sind durch! Alle an die Gruben!"},
		&"w5_half": {"speaker": "Arbeiter", "text": "Sie wanken! Haltet durch!"},
		&"w5_reborn": {"speaker": "Arbeiter", "text": "Der Steinkreis leuchtet! Sie ist zurück."},
		&"w5_won_1": {"speaker": "Arbeiter", "text": "Der Letzte von ihnen kniet. Er gibt auf."},
		&"w5_captain_1": {"speaker": "Wölfin", "text": "Leer. Sie sind alle leer."},
		&"w5_captain_2": {"speaker": "Hauptmann",
			"text": "Du kommst zu spät. Die Steine hat sie längst. Sie hat Flügel und eine Vision, "
				+ "und du hast nur Zähne."},
		&"w5_captain_3": {"speaker": "Hauptmann",
			"text": "Sie will die Mondgöttin rufen. Wie? Das steht auf den Steinen, nicht in meinem Kopf."},
		&"w5_captain_4": {"speaker": "Hauptmann",
			"text": "Lauf, solange du kannst. Wenn sie selbst kommt, kriegt sie dich."},
		&"w5_captain_5": {"speaker": "Hauptmann",
			"text": "Warte! Lass mich leben. Ein Stein ist noch hier, unter dem Boden der Försterei. "
				+ "Reiß sie ein, dann gehört er dir."},
		&"w5_captain_6": {"speaker": "Wölfin",
			"text": "Dann sehe ich nach. Und du bleibst so lange hier sitzen."},
		&"w5_flight": {"speaker": "Arbeiter",
			"text": "Der Hauptmann ist aufgesprungen! Er will fliehen!"},
		&"w5_caught": {"speaker": "Wölfin", "text": "Weit bist du nicht gekommen."},
		&"w5_beg_lie": {"speaker": "Hauptmann",
			"text": "Gut, da war nie ein Stein. Ich wollte nur leben."},
		&"w5_beg": {"speaker": "Hauptmann",
			"text": "Ich habe dir alles gesagt! Mehr weiß ich nicht. Lass mich gehen."},
		&"w5_captain_dead": {"speaker": "Wölfin",
			"text": "Leer. Alle drei. Und keiner ist mehr da, den ich fragen könnte."},
		&"w5_lodge_alone": {"speaker": "Wölfin",
			"text": "Vielleicht haben sie in der Försterei etwas zurückgelassen. Reißt sie ein."},
		&"w5_lodge_1": {"speaker": "Wölfin",
			"text": "Kein Stein. Nur Erde und Bretter. Er hat mich angelogen."},
		&"w5_lodge_2": {"speaker": "Wölfin",
			"text": "Aber hier liegen Pläne. So zieht man also Bäume. Dann war seine Lüge doch zu etwas gut."},
		&"w5_forester": {"speaker": "Arbeiter",
			"text": "Sie wollten wissen, wie diese Dornen wachsen. Verstanden haben sie es nicht, "
				+ "aber hier steht, wie man Bäume zieht."},
		&"w5_scent_1": {"speaker": "Wölfin",
			"text": "Ich rieche sie noch. Den Stein und ihre Angst. Sie sind ganz nah."},
		&"w5_scent_2": {"speaker": "Wölfin",
			"text": "Der Boden hier summt vor Kraft. Kommt dicht heran, das reicht für dreißig von uns."},
		&"w5_end": {"speaker": "Wölfin",
			"text": "Früher bin ich irgendwohin gefallen. Diesmal weiß ich, wo ich lande."},
	}


# --- The world ----------------------------------------------------------------------------

func build_world() -> Vector2i:
	sites = WorldDornenwelt.sites(d.td)
	var landing: Vector2i = sites["landing"]
	_clear_the_land()
	_build_ruins()
	_build_excavation()
	if d.tree_manager != null:
		bushes = WorldDornenwelt.plant(d.td, d.nav, d.tree_manager)
		for i in range(4):
			var turn: float = TAU * float(i) / 4.0 + 0.5
			d.place_thorns(sites["ruins"] + Vector2i(Vector2.from_angle(turn) * 6.0),
				floori(RUIN_BUSHES / 4.0), 5200 + i)
		d.tree_manager.max_trees = d.tree_manager.tree_count() + TREE_ROOM
	d.player.locked_vehicles = [&"siege"]   # the plans in the village know the fire ram only

	d.place(CIRCLE_SCENE, MissionDirector.PLAYER, sites["circle"] - Vector2i.ONE)
	d.spawn(SHAMAN_SCENE, MissionDirector.PLAYER, landing)
	if brought.is_empty():
		brought = CampaignProgress.carry(CampaignCatalog.key_for_mission(MissionCatalog.WOLF_4))
	var people: int = clampi(int(brought.get("followers", MAX_PEOPLE)), MIN_PEOPLE, MAX_PEOPLE)
	var warriors: int = mini(int(brought.get("warriors", 0)), people)
	var stands: Array[Vector2i] = _landing_stands()
	for i in range(mini(people, stands.size())):
		d.unit_manager.spawn_unit(WARRIOR_SCENE if i < warriors else BRAVE_SCENE,
			MissionDirector.PLAYER, d.nav.cell_to_world(stands[i]))

	_build_camp()
	d.set_defeat_text("Die Wölfin und alle ihre Anhänger sind gefallen.")
	return landing


## The cells of the landing where her people stand, the ones closest to her first. Not
## MissionDirector.spawn_group: it keeps a building's distance to the circle, and the clearing is
## too tight for that (they came down outside of the thorns).
func _landing_stands() -> Array[Vector2i]:
	var middle: Vector2i = sites["circle"]
	var wolf: Vector2i = sites["landing"]
	var reach: int = int(WorldDornenwelt.LANDING_R)
	var out: Array[Vector2i] = []
	for z in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell: Vector2i = middle + Vector2i(x, z)
			if Vector2(x, z).length() < WorldDornenwelt.LANDING_R - 0.5 and cell != wolf \
					and d.nav.is_cell_free_ground(cell):
				out.append(cell)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - wolf).length_squared() * 1000 + a.y * 10 + a.x < (b - wolf).length_squared() * 1000 + b.y * 10 + b.x)
	return out


## The harpy's camp in the ring, finished and manned, its huts not at work yet.
func _build_camp() -> void:
	pits = (d.cell_pos(sites["pit_1"]) + d.cell_pos(sites["pit_2"]) + d.cell_pos(sites["pit_3"])) / 3.0
	pits.y = d.td.get_height(pits.x, pits.z)
	var foe: Tribe = d.tribes[ENEMY]
	foe.growth_mode = Tribe.GrowthMode.NONE
	barracks = _place_middle(BARRACKS_SCENE, "barracks")
	temple = _place_middle(TEMPLE_SCENE, "temple")
	lodge = _place_middle(FORESTER_SCENE, "forester")
	var crews: int = 0
	for i in range(HUT_CREWS.size()):
		var hut: Hut = _place_middle(HUT_SCENE, "hut_%d" % (i + 1)) as Hut
		if hut == null:
			continue
		hut.upgrade_instantly(Balance.HUT_MAX_UPGRADE_STAGE)
		hut.manual_crew_override = HUT_CREWS[i]
		hut.paused = true
		var camp: Building = temple if i == HUT_CREWS.size() - 1 else barracks
		hut.rally_point = camp.center_world()
		for k in range(HUT_CREWS[i]):
			var u: Unit = d.unit_manager.spawn_unit(BRAVE_SCENE, ENEMY, hut.edge_spawn_position())
			if hut.admit_crew(u):
				crews += 1
		huts.append(hut)
	foe.extra_housing = ARMY_FULL - foe.housing_capacity()
	for key in ["tower_south", "tower_west"]:
		var tower: Watchtower = _place_middle(TOWER_SCENE, key) as Watchtower
		if tower != null:
			crews += d.man_tower(tower, FIREWARRIOR_SCENE, TOWER_CREW).size()
			towers.append(tower)
	captain = d.spawn(WARRIOR_SCENE, ENEMY, sites["captain"])
	captain.max_health = CAPTAIN_HP
	captain.health = CAPTAIN_HP
	captain.spare_life = true
	var rest: int = ARMY_START - crews - 1
	var archers: int = roundi(float(rest) * FIREWARRIOR_SHARE)
	d.spawn_group(WARRIOR_SCENE, ENEMY, sites["muster"], rest - archers)
	d.spawn_group(FIREWARRIOR_SCENE, ENEMY, sites["muster"] + Vector2i(0, -8), archers)
	_line_up()


## A finished building of the harpy with its middle on the site `key`.
func _place_middle(scene: PackedScene, key: String) -> Building:
	var probe: Building = scene.instantiate() as Building
	@warning_ignore("integer_division")
	var half: Vector2i = probe.footprint / 2
	probe.free()
	return d.place(scene, ENEMY, sites[key] - half)


func _clear_the_land() -> void:
	d.clear_trees(sites["landing"], WorldDornenwelt.LANDING_R)
	d.clear_trees(sites["ruins"], WorldDornenwelt.RUINS_R)
	d.clear_trees(sites["hill"], WorldDornenwelt.HILL_R - 4.0)
	d.clear_trees(sites["yard"], WorldDornenwelt.YARD_R)
	d.clear_trees(sites["field"], WorldDornenwelt.FIELD_R + 3.0)


## The overgrown village: five huts in two stages of decay and the old workshop.
func _build_ruins() -> void:
	for i in range(5):
		var at: Vector2i = sites["ruin_%d" % (i + 1)]
		_ruin(&"ruin_frame" if i % 2 == 1 else &"ruin_hut", at, 4, float(i) * 1.35)
	_ruin(&"ruin_workshop", sites["old_workshop"], 7, 0.0)


func _ruin(kind: StringName, cell: Vector2i, size: int, yaw: float) -> void:
	var pos: Vector3 = d.cell_pos(cell)
	d.place_prop_at(kind, pos, yaw)
	d.block_ground(pos, size)


## The three pits: the socket a stone was broken out of, the crane that lifted it, timber.
func _build_excavation() -> void:
	for i in range(3):
		var pit: Vector2i = sites["pit_%d" % (i + 1)]
		var middle: Vector3 = d.cell_pos(pit)
		var socket: DecorProp = d.place_prop_at(&"stone_socket", middle, 0.7 + 1.9 * float(i))
		if socket != null:
			sockets.append(socket)
		var side: Vector2 = CRANE_SIDES[i].normalized()
		d.place_prop_at(&"dig_crane", middle + Vector3(side.x, 0.0, side.y) * CRANE_DIST, atan2(-side.x, -side.y))
		d.place_prop(&"wood_stack", pit + STACKS[i], 0.4 + float(i))
		d.place_prop(&"fallen_log", pit + Vector2i(5, -8) if i == 1 else pit + Vector2i(7, 4), 1.2 * float(i))


# --- The course -----------------------------------------------------------------------------

func start() -> void:
	var landing: Vector3 = d.cell_pos(sites["landing"])
	var wolf: Unit = d.shaman()
	var wolf_pos: Vector3 = wolf.position if wolf != null else landing
	var hand: Unit = _somebody_near(wolf_pos)
	var hand_pos: Vector3 = hand.position if hand != null else landing
	d.reveal(landing, 22.0)
	d.play_cutscene([
		{"cam": landing, "boom": 46.0, "time": 0.1, "yaw": 0.0},
		{"flash": 0.5},
		{"title": 4.0},
		{"cam": wolf_pos, "boom": NEAR_WOLF, "time": 2.8, "yaw": -0.5},
		{"say": &"w5_intro_1"},
		# The wall of thorns, close by, then the man in front of it.
		{"cam": landing + Vector3(0.0, 0.0, -WorldDornenwelt.LANDING_R - 1.0), "boom": 9.0, "time": 1.8, "yaw": 0.0},
		{"wait": 0.8},
		{"cam": hand_pos, "boom": NEAR_MAN, "time": 1.6, "yaw": 0.5},
		{"say": &"w5_intro_2"},
		{"call": _begin},
	])


## The follower closest to `pos` on the map, null without one.
func _somebody_near(pos: Vector3) -> Unit:
	var best: Unit = null
	for u in followers():
		if u.in_world and (best == null or MissionDirector.flat_distance(u.position, pos)
				< MissionDirector.flat_distance(best.position, pos)):
			best = u
	return best


func _begin() -> void:
	if phase != Phase.INTRO:
		return
	phase = Phase.WILDS
	d.add_objective(GOAL_WAY, "Bahne dir einen Weg aus den Dornen")
	d.add_objective(GOAL_HILL, "Steig mit der Wölfin auf den Hügel")
	d.set_marker(d.cell_pos(sites["hill"]))
	d.say(&"w5_hint_thorns")


func tick(delta: float) -> void:
	if phase == Phase.INTRO or phase == Phase.DONE:
		return
	_think += delta
	if _think < THINK_INTERVAL:
		return
	var elapsed: float = _think
	_think = 0.0
	if followers().is_empty() and (d.shaman() == null or phase <= Phase.SIEGE):
		phase = Phase.DONE
		d.lose("Die Wölfin und alle ihre Anhänger sind gefallen." if d.shaman() == null
			else "Ohne ihre Anhänger kommt die Wölfin nicht durch den Dornenring.")
		return
	_tick_wolf()
	if phase == Phase.WILDS or phase == Phase.SIEGE:
		_tick_way()
		_tick_ram()
		_tick_ring()
	if phase == Phase.SIEGE:
		_tick_growth()
	if phase == Phase.BATTLE:
		_tick_battle(elapsed)
	if phase >= Phase.BATTLE:
		_tick_lodge()
	if phase == Phase.TALK:
		_tick_talk()
	if phase == Phase.LEAVE:
		_tick_gathering(elapsed)


## Everybody of the player but her, alive (also those inside the buildings).
func followers() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in d.player.units:
		if MissionDirector.is_alive(u) and u != d.player.shaman and u.counts_population:
			out.append(u)
	return out


## The harpy's living soldiers, those on the towers included, the captain not.
func fighters() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in d.tribes[ENEMY].units:
		if MissionDirector.is_alive(u) and u != captain \
				and u.unit_kind() in [&"warrior", &"firewarrior"]:
			out.append(u)
	return out


## Somebody the soldiers can go for. A ram without a crew is nobody: the whole army would stand
## around it.
static func is_prey(u: Unit) -> bool:
	return MissionDirector.is_alive(u) and u.in_world and not u.doomed \
		and not (u is CrewedVehicle and (u as CrewedVehicle).crew_count() == 0)


## One of the player's people on the map within `radius` metres of `pos`, the nearest one.
func intruder_near(pos: Vector3, radius: float) -> Unit:
	var best: Unit = null
	var best_d: float = radius
	for u in d.player.units:
		if is_prey(u):
			var dist: float = MissionDirector.flat_distance(u.position, pos)
			if dist <= best_d:
				best_d = dist
				best = u
	return best


func _tick_wolf() -> void:
	if d.shaman() == null:
		_was_dead = true
	elif _was_dead:
		_was_dead = false
		d.say_once(&"w5_reborn")


# --- The wilderness, the hill, the village ----------------------------------------------------

func _tick_way() -> void:
	if not d.objective_done(GOAL_WAY) \
			and _way_open("landing", "hill"):
		d.complete(GOAL_WAY)
	if phase == Phase.WILDS and not d.in_cutscene() \
			and d.shaman_distance(d.cell_pos(sites["hill"])) <= HILL_REACH:
		_look_out()
		return
	if has_plans:
		return
	var ruins: Vector3 = d.cell_pos(sites["ruins"])
	if intruder_near(ruins, RUINS_SIGHT) != null and d.say_once(&"w5_ruins"):
		_show_ruins()
	if intruder_near(d.cell_pos(sites["old_workshop"]), PLANS_REACH) != null:
		_find_plans()


## From the hill: the village, the ring, the camp. From now on the army grows.
func _look_out() -> void:
	phase = Phase.SIEGE
	d.complete(GOAL_WAY)
	d.complete(GOAL_HILL)
	d.clear_marker()
	var wolf: Vector3 = d.shaman().position
	var ruins: Vector3 = d.cell_pos(sites["ruins"])
	var ring: Vector3 = d.cell_pos(sites["ring_south"])
	var muster: Vector3 = d.cell_pos(sites["muster"])
	d.play_cutscene([
		{"cam": wolf, "boom": NEAR_WOLF + 1.5, "time": 1.6, "yaw": 0.0},
		{"wait": 0.6},
		{"call": func() -> void:
			d.reveal(ring, 30.0)
			d.see(ring, 30.0, 40.0)
			d.reveal(muster, WorldDornenwelt.FIELD_R)
			d.see(muster, WorldDornenwelt.FIELD_R, 40.0)},
		{"cam": ring, "boom": 42.0, "time": 2.4, "yaw": 0.0},
		{"say": &"w5_hill_1"},
		{"cam": ring + Vector3(0.0, 0.0, -5.0), "boom": 13.0, "time": 1.8, "yaw": 0.35},
		{"wait": 1.2},
		{"cam": muster, "boom": 34.0, "time": 2.4, "yaw": 0.0},
		{"call": start_growth},
		{"say": &"w5_hill_3"},
		{"call": func() -> void: d.see(ruins, RUINS_SIGHT, 20.0)},
		{"cam": ruins, "boom": 30.0, "time": 2.6, "yaw": 0.0},
		{"say": &"w5_hill_2"},
		{"call": func() -> void:
			d.add_objective(GOAL_RING, "Brenne eine Bresche in den Dornenring")
			_show_ruins()},
	])


func _show_ruins() -> void:
	d.reveal(d.cell_pos(sites["ruins"]), RUINS_SIGHT)
	if has_plans:
		return
	d.add_objective(GOAL_PLANS, "Finde die Pläne im zugewachsenen Dorf")
	if phase == Phase.SIEGE:
		d.set_marker(d.cell_pos(sites["old_workshop"]))


func _find_plans() -> void:
	has_plans = true
	d.add_objective(GOAL_PLANS, "Finde die Pläne im zugewachsenen Dorf")
	d.complete(GOAL_PLANS)
	if phase == Phase.SIEGE:
		d.clear_marker()
	d.unlock_building(WORKSHOP)
	var shop: Vector3 = d.cell_pos(sites["old_workshop"])
	d.play_cutscene([
		{"call": func() -> void: d.see(shop, 14.0, 12.0)},
		{"cam": shop, "boom": 15.0, "time": 1.6, "yaw": 0.4},
		{"say": &"w5_plans"},
	])
	d.say(&"w5_hint_workshop")
	d.add_objective(GOAL_RAM, "Baue eine Werkstatt und eine Feuerramme")
	_tick_ram()


func _tick_ram() -> void:
	if not has_plans or has_ram:
		return
	var shops: int = 0
	for b in d.player.buildings:
		if MissionDirector.stands(b) and b is Workshop and not b.under_construction:
			shops = 1
	for u in d.player.units:
		if MissionDirector.is_alive(u) and u is FireRam:
			has_ram = true
	if has_ram:
		d.set_progress(GOAL_RAM, 2, 2)
		d.complete(GOAL_RAM)
		d.say(&"w5_hint_ram")
		d.add_objective(GOAL_RING, "Brenne eine Bresche in den Dornenring")
	else:
		d.set_progress(GOAL_RAM, shops, 2)


## Metres from `pos` to the middle line of the ring, negative inside.
func ring_distance(pos: Vector3) -> float:
	var c: Vector2 = Vector2(float(d.td.size), float(d.td.size)) * 0.5
	return WorldDornenwelt.ring_distance(Vector2(pos.x, pos.z) - c)


func _tick_ring() -> void:
	if not has_ram and not d.was_said(&"w5_ring"):
		for u in d.player.units:
			if MissionDirector.is_alive(u) and u.in_world and ring_distance(u.position) <= RING_REACH:
				d.say_once(&"w5_ring")
				d.add_objective(GOAL_RING, "Brenne eine Bresche in den Dornenring")
				break
	if _way_open("ring_south", "muster"):
		_break_in()


## True when one can walk from one site to the other. The island labels may be a second old, right
## after loading even from before the thorns grew: a yes is asked again with fresh ones.
func _way_open(from: String, to: String) -> bool:
	var a: Vector3 = d.cell_pos(sites[from])
	var b: Vector3 = d.cell_pos(sites[to])
	if not d.nav.same_island(a, b):
		return false
	d.nav.refresh_islands()
	return d.nav.same_island(a, b)


# --- The army -----------------------------------------------------------------------------------

func army_size() -> int:
	return d.tribes[ENEMY].population()


## The huts go to work. Once.
func start_growth() -> void:
	if growing:
		return
	growing = true
	growing_since = d.time
	for hut in huts:
		if MissionDirector.stands(hut):
			hut.paused = false


func _tick_growth() -> void:
	_line_up()
	if d.in_cutscene():
		return
	var count: int = mini(army_size(), ARMY_FULL)
	d.set_bar("Das Heer der Harpie wächst: %d von %d" % [count, ARMY_FULL]
		if count < ARMY_FULL else "Das Heer der Harpie ist vollzählig: %d" % count,
		float(count) / float(ARMY_FULL))


## The recruits gather block by block around the mustering ground.
func _line_up() -> void:
	@warning_ignore("integer_division")
	var block: int = fighters().size() / BLOCK
	var at: Vector3 = d.cell_pos(sites["muster"])
	if block > 0:
		at += Vector3(cos(float(block) * 1.05), 0.0, sin(float(block) * 1.05)) * 13.0
	for camp in [barracks, temple]:
		if MissionDirector.stands(camp):
			camp.rally_point = at


## Somebody is through. A part of them runs out at once, the others hold the field.
func _break_in() -> void:
	phase = Phase.BATTLE
	start_growth()
	var ram: Unit = null
	for u in d.player.units:
		if MissionDirector.is_alive(u) and u.in_world \
				and (ram == null or ring_distance(u.position) < ring_distance(ram.position)):
			ram = u
	breach = ram.position if ram != null else d.cell_pos(sites["ring_south"])
	has_plans = true
	has_ram = true
	d.drop_objective(GOAL_HILL)
	for goal in [GOAL_WAY, GOAL_PLANS, GOAL_RAM]:
		if d.objective(goal) != null:
			d.complete(goal)
	d.add_objective(GOAL_RING, "Brenne eine Bresche in den Dornenring")
	d.complete(GOAL_RING)
	d.clear_marker()
	d.clear_bar()
	d.add_objective(GOAL_ARMY, "Besiege die Krieger der Harpie")
	d.reveal(d.cell_pos(sites["field"]), WorldDornenwelt.FIELD_R)
	d.see(breach, 16.0, 12.0)
	d.say(&"w5_breach")
	var free: Array[Unit] = _free_fighters()
	free.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.position.distance_squared_to(breach) < b.position.distance_squared_to(breach))
	_sortie = free.slice(0, int(float(free.size()) * SORTIE_SHARE))
	_peak = fighters().size()
	_order = 0.0


## Those who can be sent somewhere (not on a tower).
func _free_fighters() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in fighters():
		if u.in_world and u.can_take_orders():
			out.append(u)
	return out


func _tick_battle(delta: float) -> void:
	_line_up()
	var men: Array[Unit] = fighters()
	_peak = maxi(_peak, men.size())
	d.set_bar("Krieger der Harpie: %d" % men.size(), float(men.size()) / float(maxi(_peak, 1)))
	if men.size() * 2 < _peak:
		d.say_once(&"w5_half")
	if men.is_empty():
		_army_beaten()
		return
	_order -= delta
	if _order > 0.0:
		return
	_order = ORDER_INTERVAL
	if men.size() <= SEEK_LEFT:
		for u in men:
			d.see(u.position, SEEK_SIGHT, ORDER_INTERVAL + THINK_INTERVAL)
	_sortie = _free_fighters() if followers().is_empty() else MissionDirector.living(_sortie)
	_send(_sortie, intruder_near(breach, INF))
	# The others fight whoever is in the ring and else keep to the mustering ground.
	var inside: Unit = null
	var muster: Vector3 = d.cell_pos(sites["muster"])
	for u in d.player.units:
		if is_prey(u) and ring_distance(u.position) < WorldDornenwelt.RING_HALF \
				and (inside == null or MissionDirector.flat_distance(u.position, muster)
					< MissionDirector.flat_distance(inside.position, muster)):
			inside = u
	var home: Array[Unit] = []
	for u in _free_fighters():
		if u not in _sortie:
			home.append(u)
	if inside != null:
		_send(home, inside)
	else:
		var strays: Array[Unit] = []
		for u in home:
			if u.state == Unit.State.IDLE and ring_distance(u.position) > -WorldDornenwelt.RING_HALF:
				strays.append(u)
		if not strays.is_empty():
			d.commands.order_move(strays, muster)
	if MissionDirector.is_alive(captain) and captain.state == Unit.State.IDLE \
			and MissionDirector.flat_distance(captain.position, d.cell_pos(sites["captain"])) > POST_LEASH:
		d.commands.order_move([captain] as Array[Unit], d.cell_pos(sites["captain"]))


## The idle ones of `group` go for `prey`; when nobody is about, for the nearest building.
func _send(group: Array[Unit], prey: Unit) -> void:
	var idle: Array[Unit] = []
	for u in group:
		if u.state == Unit.State.IDLE and u.in_world:
			idle.append(u)
	if idle.is_empty() or prey == null:
		return
	d.commands.order_move(idle, prey.position, false, true)


## No soldier is left: the huts stop, the braves run. The captain kneels, wherever he fought.
func _army_beaten() -> void:
	phase = Phase.TALK
	d.complete(GOAL_ARMY)
	d.clear_bar()
	for hut in huts:
		if MissionDirector.stands(hut):
			hut.paused = true
			hut.manual_crew_override = 0
	if MissionDirector.is_alive(captain) and not captain.at_mercy:
		captain.take_damage(999999)   # alone against all of them he gives up
	_run_away()
	if MissionDirector.is_alive(captain):
		d.play_cutscene([
			{"call": func() -> void: d.see(_captain_spot(), 12.0, 12.0)},
			{"cam": captain.position, "track": _captain_spot, "boom": NEAR_CHASE, "time": 1.8, "yaw": 0.0},
			{"say": &"w5_won_1"},
			{"call": func() -> void:   # not before: the pillar of light would hide him
				d.add_objective(GOAL_CAPTAIN, "Geh mit der Wölfin zum Hauptmann")
				d.set_marker(_captain_spot())},
		])
	else:
		_talked = true
		d.play_cutscene(_pits_steps() + [
			{"say": &"w5_captain_dead"},
			{"call": _point_to_lodge},
		])


## The harpy's people without a weapon make for the northern rim of the ring.
func _run_away() -> void:
	var far: Vector3 = d.cell_pos(sites["field"] + Vector2i(0, -44))
	for u in d.tribes[ENEMY].units.duplicate():
		if MissionDirector.is_alive(u) and u != captain and u.unit_kind() == &"brave" and u.in_world:
			d.commands.order_move([u] as Array[Unit], far)


# --- After the battle ----------------------------------------------------------------------------

## From pit to pit: nothing in any of them.
func _pits_steps() -> Array:
	return [
		{"call": func() -> void: d.see(pits, 26.0, 60.0)},
		{"cam": d.cell_pos(sites["pit_1"]), "boom": NEAR_PIT, "time": 2.0, "yaw": 0.0},
		{"wait": 0.5},
		{"cam": d.cell_pos(sites["pit_2"]), "boom": NEAR_PIT, "time": 1.6, "yaw": 0.0},
		{"wait": 0.3},
		{"cam": d.cell_pos(sites["pit_3"]), "boom": NEAR_PIT, "time": 1.6, "yaw": 0.0},
	]


func _wake_sockets(on: bool) -> void:
	for socket in sockets:
		socket.set_glowing(on)


func _tick_lodge() -> void:
	if has_forester or MissionDirector.stands(lodge) or d.in_cutscene():
		return
	if not _lodge_fell:
		_lodge_fell = true
		d.place_prop_at(&"ruin_lodge", d.cell_pos(sites["forester"]))
	if not _hinted:
		has_forester = true   # torn down in the battle, before anybody spoke of it
		d.say(&"w5_forester")
		return
	if d.shaman() == null:
		return   # what lies there is for her to say
	has_forester = true
	d.complete(GOAL_FORESTER)
	d.clear_marker()
	var at: Vector3 = d.cell_pos(sites["forester"])
	d.play_cutscene([
		{"call": func() -> void: d.see(at, 12.0, 20.0)},
		{"cam": at, "boom": 12.0, "time": 1.6, "yaw": 0.0},
		{"say": &"w5_lodge_1" if _lied else &"w5_forester"},
	] + ([{"say": &"w5_lodge_2"}] if _lied else []) + _flight_steps())


## The next goal once the captain has talked or is dead: the lodge, unless it lies in ruins.
func _point_to_lodge() -> void:
	d.clear_marker()
	_hinted = _lied or MissionDirector.stands(lodge)
	if not MissionDirector.stands(lodge):
		return
	if not _lied:
		d.say(&"w5_lodge_alone")
	d.add_objective(GOAL_FORESTER, "Reiß die Försterei ein")
	d.reveal(lodge.center_world(), 12.0)
	d.set_marker(lodge.center_world())


func _tick_talk() -> void:
	_run_away_idle()
	if not _talked:
		if not MissionDirector.is_alive(captain):
			_talked = true   # he fell off the world or the like: nobody left to ask
			d.drop_objective(GOAL_CAPTAIN)
			_point_to_lodge()
			return
		captain.kneel()   # as soon as he lies still
		d.see(captain.position, SEEK_SIGHT, THINK_INTERVAL * 2.0)
		if d.shaman_distance(captain.position) <= CAPTAIN_REACH and not d.in_cutscene():
			_talk()
		return
	if MissionDirector.is_alive(captain) and d.answer(QUESTION) == &"" and not d.in_cutscene():
		captain.kneel()   # he waits for what she finds, also after a knock
	if has_forester and not d.in_cutscene():
		_take_up_the_scent()


## Whoever a hut let out after the battle runs too.
func _run_away_idle() -> void:
	for u in d.tribes[ENEMY].units:
		if u.state == Unit.State.IDLE and u.in_world and u.unit_kind() == &"brave" \
				and ring_distance(u.position) < -16.0:
			d.commands.order_move([u] as Array[Unit], d.cell_pos(sites["field"] + Vector2i(0, -44)))


## He tells what he knows. While the lodge stands he offers the stone, and she goes to look; is it
## gone already, he runs at once.
func _talk() -> void:
	_talked = true
	_lied = MissionDirector.stands(lodge)
	var man: Vector3 = captain.position
	var wolf: Vector3 = d.shaman().position
	var yaw: float = d.open_yaw(man, 0.0)
	d.play_cutscene(_pits_steps() + [
		{"say": &"w5_captain_1"},
		{"cam": man, "boom": NEAR_MAN, "time": 1.6, "yaw": yaw},
		{"say": &"w5_captain_2"},
		{"cam": wolf, "boom": NEAR_WOLF, "time": 1.0, "yaw": d.open_yaw(wolf, 0.0)},
		{"wait": 0.6},
		{"cam": man, "boom": NEAR_MAN, "time": 1.0, "yaw": yaw},
		{"say": &"w5_captain_3"},
		{"say": &"w5_captain_4"},
	] + ([
		{"say": &"w5_captain_5"},
		{"cam": wolf, "boom": NEAR_WOLF, "time": 1.0, "yaw": d.open_yaw(wolf, 0.0)},
		{"say": &"w5_captain_6"},
	] if _lied else []) + [
		{"call": func() -> void:
			d.complete(GOAL_CAPTAIN)
			_point_to_lodge()},
	] + ([] if _lied else _flight_steps()))


# --- The captain's flight and the question ---------------------------------------------------------

## He jumps up and runs, one of hers reports it, she catches up with him, and the player decides.
## Nothing when he is dead.
func _flight_steps() -> Array:
	if not MissionDirector.is_alive(captain):
		return []
	_knelt = captain.position
	_last_seen = _knelt
	# He runs for that end of the field that is farther away.
	var north: Vector3 = d.cell_pos(sites["field"] + Vector2i(0, -44))
	var south: Vector3 = d.cell_pos(sites["muster"])
	_exit = north if MissionDirector.flat_distance(_knelt, north) >= MissionDirector.flat_distance(_knelt, south) \
		else south
	var yaw: float = d.open_yaw(_knelt, 0.0)
	_chase_yaw = yaw
	# For the question the camera stands so that he kneels above the window.
	var above: Callable = func() -> Vector3:
		return _captain_spot() + Vector3(0.0, 0.0, ABOVE_WINDOW).rotated(Vector3.UP, yaw)
	var report: Array = [{"wait": 1.5}] if followers().is_empty() else [{"say": &"w5_flight"}]
	return [
		{"call": _flee},
		{"cam": _knelt, "track": _captain_spot, "boom": NEAR_CHASE, "time": 1.2, "yaw": yaw},
	] + report + [
		{"call": _give_chase},
		{"wait": CHASE_TIME},
		{"call": _catch_up},
		{"cam": _knelt, "track": _captain_spot, "boom": NEAR_MAN, "time": 0.9, "yaw": yaw},
		{"say": &"w5_caught"},
		{"say": &"w5_beg_lie" if _lied else &"w5_beg"},
		{"cam": _knelt, "track": above, "boom": NEAR_MAN + 2.0, "time": 0.8, "yaw": yaw},
		{"ask": QUESTION, "question": "Was geschieht mit dem Hauptmann?", "answers": [
			{"id": KILL, "text": "Töte ihn.", "steps": [{"call": _kill_captain}, {"wait": 1.6}]},
			{"id": SPARE, "text": "Lass ihn laufen.", "steps": [{"call": _spare_captain}, {"wait": 2.2}]},
		]},
	]


## Where he is, or was before he died.
func _captain_spot() -> Vector3:
	if MissionDirector.is_alive(captain):
		_last_seen = captain.position
	return _last_seen


## Up from his knees and off. He stays at_mercy: her people do not strike him down on the way.
func _flee() -> void:
	if not MissionDirector.is_alive(captain):
		return
	d.see(captain.position, 30.0, 30.0)
	captain.kneel()
	captain.rise_from_mercy()
	d.commands.order_move([captain] as Array[Unit], _exit)


## She is behind him now, wherever she was, and runs past him.
func _give_chase() -> void:
	var wolf: Unit = d.shaman()
	if wolf == null or not MissionDirector.is_alive(captain):
		return
	var man: Vector3 = captain.position
	_chased_from = man
	d.see(man, 30.0, 20.0)
	if d.shaman_distance(man) > CHASE_GAP:
		var behind: Vector3 = MissionDirector.along_path(d.nav.find_path(man, _knelt), CHASE_GAP)
		d.bring_back(wolf, behind if behind != Vector3.INF else man)
	var stop: Vector3 = MissionDirector.along_path(d.nav.find_path(man, _exit), captain.speed * CHASE_TIME * 0.92)   # every waypoint costs him a little
	var goal: Vector3 = _beside(stop if stop != Vector3.INF else man)
	var way: PackedVector3Array = d.nav.find_path(wolf.position, goal)
	var length: float = 0.0
	for i in range(1, way.size()):
		length += MissionDirector.flat_distance(way[i - 1], way[i])
	_pace = wolf.speed
	# Fast enough for a longer way too (round a pit, uphill).
	wolf.set_walk_speed(clampf(length / CHASE_TIME * 1.25, CHASE_SPEED, CHASE_SPEED * 1.5))
	d.commands.order_move([wolf] as Array[Unit], goal)


## Where she stands next to somebody at `pos`: to the right in the picture, or to the left when
## there is no ground.
func _beside(pos: Vector3) -> Vector3:
	var right: Vector3 = Vector3(CHASE_BESIDE, 0.0, 0.0).rotated(Vector3.UP, _chase_yaw)
	for spot: Vector3 in [pos + right, pos - right]:
		if d.nav.is_cell_free_ground(d.nav.world_to_cell(spot)):
			return spot
	return pos


## She stands beside him, and he goes to his knees again.
func _catch_up() -> void:
	var wolf: Unit = d.shaman()
	if wolf != null and _pace > 0.0:
		wolf.set_walk_speed(_pace)
	if not MissionDirector.is_alive(captain):
		return
	captain.kneel()
	if wolf == null:
		return
	var skipped: bool = MissionDirector.flat_distance(captain.position, _chased_from) < 1.0
	if skipped or d.shaman_distance(captain.position) > CHASE_BESIDE * 3.0:   # or held up on the way
		d.bring_back(wolf, _beside(captain.position))
	d.commands.order_move([wolf] as Array[Unit], _beside(captain.position))


func _kill_captain() -> void:
	if MissionDirector.is_alive(captain):
		captain.strike_down(d.shaman())


func _spare_captain() -> void:
	if MissionDirector.is_alive(captain):
		captain.rise_from_mercy()
		d.commands.order_move([captain] as Array[Unit], _exit)


# --- The jump ---------------------------------------------------------------------------------------

func _take_up_the_scent() -> void:
	phase = Phase.LEAVE
	d.play_cutscene([
		{"call": func() -> void: d.see(pits, 24.0, 30.0)},
		{"cam": pits, "boom": 26.0, "time": 1.8, "yaw": 0.0},
		{"say": &"w5_scent_1"},
		# What is left of the stones answers her.
		{"call": _wake_sockets.bind(true)},
		{"cam": d.cell_pos(sites["pit_3"]), "boom": NEAR_PIT, "time": 2.2, "yaw": 0.0},
		{"say": &"w5_scent_2"},
		{"call": func() -> void:
			d.add_objective(GOAL_LEAVE, "Sammle bis zu %d Leute bei den Gruben um die Wölfin" % CARRIES)
			d.set_marker(pits)},
	])


## The followers close enough to her to come along: the closest CARRIES of them.
func gathered() -> Array[Unit]:
	var out: Array[Unit] = []
	var wolf: Unit = d.shaman()
	if wolf == null:
		return out
	for u in followers():
		if u.in_world and MissionDirector.flat_distance(u.position, wolf.position) <= GATHER_RADIUS:
			out.append(u)
	if out.size() > CARRIES:
		out.sort_custom(func(a: Unit, b: Unit) -> bool:
			return MissionDirector.flat_distance(a.position, wolf.position) \
				< MissionDirector.flat_distance(b.position, wolf.position))
		out.resize(CARRIES)
	return out


## The ground wakes while she stands at the pits with one of hers (alone only when nobody is
## left); those around her after GATHER_TIME come along.
func _tick_gathering(delta: float) -> void:
	if d.objective(GOAL_LEAVE) == null or d.in_cutscene():
		return
	var here: Array[Unit] = gathered()
	var all: int = followers().size()
	d.set_progress(GOAL_LEAVE, here.size(), mini(all, CARRIES))
	if d.shaman_distance(pits) > PITS_REACH or (here.is_empty() and all > 0):
		if gathering > 0.0:
			gathering = 0.0
			d.clear_bar()
		return
	gathering = minf(gathering + delta, GATHER_TIME)
	d.set_bar("Der Boden erwacht", gathering / GATHER_TIME)
	if gathering >= GATHER_TIME:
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
	var at: Vector3 = d.shaman().position
	d.play_cutscene([
		{"cam": at, "boom": 20.0, "time": 1.4, "yaw": 0.0},
		{"cam": at, "boom": NEAR_WOLF + 2.0, "time": 2.4, "yaw": -0.35},
		{"say": &"w5_end"},
		{"flash": 0.6},
		{"call": func() -> void:
			for u in comers:
				d.take_out(u)
			d.take_out(d.shaman())
			_wake_sockets(false)},
		{"cam": pits, "boom": 26.0, "time": 1.6, "yaw": 0.0},
		{"wait": 0.8},
		{"call": func() -> void: d.win(victory_text())},
	], false, false)


func victory_text() -> String:
	if saved == 0:
		return "Die Wölfin springt allein hinterher."
	var out: String = "%d Anhänger springen mit ihr hinterher" % saved if saved > 1 \
		else "Ein Anhänger springt mit ihr hinterher"
	if saved_warriors > 0:
		out += ", darunter %d Krieger" % saved_warriors if saved_warriors > 1 else ", darunter ein Krieger"
	return out + "."
