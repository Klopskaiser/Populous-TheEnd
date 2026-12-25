class_name MissionWolf6 extends MissionScript

## Campaign I, mission 6 "Der weite Sprung" on the Kahle Höhe (user spec 2026-12-24,
## docs/kampagne/10_mission_1_6_weiter_sprung.md).
##
##   1. AMBUSH   She lands on the road, 20 m behind the wagon with the stones. All twenty guards
##               have to fall before it reaches the harpy's gate.
##   2. RETREAT  20 seconds on the way to the far corner, then a scene brings everybody there.
##   3. BUILD    She studies the stones, off the map. The harpy's clock has been running since
##               the landing: at RAGE_AT she sets out, at ARRIVAL she stands before the settlement
##               with everything she has, and that very moment the wolf is ready. Warriors who
##               cross the line at the foot of the serpentines bring both about at once.
##   4. TALK     A few lines, then the harpy gives the order.
##   5. BATTLE   Until her army is dead or runs and she herself is gone.
##   6. DEER     The next army is on its way and her jump fails: the towers hold her. A deer leads
##               her to a totem, while raids, each a little larger, come down on the settlement.
##   7. TOTEM    She gathers POWER_NEEDED for the long jump: what her living followers bring in
##               mana, and a little of the totem's own.
##   8. JUMP     A scene: the settlement falls, the stones hold her back, she leaves them.
##
## The harpy's strength is fixed, whatever the player brought along (user spec).
## Tribe 1 are her people: no AI, no economy, driven here; she herself by MissionShaman.

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")
const CATAPULT_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const BOLT_SCENE: PackedScene = preload("res://scenes/units/crossbow_flak.tscn")
const CIRCLE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BARRACKS_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/firewarrior_camp.tscn")
const HALL_SCENE: PackedScene = preload("res://scenes/buildings/training_hall.tscn")
const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const WHARF_SCENE: PackedScene = preload("res://scenes/buildings/airship_wharf.tscn")
const TOWER_SCENE: PackedScene = preload("res://scenes/buildings/reinforced_watchtower.tscn")
const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const TOTEM_SCENE: PackedScene = preload("res://scenes/buildings/totem.tscn")

const ENEMY: int = 1

enum Phase { INTRO, AMBUSH, RETREAT, BUILD, TALK, BATTLE, DEER, TOTEM, JUMP, DONE }

# --- Who is there -----------------------------------------------------------------------------
## People who come along from mission 5: at most this many (MissionWolf5.CARRIES), and never
## fewer braves than MIN_BRAVES at the landing (user spec 2026-12-24).
const MAX_PEOPLE: int = 30
const MIN_BRAVES: int = 10
const TOWER_CREW: int = 2
const GUARD_WARRIORS: int = 12
const GUARD_ARCHERS: int = 8
## Her army, always the same, 35 with the crews (user spec 2026-12-24: five fewer than the 40
## before). Each engine has a crew of two: a warrior and a technician.
const ARMY_WARRIORS: int = 19
const ARMY_ARCHERS: int = 8
const CATAPULTS: int = 2
const BOLT_THROWERS: int = 2
## Who stays in the fortress, beside the army and the crews of the towers.
const GARRISON: int = 72

# --- The ambush -------------------------------------------------------------------------------
const WAGON_SPEED: float = 1.5
const WAGON_AHEAD: float = 20.0
## The guards turn on whoever comes this close to one of them, and go back to the wagon when
## nobody is left within GUARD_LEASH of it.
const GUARD_ALARM: float = 11.0
const GUARD_LEASH: float = 26.0
const GUARD_CATCH_UP: float = 0.6
const GUARD_MAX_SPEED: float = 4.0

# --- The retreat ------------------------------------------------------------------------------
## So many seconds she has to walk the right way.
const WALK_SECONDS: float = 20.0
const WAY_INTERVAL: float = 1.0
## At least this many metres nearer in a second count as the right way.
const WAY_GAIN: float = 2.0

# --- The harpy's clock, seconds since the landing, scenes not counted ---------------------------
const RAGE_AT: float = 180.0
const ARRIVAL: float = 420.0
## While the player has not left the high ground the clock stops here, before the first of them
## go down the serpentines.
const HOLD_AT: float = 295.0
const GROUP: int = 6
## The troops leave the gate, and the camp above the serpentines.
const FIRST_TROOP: float = 185.0
const ENGINES: float = 190.0
const SECOND_TROOP: float = 225.0
const CATAPULTS_ON: float = 300.0
const BOLTS_ON: float = 352.0
const FOOT_ON: float = 358.0
const GROUP_GAP: float = 1.5
const ENGINE_GAP: float = 4.0

# --- The settlement ---------------------------------------------------------------------------
const HUTS: int = 6
const WOOD_HUT: int = 7
const WOOD_BARRACKS: int = 10
## Whoever but a brave comes this close to the foot of the serpentines brings the harpy at once.
const LINE_REACH: float = 7.0
const CLUMP_SIGHT: float = 16.0

# --- The battle -------------------------------------------------------------------------------
const ORDER_INTERVAL: float = 3.0
## The last of them run.
const ROUT_LEFT: int = 4
const ROUT_TIME: float = 3.0
const THINK_INTERVAL: float = 0.5
const SEE_INTERVAL: float = 1.0

# --- The way out ------------------------------------------------------------------------------
const DEER_LEAD: float = 12.0
## Further behind the deer than this she is shown where it stands.
const DEER_LOST: float = 26.0
const TOTEM_REACH: float = 8.0
## Mana for the long jump, and what the totem gives a second beside her people (user spec 2026-12-24,
## 200 and 600 before / proposal).
const POWER_NEEDED: float = 1000.0
const TOTEM_POWER: float = 1.0
## Followers this close to the totem are sent back when she begins.
const COMPANIONS_REACH: float = 45.0
## The raids: the first waits in the camp, the second at the gate, then one from the fortress
## every RAID_EVERY seconds, each RAID_MORE stronger, one third of them fire warriors.
const RAID_FIRST: int = 8
const RAID_MORE: int = 3
const RAID_MAX: int = 24
const RAID_EVERY: float = 40.0
## No new raid while so many are about.
const RAIDERS_MAX: int = 60
## The army that overruns the settlement in the last scene, and how long its end takes.
const LAST_ARMY: int = 48
const FALL_TIME: float = 7.0
const FALL_DELAY: float = 2.0    ## they have to get there first

const NEAR_WOLF: float = 5.5
## After the talk she runs back to her people this long before the battle begins (user report
## 2026-12-25: she used to be there all of a sudden), and is this far from the harpy at least.
const STEP_BACK: float = 4.0
const STEP_BACK_GAP: float = 18.0
## Before the deer appears her people run to the circle (user spec 2026-12-25): this far east of
## it, and whoever still stands this near to her and the deer then is brought there.
const GATHER_EAST: Vector2i = Vector2i(9, 1)
const DEER_ROOM: float = 9.0
const NEAR_MAN: float = 7.0

const GOAL_WAGON: StringName = &"wagon"
const GOAL_CORNER: StringName = &"corner"
const GOAL_READY: StringName = &"ready"
const GOAL_FORESTERS: StringName = &"foresters"
const GOAL_HUTS: StringName = &"huts"
const GOAL_CLUMP: StringName = &"clump"
const GOAL_BATTLE: StringName = &"battle"
const GOAL_DEER: StringName = &"deer"
const GOAL_POWER: StringName = &"power"

var phase: Phase = Phase.INTRO
## What mission 5 handed on; empty = read from the progress. Tests set it.
var brought: Dictionary = {}
var sites: Dictionary = {}
var trees: Dictionary = {}
var wagon: CageWagon = null
var guards: Array[Unit] = []
## Everybody of the harpy's army on foot or in a crew, without herself.
var army: Array[Unit] = []
var engines: Array[Unit] = []
var harpy: MissionShaman = null
## The harpy's clock.
var clock: float = 0.0
## Seconds she has walked the right way.
var walked: float = 0.0
var raged: bool = false
var foresters: Array[Building] = []
## Who began the talk before its time (null: nobody, the army arrived).
var early: bool = false

var _think: float = 0.0
var _order: float = 0.0
var _way_wait: float = 0.0
var _way_left: float = INF
var _see_wait: float = 0.0
var _alarm: bool = false
var _built_from: float = 0.0
var _squads: Array[Dictionary] = []
var _peak: int = 1
var _rout: float = -1.0
var _was_dead: bool = false
var _stones: MoonStones = null
var _line: GlowTrail = null

## The second half.
var totem: Building = null
var guide: MissionGuide = null
var power: float = 0.0
## Everybody of the raids, and how many raids have set out.
var raiders: Array[Unit] = []
var raids: int = 0
var _raid_wait: float = 0.0
var _raid_left: int = 0          ## of the raid just leaving the fortress
var _raid_gap: float = 0.0
var _light: JumpLight = null
## The settlement's end: who and what still has to fall, in this order.
var _falling: Array = []
var _fall_all: int = 0
var _fall_clock: float = 0.0


func mission_id() -> StringName:
	return MissionCatalog.WOLF_6


func allowed_buildings() -> Array[StringName]:
	return [&"hut", &"warrior_camp", &"workshop", &"forester"]


func allowed_spells() -> Array[StringName]:
	return [&"fireball"]


