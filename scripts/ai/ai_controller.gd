class_name AIController extends Node

## Skirmish AI (phase 7): drives ONE AI tribe, one instance per tribe (child
## of Main). Ticks once per second; every action goes through TribeCommands —
## the same validated API the player UI uses, so the AI plays by identical
## rules (no cheats, enforced architecturally).
##
## The state machine transitions live in AIState (pure, tested headless);
## this node builds the snapshots and executes the per-state behaviour.

## Read model of the own tribe for exactly ONE tick_ai(): filled by two passes
## (units, buildings) and handed to every subroutine as a PARAMETER, so no
## routine can accidentally read a stale cache from a previous tick. Before this
## the controller rebuilt up to 17 of these lists per tick (the train batch alone
## re-scanned the buildings up to nine times), which is what put the 1-Hz tick on
## the frame budget in the late game.
##
## Object REFERENCES are cached for everything that mutates during the tick
## (foresters, workshops, towers, depots — their slot counts are still read live
## off the cached object); only values that cannot change within one tick are
## cached as scalars.
## Per-site bookkeeping for the build crews (10g). Keyed by INSTANCE ID, never by
## reference — a scrapped site must not be kept alive by this dictionary — and
## rebuilt from cache.sites on every tick, so it cannot leak: at most
## AI_MAX_PARALLEL_SITES entries exist at any time.
class SiteNote extends RefCounted:
	## Tick from which the site first looked hand-starved; -1 while it is staffed.
	var unsupplied_since: int = -1
	## Tick until which staffing skips this site (an order_build that assigned
	## nobody means the braves we had cannot serve it — do not retry every second).
	var retry_until: int = -1
	## Consecutive guard runs that judged this site cut off (10g Teil 2).
	var strikes: int = 0
	## Cut off WITH a build stage: hands off, let the construction decay clear it.
	var abandoned: bool = false


class TickCache extends RefCounted:
	# --- units ---
	var population: int = 0
	var brave_count: int = 0
	var braves_in_training: int = 0
	var army_count: int = 0
	## StringName -> int for warrior/stag_warrior/firewarrior/preacher.
	var kind_counts: Dictionary = {}
	var shaman_alive: bool = false
	var army: Array[Unit] = []
	var total_firewarriors: int = 0
	var understaffed_airships: Array[Unit] = []
	## Own living golems (all three kinds) — AIGolems lets them sit and stand (2026-11-21).
	var golems: Array[Unit] = []
	## Living own angel golems among `golems` (2026-12-21: she lives on sacrifices).
	var angels: int = 0
	## Own GROUND vehicles (siege / fire ram) — 10g Teil 3 fills their crews.
	var ground_vehicles: Array[Unit] = []
	## Usable workshops whose exit a finished vehicle blocks (Workshop.exit_blocked).
	var blocked_shops: Array[Building] = []
	# --- buildings ---
	var usable_huts: int = 0
	var huts: Array[Building] = []
	## Braves per minute the usable huts COULD deliver with their current crew —
	## Hut.potential_growth_per_minute(), i.e. crew size and upgrade stage but
	## deliberately NOT the tribe-wide housing/unit caps. Those caps are temporary,
	## and counting them made the stream read 0 exactly when the tribe had the most
	## braves: the camp targets then collapsed to one per kind and the build order
	## kept stamping out workshops (measured: pop 205 with 1/1/1 camps and SEVEN
	## workshops). The camp targets come from THIS, not from the hut count — a camp
	## trains one unit at a time, so throughput is the limit (10g).
	var brave_stream: float = 0.0
	## Kind identifier -> planned count (construction sites INCLUDED).
	var planned: Dictionary = {}
	var housing_capacity: int = 0
	## Kind identifier -> the usable TrainingBuilding with the shortest queue.
	var camps_by_kind: Dictionary = {}
	## Kind identifier -> every usable TrainingBuilding of that kind (2026-11-23:
	## the batch spreads over all of them, each capped at AI_TRAIN_QUEUE_PER_CAMP).
	var camp_lists: Dictionary = {}
	var foresters: Array[Building] = []
	var workshops: Array[Building] = []
	## Usable training halls (technicians for the wharf, 2026-12-11).
	var training_halls: Array[Building] = []
	## Technicians on their way to or inside a training hall.
	var technicians_in_training: int = 0
	## Usable ritual chambers (fox mage, phase 10n) and the braves queued in them.
	var ritual_chambers: Array[Building] = []
	var ritual_queued: int = 0
	## Braves _tick_train sent off THIS tick: still braves on their way, so the
	## ritual tick must not count them as surplus a second time.
	var sent_to_training: int = 0
	var towers: Array[Building] = []
	var depots: Array[Building] = []
	var planned_racks: Array[Building] = []
	var damaged: Array[Building] = []
	var upgrades: Array[Building] = []
	var repairs_active: int = 0
	## Usable sawmills (Paket 2; also listed in `workshops` for staffing and supply).
	var sawmills: Array[Building] = []
	## Board building sites (verstärkter Wachturm under construction).
	var board_sites: Array[Building] = []
	## Usable steam tank factories (Paket 3; also in `workshops`): they eat boards.
	var steam_factories: Array[Building] = []
	## Depots far enough from the base to count as forward racks (the crews
	## deliver there instead of walking the whole way home).
	var forward_depots: Array[Building] = []
	var sites: Array[Building] = []
	var stalled_sites: Array[Building] = []

	## Idle pools are CONSUMED, not just read: _staff_foresters sends braves away
	## and _tick_train reads the same cache right after. Each entry is re-checked
	## for State.IDLE on the way out (O(1)) so braves another system pulled out
	## meanwhile — the BuildingManager's worker recruiting between ticks, hut
	## auto-manning — are skipped instead of being ordered around twice.
	var _idle_braves: Array[Unit] = []
	var _idle_fw: Array[Unit] = []
	## Idle warriors (10g Teil 3): vehicle crews come from the military first, and
	## there was no warrior pool at all before — only _idle_fw.
	var _idle_warriors: Array[Unit] = []
	## Idle technicians (2026-12-11): the wharf takes only them.
	var _idle_technicians: Array[Unit] = []

	static func _take(pool: Array[Unit], count: int) -> Array[Unit]:
		var out: Array[Unit] = []
		while out.size() < count and not pool.is_empty():
			var unit: Unit = pool.pop_back()
			if Brave.is_free_worker(unit):
				out.append(unit)
		return out

	static func _left(pool: Array[Unit]) -> int:
		var count: int = 0
		for unit in pool:
			if Brave.is_free_worker(unit):
				count += 1
		return count

	## Pops up to `count` braves that are STILL idle and marks them consumed.
	func take_idle(count: int) -> Array[Unit]:
		return _take(_idle_braves, count)

	func take_idle_technicians(count: int) -> Array[Unit]:
		return _take(_idle_technicians, count)

	func idle_left() -> int:
		return _left(_idle_braves)

	## Pops up to `count` still-idle braves NEAREST to `site`, skipping any the
	## site's approach island does not accept (10g).
	##
	## Nearest-first matters: the old expansion escort handed out whatever
	## pop_back() returned, and a brave 80 m away spends 20 s walking at
	## BRAVE_SPEED before it touches the plot. The island prefilter keeps
	## TribeCommands.order_build from silently dropping braves we already consumed.
	##
	## The `job == null` check is a documented invariant, not a real filter: an
	## IDLE brave always has job == null, because both Brave._tick_job and
	## _stop_all() call _interrupt_tasks() BEFORE going idle. It costs one
	## comparison and states at the point of use why this cannot steal a worker
	## off another site.
	func take_idle_for(site: Building, count: int, max_dist: float) -> Array[Unit]:
		var out: Array[Unit] = []
		if count <= 0 or site == null or not is_instance_valid(site):
			return out
		var target: Vector3 = site.delivery_point()
		var max_sq: float = max_dist * max_dist
		var ranked: Array = []
		for unit in _idle_braves:
			if not Brave.is_free_worker(unit):
				continue
			if (unit as Brave).job != null:
				continue
			var d: float = unit.position.distance_squared_to(target)
			if d > max_sq or not site.worker_can_reach(unit.position):
				continue
			ranked.append([d, unit])
		ranked.sort_custom(func(a: Array, b: Array) -> bool:
			return float(a[0]) < float(b[0]))
		for entry in ranked:
			if out.size() >= count:
				break
			var unit: Unit = entry[1]
			_idle_braves.erase(unit)
			out.append(unit)
		return out

	## Pops the still-idle brave nearest to `pos` that can walk there (a hunter), or [].
	func take_idle_near(pos: Vector3, nav: NavGrid) -> Array[Unit]:
		var out: Array[Unit] = []
		var best: Unit = null
		var best_d: float = INF
		for unit in _idle_braves:
			if not Brave.is_free_worker(unit) or (unit as Brave).job != null:
				continue
			var d: float = unit.position.distance_squared_to(pos)
			if d < best_d and nav.same_island(unit.position, pos):
				best_d = d
				best = unit
		if best != null:
			_idle_braves.erase(best)
			out.append(best)
		return out

	## Same for firewarriors. One shared pool for towers AND airships: they used
	## to build separate lists and could order the same firewarrior twice (the
	## boarding order then overwrote the garrison march).
	func take_idle_fw(count: int) -> Array[Unit]:
		return _take(_idle_fw, count)

	## Same for warriors. Uses the shared _take, so every hand-out re-checks
	## State.IDLE — the 10e bug where two subsystems ordered the same firewarrior
	## twice cannot repeat here.
	func take_idle_warrior(count: int) -> Array[Unit]:
		return _take(_idle_warriors, count)

	func idle_warrior_left() -> int:
		return _left(_idle_warriors)

	func idle_fw_left() -> int:
		return _left(_idle_fw)


const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const WARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const FIREWARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/firewarrior_camp.tscn")
const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/temple.tscn")
const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const FIRERAM_WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/fire_ram_workshop.tscn")
const AIRSHIP_WHARF_SCENE: PackedScene = preload("res://scenes/buildings/airship_wharf.tscn")
const WATCHTOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const WOOD_DEPOT_SCENE: PackedScene = preload("res://scenes/buildings/wood_depot.tscn")
const TRAINING_HALL_SCENE: PackedScene = preload("res://scenes/buildings/training_hall.tscn")
const RITUAL_CHAMBER_SCENE: PackedScene = preload("res://scenes/buildings/ritual_chamber.tscn")
const SAWMILL_SCENE: PackedScene = preload("res://scenes/buildings/sawmill.tscn")
const REINFORCED_WATCHTOWER_SCENE: PackedScene = preload(
	"res://scenes/buildings/reinforced_watchtower.tscn")
const STEAM_FACTORY_SCENE: PackedScene = preload("res://scenes/buildings/steam_factory.tscn")
const ANIMAL_FARM_SCENE: PackedScene = preload("res://scenes/buildings/animal_farm.tscn")
const NATURE_GROVE_SCENE: PackedScene = preload("res://scenes/buildings/nature_grove.tscn")

## Kind identifier (AIState.next_building_kind) -> scene. Keeps the build order
## itself scene-free and therefore testable without instantiating anything.
const BUILD_SCENES: Dictionary = {
	&"hut": HUT_SCENE,
	&"warrior_camp": WARRIOR_CAMP_SCENE,
	&"firewarrior_camp": FIREWARRIOR_CAMP_SCENE,
	&"temple": TEMPLE_SCENE,
	&"forester": FORESTER_SCENE,
	&"workshop": WORKSHOP_SCENE,
	&"fireram_workshop": FIRERAM_WORKSHOP_SCENE,
	&"airship_wharf": AIRSHIP_WHARF_SCENE,
	&"training_hall": TRAINING_HALL_SCENE,
	&"ritual_chamber": RITUAL_CHAMBER_SCENE,   # only with the fox mage (phase 10n)
	&"watchtower": WATCHTOWER_SCENE,
	&"wood_depot": WOOD_DEPOT_SCENE,
	&"sawmill": SAWMILL_SCENE,
	&"reinforced_watchtower": REINFORCED_WATCHTOWER_SCENE,
	&"steam_factory": STEAM_FACTORY_SCENE,
	&"animal_farm": ANIMAL_FARM_SCENE,
	&"nature_grove": NATURE_GROVE_SCENE,
	# Zweiter Schluessel auf dieselbe Szene: das Werkstatt-Regal IST eine
	# Holzstation, bekommt aber einen eigenen Bauplatz-Scan (10g Teil 4).
	&"shop_rack": WOOD_DEPOT_SCENE,
	# Drittes Alias auf dieselbe Szene: das Huetten-Regal ist eine Holzstation, hat
	# aber einen eigenen Auslöser und Platz-Scan (10h Teil 2).
	&"hut_rack": WOOD_DEPOT_SCENE,
}

## Footprints straight from Balance — saves instantiating and freeing a probe
## building on every single build tick just to read one Vector2i off it.
const BUILD_FOOTPRINTS: Dictionary = {
	&"hut": Balance.HUT_FOOTPRINT,
	&"warrior_camp": Balance.WARRIOR_CAMP_FOOTPRINT,
	&"firewarrior_camp": Balance.FIREWARRIOR_CAMP_FOOTPRINT,
	&"temple": Balance.TEMPLE_FOOTPRINT,
	&"forester": Balance.FORESTER_FOOTPRINT,
	&"workshop": Balance.WORKSHOP_FOOTPRINT,
	&"fireram_workshop": Balance.FIRERAM_WORKSHOP_FOOTPRINT,
	&"airship_wharf": Balance.AIRSHIP_WHARF_FOOTPRINT,
	&"training_hall": Balance.TRAINING_HALL_FOOTPRINT,
	&"ritual_chamber": Balance.RITUAL_CHAMBER_FOOTPRINT,
	&"watchtower": Balance.WATCHTOWER_FOOTPRINT,
	&"wood_depot": Balance.WOOD_DEPOT_FOOTPRINT,
	&"sawmill": Balance.SAWMILL_FOOTPRINT,
	&"reinforced_watchtower": Balance.REINFORCED_WATCHTOWER_FOOTPRINT,
	&"steam_factory": Balance.STEAM_FACTORY_FOOTPRINT,
	&"animal_farm": Balance.ANIMAL_FARM_FOOTPRINT,
	&"nature_grove": Balance.NATURE_GROVE_FOOTPRINT,
	&"shop_rack": Balance.WOOD_DEPOT_FOOTPRINT,
	&"hut_rack": Balance.WOOD_DEPOT_FOOTPRINT,
}

const TICK_INTERVAL: float = 1.0
## Idle firewarriors kept mobile before any get garrisoned into a tower.
const WATCHTOWER_MIN_MOBILE_FW: int = 2
## The attack/defend order is re-issued every this many ticks (path thrash guard).
const ATTACK_ORDER_TICKS: int = 4
## A plot only counts as supplied with this many trees in reach; otherwise
## the AI expands toward the nearest wood (bigger maps).
const PLOT_TREE_RADIUS: float = 22.0
const MIN_TREES_NEAR_PLOT: int = 3
## Fewer than this many trees within PLOT_TREE_RADIUS of the base anchor and no
## forester yet -> build a forester (sustainable wood) before expanding away.
const FORESTER_MIN_TREES: int = 6
## Expensive candidates (each costs a _plot_reachable A*) per ANCHOR sweep; the
## shared ceiling across the whole search is _plot_candidates_left.
const MAX_PLOT_CANDIDATES: int = 40
## Candidates rejected ONLY for the spacing to other buildings say "the village is
## dense here", not "this anchor is hopeless": they get this many times the
## per-sweep give-up count of their own (bug 2026-11-16, see _find_supplied_plot).
const CLEARANCE_REJECT_FACTOR: int = 5
## Rings already searched in vain are remembered per anchor and skipped next time
## (_ring_start) — for at most this many AI ticks, and forgotten at once when one of
## the tribe's own buildings goes down (that frees ground in the inner rings).
const RING_MEMORY_TICKS: int = 120
## Cells per ring in the memory value (the widest ring has 8 * 40).
const RING_STRIDE: int = 1000
## Cells standing in a building or in water are turned down by a handful of lookups
## (_plot_surely_blocked), long before can_place_at: so many of them cost one cell of the budget.
const CHEAP_CELLS_PER_BUDGET: int = 8
## A second anchor this close (cells) to one already swept would only search the same village again.
const PLOT_ANCHOR_MIN_DISTANCE: float = 12.0
## Hard cap on ring cells INSPECTED per plot search. Water/blocked cells fail
## can_place_at without counting toward MAX_PLOT_CANDIDATES — on lakeside anchors
## (Seenland) the ring search would otherwise sweep every cell every tick.
const MAX_PLOT_SCAN_CELLS: int = Balance.AI_MAX_PLOT_SCAN_CELLS
# Scaling thresholds that used to live here (TARGET_WATCHTOWERS, TRAIN_BATCH,
# BRAVES_PER_SITE, MAX_PARALLEL_SITES, HOUSING_PRESSURE, HUTS_PER_EXTRA_CAMP,
# FORESTER_WORKERS, WORKSHOP_WORKERS) moved to Balance.AI_* / AIState in phase
# 10e. They are NOT mirrored here on purpose: a local copy would be a second
# source of truth that silently drifts and that tests could assert against.
## Ticks (seconds) the build tick skips the plot search after it came up
## empty — the full double search (base + expansion) is the most expensive
## thing the AI does and repeating it every second changes nothing.
const PLOT_FAIL_COOLDOWN_TICKS: int = 5
## Stand-in count for a kind on hold (_hold_kind): above every target of the ladder.
const HELD_KIND_COUNT: int = 9999
## Ticks a resolved expansion anchor is reused before re-picking.
const EXPANSION_ANCHOR_TTL_TICKS: int = 10
## Idle braves sent along to a remote expansion site (the BuildingManager
## only recruits workers within ~30 m of a site).
const EXPANSION_ESCORT: int = 6
const EXPANSION_DISTANCE: float = 25.0
## Ticks (seconds) without new construction after losing a building — the
## player can suppress the base instead of fighting instant rebuilds.
const REBUILD_COOLDOWN_TICKS: int = 15
## Spell heuristic ranges.
const SPELL_SCAN_RADIUS: float = 12.0
const CLUSTER_RADIUS: float = 3.0
const CLUSTER_MIN_ENEMIES: int = 3
## Swarm (panic) is worth it from this many enemies in scan range.
const SWARM_MIN_ENEMIES: int = 5
## Firestorm replaces the single fireball from this many enemies around the
## densest cluster (its spread radius).
const FIRESTORM_MIN_ENEMIES: int = 5
## Volcano is worth its single charge from this many enemy buildings within
## its lava radius of the target building.
const VOLCANO_MIN_BUILDINGS: int = 2
## A building counts as coastal (sink floods it) below this ground height.
## Friendly-fire guard of the supertornado: its satellites spawn
## SUPERTORNADO_SATELLITE_DIST out, each a normal twister — the main funnel itself
## lies inside that. Must stay below the cast range, or the shaman blocks herself.
const SUPERTORNADO_GUARD: float = Balance.SUPERTORNADO_SATELLITE_DIST + Balance.TORNADO_RADIUS + 1.0
const SINK_COAST_HEIGHT: float = TerrainData.SEA_LEVEL + 2.0
## Offset of the flatten cast next to a slope building (square edge cuts
## through the footprint) and the height step that promises a foundation break.
const FLATTEN_OFFSET: float = Balance.FLATTEN_HALF_EXTENT + 1.0
const FLATTEN_MIN_STEP: float = SpellContext.FOUNDATION_BREAK_DIFF + 0.3
## Enemies this close to the base anchor trigger the defence reaction.
const DEFEND_RADIUS: float = 32.0
## Radii over which _spell_value_at weighs a cast (2026-12-05) — the spells' own
## reach where they have one (EarthquakeSpell.RADIUS, FirestormSpell.SPREAD_RADIUS,
## SinkSpell.RADIUS, VolcanoZone.LAVA_REACH, SUPERTORNADO_GUARD), otherwise these.
const WORTH_R_LIGHTNING: float = LightningSpell.TARGET_RADIUS
const WORTH_R_FIREBALL: float = Balance.FIREBALL_SPLASH_RADIUS
const WORTH_R_SWARM: float = 2.0 * Balance.SWARM_RADIUS
const WORTH_R_TORNADO: float = Balance.TORNADO_RADIUS + 2.0
const WORTH_R_HYPNOSIS: float = 0.6 * Balance.HYPNOSIS_AREA_SIZE
const WORTH_R_FLATTEN: float = 2.0 * Balance.FLATTEN_HALF_EXTENT / sqrt(PI)  # equal-area circle
## A golem fights for minutes: the foes within this radius of its aim.
const WORTH_R_GOLEM: float = 10.0
## Effective combat weight of the shaman / a militia brave in the
## chance-of-success estimate.
const SHAMAN_POWER: float = 4.0
const BRAVE_POWER: float = 0.5
## Defend only when own power >= enemy count * this (no hopeless suicides —
## the shaman keeps casting from the base instead).
const DEFEND_CHANCE_FACTOR: float = 0.4

var tribe: Tribe = null
var commands: TribeCommands = null
var unit_manager: UnitManager = null
var building_manager: BuildingManager = null
var tree_manager: TreeManager = null
var nav_grid: NavGrid = null
## Centre of the tribe's starter base; construction spreads around it.
var base_anchor: Vector2i = Vector2i.ZERO

var state: AIState.State = AIState.State.BUILD
## Plot cells proven UNREACHABLE (phase 8.2, 10g): cell -> tick until which the ban
## holds. Bergpass has walkable-but-isolated plateau tops that pass can_place_at
## while no worker can ever reach them. The ban EXPIRES since 10g — a landbridge
## can connect that ground later.
var _unreachable_plots: Dictionary = {}
## Bau-Buchfuehrung je Baustelle (10g Teil 1), instanz-id -> SiteNote.
var _site_notes: Dictionary = {}
## Abstand zur naechsten feindlichen Basis in Zellen (10g Teil 5) und die
## Ankerpositionen je fremdem Stamm, beides gegen AI_ARENA_TTL_TICKS gecacht.
var _arena_span_cache: float = -1.0
var _arena_span_tick: int = -100000
var _enemy_anchors: Dictionary = {}
## _reachable_plots entfiel in 10g: die Pruefung ist jetzt ein Insel-Lookup, und den
## zu cachen ist teurer als der Lookup selbst.
## Zwischenspeicher fuer _home_islands (gegen change_version UND Tick).
var _home_islands_cache: Dictionary = {}
var _home_islands_version: int = -1
var _home_islands_tick: int = -100000
## True while the AI demolishes its OWN unreachable site (10g): the
## building_destroyed handler must not punish that with a 15-tick rebuild pause.
var _self_scrap: bool = false
## Round-robin cursor over the own ground vehicles (10g Teil 3).
var _vehicle_cursor: int = 0
var _plot_fail_ticks: int = 0
## Building kinds without a plot -> tick until which the ladder passes them over (2026-12-29).
var _no_plot_until: Dictionary = {}
## Building kind -> searches in vain in a row (Balance.AI_NO_PLOT_TRIES).
var _no_plot_tries: Dictionary = {}
var _expansion_anchor_cache: Vector2i = Vector2i(-1, -1)
var _expansion_anchor_age: int = 0
## Army size required for the next attack; grows after every wave
## (gradually bigger attacks).
var attack_wave_size: int = AIState.ARMY_ATTACK_SIZE
## Set from the personality on the first tick (needs the arena span): until then
## the field keeps its old default, which tests rely on.
var _wave_initialized: bool = false
## Personality (2026-11-22, AIPersonality): aggressive by default — the old behaviour.
var personality: AIPersonality = AIPersonality.aggressive()
var difficulty: MatchConfig.Difficulty = MatchConfig.Difficulty.HARD
var _regroup_until: int = 0
## Spell raid (2026-11-22): shaman + escort on the way to an enemy village.
## Target tribe bookkeeping (2026-12-05, _update_target_tribe): ticks to the next
## review and the last tribe that attacked our territory.
var _target_review: int = 0
var _last_attacker: int = -1
var _last_attacked_tick: int = -100000
## AI ticks lightning still charges first (2026-12-05, _note_golem_threat).
var _lightning_priority_ticks: int = 0
var _raid_squad: Array[Unit] = []
var _raid_target: Vector3 = Vector3.INF
var _raid_ticks: int = 0
var _raid_cooldown: int = 0
static var dbg_raids: int = 0
## Spell raids of THIS AI (diag_ai_match).
var raids: int = 0
## Braves this AI sent into its ritual chambers (fox mage, diag_ai_match).
var sacrifices_ordered: int = 0
## Periodic status prints (enabled by the `ai-log` command-line user arg).
var debug_log: bool = false
## Own golems: sitting/standing and the pure golem decisions (2026-11-21).
var golem_ai: AIGolems = null
var _accumulator: float = 0.0
var _attack_order_countdown: int = 0
var _tick_count: int = 0
var _rebuild_ticks: int = 0


func _ready() -> void:
	# Losing a building pauses NEW construction for a while (no instant
	# rebuild under fire). Guarded: absent in headless tests.
	var events: Node = get_node_or_null("/root/Events")
	if events != null:
		events.building_destroyed.connect(_on_building_destroyed)


func _on_building_destroyed(building) -> void:
	if tribe != null and is_instance_valid(building) \
			and building.tribe_id == tribe.id:
		_rebuild_ticks = REBUILD_COOLDOWN_TICKS
		_ring_start.clear()   # ground in the inner rings may be free again


## Fog of war (user spec 2026-12-20): the AI decides on what its tribe sees — enemy units
## only in sight, enemy buildings once seen (FogOfWar memory, ghosts included). Set by
## Main; null (tests, no fog) = everything is known, the old behaviour.
var fog: FogOfWar = null


## May this AI know about the enemy unit `u`? (in its tribe's sight)
func _sees(u: Unit) -> bool:
	return fog == null or fog.sees_unit(tribe.id, u)


## May this AI know about the building `b`? (own, or seen once)
func _knows(b: Building) -> bool:
	return fog == null or fog.knows_building(tribe.id, b)


## The fog's memory of enemy buildings, or [] without fog (callers then use the managers).
func _fog_memory() -> Array:
	return fog.memory_of(tribe.id) if fog != null and fog.enabled else []


func setup(p_tribe: Tribe, p_commands: TribeCommands, p_unit_manager: UnitManager,
		p_building_manager: BuildingManager, p_tree_manager: TreeManager,
		p_nav_grid: NavGrid, p_base_anchor: Vector2i) -> void:
	tribe = p_tribe
	commands = p_commands
	unit_manager = p_unit_manager
	building_manager = p_building_manager
	tree_manager = p_tree_manager
	nav_grid = p_nav_grid
	base_anchor = p_base_anchor
	golem_ai = AIGolems.new(self)
	apply_personality(personality)


## Sets the personality and lays the tribe's shaman over it (phase 10n,
## AIPersonality.apply_shaman). Call after setup(): the tribe must be known.
func apply_personality(p: AIPersonality) -> void:
	personality = p
	if tribe != null:
		personality.apply_shaman(tribe.shaman_kind)
		tribe.ai_personality_name = personality.display_name()


## Save game (2026-11-23): the AI's lasting decisions. Everything else — crews,
## raid squads, plot and island caches — is rebuilt by the next ticks from the
## world itself, so a loaded AI simply re-plans its logistics.
func save_state() -> Dictionary:
	return {
		"tribe": tribe.id if tribe != null else -1,
		"anchor": base_anchor,
		"personality": String(personality.id()),
		"state": int(state),
		"attack_wave_size": attack_wave_size,
		"wave_initialized": _wave_initialized,
		"raids": raids,
		"raid_cooldown": _raid_cooldown,
		"tick_count": _tick_count,
		"regroup_until": _regroup_until,
		"attack_order_countdown": _attack_order_countdown,
		"rebuild_ticks": _rebuild_ticks,
		"lightning_priority_ticks": _lightning_priority_ticks,
		"target_tribe": tribe.ai_target_tribe if tribe != null else -1,
	}


## Restores save_state() — after setup() (personality and anchor are part of it).
func load_state(data: Dictionary) -> void:
	base_anchor = data.get("anchor", base_anchor)
	apply_personality(AIPersonality.from_id(StringName(String(
		data.get("personality", "aggressive")))))
	state = int(data.get("state", int(state))) as AIState.State
	attack_wave_size = int(data.get("attack_wave_size", attack_wave_size))
	_wave_initialized = bool(data.get("wave_initialized", _wave_initialized))
	raids = int(data.get("raids", raids))
	_raid_cooldown = int(data.get("raid_cooldown", _raid_cooldown))
	_tick_count = int(data.get("tick_count", _tick_count))
	_regroup_until = int(data.get("regroup_until", 0))
	_attack_order_countdown = int(data.get("attack_order_countdown", _attack_order_countdown))
	_rebuild_ticks = int(data.get("rebuild_ticks", _rebuild_ticks))
	_lightning_priority_ticks = int(data.get("lightning_priority_ticks", 0))
	if tribe != null:
		tribe.ai_target_tribe = int(data.get("target_tribe", -1))


## Phase-shifts this AI's 1-Hz tick by `fraction` of the interval so several
## AIs spread their work across different frames (still exactly 1 Hz each).
func stagger_offset(fraction: float) -> void:
	_accumulator = -TICK_INTERVAL * clampf(fraction, 0.0, 1.0)


func _process(delta: float) -> void:
	_accumulator += delta
	while _accumulator >= TICK_INTERVAL:
		_accumulator -= TICK_INTERVAL
		tick_ai()


## Telemetry proving the once-per-tick contract (pattern: dbg_plot_scans).
static var dbg_cache_builds: int = 0
static var dbg_unit_passes: int = 0
static var dbg_building_passes: int = 0
## Huts currently routed into a training queue (10g) — the one number to watch in
## a play test, because too high starves the whole economy.
static var dbg_hut_rallies: int = 0
## Braves, die die KI insgesamt auf Baustellen gesetzt hat (10g Teil 1). Vorher war
## dieser Wert strukturell 0 — die KI rief order_build nie auf.
static var dbg_builders_assigned: int = 0
## Braves, die als MILIZ einen Angriffsbefehl bekamen, und Ticks mit erkannter
## Bedrohung (10g Teil 5). Beide waren auf kleinen Karten strukturell hoch: der
## fixe 32-m-Radius machte die Nachbarbasis zur Dauerbedrohung.
static var dbg_militia_orders: int = 0
static var dbg_threat_ticks: int = 0
## Zauber der KI (Phase 10k): tatsaechliche Casts je Zauber-Id und Umschaltungen
## der Ladeauswahl. OHNE diese Zaehler ist "kann die KI nach der Manakurve noch
## zaubern?" nicht beantwortbar — vorher gab es kein Instrument dafuer.
static var dbg_casts: Dictionary = {}
## The same per AI (2026-11-22): spell id -> casts of THIS tribe (diag_ai_match).
var casts: Dictionary = {}
## Casts this tribe passed up because the target was not worth the mana (2026-12-05).
var dbg_spell_skips: Dictionary = {}
## Why a stored tree-growth charge was not cast: the shaman away, or no grove worth it.
var dbg_tree_skips: Dictionary = {}
## Building kind -> plot searches that came up empty (diag_ai_match).
var dbg_plot_fails: Dictionary = {}
## Casts this tribe passed up because a manned enemy watchtower wards the target
## point (phase 10m): spell id -> count (diag_ai_match).
var dbg_ward_skips: Dictionary = {}
## Casts left out because the shaman cannot walk into range (2026-12-07, _shaman_reaches).
var dbg_reach_skips: Dictionary = {}
## Units this tribe sent to storm / bombard a warding watchtower (phase 10m tactic).
var dbg_ward_storms: int = 0
## The manned enemy watchtower the current wave target was redirected to because it
## wards the real target (null otherwise) — set by _attack_target_position.
var _ward_tower: Watchtower = null
## The same for the spell raid (set by _raid_target_building).
var _raid_ward_tower: Watchtower = null
static var dbg_spell_toggles: int = 0
## Baustellen, die die Nachkontrolle als abgeschnitten verworfen hat (10g Teil 2).
static var dbg_site_scraps: int = 0
## Einheiten, die die KI auf Fahrzeuge geschickt hat (10g Teil 3). Vorher rief sie
## order_crew NUR fuer Luftschiffe.
static var dbg_vehicles_crewed: int = 0
## Nachschub-Trupps, die die KI losgeschickt hat (10g Teil 4).
static var dbg_supply_runs: int = 0


## Applies to offensive waves and shaman raids only. Defend even in the opening.
func _can_launch_attack() -> bool:
	return _tick_count >= maxi(Balance.AI_FIRST_ATTACK_TICKS[difficulty], _regroup_until)


## One AI decision tick (1x/s in game; tests call it directly).
func tick_ai() -> void:
	if tribe == null or commands == null:
		return
	if tribe.eliminated:
		return   # out of the match (10d): no decisions, no orders
	if not _wave_initialized:
		_wave_initialized = true
		attack_wave_size = personality.first_wave_for(AIState.is_cramped(_arena_span()))
	var cache: TickCache = build_tick_cache()
	_tick_count += 1
	golem_ai.plan_ritual(cache)
	var snap: Dictionary = make_snapshot(cache)
	if debug_log and _tick_count % 60 == 0:
		print("KI %d [%s] Pop %d, Braves %d, Armee %d, Hütten %d, Lager %d, Baustellen %d" % [
			tribe.id, AIState.State.keys()[state], snap.get("population", 0),
			snap.get("braves", 0), snap.get("army", 0), snap.get("huts", 0),
			snap.get("camps", 0), cache.sites.size()])
	var next: AIState.State = AIState.next_state(state, snap)
	if next == AIState.State.ATTACK and state != next and not _can_launch_attack():
		next = state
	if next != state:
		# Leaving ATTACK ends a wave: the next one has to be bigger.
		if state == AIState.State.ATTACK:
			_regroup_until = _tick_count + Balance.AI_REGROUP_TICKS[difficulty]
			attack_wave_size = mini(attack_wave_size + personality.wave_growth,
				AIState.ATTACK_WAVE_MAX)
		print("KI %d (%s): %s -> %s (Pop %d, Armee %d, nächste Welle %d)" % [tribe.id,
			personality.display_name(),
			AIState.State.keys()[state], AIState.State.keys()[next],
			snap.get("population", 0), snap.get("army", 0), attack_wave_size])
		state = next
	if _rebuild_ticks > 0:
		_rebuild_ticks -= 1
	# Threat detection runs FIRST (one spatial query): under attack the economy
	# subsystems must not grab the idle braves before the militia gets a look in.
	var threat: Dictionary = _detect_threat()
	if not threat.is_empty():
		dbg_threat_ticks += 1
	_update_target_tribe(threat)
	_note_golem_threat(threat)
	# Vehicle caps scale with the tribe (10e): together with the scaling
	# workshop targets this is the actual fix for "the AI hardly ever fields
	# catapults or fire rams" — before, it never raised the defaults at all.
	var caps: Dictionary = AIState.vehicle_caps(cache.brave_count)
	tribe.max_catapults = mini(int(caps[&"catapults"]), Tribe.MAX_CATAPULTS_LIMIT)
	tribe.max_fire_rams = mini(int(caps[&"fire_rams"]), Tribe.MAX_FIRE_RAMS_LIMIT)
	tribe.max_airships = mini(int(caps[&"airships"]), Tribe.MAX_AIRSHIPS_LIMIT)
	tribe.max_flaks = mini(int(caps[&"flaks"]), Tribe.MAX_FLAKS_LIMIT)
	# Economy and magic run in EVERY state: keep building toward the
	# full base, cast spells whenever enemies are near the shaman.
	# Zuerst tote Slots freigeben, DANN bauen — ein frei gewordener Slot wird noch
	# im selben Tick nachbesetzt.
	_tick_site_guard(cache)
	_tick_build(cache)
	# One brave at most: the partner of someone waiting alone at the Naturhain.
	_tick_grove_pairs(cache)
	var serious: bool = int(threat.get("count", 0)) >= Balance.AI_ECONOMY_HALT_ENEMIES
	# A growing golem needs a steady supply. Reserve a small batch before
	# construction and training consume all free braves. The normal economy floor still applies.
	if golem_ai.raising != null:
		_tick_ritual(cache, serious)
	# Bauarbeiter vor Holztrupps, Foerstereien, Werkstaetten
	# und Training lesen denselben Pool danach. Laeuft auch unter Bedrohung.
	_tick_build_crews(cache)
	# 10g Teil 5: nur eine ERNSTE Bedrohung haelt die Wirtschaft an. Vorher genuegte
	# ein einzelner Gegner im Verteidigungsradius — auf der Insel also der Nachbar
	# selbst, wodurch die Holzlogistik NIE lief.
	if not serious:
		# Under attack the wood crews must not grab the braves the militia needs.
		_tick_wood_logistics(cache)
	_staff_foresters(cache)
	_staff_workshops(cache)
	_tick_sawmills(cache)
	# Before the training, which takes every idle brave: three hunters at most.
	_tick_hunt(cache, threat)
	# Routes part of the brave stream into training at the source, so _tick_train
	# has fewer per-brave orders to give. Runs in EVERY state (a BUILD-state tribe
	# still wants its first warriors) but is skipped under a SERIOUS threat:
	# re-pointing huts while the militia mobilises would only fight _tick_defend
	# for the same braves.
	if not serious:
		_tick_hut_rallies(cache)
	# VOR den Tuermen: eine blockierte Werkstatt freizumachen ist mehr wert als eine
	# Turmgarnison, und beide ziehen aus demselben Feuerkrieger-Pool.
	_tick_vehicle_crews(cache, serious)
	_man_watchtowers(cache)
	_man_airships(cache)
	_tick_spell_charging(cache)
	if _tick_count % Balance.AI_CAST_INTERVAL[difficulty] == 0:
		_cast_spells(cache, threat)
	# Own golems sit down among many enemies (from 30 m) and get up again (2026-11-21).
	if golem_ai != null:
		golem_ai.tick(cache.golems, cache, threat)
	# Advance the order timer only once per tick. Decrementing the same countdown twice let
	# a lone scout recall the whole wave depending on the countdown's parity.
	var continue_wave: bool = state == AIState.State.ATTACK \
		and int(threat.get("count", 0)) < Balance.AI_ATTACK_ABORT_ENEMIES
	if not threat.is_empty() and not continue_wave:
		_tick_defend(cache, threat)
	# Spell raid (2026-11-22): the shaman takes a charged siege spell to the enemy.
	_tick_raid(cache, threat)
	match state:
		AIState.State.BUILD:
			# Home guard (2026-11-22): the economist and the defender train their first
			# defenders while the village is still going up.
			if _below_guard(cache):
				_tick_train(cache)
		AIState.State.TRAIN:
			_tick_train(cache)
		AIState.State.ATTACK:
			_tick_train(cache)   # keep reinforcements coming
			if continue_wave:
				_tick_attack(cache, threat)
	if golem_ai.raising == null:
		_tick_ritual(cache, serious)


## Sends surplus braves into the ritual chambers (fox mage, phase 10n; since 2026-12-21 every AI
## whose ritual branch has started, AIPersonality.sacrifices). Batch size follows the
## pure AIState.ritual_batch (economy crew kept, never under a serious threat, while
## a wave is gathered only with housing full, to sustain an angel or to raise a giant).
## The reward needs no AI: a living
## golemin gets the kills (Tribe.ritual_feeds_golems is on by default), otherwise
## the chambers pay mana into a spell (RitualChamber.grant_reward); the angel golem gets every
## sacrifice on top (RitualChamber.angel_for).
func _tick_ritual(cache: TickCache, serious: bool) -> void:
	if not personality.sacrifices(cache.population) or cache.ritual_chambers.is_empty():
		return
	var raising: bool = golem_ai != null and golem_ai.raising != null
	var queue_limit: int = Balance.AI_GOLEM_RAISE_QUEUE if raising else Balance.AI_RITUAL_QUEUE_PER_CHAMBER
	var room: int = cache.ritual_chambers.size() * queue_limit - cache.ritual_queued
	var housing_full: bool = tribe.at_unit_cap() or (cache.housing_capacity > 0 \
		and cache.housing_capacity - cache.population <= Balance.AI_RITUAL_HOUSING_FULL_HEADROOM)
	var committed: int = cache.braves_in_training if raising else 0
	var batch: int = AIState.ritual_batch(cache.brave_count - cache.sent_to_training - committed,
		_min_economy(cache), housing_full, state == AIState.State.TRAIN, serious, room,
		cache.angels > 0 or raising)
	for i in range(mini(batch, cache.idle_left())):
		var chamber: TrainingBuilding = null
		for b in cache.ritual_chambers:
			var tb: TrainingBuilding = b as TrainingBuilding
			if tb.queue_load() < queue_limit \
					and (chamber == null or tb.queue_load() < chamber.queue_load()):
				chamber = tb
		if chamber == null:
			return
		var brave: Array[Unit] = cache.take_idle_near(chamber.delivery_point(), nav_grid) \
			if raising and nav_grid != null else cache.take_idle(1)
		if brave.is_empty():
			return
		commands.order_train(chamber, brave)
		cache.sent_to_training += 1
		cache.ritual_queued += 1
		sacrifices_ordered += 1


## Builds the per-tick read model: ONE pass over tribe.units and ONE over
## tribe.buildings. Every predicate here is a verbatim copy of the routine it
## replaces — a silent change would shift AI behaviour without any test noticing.
func build_tick_cache() -> TickCache:
	var cache: TickCache = TickCache.new()
	if tribe == null:
		return cache
	dbg_cache_builds += 1
	dbg_unit_passes += 1
	cache.population = tribe.population()
	cache.kind_counts = {&"warrior": 0, &"stag_warrior": 0, &"firewarrior": 0, &"preacher": 0}
	for unit in tribe.units:
		if not is_instance_valid(unit) or unit.state == Unit.State.DEAD:
			continue
		var kind: StringName = unit.unit_kind()
		match kind:
			&"brave":
				cache.brave_count += 1
				if unit.state == Unit.State.TRAIN:
					cache.braves_in_training += 1
				# _militia_braves and _idle_braves had identical predicates —
				# one pool serves both. Golem haulers count as idle (2026-12-06):
				# every AI job outranks carrying golem wood into a rack.
				if Brave.is_free_worker(unit):
					cache._idle_braves.append(unit)
			&"technician":
				if Brave.is_free_worker(unit) and unit.siege_engine == null:
					cache._idle_technicians.append(unit)
			&"warrior", &"stag_warrior", &"firewarrior", &"preacher":
				cache.army_count += 1
				cache.kind_counts[kind] += 1
				# Idle warriors are the FIRST choice for a vehicle crew (10g Teil 3);
				# there was no warrior pool at all before, only _idle_fw. The Hirschkrieger
				# (two braves, a pure brawler) stays out of the crews.
				if kind == &"warrior" and unit.state == Unit.State.IDLE:
					cache._idle_warriors.append(unit)
				if kind == &"firewarrior":
					cache.total_firewarriors += 1
					if unit.state == Unit.State.IDLE:
						cache._idle_fw.append(unit)
				# Vehicle/deck crew rides along — never pull it off.
				if unit.state != Unit.State.CREW:
					cache.army.append(unit)
			&"golem":
				# A summoned golem is army: it marches with the wave and counts as
				# military for the state machine (2026-09-06) — since 2026-11-21 by its
				# health (AIGolems.power_of), not as one man.
				cache.army_count += AIGolems.power_of(unit)
				cache.army.append(unit)
				cache.golems.append(unit)
				if unit is AngelGolem:
					cache.angels += 1
			&"siege", &"fireram", &"airship", &"flak", &"steam_tank_crossbow", \
					&"steam_tank_cannon":
				# Manned vehicles march/fly with the wave (7f) — manned by ACTIVE
				# crew: a neutral one (crew pacified/fighting on foot) refuses the
				# order anyway (2026-09-06).
				if (unit as CrewedVehicle).active_crew_count() \
						>= (unit as CrewedVehicle).min_move_crew:
					cache.army.append(unit)
				if kind == &"airship" \
						and unit.crew_count() < (unit as Airship).max_crew:
					cache.understaffed_airships.append(unit)
				elif kind != &"airship":
					# Ground vehicles (10g Teil 3): _tick_vehicle_crews fills them.
					cache.ground_vehicles.append(unit)
	cache.shaman_alive = _shaman_alive()

	dbg_building_passes += 1
	cache.planned = {
		&"hut": 0, &"hut_sites": 0, &"warrior_camp": 0, &"firewarrior_camp": 0,
		&"temple": 0, &"forester": 0, &"workshop": 0, &"fireram_workshop": 0,
		&"airship_wharf": 0, &"watchtower": 0, &"wood_depot": 0,
		&"training_hall": 0, &"training_hall_ready": 0, &"ritual_chamber": 0,
		&"sawmill": 0, &"reinforced_watchtower": 0, &"steam_factory": 0,
		&"animal_farm": 0, &"nature_grove": 0,
	}
	for building in tribe.buildings:
		if not is_instance_valid(building) or building.health <= 0:
			continue
		cache.housing_capacity += building.housing_capacity()
		if building.under_construction:
			cache.sites.append(building)
			if building.wood_stalled:
				cache.stalled_sites.append(building)
			if building.builds_with_boards():
				cache.board_sites.append(building)
		var usable: bool = building.is_usable()
		if not building.demolishing:
			if building is WoodDepot:
				cache.planned_racks.append(building)
			if usable and building.upgrading:
				cache.upgrades.append(building)
			if not building.under_construction and building.health < building.max_health:
				if not building.workers.is_empty():
					cache.repairs_active += 1
				if not usable:
					cache.damaged.append(building)
		# Subclasses BEFORE their base class (FireRamWorkshop/AirshipWharf are
		# Workshops), exactly as the old counting ladder did.
		if building is Forester:
			cache.planned[&"forester"] += 1
			if usable:
				cache.foresters.append(building)
		elif building is Sawmill:
			# Paket 2: staffed and supplied like a workshop, counted on its own rung.
			cache.planned[&"sawmill"] += 1
			if usable:
				cache.workshops.append(building)
				cache.sawmills.append(building)
		elif building is AnimalFarm:
			# Natur: staffed with braves and supplied like a workshop, own rung.
			cache.planned[&"animal_farm"] += 1
			if usable:
				cache.workshops.append(building)
		elif building is SteamFactory:
			# Paket 3: staffed (technicians) and supplied like a workshop, own rung.
			cache.planned[&"steam_factory"] += 1
			if usable:
				cache.workshops.append(building)
				cache.steam_factories.append(building)
				_note_blocked_shop(cache, building)
		elif building is FireRamWorkshop:
			cache.planned[&"fireram_workshop"] += 1
			if usable:
				cache.workshops.append(building)
				_note_blocked_shop(cache, building)
		elif building is AirshipWharf:
			cache.planned[&"airship_wharf"] += 1
			if usable:
				cache.workshops.append(building)
				_note_blocked_shop(cache, building)
		elif building is Workshop:
			cache.planned[&"workshop"] += 1
			if usable:
				cache.workshops.append(building)
				_note_blocked_shop(cache, building)
		elif building is ReinforcedWatchtower:
			cache.planned[&"reinforced_watchtower"] += 1
			if usable and building.has_crew_room():
				cache.towers.append(building)
		elif building is Watchtower:
			cache.planned[&"watchtower"] += 1
			if usable and building.has_crew_room():
				cache.towers.append(building)
		elif building is WoodDepot:
			cache.planned[&"wood_depot"] += 1
			if usable:
				cache.depots.append(building)
			if Vector2(building.cell - base_anchor).length() \
					> Balance.AI_FORWARD_DEPOT_DISTANCE:
				cache.forward_depots.append(building)
		elif building is Hut:
			cache.planned[&"hut"] += 1
			cache.huts.append(building)
			if building.under_construction:
				cache.planned[&"hut_sites"] += 1
			if usable:
				cache.usable_huts += 1
				cache.brave_stream += (building as Hut).potential_growth_per_minute()
		elif building is WarriorCamp:
			cache.planned[&"warrior_camp"] += 1
			_note_camp(cache, building, &"warrior_camp", usable)
		elif building is FirewarriorCamp:
			cache.planned[&"firewarrior_camp"] += 1
			_note_camp(cache, building, &"firewarrior_camp", usable)
		elif building is Temple:
			cache.planned[&"temple"] += 1
			_note_camp(cache, building, &"temple", usable)
		elif building is NatureGrove:
			cache.planned[&"nature_grove"] += 1
			_note_camp(cache, building, &"nature_grove", usable)
		elif building is RitualChamber:
			cache.planned[&"ritual_chamber"] += 1
			if usable:
				cache.ritual_chambers.append(building)
				cache.ritual_queued += (building as TrainingBuilding).queue_load()
		elif building is TrainingHall:
			cache.planned[&"training_hall"] += 1
			if usable:
				cache.planned[&"training_hall_ready"] += 1
				cache.training_halls.append(building)
				cache.technicians_in_training += (building as TrainingBuilding).queue_load()
	return cache


## With several camps of one kind the one with the SHORTEST queue wins
## (throughput for the bigger waves) — the old _usable_camp_kinds rule.
func _note_camp(cache: TickCache, building: Building, key: StringName,
		usable: bool) -> void:
	if not usable:
		return
	# The AI keeps its lines short (2026-11-23): the limit also holds for braves a
	# hut's rally point sends straight into the queue.
	(building as TrainingBuilding).queue_limit = Balance.AI_TRAIN_QUEUE_PER_CAMP
	if not cache.camp_lists.has(key):
		cache.camp_lists[key] = []
	cache.camp_lists[key].append(building)
	var current = cache.camps_by_kind.get(key)
	if current == null or building.incoming.size() < current.incoming.size():
		cache.camps_by_kind[key] = building


## Live tribe snapshot in the AIState format, read off the tick cache.
func make_snapshot(cache: TickCache = null) -> Dictionary:
	var c: TickCache = cache if cache != null else build_tick_cache()
	var snap: Dictionary = AIState.make_snapshot(c.population, c.brave_count,
		c.army_count, c.usable_huts, c.camps_by_kind.size(), c.shaman_alive)
	if golem_ai != null and is_instance_valid(golem_ai.raising) and golem_ai.raising in c.golems:
		snap["army"] -= AIGolems.power_of(golem_ai.raising)
	snap["army_target"] = attack_wave_size
	snap["pop_for_train"] = AIState.pop_for_train(_arena_span())
	snap["attack_min_pop"] = personality.attack_min_pop
	return snap


# --- BUILD (runs in every state) ------------------------------------------------------

## Builds toward the full base and keeps scaling forever: several sites in
## parallel (AIState.parallel_site_count — the BuildingManager recruits
## nearby idle braves as workers on its own). One new site per tick at most;
## paused for a while after losing a building (rebuild cooldown).
func _tick_build(cache: TickCache) -> void:
	if _rebuild_ticks > 0:
		return
	if _plot_fail_ticks > 0:
		_plot_fail_ticks -= 1
		return
	if _tick_count % Balance.AI_SITE_INTERVAL[difficulty] != 0:
		return
	# The parallel-site cap has a minimum of one, even after losing every
	# brave. Only a free technician can still build for such a tribe.
	if cache.brave_count == 0 and cache._idle_technicians.is_empty():
		return
	var max_sites: int = AIState.parallel_site_count(cache.brave_count,
		personality.braves_per_site)
	if cache.sites.size() >= max_sites:
		return
	# 10g: do not open a site nobody can staff. Judged on the PREVIOUS tick's
	# state, because _tick_build_crews runs after this — one tick of evidence,
	# which is what we want. The grace period inside AIState.site_is_supplied is
	# the deadlock guard.
	if not _all_sites_supplied(cache):
		return
	var kind: StringName = next_building_kind(cache)
	if kind == &"":
		return
	var scene: PackedScene = BUILD_SCENES[kind] as PackedScene
	var footprint: Vector2i = BUILD_FOOTPRINTS[kind]
	# A forward wood rack is anchored at the GROVE, not at the village.
	var prefer: Vector2i = Vector2i(-1, -1)
	if kind == &"wood_depot" and cache.planned[&"wood_depot"] > 0:
		prefer = _forward_depot_anchor()
	var cell: Vector2i = Vector2i(-1, -1)
	if kind == &"hut_rack":
		var hut: Building = _hut_needing_rack(cache)
		if hut != null:
			# side_clear 0: Huetten haben keine Fahrzeug-Ausfahrt freizuhalten.
			cell = _find_rack_plot(hut, cache, 0.0)
	elif kind == &"shop_rack":
		# Eigener, begrenzter Scan — NICHT _find_plot: dessen Sweep verlangt
		# MIN_TREES_NEAR_PLOT Baeume unabhaengig von der Gebaeudeart, und eine
		# Werkstatt in einer abgeholzten Basis haette dort nie drei. Ein Lager
		# braucht per Definition keine Baeume. Ausserdem bleibt das geteilte
		# Zell-/Kandidatenbudget der Bauplatzsuche unberuehrt (10e-Regression).
		var shop: Workshop = _shop_needing_rack(cache)
		if shop != null:
			cell = _find_rack_plot(shop, cache)
	else:
		cell = _find_plot(footprint, cache, prefer)
	if cell.x < 0:
		# Nothing buildable right now — repeating the expensive double ring
		# search every second changes nothing, so back off for a few ticks.
		_plot_fail_ticks = PLOT_FAIL_COOLDOWN_TICKS
		_hold_kind(kind)
		return
	# The expansion escort is gone: it was a plain order_move that hoped
	# _recruit_workers would pick the braves up within 30 m. _tick_build_crews
	# puts them on the job directly, which is strictly better. The escort call for
	# WOOD-STALLED sites stays in _tick_wood_logistics — those need wood, not hands.
	var site: Building = commands.place_building(tribe, scene, cell, _plot_orientation)
	if site != null:
		_no_plot_tries.erase(kind)
		_accept_or_scrap_site(site, cell)
	else:
		_hold_kind(kind)


## No plot for this kind right now: the ladder passes it over for a while, so the rungs behind
## it still get their turn (2026-12-29: a full island never reached its tech buildings).
func _hold_kind(kind: StringName) -> void:
	dbg_plot_fails[kind] = int(dbg_plot_fails.get(kind, 0)) + 1
	var tries: int = int(_no_plot_tries.get(kind, 0)) + 1
	_no_plot_tries[kind] = tries
	# A rack looks at the few cells around its building only, a second look finds the same.
	var bounded: bool = kind == &"hut_rack" or kind == &"shop_rack"
	if bounded or tries >= Balance.AI_NO_PLOT_TRIES:
		_no_plot_tries.erase(kind)
		_no_plot_until[kind] = _tick_count + Balance.AI_NO_PLOT_HOLD_TICKS