func lines() -> Dictionary:
	return {
		&"w6_landing": {"speaker": "Wölfin",
			"text": "Da ist der Wagen. Holt ihn euch, bevor er das Tor erreicht!"},
		&"w6_hint_braves": {"speaker": "Hinweis",
			"text": "Halte die Braves aus dem Kampf heraus. Du brauchst sie später zum Bauen."},
		&"w6_stones": {"speaker": "Wölfin",
			"text": "So viele Zeichen. Aber nicht hier, vor ihrem Tor. Wir gehen so weit weg, wie es geht."},
		&"w6_bare": {"speaker": "Arbeiter",
			"text": "Hier wächst kein einziger Baum. Dann ziehen wir eben selbst welche."},
		&"w6_time": {"speaker": "Wölfin", "text": "Gebt mir Zeit, und lasst niemanden herein."},
		&"w6_rage": {"speaker": "Harpie", "text": "Meine Steine! Holt sie zurück, und bringt mir die Diebin!"},
		&"w6_hint_foresters": {"speaker": "Hinweis",
			"text": "Schick je zwei Braves in die Förstereien. Im Regen wachsen die Bäume schneller."},
		&"w6_hint_huts": {"speaker": "Hinweis",
			"text": "Neue Braves kommen nur, wenn genug Wohnplätze da sind. Bau mehr Hütten."},
		&"w6_hint_early": {"speaker": "Hinweis",
			"text": "Seid ihr früher bereit, schick Krieger zu den Serpentinen. Dann kommt es sofort zum Kampf."},
		&"w6_clump": {"speaker": "Arbeiter", "text": "Hinter den Felsen stehen ja doch Bäume!"},
		&"w6_engines": {"speaker": "Arbeiter", "text": "Sie bringen Katapulte!"},
		&"w6_back_1": {"speaker": "Wölfin", "text": "Es ist eine Anleitung. So weckt man ihre Göttin."},
		&"w6_back_2": {"speaker": "Wölfin",
			"text": "In den alten Geschichten hat man die Götter verbannt. Dafür gab es einen Grund. "
				+ "Ich muss mit ihr reden."},
		&"w6_talk_1": {"speaker": "Wölfin",
			"text": "Weißt du, was du da rufst? Man hat sie nicht umsonst fortgeschickt."},
		&"w6_talk_2": {"speaker": "Harpie", "text": "Ich habe sie gesehen. Sie hat mich ausgewählt, mich allein."},
		&"w6_talk_3": {"speaker": "Harpie",
			"text": "Mit einer Göttin an unserer Seite rührt keine andere Schamanin mein Volk mehr an."},
		&"w6_talk_4": {"speaker": "Wölfin", "text": "Und wer schützt dein Volk vor ihr?"},
		&"w6_talk_5": {"speaker": "Harpie", "text": "Genug. Nehmt euch die Steine!"},
		&"w6_harpy_flees": {"speaker": "Arbeiter", "text": "Die Harpie fliegt davon!"},
		&"w6_reborn": {"speaker": "Arbeiter", "text": "Der Steinkreis leuchtet! Sie ist zurück."},
		&"w6_won": {"speaker": "Arbeiter", "text": "Sie laufen! Wir haben es geschafft!"},
		&"w6_next": {"speaker": "Wölfin", "text": "Nein. Da kommen schon die nächsten."},
		&"w6_stuck": {"speaker": "Wölfin", "text": "Ich komme nicht weg. Ihre Türme halten mich fest."},
		&"w6_deer": {"speaker": "Wölfin", "text": "Früher bist du vor mir weggelaufen. Was willst du mir zeigen?"},
		&"w6_raid": {"speaker": "Arbeiter", "text": "Sie kommen wieder die Serpentinen herunter!"},
		&"w6_totem": {"speaker": "Wölfin", "text": "Ein Sprung, weiter als alle anderen. Aber er trägt nur mich."},
		&"w6_hint_power": {"speaker": "Hinweis",
			"text": "Bleib am Totem. Jeder Anhänger, der noch lebt, gibt dir Kraft."},
		&"w6_go": {"speaker": "Arbeiter", "text": "Geh! Wir halten sie auf."},
		&"w6_fall": {"speaker": "Wölfin", "text": "Verzeiht mir."},
		&"w6_pull": {"speaker": "Wölfin", "text": "Die Steine! Sie reißen mich zurück."},
		&"w6_leave": {"speaker": "Wölfin", "text": "Dann behalt sie. Aber du weißt nicht, was du da weckst."},
		&"w6_end": {"speaker": "Harpie", "text": "Da sind sie ja. Jetzt kann es endlich beginnen."},
	}


# --- The world ----------------------------------------------------------------------------------

func build_world() -> Vector2i:
	sites = WorldKahleHoehe.sites(d.td)
	if d.tree_manager != null:
		# Nothing grows here by itself, only what the foresters plant.
		@warning_ignore("integer_division")
		d.clear_trees(Vector2i.ONE * (d.td.size / 2), float(d.td.size))
		d.tree_manager.max_trees = 0
	d.player.locked_vehicles = [&"siege"]   # as in mission 5: the fire ram only
	_build_fortress()
	totem = d.place(TOTEM_SCENE, ENEMY, sites["totem"] - Vector2i.ONE)
	if d.tree_manager != null:
		trees = WorldKahleHoehe.plant(d.td, d.nav, d.tree_manager)
	_muster()
	_build_wagon()
	_land()
	_truce(true)
	d.set_defeat_text("Die Wölfin und alle ihre Anhänger sind gefallen.")
	return sites["landing"]


## The harpy's fortress, finished, its towers manned.
func _build_fortress() -> void:
	var foe: Tribe = d.tribes[ENEMY]
	foe.growth_mode = Tribe.GrowthMode.NONE
	foe.auto_recrew_vehicles = false   # two on each engine, the others fight on foot
	for i in range(5):
		var hut: Hut = _place_middle(HUT_SCENE, "hut_%d" % (i + 1)) as Hut
		if hut != null:
			hut.upgrade_instantly(Balance.HUT_MAX_UPGRADE_STAGE)
			hut.paused = true
	_place_middle(BARRACKS_SCENE, "barracks")
	_place_middle(TEMPLE_SCENE, "temple")
	_place_middle(HALL_SCENE, "hall")
	_place_middle(WORKSHOP_SCENE, "workshop")
	_place_middle(WHARF_SCENE, "wharf")
	for i in range(4):
		var tower: Watchtower = _place_middle(TOWER_SCENE, "tower_%d" % (i + 1)) as Watchtower
		if tower != null:
			d.man_tower(tower, FIREWARRIOR_SCENE, TOWER_CREW)


## A finished building of the harpy with its middle on the site `key`.
func _place_middle(scene: PackedScene, key: String) -> Building:
	var probe: Building = scene.instantiate() as Building
	@warning_ignore("integer_division")
	var half: Vector2i = probe.footprint / 2
	probe.free()
	return d.place(scene, ENEMY, sites[key] - half)


## A method, no lambda: a lambda holds the mission, the mission holds her, and neither is ever freed.
func _on_harpy_beaten() -> void:
	if phase == Phase.BATTLE:
		d.say_once(&"w6_harpy_flees")


## Her army on the mustering ground, in the groups in which it will march, and the garrison.
func _muster() -> void:
	var ground: Vector2i = sites["muster"]
	for i in range(CATAPULTS + BOLT_THROWERS):
		var bolt: bool = i >= CATAPULTS
		_squad([] as Array[Unit], (ENGINES + ENGINE_GAP * (i - CATAPULTS)) if bolt \
				else ENGINES + ENGINE_GAP * (BOLT_THROWERS + i),
			(BOLTS_ON + ENGINE_GAP * (i - CATAPULTS)) if bolt else CATAPULTS_ON + ENGINE_GAP * i,
			_man_engine(BOLT_SCENE if bolt else CATAPULT_SCENE, ground + Vector2i(-7 + 5 * i, 0)))
	var men: Array[Unit] = d.spawn_group(WARRIOR_SCENE, ENEMY, ground + Vector2i(0, -4), ARMY_WARRIORS)
	var archers: Array[Unit] = d.spawn_group(FIREWARRIOR_SCENE, ENEMY, ground + Vector2i(0, 5), ARMY_ARCHERS)
	army.append_array(men)
	army.append_array(archers)
	var first: Array[Array] = [men.slice(0, GROUP), men.slice(GROUP, GROUP * 2), archers.slice(0, GROUP)]
	var second: Array[Array] = [men.slice(GROUP * 2, GROUP * 3), men.slice(GROUP * 3), archers.slice(GROUP)]
	for i in range(first.size()):
		_squad(first[i], FIRST_TROOP + GROUP_GAP * i, FOOT_ON + GROUP_GAP * i)
		_squad(second[i], SECOND_TROOP + GROUP_GAP * i, FOOT_ON + GROUP_GAP * (first.size() + i))
	var s: Shaman = d.spawn(SHAMAN_SCENE, ENEMY, sites["gate"] + Vector2i(3, -7)) as Shaman
	harpy = MissionShaman.new(d, s, d.cell_pos(sites["gate"] + Vector2i(6, 0)))
	harpy.beaten.connect(_on_harpy_beaten)
	_squad([s] as Array[Unit], SECOND_TROOP - GROUP_GAP, FOOT_ON + GROUP_GAP)
	# Nobody storms the fortress: the others stay, and there are many of them.
	var posts: Array[Vector2i] = [sites["gate"] + Vector2i(8, 0), sites["fort"], sites["fort"] + Vector2i(-6, 0),
		sites["wood"] + Vector2i(0, 17)]
	for i in range(posts.size()):
		@warning_ignore("integer_division")
		var part: int = GARRISON / posts.size()
		@warning_ignore("integer_division")
		d.spawn_group(WARRIOR_SCENE, ENEMY, posts[i], part * 2 / 3)
		@warning_ignore("integer_division")
		d.spawn_group(FIREWARRIOR_SCENE, ENEMY, posts[i], part - part * 2 / 3)