## Every own site either has hands on it, waits on WOOD (then the wood logistics
## owns it, not the build crews) or has been waiting past the grace period.
func _all_sites_supplied(cache: TickCache) -> bool:
	for site in cache.sites:
		if not is_instance_valid(site) or site.health <= 0 or site.demolishing:
			continue
		var note: SiteNote = _site_notes.get(site.get_instance_id())
		if note != null and note.abandoned:
			continue   # never blocks the gate
		var waited: int = 0
		if note != null and note.unsupplied_since >= 0:
			waited = _tick_count - note.unsupplied_since
		if not AIState.site_is_supplied(site.workers.size(), site.wood_stalled, waited):
			return false
	return true


## Explicit worker assignment for own construction sites (10g). Before this the
## AI never called order_build at all: it relied entirely on
## BuildingManager._recruit_workers, whose RECRUIT_RADIUS is 30 m around the site
## while plots are placed up to AI_PLOT_SEARCH_RADIUS CELLS away from a settlement
## anchor — and by the time it ran, training, wood crews, foresters and workshops
## had consumed the idle pool. That mismatch IS the "sites without workers" report.
##
## Runs even under threat, unlike the wood crews: a build crew is 2-8 braves at
## the village, a wood crew 6-24 across the map, and the militia only mobilises
## when the army alone is outnumbered.
##
## Returns the number of braves put on jobs (telemetry + tests).
func _tick_build_crews(cache: TickCache) -> int:
	if commands == null:
		return 0
	_prune_site_notes(cache)
	if cache.sites.is_empty():
		return 0
	# Rank by deficit, biggest first; ties go to the site nearer the base.
	# NOT nearest-first: the passive recruiter already covers the near sites, so
	# spending a limited budget nearest-first would burn it exactly where it is not
	# needed and leave the distant sites — the actual bug — empty.
	var ranked: Array = []
	for site in cache.sites:
		var want: int = _site_worker_want(site)
		if want <= 0:
			continue
		ranked.append([want - site.workers.size(),
			-Vector2(site.cell - base_anchor).length_squared(), site])
	if ranked.is_empty():
		return 0
	ranked.sort_custom(func(a: Array, b: Array) -> bool:
		if int(a[0]) != int(b[0]):
			return int(a[0]) > int(b[0])
		return float(a[1]) > float(b[1]))
	var budget: int = AIState.builder_budget(cache.brave_count, cache.population,
		_site_demand(cache), personality.economy_brave_share)
	var assigned: int = 0
	var staffed: int = 0
	for entry in ranked:
		if budget <= 0 or staffed >= Balance.AI_SITES_STAFFED_PER_TICK:
			break
		var deficit: int = int(entry[0])
		if deficit <= 0:
			continue
		var site: Building = entry[2]
		var note: SiteNote = _note_for(site)
		if note.retry_until > _tick_count:
			continue
		# A site with NOBODY on it gets its minimum from any distance — "not a
		# single worker" is the reported failure and beats any walk optimisation.
		var dist: float = Balance.AI_BUILDER_WALK_RADIUS
		var want: int = mini(mini(deficit, Building.MAX_WORKERS - site.workers.size()), budget)
		if site.workers.is_empty():
			dist = INF
			want = mini(maxi(want, Balance.AI_SITE_WORKERS_MIN), budget)
		var crew: Array[Unit] = cache.take_idle_for(site, want, dist)
		if crew.is_empty():
			continue
		staffed += 1
		budget -= crew.size()
		var got: int = commands.order_build(crew, site)
		assigned += got
		if got == 0:
			# The braves we had cannot serve this plot — back off instead of
			# re-ordering the same hopeless pairing every second.
			note.retry_until = _tick_count + Balance.AI_SITE_RETRY_TICKS
	dbg_builders_assigned += assigned
	return assigned


## Worker target of a site, or 0 when it must not be staffed at all.
func _site_worker_want(site: Building) -> int:
	if not is_instance_valid(site) or site.health <= 0 or site.demolishing:
		return 0
	# A wood-stalled site is skipped exactly as the passive recruiter skips it: a
	# worker with no reachable wood sets mark_wood_stalled() again on its next tick
	# and quits, dropping any carried wood — a one-tick thrash cycle. Those sites
	# belong to the wood logistics, and Building._absorb_piles clears the flag as
	# soon as wood arrives (WOOD_RECHECK_INTERVAL 30 s at the latest).
	if site.wood_stalled or site.approach_island() < 0 or not site.has_worker_room():
		return 0
	var note: SiteNote = _site_notes.get(site.get_instance_id())
	if note != null and note.abandoned:
		return 0   # cut off with a build stage: the decay owns it now
	return AIState.site_worker_target(site.footprint.x * site.footprint.y,
		site.needs_flatten(), site.wood_needed_total() - site.wood_incoming())


## Summed worker deficit over the own sites — the demand side of builder_budget.
func _site_demand(cache: TickCache) -> int:
	var total: int = 0
	for site in cache.sites:
		total += maxi(0, _site_worker_want(site) - site.workers.size())
	return total


func _note_for(site: Building) -> SiteNote:
	var id: int = site.get_instance_id()
	var note: SiteNote = _site_notes.get(id)
	if note == null:
		note = SiteNote.new()
		_site_notes[id] = note
	return note


## Rebuilt every tick from cache.sites, so the dictionary cannot leak, and the
## "unsupplied since" stamp is refreshed while we are at it.
func _prune_site_notes(cache: TickCache) -> void:
	var kept: Dictionary = {}
	for site in cache.sites:
		if not is_instance_valid(site) or site.health <= 0:
			continue
		var id: int = site.get_instance_id()
		var note: SiteNote = _site_notes.get(id)
		if note == null:
			note = SiteNote.new()
		if site.workers.size() >= Balance.AI_SITE_SUPPLIED_WORKERS:
			note.unsupplied_since = -1
		elif note.unsupplied_since < 0:
			note.unsupplied_since = _tick_count
		kept[id] = note
	_site_notes = kept


## Decides what to place next. The ORDER itself lives in AIState as a pure
## function (headless-testable without scenes); this wrapper only supplies the
## situation the pure function cannot see (wood around the base, grove distance).
func next_building_kind(cache: TickCache) -> StringName:
	var counts: Dictionary = cache.planned.duplicate()
	counts["braves"] = cache.brave_count
	counts["population"] = cache.population
	counts["housing_capacity"] = cache.housing_capacity
	counts["forward_depot"] = cache.forward_depots.size()
	counts["wood_thin"] = _wood_thin_near_base()
	counts["grove_far"] = _best_grove_is_remote()
	counts["brave_stream"] = cache.brave_stream
	var arena: float = _arena_span()
	counts["cramped"] = AIState.is_cramped(arena)
	var racks: int = 0
	for depot in cache.planned_racks:
		if _rack_serves_any_shop(cache, depot):
			racks += 1
	counts["shop_rack"] = racks
	counts["shops_without_rack"] = 1 if _shop_needing_rack(cache) != null else 0
	var hut_racks: int = 0
	for depot in cache.planned_racks:
		if _rack_serves_any_hut(cache, depot):
			hut_racks += 1
	counts["hut_rack"] = hut_racks
	counts["huts_without_rack"] = 1 if _hut_needing_rack(cache) != null else 0
	counts["watchtower_target"] = personality.tower_target(cache.usable_huts,
		AIState.is_cramped(arena))
	# Personality (2026-11-22): how many huts first, how eagerly to house, and the
	# defender's early towers and workshops.
	counts["target_huts"] = personality.target_huts
	counts["housing_pressure"] = personality.housing_pressure
	counts["housing_headroom"] = personality.housing_headroom
	counts["max_hut_sites"] = personality.max_hut_sites
	counts["early_towers"] = personality.early_towers
	counts["early_workshops"] = personality.early_workshops
	counts["army_shares"] = _army_shares()
	counts["camp_backlog"] = _camp_backlog(cache)
	# Shaman layer (phase 10n): her faster camps need fewer of them, and her own rungs.
	counts["camp_speeds"] = {
		&"warrior_camp": tribe.building_speed(&"warrior_camp"),
		&"firewarrior_camp": tribe.building_speed(&"firewarrior_camp"),
		&"temple": tribe.building_speed(&"temple"),
	}
	counts["early_temple"] = personality.early_temple
	counts["early_vehicles"] = personality.early_vehicles
	counts["extra_foresters"] = personality.extra_foresters
	counts["extra_shops"] = personality.extra_shops
	counts["ritual_target"] = personality.ritual_target(cache.population)
	counts["prepare_ritual"] = difficulty != MatchConfig.Difficulty.EASY \
		and personality.ritual_golem(cache.population) != &""
	# Tech branches (user spec 2026-12-21): sawmill/steam factory and animal farm in this AI's order.
	counts["tech_rungs"] = personality.tech_rungs(cache.population)
	counts["ritual_unlocked"] = tribe.building_unlocked(&"ritual_chamber")
	# Since 2026-12-21 the watchtower needs a finished temple or fire temple, the chamber the tower.
	counts["watchtower_unlocked"] = tribe.building_unlocked(&"watchtower")
	# Since 2026-12-20 the forester needs a finished barracks (Tribe.BUILDING_PREREQUISITES).
	counts["forester_unlocked"] = tribe.building_unlocked(&"forester")
	# Bretter (Paket 2): the sawmill after the training hall, board towers once
	# enough boards lie in the store (a site without boards would only stall).
	counts["sawmill_unlocked"] = tribe.building_unlocked(&"sawmill")
	counts["reinforced_unlocked"] = tribe.building_unlocked(&"reinforced_watchtower")
	counts["steam_factory_unlocked"] = tribe.building_unlocked(&"steam_factory")
	counts["animal_farm_unlocked"] = tribe.building_unlocked(&"animal_farm")
	counts["nature_grove_unlocked"] = tribe.building_unlocked(&"nature_grove")
	var boards: int = 0
	for sm in cache.sawmills:
		if is_instance_valid(sm):
			boards += (sm as Sawmill).stored_boards()
	counts["boards_stored"] = boards
	# A kind on hold (_hold_kind) counts as amply built, so every rung asking for it is passed over.
	for held in _no_plot_until.keys():
		if int(_no_plot_until[held]) <= _tick_count:
			_no_plot_until.erase(held)
			continue
		counts[held] = HELD_KIND_COUNT
		counts["plot_short"] = true
		if held == &"wood_depot":
			counts["forward_depot"] = HELD_KIND_COUNT
	return AIState.next_building_kind(counts)


## True while the standing army is below the personality's home guard.
func _below_guard(cache: TickCache) -> bool:
	return cache.army_count < personality.guard_size(cache.population)


## The personality's army mix as [warrior, firewarrior, preacher].
func _army_shares() -> Array:
	return [personality.share_warrior, personality.share_firewarrior,
		personality.share_preacher]


## Braves this AI keeps out of training (personality share).
func _min_economy(cache: TickCache) -> int:
	return personality.min_economy_braves(cache.population)


## Kept as a thin wrapper so existing tests can ask for the next SCENE.
func _next_building_scene(cache: TickCache) -> PackedScene:
	var kind: StringName = next_building_kind(cache)
	return BUILD_SCENES.get(kind) as PackedScene


# --- Wood logistics (phase 10e, 2.2) ----------------------------------------------

## Standing wood crews: {"units": Array[Unit], "area": Rect2}. Membership is
## derived from Brave.has_chop_area(), NEVER from State.IDLE — right after
## order_chop_area the brave has not ticked yet and is still IDLE, so an
## IDLE-based check would discard the crew one tick after creating it.
var _wood_crews: Array[Dictionary] = []
var _grove_cache: Array[Rect2] = []
## TICK the cache was filled on — not a per-call counter: next_building_kind and
## the wood tick both ask, so a call counter would expire the TTL twice as fast
## and re-walk every position bucket for nothing.
var _grove_cache_tick: int = -100000
var _grove_cache_from: Vector2i = Vector2i(-1000, -1000)


## The AI's own wood supply. Before 10e it had NO gathering orders at all: wood
## only ever came from BuildingManager._recruit_workers pulling idle braves
## within 30 m of a site, which stalls the moment the nearby trees are gone.
## Crews use the very same order_chop_area command as the player.
func _tick_wood_logistics(cache: TickCache) -> void:
	if commands == null or tree_manager == null or nav_grid == null:
		return
	if _tick_count % Balance.AI_WOOD_TICK_INTERVAL != 0:
		return
	_prune_wood_crews()
	_tick_repairs(cache)
	_tick_supply_runs(cache)
	var need: int = _uncovered_wood(cache)
	# At most one load per cutter plus the rounding slack of the last crew.
	var capacity: int = Balance.AI_WOOD_CREW_SIZE * Brave.CARRY_CAPACITY
	var target_crews: int = mini(AIState.wood_crew_count(cache.brave_count),
		ceili(float(need) / capacity))
	# A deliberately planted spell grove keeps its own harvest order.
	for i in range(_wood_crews.size() - 1, -1, -1):
		if _wood_crews.size() <= target_crews:
			break
		if _wood_crews[i].get("spell", false):
			continue
		for worker in _wood_crews[i].units:
			worker.retire_area_order()
		_wood_crews.remove_at(i)
	if _wood_crews.size() >= target_crews:
		return
	# Escort the blocked sites first: a stalled site has workers waiting on wood
	# that nobody is bringing.
	var escorted: int = 0
	for site in cache.stalled_sites:
		if escorted >= Balance.AI_STALLED_ESCORTS_PER_TICK:
			break
		_send_escort_if_remote(cache, site.cell)
		escorted += 1
	var groves: Array[Rect2] = _grove_candidates_cached(
		nav_grid.cell_to_world(base_anchor))
	if groves.is_empty():
		return
	for grove in groves:
		if _wood_crews.size() >= target_crews:
			break
		if cache.idle_left() < Balance.AI_WOOD_CREW_SIZE:
			break
		if _grove_is_taken(grove):
			continue
		var crew: Array[Unit] = cache.take_idle(Balance.AI_WOOD_CREW_SIZE)
		if commands.order_chop_area(crew, grove, PackedVector2Array(), true) > 0:
			_wood_crews.append({"units": crew, "area": grove})
			break   # spread distant path searches over several logistics ticks


## Drops crew members that lost their area order (any other order clears it via
## Brave._interrupt_tasks, and a worked-out area clears it through _stop_all) and
## disbands crews that shrank below half strength — their remnants are idle
## again and get folded into a fresh crew next round.
func _prune_wood_crews() -> void:
	var kept: Array[Dictionary] = []
	for crew in _wood_crews:
		var alive: Array[Unit] = []
		for unit in crew["units"]:
			if is_instance_valid(unit) and unit is Brave \
					and (unit as Brave).has_chop_area():
				alive.append(unit)
		if alive.size() >= Balance.AI_WOOD_CREW_SIZE / 2:
			crew["units"] = alive
			kept.append(crew)
		else:
			for worker in alive:
				worker.retire_area_order()
	_wood_crews = kept


func _grove_is_taken(grove: Rect2) -> bool:
	for crew in _wood_crews:
		if (crew["area"] as Rect2).get_center().distance_to(grove.get_center()) < 1.0:
			return true
	return false


## Grove list around `from`, cached for AI_WOOD_GROVE_TTL_TICKS (the scan walks
## every position bucket; the nearest groves do not move second-to-second).
func _grove_candidates_cached(from: Vector3) -> Array[Rect2]:
	var from_cell: Vector2i = nav_grid.world_to_cell(from)
	if _grove_cache_from == from_cell \
			and _tick_count - _grove_cache_tick <= Balance.AI_WOOD_GROVE_TTL_TICKS:
		return _grove_cache
	_grove_cache = tree_manager.grove_candidates(from, Balance.AI_MAX_WOOD_CREWS + 1)
	_grove_cache_from = from_cell
	_grove_cache_tick = _tick_count
	return _grove_cache


## True when the best grove is far enough from the base that a forward rack pays
## for itself (drives the "wood_depot" branch of the build order).
func _best_grove_is_remote() -> bool:
	if tree_manager == null or nav_grid == null:
		return false
	var base_world: Vector3 = nav_grid.cell_to_world(base_anchor)
	var groves: Array[Rect2] = _grove_candidates_cached(base_world)
	if groves.is_empty():
		return false
	var centre: Vector2 = groves[0].get_center()
	return centre.distance_to(Vector2(base_world.x, base_world.z)) \
		> Balance.AI_FORWARD_DEPOT_DISTANCE


## Anchor cell for a forward rack: the centre of the best grove.
func _forward_depot_anchor() -> Vector2i:
	if tree_manager == null or nav_grid == null:
		return Vector2i(-1, -1)
	var groves: Array[Rect2] = _grove_candidates_cached(
		nav_grid.cell_to_world(base_anchor))
	if groves.is_empty():
		return Vector2i(-1, -1)
	var centre: Vector2 = groves[0].get_center()
	return nav_grid.world_to_cell(Vector3(centre.x, 0.0, centre.y))


# --- Hunt (plans/10p stage 5) ------------------------------------------------------

## Braves out hunting: {"unit": Brave, "animal": Animal, "since": tick}. Not saved: a
## loaded AI sends new ones.
var _hunters: Array[Dictionary] = []
## Hunts ordered so far (diagnostics, tests).
var hunts_ordered: int = 0
## How the hunts ended (diagnostics): reason -> count.
var dbg_hunt_ends: Dictionary = {}


## Sends single braves after animals near the own reincarnation site, one per animal, while
## hut people are without meat and the economy crew is complete. Knows only animals in the
## tribe's sight, leaves every herd two grown ones to breed, and does not hunt while the
## village is threatened (hunters without prey are called back).
func _tick_hunt(cache: TickCache, threat: Dictionary) -> void:
	_prune_hunters(not threat.is_empty())
	if _tick_count % Balance.AI_HUNT_TICK_INTERVAL != 0 or not threat.is_empty():
		return
	if AnimalHarm.manager() == null or commands == null or nav_grid == null \
			or tribe.meat_paused():
		return
	var housed: int = tribe.housed_breeders()
	var uncovered: int = housed - tribe.farm_meat_people(housed) - tribe.hunt_meat_people(housed) \
		- _hunters.size() * Balance.MEAT_BUFF_PEOPLE
	var spare: int = cache.brave_count - _min_economy(cache)
	while _hunters.size() < Balance.AI_HUNT_MAX_HUNTERS and spare > 0 \
			and uncovered >= Balance.AI_HUNT_MIN_UNCOVERED and cache.idle_left() > 0:
		var quarry: Animal = _hunt_quarry()
		if quarry == null:
			return
		var hunter: Array[Unit] = cache.take_idle_near(quarry.position, nav_grid)
		if hunter.is_empty() or commands.order_attack_animal(hunter, quarry, false) == 0:
			return
		_hunters.append({"unit": hunter[0], "animal": quarry, "since": _tick_count})
		hunts_ordered += 1
		spare -= 1
		uncovered -= Balance.MEAT_BUFF_PEOPLE


## Drops hunters whose hunt is over. `call_off` (the village is threatened) and a hunt that
## takes too long end it for those who carry no prey yet.
func _prune_hunters(call_off: bool) -> void:
	var kept: Array[Dictionary] = []
	for h in _hunters:
		var b = h["unit"]   # untyped: may be freed
		if not is_instance_valid(b) or b.state == Unit.State.DEAD or b.tribe_id != tribe.id:
			_note_hunt_end(&"hunter lost")
			continue
		var late: bool = _tick_count - int(h["since"]) > Balance.AI_HUNT_TIMEOUT_TICKS
		if b.hunt_animal != null and (call_off or late):
			b._end_hunt()
			_note_hunt_end(&"called off" if call_off else &"too long")
			continue
		if b.hunt_animal != null or b.hunt_prey:
			h["prey"] = b.hunt_prey
			kept.append(h)
		elif bool(h.get("prey", false)):
			_note_hunt_end(&"brought home or prey lost")
		else:
			_note_hunt_end(&"quarry lost" if (h["animal"] as Animal).is_alive() else &"quarry dead")
	_hunters = kept


func _note_hunt_end(reason: StringName) -> void:
	dbg_hunt_ends[reason] = int(dbg_hunt_ends.get(reason, 0)) + 1


## The nearest animal to the own reincarnation site (else the base anchor) this tribe may
## hunt now, or null.
func _hunt_quarry() -> Animal:
	var home: Vector3 = nav_grid.cell_to_world(base_anchor)
	for b in tribe.buildings:
		if is_instance_valid(b) and b is ReincarnationSite and b.health > 0:
			home = b.delivery_point()
			break
	var best: Animal = null
	var best_d: float = INF
	for a in AnimalHarm.near(home, Balance.AI_HUNT_RADIUS):
		var d: float = _flat_span(home, a.position)
		if d >= best_d or a.hunters > 0 or not a.is_grown() or a.is_tumbling():
			continue
		if AnimalHarm.unhunted_grown(a.herd) <= Balance.AI_HUNT_HERD_KEEP:
			continue
		if not AnimalHarm.visible_to(tribe.id, a.position) \
				or not nav_grid.same_island(home, a.position) or _enemy_near(a.position):
			continue
		best_d = d
		best = a
	return best


## Does an enemy this tribe sees stand near `pos`?
func _enemy_near(pos: Vector3) -> bool:
	for u in unit_manager.get_units_in_radius(pos, Balance.AI_HUNT_ENEMY_RADIUS):
		if u.tribe_id != tribe.id and u.state != Unit.State.DEAD and _sees(u):
			return true
	return false


# --- TRAIN -------------------------------------------------------------------------

## Sends idle braves into training, spread over the camps by deficit vs. the
## target mix (warriors AND firewarriors AND preachers get trained — the
## counts are advanced per assignment, so one batch rotates through the
## kinds); keeps a minimum economy crew.
func _tick_train(cache: TickCache) -> void:
	var reserve: int = maxi(_min_economy(cache),
		ceili(cache.population * Balance.AI_TRAINING_RESERVE[difficulty]))
	var spare: int = cache.brave_count - reserve
	var preparing: bool = golem_ai != null and golem_ai.preparing()
	if preparing or difficulty != MatchConfig.Difficulty.HARD:
		spare -= cache.braves_in_training + cache.sent_to_training
	if preparing:
		spare -= Balance.AI_GOLEM_RAISE_SPARE
	if spare <= 0:
		return
	var counts: Dictionary = cache.kind_counts.duplicate()
	var batch_size: int = mini(mini(AIState.train_batch(cache.brave_count), spare),
		cache.idle_left())
	var left: int = batch_size
	while left > 0:
		var sent: int = 0
		# Biggest deficit whose camp actually stands and is usable.
		for kind in _training_order(cache, counts):
			# The least loaded camp of this kind that is below the AI's queue limit
			# (2026-11-23) — none: all lines of this kind are full, try the next kind.
			var building: TrainingBuilding = _camp_with_room(cache, kind)
			if building == null:
				continue
			# The Naturhain takes braves in pairs (2026-12-29): never open one with a single brave.
			var need: int = 1
			if building is NatureGrove:
				need = AIState.grove_braves_needed(building.queue_load())
				if need > left or need > cache.idle_left():
					continue
			# Claimed only once a camp is found — a kind without a camp must not
			# burn a brave from the pool.
			var braves: Array[Unit] = cache.take_idle(need)
			if braves.is_empty():
				return
			commands.order_train(building, braves)
			counts[kind] += 1
			cache.sent_to_training += braves.size()
			sent = braves.size()
			break
		if sent == 0:
			return   # every line is full
		left -= sent


## The kinds to train next, biggest deficit against the army mix first. Hirschkrieger count as
## warriors there; which of the two gets the warriors' place says AIState.warrior_share_kinds.
func _training_order(cache: TickCache, counts: Dictionary) -> Array[StringName]:
	var warriors: int = counts[&"warrior"]
	var stags: int = counts[&"stag_warrior"]
	var order: Array[StringName] = []
	for kind in AIState.training_kind_order(warriors + stags, counts[&"firewarrior"],
			counts[&"preacher"], _army_shares()):
		if kind == &"warrior":
			order.append_array(AIState.warrior_share_kinds(warriors, stags,
				cache.camps_by_kind.has(&"nature_grove")))
		else:
			order.append(kind)
	return order


## AI ticks in a row a brave has been alone at a Naturhain (AI_GROVE_LONE_TICKS).
var _grove_lone_ticks: int = 0


## Sends the missing partner to a brave alone at the Naturhain: his mate died on the way, or a
## hut's rally point sent him there by himself. At once from the surplus, otherwise after
## AI_GROVE_LONE_TICKS from the economy crew too, so nobody waits at the door for good.
func _tick_grove_pairs(cache: TickCache) -> void:
	var lone: Array[TrainingBuilding] = []
	for b in cache.camp_lists.get(&"nature_grove", []):
		var grove: TrainingBuilding = b as TrainingBuilding
		if is_instance_valid(grove) and grove.has_queue_room() \
				and AIState.grove_braves_needed(grove.queue_load()) \
				< Balance.NATURE_GROVE_BRAVES_PER_UNIT:
			lone.append(grove)
	if lone.is_empty():
		_grove_lone_ticks = 0
		return
	_grove_lone_ticks += 1
	if cache.brave_count <= _min_economy(cache) \
			and _grove_lone_ticks < Balance.AI_GROVE_LONE_TICKS:
		return
	for grove in lone:
		var partner: Array[Unit] = cache.take_idle_near(grove.edge_spawn_position(), nav_grid)
		if partner.is_empty():
			return
		commands.order_train(grove, partner)
		cache.sent_to_training += 1


# --- ATTACK ------------------------------------------------------------------------

## Marches the army (attack-move engages on contact) at the nearest enemy
## building — fallback: nearest enemy unit. Spells are cast by the global
## per-tick heuristic.
func _tick_attack(cache: TickCache, threat: Dictionary = {}) -> void:
	_attack_order_countdown -= 1
	if _attack_order_countdown > 0:
		return
	_attack_order_countdown = ATTACK_ORDER_TICKS
	var marching: Array[Unit] = _marching_only(cache.army)
	if not threat.is_empty():
		marching = _without(marching, _intercept_raiders(marching, threat))
	var target: Vector3 = _attack_target_position(not threat.is_empty())
	if target == Vector3.INF:
		return
	var squad: Array[Unit] = []
	for u in marching:
		# The Genesis golem guards the village, and joins only while that is safe (2026-11-23).
		if golem_ai == null or golem_ai.joins_wave(u):
			squad.append(u)
	# Ward breaking (phase 10m): the target sits under a manned enemy watchtower —
	# siege vehicles and the nearest melee fighters go for the tower itself.
	if _ward_tower != null:
		squad = _without(squad, _storm_warding_tower(squad, cache.army, _ward_tower))
	var shaman: Unit = tribe.shaman
	if _shaman_alive() and shaman.state != Unit.State.CAST \
			and not _tick_unblock_path(target):
		squad.append(shaman)
	if not squad.is_empty():
		commands.order_move(squad, target, false, true)   # attack-move


## A small raid during a wave: send local reinforcements, never turn the
## front line around. Keep at least half the mobile force on the offensive.
func _intercept_raiders(marching: Array[Unit], threat: Dictionary) -> Array[Unit]:
	var pos: Vector3 = threat["pos"]
	var local: Array[Unit] = []
	for u in marching:
		if not (u is CrewedVehicle) and not (u is Golem) and u.can_take_orders() \
				and _near_home(u.position):
			local.append(u)
	local.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.position.distance_squared_to(pos) < b.position.distance_squared_to(pos))
	var count: int = mini(int(threat["count"]) + 1, marching.size() / 2)
	var guards: Array[Unit] = local.slice(0, count)
	if not guards.is_empty():
		commands.order_move(guards, pos, false, true)
	return guards


# --- Terrain unblocking (attack path via landbridge/sink) --------------------------

## Terrain spells can cut the AI off (e.g. the only ramp to a plateau base
## removed): the attack target then sits on another nav island. The shaman
## walks to the edge of her island toward the target and casts LANDBRIDGE
## across the gap — partial bridges allowed (capped at the cast range); every
## cast grows her island until the ways are joined and the march resumes.
## SINK on a raised barrier is the fallback when the landbridge is out of
## charges. The army keeps its attack-move order meanwhile (partial paths
## gather it at the edge).

## The shaman counts as "at the island edge" within this distance of it.
const UNBLOCK_EDGE_DIST: float = 2.5
## Sampling step (metres) along the shaman->target line.
const UNBLOCK_STEP: float = 1.0
## A barrier at least this much above the island edge counts as a wall the
## sink fallback may cut down (lower gaps are the landbridge's job).
const UNBLOCK_WALL_MIN_STEP: float = 1.5

## Returns true while the shaman is busy unblocking the path to `target`
## (the caller then leaves her out of the march order). False when the target
## is reachable on foot — the normal attack-move handles it.
func _tick_unblock_path(target: Vector3) -> bool:
	if nav_grid == null or commands == null or not _shaman_alive():
		return false
	var shaman: Unit = tribe.shaman
	if shaman.garrison_housed:
		return false
	if nav_grid.same_island(shaman.position, target):
		return false
	var edge: Vector3 = _island_edge_toward(shaman.position, target)
	if edge == Vector3.INF:
		return false
	if Vector2(shaman.position.x - edge.x, shaman.position.z - edge.z).length() \
			> UNBLOCK_EDGE_DIST:
		commands.order_move([shaman] as Array[Unit], edge)
		return true
	# At the edge: bridge toward the target. A point on the far island within
	# cast range connects directly; otherwise the farthest point along the
	# line (partial bridge over the gap, continued next casts).
	var bridge: Spell = tribe.get_spell(&"landbridge")
	if bridge != null and bridge.charges > 0:
		var cast_at: Vector3 = _bridge_cast_point(shaman.position, target,
			bridge.cast_range - 1.0)
		if _cast(&"landbridge", cast_at):
			if debug_log:
				print("KI %d: Landbrücke zum Angriffsziel (%.0f/%.0f)" % [
					tribe.id, cast_at.x, cast_at.z])
			return true
	var sink: Spell = tribe.get_spell(&"sink")
	if sink != null and sink.charges > 0:
		var wall: Vector3 = _wall_point_toward(shaman.position, target,
			sink.cast_range - 1.0)
		if wall != Vector3.INF and _sink_would_flood_caster(shaman, wall):
			wall = Vector3.INF   # too close on low ground — wait for a landbridge
		if wall != Vector3.INF and _cast(&"sink", wall):
			if debug_log:
				print("KI %d: Absinken schneidet Barriere (%.0f/%.0f)" % [
					tribe.id, wall.x, wall.z])
			return true
	return true   # blocked, nothing castable yet — hold at the edge for charges


## Walkable point on the shaman's island nearest to `target` along the
## straight line — the "shore" the bridge is built from. INF without an
## island label (shouldn't happen for a live shaman).
func _island_edge_toward(from: Vector3, target: Vector3) -> Vector3:
	var my_island: int = nav_grid.island_at(
		nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(from)))
	if my_island < 0:
		return Vector3.INF
	var flat_from: Vector2 = Vector2(from.x, from.z)
	var flat_to: Vector2 = Vector2(target.x, target.z)
	var dist: float = flat_from.distance_to(flat_to)
	if dist < 0.001:
		return from
	var dir: Vector2 = (flat_to - flat_from) / dist
	var edge_cell: Vector2i = nav_grid.world_to_cell(from)
	var t: float = UNBLOCK_STEP
	while t < dist:
		var p: Vector2 = flat_from + dir * t
		var cell: Vector2i = nav_grid.world_to_cell(Vector3(p.x, 0.0, p.y))
		if nav_grid.island_at(cell) == my_island:
			edge_cell = cell
		t += UNBLOCK_STEP
	return nav_grid.cell_to_world(edge_cell)


## Landbridge target: the first point of ANOTHER island along the line within
## `reach` (direct connection), else the farthest point at `reach` (partial
## bridge over water / down a canyon).
func _bridge_cast_point(from: Vector3, target: Vector3, reach: float) -> Vector3:
	var flat_from: Vector2 = Vector2(from.x, from.z)
	var flat_to: Vector2 = Vector2(target.x, target.z)
	var dist: float = flat_from.distance_to(flat_to)
	var dir: Vector2 = (flat_to - flat_from) / maxf(dist, 0.001)
	var my_island: int = nav_grid.island_at(
		nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(from)))
	var limit: float = minf(reach, dist)
	var t: float = UNBLOCK_STEP
	while t <= limit:
		var p: Vector2 = flat_from + dir * t
		var isl: int = nav_grid.island_at(nav_grid.world_to_cell(Vector3(p.x, 0.0, p.y)))
		if isl >= 0 and isl != my_island:
			return Vector3(p.x, 0.0, p.y)   # lands on the far shore
		t += UNBLOCK_STEP
	var far: Vector2 = flat_from + dir * limit
	return Vector3(far.x, 0.0, far.y)


## The sink also lowers the ground under the caster (smoothstep falloff over
## its radius): on low coastal ground that would flood the shaman's own feet
## and drown her. True when casting at `wall` is unsafe for the caster.
func _sink_would_flood_caster(shaman: Unit, wall: Vector3) -> bool:
	var d: float = Vector2(wall.x - shaman.position.x,
		wall.z - shaman.position.z).length()
	if d >= SinkSpell.RADIUS:
		return false
	var t: float = clampf((SinkSpell.RADIUS - d) / SinkSpell.RADIUS, 0.0, 1.0)
	var falloff: float = t * t * (3.0 - 2.0 * t)
	return shaman.position.y - SinkSpell.DEPTH * falloff <= TerrainData.SEA_LEVEL + 0.4


## First point along the line (within `reach`) whose ground rises clearly
## ABOVE the shaman's level — a raised wall the sink fallback can cut down.
## INF when the blockade is not a wall (water/chasm -> landbridge only).
func _wall_point_toward(from: Vector3, target: Vector3, reach: float) -> Vector3:
	var flat_from: Vector2 = Vector2(from.x, from.z)
	var flat_to: Vector2 = Vector2(target.x, target.z)
	var dist: float = flat_from.distance_to(flat_to)
	var dir: Vector2 = (flat_to - flat_from) / maxf(dist, 0.001)
	var limit: float = minf(reach, dist)
	var t: float = UNBLOCK_STEP
	while t <= limit:
		var p: Vector2 = flat_from + dir * t
		var cell: Vector2i = nav_grid.world_to_cell(Vector3(p.x, 0.0, p.y))
		var h: float = nav_grid.cell_to_world(cell).y
		if h > from.y + UNBLOCK_WALL_MIN_STEP:
			return Vector3(p.x, 0.0, p.y)
		t += UNBLOCK_STEP
	return Vector3.INF


# --- DEFEND ------------------------------------------------------------------------

## Distance from our base to the NEAREST ENEMY base, in cells (10g Teil 5).
##
## The map size alone is not the measure: island (144) with four tribes is cramped
## (nearest neighbour 40,7 cells — MapGenerator._circle_anchors puts the anchors on
## a circle of radius 0,2 * size), plateau (144) with its corner anchors is not
## (80 cells). What matters is the measured distance.
##
## Source: every foreign tribe's reincarnation site — it stands on the anchor and
## never moves. If one is gone (10d self-destruction) its nearest other building
## counts; with nothing at all, the full map edge (i.e. "off the map"). Recomputed every
## AI_ARENA_TTL_TICKS: one pass over ALL buildings, the only place this phase looks
## at foreign ones.
##
## Side product and just as important: _enemy_anchors, the anchor position per
## foreign tribe id — the territory test in _detect_threat needs it.
func _arena_span() -> float:
	if _tick_count - _arena_span_tick <= Balance.AI_ARENA_TTL_TICKS \
			and _arena_span_cache >= 0.0:
		return _arena_span_cache
	_arena_span_tick = _tick_count
	_enemy_anchors = {}
	var fallback: Dictionary = {}
	if fog != null and fog.enabled:
		# Fog of war: the remembered enemy buildings (the reincarnation sites are known
		# from the start).
		for rec in _fog_memory():
			if rec["site"]:
				_enemy_anchors[rec["tribe"]] = rec["pos"]
			elif not fallback.has(rec["tribe"]):
				fallback[rec["tribe"]] = rec["pos"]
	elif building_manager != null:
		for b in building_manager.buildings:
			if not is_instance_valid(b) or b.health <= 0 or b.tribe_id == tribe.id:
				continue
			if b is ReincarnationSite:
				_enemy_anchors[b.tribe_id] = b.center_world()
			elif not fallback.has(b.tribe_id):
				fallback[b.tribe_id] = b.center_world()
	for id in fallback:
		if not _enemy_anchors.has(id):
			_enemy_anchors[id] = fallback[id]
	var here: Vector3 = nav_grid.cell_to_world(base_anchor) if nav_grid != null \
		else Vector3.ZERO
	var best: float = INF
	for id in _enemy_anchors:
		best = minf(best, _flat_span(here, _enemy_anchors[id]))
	if best == INF:
		# No enemy building anywhere: the nearest enemy base is effectively off the
		# map, so the proxy is the FULL map edge — not half of it as before.
		# Half the edge is a value that must clear AI_CRAMPED_ARENA to mean "open",
		# and it stopped doing so when the threshold grew with the disc maps in 10j
		# (128 * 0.5 = 64 < 68 flipped every enemy-less world to CRAMPED and with
		# it the whole build order). The full edge is monotone in map size and
		# unambiguously open on every real map (smallest is 144).
		best = float(nav_grid.terrain.size) if nav_grid != null \
			else float(MapGenerator.STANDARD_SIZE)
	_arena_span_cache = best
	return best


## Defence radius of this AI: the arena rule times the personality factor.
func _defend_radius() -> float:
	return AIState.defend_radius(_arena_span()) * personality.defend_radius_mult


## Settlement anchors: the cramped arena keeps its compact value, the open arena
## follows the personality (the economist spreads wider, the defender stays compact).
func _settlement_anchor_limit() -> int:
	if AIState.is_cramped(_arena_span()):
		return mini(Balance.AI_MAX_SETTLEMENT_ANCHORS_CRAMPED, personality.settlement_anchors)
	return personality.settlement_anchors


func _flat_span(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## True while `pos` is closer to OUR anchor than to the anchor of `enemy_tribe`.
##
## This is the fix that needs no threshold at all: without it, neighbours standing
## around at HOME counted as a threat whenever the fixed 32 m defence radius
## reached their base — which on the island it always did. The consequence was
## permanent: the wood logistics was skipped every tick, _tick_attack never ran,
## and _tick_defend threw braves at them.
func _in_own_territory(pos: Vector3, enemy_tribe: int, here: Vector3) -> bool:
	var theirs = _enemy_anchors.get(enemy_tribe)
	if theirs == null:
		return true   # no known enemy anchor: cannot tell, stay defensive
	return _flat_span(pos, here) <= _flat_span(pos, theirs)


## Enemies near the base anchor: nearest enemy unit + head count. Empty
## dictionary when the village is safe.
func _detect_threat() -> Dictionary:
	if unit_manager == null or nav_grid == null:
		return {}
	var anchor_world: Vector3 = nav_grid.cell_to_world(base_anchor)
	# 10g: the radius follows the arena instead of being a fixed 32 m, and an enemy
	# only counts while it is closer to OUR anchor than to its own. Both together
	# end the island failure where the neighbouring base itself was a permanent
	# "threat" (see _in_own_territory).
	var radius: float = _defend_radius()
	var nearest: Unit = null
	var nearest_dist: float = INF
	# The nearest enemy that is NOT a golem — the militia's target (2026-11-21: braves
	# are never sent against a golem, they would only feed it kills).
	var foot: Unit = null
	var foot_dist: float = INF
	var foot_count: int = 0
	var golem: Golem = null
	var count: int = 0
	for unit in unit_manager.get_units_in_radius(anchor_world, radius):
		if unit.tribe_id == tribe.id or unit.state == Unit.State.DEAD or not _sees(unit):
			continue
		if unit is CrewedVehicle and not unit.auto_attackable():
			continue
		if not _in_own_territory(unit.position, unit.tribe_id, anchor_world):
			continue
		# An enemy golem weighs by its health (2026-11-21), not as one man.
		count += AIGolems.power_of(unit)
		var d: float = unit.position.distance_to(anchor_world)
		if d < nearest_dist:
			nearest_dist = d
			nearest = unit
		if unit is Golem:
			if golem == null or unit.health > golem.health:
				golem = unit as Golem
		else:
			foot_count += 1
			if d < foot_dist:
				foot_dist = d
				foot = unit
	if nearest == null:
		return {}
	return {"enemy": nearest, "count": count, "pos": nearest.position, "foot": foot,
		"foot_count": foot_count, "golem": golem}


## Defends the village when there is a fighting chance: army + shaman move in
## (attack-move engages), and when they alone are outnumbered, idle
## braves join as militia (explicit attack order — braves have no aggro).
## Hopeless odds: no suicide charge, the shaman keeps casting from the base.
func _tick_defend(cache: TickCache, threat: Dictionary) -> void:
	_attack_order_countdown -= 1
	if _attack_order_countdown > 0:
		return
	_attack_order_countdown = ATTACK_ORDER_TICKS
	var army: Array[Unit] = cache.army
	var enemy_count: int = threat.get("count", 1)
	var army_power: int = 0
	for u in army:
		army_power += AIGolems.power_of(u)   # own golems by their health (2026-11-21)
	var core_power: float = float(army_power) \
		+ (SHAMAN_POWER if cache.shaman_alive else 0.0)
	var full_power: float = core_power + float(cache.idle_left()) * BRAVE_POWER
	if full_power < float(enemy_count) * DEFEND_CHANCE_FACTOR:
		return   # hopeless — spells only
	var defenders: Array[Unit] = _marching_only(army)
	# An enemy golem in the village (2026-11-21): the firewarriors take it on directly —
	# fire burns a golem at full rate and they strike from beyond its reach.
	var golem = threat.get("golem")
	if golem != null and is_instance_valid(golem) and golem.state != Unit.State.DEAD:
		var gunners: Array[Unit] = []
		var rest: Array[Unit] = []
		for u in defenders:
			if u.unit_kind() == &"firewarrior":
				gunners.append(u)
			else:
				rest.append(u)
		if not gunners.is_empty():
			commands.order_attack(gunners, golem)
		defenders = rest
	var shaman: Unit = tribe.shaman
	if _shaman_alive() and shaman.state != Unit.State.CAST:
		defenders.append(shaman)
	if not defenders.is_empty():
		commands.order_move(defenders, threat.get("pos"), false, true)   # attack-move
	# Militia only when the army alone is outnumbered. Idle braves only — the
	# pool never holds workers on sites or trainees in a queue.
	if core_power < float(enemy_count):
		# 10g: gedeckelt. Vorher nahm die Miliz ALLE idle Braves — bei BRAVE_POWER
		# 0,5 sterben zwanzig fuer zehn Kampfkraft, und sie sind gleichzeitig die
		# ganze Wirtschaft.
		# 2026-11-21: and no more than there are melee seats around the enemies on foot —
		# a brave without a seat takes the next enemy with room, and next to an enemy
		# golem that is the golem (it has many seats).
		var want: int = AIState.militia_count(cache.idle_left())
		if threat.get("golem") != null:
			want = mini(want, int(threat.get("foot_count", 0)) * Unit.MAX_MELEE_ATTACKERS)
		var braves: Array[Unit] = cache.take_idle(want)
		# Never against a golem (2026-11-21): the nearest enemy on foot, else nobody.
		var enemy = threat.get("foot")
		if not braves.is_empty() and enemy != null and is_instance_valid(enemy):
			commands.order_attack(braves, enemy)
			dbg_militia_orders += braves.size()


## The squad members that still need a march order — everyone EXCEPT the ones
## currently tearing down an enemy building.
##
## Why this filter exists (user report 2026-08-05: "the AI cannot attack the wood
## depot"): Unit.order_move() clears attack_building on purpose ("a move order
## also breaks off a building assault"), and _tick_attack/_tick_defend re-issue
## the attack-move to the WHOLE army every ATTACK_ORDER_TICKS. So every assault
## an AI unit started was cancelled a few seconds later — the AI could never
## finish off ANY building. It shows up worst on the 1x1 wood depot, which should
## fall in seconds. Units already on a building keep their target; the refresh
## still herds everyone who is merely marching.
func _marching_only(squad: Array[Unit]) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in squad:
		if not is_instance_valid(u):
			continue
		var target = u.attack_building
		if target != null and is_instance_valid(target) and target.health > 0:
			continue
		# Already INSIDE, demolishing (State.RAID clears attack_building on
		# entry). Since 2026-09-05 an explicit order pulls a raider back out of
		# the building — this refresh must therefore skip them too, or the AI
		# would yank its own demolishers out every ATTACK_ORDER_TICKS.
		if u.raiding_building != null and is_instance_valid(u.raiding_building):
			continue
		# Mid-cast (a preacher channelling a conversion, the shaman's wind-up): a
		# fresh order_move would break the sermon every ATTACK_ORDER_TICKS — the
		# preacher resumes the attack-move on its own once the conversion is done
		# (Preacher._resume_route_or_idle, 2026-09-06).
		if u.state == Unit.State.CAST:
			continue
		# In a fight with a living unit (2026-12-07): Unit.order_move ends the attack,
		# so the refresh broke EVERY duel of the wave every ATTACK_ORDER_TICKS — the
		# fighters walked off, re-planned and re-engaged on the next scan. They resume
		# the attack-move on their own once the target is down (_retarget_or_idle).
		if u.state == Unit.State.ATTACK and u._target_valid(u.attack_target):
			continue
		# A seated golem takes no orders anyway (it stands up on its own, AIGolems).
		if u is Golem and (u as Golem).is_sit_locked():
			continue
		# A golem on its way home to heal stays out of every march (AIGolems, 2026-11-23).
		if golem_ai != null and golem_ai.is_retreating(u):
			continue
		out.append(u)
	return out


## Nearest ATTACKABLE enemy building (to the base anchor); none left -> nearest
## enemy unit; nothing -> INF.
##
## The is_attackable() filter is what makes the AI pursue the actual win
## condition (10g): the enemy reincarnation circle stands on its base anchor and
## was usually the nearest building, so the whole attack wave marched at an
## invulnerable ring while the tribe's FOLLOWERS lived on. Filtered out, the
## existing "nearest enemy unit" fallback takes over — and that is exactly the
## 10d defeat chain: last follower dies -> the circle sinks itself -> the shaman
## dies -> the tribe is out.
func _attack_target_position(ignore_raiders: bool = false) -> Vector3:
	# The chosen target tribe first (2026-12-05, _update_target_tribe); the old
	# "nearest enemy anything" stays the fallback.
	var only: int = tribe.ai_target_tribe
	var aimed: Vector3 = Vector3.INF
	if only >= 0:
		aimed = _nearest_target_of(only, ignore_raiders)
	if aimed == Vector3.INF:
		aimed = _nearest_target_of(-1, ignore_raiders)
	# Ward breaking (phase 10m): a target under a manned enemy watchtower is out of
	# the shaman's reach — the wave goes for that tower first.
	_ward_tower = _warding_tower_at(aimed)
	return _ward_tower.center_world() if _ward_tower != null else aimed


# --- Ward breaking (phase 10m, user spec 2026-12-07) -------------------------------

## The manned enemy watchtower whose spell ward covers `pos`, or null.
func _warding_tower_at(pos: Vector3) -> Watchtower:
	if pos == Vector3.INF or commands == null or tribe == null:
		return null
	return commands.spell_ward_at(tribe, pos)


## Sends units of `squad` against the warding `tower`: crewed catapults and fire
## rams lock onto it at any distance (the catapult's 16 m outrange the ward), and
## melee fighters within AI_WARD_STORM_RADIUS storm it up to AI_WARD_STORM_UNITS
## (counting those of `army` already at it) — the storm throws the crew out and
## the ward falls. A plain attack-move would only take the tower once no enemy
## unit stands near (buildings are the lowest auto target). Returns the units
## ordered here, which the caller leaves out of its attack-move.
func _storm_warding_tower(squad: Array[Unit], army: Array[Unit],
		tower: Watchtower) -> Array[Unit]:
	var ordered: Array[Unit] = []
	if tower == null or not is_instance_valid(tower) or tower.health <= 0 \
			or not tower.wards_spells() or commands == null:
		return ordered
	var busy: int = 0
	for u in army:
		if is_instance_valid(u) and not (u is CrewedVehicle) and u.state != Unit.State.DEAD \
				and (u.attack_building == tower or u.raiding_building == tower):
			busy += 1
	var vehicles: Array[Unit] = []
	var melee: Array[Unit] = []
	var c: Vector3 = tower.center_world()
	for u in squad:
		if not is_instance_valid(u) or u.state == Unit.State.DEAD or u.attack_building == tower:
			continue
		if u is SiegeEngine or u is FireRam:
			vehicles.append(u)
		elif not (u is CrewedVehicle) and not (u is Shaman) and not (u is Golem) \
				and not u._is_ranged() and u.can_take_orders() \
				and _flat_span(u.position, c) <= Balance.AI_WARD_STORM_RADIUS:
			melee.append(u)
	melee.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.position.distance_squared_to(c) < b.position.distance_squared_to(c))
	var room: int = maxi(0, Balance.AI_WARD_STORM_UNITS - busy)
	var stormers: Array[Unit] = melee.slice(0, room)
	ordered.append_array(vehicles)
	ordered.append_array(stormers)
	if not ordered.is_empty():
		commands.order_attack_building(ordered, tower)
		dbg_ward_storms += ordered.size()
	return ordered


## `squad` without the units in `taken`.
static func _without(squad: Array[Unit], taken: Array[Unit]) -> Array[Unit]:
	if taken.is_empty():
		return squad
	var out: Array[Unit] = []
	for u in squad:
		if not taken.has(u):
			out.append(u)
	return out


## Nearest attackable building of tribe `only` (-1: any enemy) to the own anchor,
## else its nearest attackable unit; INF without any.
func _nearest_target_of(only: int, ignore_raiders: bool = false) -> Vector3:
	var anchor_world: Vector3 = nav_grid.cell_to_world(base_anchor) \
		if nav_grid != null else Vector3.ZERO
	var best: Vector3 = Vector3.INF
	var best_dist: float = INF
	if building_manager != null:
		for building in building_manager.buildings:
			if not is_instance_valid(building) or building.tribe_id == tribe.id:
				continue
			if only >= 0 and building.tribe_id != only:
				continue
			if not building.is_attackable() or not _knows(building):
				continue
			var pos: Vector3 = building.center_world()
			var d: float = pos.distance_to(anchor_world)
			if d < best_dist:
				best_dist = d
				best = pos
	# Fog of war: a remembered building destroyed out of sight (ghost) is still a
	# target until the tribe sees the spot again.
	for rec in _fog_memory():
		if not rec["attackable"] or not FogOfWar.is_ghost(rec) \
				or (only >= 0 and rec["tribe"] != only):
			continue
		var d: float = (rec["pos"] as Vector3).distance_to(anchor_world)
		if d < best_dist:
			best_dist = d
			best = rec["pos"]
	if best != Vector3.INF or unit_manager == null:
		return best
	# Before discovering the first hut, a scout can be the only visible
	# enemy. Explore the remembered site instead, until we see it ourselves.
	if ignore_raiders:
		for rec in _fog_memory():
			if rec["site"] and (only < 0 or rec["tribe"] == only) \
					and not fog.is_visible(tribe.id, rec["pos"]):
				return rec["pos"]
	for unit in unit_manager.units:
		if not is_instance_valid(unit) or unit.tribe_id == tribe.id \
				or unit.state == Unit.State.DEAD or not _sees(unit):
			continue
		if only >= 0 and unit.tribe_id != only:
			continue
		# A neutral enemy vehicle (nobody serving it) is no target — marching the
		# wave at an abandoned catapult would siege scrap (2026-09-06).
		if unit is CrewedVehicle and not (unit as CrewedVehicle).auto_attackable():
			continue
		var d: float = unit.position.distance_to(anchor_world)
		if d < best_dist:
			best_dist = d
			best = unit.position
	if best != Vector3.INF:
		return best
	# Fog of war, nothing attackable known: march to the remembered reincarnation site
	# (known from the start) and look around there.
	for rec in _fog_memory():
		if only >= 0 and rec["tribe"] != only:
			continue
		var d: float = (rec["pos"] as Vector3).distance_to(anchor_world)
		if d < best_dist:
			best_dist = d
			best = rec["pos"]
	return best


## Picks the tribe the waves and raids go for (user spec 2026-12-05): the lowest
## AIState.target_tribe_score — distance, lengthened for every OTHER AI already
## after that tribe, shortened for the present target and for a recent attacker.
## Re-evaluated every AI_TARGET_REVIEW_TICKS; during a wave only when the target
## is gone. Published as tribe.ai_target_tribe for the other AIs.
func _update_target_tribe(threat: Dictionary) -> void:
	if not threat.is_empty():
		var attacker = threat.get("enemy")
		if attacker != null and is_instance_valid(attacker):
			_last_attacker = (attacker as Unit).tribe_id
			_last_attacked_tick = _tick_count
	var current: int = tribe.ai_target_tribe
	if current >= 0 and _tribe_in_play(current):
		_target_review -= 1
		if state == AIState.State.ATTACK or _target_review > 0:
			return
	_target_review = Balance.AI_TARGET_REVIEW_TICKS
	var dists: Dictionary = _tribe_target_distances()
	var best: int = -1
	var best_score: float = INF
	var ids: Array = dists.keys()
	ids.sort()   # deterministic tie-break
	for id in ids:
		var others: int = 0
		for t in unit_manager.tribes:
			if t.id != tribe.id and t.id != id and not t.eliminated and t.ai_target_tribe == id:
				others += 1
		var revenge: bool = id == _last_attacker \
			and _tick_count - _last_attacked_tick <= Balance.AI_TARGET_REVENGE_TICKS
		var score: float = AIState.target_tribe_score(float(dists[id]), others, id == current,
			revenge)
		if score < best_score:
			best_score = score
			best = int(id)
	if best != current and debug_log:
		print("KI %d (%s): Ziel Stamm %d -> %d" % [tribe.id, personality.display_name(),
			current, best])
	tribe.ai_target_tribe = best


## Lightning first (user spec 2026-12-05): an enemy golem in our territory (the threat's
## "golem") that counts as a big threat (AIGolems.lightning_priority) holds the priority for
## AI_LIGHTNING_PRIORITY_TICKS after it was last seen there.
func _note_golem_threat(threat: Dictionary) -> void:
	var g = threat.get("golem")
	if g != null and is_instance_valid(g) and AIGolems.lightning_priority((g as Unit).health):
		_lightning_priority_ticks = Balance.AI_LIGHTNING_PRIORITY_TICKS
	elif _lightning_priority_ticks > 0:
		_lightning_priority_ticks -= 1


func _tribe_in_play(id: int) -> bool:
	if unit_manager == null:
		return false
	for t in unit_manager.tribes:
		if t.id == id:
			return not t.eliminated
	return false