func _squad(units: Array, leave: float, onward: float, engine: Unit = null) -> void:
	var list: Array[Unit] = []
	list.assign(units)
	if engine != null:
		list.append(engine)
	_squads.append({"units": list, "leave": leave, "onward": onward, "sent": 0})


## A war engine at `cell` with its crew of two aboard.
func _man_engine(scene: PackedScene, cell: Vector2i) -> Unit:
	var engine: CrewedVehicle = d.spawn(scene, ENEMY, cell) as CrewedVehicle
	if engine == null:
		return null
	engines.append(engine)
	for man in [WARRIOR_SCENE, TECHNICIAN_SCENE]:
		var u: Unit = d.unit_manager.spawn_unit(man, ENEMY, engine.position + Vector3(1.0, 0.0, 0.0))
		u.order_crew(engine)
		engine.on_crew_boarded(u)
		army.append(u)
	return engine


## The wagon with the stones on the road and its guards around it.
func _build_wagon() -> void:
	var path: PackedVector3Array = PackedVector3Array()
	for i in range(WorldKahleHoehe.ROAD.size()):
		path.append(d.cell_pos(sites["road_%d" % (i + 1)]))
	path.append(d.cell_pos(sites["gate"]))
	wagon = CageWagon.create(d.td, path)
	wagon.speed = WAGON_SPEED
	wagon.put_at(WAGON_AHEAD)
	_stones = MoonStones.create(0.85)
	_stones.position = Vector3(0.0, CageWagon.FLOOR_Y, 0.0)
	wagon.add_child(_stones)
	d.add_child(wagon)
	for i in range(GUARD_WARRIORS + GUARD_ARCHERS):
		var at: Vector3 = _guard_spot(i)
		guards.append(d.unit_manager.spawn_unit(WARRIOR_SCENE if i < GUARD_WARRIORS else FIREWARRIOR_SCENE, ENEMY, at))


## Where guard `i` walks: the warriors in two files on either side, the fire warriors ahead.
func _guard_spot(i: int) -> Vector3:
	var front: Vector3 = (wagon.front() * Vector3(1, 0, 1)).normalized()
	var right: Vector3 = Vector3(-front.z, 0.0, front.x)
	var side: float = 1.0 if i % 2 == 0 else -1.0
	var ahead: float = 0.0
	var out: float = 0.0
	if i < GUARD_WARRIORS:
		@warning_ignore("integer_division")
		ahead = 1.7 * float(i / 4) - 2.0
		out = 1.9 if i % 4 < 2 else 3.2
	else:
		@warning_ignore("integer_division")
		ahead = 3.6 + 1.6 * float((i - GUARD_WARRIORS) / 4)
		out = 0.8 if i % 4 < 2 else 2.3
	var at: Vector3 = wagon.position + front * ahead + right * side * out
	at.y = d.td.get_height(at.x, at.z)
	return at


## The werewolf and her people on the road: warriors in front, the braves behind her.
func _land() -> void:
	d.spawn(SHAMAN_SCENE, MissionDirector.PLAYER, sites["landing"])
	if brought.is_empty():
		brought = CampaignProgress.carry(CampaignCatalog.key_for_mission(MissionCatalog.WOLF_5))
	var people: int = clampi(int(brought.get("followers", MAX_PEOPLE)), 0, MAX_PEOPLE)
	var warriors: int = clampi(int(brought.get("warriors", MAX_PEOPLE - MIN_BRAVES)), 0, people)
	var road: Vector2 = Vector2(sites["road_2"] - sites["landing"]).normalized()
	d.spawn_group(WARRIOR_SCENE, MissionDirector.PLAYER, sites["landing"] + Vector2i((road * 2.0).round()), warriors)
	d.spawn_group(BRAVE_SCENE, MissionDirector.PLAYER, sites["landing"] - Vector2i((road * 7.0).round()),
		maxi(people - warriors, MIN_BRAVES))


## While a scene is on, nobody on either side picks a fight.
func _truce(on: bool) -> void:
	for tribe in d.tribes:
		tribe.holds_fire = on


# --- The course -----------------------------------------------------------------------------------

func start() -> void:
	var landing: Vector3 = d.cell_pos(sites["landing"])
	d.reveal(landing, 22.0)
	d.see(wagon.position, 16.0, 20.0)
	d.play_cutscene([
		{"cam": landing.lerp(wagon.position, 0.5), "boom": 46.0, "time": 0.1, "yaw": 0.0},
		{"flash": 0.5},
		{"title": 4.0},
		{"cam": wagon.position, "boom": 13.0, "time": 2.2, "yaw": MissionDirector.look_yaw(landing, wagon.position, 25.0)},
		{"wait": 0.8},
		{"cam": landing, "boom": NEAR_WOLF, "time": 1.8, "yaw": -0.5},
		{"say": &"w6_landing"},
		{"call": _begin},
	])


func _begin() -> void:
	if phase != Phase.INTRO:
		return
	phase = Phase.AMBUSH
	_truce(false)
	wagon.rolling = true
	d.add_objective(GOAL_WAGON, "Fang den Wagen mit den Steinen ab")
	d.set_progress(GOAL_WAGON, 0, guards.size())
	d.set_marker(wagon.position)
	d.say(&"w6_hint_braves")


func tick(delta: float) -> void:
	if phase == Phase.INTRO or phase == Phase.DONE:
		return
	if not d.in_cutscene() and phase <= Phase.BUILD:
		clock += delta
		if phase == Phase.RETREAT:
			clock = minf(clock, HOLD_AT)
	if phase == Phase.AMBUSH:
		wagon.tick(delta)
	harpy.tick(delta)
	if guide != null:
		guide.tick(delta)
	if phase == Phase.JUMP:
		_tick_fall(delta)
		return
	_think += delta
	if _think < THINK_INTERVAL:
		return
	var elapsed: float = _think
	_think = 0.0
	if _is_lost() or d.in_cutscene():
		return
	match phase:
		Phase.AMBUSH:
			_tick_ambush()
		Phase.RETREAT:
			_tick_retreat(elapsed)
		Phase.BUILD:
			_tick_build()
		Phase.BATTLE:
			_tick_battle(elapsed)
		Phase.DEER:
			_tick_deer()
		Phase.TOTEM:
			_tick_totem(elapsed)
	if (phase == Phase.DEER or phase == Phase.TOTEM) and not d.in_cutscene():
		_tick_raids(elapsed)
	if (phase == Phase.RETREAT or phase == Phase.BUILD) and not d.in_cutscene():
		_tick_march(elapsed)


func _is_lost() -> bool:
	if d.shaman() == null and phase <= Phase.RETREAT:
		return _lose("Die Wölfin ist gefallen, bevor sie die Steine in Sicherheit bringen konnte.")
	if not followers().is_empty():
		return false
	if phase == Phase.RETREAT:
		return _lose("Die Wölfin hat die Steine, aber niemanden mehr, der sie beschützt.")
	if phase == Phase.BUILD:
		return _lose("Während die Wölfin die Steine studiert, ist der letzte Anhänger gefallen.")
	if d.shaman() == null:
		return _lose("Die Wölfin und alle ihre Anhänger sind gefallen.")
	return false


func _lose(text: String) -> bool:
	phase = Phase.DONE
	d.clear_bar()
	d.clear_marker()
	d.lose(text)
	return true


## Everybody of the player but her, alive (also those inside the buildings).
func followers() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in d.player.units:
		if MissionDirector.is_alive(u) and u != d.player.shaman and u.counts_population:
			out.append(u)
	return out


## "2:05"
static func clock_text(seconds: float) -> String:
	var left: int = maxi(ceili(seconds), 0)
	@warning_ignore("integer_division")
	return "%d:%02d" % [left / 60, left % 60]


# --- 1. The ambush ---------------------------------------------------------------------------------

func _tick_ambush() -> void:
	var left: Array[Unit] = MissionDirector.living(guards)
	d.set_progress(GOAL_WAGON, guards.size() - left.size(), guards.size())
	d.see(wagon.position, 14.0, THINK_INTERVAL * 3.0)
	if left.is_empty():
		_stones_taken()
		return
	if wagon.at_end():
		d.fail(GOAL_WAGON)
		_lose("Der Wagen hat die Festung erreicht. Um ihn aufzuhalten, brauchst du Krieger aus der letzten Mission.")
		return
	d.set_marker(wagon.position)
	d.set_bar("Der Wagen erreicht die Festung in %s" % clock_text((wagon.path_length() - wagon.travelled) / WAGON_SPEED),
		wagon.travelled / wagon.path_length())
	_lead_guards(left)