## Flat distance from the own anchor to every enemy tribe still in play: its nearest
## attackable building, or (none standing) its nearest living unit.
func _tribe_target_distances() -> Dictionary:
	var out: Dictionary = {}
	if unit_manager == null or nav_grid == null:
		return out
	var here: Vector3 = nav_grid.cell_to_world(base_anchor)
	var in_play: Dictionary = {}
	for t in unit_manager.tribes:
		if t.id != tribe.id and not t.eliminated:
			in_play[t.id] = true
	if building_manager != null:
		for b in building_manager.buildings:
			if not is_instance_valid(b) or b.health <= 0 or not in_play.has(b.tribe_id) \
					or not b.is_attackable() or not _knows(b):
				continue
			var d: float = _flat_span(here, b.center_world())
			if d < float(out.get(b.tribe_id, INF)):
				out[b.tribe_id] = d
	# Fog of war: remembered ghosts count like buildings; the reincarnation sites are the
	# last resort below (a tribe is never "lost" just because nothing is in sight).
	var sites: Dictionary = {}
	for rec in _fog_memory():
		var tid: int = rec["tribe"]
		if not in_play.has(tid):
			continue
		var d: float = _flat_span(here, rec["pos"])
		if rec["attackable"] and FogOfWar.is_ghost(rec):
			if d < float(out.get(tid, INF)):
				out[tid] = d
		elif d < float(sites.get(tid, INF)):
			sites[tid] = d
	if out.size() < in_play.size():
		var built: Dictionary = out.duplicate()   # tribes that still have a building
		for u in unit_manager.units:
			if not is_instance_valid(u) or u.state == Unit.State.DEAD \
					or not in_play.has(u.tribe_id) or built.has(u.tribe_id) or not _sees(u):
				continue
			var d: float = _flat_span(here, u.position)
			if d < float(out.get(u.tribe_id, INF)):
				out[u.tribe_id] = d
	for tid in sites:
		if not out.has(tid):
			out[tid] = sites[tid]
	return out


## Heuristic, in priority order (one cast per tick; a spell without a stored
## charge simply falls through to the next option):
## 1. Lightning the enemy shaman near ours (kill = mana boost + disarms them).
## 2. Enemy building in scan range: TORNADO on it (wrecks it stage by stage),
##    lightning as the fallback — units cannot attack buildings, spells are
##    the AI's siege tool.
## 3. SWARM on a big enemy group (panic breaks up attacks/defence lines).
## 4. Fireball on the densest enemy clump.
## Single funnel for every AI cast — counts it and delegates to TribeCommands.
## The counter is the measuring instrument for phase 10k ("can the AI still cast
## after the damped mana curve?"); before it there was none, and 14 scattered
## call sites would each have had to remember to count.
func _cast(spell_id: StringName, at: Vector3) -> bool:
	if commands == null:
		return false
	# Spell ward (phase 10m): cast_spell refuses anyway; asked here so the skip is
	# counted (the target choice below already avoids warded foes).
	if _warded(at):
		dbg_ward_skips[spell_id] = int(dbg_ward_skips.get(spell_id, 0)) + 1
		return false
	if not _shaman_reaches(spell_id, at):
		dbg_reach_skips[spell_id] = int(dbg_reach_skips.get(spell_id, 0)) + 1
		return false
	if not commands.cast_spell(tribe, spell_id, at):
		return false
	dbg_casts[spell_id] = int(dbg_casts.get(spell_id, 0)) + 1
	casts[spell_id] = int(casts.get(spell_id, 0)) + 1
	return true


## Can the shaman get within the cast range of `at` on foot (2026-12-07)? Not when
## `at` lies across the water and even the nearest point of her own island is out of
## range: she walked toward the shore and stood there in State.CAST — and while she
## casts the AI builds no landbridge (Inselreich: armies piled up at half bridges).
## Casts from a tower or an airship deck need no walk and always pass.
func _shaman_reaches(spell_id: StringName, at: Vector3) -> bool:
	if nav_grid == null or not _shaman_alive():
		return true
	var shaman: Unit = tribe.shaman
	if shaman.garrison_housed or shaman.rides_airborne():
		return true
	var spell: Spell = tribe.get_spell(spell_id)
	if spell == null:
		return true
	var own: int = nav_grid.island_at(nav_grid.nearest_walkable_cell(
		nav_grid.world_to_cell(shaman.position)))
	if own < 0:
		return true
	var at_cell: Vector2i = nav_grid.world_to_cell(at)
	if nav_grid.island_at(nav_grid.nearest_walkable_cell(at_cell)) == own:
		return true
	var shore: Vector2i = nav_grid.nearest_cell_on_island(own, at_cell)
	if shore.x < 0:
		return true
	var p: Vector3 = nav_grid.cell_to_world(shore)
	return Vector2(p.x - at.x, p.z - at.z).length() <= spell.cast_range


## Casts `spell_id` at `at` only if it is worth it (user spec 2026-12-05): the enemy
## value within `radius` (_spell_value_at) must EXCEED AIState.spell_worth_needed
## (strictly, since 2026-12-11, so a value exactly on the line is no cast). Counts refusals in `dbg_spell_skips`.
func _cast_worth(spell_id: StringName, at: Vector3, radius: float) -> bool:
	if not _spell_worth(spell_id, at, radius):
		return false
	return _cast(spell_id, at)


## Is a cast of `spell_id` at `at` worth its mana? False without a charge.
func _spell_worth(spell_id: StringName, at: Vector3, radius: float) -> bool:
	if at == Vector3.INF or tribe == null:
		return false
	# A computed point (cluster centroid, bridge / flatten point, golem aim) inside
	# an enemy ward is no option: the heuristic falls through to the next one.
	if _warded(at):
		dbg_ward_skips[spell_id] = int(dbg_ward_skips.get(spell_id, 0)) + 1
		return false
	var spell: Spell = tribe.get_spell(spell_id)
	if spell == null or spell.charges <= 0:
		return false
	var need: float = AIState.spell_worth_needed(spell.charge_cost, _all_spells_full(),
		_near_home(at))
	if _spell_value_at(at, radius) > need:   # strictly above (2026-12-11): Absinken (320) daheim = 4,0 = eine Huette
		return true
	dbg_spell_skips[spell_id] = int(dbg_spell_skips.get(spell_id, 0)) + 1
	return false


## Spell ward (phase 10m, user spec 2026-12-07): true when a manned enemy
## watchtower bans casting at `at` (for area spells the centre counts).
func _warded(at: Vector3) -> bool:
	return commands != null and commands.spell_ward_at(tribe, at) != null


## Every spell full: income is lost (no mana banking), so smaller targets are fine.
func _all_spells_full() -> bool:
	for s in tribe.spells:
		if not s.is_full():
			return false
	return not tribe.spells.is_empty()


## True when `at` lies within the defence radius of the own base anchor.
func _near_home(at: Vector3) -> bool:
	if nav_grid == null:
		return false
	return _flat_span(at, nav_grid.cell_to_world(base_anchor)) <= _defend_radius()


## Enemy value within `radius` of `at`: units by kind (AIState.unit_spell_value),
## attackable buildings by kind (AIState.building_spell_value, centre within radius
## plus half the footprint).
func _spell_value_at(at: Vector3, radius: float) -> float:
	var value: float = 0.0
	if unit_manager != null:
		for u in unit_manager.get_units_in_radius(at, radius):
			if u.tribe_id == tribe.id or u.state == Unit.State.DEAD or not u.is_targetable() \
					or not _sees(u):
				continue
			value += AIState.unit_spell_value(u.unit_kind(), AIGolems.power_of(u))
	if building_manager != null:
		for b in building_manager.buildings:
			if not is_instance_valid(b) or b.tribe_id == tribe.id or b.health <= 0 \
					or not b.is_attackable() or not _knows(b):
				continue
			var c: Vector3 = b.center_world()
			var reach: float = radius + 0.5 * float(maxi(b.footprint.x, b.footprint.y))
			if Vector2(c.x - at.x, c.z - at.z).length_squared() > reach * reach:
				continue
			value += AIState.building_spell_value(_building_value_kind(b),
				(b as Hut).upgrade_stage if b is Hut else 0, b.under_construction)
	return value


func _building_value_kind(b: Building) -> StringName:
	if b is Hut:
		return &"hut"
	if b is Watchtower:
		return &"tower"
	if b is Forester or b is WoodDepot:
		return &"minor"
	if b is TrainingBuilding or b is Workshop:
		return &"major"
	return &"minor"


## Decides which spells keep charging (phase 10k; personality since 2026-11-22):
## the personality's everyday stock first, plus ONE big spell it saves for — the
## rule lives in AIState.spell_charge_plan. Before, the AI kept the cheapest open
## spells on, and because fireball and swarm are used all the time the expensive
## ones never charged. Applied only where it differs, so the signal does not fire
## every tick.
func _tick_spell_charging(cache: TickCache = null) -> void:
	if tribe == null or commands == null or tribe.spells.is_empty():
		return
	var listed: Array = []
	for spell in tribe.spells:
		# A locked spell (Zaubersperre, 2026-12-20) takes no mana: listed as "full" so
		# the plan neither saves for it nor counts it against the time budget.
		listed.append({"id": spell.id, "cost": spell.charge_cost,
			"full": spell.is_full() or spell.locked, "charges": spell.charges})
	# The angel golem only as a goal while the AI sacrifices and has none (AIPersonality.goals_for).
	var angels: int = cache.angels if cache != null else _own_angel_count()
	var goals := personality.goals_for(tribe.population(), angels)
	if golem_ai != null and golem_ai.planned_spell != &"":
		goals.erase(golem_ai.planned_spell)
		goals.push_front(golem_ai.planned_spell)
	var wanted: Array[StringName] = AIState.spell_charge_plan(listed,
		tribe.charging_income(), personality.spell_reserve, goals)
	# A big enemy golem attacked us (2026-12-05, _note_golem_threat): all income into
	# lightning until it is full — it hits golems double.
	if _lightning_priority_ticks > 0:
		var lightning: Spell = tribe.get_spell(&"lightning")
		if lightning != null and not lightning.is_full():
			wanted = [&"lightning"]
	for spell in tribe.spells:
		var want: bool = spell.id in wanted
		if spell.active != want:
			commands.set_spell_active(tribe, spell.id, want)
			dbg_spell_toggles += 1


## Heuristic, in priority order (one cast per tick; a spell without a stored
## charge simply falls through to the next option). Reworked 2026-11-22 — before,
## hypnosis and the supertornado were never cast at all and the building ladder
## stopped at the tornado:
##  1. Lightning on the enemy shaman near ours.
##  2. An enemy golem: lightning, else firestorm.
##  3. Enemy preachers: hypnosis on a group of them, else lightning / fireball.
##  4. Own golems (AIGolems).
##  5. A big fight (AI_BIG_FIGHT_ENEMIES ground foes): supertornado, earthquake,
##     firestorm on the crowd — each only where it cannot hit the own side.
##  6. Hypnosis on a squad (AI_HYPNOSIS_MIN_UNITS in its square).
##  7. Enemy building: volcano / earthquake / supertornado / firestorm on clusters,
##     sink on the coast, flatten on slopes, then tornado / earthquake / lightning.
##  8. Swarm on a big group, tornado on a clump, firestorm / fireball on a cluster.
##  9. No enemy in range and the shaman at home: tree growth on the own woods (2026-12-06).
func _cast_spells(cache: TickCache = null, threat: Dictionary = {}) -> void:
	if not _shaman_alive() or unit_manager == null:
		return
	var shaman: Unit = tribe.shaman
	if shaman.state == Unit.State.CAST:
		return
	var enemies: Array[Unit] = []
	for unit in unit_manager.get_units_in_radius(shaman.position, SPELL_SCAN_RADIUS):
		# is_targetable (2026-11-22): a hidden / out-of-world target makes the spell
		# fail with the charge kept — the AI re-ordered the same cast every tick and
		# the shaman did nothing else (measured: hundreds of lightning orders).
		# Spell ward (phase 10m): foes under a manned enemy watchtower are out of
		# reach for every spell — dropped here so clusters, hypnosis squares and
		# clumps are built from reachable targets only, and a cast called off on the
		# way is not re-ordered onto the same spot every tick.
		if unit.tribe_id != tribe.id and unit.state != Unit.State.DEAD \
				and unit.is_targetable() and _sees(unit) and not _warded(unit.position):
			enemies.append(unit)
	for enemy in enemies:
		if enemy.unit_kind() == &"shaman":
			if _cast_worth(&"lightning", enemy.position, WORTH_R_LIGHTNING):
				return
			break
	# An enemy golem near the shaman (2026-11-21): lightning hits a golem double, the
	# firestorm burns it at the full rate (never onto own units); and an own golem is
	# summoned against it (below).
	var enemy_golem: Golem = AIGolems.biggest_golem(enemies)
	if enemy_golem != null:
		if _cast_worth(&"lightning", enemy_golem.position, WORTH_R_LIGHTNING):
			return
		if _firestorm_safe(enemy_golem.position) \
				and _cast_worth(&"firestorm", enemy_golem.position, FirestormSpell.SPREAD_RADIUS):
			return
	# Enemy preachers are the AI's worst matchup — they convert its army away
	# and converting units cannot even be attacked in melee. Two or more in one
	# square are hypnotised (they then preach for us), otherwise they die first:
	# lightning one-shots them, fireball is the fallback.
	var preachers: Array[Unit] = []
	for enemy in enemies:
		if enemy.unit_kind() == &"preacher":
			preachers.append(enemy)
	if not preachers.is_empty():
		var spot: Vector3 = _hypnosis_spot(preachers, 2)
		if spot != Vector3.INF and _cast_worth(&"hypnosis", spot, WORTH_R_HYPNOSIS):
			return
		if _cast_worth(&"lightning", preachers[0].position, WORTH_R_LIGHTNING):
			return
		if _cast_worth(&"fireball", preachers[0].position, WORTH_R_FIREBALL):
			return
	var target_building: Building = _nearest_enemy_building(shaman.position,
		SPELL_SCAN_RADIUS)
	# A strategic summon needs peace and a safe home, not a valuable target.
	if enemies.is_empty() and threat.is_empty() and target_building == null \
			and golem_ai != null and golem_ai.ready_to_summon(cache) and _near_home(shaman.position) \
			and _cast(golem_ai.planned_spell, shaman.position):
		return
	# Own golems (2026-11-21, AIGolems): against an enemy golem, in a big fight, or at an
	# enemy building (since 2026-09-06) — next to the shaman, facing the foe. Ground foes
	# only count for the fight (airships and devices are no reason to summon).
	var ground_foes: Array[Unit] = []
	for enemy in enemies:
		if not enemy.is_airborne() and not (enemy is CrewedVehicle):
			ground_foes.append(enemy)
	if AIGolems.wants_summon(_own_golem_count(cache), ground_foes.size(), enemy_golem != null,
			target_building != null):
		var aim: Vector3 = Vector3.INF
		if enemy_golem != null:
			aim = enemy_golem.position
		elif ground_foes.size() >= Balance.AI_GOLEM_SUMMON_MIN_ENEMIES:
			aim = _densest_cluster(ground_foes)
			if aim == Vector3.INF:
				aim = ground_foes[0].position
		elif target_building != null:
			aim = target_building.center_world()
		if aim != Vector3.INF and _summon_golem(shaman, aim, _shaman_at_home(shaman, threat),
				enemy_golem):
			return
	# A big fight: the crowd spells (2026-11-22).
	if ground_foes.size() >= Balance.AI_BIG_FIGHT_ENEMIES and _cast_on_crowd(ground_foes):
		return
	# Hypnosis on a squad (2026-11-22): turns the enemy's soldiers against it for 30 s.
	var hypno: Vector3 = _hypnosis_spot(ground_foes, Balance.AI_HYPNOSIS_MIN_UNITS)
	if hypno != Vector3.INF and _cast_worth(&"hypnosis", hypno, WORTH_R_HYPNOSIS):
		return
	if target_building != null and _cast_on_village(target_building):
		return
	if enemies.size() >= SWARM_MIN_ENEMIES:
		var centroid: Vector3 = Vector3.ZERO
		for enemy in enemies:
			centroid += enemy.position
		if _cast_worth(&"swarm", centroid / float(enemies.size()), WORTH_R_SWARM):
			return
	# A clump of enemies and none of ours nearby: the tornado flings them (2026-11-22).
	# It is tribe-blind, hence the own-units/-buildings guard.
	var clump: Array = _best_spot(ground_foes, CLUSTER_RADIUS)
	if int(clump[1]) >= Balance.AI_TORNADO_MIN_ENEMIES \
			and _area_free_of_own(clump[0], Balance.TORNADO_RADIUS + 5.0) \
			and _cast_worth(&"tornado", clump[0], WORTH_R_TORNADO):
		return
	var cluster: Vector3 = _densest_cluster(enemies)
	if cluster != Vector3.INF:
		# A big pile is worth the salvo; smaller ones get the single fireball.
		# The firestorm burns friend and foe alike (2026-09-06): never rain it
		# down where own units stand — in a melee that is the whole wave.
		if _count_enemies_near(enemies, cluster, FirestormSpell.SPREAD_RADIUS) \
				>= FIRESTORM_MIN_ENEMIES and _firestorm_safe(cluster):
			if _cast_worth(&"firestorm", cluster, FirestormSpell.SPREAD_RADIUS):
				return
		if _cast_worth(&"fireball", cluster, WORTH_R_FIREBALL):
			return
	# A FULL fireball stock is income going to waste (no mana banking): spend one on
	# the nearest soldier, else on anyone (2026-11-22).
	var fireball: Spell = tribe.get_spell(&"fireball")
	if fireball != null and fireball.is_full() and not ground_foes.is_empty():
		var pick: Unit = ground_foes[0]
		for foe in ground_foes:
			if foe.unit_kind() in [&"warrior", &"stag_warrior", &"firewarrior", &"preacher"]:
				pick = foe
				break
		_cast_worth(&"fireball", pick.position, WORTH_R_FIREBALL)
		return
	# Quiet at home (user spec 2026-12-06): the woods around the base grow faster.
	if enemies.is_empty():
		_cast_tree_growth(shaman, cache)


## Spell "Baumwachstum" for the AI (2026-12-06): every AI_TREE_GROWTH_TICK_INTERVAL ticks,
## with the shaman near home and a charge stored, onto the best-scoring grove near the
## base (TreeManager.growth_spell_spot). No worth check — it hits no enemy. "Near home"
## is where she STANDS (within the defend radius), not _shaman_at_home, which also says
## no whenever the tribe is attacking — a shaman left at home may garden then too.
## A personality with a tree_growth_stack casts the whole stack onto one grove instead (_cast_tree_stack).
func _cast_tree_growth(shaman: Unit, cache: TickCache = null) -> bool:
	if tree_manager == null or nav_grid == null or tribe == null:
		return false
	if _tree_stack_spot == Vector3.INF and _tick_count % Balance.AI_TREE_GROWTH_TICK_INTERVAL != 0:
		return false
	var spell: Spell = tribe.get_spell(&"tree_growth")
	if spell == null or (spell.charges <= 0 and _tree_stack_spot == Vector3.INF):
		return false
	var home: Vector3 = nav_grid.cell_to_world(base_anchor)
	if _flat_span(shaman.position, home) > _defend_radius():
		dbg_tree_skips[&"weg"] = int(dbg_tree_skips.get(&"weg", 0)) + 1
		return false
	if personality.tree_growth_stack > 1:
		return _cast_tree_stack(spell, home, cache)
	var spot: Vector3 = tree_manager.growth_spell_spot(home,
		Balance.AI_TREE_GROWTH_SEARCH_RADIUS, Balance.AI_TREE_GROWTH_MIN_SCORE)
	if spot == Vector3.INF:
		dbg_tree_skips[&"kein Platz"] = int(dbg_tree_skips.get(&"kein Platz", 0)) + 1
		return false
	return _cast(&"tree_growth", spot)


## The grove and spot of the running stack (_cast_tree_stack; INF = none) and its first tick.
var _tree_stack_grove: Rect2 = Rect2()
var _tree_stack_spot: Vector3 = Vector3.INF
var _tree_stack_tick: int = 0
## The first circle is gone after this many ticks: an interrupted stack starts over.
const TREE_STACK_TICKS: int = 45


## Tree growth as a wood source (2026-12-29): with the whole stack charged, every cast goes onto the
## best grove near the base where no crew fells yet (overlapping circles multiply), and once they
## are all open a wood crew goes there. Too few charges: wait for the stack.
func _cast_tree_stack(spell: Spell, home: Vector3, cache: TickCache) -> bool:
	if _tree_stack_spot != Vector3.INF:
		if _tick_count - _tree_stack_tick > TREE_STACK_TICKS:
			_tree_stack_spot = Vector3.INF
		elif tree_manager.growth_zones_on(_tree_stack_spot) >= personality.tree_growth_stack:
			_tree_stack_spot = Vector3.INF
			_send_stack_crew(cache)
			return false
	if _tree_stack_spot == Vector3.INF:
		if spell.charges < personality.tree_growth_stack:
			return false
		_tree_stack_spot = _tree_stack_target(home)
		_tree_stack_tick = _tick_count
		if _tree_stack_spot == Vector3.INF:
			dbg_tree_skips[&"kein Platz"] = int(dbg_tree_skips.get(&"kein Platz", 0)) + 1
			return false
	return _cast(&"tree_growth", _tree_stack_spot)


## Where the stack goes: the best grove within the defend radius (the woods closer by are often
## felled by then) that no crew is felling
## (it becomes _tree_stack_grove), there onto the growing trees, else its middle. INF = none.
func _tree_stack_target(home: Vector3) -> Vector3:
	for grove in _grove_candidates_cached(home):
		var mid: Vector2 = grove.get_center()
		if mid.distance_to(Vector2(home.x, home.z)) > _defend_radius() \
				or _grove_is_taken(grove):
			continue
		_tree_stack_grove = grove
		var at: Vector3 = Vector3(mid.x, tree_manager.terrain_data.get_height(mid.x, mid.y), mid.y)
		var spot: Vector3 = tree_manager.growth_spell_spot(at, Balance.TREE_GROWTH_SPELL_RADIUS, 0.0)
		return spot if spot != Vector3.INF else at
	return Vector3.INF


func _send_stack_crew(cache: TickCache) -> void:
	if cache == null or commands == null:
		return
	var crew: Array[Unit] = cache.take_idle(Balance.AI_WOOD_CREW_SIZE)
	if not crew.is_empty() and commands.order_chop_area(crew, _tree_stack_grove, PackedVector2Array(), true) > 0:
		_wood_crews.append({"units": crew, "area": _tree_stack_grove, "spell": true})


## The crowd spells for a big fight (2026-11-22). Supertornado and earthquake were
## never aimed at troops before; the firestorm only on a tight clump.
func _cast_on_crowd(foes: Array[Unit]) -> bool:
	var wide: Array = _best_spot(foes, Balance.SUPERTORNADO_RADIUS + 1.5)
	if int(wide[1]) >= Balance.AI_SUPERTORNADO_MIN_ENEMIES \
			and _area_free_of_own(wide[0], SUPERTORNADO_GUARD) \
			and _cast_worth(&"supertornado", wide[0], SUPERTORNADO_GUARD):
		return true
	# The earthquake spares own units and buildings, but it reshapes the ground and
	# opens a lava fault — not inside the own village.
	var quake: Array = _best_spot(foes, EarthquakeSpell.RADIUS * 0.6)
	if int(quake[1]) >= Balance.AI_EARTHQUAKE_MIN_ENEMIES \
			and not _own_buildings_near(quake[0], EarthquakeSpell.RADIUS + 3.0) \
			and _cast_worth(&"earthquake", quake[0], EarthquakeSpell.RADIUS):
		return true
	var rain: Array = _best_spot(foes, FirestormSpell.SPREAD_RADIUS * 0.7)
	if int(rain[1]) >= FIRESTORM_MIN_ENEMIES and _firestorm_safe(rain[0]) \
			and _cast_worth(&"firestorm", rain[0], FirestormSpell.SPREAD_RADIUS):
		return true
	return false


## Building spells around `building` (7c, extended 2026-11-22): the cluster spells
## first, then the old single-building ladder.
func _cast_on_village(building: Building) -> bool:
	var center: Vector3 = building.center_world()
	if _enemy_buildings_near(center, VolcanoZone.LAVA_REACH) >= VOLCANO_MIN_BUILDINGS \
			and _cast_worth(&"volcano", center, VolcanoZone.LAVA_REACH):
		return true
	if _enemy_buildings_near(center, EarthquakeSpell.RADIUS) \
			>= Balance.AI_EARTHQUAKE_MIN_BUILDINGS \
			and _cast_worth(&"earthquake", center, EarthquakeSpell.RADIUS):
		return true
	if _enemy_buildings_near(center, Balance.SUPERTORNADO_RADIUS + 4.0) \
			>= Balance.AI_SUPERTORNADO_MIN_BUILDINGS \
			and _area_free_of_own(center, SUPERTORNADO_GUARD) \
			and _cast_worth(&"supertornado", center, SUPERTORNADO_GUARD):
		return true
	if _enemy_buildings_near(center, FirestormSpell.SPREAD_RADIUS) \
			>= Balance.AI_FIRESTORM_MIN_BUILDINGS and _firestorm_safe(center) \
			and _cast_worth(&"firestorm", center, FirestormSpell.SPREAD_RADIUS):
		return true
	if center.y <= SINK_COAST_HEIGHT and _cast_worth(&"sink", center, SinkSpell.RADIUS):
		return true
	var flatten_at: Vector3 = _flatten_break_point(building)
	if flatten_at != Vector3.INF and _cast_worth(&"flatten", flatten_at, WORTH_R_FLATTEN):
		return true
	if _cast_worth(&"tornado", center, WORTH_R_TORNADO):
		return true
	if _cast_worth(&"earthquake", center, EarthquakeSpell.RADIUS):
		return true
	return _cast_worth(&"lightning", center, WORTH_R_LIGHTNING)


## Best square for a hypnosis among `foes`: the candidate whose 4 x 4 m square
## (HypnosisSpell.units_in_square — the spell's own truth) catches the most
## hypnotisable enemies, soldiers counting 1.5. INF below `min_units` heads.
func _hypnosis_spot(foes: Array[Unit], min_units: int) -> Vector3:
	var hypnosis: Spell = tribe.get_spell(&"hypnosis")
	if hypnosis == null or hypnosis.charges <= 0 or foes.size() < min_units:
		return Vector3.INF
	var best: Vector3 = Vector3.INF
	var best_score: float = 0.0
	var tried: int = 0
	for cand in foes:
		if tried >= 24:
			break   # bounded: one radius query per candidate
		if cand.is_hypnosis_immune():
			continue
		tried += 1
		var caught: Array[Unit] = HypnosisSpell.units_in_square(unit_manager,
			cand.position, tribe.id)
		if caught.size() < min_units:
			continue
		var score: float = 0.0
		for u in caught:
			score += 1.5 if u.unit_kind() in [&"warrior", &"stag_warrior", &"firewarrior",
					&"preacher"] \
				else 1.0
		if score > best_score:
			best_score = score
			best = cand.position
	return best


## [centroid, count] of the densest group of `foes` within `radius` of one of them
## ([INF, 0] for none). Bounded to the first 40 candidates.
func _best_spot(foes: Array[Unit], radius: float) -> Array:
	var best: Vector3 = Vector3.INF
	var best_n: int = 0
	var r2: float = radius * radius
	for i in range(mini(foes.size(), 40)):
		var c: Vector3 = foes[i].position
		var n: int = 0
		var sum: Vector3 = Vector3.ZERO
		for other in foes:
			if other.position.distance_squared_to(c) <= r2:
				n += 1
				sum += other.position
		if n > best_n:
			best_n = n
			best = sum / float(n)
	return [best, best_n]


## The firestorm burns everything (2026-09-06): no own unit and no own building
## inside its spread.
func _firestorm_safe(at: Vector3) -> bool:
	return _area_free_of_own(at, FirestormSpell.SPREAD_RADIUS)


## Neither own units nor own buildings within `radius` of `at` (guard for the
## tribe-blind spells: tornado, supertornado, firestorm).
func _area_free_of_own(at: Vector3, radius: float) -> bool:
	if at == Vector3.INF:
		return false
	return not _own_units_near(at, radius) and not _own_buildings_near(at, radius)


## True when an own building's centre lies within `radius` (+ half its footprint).
func _own_buildings_near(at: Vector3, radius: float) -> bool:
	if tribe == null:
		return false
	for b in tribe.buildings:
		if not is_instance_valid(b) or b.health <= 0:
			continue
		var c: Vector3 = b.center_world()
		var reach: float = radius + 0.5 * float(maxi(b.footprint.x, b.footprint.y))
		if Vector2(c.x - at.x, c.z - at.z).length_squared() <= reach * reach:
			return true
	return false


# --- Spell raid (2026-11-22) -------------------------------------------------------

## With a siege spell charged (Balance.AI_RAID_SPELLS) the shaman does not wait for
## the next attack wave: she takes an escort to the nearest enemy village, the
## normal spell heuristic casts there (_cast_on_village), and the squad comes home
## once the siege spells are spent, the time is up or the village is threatened.
## Personalities with spell_raids only (the defender keeps its shaman at home).
func _tick_raid(cache: TickCache, threat: Dictionary) -> void:
	if _raid_cooldown > 0:
		_raid_cooldown -= 1
	if not _raid_squad.is_empty():
		_continue_raid(threat)
		return
	if not _can_launch_attack() or difficulty == MatchConfig.Difficulty.EASY:
		return
	if not personality.spell_raids or _raid_cooldown > 0 or not threat.is_empty():
		return
	if state == AIState.State.ATTACK or not _shaman_alive():
		return
	var shaman: Unit = tribe.shaman
	if shaman.state == Unit.State.CAST or shaman.garrison_housed or not _raid_spell_ready():
		return
	var target: Vector3 = _raid_target_building()
	if target == Vector3.INF or nav_grid == null \
			or not nav_grid.same_island(shaman.position, target):
		return
	var escort: Array[Unit] = []
	for u in _marching_only(cache.army):
		if (golem_ai == null or golem_ai.joins_wave(u)) and not (u is CrewedVehicle):
			escort.append(u)
	if escort.size() < Balance.AI_RAID_MIN_ESCORT:
		return
	var take: int = maxi(Balance.AI_RAID_MIN_ESCORT,
		int(ceil(float(escort.size()) * Balance.AI_RAID_ESCORT_SHARE)))
	escort.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.position.distance_squared_to(shaman.position) \
			< b.position.distance_squared_to(shaman.position))
	_raid_squad = escort.slice(0, take)
	_raid_squad.append(shaman)
	_raid_target = target
	_raid_ticks = 0
	dbg_raids += 1
	raids += 1
	commands.order_move(_raid_squad, target, false, true)   # attack-move
	if debug_log:
		print("KI %d (%s): Zaubervorstoss mit %d Mann" % [tribe.id,
			personality.display_name(), _raid_squad.size() - 1])


func _continue_raid(threat: Dictionary) -> void:
	_raid_ticks += 1
	var alive: Array[Unit] = []
	for u in _raid_squad:
		if is_instance_valid(u) and u.state != Unit.State.DEAD and u.tribe_id == tribe.id:
			alive.append(u)
	_raid_squad = alive
	# The attack wave or the village defence takes the squad over (both order the
	# whole army anyway).
	if state == AIState.State.ATTACK or not threat.is_empty():
		_end_raid(false)
		return
	var done: bool = not _shaman_alive() or not (tribe.shaman in _raid_squad) \
		or not _raid_spell_ready() or _raid_ticks >= Balance.AI_RAID_MAX_TICKS
	if done:
		_end_raid(true)
		return
	# The target fell: the next building of the same village, if any is near.
	var target: Vector3 = _raid_target_building()
	if target == Vector3.INF:
		_end_raid(true)
		return
	_raid_target = target
	if _raid_ticks % ATTACK_ORDER_TICKS == 0:
		var marching: Array[Unit] = _marching_only(_raid_squad)
		# Ward breaking (phase 10m): the raid's spells cannot reach a target under a
		# manned tower — the escort storms that tower first (the shaman walks along).
		if _raid_ward_tower != null:
			marching = _without(marching,
				_storm_warding_tower(marching, _raid_squad, _raid_ward_tower))
		if not marching.is_empty():
			commands.order_move(marching, _raid_target, false, true)


## Ends the raid; `recall` walks the survivors home (attack-move, so they fight
## their way back).
func _end_raid(recall: bool) -> void:
	if recall and nav_grid != null:
		var home: Vector3 = nav_grid.cell_to_world(base_anchor)
		var squad: Array[Unit] = _marching_only(_raid_squad)
		if not squad.is_empty():
			commands.order_move(squad, home, false, true)
	_raid_squad.clear()
	_raid_target = Vector3.INF
	_raid_ward_tower = null
	_raid_cooldown = Balance.AI_RAID_COOLDOWN_TICKS


## True while a siege spell has a stored charge.
func _raid_spell_ready() -> bool:
	for id in Balance.AI_RAID_SPELLS:
		var s: Spell = tribe.get_spell(id)
		if s != null and s.charges > 0:
			return true
	return false


## The raid goes to the nearest attackable enemy BUILDING (never a unit) — INF
## when there is none. A building under a manned enemy watchtower is swapped for
## that tower (phase 10m): the escort storms it, then the spells reach the village.
func _raid_target_building() -> Vector3:
	var target: Vector3 = _raid_target_raw()
	_raid_ward_tower = _warding_tower_at(target)
	return _raid_ward_tower.center_world() if _raid_ward_tower != null else target


func _raid_target_raw() -> Vector3:
	if building_manager == null or nav_grid == null:
		return Vector3.INF
	var from: Vector3 = tribe.shaman.position if _shaman_alive() \
		else nav_grid.cell_to_world(base_anchor)
	# The target tribe's village first (2026-12-05), any enemy building otherwise.
	var only: int = tribe.ai_target_tribe
	for pass_only in ([only, -1] if only >= 0 else [-1]):
		var best: Vector3 = Vector3.INF
		var best_d: float = INF
		for b in building_manager.buildings:
			if not is_instance_valid(b) or b.tribe_id == tribe.id or b.health <= 0 \
					or not b.is_attackable() or not _knows(b):
				continue
			if pass_only >= 0 and b.tribe_id != pass_only:
				continue
			var d: float = b.center_world().distance_squared_to(from)
			if d < best_d:
				best_d = d
				best = b.center_world()
		if best != Vector3.INF:
			return best
	return Vector3.INF


## The tribe's living golems (from the tick cache when there is one).
## Living own angel golems.
func _own_angel_count() -> int:
	var n: int = 0
	for u in tribe.units:
		if is_instance_valid(u) and u is AngelGolem and u.state != Unit.State.DEAD:
			n += 1
	return n


func _own_golem_count(cache: TickCache) -> int:
	if cache != null:
		return cache.golems.size()
	var n: int = 0
	for u in tribe.units:
		if is_instance_valid(u) and u is Golem and u.state != Unit.State.DEAD:
			n += 1
	return n


## Summons a golem 3 m in front of the shaman toward `aim`, trying the golem spells in
## AIGolems.summon_order (a spell without a charge falls through). The spell snaps the
## point onto walkable ground itself.
## Against a bigger enemy golem nearby (`enemy_golem`) a kind whose fresh golem is weaker is
## skipped (2026-12-05: it only takes heavy damage and does little — lightning answers instead).
func _summon_golem(shaman: Unit, aim: Vector3, at_home: bool, enemy_golem: Golem = null) -> bool:
	var toward: Vector3 = Vector3(aim.x - shaman.position.x, 0.0, aim.z - shaman.position.z)
	var at: Vector3 = shaman.position
	if toward.length_squared() > 0.001:
		at += toward.normalized() * 3.0
	for id in AIGolems.summon_order(at_home):
		# Away from home, avoid splitting ritual kills with a second recipient.
		if not at_home and id in [&"golem", &"demon_golem"] and golem_ai != null \
				and is_instance_valid(golem_ai.raising) and not (golem_ai.raising is AngelGolem):
			continue
		if enemy_golem != null and is_instance_valid(enemy_golem) \
				and not AIGolems.summon_holds_its_own(id, enemy_golem.health):
			continue
		# The angel golem (2026-12-21) only while the AI sacrifices and has fewer than AI_ANGEL_MAX.
		if id == &"angel_golem" and not AIGolems.may_summon_angel(_own_angel_count(),
				personality.sacrifices(tribe.population())):
			continue
		# Worth it (2026-12-05): the foes around the aim must be worth the summon.
		if _spell_worth(id, aim, WORTH_R_GOLEM) and _cast(id, at):
			return true
	return false


## Is the shaman defending her own village (a threat there, she within its defend radius)?
func _shaman_at_home(shaman: Unit, threat: Dictionary) -> bool:
	if nav_grid == null:
		return false
	var anchor_world: Vector3 = nav_grid.cell_to_world(base_anchor)
	var home: bool = _flat_span(shaman.position, anchor_world) <= _defend_radius()
	return home and (not threat.is_empty() or state != AIState.State.ATTACK)


## True when any living own unit stands within `radius` of `at` (friendly-fire
## guard for the firestorm).
func _own_units_near(at: Vector3, radius: float) -> bool:
	if unit_manager == null:
		return false
	for u in unit_manager.get_units_touching(at, radius):   # an own giant counts with her body
		if u.tribe_id == tribe.id and u.state != Unit.State.DEAD:
			return true
	return false


## Nearest ATTACKABLE enemy building whose centre is within `radius` of `pos`.
## Feeds the spell heuristic (lightning / volcano / sink / flatten), so the filter
## stops the AI from burning charges on the invulnerable reincarnation circle.
func _nearest_enemy_building(pos: Vector3, radius: float) -> Building:
	if building_manager == null:
		return null
	var best: Building = null
	var best_dist: float = radius
	for building in building_manager.buildings:
		if not is_instance_valid(building) or building.tribe_id == tribe.id:
			continue
		if building.health <= 0 or not building.is_attackable() or not _knows(building):
			continue
		if _warded(building.center_world()):
			continue   # under a manned enemy watchtower: no spell reaches it (10m)
		var d: float = building.center_world().distance_to(pos)
		if d <= best_dist:
			best_dist = d
			best = building
	return best


## Number of ATTACKABLE enemy buildings whose centre lies within `radius` of
## `pos` — the volcano's "is this cluster worth a charge" count must not be
## inflated by the reincarnation circle, which the lava cannot touch.
func _enemy_buildings_near(pos: Vector3, radius: float) -> int:
	if building_manager == null:
		return 0
	var count: int = 0
	for building in building_manager.buildings:
		if not is_instance_valid(building) or building.tribe_id == tribe.id \
				or building.health <= 0 or not building.is_attackable() or not _knows(building):
			continue
		if building.center_world().distance_to(pos) <= radius:
			count += 1
	return count


func _count_enemies_near(enemies: Array[Unit], pos: Vector3, radius: float) -> int:
	var count: int = 0
	for enemy in enemies:
		if enemy.position.distance_to(pos) <= radius:
			count += 1
	return count


## Cast point for a foundation-breaking flatten next to a slope building: a
## square centred here reaches into the footprint while its level differs
## from the building's ground by more than the break threshold. INF when the
## surroundings are level (flatten would change nothing).
func _flatten_break_point(building: Building) -> Vector3:
	var td: TerrainData = building.terrain_data
	if td == null:
		return Vector3.INF
	var center: Vector3 = building.center_world()
	var base_h: float = td.get_height(center.x, center.z)
	for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var probe: Vector3 = center + dir * FLATTEN_OFFSET
		if not td.has_ground(probe.x, probe.z):
			continue   # Void: get_height() clampt und meldet dort die Randhoehe
		var h: float = td.get_height(probe.x, probe.z)
		if h <= TerrainData.SEA_LEVEL:
			continue   # flattening onto a water-level point is the sink's job
		if absf(h - base_h) > FLATTEN_MIN_STEP:
			return Vector3(probe.x, h, probe.z)
	return Vector3.INF


## Centre of the first enemy that has CLUSTER_MIN_ENEMIES-1 more enemies
## within CLUSTER_RADIUS; INF when the enemies are too spread out.
func _densest_cluster(enemies: Array[Unit]) -> Vector3:
	for candidate in enemies:
		var close: int = 0
		var centroid: Vector3 = Vector3.ZERO
		for other in enemies:
			if other.position.distance_to(candidate.position) <= CLUSTER_RADIUS:
				close += 1
				centroid += other.position
		if close >= CLUSTER_MIN_ENEMIES:
			return centroid / float(close)
	return Vector3.INF


# --- Shared helpers ------------------------------------------------------------------

func _shaman_alive() -> bool:
	return tribe.shaman != null and is_instance_valid(tribe.shaman) \
		and tribe.shaman.state != Unit.State.DEAD


## Building key of a unit kind's camps.
static func _camp_key(kind: StringName) -> StringName:
	match kind:
		&"warrior":
			return &"warrior_camp"
		&"stag_warrior":
			return &"nature_grove"
		&"firewarrior":
			return &"firewarrior_camp"
		&"preacher":
			return &"temple"
	return &""


## The usable camp of `kind` with the shortest line that still takes a brave
## (queue_limit = AI_TRAIN_QUEUE_PER_CAMP), or null when every line is full.
func _camp_with_room(cache: TickCache, kind: StringName) -> TrainingBuilding:
	var best: TrainingBuilding = null
	for b in cache.camp_lists.get(_camp_key(kind), []):
		var camp: TrainingBuilding = b as TrainingBuilding
		if not is_instance_valid(camp) or not camp.has_queue_room():
			continue
		if best == null or camp.queue_load() < best.queue_load():
			best = camp
	return best


## Per camp kind: how many AI ticks in a row EVERY usable camp of the kind stood at
## its queue limit while none of the kind was being built (2026-11-23).
var _camp_full_ticks: Dictionary = {}
var _camp_full_tick: int = -1


## Updates the full-line counters once per AI tick and returns the kinds whose
## lines have been full for AI_CAMP_BACKLOG_TICKS: those get one more camp
## (AIState.missing_camp_kind, counts "camp_backlog").
func _camp_backlog(cache: TickCache) -> Dictionary:
	if _camp_full_tick != _tick_count:
		_camp_full_tick = _tick_count
		for key in [&"warrior_camp", &"firewarrior_camp", &"temple", &"nature_grove"]:
			var camps: Array = cache.camp_lists.get(key, [])
			var full: bool = not camps.is_empty() \
				and int(cache.planned.get(key, 0)) <= camps.size()
			# A Naturhain takes pairs, so its line swings: there "working, and the Hirschkrieger
			# still fall behind" counts instead of a full line.
			var line: int = Balance.AI_TRAIN_QUEUE_PER_CAMP
			if key == &"nature_grove":
				line = Balance.NATURE_GROVE_BRAVES_PER_UNIT
				full = full and AIState.groves_lag(int(cache.kind_counts[&"warrior"]),
					int(cache.kind_counts[&"stag_warrior"]), camps.size())
			for b in camps:
				if not is_instance_valid(b) or (b as TrainingBuilding).queue_load() < line:
					full = false
					break
			var ticks: int = int(_camp_full_ticks.get(key, 0))
			if full:
				ticks = mini(ticks + 1, Balance.AI_CAMP_BACKLOG_TICKS)
			elif key == &"nature_grove":
				ticks = maxi(ticks - 1, 0)   # a short gap between two pairs is no lack of work
			else:
				ticks = 0
			_camp_full_ticks[key] = ticks
	var out: Dictionary = {}
	for key in _camp_full_ticks.keys():
		if int(_camp_full_ticks[key]) >= Balance.AI_CAMP_BACKLOG_TICKS:
			out[key] = true
	return out


## The usable training building that produces `kind` units, from the tick cache.
func _camp_for(cache: TickCache, kind: StringName) -> TrainingBuilding:
	return cache.camps_by_kind.get(_camp_key(kind)) as TrainingBuilding


## Telemetry for the benchmarks (pattern: Unit.dbg_plan_*) — pure counters.
static var dbg_plot_scans: int = 0
static var dbg_plot_cells: int = 0
static var dbg_plot_us: int = 0


## Orientation of the plot _find_plot just accepted. Only valid IMMEDIATELY
## after a successful call — keeping _find_plot's return type a plain Vector2i
## avoids touching every caller and test.
var _plot_orientation: int = 0
## Shared cell budget for ONE _find_plot call (all anchors, both passes). It
## used to be a per-sweep budget, which with up to 4 anchors x 2 passes would
## have allowed 9600 cells in a single tick.
var _plot_budget: int = 0
## Shared budget of EXPENSIVE candidates (each one costs a _plot_reachable A*,
## and a failing one explores the whole reachable component). This has to be
## shared for the same reason as the cell budget: 10e sweeps up to 4 settlement
## anchors plus the expansion anchor in two passes, so a per-sweep budget of 40
## would allow 400 A* runs in a single tick. Measured: that alone pushed the
## worst AI tick from ~54 ms to ~130 ms. Two sweeps' worth is the old ceiling.
var _plot_candidates_left: int = 0
## True while _find_plot sweeps its anchors — then both budgets are SHARED and
## must not be refilled between anchors. A direct _find_supplied_plot call
## (tests, single-anchor probes) refills them instead of scanning nothing.
var _plot_sweep: bool = false
## Round-robin cursor over the non-base settlement anchors (see _find_plot).
var _anchor_cursor: int = 0
var _settlement_cache: Array[Vector2i] = []
var _settlement_age: int = 0
var _base_island_cache: int = -1
var _base_island_version: int = -1
## Per anchor, pass and footprint: where the search goes on, as ring * RING_STRIDE + index in the
## ring — everything before it held no plot when it was last swept (see RING_MEMORY_TICKS).
## Key: ring_memory_key.
var _ring_start: Dictionary = {}
var _ring_start_tick: int = 0
## Every footprint of BUILD_FOOTPRINTS once (_search_start).
static var _footprint_sizes: Array[Vector2i] = _distinct_footprints()
## Cells ONE anchor may scan in the current sweep: the shared budget split evenly
## over the sweep's anchors, so the first ones cannot starve the rest.
var _plot_anchor_cells: int = 0


## Plot search with wood supply, sweeping the settlement anchors nearest-first
## (base, hut clusters, forward racks — a 25-hut village outgrows a single ring
## around one point) and falling back to the wood expansion anchor.
##
## TWO passes: first everything with the spacing requirement, then everything
## without. The relax pass is mandatory — on tight maps a hard spacing rule can
## starve the search completely and the AI would simply stop building.
func _find_plot(footprint: Vector2i, cache: TickCache = null,
		prefer: Vector2i = Vector2i(-1, -1)) -> Vector2i:
	var t0: int = Time.get_ticks_usec()
	dbg_plot_scans += 1
	_plot_budget = Balance.AI_MAX_PLOT_SCAN_CELLS
	_plot_candidates_left = MAX_PLOT_CANDIDATES * 2
	_plot_orientation = 0
	# The sweep COUNT is what the plot search costs: each sweep chews through the
	# shared cell budget before giving up. Sweeping all settlement anchors in both
	# passes (up to 10 sweeps) measured at 1149 cells per search against ~269
	# before 10e. So the list stays short: the base, ONE rotating hut cluster (so
	# every cluster gets its turn across ticks instead of all of them every tick)
	# and the wood expansion anchor.
	var anchors: Array[Vector2i] = []
	if prefer.x >= 0:
		anchors.append(prefer)
	var settlement: Array[Vector2i] = _settlement_anchors(cache)
	if not settlement.is_empty() and not (settlement[0] in anchors):
		anchors.append(settlement[0])   # always the base
	if settlement.size() > 1:
		_anchor_cursor = (_anchor_cursor + 1) % (settlement.size() - 1)
		var rotating: Vector2i = settlement[1 + _anchor_cursor]
		if _anchor_is_apart(rotating, anchors):
			anchors.append(rotating)
	var expansion: Vector2i = _expansion_anchor()
	if expansion.x >= 0 and _anchor_is_apart(expansion, anchors):
		anchors.append(expansion)
	var cell: Vector2i = Vector2i(-1, -1)
	if _tick_count - _ring_start_tick >= RING_MEMORY_TICKS:
		_ring_start.clear()
		_ring_start_tick = _tick_count
	# Even share of the cell budget per anchor (bug 2026-11-16): the base sweep used
	# to eat it all, so the cluster and expansion anchors — where the free ground
	# was — never got a single cell. The relax pass and the tree-less pass below
	# reuse the anchors and get the same share.
	_plot_anchor_cells = maxi(1, Balance.AI_MAX_PLOT_SCAN_CELLS / maxi(1, anchors.size()))
	_plot_sweep = true
	for anchor in anchors:
		cell = _find_supplied_plot(anchor, footprint, Balance.AI_PLOT_SPACING)
		if cell.x >= 0:
			break
	if cell.x < 0 and not anchors.is_empty():
		# Anti-starvation relax pass, BASE ONLY: a hard spacing rule can starve
		# the search on tight maps and stop the AI building at all, but relaxing
		# every anchor would double the whole search.
		# 10g: der Anti-Aushunger-Durchgang entspannt den Abstand auf EINEN Ring
		# statt ihn ganz fallen zu lassen — der Unterschied zwischen "eng gebaut"
		# und "Eingang zugemauert". Die ERREICHBARKEIT bleibt in beiden Durchgaengen
		# Pflicht; genau die war vorher die Luecke, weil der Relax-Pass nur die
		# Plotmitte gegen die Basis prueste.
		cell = _find_supplied_plot(anchors[0], footprint, Balance.AI_PLOT_SPACING_RELAXED)
	if cell.x < 0 and not anchors.is_empty():
		# 10h: LETZTE Rueckfallebene — Bauplatz ohne Baum-Anforderung.
		#
		# _find_supplied_plot verlangt MIN_TREES_NEAR_PLOT Baeume in PLOT_TREE_RADIUS.
		# Eine abgeholzte Basis hatte damit KEINEN gueltigen Bauplatz mehr und die KI
		# blieb komplett stehen (mit einer Sonde bestaetigt: mit Baeumen Bauplatz
		# (47, 47), ohne Baeume (-1, -1)) — nicht weil der Platz voll war, sondern
		# weil kein Baum daneben stand.
		#
		# Die Anforderung war richtig, SOLANGE Holz nur vor Ort geholt werden konnte.
		# Seit 10g Teil 4 und 10h wird Holz aktiv herangetragen (order_supply_wood,
		# Nachschub-Trupps, Regale im Absorptionsradius), also ist "Baum daneben"
		# keine Voraussetzung mehr fuer eine baubare Baustelle. Sie bleibt die
		# BEVORZUGTE Wahl — dieser Durchgang laeuft nur, wenn sonst gar nichts geht,
		# kostet also keinen Tick, der vorher erfolgreich war.
		for anchor in anchors:
			cell = _find_supplied_plot(anchor, footprint,
				Balance.AI_PLOT_SPACING_RELAXED, false)
			if cell.x >= 0:
				break
	_plot_sweep = false
	dbg_plot_us += Time.get_ticks_usec() - t0
	return cell


static func _distinct_footprints() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for kind in BUILD_FOOTPRINTS:
		if not (BUILD_FOOTPRINTS[kind] in out):
			out.append(BUILD_FOOTPRINTS[kind])
	return out


## Key of the ring memory (_ring_start): anchor, spacing, tree demand and footprint.
static func ring_memory_key(anchor: Vector2i, footprint: Vector2i, spacing: int,
		require_trees: bool) -> Vector4i:
	return Vector4i(anchor.x, anchor.y, spacing * 2 + (1 if require_trees else 0),
		footprint.x * 100 + footprint.y)


## Ring search for the first valid plot that has wood in reach AND is
## reachable from the base (phase 8.2). Gives up after MAX_PLOT_CANDIDATES
## unsupplied/unreachable candidates (then the next anchor takes over).
## The ring starts at AI_PLOT_MIN_RADIUS so buildings stop clinging to the anchor.
## `require_trees` false = letzte Rueckfallebene (10h): Holz wird herangetragen.
func _find_supplied_plot(anchor: Vector2i, footprint: Vector2i,
		spacing: int = Balance.AI_PLOT_SPACING,
		require_trees: bool = true) -> Vector2i:
	if not _plot_sweep:
		_plot_budget = Balance.AI_MAX_PLOT_SCAN_CELLS
		_plot_candidates_left = MAX_PLOT_CANDIDATES * 2
	# Per-sweep share on top of the shared ceiling: the shared budget alone is
	# first-come-first-served, so a base sweep over treeless ground would eat it
	# all and the expansion anchor — the whole point of expanding toward wood —
	# would never get a single candidate.
	var checked: int = 0
	var per_sweep: int = maxi(1, MAX_PLOT_CANDIDATES / 2)
	# Bug 2026-11-16 (Seenland: "wood is hoarded, huts are no longer built"): in a
	# grown village the inner rings are full of plots that are placeable but too
	# close to other buildings. Counting those toward `checked` ended every sweep
	# after 20 of them — measured: the first free plot was the 21st to the 196th
	# placeable candidate, so EVERY anchor gave up just short of it, the plot search
	# failed for good and the AI only stockpiled wood. Spacing rejections now have
	# their own, larger cap, and one anchor no longer eats the whole cell budget.
	var cheap: int = 0
	var crowded: int = 0
	var crowded_cap: int = per_sweep * CLEARANCE_REJECT_FACTOR
	var cells_left: int = _plot_budget
	if _plot_sweep:
		cells_left = _plot_anchor_cells
	# Rings searched in vain before are skipped: in a grown village the inner rings
	# are full, and walking through them again every time is what used up the
	# budget before the search ever reached free ground.
	# Per footprint size (2026-12-29): a ring without room for a wharf may well hold a hut.
	var memory_key: Vector4i = ring_memory_key(anchor, footprint, spacing, require_trees)
	# To the very cell (2026-12-29): a sweep that gave up inside a ring used to begin the same ring
	# again and give up at the same cell, so it never got any further out.
	var start: int = _search_start(anchor, footprint, spacing, require_trees)
	var first_ring: int = start / RING_STRIDE
	# 10g Teil 5: der Suchradius folgt der Arena. 40 Zellen reichen auf einer
	# 144er-Karte AN DER NACHBARBASIS VORBEI; eine enge Arena haelt die Basis
	# kompakt — und macht den Sweep billiger.
	var search_radius: int = AIState.plot_search_radius(_arena_span())
	for radius in range(first_ring, search_radius):
		var cells: Array[Vector2i] = ring_cells(anchor, radius)
		for i in range(start % RING_STRIDE if radius == first_ring else 0, cells.size()):
			var cell: Vector2i = cells[i]
			# Everything this loop gets PAST held no plot: remember that.
			_ring_start[memory_key] = radius * RING_STRIDE + i
			# Der Void kostet KEIN Budget (Phase 10j). Anders als Wasser kann er
			# niemals bebaubar werden — keine Landbruecke reicht hinaus —, ihn zu
			# pruefen ist also reine Verschwendung. Auf den Eckanker-Karten liegt
			# der Scheibenrand ~15 Zellen vom Anker, das Baumuster ist aber das
			# OFFENE mit Radius 40: ohne diesen Filter verbrennt ein grosser Teil
			# jedes Rings das gemeinsame AI_MAX_PLOT_SCAN_CELLS. in_disc() prueft
			# die Kartengrenzen mit, faengt also auch die Zellen ab, die
			# ring_cells() ungeprueft ausserhalb des Rechtecks liefert.
			if nav_grid != null and not nav_grid.terrain.in_disc(cell):
				continue
			if _plot_budget <= 0 or cells_left <= 0:
				return Vector2i(-1, -1)
			# Entrance faces the settlement; a non-square footprint turns with
			# it, so orientation has to be decided BEFORE the placement checks.
			var orientation: int = _orientation_toward(cell, footprint, anchor)
			var fp: Vector2i = footprint
			if orientation % 2 == 1:
				fp = Vector2i(footprint.y, footprint.x)
			# The village itself is most of what a sweep walks through (2026-12-29: on an open
			# plateau with hundreds of free plots the budget ran out inside the village).
			var blocked: bool = _plot_surely_blocked(cell, fp)
			if blocked:
				cheap += 1
				if cheap % CHEAP_CELLS_PER_BUDGET != 0:
					continue
			dbg_plot_cells += 1
			_plot_budget -= 1
			cells_left -= 1
			if blocked:
				continue
			# Checks strictly cheapest-first: can_place_at (a few cell lookups),
			# then the bucket-indexed tree count, then the clearance ring
			# ((footprint+4)^2 lookups — 144 for the 8x8 firewarrior camp), and
			# only last the A* reachability. Measured: with clearance ahead of the
			# tree count the plot search cost 3x as much per tick.
			if not commands.can_place_at(cell, fp, orientation):
				continue
			# Every placeable-but-rejected candidate counts toward the per-sweep
			# give-up counter, so a hopeless anchor (treeless ground around the
			# base) bails out early and leaves cell budget for the other anchors.
			if checked >= per_sweep:
				return Vector2i(-1, -1)
			if require_trees and _trees_near_cell(cell) < MIN_TREES_NEAR_PLOT:
				checked += 1
				continue
			if spacing > 0 and not _plot_has_clearance(cell, fp, spacing):
				crowded += 1
				if crowded >= crowded_cap:
					return Vector2i(-1, -1)
				continue
			# Only the A* consumes the SHARED expensive ceiling.
			if _plot_candidates_left <= 0:
				return Vector2i(-1, -1)
			if not _plot_reachable(cell, fp, orientation):
				_plot_candidates_left -= 1
				checked += 1
				continue
			_plot_orientation = orientation
			return cell
	_ring_start[memory_key] = search_radius * RING_STRIDE
	return Vector2i(-1, -1)