func _lead_guards(left: Array[Unit]) -> void:
	var foe: Unit = null
	if _alarm:
		foe = _prey_near(wagon.position, GUARD_LEASH)
	else:
		for u in left:
			foe = _prey_near(u.position, GUARD_ALARM)
			if foe != null or u.state == Unit.State.ATTACK:
				break
	if foe != null:
		var free: Array[Unit] = []
		for u in left:
			u.set_walk_speed(Balance.WARRIOR_SPEED)
			if u.state == Unit.State.IDLE or (u.state == Unit.State.MOVE and not _alarm):
				free.append(u)
		_alarm = true
		if not free.is_empty():
			d.commands.order_move(free, foe.position, false, true)
		return
	_alarm = false
	# Beside the rolling wagon they get no orders (every order plans a route from the middle of the
	# cell): each walks straight on, as fast as it takes to keep his place.
	var front: Vector3 = (wagon.front() * Vector3(1, 0, 1)).normalized()
	for i in range(guards.size()):
		var u: Variant = guards[i]
		if not MissionDirector.is_alive(u) or u.state not in [Unit.State.IDLE, Unit.State.MOVE]:
			continue
		var spot: Vector3 = _guard_spot(i)
		var behind: float = (spot - u.position).dot(front)
		if MissionDirector.flat_distance(u.position, spot) > 8.0:
			u.set_walk_speed(Balance.WARRIOR_SPEED)
			d.commands.order_move([u] as Array[Unit], spot + front * 4.0)
			continue
		u.set_walk_speed(clampf(WAGON_SPEED + behind * GUARD_CATCH_UP, 0.5, GUARD_MAX_SPEED))
		u.set_path(PackedVector3Array([spot + front * 3.0]))


## Somebody her people can go for. An engine without a crew is nobody.
static func is_prey(u: Unit) -> bool:
	return MissionDirector.is_alive(u) and u.in_world and u.is_targetable()


## One of the player's people on the map within `radius` metres of `pos`, the nearest one.
func _prey_near(pos: Vector3, radius: float) -> Unit:
	var best: Unit = null
	var best_d: float = radius
	for u in d.player.units:
		if is_prey(u):
			var dist: float = MissionDirector.flat_distance(u.position, pos)
			if dist <= best_d:
				best_d = dist
				best = u
	return best


func _stones_taken() -> void:
	phase = Phase.RETREAT
	d.set_progress(GOAL_WAGON, guards.size(), guards.size())
	d.complete(GOAL_WAGON)
	d.clear_bar()
	wagon.burst(d.unit_manager)
	_stones.visible = false   # hers now
	d.add_objective(GOAL_CORNER, "Bring die Steine in die entfernte Ecke")
	d.set_marker(d.cell_pos(sites["hollow"]))
	d.say(&"w6_stones")


# --- 2. The retreat ----------------------------------------------------------------------------------

## The seconds in which her way to the far corner gets shorter; stops and detours cost nothing.
func _tick_retreat(delta: float) -> void:
	_way_wait += delta
	if _way_wait < WAY_INTERVAL - 0.01:
		return
	var left: float = _way_to_corner()
	if _way_left - left >= WAY_GAIN * _way_wait and _way_left < INF:
		walked += _way_wait
	_way_left = left
	_way_wait = 0.0
	if walked >= WALK_SECONDS:
		_settle_down()


func _way_to_corner() -> float:
	var path: PackedVector3Array = d.nav.find_path(d.shaman().position, d.cell_pos(sites["hollow"]))
	if path.is_empty():
		return INF
	var out: float = 0.0
	for i in range(1, path.size()):
		out += MissionDirector.flat_distance(path[i - 1], path[i])
	return out


## Everybody arrives, wherever they were, and the foresters' lodges go up.
func _settle_down() -> void:
	phase = Phase.BUILD
	d.clear_marker()
	d.complete(GOAL_CORNER)
	_truce(true)
	var wolf: Unit = d.shaman()
	var lodge: Vector3 = d.cell_pos(sites["forester_1"] + Vector2i(1, 1))
	var hollow: Vector3 = d.cell_pos(sites["hollow"])
	var niche: Vector3 = d.cell_pos(sites["niche"])
	d.play_cutscene([
		{"cam": wolf.position, "track": func() -> Vector3: return wolf.position, "boom": 22.0, "time": 1.6},
		{"wait": 1.8},
		{"flash": 0.4},
		{"call": _arrive},
		{"cam": d.cell_pos(sites["gap_west"]).lerp(hollow, 0.3), "boom": 32.0, "time": 0.01, "yaw": 0.0},
		{"cam": hollow, "boom": 38.0, "time": 3.2, "yaw": 0.0},
		{"cam": lodge, "boom": 16.0, "time": 1.6, "yaw": 0.3},
		{"wait": 1.0},
		{"cam": lodge + Vector3(2.0, 0.0, 1.0), "boom": 11.0, "time": 1.4, "yaw": 0.0},
		{"say": &"w6_bare"},
		{"call": _finish_lodges},
		{"cam": lodge, "boom": 18.0, "time": 1.2, "yaw": 0.0},
		{"wait": 1.0},
		{"call": _into_the_niche},
		{"cam": niche, "boom": 12.0, "time": 1.8, "yaw": 0.0},
		{"say": &"w6_time"},
		{"call": _leave_her_alone},
		{"wait": 0.8},
		{"cam": hollow, "boom": 45.0, "time": 1.2, "yaw": 0.0},
	], false, false)


func _arrive() -> void:
	d.reveal(d.cell_pos(sites["hollow"]), 40.0)
	d.place(CIRCLE_SCENE, MissionDirector.PLAYER, sites["circle"] - Vector2i.ONE)
	for key in ["forester_1", "forester_2"]:
		var lodge: Building = d.building_manager.place(FORESTER_SCENE, d.player, sites[key])
		lodge.level_foundation_now()
		lodge.foundation_done = true
		lodge.wood_delivered = lodge.wood_cost   # the piles are for the player, watched or skipped
		lodge.build_progress = 0.3
		lodge._update_construction_visual()
		foresters.append(lodge)
	var piles: WoodPileManager = d.building_manager.wood_pile_manager
	if piles != null:
		piles.deposit(d.cell_pos(sites["stack_1"]), WOOD_HUT)
		piles.deposit(d.cell_pos(sites["stack_2"]), WOOD_BARRACKS)
	d.nav.refresh_islands()
	var people: Array[Unit] = []
	for u in d.player.units:
		if MissionDirector.is_alive(u) and u.in_world:
			people.append(u)
	var spots: Array[Vector3] = _spots(sites["hollow"] + Vector2i(-14, -13), people.size(), 1, 14)
	for i in range(mini(people.size(), spots.size())):
		_put(people[i], spots[i])
	var braves: Array[Unit] = people.filter(func(u: Unit) -> bool: return u.unit_kind() == &"brave")
	d.commands.order_move(people.filter(func(u: Unit) -> bool: return u not in braves),
		d.cell_pos(sites["hollow"] + Vector2i(-2, 4)))
	for i in range(foresters.size()):
		var crew: Array[Unit] = []
		for k in range(i, braves.size(), foresters.size()):
			crew.append(braves[k])
		if not crew.is_empty():
			d.commands.order_build(crew, foresters[i])


## Free cells around `middle`, `gap` cells apart, the nearest first, none higher or lower than it by
## a step, and none for which `fits` (Callable(Vector2i) -> bool) says no.
func _spots(middle: Vector2i, count: int, gap: int, reach: int, fits: Callable = Callable(),
		taken: Array[Vector2i] = []) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var level: float = d.td.cell_height(middle)
	for ring in range(reach + 1):
		for cell in MissionDirector.ring_cells(middle, ring):
			if out.size() >= count:
				return out
			if not d.nav.is_cell_free_ground(cell) or absf(d.td.cell_height(cell) - level) > 1.2 \
					or (fits.is_valid() and not fits.call(cell)):
				continue
			var free: bool = true
			for other in taken:
				if maxi(absi(other.x - cell.x), absi(other.y - cell.y)) < gap:
					free = false
					break
			if free:
				taken.append(cell)
				out.append(d.nav.cell_to_world(cell))
	return out


## `unit` stands at `pos` at once and forgets what it was about. A crew stays aboard.
func _put(unit: Unit, pos: Vector3) -> void:
	d.bring_back(unit, pos)
	if unit.siege_engine == null and unit.can_take_orders():
		unit.order_move(unit.position)


func _face(unit: Unit, at: Vector3) -> void:
	if unit != null:
		unit.facing = ((at - unit.position) * Vector3(1, 0, 1)).normalized()


func _finish_lodges() -> void:
	for lodge in foresters:
		if MissionDirector.stands(lodge) and lodge.under_construction:
			lodge.finish_construction()


func _into_the_niche() -> void:
	var niche: Vector3 = d.cell_pos(sites["niche"])
	var wolf: Unit = d.shaman()
	if wolf != null:
		_put(wolf, niche + Vector3(-1.6, 0.0, 0.4))
	_stones = MoonStones.create(1.15, 1.0)
	_stones.position = niche + Vector3(0.6, 0.0, 2.2)
	_stones.position.y = d.td.get_height(_stones.position.x, _stones.position.z)
	d.add_child(_stones)