## A corner, the middle or an edge of the footprint stands in a building or in water: can_place_at
## says no as well (it looks at every cell), only at many times the price.
func _plot_surely_blocked(cell: Vector2i, footprint: Vector2i) -> bool:
	if nav_grid == null:
		return false
	var terrain: TerrainData = nav_grid.terrain
	for z in [cell.y, cell.y + footprint.y / 2, cell.y + footprint.y - 1]:
		for x in [cell.x, cell.x + footprint.x / 2, cell.x + footprint.x - 1]:
			var c: Vector2i = Vector2i(x, z)
			if not terrain.in_bounds(c) or nav_grid.is_cell_blocked_by_building(c) \
					or terrain.cell_height(c) <= TerrainData.SEA_LEVEL + 0.1:
				return true
	return false


static func _anchor_is_apart(anchor: Vector2i, others: Array[Vector2i]) -> bool:
	for other in others:
		if Vector2(anchor - other).length() < PLOT_ANCHOR_MIN_DISTANCE:
			return false
	return true


## Where the plot search of this footprint goes on. What held no room for a smaller footprint
## holds none for this one either, so their memories count as well.
func _search_start(anchor: Vector2i, footprint: Vector2i, spacing: int,
		require_trees: bool) -> int:
	var start: int = Balance.AI_PLOT_MIN_RADIUS * RING_STRIDE
	for other in _footprint_sizes:
		if other.x <= footprint.x and other.y <= footprint.y:
			start = maxi(start, int(_ring_start.get(
				ring_memory_key(anchor, other, spacing, require_trees), 0)))
	return start


## No other building within AI_PLOT_SPACING cells of the footprint. This is what
## ends the "building blocked / unreachable" symptom: the AI used to pack plots
## edge to edge around one anchor. Only ever called for candidates that already
## passed can_place_at, so its own footprint cells are known to be free.
func _plot_has_clearance(cell: Vector2i, footprint: Vector2i,
		spacing: int = Balance.AI_PLOT_SPACING) -> bool:
	if nav_grid == null:
		return true   # headless AI tests without terrain wiring
	var r: Rect2i = Rect2i(cell, footprint).grow(spacing)
	for z in range(r.position.y, r.position.y + r.size.y):
		for x in range(r.position.x, r.position.x + r.size.x):
			if nav_grid.is_cell_blocked_by_building(Vector2i(x, z)):
				return false
	return true


## Entrance side facing `anchor` (Building.orientation 0..3 = S/E/N/W; cell.y IS
## the z axis). Before 10e the AI placed EVERYTHING with orientation 0, which
## left doors facing away from the village and paths running around the building.
static func _orientation_toward(cell: Vector2i, footprint: Vector2i,
		anchor: Vector2i) -> int:
	var centre: Vector2 = Vector2(cell) + Vector2(footprint) * 0.5
	var d: Vector2 = Vector2(anchor) - centre
	if absf(d.x) >= absf(d.y):
		return 1 if d.x > 0.0 else 3
	return 0 if d.y > 0.0 else 2


## Anchors the plot search sweeps, base first: the base anchor, hut-cluster
## centres and the forward wood racks. Cached for AI_SETTLEMENT_TTL_TICKS.
func _settlement_anchors(cache: TickCache) -> Array[Vector2i]:
	if cache == null:
		return [base_anchor] as Array[Vector2i]
	_settlement_age += 1
	if not _settlement_cache.is_empty() \
			and _settlement_age <= Balance.AI_SETTLEMENT_TTL_TICKS:
		return _settlement_cache
	var anchors: Array[Vector2i] = [base_anchor]
	# Greedy clustering: each hut joins the first cluster within the radius.
	var centres: Array[Vector2] = []
	var weights: Array[int] = []
	for hut in cache.huts:
		var p: Vector2 = Vector2(hut.cell)
		var joined: bool = false
		for i in range(centres.size()):
			if centres[i].distance_to(p) <= float(Balance.AI_SETTLEMENT_CLUSTER_RADIUS):
				var w: float = float(weights[i])
				centres[i] = (centres[i] * w + p) / (w + 1.0)
				weights[i] += 1
				joined = true
				break
		if not joined:
			centres.append(p)
			weights.append(1)
	for centre in centres:
		var c: Vector2i = Vector2i(roundi(centre.x), roundi(centre.y))
		if not (c in anchors):
			anchors.append(c)
	for depot in cache.forward_depots:
		if not (depot.cell in anchors):
			anchors.append(depot.cell)
	# Nearest to the base first, then cap — the base itself stays at index 0.
	anchors.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a - base_anchor).length_squared() \
			< Vector2(b - base_anchor).length_squared())
	var anchor_limit: int = _settlement_anchor_limit()
	if anchors.size() > anchor_limit:
		anchors.resize(anchor_limit)
	_settlement_cache = anchors
	_settlement_age = 0
	return anchors


## Island the base stands on (cached against the walkability version).
func _base_island() -> int:
	if nav_grid == null:
		return -1
	if _base_island_version == nav_grid.change_version:
		return _base_island_cache
	# The anchor cell itself is usually COVERED by the reincarnation site and
	# therefore unwalkable (island -1) — snap to the nearest walkable cell first,
	# otherwise every fresh site would look unreachable and get scrapped.
	_base_island_cache = nav_grid.island_at(nav_grid.nearest_walkable_cell(base_anchor))
	# 10g: a fully enclosed base still returned -1, and _accept_or_scrap_site then
	# had to accept EVERYTHING ("never scrap on a guess") — exactly when a bad plot
	# hurts most. Fall back to the island the tribe's own reincarnation site stands
	# on (walkable by construction).
	if _base_island_cache < 0 and tribe != null:
		for b in tribe.buildings:
			if is_instance_valid(b) and b is ReincarnationSite and b.health > 0:
				_base_island_cache = b.approach_island()
				break
	_base_island_version = nav_grid.change_version
	return _base_island_cache


## Accepts a freshly placed site, or scraps it when no worker can ever reach it.
## Thanks to 10d an unbuilt site (build_progress == 0) vanishes instantly with a
## full refund, so a layout mistake no longer blocks a construction slot forever.
##
## Banning the cell is the essential half: without it the AI would place and
## demolish the SAME cell on every tick — an endless loop, worse than the bug.
func _accept_or_scrap_site(site: Building, cell: Vector2i) -> bool:
	if nav_grid == null or site == null or not is_instance_valid(site):
		return true
	# 10g: judged against _home_islands(), i.e. the SAME truth the plot sweep uses —
	# pre-check, acceptance and the guard can no longer disagree.
	var homes: Dictionary = _home_islands()
	if homes.is_empty():
		return true   # cannot tell — never scrap on a guess
	var island: int = site.approach_island()
	if island >= 0 and homes.has(island):
		return true
	_self_scrap = true
	commands.demolish_building(tribe, site)
	_self_scrap = false
	_ban_plot(cell)
	return false


## True when a worker can actually WALK to a plot with this footprint and
## orientation (10g Teil 2).
##
## Phase 8.2 proved this with a find_path from base_anchor to the plot CENTRE. That
## A* explored the whole reachable component on every FAILURE and was the single
## expensive check in the sweep, AND it answered a different question than
## _accept_or_scrap_site, which judges the APPROACH point — so the AI placed sites
## it then demolished. Both now ask Building.approach_cell_for and compare islands.
##
## The island compare is not an approximation: NavGrid's islands are the connected
## components of exactly the AStarGrid2D solidity find_path uses, and its
## 4-connected fill is equivalent to DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES (a diagonal
## step needs both orthogonal neighbours free, which already 4-connects the cells).
## The APPROACH_SEARCH_RINGS bound replaces the old 3.0-m endpoint tolerance that
## guarded against find_path snapping across a cliff.
func _plot_reachable(cell: Vector2i, footprint: Vector2i = Vector2i.ONE,
		orientation: int = 0) -> bool:
	if nav_grid == null:
		return true   # headless AI tests without terrain wiring
	if _plot_banned(cell):
		return false
	var approach: Vector2i = Building.approach_cell_for(nav_grid, cell, footprint,
		orientation)
	if approach.x < 0:
		# Fully enclosed / island-less plot: nobody can ever serve it. This case is
		# NEW — the old centre-based A* happily accepted a plot whose doorway was
		# walled in.
		_ban_plot(cell)
		return false
	var island: int = nav_grid.island_at(approach)
	if island >= 0 and _home_islands().has(island):
		return true
	_ban_plot(cell)
	return false


## Bans a plot cell for AI_PLOT_BAN_TICKS. NOT forever as before 10g: a landbridge
## can connect that ground later, and a session-long ban made the AI blind to it.
func _ban_plot(cell: Vector2i) -> void:
	_unreachable_plots[cell] = _tick_count + Balance.AI_PLOT_BAN_TICKS


func _plot_banned(cell: Vector2i) -> bool:
	var until: int = int(_unreachable_plots.get(cell, -1))
	if until < 0:
		return false
	if _tick_count >= until:
		_unreachable_plots.erase(cell)
		return false
	return true


## Islands the tribe can actually put hands on: the base island plus the islands
## its IDLE braves stand on (a crew that already crossed a landbridge counts).
##
## Computed at most once per tick and only LAZILY — the base island answers almost
## every question, so the loop over the idle pool is paid only when a candidate
## plot sits somewhere else. Deliberately NOT derived from the own buildings:
## Building.approach_island() re-scans up to APPROACH_SEARCH_RINGS after every
## walkability change, and the AI bumps NavGrid.change_version whenever it places
## a building.
func _home_islands() -> Dictionary:
	if nav_grid == null:
		return {}
	if _home_islands_version == nav_grid.change_version \
			and _home_islands_tick == _tick_count:
		return _home_islands_cache
	var out: Dictionary = {}
	var base: int = _base_island()
	if base >= 0:
		out[base] = true
	if tribe != null:
		for unit in tribe.units:
			if not is_instance_valid(unit) or unit.state != Unit.State.IDLE:
				continue
			if not (unit is Brave):
				continue
			var id: int = nav_grid.island_at(nav_grid.world_to_cell(unit.position))
			if id >= 0:
				out[id] = true
	_home_islands_cache = out
	_home_islands_version = nav_grid.change_version
	_home_islands_tick = _tick_count
	return out


## True when fewer than FORESTER_MIN_TREES trees stand within PLOT_TREE_RADIUS
## of the base anchor (no tree data -> false, so headless AI tests are stable).
func _wood_thin_near_base() -> bool:
	if tree_manager == null or nav_grid == null:
		return false
	var pos: Vector3 = nav_grid.cell_to_world(base_anchor)
	return tree_manager.count_trees_near(pos, PLOT_TREE_RADIUS) < FORESTER_MIN_TREES


## Keeps AIState.forester_workers idle braves working in each usable forester
## (never below the minimum economy crew). The forester ignores braves once
## its slots are full.
func _staff_foresters(cache: TickCache) -> void:
	if cache.foresters.is_empty():
		return
	if cache.brave_count <= _min_economy(cache):
		return
	# 2 workers early, up to the forester's full 4 once the tribe can spare them.
	var workers: int = AIState.forester_workers(cache.brave_count)
	for f in cache.foresters:
		while f.occupants.size() < workers and f.has_free_slot():
			var brave: Array[Unit] = cache.take_idle(1)
			if brave.is_empty():
				return
			commands.order_forester(brave, f)


## Keeps idle braves working in each usable production shop up to its own
## slot count (7f; never below the minimum economy crew) — the Workshop check
## covers the fire-ram workshop and the airship wharf (subclasses). The wharf
## takes technicians only (2026-12-11): the missing ones are trained in a
## training hall (_train_technicians). Fresh
## vehicles are auto-manned by their shop.
func _staff_workshops(cache: TickCache) -> void:
	if cache.workshops.is_empty():
		return
	if cache.brave_count <= _min_economy(cache):
		return
	# Technicians the wharfs still lack (2026-12-11: only they man a wharf).
	var tech_short: int = 0
	for ws in cache.workshops:
		var techs_only: bool = ws is AirshipWharf or ws is SteamFactory
		while ws.occupants.size() < ws.worker_slots() and ws.has_free_slot():
			var worker: Array[Unit] = cache.take_idle_technicians(1) if techs_only \
				else cache.take_idle(1)
			if worker.is_empty():
				if techs_only:
					tech_short += ws.worker_slots() - ws.occupants.size()
					break
				return
			commands.order_workshop(worker, ws)
	_train_technicians(cache, tech_short)


## Bretter (Paket 2): the AI saws for a board site, otherwise only up to
## AI_SAWMILL_BOARD_RESERVE boards — a full store of 20 would cost 40 wood nobody
## needs. Uses the player's own switch (Building.paused, "Sägen an/aus").
## A steam-factory rung that is still waiting for its boards counts as demand too:
## the hall costs STEAM_FACTORY_BOARD_COST (13) > AI_SAWMILL_BOARD_RESERVE (8), so the
## mill stopping at the reserve would block the hall for good (found 2026-12-21).
func _tick_sawmills(cache: TickCache) -> void:
	var demand: bool = not cache.board_sites.is_empty() or not cache.steam_factories.is_empty() \
		or AIState.steam_factory_waits_for_boards(personality.tech_rungs(cache.population),
			int(cache.planned.get(&"steam_factory", 0)), tribe.building_unlocked(&"steam_factory"))
	for sm in cache.sawmills:
		if not is_instance_valid(sm):
			continue
		var mill: Sawmill = sm as Sawmill
		mill.paused = not demand and mill.stored_boards() >= Balance.AI_SAWMILL_BOARD_RESERVE


## Sends idle braves into a training hall for the technicians the wharfs still
## lack (minus those already in training); never below the economy minimum.
func _train_technicians(cache: TickCache, missing: int) -> void:
	var need: int = missing - cache.technicians_in_training
	if need <= 0 or cache.training_halls.is_empty():
		return
	if cache.brave_count - need <= _min_economy(cache):
		need = cache.brave_count - _min_economy(cache)
	for i in range(need):
		var hall: TrainingBuilding = null
		for h in cache.training_halls:
			var tb: TrainingBuilding = h as TrainingBuilding
			if tb.has_queue_room() and (hall == null or tb.queue_load() < hall.queue_load()):
				hall = tb
		if hall == null:
			return
		var brave: Array[Unit] = cache.take_idle(1)
		if brave.is_empty():
			return
		commands.order_train(hall, brave)
		cache.technicians_in_training += 1


## Routes part of the brave stream into training AT THE SOURCE (10g): a hut whose
## rally point lies on a usable training building sends every fresh brave straight
## into that camp's queue (Hut._spawn_brave -> Building.rally_training_building,
## engine behaviour since 5d that the AI never used — it set no rally point on ANY
## building).
##
## Two things this buys beyond saving commands: the brave never becomes IDLE, so it
## cannot be grabbed by the wood crews / workshop staffing that read the same idle
## pool, and _tick_train no longer needs one order per brave.
##
## Deliberately throttled and hysteretic: a rally point that moves every tick would
## send the stream ping-ponging between camps. Only re-assigned every
## AI_HUT_RALLY_TICK_INTERVAL ticks.
func _tick_hut_rallies(cache: TickCache) -> void:
	if commands == null or cache.huts.is_empty():
		return
	if _tick_count % Balance.AI_HUT_RALLY_TICK_INTERVAL != 0:
		return
	# Camps that can actually take a queue, in army-mix deficit order — the same
	# truth _tick_train uses, so the routing and the batch cannot disagree.
	var order: Array[StringName] = _training_order(cache, cache.kind_counts)
	var camps: Array[Building] = []
	for kind in order:
		# One camp for the warriors' share: the barracks only while the Naturhain's line is full.
		# Huts send their braves one by one; _tick_grove_pairs adds a missing partner.
		if kind == &"warrior" and not camps.is_empty() and camps.back() is NatureGrove:
			continue
		if kind == &"stag_warrior" and _camp_with_room(cache, kind) == null:
			continue
		# Prefer a camp whose line still has room (2026-11-23); a hut pointing at
		# a full line just yields an idle brave, which the AI then uses elsewhere.
		var camp: TrainingBuilding = _camp_with_room(cache, kind)
		if camp == null:
			camp = _camp_for(cache, kind)
		if camp != null:
			camps.append(camp)
	# On long approaches, keep the village growing once its home guard stands.
	# Trainees are already committed while they are still walking to camp.
	var below_guard: bool = _below_guard(cache)
	var boost: bool = cache.brave_count - cache.braves_in_training > _min_economy(cache) \
		and (below_guard or cache.population >= Balance.AI_DISTANT_BUILDUP_POP \
			or _arena_span() < Balance.AI_DISTANT_BASE)
	var share_build: float = Balance.AI_TRAINING_SURPLUS_BUILD if boost \
		else personality.training_share_build
	var share_army: float = Balance.AI_TRAINING_SURPLUS_ARMY if boost \
		else personality.training_share_army
	var share: float = AIState.training_hut_share(state, cache.army_count,
		attack_wave_size, share_build, share_army)
	# Below the home guard the huts feed the camps at the army share, even in BUILD.
	if below_guard:
		share = maxf(share, share_army)
	share *= Balance.AI_TRAINING_RALLY_FACTOR[difficulty]
	if golem_ai != null and golem_ai.preparing():
		share = minf(share, personality.training_share_build)
	# floori, never ceil: rounding UP would route every hut of a one-hut tribe and
	# leave it without a single free brave.
	var wanted: int = clampi(int(floor(float(cache.usable_huts) * share)),
		0, maxi(cache.usable_huts - 1, 0))
	if camps.is_empty():
		wanted = 0
	var assigned: int = 0
	for i in range(cache.huts.size()):
		var hut: Building = cache.huts[i]
		if not is_instance_valid(hut) or not hut.is_usable():
			continue
		if assigned < wanted:
			var camp: Building = camps[assigned % camps.size()]
			# Already pointing at the right camp: leave it alone (hysteresis).
			if hut.rally_training_building() != camp:
				commands.set_rally_point(tribe, hut, camp.center_world())
			assigned += 1
		elif hut.rally_training_building() != null:
			# Over the share: hand the hut back to free-brave production.
			commands.set_rally_point(tribe, hut, hut.edge_spawn_position())
	dbg_hut_rallies = assigned


## Boards idle firewarriors onto own under-crewed airships (first AI stage:
## the ship flies with the attack wave and its deck crew fires on arrival —
## no unload micro). Uses the same mobile-reserve rule as the towers so the
## ground force is not starved.
func _man_airships(cache: TickCache) -> void:
	if cache.understaffed_airships.is_empty():
		return
	# Keep a mobile reserve on the ground (same rule as the watchtowers).
	var budget: int = mini(cache.idle_fw_left(),
		cache.total_firewarriors - WATCHTOWER_MIN_MOBILE_FW)
	for ship in cache.understaffed_airships:
		while budget > 0 and ship.crew_count() < (ship as Airship).max_crew:
			var fw: Array[Unit] = cache.take_idle_fw(1)
			if fw.is_empty():
				return
			commands.order_crew(fw, ship)
			budget -= 1


## Mans usable watchtowers that still have room with idle firewarriors, keeping
## at least WATCHTOWER_MIN_MOBILE_FW firewarriors mobile so the attack force is
## not starved (7h). Warriors/preachers stay in the field; the AI garrisons the
## ranged fire posts.
func _man_watchtowers(cache: TickCache) -> void:
	if cache.towers.is_empty():
		return
	for tower in cache.towers:
		while tower.has_crew_room():
			if cache.idle_fw_left() <= WATCHTOWER_MIN_MOBILE_FW:
				return   # keep a mobile firewarrior reserve
			var fw: Array[Unit] = cache.take_idle_fw(1)
			if fw.is_empty():
				return
			commands.order_garrison(fw, tower)


func _trees_near_cell(cell: Vector2i) -> int:
	if tree_manager == null or nav_grid == null:
		return MIN_TREES_NEAR_PLOT   # no tree data (tests): treat as supplied
	var pos: Vector3 = nav_grid.cell_to_world(cell)
	return tree_manager.count_trees_near(pos, PLOT_TREE_RADIUS)


## Cell of the nearest tree to the base — the anchor for expanding the base
## toward fresh wood. Cached for a few ticks: the pick scans every tree with
## an island check each, and the nearest grove does not move second-to-second.
func _expansion_anchor() -> Vector2i:
	if tree_manager == null or nav_grid == null:
		return Vector2i(-1, -1)
	_expansion_anchor_age += 1
	if _expansion_anchor_cache.x >= 0 \
			and _expansion_anchor_age <= EXPANSION_ANCHOR_TTL_TICKS \
			and tree_manager.has_tree_at(_expansion_anchor_cache):
		return _expansion_anchor_cache
	var here: Vector3 = nav_grid.cell_to_world(base_anchor)
	var tree = tree_manager.nearest_tree(here)
	# 10g Teil 5: nicht in Feindgebiet expandieren — derselbe Territoriumstest wie
	# in _detect_threat, ein Vergleich zweier Distanzen.
	if tree != null and is_instance_valid(tree):
		var owner_id: int = _nearest_enemy_tribe(tree.position)
		if owner_id >= 0 and not _in_own_territory(tree.position, owner_id, here):
			tree = null
	if tree == null or not is_instance_valid(tree):
		_expansion_anchor_cache = Vector2i(-1, -1)
		return Vector2i(-1, -1)
	_expansion_anchor_cache = nav_grid.world_to_cell(tree.position)
	_expansion_anchor_age = 0
	return _expansion_anchor_cache


## A site far from the base gets an escort of idle braves — the
## BuildingManager only recruits workers within ~30 m of the site.
func _send_escort_if_remote(cache: TickCache, cell: Vector2i) -> void:
	if nav_grid == null:
		return
	if Vector2(cell - base_anchor).length() <= EXPANSION_DISTANCE:
		return
	var escort: Array[Unit] = cache.take_idle(EXPANSION_ESCORT)
	if not escort.is_empty():
		commands.order_move(escort, nav_grid.cell_to_world(cell))