func _leave_her_alone() -> void:
	_truce(false)
	_built_from = clock
	d.send_shaman_away("Studiert die Steine", ARRIVAL - clock)
	_draw_line()
	d.add_objective(GOAL_READY, "Bereite die Verteidigung vor, bis die Wölfin zurück ist, oder geh der Harpie mit Kriegern entgegen")
	d.add_objective(GOAL_FORESTERS, "Besetze beide Förstereien")
	d.set_progress(GOAL_FORESTERS, 0, foresters.size())
	d.add_objective(GOAL_HUTS, "Baue sechs Hütten", true)
	d.set_progress(GOAL_HUTS, 0, HUTS)
	d.say(&"w6_hint_foresters")
	d.say(&"w6_hint_huts")
	d.say(&"w6_hint_early")


## The line on the ground around the foot of the serpentines.
func _draw_line() -> void:
	if not d.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var foot: Vector3 = d.cell_pos(sites["trail_foot"])
	var arc: PackedVector3Array = PackedVector3Array()
	for i in range(0, 41):
		var a: float = deg_to_rad(-20.0 + 220.0 * float(i) / 40.0)
		var at: Vector3 = foot + Vector3(cos(a), 0.0, sin(a)) * LINE_REACH
		if d.nav.is_cell_walkable(d.nav.world_to_cell(at)) and absf(d.td.get_height(at.x, at.z) - foot.y) < 1.5:
			arc.append(at)
	if arc.size() < 2:
		return
	_line = GlowTrail.create(arc, d.td)
	_line.tint(Color(1.0, 0.42, 0.22), Color(1.0, 0.75, 0.35))
	_line.show_between(-10.0, 100.0)
	d.add_child(_line)


# --- 3. Without her -----------------------------------------------------------------------------------

func _tick_build() -> void:
	var left: float = maxf(ARRIVAL - clock, 0.0)
	d.set_shaman_left(left)
	d.set_bar("Die Wölfin studiert die Steine: %s" % clock_text(left),
		(clock - _built_from) / maxf(ARRIVAL - _built_from, 1.0))
	_count_the_work()
	_look_for_the_clump()
	if clock >= ARRIVAL:
		_meet(false)
	elif _line_crossed():
		_meet(true)


func _count_the_work() -> void:
	var manned: int = 0
	for lodge in foresters:
		if MissionDirector.stands(lodge) and lodge.crew_display_filled() > 0:
			manned += 1
	if not d.objective_done(GOAL_FORESTERS):
		d.set_progress(GOAL_FORESTERS, manned, foresters.size())
		if manned == foresters.size():
			d.complete(GOAL_FORESTERS)
	var huts: int = 0
	for b in d.player.buildings:
		if b is Hut and MissionDirector.stands(b) and not b.under_construction:
			huts += 1
	if not d.objective_done(GOAL_HUTS):
		d.set_progress(GOAL_HUTS, mini(huts, HUTS), HUTS)
		if huts >= HUTS:
			d.complete(GOAL_HUTS)


## The trees behind the rocks: a goal of their own once somebody sees them, reached with the
## first one felled.
func _look_for_the_clump() -> void:
	if d.tree_manager == null or d.objective_done(GOAL_CLUMP):
		return
	var clump: Vector3 = d.cell_pos(sites["clump"])
	if d.objective(GOAL_CLUMP) == null:
		if _prey_near(clump, CLUMP_SIGHT) != null:
			d.reveal(clump, WorldKahleHoehe.CLUMP_R + 3.0)
			d.add_objective(GOAL_CLUMP, "Hol dir das Holz hinter den Felsen", true)
			d.say_once(&"w6_clump")
		return
	var standing: int = 0
	for tree in d.tree_manager.trees:
		if is_instance_valid(tree) and MissionDirector.flat_distance(tree.position, clump) < WorldKahleHoehe.CLUMP_R + 2.0:
			standing += 1
	if standing < int(trees.get("clump", 0)):
		d.complete(GOAL_CLUMP)


func _line_crossed() -> bool:
	var foot: Vector3 = d.cell_pos(sites["trail_foot"])
	for u in d.player.units:
		if is_prey(u) and u.unit_kind() != &"brave" and MissionDirector.flat_distance(u.position, foot) <= LINE_REACH:
			return true
	return false


# --- The harpy's march --------------------------------------------------------------------------------

func _tick_march(delta: float) -> void:
	if clock >= RAGE_AT and not raged:
		d.play_cutscene(_rage_steps())
		return
	var camp: Vector3 = d.cell_pos(sites["camp"])
	var foot: Vector3 = d.cell_pos(sites["trail_foot"])
	for i in range(_squads.size()):
		var squad: Dictionary = _squads[i]
		if squad["sent"] == 0 and clock >= squad["leave"]:
			squad["sent"] = 1
			var a: float = TAU * float(i) / float(_squads.size())
			_march(squad["units"], camp + Vector3(cos(a), 0.0, sin(a)) * 9.0)
		elif squad["sent"] == 1 and clock >= squad["onward"]:
			squad["sent"] = 2
			_march(squad["units"], foot + Vector3(float(i % 5) * 4.0 - 8.0, 0.0, 5.0 + float(i % 2) * 3.0))
			if phase == Phase.BUILD and _has_engine(squad["units"]):
				d.say_once(&"w6_engines")
	_see_wait -= delta
	if _see_wait <= 0.0:
		_see_wait = SEE_INTERVAL
		_watch_the_march()


func _has_engine(units: Array[Unit]) -> bool:
	return units.any(func(u: Variant) -> bool: return is_instance_valid(u) and u is CrewedVehicle)


func _march(units: Array[Unit], to: Vector3) -> void:
	var free: Array[Unit] = MissionDirector.living(units)
	if not free.is_empty():
		d.commands.order_move(free, to)


## The player sees them come: the camp and the head of every group on its way.
func _watch_the_march() -> void:
	if phase != Phase.BUILD or not raged:
		return
	d.see(d.cell_pos(sites["camp"]), 16.0, SEE_INTERVAL + THINK_INTERVAL)
	var seen: Array[Vector3] = [d.cell_pos(sites["camp"])]
	for squad in _squads:
		var men: Array[Unit] = MissionDirector.living(squad["units"])
		if squad["sent"] == 0 or men.is_empty():
			continue
		var at: Vector3 = men[0].position
		if seen.all(func(p: Vector3) -> bool: return MissionDirector.flat_distance(p, at) > 10.0):
			seen.append(at)
			d.see(at, 11.0, SEE_INTERVAL + THINK_INTERVAL)


## She waits in vain at the edge above the ramp.
func _rage_steps() -> Array:
	var s: Shaman = harpy.shaman()
	var at: Vector3 = s.position if s != null else d.cell_pos(sites["gate"])
	return [
		{"call": func() -> void:
			raged = true
			d.see(at, 18.0, 14.0)},
		{"cam": at, "boom": 30.0, "time": 1.6, "yaw": -0.6},
		{"cam": at, "boom": NEAR_WOLF + 1.0, "time": 1.8, "yaw": -0.6},
		{"say": &"w6_rage"},
		{"wait": 0.4},
	]


# --- 4. The talk ------------------------------------------------------------------------------------------

## The harpy stands before the settlement and the wolf steps out, at the end of the clock or because
## warriors went to meet her.
func _meet(too_early: bool) -> void:
	phase = Phase.TALK
	early = too_early
	d.drop_waiting_lines()   # hints for the time before
	if _line != null:
		_line.queue_free()
		_line = null
	d.clear_bar()
	d.complete(GOAL_READY)
	var steps: Array = [] if raged else _rage_steps()
	var niche: Vector3 = d.cell_pos(sites["niche"])
	var hers: Vector3 = _harpy_stand()
	var ours: Vector3 = _wolf_stand(hers)
	var middle: Vector3 = hers.lerp(ours, 0.5)
	var at_wolf: Dictionary = {"cam": ours, "boom": NEAR_WOLF, "time": 1.0, "yaw": MissionDirector.look_yaw(hers, ours, 25.0)}
	var at_harpy: Dictionary = {"cam": hers, "boom": NEAR_WOLF, "time": 1.0, "yaw": MissionDirector.look_yaw(ours, hers, -25.0)}
	steps.append_array([
		{"call": func() -> void:
			_truce(true)
			d.call_shaman_back(niche + Vector3(0.0, 0.0, -1.0))
			_set_up_army(hers)
			d.see(middle, 30.0, 60.0)},
		{"cam": niche, "boom": NEAR_WOLF + 1.0, "time": 1.8, "yaw": 0.0},
		{"say": &"w6_back_1"},
		{"say": &"w6_back_2"},
		{"call": func() -> void:
			if d.shaman() != null:
				_put(d.shaman(), ours)
				_face(d.shaman(), hers)
			_face(harpy.shaman(), ours)},
		{"cam": middle, "boom": 34.0, "time": 0.01, "yaw": 0.0},   # a cut: she does not vanish from the niche
		{"wait": 1.8},
		at_wolf, {"say": &"w6_talk_1"},
		at_harpy, {"say": &"w6_talk_2"}, {"say": &"w6_talk_3"},
		at_wolf, {"say": &"w6_talk_4"},
		at_harpy, {"say": &"w6_talk_5"},
		{"call": _hush},
		{"call": _step_back},
		{"cam": ours, "track": func() -> Vector3: return d._return_target(), "boom": 12.0, "time": 1.0,
			"yaw": MissionDirector.look_yaw(hers, ours, 25.0)},
		{"wait": STEP_BACK - 1.0},
		{"call": _start_battle},
	])
	d.play_cutscene(steps)


func _harpy_stand() -> Vector3:
	var at: Array[Vector3] = _spots(sites["line"] + Vector2i(-2, 4), 1, 1, 10)
	return at[0] if not at.is_empty() else d.cell_pos(sites["line"])


## In the western gap, ten metres before the harpy or a little more.
func _wolf_stand(hers: Vector3) -> Vector3:
	var gap: Vector3 = d.cell_pos(sites["gap_west"])
	var way: Vector3 = hers + (gap - hers).normalized() * minf(MissionDirector.flat_distance(gap, hers), 11.0)
	var at: Array[Vector3] = _spots(d.nav.world_to_cell(way), 1, 1, 8)
	return at[0] if not at.is_empty() else gap


## All that is left of her army stands behind her, wherever it was: the engines first, for they
## need the room.
func _set_up_army(stand: Vector3) -> void:
	var foot: Vector2i = sites["trail_foot"]
	var front: float = stand.z + 1.0
	var behind: Callable = func(cell: Vector2i) -> bool:
		return float(cell.y) < front and float(cell.x) > stand.x - 14.0
	var taken: Array[Vector2i] = [d.nav.world_to_cell(stand)]
	var places: Array[Vector3] = _spots(foot + Vector2i(12, 4), engines.size(), 6, 22, behind, taken)
	for i in range(engines.size()):
		var engine: Variant = engines[i]
		if not MissionDirector.is_alive(engine) or i >= places.size():
			continue
		d.bring_back(engine, places[i])
		engine.order_move(places[i])
		for man in engine.crew:
			if MissionDirector.is_alive(man) and man.siege_boarded:
				d.bring_back(man, engine.crew_slot_position(man))
		# Nobody stands between the wheels.
		taken.append_array(MissionDirector.ring_cells(d.nav.world_to_cell(places[i]), 1))
	var men: Array[Unit] = []
	for u in MissionDirector.living(army):
		if u.siege_engine == null:
			men.append(u)
	var spots: Array[Vector3] = _spots(foot + Vector2i(0, 5), men.size(), 2, 24, behind, taken)
	if spots.size() < men.size():
		spots.append_array(_spots(foot + Vector2i(0, 5), men.size() - spots.size(), 1, 24, behind, taken))
	for i in range(mini(men.size(), spots.size())):
		_put(men[i], spots[i])
	if harpy.shaman() != null:
		_put(harpy.shaman(), stand)


# --- 5. The battle ------------------------------------------------------------------------------------------

## Where she waits for the attack, among her people.
func _behind_the_lines() -> Vector3:
	var at: Array[Vector3] = _spots(sites["circle"] + Vector2i(-4, -8), 1, 1, 12)
	return at[0] if not at.is_empty() else d.cell_pos(sites["hollow"])


## The harpy has given the order: the wolf turns and runs, still in the truce.
func _step_back() -> void:
	if d.shaman() != null:
		d.commands.order_move([d.shaman()] as Array[Unit], _behind_the_lines())


func _start_battle() -> void:
	phase = Phase.BATTLE
	# Nobody has to die in the middle of a scene: only when it was skipped is she there at once.
	if d.shaman() != null and harpy.shaman() != null \
			and d.shaman_distance(harpy.shaman().position) < STEP_BACK_GAP:
		_put(d.shaman(), _behind_the_lines())
	_truce(false)
	d.add_objective(GOAL_BATTLE, "Schlag den Angriff der Harpie zurück")
	_peak = maxi(MissionDirector.living(army).size(), 1)
	harpy.post = harpy.shaman().position if harpy.shaman() != null else Vector3.INF
	harpy.fight()
	# Both gaps at once, the engines through the wider one behind the first wave.
	var west: Array[Unit] = []
	var east: Array[Unit] = []
	for u in _on_foot():
		(west if west.size() <= east.size() else east).append(u)
	var hollow: Vector3 = d.cell_pos(sites["hollow"])
	for wing in [[west, "gap_west"], [east, "gap_east"]]:
		d.commands.order_move(wing[0], d.cell_pos(sites[wing[1]]), false, true)
		d.commands.order_move(wing[0], hollow, true, true)
	_order = ORDER_INTERVAL


## Her living soldiers without the crews.
func _on_foot() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in MissionDirector.living(army):
		if u.siege_engine == null and u.in_world:
			out.append(u)
	return out


## She fell and stands at the circle again. True in the moment she is back.
func _watch_the_circle() -> bool:
	if d.shaman() == null:
		_was_dead = true
	elif _was_dead:
		_was_dead = false
		d.say_once(&"w6_reborn")
		return true
	return false


func _tick_battle(delta: float) -> void:
	_watch_the_circle()
	var men: Array[Unit] = MissionDirector.living(army)
	d.set_bar("Kämpfer der Harpie: %d" % men.size(), float(men.size()) / float(_peak))
	if _rout >= 0.0:
		_rout += delta
		if _rout >= ROUT_TIME:
			if d.shaman() != null:
				_battle_won()
			else:
				d.set_bar("Der Steinkreis ruft die Wölfin zurück", 1.0)
		return
	if men.size() <= ROUT_LEFT:
		_run_for_it(men)
		return
	_order -= delta
	if _order > 0.0:
		return
	_order = ORDER_INTERVAL
	_lead_army()


## Whoever stands about goes for the nearest of the player's people, or else for a building; the
## harpy stays with the bulk of the wing beside her.
func _lead_army() -> void:
	var men: Array[Unit] = _on_foot()
	for engine in engines:
		if MissionDirector.is_alive(engine) and engine.tribe_id == ENEMY and not engine.is_neutral() \
				and engine.state == Unit.State.IDLE:
			d.commands.order_move([engine] as Array[Unit], d.cell_pos(sites["hollow"]), false, true)
	if men.is_empty():
		return
	var idle: Array[Unit] = men.filter(func(u: Unit) -> bool: return u.state == Unit.State.IDLE)
	if harpy.shaman() != null:
		harpy.post = _thick_of_it(men, harpy.shaman().position)
	if not idle.is_empty():
		_send_against(idle, _prey_near(idle[0].position, INF))


## `idle` go for `prey`, without one for the nearest of the player's buildings. False: neither.
func _send_against(idle: Array[Unit], prey: Unit) -> bool:
	if prey != null:
		d.commands.order_move(idle, prey.position, false, true)
		return true
	var target: Building = null
	var from: Vector3 = idle[0].position
	for b in d.player.buildings:
		if MissionDirector.stands(b) and b.is_attackable() and (target == null
				or MissionDirector.flat_distance(b.center_world(), from) < MissionDirector.flat_distance(target.center_world(), from)):
			target = b
	if target != null:
		d.commands.order_attack_building(idle, target)
	return target != null


## Where most of `men` are together, not too far from `near`.
func _thick_of_it(men: Array[Unit], near: Vector3) -> Vector3:
	var best: Vector3 = near
	var best_score: float = -INF
	for u in men:
		var score: float = -MissionDirector.flat_distance(u.position, near) / 2.0
		for other in men:
			if MissionDirector.flat_distance(u.position, other.position) <= 12.0:
				score += 1.0
		if score > best_score:
			best_score = score
			best = u.position
	return best


## The last few run for the serpentines, and she flies home.
func _run_for_it(men: Array[Unit]) -> void:
	_rout = 0.0
	harpy.leave()
	for u in men:
		if u.in_world:
			d.commands.order_move([u] as Array[Unit], d.cell_pos(sites["trail_top"]))   # off their engines too


func _battle_won() -> void:
	phase = Phase.DEER
	d.complete(GOAL_BATTLE)
	d.clear_bar()
	d.drop_waiting_lines()
	# What was not finished before the battle no longer matters.
	for id in [GOAL_FORESTERS, GOAL_HUTS, GOAL_CLUMP]:
		if not d.objective_done(id):
			d.drop_objective(id)
	var hollow: Vector3 = d.cell_pos(sites["hollow"])
	var gate: Vector3 = d.cell_pos(sites["gate"])
	var camp: Vector3 = d.cell_pos(sites["camp"])
	var towers: Vector3 = d.cell_pos(sites["tower_1"]).lerp(d.cell_pos(sites["tower_2"]), 0.5)
	var at_wolf: Callable = func() -> Vector3: return d._return_target()
	# From a side where no tree stands before the deer.
	var deer_yaw: float = d.open_yaw(_deer_spot(), 0.3)
	d.play_cutscene([
		{"call": _gather},
		{"cam": hollow, "boom": 40.0, "time": 2.0, "yaw": 0.0},
		{"say": &"w6_won"},
		{"call": _next_army},
		{"call": _hush},
		{"cam": gate, "boom": 34.0, "time": 0.01, "yaw": -0.5},
		{"cam": gate.lerp(d.cell_pos(sites["ramp_foot"]), 0.5), "boom": 30.0, "time": 3.4, "yaw": -0.5},
		{"cam": camp, "boom": 34.0, "time": 0.01, "yaw": 0.0},
		{"say": &"w6_next"},
		{"call": _hush},
		{"call": _clear_the_way},
		# She tries to jump.
		{"cam": hollow, "track": at_wolf, "boom": NEAR_WOLF + 2.0, "time": 0.01, "yaw": -0.4},
		{"wait": 0.7},
		{"call": _light_up.bind(0.45, true)},
		{"wait": 1.1},
		{"flash": 0.4},
		{"call": _light_out},
		{"cam": towers, "boom": 24.0, "time": 0.01, "yaw": -PI * 0.5},
		{"say": &"w6_stuck"},
		{"call": _hush},
		# A moment of quiet, then somebody looks at her.
		{"cam": hollow, "track": at_wolf, "boom": NEAR_WOLF + 1.0, "time": 0.01, "yaw": deer_yaw},
		{"wait": 2.0},
		{"call": _deer_appears},
		{"cam": hollow, "track": func() -> Vector3: return guide.animal.position if guide != null else d._return_target(),
			"boom": 9.0, "time": 2.4, "yaw": deer_yaw},
		{"wait": 0.8},
		{"say": &"w6_deer"},
		{"call": _follow_the_deer},
	])