static func ring_cells(center: Vector2i, radius: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if radius == 0:
		cells.append(center)
		return cells
	for dx in range(-radius, radius + 1):
		cells.append(center + Vector2i(dx, -radius))
		cells.append(center + Vector2i(dx, radius))
	for dz in range(-radius + 1, radius):
		cells.append(center + Vector2i(-radius, dz))
		cells.append(center + Vector2i(radius, dz))
	return cells


## Foreign tribe whose anchor is nearest to `pos`, or -1 without any known anchor
## (10g Teil 5 — feeds the territory test).
func _nearest_enemy_tribe(pos: Vector3) -> int:
	var best: int = -1
	var best_d: float = INF
	for id in _enemy_anchors:
		var d: float = _flat_span(pos, _enemy_anchors[id])
		if d < best_d:
			best_d = d
			best = int(id)
	return best


## Re-checks EXISTING sites (10g Teil 2). Terrain spells (landbridge, earthquake,
## sink, volcano), lava and the AI's own later buildings can cut a standing site
## off — nothing looked at that after placement, so it sat there until the 120-s
## construction decay removed it, blocking a build slot the whole time.
##
## Costs one comparison of two ints per site, both already cached against
## NavGrid.change_version. No find_path, and no island trigger the AI did not
## already have. Iterates cache.sites only — no extra buildings pass, which
## test_ai_tick_cache_walks_units_once_per_tick pins down.
func _tick_site_guard(cache: TickCache) -> void:
	if nav_grid == null or commands == null:
		return
	if _tick_count % Balance.AI_SITE_GUARD_INTERVAL != 0:
		return
	var homes: Dictionary = _home_islands()
	if homes.is_empty():
		return   # cannot tell — never scrap on a guess
	var scrapped: bool = false
	for site in cache.sites.duplicate():
		if not is_instance_valid(site) or site.health <= 0 or site.demolishing:
			continue
		var note: SiteNote = _note_for(site)
		var island: int = site.approach_island()
		if island >= 0 and homes.has(island):
			note.strikes = 0
			continue
		note.strikes += 1
		# TWO strikes are mandatory: island labels may be up to
		# NavGrid.ISLAND_REFRESH_MS stale, and a landbridge grows over several ticks
		# — a single miss means nothing.
		if note.strikes < Balance.AI_SITE_GUARD_STRIKES or scrapped:
			continue
		if site.has_build_stage():
			# Do NOT demolish: begin_demolish() turns it into a WORKER job and
			# switches _tick_decay off (building.gd: "if not demolishing"). Without
			# reachable workers that blocks the slot FOREVER — worse than the bug.
			# Letting it decay also refunds 100 % instead of 75 %.
			note.abandoned = true
			_ban_plot(site.cell)
			continue
		# build_progress == 0: 10d scraps it instantly with a full refund, so the
		# slot is free again in this very tick.
		_self_scrap = true
		commands.demolish_building(tribe, site)
		_self_scrap = false
		_ban_plot(site.cell)
		cache.sites.erase(site)
		cache.stalled_sites.erase(site)
		scrapped = true
		dbg_site_scraps += 1


## A workshop whose exit a finished vehicle blocks (10g Teil 3). exit_blocked() is
## an O(1) distance check, so this is free inside the existing buildings pass.
func _note_blocked_shop(cache: TickCache, shop: Building) -> void:
	if (shop as Workshop).exit_blocked():
		cache.blocked_shops.append(shop)


## Mans own ground vehicles (10g Teil 3). THE fix for "several workshops but nothing
## ever came out": Workshop._finish_catapult auto-crews ONCE with at most AUTO_CREW
## idle BRAVES within AUTO_CREW_RADIUS (12 m), and CrewedVehicle._tick_auto_recrew
## only pulls military from RECREW_SCAN_RADIUS (3 m). With nobody there the finished
## vehicle blocks the entrance FOREVER — exit_blocked() gates can_start_production —
## and that shop never produces again. The AI called order_crew for airships only.
##
## Runs before _man_watchtowers / _man_airships, which share the idle firewarrior
## pool: freeing a blocked workshop outranks a tower garrison.
##
## Pass 1 (unblock) is deliberately stingy and runs in EVERY state, even under
## threat: ONE unit reaches min_move_crew and gets the vehicle off the pad.
func _tick_vehicle_crews(cache: TickCache, serious_threat: bool) -> void:
	if commands == null:
		return
	# --- Pass 1: free blocked workshop exits.
	for shop in cache.blocked_shops:
		var engine = (shop as Workshop).pending_engine
		if engine == null or not is_instance_valid(engine):
			continue
		var vehicle: CrewedVehicle = engine as CrewedVehicle
		if vehicle == null or vehicle.boarded_count() >= vehicle.min_move_crew:
			continue
		_crew_vehicle(cache, vehicle, vehicle.min_move_crew)
	if serious_threat:
		return
	# --- Pass 2: top up to a FIRING crew, round-robin over the ticks.
	if cache.ground_vehicles.is_empty():
		return
	var filled: int = 0
	for i in range(cache.ground_vehicles.size()):
		if filled >= Balance.AI_VEHICLES_PER_TICK:
			break
		var idx: int = (_vehicle_cursor + i) % cache.ground_vehicles.size()
		var vehicle: CrewedVehicle = cache.ground_vehicles[idx] as CrewedVehicle
		if vehicle == null or not is_instance_valid(vehicle):
			continue
		var target: int = _target_crew(vehicle)
		if vehicle.crew_count() >= target:
			continue
		if _crew_vehicle(cache, vehicle, target) > 0:
			filled += 1
	_vehicle_cursor = (_vehicle_cursor + 1) % maxi(cache.ground_vehicles.size(), 1)
	_set_workshop_musters(cache)


## Crew the AI aims for: enough to FIRE plus one, because the reload speed scales
## with the crew (SiegeEngine.fire_cooldown_for_crew). Catapult 3, fire ram 2.
func _target_crew(vehicle: CrewedVehicle) -> int:
	return clampi(vehicle.min_fire_crew + Balance.AI_VEHICLE_EXTRA_CREW,
		vehicle.min_move_crew, vehicle.max_crew)


## Fills `vehicle` toward `target`: idle warriors first, then idle firewarriors
## (keeping the tower/airship mobile reserve), braves only on a real surplus.
## PREACHERS ARE EXCLUDED — mechanically they may crew (can_crew_siege only bars
## the shaman and vehicles), but a preacher in State.CREW converts nothing, and the
## AI aims for 30 % preachers precisely because they are its win condition.
## Returns how many units were sent.
func _crew_vehicle(cache: TickCache, vehicle: CrewedVehicle, target: int) -> int:
	var free: int = target - vehicle.crew_count()
	if free <= 0:
		return 0
	if vehicle is SteamTank:
		return _crew_tank(cache, vehicle, free)
	# Never strip the marching squad bare: the state machine drops out of ATTACK
	# below ARMY_RETREAT_SIZE anyway.
	if cache.army.size() <= AIState.ARMY_RETREAT_SIZE and not _braves_may_crew(cache):
		return 0
	# army_count counts State.CREW units, army does not — the difference IS the
	# number of army units already sitting in vehicles.
	var in_vehicles: int = maxi(0, cache.army_count - cache.army.size())
	# maxi(1, ...) is load-bearing: the share is meant to stop a LARGE army from
	# being drained, but int(1 * 0.25) == 0 locked the military out entirely for a
	# small army — and the brave fallback then fired, inverting the user's
	# "military first" rule. At least one army unit may always crew.
	var crew_ceiling: int = maxi(1,
		int(float(cache.army_count) * Balance.AI_VEHICLE_ARMY_CREW_SHARE))
	var sent: int = 0
	while free > 0:
		var picked: Array[Unit] = []
		if in_vehicles + sent < crew_ceiling:
			picked = cache.take_idle_warrior(1)
			if picked.is_empty() and cache.idle_fw_left() > WATCHTOWER_MIN_MOBILE_FW:
				picked = cache.take_idle_fw(1)
		if picked.is_empty() and _braves_may_crew(cache):
			picked = cache.take_idle(1)
		if picked.is_empty():
			break
		commands.order_crew(picked, vehicle)
		sent += 1
		free -= 1
	dbg_vehicles_crewed += sent
	return sent


## Steam tanks take technicians only (user spec 2026-12-20 night): idle ones first,
## the rest is trained in a training hall like the wharf's workers.
func _crew_tank(cache: TickCache, vehicle: CrewedVehicle, free: int) -> int:
	var sent: int = 0
	while free > 0:
		var picked: Array[Unit] = cache.take_idle_technicians(1)
		if picked.is_empty():
			break
		commands.order_crew(picked, vehicle)
		sent += 1
		free -= 1
	if free > 0:
		_train_technicians(cache, free)
	dbg_vehicles_crewed += sent
	return sent


## Braves crew a vehicle only on a real surplus over the economy reserve, or when
## there is barely any military to draw on (early rushes, after a lost wave) —
## the user's rule.
func _braves_may_crew(cache: TickCache) -> bool:
	var spare: int = cache.brave_count - _min_economy(cache)
	return spare >= Balance.AI_VEHICLE_BRAVE_SURPLUS \
		or cache.army_count < Balance.AI_VEHICLE_MILITARY_SCARCE


## Muster point in front of each workshop, so fresh vehicles gather at one spot
## instead of clogging the gate (unmanned vehicles are nav obstacles via
## _refresh_nav_block). NOT the fix for the blockade — that is the crew — just order.
##
## BuildingManager._default_rally_point puts the rally point on the ENTRANCE cell,
## and Workshop._dispatch_point rejects anything within EXIT_CLEAR_RADIUS + 0.5, so
## the default is always ignored. Set once per shop and only refreshed when the
## point became unwalkable — re-pointing every tick would re-target parked vehicles.
func _set_workshop_musters(cache: TickCache) -> void:
	if nav_grid == null:
		return
	for shop in cache.workshops:
		var ent: Vector3 = shop.entrance_world()
		if Vector2(shop.rally_point.x - ent.x, shop.rally_point.z - ent.z).length() \
				> Workshop.EXIT_CLEAR_RADIUS + 0.5:
			continue   # already off the pad
		var toward: Vector3 = nav_grid.cell_to_world(base_anchor)
		var dir: Vector3 = Vector3(toward.x - ent.x, 0.0, toward.z - ent.z)
		if dir.length_squared() < 0.001:
			dir = Vector3(0.0, 0.0, 1.0)
		commands.set_rally_point(tribe, shop,
			ent + dir.normalized() * Balance.AI_VEHICLE_MUSTER_DISTANCE)


# --- Holznachschub und Werkstatt-Regal (10g Teil 4) ---------------------------------

## Supply crews: {"target": Building, "units": Array[Unit]}. Membership from
## Brave.has_supply_job(), NEVER State.IDLE — same trap as _wood_crews.
var _supply_crews: Array[Dictionary] = []
## Wood ticks a shop has looked short, keyed by instance id, plus a round-robin
## cursor so at most AI_SHOP_SUPPLY_PER_TICK shops pay the exact check.
var _shop_short_ticks: Dictionary = {}
var _shop_supply_cursor: int = 0


const MAX_REPAIR_CREWS: int = 4
const REPAIR_CREW_SIZE: int = 4


## Recover disabled buildings first. Already-paid repairs can start immediately,
## even while all the carriers are busy. Keep the cap across logistics ticks.
func _tick_repairs(cache: TickCache) -> void:
	var ranked: Array = []
	for b in cache.damaged:
		if _enemy_near(b.center_world()):
			continue
		var priority: int = 0
		if b is RitualChamber and personality.sacrifices(cache.population):
			priority = 4
		elif b is AirshipWharf or b is Sawmill:
			priority = 3
		elif b is Hut or b is Workshop or b is TrainingBuilding:
			priority = 2
		if b.repair_wood_missing() <= b.wood_incoming():
			priority += 5
		ranked.append([priority, b])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	cache.damaged.clear()
	for entry in ranked:
		var b: Building = entry[1]
		cache.damaged.append(b)
		if cache.repairs_active >= MAX_REPAIR_CREWS or not b.workers.is_empty():
			continue
		if b.wood_stalled and b.repair_wood == 0 and b.wants_more_repair_wood():
			continue
		var crew: Array[Unit] = cache.take_idle_for(b, REPAIR_CREW_SIZE, Balance.AI_BUILDER_WALK_RADIUS)
		if not crew.is_empty() and commands.order_repair(crew, b) > 0:
			cache.repairs_active += 1


# Rebuilt once per logistics tick. A rack's real piles appear exactly once.
# Pickup claims are reconciled on the next trip, including interrupted orders.
var _sources: Array[WoodPile] = []
var _rack_piles: Dictionary = {}
var _mill_piles: Dictionary = {}
var _carriers: Array[Brave] = []


func _collect_sources(cache: TickCache) -> void:
	_sources.clear()
	_rack_piles.clear()
	_mill_piles.clear()
	if building_manager == null or building_manager.wood_pile_manager == null:
		return
	var wpm: WoodPileManager = building_manager.wood_pile_manager
	var protected: Dictionary = {}
	for b in cache.workshops + cache.sites + cache.damaged + cache.upgrades:
		for pile in wpm.piles_in_radius(b.delivery_point(), Building.ABSORB_RADIUS):
			protected[pile] = true
	for depot in cache.depots:
		for pile in (depot as WoodDepot)._stock_piles:
			if is_instance_valid(pile):
				_rack_piles[pile] = depot
	for shop in cache.workshops:
		if shop is Sawmill:
			for pile in shop._board_piles:
				if is_instance_valid(pile):
					_mill_piles[pile] = shop
	for pile in wpm.piles:
		if not is_instance_valid(pile) or pile.is_burning():
			continue
		if _mill_piles.has(pile) or (not protected.has(pile) and (pile.clickable or _rack_piles.has(pile))):
			_sources.append(pile)


func _pickup_claims(boards: bool) -> Dictionary:
	var reserved: Dictionary = {}
	for i in range(_carriers.size() - 1, -1, -1):
		var worker: Brave = _carriers[i]
		if not is_instance_valid(worker) or not worker.has_supply_job():
			_carriers.remove_at(i)
		elif is_instance_valid(worker.task_pile) and worker._supply_target.builds_with_boards() == boards:
			var pile: WoodPile = worker.task_pile
			reserved[pile] = int(reserved.get(pile, 0)) + Brave.CARRY_CAPACITY
	return reserved


func _source_in_range(pile: WoodPile, target: Building, drop: Vector3) -> bool:
	var d2: float = Vector2(drop.x, drop.z).distance_squared_to(Vector2(pile.position.x, pile.position.z))
	if d2 <= Building.ABSORB_RADIUS * Building.ABSORB_RADIUS:
		return false
	if _mill_piles.has(pile):
		return target.builds_with_boards() and is_instance_valid(_mill_piles[pile]) \
			and d2 <= Balance.BOARD_FETCH_RADIUS * Balance.BOARD_FETCH_RADIUS
	if _rack_piles.has(pile):
		var depot = _rack_piles[pile]
		return not (target is WoodDepot) and is_instance_valid(depot) and depot.is_usable()
	return pile.clickable and d2 <= Balance.AI_BUILDER_WALK_RADIUS * Balance.AI_BUILDER_WALK_RADIUS


func _pick_supply_source(worker: Brave, target: Building) -> WoodPile:
	var boards: bool = target.builds_with_boards()
	var reserved: Dictionary = _pickup_claims(boards)
	var drop: Vector3 = target.delivery_point()
	var best: WoodPile = null
	var cost: float = INF
	for pile in _sources:
		if not is_instance_valid(pile) or pile.count_of(boards) <= int(reserved.get(pile, 0)) \
				or not _source_in_range(pile, target, drop) or pile.is_burning():
			continue
		var trip: float = worker.position.distance_to(pile.position) + pile.position.distance_to(drop)
		if trip < cost and nav_grid.same_island(worker.position, pile.position) and not _enemy_near(pile.position):
			best = pile
			cost = trip
	if best != null and not _carriers.has(worker):
		_carriers.append(worker)
	return best


## Allocate each reachable log once, after loads in transit. Board demand never
## sends a logging crew, nor does filling an optional hut rack.
func _uncovered_wood(cache: TickCache) -> int:
	var used: Dictionary = _pickup_claims(false)
	var need: int = 0
	for b in cache.sites + cache.damaged + cache.workshops + cache.upgrades:
		if b.demolishing or b.builds_with_boards():
			continue
		var gap: int
		if b.under_construction:
			gap = _site_unfunded(b)
		elif not b.is_usable():
			gap = b.repair_wood_missing() - b.wood_incoming() - _supply_inbound(b)
		elif b.upgrading:
			gap = b.upgrade_wood_missing() - b.wood_incoming() - _supply_inbound(b)
		elif b is Workshop and b.wood_stalled and not b.paused and not b.product_cap_reached():
			gap = b.stock_wood_missing() - _supply_inbound(b)
		else:
			continue
		if gap <= 0:
			continue
		var drop: Vector3 = b.delivery_point()
		for pile in _sources:
			var available: int = pile.amount - int(used.get(pile, 0))
			if available <= 0 or not _source_in_range(pile, b, drop):
				continue
			if not nav_grid.same_island(drop, pile.position) or _enemy_near(pile.position):
				continue
			var take: int = mini(available, gap)
			used[pile] = int(used.get(pile, 0)) + take
			gap -= take
			if gap <= 0:
				break
		need += gap
	return need


func _tick_supply_runs(cache: TickCache) -> void:
	_prune_supply_crews()
	for target in _supply_targets(cache):
		if _supply_crews.size() >= Balance.AI_MAX_SUPPLY_CREWS or cache.idle_left() == 0:
			return
		if not _supply_crew_for(target).is_empty() or not _has_remote_stock(target):
			continue
		var size: int = Balance.AI_SUPPLY_BRAVES_PER_TARGET
		if target.under_construction:
			size = clampi(ceili(float(_site_unfunded(target)) / Brave.CARRY_CAPACITY), 1, size)
		var crew: Array[Unit] = cache.take_idle_for(target, size, Balance.AI_BUILDER_WALK_RADIUS)
		if crew.is_empty():
			continue
		commands.order_supply_wood(crew, target, _pick_supply_source)
		var accepted: Array[Unit] = []
		for worker in crew:
			if worker._supply_target == target:
				accepted.append(worker)
			elif Brave.is_free_worker(worker):
				cache._idle_braves.append(worker)
		if not accepted.is_empty():
			_supply_crews.append({"target": target, "units": accepted})
			dbg_supply_runs += 1


func _supply_targets(cache: TickCache) -> Array[Building]:
	_collect_sources(cache)
	var out: Array[Building] = []
	for b in cache.damaged:
		if b.wants_more_repair_wood():
			out.append(b)
	var unfunded: Array = []
	for site in cache.sites:
		if site.demolishing:
			continue
		var gap: int = _site_unfunded(site)
		if gap > 0 and _has_remote_stock(site):
			if site.wood_stalled:
				out.append(site)
			else:
				unfunded.append([gap, site])
	unfunded.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	for entry in unfunded:
		out.append(entry[1])
	out.append_array(_starved_shops(cache))
	for hut in cache.upgrades:
		if hut.wants_upgrade_wood():
			out.append(hut)
	out.append_array(_starved_hut_racks(cache))
	return out


## Starved workshops, found as cheaply as possible: Workshop.wants_more_stock_wood()
## costs O(piles x buildings) (piles_in_radius plus _pile_reserved_by_peer per pile),
## so the AI must NEVER call it. Cascade instead:
##   1. shop.wood_stalled — a plain bool, free, and the RIGHT trigger: it is set
##      exactly when the shop's own fetchers found nothing reachable, and they are
##      then walked back INSIDE. can_start_production() does not check the flag, so
##      production starts on the tick the wood lands.
##   2. not producing and nobody inside — its workers are out and failing.
##   3. only for those, and only AI_SHOP_SUPPLY_PER_TICK per wood tick, confirm with
##      the cheap pile proxy, and only after AI_SHOP_SUPPLY_PATIENCE_TICKS. The
##      patience is what stops the supply from fighting the shop's own fetch cycle.
func _starved_shops(cache: TickCache) -> Array[Building]:
	var out: Array[Building] = []
	# Der AIController haelt keinen WoodPileManager — er kommt ueber den
	# BuildingManager, der ihn fuer die Absorption ohnehin braucht.
	var wpm: WoodPileManager = building_manager.wood_pile_manager 		if building_manager != null else null
	if cache.workshops.is_empty() or wpm == null:
		return out
	var checked: int = 0
	for i in range(cache.workshops.size()):
		if checked >= Balance.AI_SHOP_SUPPLY_PER_TICK:
			break
		var idx: int = (_shop_supply_cursor + i) % cache.workshops.size()
		var shop: Workshop = cache.workshops[idx] as Workshop
		if not is_instance_valid(shop) or shop.paused or shop.product_cap_reached():
			continue
		var id: int = shop.get_instance_id()
		var short: bool = shop.wood_stalled \
			or (not shop.production_active and shop.inside_count() == 0)
		if not short:
			_shop_short_ticks.erase(id)
			continue
		checked += 1
		var have: int = wpm.wood_in_radius(shop.delivery_point(),
			Building.ABSORB_RADIUS, shop.stock_uses_boards())
		if have >= shop.stock_target():
			_shop_short_ticks.erase(id)
			continue
		var ticks: int = int(_shop_short_ticks.get(id, 0)) + 1
		_shop_short_ticks[id] = ticks
		if ticks >= Balance.AI_SHOP_SUPPLY_PATIENCE_TICKS:
			out.append(shop)
	_shop_supply_cursor = (_shop_supply_cursor + 1) % maxi(cache.workshops.size(), 1)
	return out


## Empty Dictionary = no crew (typed return: GDScript cannot subscript a value it
## infers as null).
func _supply_crew_for(target: Building) -> Dictionary:
	for crew in _supply_crews:
		if crew["target"] == target:
			return crew
	return {}


func _prune_supply_crews() -> void:
	var kept: Array[Dictionary] = []
	for crew in _supply_crews:
		var target = crew["target"]
		if not is_instance_valid(target) or target.health <= 0:
			continue
		var alive: Array[Unit] = []
		for unit in crew["units"]:
			if is_instance_valid(unit) and unit is Brave \
					and (unit as Brave)._supply_target == target:
				alive.append(unit)
		if alive.is_empty():
			continue
		crew["units"] = alive
		kept.append(crew)
	_supply_crews = kept


## Wood a site still lacks after its workers' loads, the piles at its door and
## any supply crew already on the way.
func _site_unfunded(site: Building) -> int:
	return maxi(0, site.wood_needed_total() - site.wood_incoming() - _supply_inbound(site))


func _has_remote_stock(site: Building) -> bool:
	var drop: Vector3 = site.delivery_point()
	var boards: bool = site.builds_with_boards()
	var reserved: Dictionary = _pickup_claims(boards)
	for pile in _sources:
		if pile.count_of(boards) > int(reserved.get(pile, 0)) and _source_in_range(pile, site, drop) \
				and nav_grid.same_island(drop, pile.position) and not _enemy_near(pile.position):
			return true
	return false


## Wood already walking toward `target` in supply crews — without this the demand
## calculation would order another felling crew every tick for wood that is on its
## way (a supply brave is NOT in target.workers, so wood_incoming cannot see it).
func _supply_inbound(target: Building) -> int:
	var crew: Dictionary = _supply_crew_for(target)
	if crew.is_empty():
		return 0
	var amount: int = 0
	for worker: Brave in crew.units:
		amount += worker.carried_of(target.builds_with_boards())
		if is_instance_valid(worker.task_pile):
			amount += mini(Brave.CARRY_CAPACITY, worker.task_pile.count_of(target.builds_with_boards()))
	return amount


## Usable workshop without a rack inside its absorb radius, or null. A rack THAT
## close is counted by Workshop.stock_wood() as the shop's own stock, so the shop
## stops sending its housed workers out at all.
func _shop_needing_rack(cache: TickCache) -> Workshop:
	for shop in cache.workshops:
		if not is_instance_valid(shop):
			continue
		if _rack_serves(cache, shop) == null:
			return shop as Workshop
	return null


## True while `depot` sits inside SOME own workshop's absorb radius, i.e. counts as
## that shop's rack.
func _rack_serves_any_shop(cache: TickCache, depot: Building) -> bool:
	var flat: Vector2 = Vector2(depot.center_world().x, depot.center_world().z)
	for shop in cache.workshops:
		if not is_instance_valid(shop):
			continue
		var d: Vector3 = shop.delivery_point()
		if Vector2(d.x, d.z).distance_to(flat) <= Building.ABSORB_RADIUS:
			return true
	return false


func _rack_serves(cache: TickCache, shop: Building):
	var drop: Vector2 = Vector2(shop.delivery_point().x, shop.delivery_point().z)
	for depot in cache.planned_racks:
		if is_instance_valid(depot) \
				and depot.footprint_distance_to(drop) <= Building.ABSORB_RADIUS:
			return depot
	return null


## Rack plot for `target` (10g Teil 4 for workshops, 10h Teil 2 for huts). A
## dedicated, bounded scan — NOT _find_plot,
## for two reasons from the 10e measurements: every added sweep multiplies against
## the shared _plot_budget/_plot_candidates_left, and _find_supplied_plot requires
## MIN_TREES_NEAR_PLOT trees regardless of building kind, so a rack in a logged-out
## late-game base would never pass. A rack needs no trees by definition.
##
## Conditions, all derived from code: inside the shop's ABSORB_RADIUS (else it is not
## stock at all), never ON the entrance cell (edge_spawn_position would move), a
## lateral offset from the entrance normal (a 1x1 nav-solid rack right in front of
## the gate would trap the fresh vehicle and make exit_blocked permanent — it would
## CAUSE the Teil-3 bug), and outside any other own delivery point's absorb radius
## (Building._absorb_piles has no ownership concept, a neighbour site would eat it).
## `side_clear` keeps the rack out of a VEHICLE exit corridor; huts have no
## vehicles, so they pass 0.0.
func _find_rack_plot(target: Building, cache: TickCache,
		side_clear: float = Balance.AI_SHOP_RACK_SIDE_CLEAR) -> Vector2i:
	if nav_grid == null or commands == null or target == null:
		return Vector2i(-1, -1)
	# A 1x1 rack has no meaningful entrance side, but the placement below reads
	# _plot_orientation, which _find_plot leaves behind. Pin it to the value the
	# can_place_at pre-filter checks (10i, F4), so filter and placement agree.
	_plot_orientation = 0
	var ent_cell: Vector2i = target.entrance_cell()
	var ent: Vector3 = target.delivery_point()
	var centre: Vector3 = target.center_world()
	var normal: Vector2 = Vector2(ent.x - centre.x, ent.z - centre.z)
	if normal.length_squared() < 0.001:
		normal = Vector2(0.0, 1.0)
	normal = normal.normalized()
	for radius in range(2, Balance.AI_SHOP_RACK_SCAN_RINGS + 2):
		for cell in ring_cells(ent_cell, radius):
			if cell == ent_cell or not commands.can_place_at(cell, Vector2i.ONE):
				continue
			var pos: Vector3 = nav_grid.cell_to_world(cell)
			var to: Vector2 = Vector2(pos.x - ent.x, pos.z - ent.z)
			var dist: float = to.length()
			if dist < Balance.AI_SHOP_RACK_MIN_DIST or dist > Balance.AI_SHOP_RACK_MAX_DIST:
				continue
			# Lateral distance from the exit corridor (0 for huts: no vehicles).
			if side_clear > 0.0 					and absf(to.x * normal.y - to.y * normal.x) < side_clear:
				continue
			if _in_foreign_absorb_radius(cache, pos, target):
				continue
			if not _plot_reachable(cell, Vector2i.ONE, 0):
				continue
			return cell
	return Vector2i(-1, -1)


## True while `pos` lies in the absorb radius of an own building other than `shop`.
func _in_foreign_absorb_radius(cache: TickCache, pos: Vector3, target: Building) -> bool:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for b in tribe.buildings:
		if b == target or not is_instance_valid(b) or b.health <= 0:
			continue
		if b is WoodDepot:
			continue   # a rack next to a rack is harmless
		var d: Vector3 = b.delivery_point()
		if Vector2(d.x, d.z).distance_to(flat) <= Building.ABSORB_RADIUS:
			return true
	return false


## Usable hut that can still be UPGRADED and has no rack inside
## Building.ABSORB_RADIUS of its delivery point, or null (10h Teil 2).
##
## Why this pays for itself: Building._tick_upgrade_absorb pulls wood with
## take_from_radius(delivery_point(), ABSORB_RADIUS) — a rack that close funds every
## upgrade stage with ZERO AI commands. Just-in-time delivery would cost one order
## and one walk per HUT_UPGRADE_WOOD_COST, and with HUT_UPGRADE_DELAY 90 s, four
## stages and up to AI_MAX_HUTS huts that is a permanent stream of orders.
func _hut_needing_rack(cache: TickCache) -> Building:
	for hut in cache.huts:
		if not is_instance_valid(hut) or not hut.is_usable():
			continue
		if (hut as Hut).upgrade_stage >= Balance.HUT_MAX_UPGRADE_STAGE:
			continue   # fully upgraded: a rack would serve nothing
		if _rack_near(cache, hut):
			continue
		return hut
	return null


## True while some own rack lies inside `target`'s absorb radius.
func _rack_near(cache: TickCache, target: Building) -> bool:
	var drop: Vector3 = target.delivery_point()
	var flat: Vector2 = Vector2(drop.x, drop.z)
	for depot in cache.planned_racks:
		if is_instance_valid(depot) \
				and depot.footprint_distance_to(flat) <= Building.ABSORB_RADIUS:
			return true
	return false


## True while `depot` sits inside SOME own hut's absorb radius, i.e. counts as a
## hut rack. A rack may serve a hut AND a workshop — then it counts for both, which
## is correct: it really does feed both.
func _rack_serves_any_hut(cache: TickCache, depot: Building) -> bool:
	var flat: Vector2 = Vector2(depot.center_world().x, depot.center_world().z)
	for hut in cache.huts:
		if not is_instance_valid(hut) or not hut.is_usable() or hut.upgrade_stage >= Balance.HUT_MAX_UPGRADE_STAGE:
			continue
		var d: Vector3 = hut.delivery_point()
		if Vector2(d.x, d.z).distance_to(flat) <= Building.ABSORB_RADIUS:
			return true
	return false


## Hut racks that fell below AI_HUT_RACK_STOCK (one upgrade's worth) — they become
## supply targets of the existing _tick_supply_runs, so no new transport mechanism
## is needed (10h Teil 2).
func _starved_hut_racks(cache: TickCache) -> Array[Building]:
	var out: Array[Building] = []
	for depot in cache.depots:
		if not is_instance_valid(depot) or not depot.is_usable():
			continue
		if (depot as WoodDepot).stored_wood() >= Balance.AI_HUT_RACK_STOCK:
			continue
		if _rack_serves_any_hut(cache, depot):
			out.append(depot)
	return out