# --- 6. The deer ------------------------------------------------------------------------------------------------

## Everybody who is not in a building, on an engine or in the foresters' service.
func _free_people() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in followers():
		if u.in_world and u.can_take_orders() and u.siege_engine == null and u.garrison_target == null \
				and u.state != Unit.State.TRAIN and u.get("forester_home") == null:
			out.append(u)
	return out


## They run to the circle, away from where the deer will stand.
func _gather() -> void:
	var people: Array[Unit] = _free_people()
	if not people.is_empty():
		d.commands.order_move(people, d.cell_pos(sites["circle"] + GATHER_EAST))


## Out of the picture: whoever has not made it yet and would stand between her and the deer.
func _clear_the_way() -> void:
	var wolf: Vector3 = _wolf_at_the_circle()
	var deer: Vector3 = _deer_spot()
	var late: Array[Unit] = []
	for u in _free_people():
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(u.position, wolf, deer)
		if MissionDirector.flat_distance(u.position, near) < DEER_ROOM:
			late.append(u)
	var spots: Array[Vector3] = _spots(sites["circle"] + GATHER_EAST, late.size(), 1, 14, func(cell: Vector2i) -> bool:
		return cell.x > (sites["circle"] as Vector2i).x + 2)
	for i in range(mini(late.size(), spots.size())):
		_put(late[i], spots[i])


## Where she stands after the battle, west of the circle.
func _wolf_at_the_circle() -> Vector3:
	var at: Array[Vector3] = _spots(sites["circle"] + Vector2i(-5, 3), 1, 1, 12)
	return at[0] if not at.is_empty() else d.cell_pos(sites["circle"])


func _deer_goal() -> Vector3:
	return d.cell_pos(sites["totem"] + Vector2i(5, 3))


## Where the deer will appear on the way to the totem.
func _deer_spot() -> Vector3:
	var wolf: Vector3 = _wolf_at_the_circle()
	var way: PackedVector3Array = d.nav.find_path(wolf, _deer_goal())
	return MissionDirector.along_path(way, DEER_LEAD) if way.size() > 1 else wolf


## The first raid stands in the camp, the second leaves the gate; the wolf stands in the settlement
## with the stones, wherever the battle left her.
func _next_army() -> void:
	for u in MissionDirector.living(army):
		if u.siege_engine == null:
			d.dismiss(u)
	if d.shaman() != null:
		_put(d.shaman(), _wolf_at_the_circle())
	_stones.visible = false   # she carries them
	_spawn_raid(sites["camp"], _next_raid())
	var column: Array[Unit] = _spawn_raid(sites["gate"], _next_raid())
	d.commands.order_move(column, d.cell_pos(sites["ramp_foot"]))
	d.see(d.cell_pos(sites["gate"]), 26.0, 14.0)
	d.see(d.cell_pos(sites["ramp_foot"]), 24.0, 14.0)
	d.see(d.cell_pos(sites["camp"]), 20.0, 30.0)


## The line on the screen goes before the picture does.
func _hush() -> void:
	d.line_cleared.emit()


func _light_up(share: float, torn: bool) -> void:
	var wolf: Unit = d.shaman()
	if wolf == null or not d.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	if _light == null:
		_light = JumpLight.create(wolf.position)
		d.add_child(_light)
	_light.position = wolf.position
	_light.power = share
	_light.torn = torn


func _light_out() -> void:
	if _light != null:
		_light.queue_free()
		_light = null


func _deer_appears() -> void:
	guide = MissionGuide.create(d, Animal.Kind.DEER, _deer_goal(), DEER_LEAD)
	if guide != null:
		d.see(guide.animal.position, 10.0, 12.0)


func _follow_the_deer() -> void:
	d.add_objective(GOAL_DEER, "Folge dem Reh")
	if guide == null:
		d.set_marker(d.cell_pos(sites["totem"]))   # no animals in this match
	for i in range(raiders.size()):
		if MissionDirector.is_alive(raiders[i]):
			_send_raider(raiders[i], i)
	_raid_wait = RAID_EVERY


func _tick_deer() -> void:
	if _watch_the_circle() and guide != null:
		guide.behind = 0.0   # the trail glows from the circle again
	if d.shaman() == null:
		return
	if guide != null:
		var gap: float = d.shaman_distance(guide.animal.position)
		d.see(guide.animal.position, 8.0, THINK_INTERVAL * 3.0)
		if gap > DEER_LOST:
			d.set_marker(guide.animal.position)
		elif gap < Balance.MISSION_GUIDE_LEAD:
			d.clear_marker()
	if d.shaman_distance(d.cell_pos(sites["totem"])) <= TOTEM_REACH or (guide != null and guide.is_there):
		_reach_totem()


# --- The raids ----------------------------------------------------------------------------------------------------

## How many the next raid counts.
func _next_raid() -> int:
	raids += 1
	return mini(RAID_FIRST + RAID_MORE * (raids - 1), RAID_MAX)


func _spawn_raid(cell: Vector2i, count: int) -> Array[Unit]:
	var out: Array[Unit] = []
	for at in _spots(cell, count, 1, 14):
		out.append(d.unit_manager.spawn_unit(FIREWARRIOR_SCENE if out.size() % 3 == 2 else WARRIOR_SCENE, ENEMY, at))
	raiders.append_array(out)
	return out


## The long way by the camp and the serpentines, one after the other through either gap.
func _send_raider(u: Unit, number: int) -> void:
	var one: Array[Unit] = [u]
	var camp: Vector3 = d.cell_pos(sites["camp"])
	var waiting: bool = MissionDirector.flat_distance(u.position, camp) < 30.0
	if not waiting:
		d.commands.order_move(one, camp)
	d.commands.order_move(one, d.cell_pos(sites["trail_foot"]), not waiting)
	@warning_ignore("integer_division")
	d.commands.order_move(one, d.cell_pos(sites["gap_west" if (number / 3) % 2 == 0 else "gap_east"]), true, true)
	d.commands.order_move(one, d.cell_pos(sites["hollow"]), true, true)


func _tick_raids(delta: float) -> void:
	raiders = MissionDirector.living(raiders)
	_raid_wait -= delta
	if _raid_wait <= 0.0:
		_raid_wait = RAID_EVERY
		if raiders.size() < RAIDERS_MAX:
			_raid_left = _next_raid()
	_raid_gap -= delta
	if _raid_left > 0 and _raid_gap <= 0.0:
		# In small groups: every route is planned across the whole map.
		_raid_gap = GROUP_GAP
		var group: Array[Unit] = _spawn_raid(sites["gate"], mini(_raid_left, GROUP))
		_raid_left = 0 if group.is_empty() else _raid_left - group.size()
		for i in range(group.size()):
			_send_raider(group[i], i)
	_see_wait -= delta
	if _see_wait <= 0.0:
		_see_wait = SEE_INTERVAL
		_watch_the_raids()
	_order -= delta
	if _order <= 0.0:
		_order = ORDER_INTERVAL
		_lead_raiders()


## The player sees them come: whoever leads a cluster on the way.
func _watch_the_raids() -> void:
	var foot: Vector3 = d.cell_pos(sites["trail_foot"])
	var seen: Array[Vector3] = []
	for u in raiders:
		if MissionDirector.flat_distance(u.position, foot) < 25.0:
			d.say_once(&"w6_raid")
		if seen.all(func(p: Vector3) -> bool: return MissionDirector.flat_distance(p, u.position) > 12.0):
			seen.append(u.position)
			d.see(u.position, 11.0, SEE_INTERVAL + THINK_INTERVAL)


## While one of her people lives they stay with the settlement; after that they come for her.
func _lead_raiders() -> void:
	var idle: Array[Unit] = raiders.filter(func(u: Unit) -> bool: return u.state == Unit.State.IDLE and u.in_world)
	if idle.is_empty():
		return
	var people: Array[Unit] = followers()
	var prey: Unit = null
	for u in people:
		if is_prey(u) and (prey == null or MissionDirector.flat_distance(u.position, idle[0].position)
				< MissionDirector.flat_distance(prey.position, idle[0].position)):
			prey = u
	var wolf: Unit = d.shaman()
	if prey == null and people.is_empty() and wolf != null and is_prey(wolf):
		prey = wolf
	_send_against(idle, prey)


# --- 7. The totem -----------------------------------------------------------------------------------------------------

## South of the totem, she and the stones side by side.
func _stand() -> Vector3:
	return d.cell_pos(sites["totem"] + Vector2i(1, 4))


func _reach_totem() -> void:
	phase = Phase.TOTEM
	d.complete(GOAL_DEER)
	d.clear_marker()
	var middle: Vector3 = d.cell_pos(sites["totem"])
	var stand: Vector3 = _stand()
	d.play_cutscene([
		{"call": func() -> void:
			d.reveal(middle, 14.0)
			_come_to_the_totem()},
		{"cam": middle, "boom": 24.0, "time": 1.8, "yaw": 0.0},
		{"cam": stand, "boom": 9.0, "time": 2.2, "yaw": 0.35},
		{"say": &"w6_totem"},
		{"call": _begin_gathering},
	])


func _come_to_the_totem() -> void:
	if guide != null and guide.trail != null:
		guide.trail.queue_free()
		guide.trail = null
	if d.shaman() != null:
		d.commands.order_move([d.shaman()] as Array[Unit], _stand())
	_stones.scale = Vector3.ONE * 1.15
	_stones.position = d.cell_pos(sites["totem"] + Vector2i(-2, 4))
	_stones.visible = true
	# It carries only her: whoever came along goes back to the others.
	var back: Array[Unit] = []
	for u in followers():
		if u.in_world and MissionDirector.flat_distance(u.position, d.cell_pos(sites["totem"])) < COMPANIONS_REACH:
			back.append(u)
	if not back.is_empty():
		d.commands.order_move(back, d.cell_pos(sites["hollow"]))


func _begin_gathering() -> void:
	d.add_objective(GOAL_POWER, "Sammle am Totem Kraft für den langen Sprung")
	d.say(&"w6_hint_power")
	_show_power(true)


## What a second at the totem brings: the whole income of her people, whatever the foresters
## and the spells take of it, and the totem's share.
func power_rate() -> float:
	return d.player.mana_rate() + TOTEM_POWER


func _tick_totem(delta: float) -> void:
	_watch_the_circle()
	var here: bool = d.shaman_distance(d.cell_pos(sites["totem"])) <= TOTEM_REACH
	if here:
		power = minf(power + power_rate() * delta, POWER_NEEDED)
		d.clear_marker()
		_light_up(power / POWER_NEEDED, false)
		if power >= POWER_NEEDED * 0.5 and not followers().is_empty():
			d.say_once(&"w6_go")
	else:
		d.set_marker(d.cell_pos(sites["totem"]))
		_light_out()
	_show_power(here)
	if power >= POWER_NEEDED:
		_jump()


func _show_power(here: bool) -> void:
	d.set_bar(("Kraft für den langen Sprung: %d von %d" if here else "Geh zurück zum Totem: %d von %d")
		% [int(power), int(POWER_NEEDED)], power / POWER_NEEDED)


# --- 8. The jump ---------------------------------------------------------------------------------------------------------

func _jump() -> void:
	phase = Phase.JUMP
	d.complete(GOAL_POWER)
	d.clear_bar()
	d.clear_marker()
	var stand: Vector3 = _stand()
	var hollow: Vector3 = d.cell_pos(sites["hollow"])
	var stones: Vector3 = _stones.position
	d.play_cutscene([
		{"call": _last_army},
		{"flash": 0.4},
		{"cam": hollow + Vector3(-6.0, 0.0, -8.0), "boom": 38.0, "time": 0.01, "yaw": 0.0},
		{"cam": hollow, "boom": 58.0, "time": FALL_DELAY + FALL_TIME, "yaw": 0.0},
		{"wait": 1.0},
		{"call": _nobody_left},
		{"cam": stand, "boom": NEAR_WOLF, "time": 0.01, "yaw": MissionDirector.look_yaw(hollow, stand, -50.0)},
		{"say": &"w6_fall"},
		{"call": _hush},
		# With the stones it does not work.
		{"cam": stand.lerp(stones, 0.4), "boom": 11.0, "time": 1.2, "yaw": 0.0},
		{"call": _light_up.bind(1.0, true)},
		{"wait": 1.3},
		{"say": &"w6_pull"},
		{"flash": 0.4},
		{"call": _light_out},
		{"cam": stand, "boom": NEAR_WOLF, "time": 0.8, "yaw": 0.3},
		{"say": &"w6_leave"},
		{"call": _hush},
		{"call": _light_up.bind(1.0, false)},
		{"cam": stand, "boom": 15.0, "time": 1.4, "yaw": 0.0},
		{"flash": 0.8},
		{"call": _gone},
		{"wait": 1.2},
		{"flash": 0.3},
		{"call": _harpy_at_the_stones},
		{"cam": stones + Vector3(-2.0, 0.0, 0.0), "boom": 14.0, "time": 0.01, "yaw": 0.35},
		{"cam": stones + Vector3(-1.6, 0.0, 0.0), "boom": NEAR_WOLF + 1.0, "time": 2.4, "yaw": 0.35},
		{"say": &"w6_end"},
		{"wait": 0.6},
		{"call": func() -> void:
			phase = Phase.DONE
			d.win("Die Wölfin ist entkommen. Allein.")},
	], false, false)


## Everything the harpy has left comes down on the settlement. At the totem nobody disturbs her.
func _last_army() -> void:
	var middle: Vector3 = d.cell_pos(sites["totem"])
	d.see(d.cell_pos(sites["hollow"]), 48.0, 40.0)
	d.see(middle, 20.0, 60.0)
	_light_out()
	var wolf: Unit = d.shaman()
	if wolf != null:
		wolf.at_mercy = true   # out of everybody's reach until she is gone
		wolf._sync_soa_flags()
		_put(wolf, _stand())
		_face(wolf, d.cell_pos(sites["hollow"]))
	raiders = MissionDirector.living(raiders)
	_spawn_raid(sites["line"], maxi(LAST_ARMY - raiders.size(), 0))
	var hollow: Vector2i = sites["hollow"]
	# They are through both gaps already and among the first huts.
	var places: Array[Vector3] = _spots(hollow + Vector2i(-17, -15), ceili(raiders.size() * 0.5), 2, 12)
	places.append_array(_spots(hollow + Vector2i(15, -17), raiders.size() - places.size(), 2, 12))
	for i in range(mini(raiders.size(), places.size())):
		_put(raiders[i], places[i])
	d.commands.order_move(raiders, d.cell_pos(hollow), false, true)
	# Whoever was elsewhere dies with the others.
	var stray: Array[Unit] = followers().filter(func(u: Unit) -> bool:
		return u.in_world and MissionDirector.flat_distance(u.position, d.cell_pos(hollow)) > WorldKahleHoehe.HOLLOW_R + 8.0)
	var room: Array[Vector3] = _spots(hollow, stray.size(), 1, 16)
	for i in range(mini(stray.size(), room.size())):
		_put(stray[i], room[i])
	_falling.clear()
	_falling.append_array(followers())
	for b in d.player.buildings:
		if MissionDirector.stands(b) and b.is_attackable():
			_falling.append(b)
	# From the gaps in the north to the last ones in the south.
	_falling.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.z < b.position.z)
	_fall_all = _falling.size()
	_fall_clock = -FALL_DELAY


## Whatever the fight brings: in FALL_TIME the settlement is no more, a little at a time. Where the
## fight is quicker the script waits.
func _tick_fall(delta: float) -> void:
	_fall_clock += delta
	_falling = _falling.filter(func(it: Variant) -> bool:
		return is_instance_valid(it) and (MissionDirector.stands(it) if it is Building else MissionDirector.is_alive(it)))
	var left: int = ceili(float(_fall_all) * (1.0 - maxf(_fall_clock, 0.0) / FALL_TIME))
	while _falling.size() > maxi(left, 0):
		_fell(_falling.pop_front())


func _fell(it: Variant) -> void:
	if not is_instance_valid(it):
		return
	if it is Building:
		if MissionDirector.stands(it):
			it.take_damage(it.health)
	elif MissionDirector.is_alive(it):
		it.garrison_housed = false
		it.take_damage(it.max_health * 100)


func _nobody_left() -> void:
	for it: Variant in _falling:
		_fell(it)
	_falling.clear()
	for u in followers():   # out of a hut that fell last
		_fell(u)


func _gone() -> void:
	if guide != null:
		guide.remove()
		guide = null
	d.take_out(d.shaman())
	_light_out()


## Some time later. She has what she wanted.
func _harpy_at_the_stones() -> void:
	var stones: Vector2i = sites["totem"] + Vector2i(-2, 4)
	var taken: Array[Vector2i] = [stones]
	var at: Array[Vector3] = _spots(stones + Vector2i(-3, 1), 1, 2, 4, Callable(), taken)
	if not at.is_empty():
		harpy.fetch(at[0])
		_face(harpy.shaman(), d.cell_pos(stones))
	var guard: Array[Unit] = MissionDirector.living(raiders).slice(0, 6)
	var spots: Array[Vector3] = _spots(stones + Vector2i(-7, 1), guard.size(), 2, 9, Callable(), taken)
	for i in range(mini(guard.size(), spots.size())):
		_put(guard[i], spots[i])
		_face(guard[i], d.cell_pos(stones))
