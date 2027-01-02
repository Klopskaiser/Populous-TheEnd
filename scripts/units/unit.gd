class_name Unit extends Node3D

## Base class for all units (Brave, Warrior, Firewarrior, Preacher, Shaman).
##
## No physics body: movement walks the NavGrid path via move_toward on the XZ
## plane, Y is snapped from TerrainData every tick. Core logic lives in
## tick(delta) (driven by the UnitManager) so tests can drive it manually
## with artificial deltas, outside the scene tree. Uses local `position`
## (units are direct children of UnitManager at the origin, so local == global
## and it also works outside the tree).
##
## Units have NO visual children: all units are drawn by the central
## UnitRenderer (one MultiMesh draw call). The unit only keeps its animation
## state (anim_base_name + anim_start_ms) and render cache fields.

## Later phases fill in the behaviour for GATHER/BUILD/PANIC/CAST/THROWN.
## SIT = pacified by an enemy preacher (conversion, 5c); ROLL = tumbling
## downhill / knocked over (5d).
## FORESTER = assigned to a forester (housed inside, or briefly out planting a
## sapling, phase 7d).
## CREW = manning a siege engine (phase 7f): the unit walks with the engine on
## its side slot; it defends itself when attacked and returns afterwards.
## RAID = a melee raider INSIDE an enemy building demolishing it (phase 7g):
## removed from the world like a trainee; it steps back out alive when the
## building collapses.
## GARRISON = walking to / stationed inside an own watchtower (phase 7h):
## while approaching the unit is a normal walker; once admitted it is removed
## from the world (protected reserve), driven by the tower.
enum State {IDLE, MOVE, GATHER, BUILD, ATTACK, TRAIN, PANIC, CAST, THROWN, DEAD, SIT, ROLL, FORESTER, CREW, RAID, GARRISON,
	HUNT}   # HUNT (plans/10p stage 3): chasing an animal; appended so stored numbers keep their meaning

signal died(unit: Unit)
## Fired after this unit switched tribes (preacher conversion) — the
## UnitManager refreshes the renderer's instance colour.
signal converted(unit: Unit)
## Fired once when the corpse has finished fading; the UnitManager then removes
## and frees the node.
signal corpse_expired(unit: Unit)
signal state_changed(unit: Unit, new_state: State)

const TRIBE_COLORS: Array[Color] = [
	Color(0.35, 0.55, 1.0),   # 0 = player (blue)
	Color(1.0, 0.3, 0.25),    # 1 = AI (red)
	Color(1.0, 0.9, 0.35),
	Color(0.4, 0.9, 0.45),
]

const ARRIVE_EPS: float = 0.05       # metres: waypoint counts as reached

# --- Melee combat tuning (phase 5b) -------------------------------------------
## Distance at which a unit can land a melee hit on its target.
const MELEE_RANGE: float = Balance.MELEE_RANGE
## Attackers pursue direct (no A*) once this close; farther away they path.
const COMBAT_DIRECT_RANGE: float = 2.5
## Combat units auto-attack enemies within this radius while idle. Braves do NOT
## (they only retaliate when attacked — see _maybe_retaliate).
const AGGRO_RADIUS: float = Balance.MELEE_AGGRO_RADIUS
## Fleeing (passive move while being hit in melee): every this many hits the
## unit falls back into fighting (self-defence) — escaping a brawl works, but
## not always on the first try. Deterministic, not per-frame random.
const FLEE_RETALIATE_HITS: int = 3
## An attacker counts as "in melee" for the flee rule within this range.
const FLEE_MELEE_RANGE: float = MELEE_RANGE * 1.5
## Seconds between melee strikes.
const ATTACK_COOLDOWN: float = Balance.ATTACK_COOLDOWN
## Base target (re)search interval; a small per-unit offset staggers the scans
## so they never all fire on the same frame (never per-frame — see _due_to_scan).
const TARGET_SEARCH_INTERVAL: float = 0.25
## Max ENEMY candidates one scan collects (crowd cost cap). Since phase 8.2
## friendly units no longer consume this budget (blob blindness fix) — see
## UnitManager.get_enemy_candidates.
const SCAN_MAX_CANDIDATES: int = 24
## How long a combat target proven unreachable (failed A* while approaching)
## is ignored by scans — instead of walking into the cliff wall (phase 8.2).
const UNREACHABLE_TARGET_MS: int = 3000
## At most this many unreachable-target entries are remembered per unit.
const UNREACHABLE_CACHE_MAX: int = 32
## After a FAILED combat path plan (A* flooded the whole reachable region —
## the most expensive call there is), this unit plans no further combat paths
## for this long. Together with the unreachable cache this caps the failing-A*
## rate of units trapped under a cliff (Ebene-Klippen lag, user bug report).
const COMBAT_PATH_FAIL_COOLDOWN_MS: int = 800
## _approach: closer than this to its point a unit that does not move is there.
const DIRECT_STEP_DONE: float = 0.05
## Radius at which idle / attack-moving combatants notice an enemy BUILDING to
## assault (phase 7g). Larger than the melee aggro so buildings (stationary, big
## targets) are reliably picked up — but still LOWEST priority: an enemy unit in
## the normal aggro radius is always engaged first.
const BUILDING_ENGAGE_RADIUS: float = 12.0
## A melee raider enters only through the ENTRANCE: it must be within this
## distance of the entrance point to slip in (they path around the footprint to
## the door instead of clipping in through the nearest wall). Admitted raiders
## leave the world immediately, so the doorway drains without a real bottleneck.
const RAID_ENTER_RANGE: float = 2.0
## Max simultaneous melee attackers on one target; extras wait and back-fill.
const MAX_MELEE_ATTACKERS: int = 3
## Radius of the ring the (up to 3) attackers stand on around their target.
const MELEE_SLOT_RADIUS: float = 0.9
## Radius overflow attackers wait on around the target until a slot frees.
const MELEE_WAIT_RADIUS: float = 1.7

## Damage per attack kind (Tuning-Defaults, phase 8 adjustable). The kind is
## rolled per strike; the warrior scales all of these by melee_strength().
const MELEE_PUNCH: int = Balance.MELEE_PUNCH
const MELEE_KICK: int = Balance.MELEE_KICK
const MELEE_SHOVE: int = Balance.MELEE_SHOVE
## Chance of a kick / shove on any given strike (else punch). The warrior
## overrides _shove_chance() to shove rarely (he punches/kicks instead).
const KICK_CHANCE: float = Balance.KICK_CHANCE
const SHOVE_CHANCE: float = Balance.SHOVE_CHANCE
## Mean seconds a resting unit holds its stand frame before its idle animation
## runs once (see _idle_anim_interval).
const IDLE_ANIM_INTERVAL: float = Balance.UNIT_IDLE_ANIM_INTERVAL
## Fireball impact damage (slightly above a brave punch; thrown by the
## firewarrior from medium range, see Firewarrior/Fireball).
const FIREBALL_DAMAGE: int = Balance.FIREWARRIOR_FIREBALL_DAMAGE

## When an attack target sits down under a preacher's spell, its attackers
## break off — only this chance (rolled ONCE per attacker per sitting spell)
## keeps one fighting.
const SIT_ATTACK_CONTINUE_CHANCE: float = 0.05

## A defeated unit stays lying on the ground (dead sprite, no interaction) for
## this long, then sinks into the ground over CORPSE_SINK_DURATION and is removed.
const CORPSE_DURATION: float = Balance.CORPSE_DURATION
const CORPSE_SINK_DURATION: float = Balance.CORPSE_SINK_DURATION
## How deep the corpse sprite submerges while sinking (sprite height + margin,
## so nothing pokes out of slopes at the end).
const CORPSE_SINK_DEPTH: float = Balance.CORPSE_SINK_DEPTH
## Share of units that end up on their BELLY instead of on their back in the
## horizontal poses (see PlaceholderSprites.FLAT_ANIMS).
const LIE_FACE_DOWN_CHANCE: float = Balance.LIE_FACE_DOWN_CHANCE

## Drowning (phase 10a): a unit that rolls/is thrown into the sea dies at once
## but keeps flailing at the surface for a moment before it sinks below the
## opaque water plane. Deliberately much shorter than the land corpse — nothing
## may float on the sea.
const DROWN_FLAIL_DURATION: float = Balance.DROWN_FLAIL_DURATION
const DROWN_SINK_DURATION: float = Balance.DROWN_SINK_DURATION
const DROWN_FLOAT_DEPTH: float = Balance.DROWN_FLOAT_DEPTH
const DROWN_SINK_DEPTH: float = Balance.DROWN_SINK_DEPTH
const DROWN_SHORE_MARGIN: float = Balance.DROWN_SHORE_MARGIN
const DROWN_DRAG_MAX: float = Balance.DROWN_DRAG_MAX
const DROWN_DRAG_SPEED: float = Balance.DROWN_DRAG_SPEED
## Tolerance above SEA_LEVEL that still counts as water for gameplay checks.
const WATER_EPS: float = 0.05
## How far a body may have sunk below the waterline and still show a surface
## splash (a drowned sprite never gets deeper than DROWN_FLOAT_DEPTH +
## DROWN_SINK_DEPTH = 2.8, so it splashes for its whole descent).
const SPLASH_MAX_DEPTH: float = 3.0

# --- Knockback (fireball, phase 5c; weakened in 5d for the roll chance) ---------
## Shove distance of a single un-stacked fireball hit (metres)...
const KNOCKBACK_BASE: float = 0.35
## ...plus this much extra per accumulated stack: rapid successive hits shove
## progressively harder (the accumulator decays over time).
const KNOCKBACK_STACK_BONUS: float = 0.25
## How fast the pending displacement is played out (m/s).
const KNOCKBACK_SPEED: float = 10.0
## Accumulator stacks lost per second.
const KNOCKBACK_ACCUM_DECAY: float = 0.8

# --- Rolling (phase 5d) ----------------------------------------------------------
## Ground speed while rolling (slope adds a bit on top).
const ROLL_SPEED: float = Balance.ROLL_SPEED
## Duration of a flat-ground mini roll (shove / fireball knock-over).
const MINI_ROLL_DURATION: float = Balance.MINI_ROLL_DURATION
## Even shorter tumble for adjacent units knocked over by a fireball roll.
const NEIGHBOR_ROLL_DURATION: float = Balance.NEIGHBOR_ROLL_DURATION
## Rolling hurts a little, scaling with how long it lasts.
const ROLL_DPS: float = Balance.ROLL_DPS
## The roll keeps following the fall line while the downhill slope exceeds
## this; on flatter ground it ends once the (mini) duration ran out.
const ROLL_END_SLOPE: float = 0.5
## Trapped-roll safety nets (phase 8.2): a roll in an earthquake bowl can
## follow the fall line forever (the walls stay steeper than ROLL_END_SLOPE)
## — with the deferred-death rule that made units IMMORTAL. A roll that
## makes no net progress ends early (stand up / finish dying), and no roll
## survives the hard time cap.
const ROLL_MAX_DURATION: float = 30.0
const ROLL_PROBE_INTERVAL: float = 2.0
const ROLL_PROBE_MIN_DIST: float = 1.0
## Same hard cap for scripted throws (e.g. a tornado carry that never lands):
## past this the unit dies and drops out of the sky as a corpse.
const THROWN_MAX_DURATION: float = 30.0
## Walking DOWN a slope steeper than this may trigger a roll on its own...
const STEEP_ROLL_SLOPE: float = 1.0
## ...with this chance per second.
const STEEP_ROLL_CHANCE_PER_SEC: float = Balance.STEEP_ROLL_CHANCE_PER_SEC

# --- Throw & panic (phase 6) ---------------------------------------------------------
## Gravity of scripted throw arcs (slightly snappy for gameplay feel).
const THROW_GRAVITY: float = 18.0
## Ceiling of every throw arc, in metres above the ground below (phase 10c).
const LIFT_MAX_HEIGHT: float = Balance.LIFT_MAX_HEIGHT
## Sturz ins All (phase 10j): removal depth below the launch point, plus a time
## backstop for a fall that begins without vertical speed. The invisible wall of
## phase 10c is gone — outside the disc there is simply no ground.
const VOID_FALL_DEPTH: float = Balance.VOID_FALL_DEPTH
const VOID_FALL_MAX_TIME: float = Balance.VOID_FALL_MAX_TIME
## Friction (m/s^2) that bleeds off a landing throw's roll speed on flat
## ground — thrown units tumble on and quickly come to a stop.
const ROLL_FRICTION: float = 6.0
## A speed-driven roll may end once its momentum decayed below this.
const ROLL_STOP_SPEED: float = 1.0
## Throttles for the two throw sounds. Both are mass events — a firestorm or a
## tornado hurls dozens at once — and _land_from_throw is even re-entered per
## tick while start_roll refuses (a casting shaman), so neither is optional.
const LAND_SFX_INTERVAL_MS: int = 150
const AIR_DEATH_SFX_INTERVAL_MS: int = 200

# --- Cliff fall (combat shove / roll over a cliff edge) ------------------------------
## Being shoved (combat/fireball) or rolling over a cliff edge launches the unit
## off it instead of stopping at the rim: fall damage scales with the drop
## (capped at 1/2 brave life) and it rolls away from the impact for a
## drop-scaled duration (capped at 2 s). Steep-but-walkable slopes never trigger.
const CLIFF_FALL_MIN_DROP: float = Balance.CLIFF_FALL_MIN_DROP
const CLIFF_PROBE_DIST: float = Balance.CLIFF_PROBE_DIST
const CLIFF_FALL_DAMAGE_PER_M: float = Balance.CLIFF_FALL_DAMAGE_PER_M
const CLIFF_FALL_MAX_DAMAGE: int = Balance.CLIFF_FALL_MAX_DAMAGE
const CLIFF_ROLL_PER_M: float = Balance.CLIFF_ROLL_PER_M
const CLIFF_ROLL_MAX_DURATION: float = Balance.CLIFF_ROLL_MAX_DURATION
const CLIFF_LAUNCH_SPEED: float = Balance.CLIFF_LAUNCH_SPEED
const CLIFF_LAUNCH_UP: float = Balance.CLIFF_LAUNCH_UP

## Panic effect duration (swarm) and how often a new flee direction is picked.
const PANIC_DURATION: float = Balance.PANIC_DURATION
const PANIC_REDIRECT_INTERVAL: float = 0.5
## Health fraction below which the one-time "badly hurt" sound plays.
const BADLY_HURT_FRAC: float = 0.25

# --- Melee shove (phase 5d) --------------------------------------------------------
## A shove always displaces the target slightly (the brawl shifts around)...
const SHOVE_DISPLACE: float = 0.35
## ...and sometimes knocks it over into a very short roll, even on flat ground.
const SHOVE_ROLL_CHANCE: float = Balance.SHOVE_ROLL_CHANCE

# --- Hill movement (phase 5d) ------------------------------------------------------
## Speed factor lost per unit of uphill slope (rise per metre)...
const UPHILL_SLOWDOWN: float = 0.45
## ...clamped so steep climbs stay possible.
const MIN_SPEED_FACTOR: float = 0.35

# --- Regeneration (phase 5d) ---------------------------------------------------------
## Seconds without ANY combat involvement (dealt/received damage, rolling)
## before slow healing starts.
const REGEN_DELAY: float = Balance.REGEN_DELAY
const REGEN_RATE: float = Balance.REGEN_RATE   # HP per second

var tribe_id: int = 0
## Owning tribe, injected by UnitManager.spawn_unit()/Tribe.add_unit().
var tribe: Tribe = null
var max_health: int = 100
var health: int = 100
var speed: float = 4.0
var state: State = State.IDLE
var waypoint_queue: Array[Vector3] = []
## A queued follow-up order (Shift+right-click on a building / catapult after a
## waypoint route): fired ONCE when the route completes, so the unit walks its
## waypoints first and only THEN enters the building / boards the engine. Cleared
## by any fresh (non-queued) order.
var route_end_action: Callable = Callable()
## Shift-queued follow-up orders (player, 2026-11-26): each entry issues one order
## for this unit when called. They run one after another, each as soon as the unit
## has nothing left to do (IDLE, and no running work task — `_busy_with_task`).
## Filled by queue_order() and by a Shift-move that has to wait (_defers_queued_move);
## emptied by any fresh, unqueued order (clear_order_queue). Not saved: a loaded
## game has no pending shift orders (like route_end_action).
var order_queue: Array[Callable] = []
## True while a queued entry runs: the order it issues is "fresh" by its own rules
## and would otherwise wipe the rest of the queue.
var _running_queued_order: bool = false
## True while a work task ends on its own (Brave._stop_all): the cleanup it shares
## with fresh orders must not wipe the queue — the queue is what comes next.
var _keep_order_queue: bool = false
var patrol: bool = false
## Move mode of the current route: aggressive (attack-move — combatants engage
## enemies they pass) or passive (plain move/flee: march through, only the
## throttled flee rule pulls the unit back into a fight). Set by order_move.
var move_aggressive: bool = false
## Melee hits taken while fleeing (passive move); see FLEE_RETALIATE_HITS.
var _flee_hits: int = 0
## Seconds spent in the current IDLE stretch (reset on every state change);
## drives the idle regrouping into 6-packs (UnitManager, phase 7b).
var idle_seconds: float = 0.0
## The idle 6-pack this unit belongs to (UnitManager.IdleGroup, untyped for
## freed-safety). Membership is STICKY — members never hop between groups;
## the manager's prune drops them when they leave/are ordered away.
var idle_group: RefCounted = null
## False for vehicles (set in CrewedVehicle._init): they never join the idle
## 6-packs — a parked ram must not drive off to a formation slot (user report:
## idle rams creeping toward each other). A FIELD like idle_aggro (hot path).
var joins_idle_groups: bool = true
## Auto-attack radius while idling for NON-combatants (0 = fully passive).
## A FIELD, not a virtual getter — this sits in the per-unit per-tick hot
## path, and one extra virtual call costs ~5 ms/tick with 4000 units. The
## brave sets its small 3 m guard radius in _init; the shaman stays 0.
var idle_aggro: float = 0.0
## Separation passes this unit spent tightly stacked inside another unit;
## past a threshold the UnitManager sends it to a free nearby cell.
var overlap_ticks: int = 0
## Visual-only: the sprite bounces (used by braves flattening terrain).
var hop_visual: bool = false

## Movement direction on the XZ plane (kept when the unit stops); drives the
## choice of the four sprite views. Default: facing the camera side (south).
var facing: Vector3 = Vector3(0, 0, 1)

## Injected by UnitManager.spawn_unit() (or directly by tests).
var terrain_data: TerrainData = null
var nav_grid: NavGrid = null
## When set (in-game), order_move paths are computed via the manager's path
## queue (spread over frames) instead of synchronously — 500 simultaneous
## move orders would otherwise stall a frame with 500 A* runs. Tests leave
## this null and get the old synchronous behaviour.
var path_service: UnitManager = null

var selected: bool = false

## Animation state, consumed by the UnitRenderer: base name (idle/walk/...)
## and the start time for frame timing.
var anim_base_name: StringName = &"idle"
var anim_start_ms: int = 0
## While riding an airship deck (State.CREW) the ship drives the combat anim
## here: unlike tower crew (housed, no tick), deck passengers tick and their own
## _apply_animation would reset the anim every frame — _anim_base() honours this
## instead. Empty = fall back to the plain crew idle/walk.
var crew_action_anim: StringName = &""

## SoA slot in the UnitManager registry (Stufe C1, plans/08d): index into the
## manager's `units` array and every soa_* array; -1 while unregistered. The
## packed-array refs below share the manager's storage (packed arrays are
## by-reference in Godot 4), so the hot position/state writers mirror their
## values without a manager call. The arrays are AUTHORITATIVE for the
## manager's hot loops — every position writer MUST double-write (a missed
## site produces ghost targets at stale positions).
var _idx: int = -1
var _soa_pos: PackedVector3Array
## The move kernel's copy of `speed` (set_walk_speed keeps it in step).
var _soa_speed: PackedFloat32Array
var _soa_state: PackedInt32Array
var _soa_flags: PackedInt32Array
## Combat/move-kernel arrays (Stufe C2, plans/08e): target handle + hold state.
var _soa_target: PackedInt32Array
var _soa_tgen: PackedInt32Array
var _soa_hold: PackedFloat32Array
var _soa_mode: PackedInt32Array
var _soa_scan: PackedFloat32Array
var _soa_wp: PackedVector3Array
var _soa_goal: PackedVector3Array
var _soa_kb: PackedFloat32Array
var _mgr_slot_gen: PackedInt32Array


## Called by UnitManager.register after the SoA slots were appended.
func _bind_soa(manager: UnitManager) -> void:
	_soa_speed = manager.soa_speed
	_soa_pos = manager.soa_pos
	_soa_state = manager.soa_state
	_soa_flags = manager.soa_flags
	_soa_target = manager.soa_target
	_soa_tgen = manager.soa_tgen
	_soa_hold = manager.soa_hold
	_soa_mode = manager.soa_mode
	_soa_scan = manager.soa_scan
	_soa_wp = manager.soa_wp
	_soa_goal = manager.soa_goal
	_soa_kb = manager.soa_kb
	_mgr_slot_gen = manager._slot_gen


## Hook for Tribe.add_unit (the shaman takes her kind's stats here, 10n).
func on_joined_tribe(_t: Tribe) -> void:
	pass


## Sets the walk speed AND its copy in the move kernel (UnitManager.soa_speed is
## captured at register, which runs before the unit joins its tribe).
func set_walk_speed(value: float) -> void:
	speed = value
	if _idx >= 0 and _idx < _soa_speed.size():
		_soa_speed[_idx] = value


## Mirrors position into the manager's SoA arrays. Every writer that sets the
## position of a REGISTERED unit and does not end in _snap_to_ground must call
## this (see plans/08d C1 writer audit).
func _sync_soa_pos() -> void:
	var i: int = _idx
	if i >= 0:
		_soa_pos[i] = position


## Event-mirrored separation/scan flags (garrison, crew boarding, conversion
## immunity via targetable). Call after any input of _compute_soa_flags changed.
func _sync_soa_flags() -> void:
	if _idx >= 0:
		_soa_flags[_idx] = _compute_soa_flags()


## True for a unit that walks straight through other units (see
## UnitManager.FLAG_NO_COLLISION). Call _sync_soa_flags() when the answer changes.
func ignores_unit_collision() -> bool:
	return false


## True for a vehicle foot units pass through while it keeps colliding with other
## vehicles (steam tank; UnitManager.FLAG_NO_UNIT_PUSH). Static per kind.
func passes_foot_units() -> bool:
	return false


func _compute_soa_flags() -> int:
	var f: int = 0
	if flies or _flight_len > 0.0:
		f |= UnitManager.FLAG_FLIES
	if push_immune:
		f |= UnitManager.FLAG_PUSH_IMMUNE
	if is_crew_seated():
		f |= UnitManager.FLAG_CREW_SEATED
	if ignores_unit_collision():
		f |= UnitManager.FLAG_NO_COLLISION
	if is_targetable():
		f |= UnitManager.FLAG_TARGETABLE
	if unit_kind() == &"preacher":
		f |= UnitManager.FLAG_PREACHER
	if rides_airborne() or _flight_len > 0.0:
		f |= UnitManager.FLAG_AIRBORNE
	if passes_foot_units():
		f |= UnitManager.FLAG_NO_UNIT_PUSH
	return f


## Mirrors attack_target into the SoA handle (slot index + generation, see
## UnitManager.soa_target) — call after EVERY attack_target write. A target
## without a live slot (unregistered, bare test) stores -1.
func _sync_soa_target() -> void:
	var i: int = _idx
	if i < 0:
		return
	var t: Unit = attack_target
	if t != null and is_instance_valid(t) and t._idx >= 0:
		_soa_target[i] = t._idx
		_soa_tgen[i] = _mgr_slot_gen[t._idx]
	else:
		_soa_target[i] = -1


## Opts this unit into the manager's STAND hold kernel (Stufe C2, plans/08e):
## from the NEXT tick_units on, the flat kernel services it over the arrays
## and its object tick is skipped, until the kernel (or an event) drops it
## back. Called from the stable in-range branches of _tick_attack (melee
## strike hold; firewarrior fire stand passes its scan timer + mode). Refuses
## units with per-tick object work pending (burning, knockback playout/decay).
func _enter_soa_hold(scan_timer: float = -1.0,
		mode: int = UnitManager.HOLD_MELEE) -> void:
	var i: int = _idx
	if i < 0 or _burn_time > 0.0 or _knockback_remaining != Vector3.ZERO \
			or _has_pending_buff_work():
		return
	var t: Unit = attack_target
	if t == null or not is_instance_valid(t):
		return
	var ti: int = t._idx
	if ti < 0:
		return
	_soa_target[i] = ti
	_soa_tgen[i] = _mgr_slot_gen[ti]
	# Stand modes park their cooldown in the hold slot; the waiter hold has
	# none and stores a plain held-marker.
	_soa_hold[i] = _attack_cooldown if mode <= UnitManager.HOLD_FIRE else 1.0
	_soa_mode[i] = mode
	_soa_scan[i] = scan_timer
	_soa_kb[i] = knockback_accum   # kernel-side decay while held


## Second-row hold entry (C2, reworked 2026-08-02). HOLD_WAIT parks the ring
## CENTRE in soa_goal: the kernel keeps the standing waiter exactly while the
## two conditions _wait_near re-evaluates still hold — it stands inside the
## band around that centre, and the centre still tracks the target.
## HOLD_WAIT_WALK parks the ring POINT instead and the kernel walks the waiter
## there (the same direct step as the melee pursuit), dropping on arrival.
## Either way a centre that drifts while the waiter is held (the anchor follows
## its defender) is corrected on the next scan drop, at most 0.25 s later; a
## second-row unit standing a step off its ring is invisible (see _wait_near).
func _enter_soa_wait_hold(scan_timer: float, goal: Vector3,
		mode: int = UnitManager.HOLD_WAIT) -> void:
	var i: int = _idx
	if i < 0 or _burn_time > 0.0 or _knockback_remaining != Vector3.ZERO \
			or _has_pending_buff_work():
		return
	if mode == UnitManager.HOLD_WAIT_WALK \
			and (vehicle_separation > 0.0 or flies or terrain_data == null
				or nav_grid == null):
		return   # kernel walking is for ground foot units with terrain + nav
	var t: Unit = attack_target
	if t == null or not is_instance_valid(t):
		return
	var ti: int = t._idx
	if ti < 0:
		return
	_soa_target[i] = ti
	_soa_tgen[i] = _mgr_slot_gen[ti]
	_soa_hold[i] = 1.0   # plain held-marker: a waiter runs no attack cooldown
	_soa_mode[i] = mode
	_soa_scan[i] = scan_timer
	_soa_goal[i] = goal
	_soa_kb[i] = knockback_accum


## Path-hold entry (C2.4): the kernel walks this unit toward `wp` (the current
## path waypoint) and drops it back for the waypoint switch, the stumble roll
## on steep downhill, or — chase modes — when the target needs a reaction
## (arrival in range, drift past the re-plan threshold, death/SIT/conversion).
## `goal` is the TARGET's position at plan time (chase drift check); the plain
## walk (HOLD_MOVE) passes no target. Same pending-work gates as the stand
## entry; additionally ground foot units only (vehicles/flyers keep their own
## movement code) and never without terrain (bare tests).
func _enter_soa_path_hold(mode: int, wp: Vector3, goal: Vector3 = Vector3.ZERO,
		scan_timer: float = -1.0) -> void:
	var i: int = _idx
	if i < 0 or _burn_time > 0.0 or _knockback_remaining != Vector3.ZERO \
			or _has_pending_buff_work():
		return
	if vehicle_separation > 0.0 or flies or terrain_data == null:
		return
	if mode != UnitManager.HOLD_MOVE:
		var t: Unit = attack_target
		if t == null or not is_instance_valid(t):
			return
		var ti: int = t._idx
		if ti < 0:
			return
		_soa_target[i] = ti
		_soa_tgen[i] = _mgr_slot_gen[ti]
	_soa_hold[i] = 1.0   # held-marker; path modes carry no cooldown
	_soa_mode[i] = mode
	_soa_scan[i] = scan_timer
	_soa_wp[i] = wp
	_soa_goal[i] = goal
	_soa_kb[i] = knockback_accum   # kernel-side decay while held


## Direct-pursuit hold entry (C2.4b, see _tick_attack): the kernel steps
## straight at the target's slot position (target + `offset`, parked in
## soa_goal) with the slope brake and the flat-map walkability check of
## _step_toward; drops on arrival in melee range or when the target flees
## past COMBAT_DIRECT_RANGE (back to the A* leg).
func _enter_soa_direct_hold(offset: Vector3) -> void:
	var i: int = _idx
	if i < 0 or _burn_time > 0.0 or _knockback_remaining != Vector3.ZERO \
			or _has_pending_buff_work():
		return
	if vehicle_separation > 0.0 or flies or terrain_data == null:
		return
	var t: Unit = attack_target
	if t == null or not is_instance_valid(t):
		return
	var ti: int = t._idx
	if ti < 0:
		return
	_soa_target[i] = ti
	_soa_tgen[i] = _mgr_slot_gen[ti]
	_soa_hold[i] = 1.0   # held-marker (no cooldown while pursuing)
	_soa_mode[i] = UnitManager.HOLD_CHASE_DIRECT
	_soa_scan[i] = -1.0
	_soa_goal[i] = Vector3(offset.x, 0.0, offset.z)
	_soa_kb[i] = knockback_accum


## Channel-stand hold entry (C2.5, see Preacher._tick_convert): nothing
## happens between the scheduled scan and the next chant — the kernel counts
## min(scan, chant) and both timers are reconstructed from the elapsed held
## time on drop (entry value parked in goal.x; the chant via _on_hold_elapsed).
func _enter_soa_cast_hold(span: float) -> void:
	var i: int = _idx
	if i < 0 or span <= 0.0 or _burn_time > 0.0 \
			or _knockback_remaining != Vector3.ZERO or _has_pending_buff_work():
		return
	_soa_hold[i] = span
	_soa_mode[i] = UnitManager.HOLD_CAST
	_soa_scan[i] = -1.0
	_soa_goal[i] = Vector3(span, 0.0, 0.0)
	_soa_kb[i] = knockback_accum


## Hook for held time that passed outside the object tick (kernel drop /
## event clear of a HOLD_CAST): subclasses with own stand timers apply the
## elapsed seconds here (the preacher's chant timer).
func _on_hold_elapsed(_elapsed: float) -> void:
	pass


## Panic-hold entry (see _tick_panic): holds until the next redirect or the
## panic end, whichever comes first — both object timers are reconstructed
## from the elapsed held time on drop (entry value parked in goal.x).
func _enter_soa_panic_hold() -> void:
	var i: int = _idx
	if i < 0 or _burn_time > 0.0 or _knockback_remaining != Vector3.ZERO \
			or _has_pending_buff_work():
		return
	if vehicle_separation > 0.0 or flies or terrain_data == null:
		return
	var span: float = minf(_panic_time, _panic_redirect)
	if span <= 0.0:
		return
	_soa_hold[i] = span
	_soa_mode[i] = UnitManager.HOLD_PANIC
	_soa_scan[i] = -1.0
	_soa_wp[i] = _path[_path_index]
	_soa_goal[i] = Vector3(span, 0.0, 0.0)
	_soa_kb[i] = knockback_accum   # kernel-side decay while held


## Drops this unit out of the hold kernel (no-op when not held), writing the
## kernel-side timers back into the object fields (stand modes own the attack
## cooldown while held; path modes never touch it). MUST run on every event
## that gives a held unit per-tick object work again while its state stays
## unchanged (displace/knockback, ignite/scorch, target switch, a replaced
## path); state changes clear via _set_state.
func _clear_soa_hold() -> void:
	var i: int = _idx
	if i < 0 or _soa_hold.size() <= i or _soa_hold[i] < 0.0:
		return
	var mode: int = _soa_mode[i]
	if mode <= UnitManager.HOLD_FIRE:
		_attack_cooldown = _soa_hold[i]
	elif mode == UnitManager.HOLD_CORPSE:
		_corpse_timer = CORPSE_DURATION - _soa_hold[i]
	elif mode == UnitManager.HOLD_PANIC:
		var elapsed: float = _soa_goal[i].x - _soa_hold[i]
		_panic_time -= elapsed
		_panic_redirect -= elapsed
	elif mode == UnitManager.HOLD_CAST:
		var celapsed: float = _soa_goal[i].x - _soa_hold[i]
		_target_search_timer -= celapsed
		_on_hold_elapsed(celapsed)
	elif mode == UnitManager.HOLD_IDLE:
		_settle_idle_hold(_soa_goal[i].x - _soa_hold[i])
	_soa_hold[i] = -1.0
	if _soa_scan[i] >= 0.0:
		_target_search_timer = _soa_scan[i]
		_soa_scan[i] = -1.0
	knockback_accum = _soa_kb[i]   # kernel-decayed while held

## Render slot bookkeeping, managed by the UnitRenderer.
var _render_index: int = -1
var _render_kind: StringName = &"unit"
var _render_pos: Vector3 = Vector3.INF
var _render_frame: int = -1
## sprite_scale(), read ONCE in UnitRenderer.register_unit (per-instance custom data).
var _render_scale: float = 1.0
## Idle-animation pacing, both filled ONCE in UnitRenderer.register_unit. These
## are DERIVED CONSTANTS, not a schedule: when the animation actually runs is a
## pure function of them plus the elapsed time (UnitRenderer.idle_frame), so
## there is deliberately nothing here to reset on a state change or a recycled
## render slot.
var _idle_interval_ms: int = 0
var _idle_seed: int = 0
## True once the renderer collapsed this unit's blob shadow (corpses).
var _blob_hidden: bool = false
## Belly instead of back for the horizontal poses (dead/airborne): the renderer
## rolls the sprite the other way (UnitRenderer.lie_roll), which also puts the
## head on the other side — a pure rotation cannot flip one without the other.
## Rolled ONCE per unit (member initialisers run per instance), NOT per fall:
## re-rolling on the THROWN -> DEAD transition would visibly flip the body over
## mid-flight, and it keeps a flyer and its corpse lying the same way.
var lies_face_down: bool = randf() < LIE_FACE_DOWN_CHANCE

var _path: PackedVector3Array = PackedVector3Array()
var _path_index: int = 0
## Lava avoidance (user spec 2026-12-07): NavGrid.hazard_version the route was
## last checked against, and how many waypoints must still be reached before
## another lava re-plan may run (cost cap when there is no way around).
var _hazard_seen: int = -1
var _hazard_replan_wait: int = 0
## Queued move target awaiting path computation (INF = none).
var _pending_target: Vector3 = Vector3.INF
var _path_queued: bool = false
## Monotonic id of the LATEST submitted async path request (phase 8.1). A new
## order bumps it; a worker result whose id no longer matches is stale and
## discarded — no throughput limit needed, so the phase-8 restack bug (units
## "ignore orders") is structurally impossible.
var _path_request_id: int = 0

# --- Combat state (phase 5b) --------------------------------------------------
## Enemy this unit is meleeing (null = none). Typed, but every read is guarded
## with is_instance_valid — the target may be freed by another attacker.
var attack_target: Unit = null
## True while attack_target came from an EXPLICIT player/AI order (order_attack)
## rather than an auto-acquired scan. Ranged units (firewarrior, catapult) keep
## firing at an ordered target and do NOT auto-switch to nearby enemies while it
## stays valid — only melee self-defence still pulls them off. Cleared on
## _end_attack (any auto re-target goes through it) and on auto _begin_attack.
var _target_ordered: bool = false
## Enemy BUILDING this unit assaults (phase 7g; untyped: may be freed when it
## collapses). Lowest-priority target: only pursued when no enemy unit is near.
## The siege engine (7f) reuses this field with its own bombardment logic.
var attack_building = null
## While set (untyped: may be freed), this unit is a melee raider INSIDE this
## building demolishing it (State.RAID, removed from the world like a trainee).
var raiding_building = null
## Share of Balance.RAID_DPS_PER_RAIDER this unit demolishes with from the inside. 1 in
## every ordinary match; mission I.1 raises it for the lone werewolf (2026-12-22).
var raid_damage_mult: float = 1.0
## Tower or hut this unit is walking to or stationed in (untyped: may be freed).
var garrison_target = null
## True only after admission. Tower crew stay visible and registered on the
## platform, hut crew leave the world. Neither accepts orders until released.
var garrison_housed: bool = false
## Maintained by UnitManager.register/unregister: false while the unit lives
## INSIDE a building (trainee, forester/workshop worker, raider, hut crew).
## Stale attack_target references onto such a unit must drop it (it would be
## struck invisibly at its old spot and could be yanked out of the building's
## bookkeeping without ever being re-registered — the "vanished trainee" bug).
var in_world: bool = true
## True while this unit stands at the tower entrance waiting to be admitted. The
## tower admits it on ITS tick (not here) so the units list is not mutated
## mid-iteration (same rationale as the training queue).
var garrison_reached: bool = false
## True while this brave walks to a hut on a MANUAL man order (player
## right-click): the hut then pins its crew size on admission (manual
## override). Cleared on admission, release, or when the approach is abandoned.
var man_hut_manual: bool = false
## Enemy-building scan support (phase 7g); injected by UnitManager.spawn_unit()
## via set() for every unit (the siege engine used it first, 7f).
var building_manager: BuildingManager = null
## The 1-vs-N combat group this unit is bound to (CombatGroup, untyped for
## freed-safety) — as its defender, one of its attackers, or a waiter in the
## second row. At most ONE group per unit (phase 8.2 invariant: no 2v2).
var combat_group = null
## Compat view: units currently meleeing THIS unit (the own group's attacker
## list while this unit is the defender). Read-only.
var melee_attackers: Array:
	get:
		if combat_group != null and combat_group.defender == self:
			return combat_group.attackers
		var empty: Array = []
		return empty
## True while this unit stands in the second row of its group (drives the idle
## animation instead of walking in place).
var _combat_waiting: bool = false
## Recently-unreachable combat targets: instance id -> ignore-until ticks-msec
## (Bergpass fix: scans skip these instead of re-running failing A*).
var _unreach_targets: Dictionary = {}
## Last unit that damaged this one (kill attribution).
var last_attacker: Unit = null
## Source of the current counterattack, retained through a knockdown or panic.
## For a vehicle we choose a live crew member again when we get back up.
var _retaliation_source: Unit = null
## Kill statistics (2026-11-23): the tribe that harmed this unit last and whether
## a golem did it — plain values, because the harmer may be gone by the time the
## unit dies (burn, fall, drowning after the blow). -1 = nobody yet. Read by
## TribeStats.record_death.
var last_harm_tribe: int = -1

## Measuring hook for tests/balance_lab.gd (2026-12-12, friendly-fire count):
## when valid it is called as probe(victim, amount, source) at every
## take_damage (source may be null: burn, fall, lava) and with amount 0 at every
## ignite/scorch (marks who set the fire). Never set in the game.
static var damage_probe: Callable = Callable()
var last_harm_by_golem: bool = false
var _attack_cooldown: float = 0.0
var _target_search_timer: float = 0.0
## True on ticks where the unit is in range and striking (vs. still approaching);
## drives the attack-vs-walk animation in _anim_base().
var _in_melee: bool = false
## Animation base of the current strike (punch/kick/shove — set per rolled
## attack kind in _do_strike; the firewarrior sets "throw" while firing).
var attack_anim: StringName = &"punch"
## Target this attacker rolled "keep fighting although it sits" for (untyped:
## may be freed) — the 5% roll happens once per sitting spell, not per tick.
var _sit_decision_target = null
## Reverse conversion claim (C2.5): the last enemy preacher that took this
## unit as its approach focus (untyped: may be freed). Written by
## Preacher._set_convert_target, validated back against the preacher at read
## time (_claimed_by_peer) — never cleared, stale values simply fail the check.
var _convert_claim = null
## Cached A* goal while approaching a target (replanned when it drifts).
var _combat_goal: Vector3 = Vector3.INF
## No combat path planning before this tick (set after a failed A*).
var _combat_path_fail_until_ms: int = 0
## _approach: the straight line to the point was blocked, the unit walks its path
## around (2026-12-12).
var _approach_detour: bool = false
## Corpse decay: seconds since death; corpse_expired fires once at the end.
var _corpse_timer: float = 0.0
var _corpse_done: bool = false
## Died in water (phase 10a): swaps the corpse pose to "drown" and the decay
## timings to the much shorter DROWN_* curve. Deliberately a flag on DEAD rather
## than a State of its own — every "is this unit gone?" check in the codebase
## already tests State.DEAD, and drowning wants exactly those semantics.
var _drowning: bool = false
## Swims instead of drowning (the lamia, user spec 2026-12-12; set_can_swim): water
## does not kill, she floats at the surface, plans on the swim grid and takes the
## straight line across the water.
var _can_swim: bool = false
## How much lower the sprite is drawn while she swims (metres, 0 on land). Kept
## by _snap_to_ground so the renderer reads one field instead of asking the terrain.
var _swim_drop: float = 0.0
## Flies over cliffs (the harpy, user spec 2026-12-12; set_can_fly): a route whose
## straight line crosses a cliff is flown instead of walked (_plan_flight).
var _can_fly: bool = false
var _flight_lift: float = Balance.HARPY_FLIGHT_LIFT
## The running flight: start point, unit direction and length of the straight line
## (_flight_len > 0 = in flight) and its height profile — the upper hull of the
## terrain along the line as (distance, height) points.
var _flight_from: Vector3 = Vector3.ZERO
var _flight_dir: Vector2 = Vector2.ZERO
var _flight_len: float = 0.0
var _flight_hull: PackedVector2Array = PackedVector2Array()
## A flight that ended in mid-air (stop, panic, a re-plan that cannot be flown):
## the next tick lets her fall from there (Shaman._tick_state).
var _flight_drop: bool = false
## Last "walk, not fly" verdict (goal cell, game ms): a chase re-plans every tick and
## must not run the comparison A* each time.
var _flight_no_cell: Vector2i = Vector2i(-1, -1)
## A cliff route (user spec 2026-12-12, second pass): straight waypoints, and per
## waypoint whether the leg ending there is flown (1) or walked (0). She walks to the
## cliff, flies over it and walks on. Valid only while _path is still _fly_route.
var _path_fly: PackedByteArray = PackedByteArray()
var _fly_route: PackedVector3Array = PackedVector3Array()
var _flight_no_ms: int = -100000
## Went over the world rim (phase 10j). Cut exactly like `_drowning`: a flag on
## DEAD rather than a State of its own, because every "is this unit gone?" check in
## the codebase already tests State.DEAD, and a body falling through space wants
## precisely those semantics. The unit dies AT THE RIM — see fall_into_void() for
## why — and the corpse keeps travelling until _tick_dead removes it.
var _falling_into_void: bool = false
## Ballistic velocity of that fall, carried over from the throw/roll that took the
## unit out. Integrated in _tick_dead, so the body sails on instead of dropping
## straight down.
var _void_velocity: Vector3 = Vector3.ZERO
## Y at which the fall started; the removal depth is measured from here (not from
## sea level, so a body flung off a mountain is not deleted early).
var _void_start_y: float = 0.0
## Where the drowning body is dragged to while it flails: the nearest spot with
## real depth. Without it a unit that rolled in stops right on the waterline and
## visibly sinks into the beach.
var _drown_target: Vector3 = Vector3.ZERO

# --- Knockback state (fireball, phase 5c) ---------------------------------------
## Hit-density accumulator: +1 per fireball hit, decays over time; scales the
## shove distance of follow-up hits (salvos throw harder).
var knockback_accum: float = 0.0
## Pending displacement, played out at KNOCKBACK_SPEED in _tick_knockback.
var _knockback_remaining: Vector3 = Vector3.ZERO
## Took its lethal hit while flying or tumbling (phase 10c): the death is
## deferred to the landing, but the unit is out of the simulation already —
## no orders, no fight, no target slot, just the ragdoll. See _enter_ragdoll.
var doomed: bool = false
## Taken off the map by a mission's story (MissionDirector.take_out), so no orphan.
var held_by_mission: bool = false
## Campaign missions (I.5, 2026-12-24): what would kill this unit brings it to its knees
## instead. From then on it is `at_mercy`: nobody attacks or hurts it, and the mission's
## script says what becomes of it (kneel, rise_from_mercy, strike_down).
var spare_life: bool = false
var at_mercy: bool = false
## Der Todesschrei aus der Luft ist gefallen. Eigenes Feld, weil KEINE der
## beiden Aufrufstellen von sich aus einmalig ist: der doomed-Riegel sitzt INNEN
## in _enter_ragdoll (der Schrei davor), und der Deckpassagier wird bewusst nie
## zum Ragdoll. Die Drosselung in play_sfx zaehlt global pro Soundnamen und
## begrenzt eine einzelne Einheit deshalb nicht (Nutzerreport 2026-09-02:
## nachfolgende Feuerbaelle liessen den Schrei erneut erklingen).
var _air_death_cried: bool = false
## Laeuft, waehrend _land_from_throw den STURZSCHADEN anwendet. Der Koerper ist
## da schon auf dem Boden (der Zustand bleibt bis start_roll formal THROWN), ein
## Tod hier ist also ein AUFPRALL-Tod: normaler Todes-Sound am Ende des Rollens,
## nie der Luftschrei (Nutzerreport 2026-09-02 — der Aufprall schrie, als waere
## die Einheit in der Luft erschossen worden).
var _landing_impact: bool = false

# --- Conversion state (preacher, phase 5c) ---------------------------------------
## Enemy preacher currently pacifying this unit (untyped: may be freed).
var converting_preacher = null
var conversion_progress: float = 0.0
var conversion_time: float = 0.0
## Channel range the pacifying preacher converts at — a tower/deck preacher
## reaches further than the ground CONVERT_RANGE (set in begin_conversion).
var conversion_reach: float = 0.0
## True while THIS unit is a stationed preacher (tower crew / airship deck)
## channeling a conversion — the station tick drives it, there is no CAST
## state. Only honoured while the preacher is GARRISON/CREW (_tick_sit).
var station_channeling: bool = false

# --- Siege crew state (phase 7f) ---------------------------------------------------
## The siege engine this unit is manning (untyped: may be freed). Membership
## survives self-defence fights (the engine's leash rule drops runaways);
## explicit move orders and conversions leave the crew.
var siege_engine = null
## True once this crew member reached its engine at least once. Fresh recruits
## walking over from afar are never leash-pruned; boarded members are.
var siege_boarded: bool = false
## True while a crew member is walking (to board or to keep its slot) — drives
## the walk animation without needing an A* path (crew glide in lockstep).
var _crew_walking: bool = false
## Excluded from the soft-separation push (siege engines: a vehicle is not
## shoved aside by pedestrians). A FIELD like idle_aggro — hot path.
var push_immune: bool = false
## > 0 for VEHICLES (siege engine): the separation keeps this distance to
## OTHER vehicles — sized so two devices incl. their side/rank crew slots
## never overlap (phase 8.2). Pedestrians keep the normal tiny radius.
var vehicle_separation: float = 0.0
## Separation LAYER: flying vehicles (airship) only separate against other
## flyers, never against ground units/vehicles they pass over (and their Y is
## left to their own altitude logic, not snapped to the terrain).
var flies: bool = false
## Per-unit multiplier on the separation push speed — airships shove clear of
## each other far faster than ground units drift apart.
var separation_speed_mult: float = 1.0
## Counted in Tribe.population() (false for devices like the siege engine).
var counts_population: bool = true

# --- Roll state (phase 5d) ---------------------------------------------------------
var roll_dir: Vector3 = Vector3.ZERO
var _roll_time: float = 0.0
var _roll_min_time: float = 0.0
var _roll_damage_frac: float = 0.0
## Momentum of a throw-landing roll (0 = plain constant-speed roll).
var _roll_init_speed: float = 0.0
## The running roll is a MOMENTUM roll (started with initial_speed > 0): it
## slides out instead of tumbling on at ROLL_SPEED (see _roll_floor_speed).
var _roll_momentum: bool = false
## State to resume when a harmless downhill STUMBLE ends (-1 = combat roll:
## orders were cleared, the unit gets up idle). Workers continue their task,
## movers continue their route (phase 8.2 — stumbling used to wipe orders).
var _stumble_resume: int = -1
## Trapped-roll progress probe (see ROLL_PROBE_* constants).
var _roll_probe_pos: Vector3 = Vector3.ZERO
var _roll_probe_timer: float = 0.0

# --- Throw / panic state (phase 6) ----------------------------------------------------
var _throw_velocity: Vector3 = Vector3.ZERO
var _throw_fall_damage: int = 0
## Roll duration applied on landing. Only a cliff fall sets a longer value
## (drop-scaled); tornado/fireball landings keep the default mini roll.
var _throw_roll_duration: float = MINI_ROLL_DURATION
## Continuous airborne time; past THROWN_MAX_DURATION the unit dies and
## drops out of the sky as a corpse (phase 8.2 safety net).
var _throw_time: float = 0.0
## While set (untyped: may be freed), an external carrier (the tornado)
## controls this thrown unit's position; _tick_thrown idles until the carrier
## releases it via fling_from_carry.
var throw_carrier = null
## Position the panicked unit flees from (the swarm).
var panic_source: Vector3 = Vector3.ZERO
var _panic_time: float = 0.0
var _panic_redirect: float = 0.0

# --- Regeneration state (phase 5d) ----------------------------------------------------
## Seconds since the last combat involvement; regen starts past REGEN_DELAY.
var _no_combat_timer: float = 0.0
var _regen_frac: float = 0.0
## Active status-effect bits + frame stamp, managed by the StatusFxRenderer
## (panic / burning / crit-damage loop sounds + icons).
var _status_fx_mask: int = 0
var _status_fx_seen: int = 0
## Cached Events bus (combat_hit emissions), resolved once when in-tree.
var _events_node: Node = null
var _events_checked: bool = false
## Cached AudioManager (positional one-shot sounds), resolved once when in-tree.
var _audio_node: Node = null
var _audio_checked: bool = false


## Silhouette key for PlaceholderSprites; overridden by subclasses.
func unit_kind() -> StringName:
	return &"unit"


## Sound key played on death (AudioManager._on_unit_died). Subclasses override:
## the shaman has her own cry, vehicles have burn/burst variants, the airship
## its own crash. Empty = silent. A death in water always replaces the cry with
## the splash — the body hits the sea, the "water_sink" gurgle follows a beat
## later when it goes under (see _tick_dead).
func death_sfx_key() -> StringName:
	if _falling_into_void:
		# Dies unheard, far off screen (user decision). Silence is free:
		# AudioManager._on_unit_died already returns on an empty key. Shaman
		# overrides this unconditionally, so HER cry survives.
		return &""
	return &"water_splash" if _drowning else &"unit_death"


## Sound key of a touchdown the unit walks away from (user request). A ragdoll
## (doomed) and a body already at 0 HP stay silent — for those the death cry at
## the end of the tumble carries the landing. Later ROLL damage explicitly does
## not count here: this is the landing itself, not how it ends. Empty = silent,
## same convention as death_sfx_key().
func land_sfx_key() -> StringName:
	return &"" if doomed or health <= 0 else &"unit_land"


## Sound key of the cry for a lethal hit IN THE AIR (see _cry_air_death). The
## shaman overrides it with her own scream (user request 2026-09-06) — the
## most important unit in the game must not die sounding like a brave. Empty =
## silent, same convention as death_sfx_key().
func air_death_sfx_key() -> StringName:
	return &"unit_air_death"


## True for units that seek out enemies on their own while idle (Warrior/
## Firewarrior/Preacher). Braves are false: they only retaliate when hit.
func _is_combatant() -> bool:
	return false


## True for ranged units (firewarrior): any number may fire at one target, so
## the 3-attacker melee cap and its target redistribution do not apply to them.
func _is_ranged() -> bool:
	return false


## False for units that can never be attacked directly (the siege engine:
## attackers hit its crew instead), that are currently a protected reserve
## (tower crew, phase 7h — safe from fireballs/melee/conversion until ejected),
## that left the live world into a building (in_world = false) or that are
## already dead in the air and only playing out their ragdoll (phase 10c).
## Filtered in every enemy scan/order.
func is_targetable() -> bool:
	return in_world and not garrison_housed and not doomed and not at_mercy


## Area attacks can find the visible crew even though they are not targetable.
## The tower calls leave_garrison() before applying the ejecting hit.
func is_tower_crew() -> bool:
	return garrison_housed and garrison_target is Watchtower


## Drawn via the central sprite MultiMesh (UnitRenderer). The siege engine
## returns false and builds its own 3D model instead.
func renders_as_sprite() -> bool:
	return true


## Whether this unit may man a GROUND vehicle (everyone except the shaman and
## the vehicles themselves, phase 7f). The airship asks via its own
## accepts_crew_unit override instead (it also takes the shaman).
func can_crew_siege() -> bool:
	return unit_kind() != &"shaman" and unit_kind() != &"siege"


## True while boarded on ANY vehicle (ground siege/ram side slots or airship
## deck): the member is glued to its slot by _tick_crew and must be left alone by
## soft separation — otherwise it gets shoved off-slot and its Y snaps to terrain
## for a frame (flicker/vanish on slopes, plus an idle<->walk toggle, user bug).
func is_crew_seated() -> bool:
	return siege_boarded and siege_engine != null and is_instance_valid(siege_engine)


## True while riding a deck vehicle (airship) at altitude: boarded on a
## vehicle whose crew rides ON it instead of walking beside it.
func rides_airborne() -> bool:
	return is_crew_seated() and siege_engine.crew_rides_on_deck()


## True while the unit is locked into an action that ONLY death or a tornado
## may break — the shaman's spell wind-up (phase 10c, user spec). Damage still
## lands normally; what is blocked are the interrupts: shoves, knock-overs,
## throws and lifts. The tornado passes `force` to get through anyway.
func cast_locked() -> bool:
	return false


## In the air right now: thrown/whirled through the sky or riding an airship
## deck. Melee can never engage such targets, preachers cannot convert them,
## and firewarrior fireballs deal double damage against them.
func is_airborne() -> bool:
	return state == State.THROWN or rides_airborne() or _flight_len > 0.0


## Scale of the selection ring (SelectionRingRenderer). The siege engine uses
## a big ring that visually encloses the vehicle AND its crew.
func selection_ring_scale() -> float:
	return 1.0


## Per-axis ring scale (x = width across facing, z = length along facing). The
## default is the uniform selection_ring_scale() (a circle); the airship
## overrides this with an elongated pair to frame its rectangular deck.
func selection_ring_extents() -> Vector2:
	var s: float = selection_ring_scale()
	return Vector2(s, s)


## When true the selection ring is rotated to the unit's facing (needed for a
## non-circular ring to line up with the hull); circular rings ignore it.
func selection_ring_oriented() -> bool:
	return false


## World-space clickable size (width x height, metres) for the screen-space
## pick rect (SelectionManager). ZERO means "the default billboard sprite
## size"; vehicles override this with their hull dimensions so their whole
## 3D model is clickable.
func pick_size_m() -> Vector2:
	return Vector2.ZERO


## Which sprite set the UnitRenderer draws this unit with (read once on
## registration). Normally the unit kind; the shaman of a skirmish tribe has her
## own look (phase 10n, Shaman.sprite_kind). `owner` is the unit's tribe where the
## caller knows it before Tribe.add_unit has set `tribe`. Pure presentation.
func sprite_kind(_owner: Tribe = null) -> StringName:
	return unit_kind()


## Drawing size of the billboard sprite relative to the 0.96 x 1.44 m cell
## (UnitRenderer). Scales the sprite, its blob shadow, the sprite pick rect, the
## icons over the head, flames, hopping and the launch heights of thrown shots;
## pure presentation, no effect on reach or collision. All foot units share
## Balance.UNIT_SPRITE_SCALE (body height UNIT_HEIGHT, user spec 2026-12-12).
func sprite_scale() -> float:
	return Balance.UNIT_SPRITE_SCALE


## sprite_scale() as the renderer reads it on registration — inside spawn_unit, BEFORE Tribe.add_unit
## sets `tribe`, so the owner is passed in (like sprite_kind). The shaman's size depends on her kind.
func render_scale_for(_owner: Tribe = null) -> float:
	return sprite_scale()


## Drawn body height in metres (feet to head of the standing figure).
func figure_height() -> float:
	return sprite_scale() * Balance.UNIT_FIGURE_HEIGHT_AT_SCALE_1


## Optional world-space points whose screen projection bounds the pick rect —
## used for a rotated/elongated hull (airship deck) so clicks on the deck
## CORNERS register regardless of the ship's heading. Empty = use pick_size_m().
func pick_world_points() -> PackedVector3Array:
	return PackedVector3Array()


## Blinks a short-lived red ring at this unit's feet (2x on/off) — feedback
## when it becomes the target of an attack order. Spawns its own mesh because
## the selection rings are drawn centrally (MultiMesh, selected units only);
## as a child it follows the moving target, and the ring-local tween dies with
## the unit if the target is freed mid-flash.
func flash_target_ring(color: Color = Color(0.9, 0.2, 0.15)) -> void:
	if not is_inside_tree():
		return
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.26 * selection_ring_scale()
	torus.outer_radius = 0.34 * selection_ring_scale()
	ring.mesh = torus
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.position.y = 0.1
	add_child(ring)
	var tween: Tween = ring.create_tween()
	for i in range(2):
		tween.tween_callback(func() -> void: ring.visible = true)
		tween.tween_interval(0.16)
		tween.tween_callback(func() -> void: ring.visible = false)
		tween.tween_interval(0.12)
	tween.tween_callback(ring.queue_free)


## Radius at which an idle/marching combatant engages enemies on its own (and
## re-targets). Melee units use AGGRO_RADIUS; ranged units (firewarrior) see
## farther so they react to threats near their fire range — including an enemy
## shooting a neighbour — instead of only enemies right on top of them.
func aggro_radius() -> float:
	if at_mercy:
		return 0.0
	return minf(AGGRO_RADIUS, tribe.aggro_cap) if tribe != null else AGGRO_RADIUS


## Melee damage multiplier (Warrior returns 3.0; everyone else brawls at 1.0).
func melee_strength() -> float:
	return 1.0


## Probability that a strike is a shove (low-damage, can trigger a downhill roll
## in phase 5d). The warrior overrides this to shove rarely.
func _shove_chance() -> float:
	return SHOVE_CHANCE


## Probability that a strike is a kick (see _roll_attack_kind). Per-unit
## override point, same pattern as _shove_chance(); the remainder is a punch.
func _kick_chance() -> float:
	return KICK_CHANCE


## Mean seconds between two runs of this unit's idle animation; in between it
## holds its stand frame (UnitRenderer.idle_frame). Per-kind override point, same
## pattern as _shove_chance(). Read ONCE per unit, in UnitRenderer.register_unit —
## never per frame. Zero restores the old continuous loop.
func _idle_anim_interval() -> float:
	return IDLE_ANIM_INTERVAL


## Hook called when combat overrides the current activity — Brave uses it to
## release its worker claims before it starts fighting.
func _on_combat_interrupt() -> void:
	pass


# --- Core logic (testable without scene tree) ---------------------------------

func tick(delta: float) -> void:
	# Stationed tower crew (phase 7h) are fully driven by the tower (position,
	# facing, animation, fire/convert): they have no world tick of their own.
	if garrison_housed:
		_tick_buffs(delta)
		return
	# Corpses only decay (knockback/regen/burning already no-op when DEAD, and the
	# pose was locked in _die): skip the four dead-weight calls per corpse per
	# tick — a mass battle carries hundreds of them (phase 8 perf).
	if state == State.DEAD:
		_tick_dead(delta)
		return
	# Ragdoll (phase 10c): a body that already took its lethal hit in mid-air
	# only finishes its arc and tumble. Regeneration, burning and knockback
	# cannot change its fate, so they are skipped just like for a corpse.
	if doomed:
		_tick_state(delta)
		_apply_animation(false)
		return
	# Perf (2026-12-07): the early-out conditions of these helpers are checked
	# HERE — an idle crowd of 1500 paid five method calls per unit and tick for
	# nothing (~2.5 us each unit). Behaviour is unchanged: each helper does no
	# work when its guard is false.
	if knockback_accum > 0.0 or _knockback_remaining != Vector3.ZERO:
		_tick_knockback(delta)
	if _buff_timed != 0 or _sermon_preacher != null:
		_tick_buffs(delta)
	_tick_regen(delta)
	if _burn_time > 0.0:
		_tick_burning(delta)
	if _hypnosis_time > 0.0:
		_tick_hypnosis(delta)   # (10k)
	if not order_queue.is_empty() and state == State.IDLE and not _busy_with_task() \
			and can_take_orders():
		_run_next_queued_order()
	_tick_state(delta)
	_apply_animation(false)


## State dispatch; subclasses override this (NOT tick) so cross-state systems
## like knockback and regeneration keep running for them too.
func _tick_state(delta: float) -> void:
	match state:
		State.MOVE:
			_tick_move(delta)
		State.ATTACK:
			_tick_attack(delta)
		State.IDLE:
			_tick_idle(delta)
		State.SIT:
			_tick_sit(delta)
		State.ROLL:
			_tick_roll(delta)
		State.THROWN:
			_tick_thrown(delta)
		State.PANIC:
			_tick_panic(delta)
		State.DEAD:
			_tick_dead(delta)
		State.CREW:
			_tick_crew(delta)
		State.GARRISON:
			_tick_garrison(delta)
		State.HUNT:
			_tick_hunt(delta)
		_:
			pass


func _tick_move(delta: float) -> void:
	if _pending_target != Vector3.INF:
		return  # waiting for the path queue
	# Attack-move: combat units engage enemies they pass on the way. A plain
	# (passive) move marches through — fleeing a fight is possible; only the
	# flee rule (_maybe_retaliate) can pull the unit back in.
	if move_aggressive and _is_combatant() and _engage_on_sight(delta):
		return
	if _advance_path(delta):
		_on_path_finished()
		return
	# C2.4 walk hold: steady march along the planned path — the kernel steps
	# toward the current waypoint (aggressive movers keep their scan cadence
	# via the timer) and drops us back for the waypoint switch/stumble zone.
	if state == State.MOVE and _has_path():
		var scan_t: float = -1.0
		if move_aggressive and _is_combatant():
			scan_t = maxf(_target_search_timer, 0.0)
		_enter_soa_path_hold(UnitManager.HOLD_MOVE, _path[_path_index],
			Vector3.ZERO, scan_t)


## Distance at which a waypoint counts as reached. Ground units need pinpoint
## arrival; the airship overrides this to ~its separation radius so a ship
## whose target sits inside another ship's collision bubble still counts as
## arrived (and goes IDLE) instead of circling forever against it.
func arrive_eps() -> float:
	return ARRIVE_EPS


## Multiplier applied to the (tight) formation MEMBER/GROUP offsets in a move
## order (TribeCommands.order_move). Foot units stand in a tight pack (1.0);
## vehicles override this so several sent to one point get targets OUTSIDE each
## other's separation bubble instead of shoving each other around at the goal.
func formation_scale() -> float:
	return 1.0


## Walks one step along the current path (also used by Brave sub-states that
## are not State.MOVE). Returns true when the path is exhausted. Uphill slopes
## slow the step down; very steep DOWNHILL stretches can knock the unit into a
## roll (phase 5d).
func _advance_path(delta: float) -> bool:
	if _path_index >= _path.size():
		return true
	if nav_grid != null and nav_grid.hazard_version != _hazard_seen:
		_avoid_hazard_ahead()
		if _path_index >= _path.size():
			return true
	var target: Vector3 = _path[_path_index]
	var flat_pos: Vector2 = Vector2(position.x, position.z)
	var flat_target: Vector2 = Vector2(target.x, target.z)
	var to_target: Vector2 = flat_target - flat_pos
	if to_target.length_squared() > 0.000001:
		facing = Vector3(to_target.x, 0.0, to_target.y).normalized()
	var slope: float = _slope_ahead(to_target)
	# Crew walking over to board a vehicle must not stumble-roll on the way — the
	# tumble looks like an animation glitch beside an idle siege engine.
	var boarding: bool = siege_engine != null and is_instance_valid(siege_engine) \
		and not siege_boarded
	if not boarding and slope < -STEEP_ROLL_SLOPE \
			and randf() < STEEP_ROLL_CHANCE_PER_SEC * delta:
		# Harmless downhill stumble: orders survive (resumed after the tumble).
		start_roll(Vector3(to_target.x, 0.0, to_target.y), MINI_ROLL_DURATION, 0.0, true)
		return false
	var step_speed: float = _slope_speed(slope)
	if _flight_len > 0.0:
		step_speed *= _flight_pace(flat_pos)   # her speed along the climb, not over the map
	var next: Vector2 = flat_pos.move_toward(flat_target, step_speed * delta)
	position = Vector3(next.x, position.y, next.y)   # one set (hot path)
	_snap_to_ground()
	if next.distance_to(flat_target) <= arrive_eps():
		_path_index += 1
		if _hazard_replan_wait > 0:
			_hazard_replan_wait -= 1
		if _flight_len > 0.0:
			_end_flight()   # landed: past the cliff, or at the goal
			position = Vector3(flat_target.x, position.y, flat_target.y)   # on walkable ground
			_snap_to_ground()
		if _path_index < _path.size() and _on_flight_route() \
				and _path_fly[_path_index] == 1:
			_begin_flight_leg()   # at the foot or the edge of a cliff: take off
	return _path_index >= _path.size()


## Lava avoidance (user spec 2026-12-07): lava appeared or spread since the
## route was last checked. If it lies on the next Balance.LAVA_AVOID_LOOKAHEAD
## metres, the route is planned again — A* prices the lava cells
## (NavGrid.replace_hazard_cells), so the new route goes around where it can
## and only crosses when there is no other way. Runs at waypoint switches only
## (the SoA walk hold hands the unit back there), so walkers see new lava about
## one cell later; flyers ignore it.
func _avoid_hazard_ahead() -> void:
	if _hazard_replan_wait > 0:
		return   # _hazard_seen stays stale: looked at again at a later waypoint
	_hazard_seen = nav_grid.hazard_version
	if flies or _flight_len > 0.0 or not _hazard_on_route_ahead(Balance.LAVA_AVOID_LOOKAHEAD):
		return
	_hazard_replan_wait = Balance.LAVA_REPLAN_WAYPOINTS
	_plan_path_to(_path[_path.size() - 1], move_aggressive)


## Does the remaining route touch a lava cell within `max_dist` metres? Sampled
## every half metre along the waypoints; the cell the unit stands in does not
## count (standing in lava, the shortest way out is the right one anyway).
func _hazard_on_route_ahead(max_dist: float) -> bool:
	const STEP: float = 0.5
	var own: Vector2i = nav_grid.world_to_cell(position)
	var from: Vector2 = Vector2(position.x, position.z)
	var left: float = max_dist
	for i in range(_path_index, _path.size()):
		var to: Vector2 = Vector2(_path[i].x, _path[i].z)
		var seg: float = from.distance_to(to)
		var span: float = minf(seg, left)
		var n: int = maxi(1, ceili(span / STEP))
		for k in range(1, n + 1):
			var t: float = minf(float(k) * STEP, span) / maxf(seg, 0.0001)
			var p: Vector2 = from.lerp(to, t)
			var c: Vector2i = nav_grid.world_to_cell(Vector3(p.x, 0.0, p.y))
			if c != own and nav_grid.is_hazard_cell(c):
				return true
		left -= seg
		if left <= 0.0:
			break
		from = to
	return false


## Terrain slope (rise per metre) a short step ahead along move_dir; negative
## = downhill. 0 without terrain (tests) or when standing still.
func _slope_ahead(move_dir: Vector2) -> float:
	if terrain_data == null or move_dir.length_squared() < 0.000001 or _flight_len > 0.0:
		return 0.0
	var d: Vector2 = move_dir.normalized()
	var ahead: float = 0.6
	var h0: float = terrain_data.get_height(position.x, position.z)
	var h1: float = terrain_data.get_height(
		position.x + d.x * ahead, position.z + d.y * ahead)
	if _can_swim:
		# A swimmer moves on the water surface, not on the sea bed: no stumble
		# roll down the underwater slope, no climb out of it.
		h0 = maxf(h0, TerrainData.SEA_LEVEL)
		h1 = maxf(h1, TerrainData.SEA_LEVEL)
	return (h1 - h0) / ahead


## Effective speed for a given slope: full speed on flat/downhill, slowed
## (clamped) while climbing.
func _slope_speed(slope: float) -> float:
	if slope <= 0.0:
		return speed
	return speed * clampf(1.0 - slope * UPHILL_SLOWDOWN, MIN_SPEED_FACTOR, 1.0)


func _has_path() -> bool:
	return _path_index < _path.size()


func _clear_path() -> void:
	_path = PackedVector3Array()
	_path_index = 0
	_path_fly = PackedByteArray()
	if _flight_len > 0.0:
		_end_flight()
		_flight_drop = true


## Ground moved under the unit (TerrainMorph): it rests on the new height `h`.
## The sitting golem overrides this (it never sinks below its seat level).
func settle_on_ground(h: float) -> void:
	position.y = h
	if _can_swim:
		_snap_to_ground()


func _snap_to_ground() -> void:
	# One property get + one set (component writes cost a get/set roundtrip
	# each) — this is the hottest per-mover call.
	var p: Vector3 = position
	if terrain_data != null:
		# World-border invariant, INVERTED in phase 10j. Until then this clamped X/Z
		# back inside the map (user report 2026-08-04: the shaman ended up outside
		# the map on Plateau). The real defect was that TerrainData.get_height()
		# clamps its inputs and so reports the rim height forever outwards — there
		# was ground EVERYWHERE, and a unit outside simply stood on it. Now there is
		# none, and the verdict flips: whoever ends up out here falls into space.
		#
		# NOTE this is a wide net, not a complete one. The claim the old comment made
		# — "every movement writer funnels through here" — was false: the C2 kernels
		# in UnitManager write `position` directly (kernel march, separation, combat
		# push). Those are safe because they follow A* waypoints or check
		# is_cell_walkable, and the disc mask covers both. The real invariant is:
		# every position writer is either has_ground-checked HERE or
		# walkability-checked THERE.
		if not terrain_data.has_ground(p.x, p.z):
			fall_into_void()
			return
		p.y = terrain_data.get_height(p.x, p.z)
		if _flight_len > 0.0:
			p.y = maxf(p.y, _flight_height(p))
		elif _can_swim:
			p.y = _swim_surface(p)
		position = p
	# SoA double-write, inlined (hot path: every mover, every tick). Covers all
	# movement writers that end here (_advance_path, _step_toward, knockback,
	# roll, throw landing, crew glide).
	var i: int = _idx
	if i >= 0:
		_soa_pos[i] = p


func _on_path_finished() -> void:
	if waypoint_queue.is_empty():
		_finish_route()
		return
	if patrol:
		# Rotate the queue: the reached waypoint goes to the back.
		waypoint_queue.append(waypoint_queue.pop_front())
		_start_path_to(waypoint_queue[0])
	else:
		waypoint_queue.pop_front()
		if waypoint_queue.is_empty():
			_finish_route()
		else:
			_start_path_to(waypoint_queue[0])


## The waypoint route is exhausted: fire the queued follow-up order (Shift+
## right-click on a building/catapult after waypoints — enter/board only AFTER
## walking the route), otherwise just go idle.
func _finish_route() -> void:
	if route_end_action.is_valid():
		var act: Callable = route_end_action
		route_end_action = Callable()
		act.call()
		return
	_set_state(State.IDLE)


# --- Shift order queue (2026-11-26) ----------------------------------------------

## Issues `order` now if the unit is free, otherwise appends it to the queue: it is
## free when nothing waits in the queue, it is not marching a route, has no route
## follow-up armed and no work task running. Used by the Shift-variants of the
## context orders (tree, pile, harvest rectangle, building).
func queue_order(order: Callable) -> void:
	if not order_queue.is_empty() or state == State.MOVE or route_end_action.is_valid() \
			or _busy_with_task():
		order_queue.append(order)
		_wake_idle_hold()
		return
	_run_queued(order)


## A running work task that a Shift order must wait for (and that keeps the queue
## from firing while the state is IDLE): a hunt (2026-12-21); Brave (wood work) and
## GenesisGolem (felling, delivering) have more.
func _busy_with_task() -> bool:
	return state == State.HUNT


## Whether a Shift-move has to go into the queue rather than onto the waypoint
## route: something is queued already (order must be kept) or a work task runs.
## A plain march with an empty queue keeps the classic "append a waypoint".
func _defers_queued_move() -> bool:
	return not order_queue.is_empty() or _busy_with_task()


## Orders a unit gives ITSELF through the public entry points (a golem's air chase,
## the Genesis golem's walk to the next tree) are not player orders and must not
## empty the queue.
func _is_internal_order() -> bool:
	return false


## A fresh, unqueued order replaces the whole plan. No-op for the order a queued
## entry issues itself, for internal orders and for a task that ends on its own.
func clear_order_queue() -> void:
	if _running_queued_order or _keep_order_queue or _is_internal_order():
		return
	order_queue.clear()


func _run_next_queued_order() -> void:
	_run_queued(order_queue.pop_front())


func _run_queued(order: Callable) -> void:
	_running_queued_order = true
	if order.is_valid():
		order.call()
	_running_queued_order = false


# --- Orders --------------------------------------------------------------------

## While pacified by an enemy preacher (SIT) the unit accepts NO orders at all —
## it stays sitting until the preacher is attacked (priest duel), interrupted
## (fireball reset, out of range, death) or the conversion completes. Rolling,
## airborne (thrown) and panicking units are equally beyond control.
func can_take_orders() -> bool:
	return state != State.SIT and state != State.DEAD and state != State.ROLL \
		and state != State.THROWN and state != State.PANIC and state != State.RAID \
		and not garrison_housed


## An EXPLICIT order to a unit that is inside an enemy building (demolishing,
## State.RAID) first brings it back out: the building releases it at its
## perimeter — re-registered, idle — and the order then proceeds as for anyone
## else. Only the explicit entry points (order_move / order_attack /
## order_attack_building / Shaman.order_cast) call this; every automatic path
## keeps refusing RAID through can_take_orders, so nothing pulls a demolisher
## out on its own. Until 2026-09-05 the RAID check in can_take_orders swallowed
## the order silently — the shaman, selectable through her portrait while inside,
## could not be recalled from a building at all (user report).
## Returns false when the unit could not be freed (the order is then dropped).
func _leave_building_for_order() -> bool:
	if state != State.RAID:
		return true
	var b = raiding_building
	if b == null or not is_instance_valid(b):
		return false   # no building to step out of: nothing sane to do here
	b.release_raider(self)
	return state != State.RAID


## Move order. queue_up appends the target as an additional waypoint
## (Shift+right-click), otherwise the current route is replaced. `aggressive`
## selects attack-move (engage enemies on the way) vs. plain move (default —
## also the flee order: breaks off the current fight).
func order_move(target: Vector3, queue_up: bool = false, aggressive: bool = false) -> void:
	if queue_up and _defers_queued_move():
		# Shift behind queued orders or a running work task: this waypoint waits
		# its turn instead of breaking the work off (2026-11-26).
		order_queue.append(order_move.bind(target, false, aggressive))
		_wake_idle_hold()
		return
	if not _leave_building_for_order() or not can_take_orders():
		return
	leave_crew()   # an explicit move order pulls the unit off its siege engine
	garrison_target = null   # a move order abandons a pending garrison approach
	man_hut_manual = false
	_end_attack()
	_clear_building_target()   # a move order also breaks off a building assault
	move_aggressive = aggressive
	_flee_hits = 0
	if not queue_up:
		route_end_action = Callable()   # a fresh route cancels a queued follow-up
		clear_order_queue()
		waypoint_queue.clear()
		waypoint_queue.append(target)
		_start_path_to(target)
		return
	waypoint_queue.append(target)
	if state != State.MOVE:
		_start_path_to(waypoint_queue[0])


func _start_path_to(target: Vector3) -> void:
	# A replaced route invalidates a running walk hold (same-state order, e.g.
	# MOVE -> new MOVE: _set_state's clear does not fire) — without this the
	# kernel would keep walking the OLD waypoint until its next drop.
	_clear_soa_hold()
	if _can_fly and nav_grid != null:
		if _plan_flight(target, _flight_len > 0.0 or _flight_drop):
			_pending_target = Vector3.INF
			_set_state(State.MOVE)
			return
		if _flight_len > 0.0:
			_end_flight()
			_flight_drop = true
	if path_service != null and not _can_swim:
		# Defer to the manager's path queue (spread over frames). Swimmers plan
		# right here: the worker only knows the walking grid.
		_pending_target = target
		_clear_path()
		if not _path_queued:
			_path_queued = true
			path_service.request_path(self)
		_set_state(State.MOVE)
		return
	if not _plan_path_to(target, move_aggressive):
		# Unreachable: give up the whole route and stop — no periodic re-search.
		waypoint_queue.clear()
		_set_state(State.IDLE)
		return
	_set_state(State.MOVE)


## Called by the UnitManager when this unit's queued path request is due
## (synchronous path service, tests and worker-disabled fallback).
func _resolve_pending_path() -> void:
	_path_queued = false
	if _pending_target == Vector3.INF:
		return
	var target: Vector3 = _pending_target
	_pending_target = Vector3.INF
	if state != State.MOVE:
		return  # order was superseded while waiting
	if not _plan_path_to(target, move_aggressive):
		waypoint_queue.clear()
		_set_state(State.IDLE)


## Phase 8.1 (Stufe A): hands the pending target to the off-thread PathWorker as
## a POD request (grid cells + a fresh request id). Unlike _resolve_pending_path
## this does NOT clear _pending_target — the unit keeps waiting (and holds
## position, see _tick_move) until the async result lands in _apply_worker_path.
func _submit_path_request(worker: PathWorker) -> void:
	_path_queued = false
	if _pending_target == Vector3.INF or state != State.MOVE or nav_grid == null:
		return
	_path_request_id += 1
	if not move_aggressive and not nav_grid.same_island(position, _pending_target):
		# Another island: answer "unreachable" now instead of letting the worker
		# explore the whole home island for it (perf 2026-12-07).
		dbg_island_skips += 1
		_apply_worker_path(_path_request_id, PackedVector2Array())
		return
	var from_cell: Vector2i = nav_grid.world_to_cell(position)
	var target_cell: Vector2i = nav_grid.world_to_cell(_pending_target)
	# Attack-move waves accept a PARTIAL path (closest reachable point toward
	# the target) instead of idling at an unreachable wave target (phase 8.2).
	worker.submit_request(get_instance_id(), _path_request_id, from_cell,
		target_cell, move_aggressive)


## Applies a worker result (main thread). Discards stale/superseded results and
## does the world/Y conversion here (heights never cross the thread boundary):
## cell centres via NavGrid, and — reproducing NavGrid.find_path — the exact
## click point as the last point when the target cell was reached without a snap.
func _apply_worker_path(request_id: int, cells: PackedVector2Array) -> void:
	if request_id != _path_request_id:
		return  # a newer order was issued; this answer is stale — keep waiting
	if _pending_target == Vector3.INF:
		return  # already consumed (e.g. set_path cancelled it)
	# This IS the latest request: consume the pending target unconditionally, so
	# a later return to MOVE can never wait on an id that will never arrive.
	var target: Vector3 = _pending_target
	_pending_target = Vector3.INF
	if state != State.MOVE or nav_grid == null:
		return  # order superseded while waiting
	if cells.is_empty():
		# Unreachable target — give up the whole route (no periodic re-search).
		waypoint_queue.clear()
		_set_state(State.IDLE)
		return
	var path: PackedVector3Array = PackedVector3Array()
	for c in cells:
		path.append(nav_grid.cell_to_world(Vector2i(c)))
	if Vector2i(cells[cells.size() - 1]) == nav_grid.world_to_cell(target):
		path[path.size() - 1] = Vector3(
			target.x, nav_grid.terrain.get_height(target.x, target.z), target.z)
	# Like the synchronous planner: without the trim a repeated order sent a walking
	# unit back to the centre of its own cell first (user report 2026-12-24).
	_path = _trim_own_cell_waypoint(path)
	_path_index = 0


## Path-planning telemetry (phase 8 tooling), read/reset by the perf
## benchmarks — failing A* runs explore their whole walkable component, so
## the benchmarks watch these counters. Pure counters, no behaviour.
static var dbg_plan_calls: int = 0
static var dbg_plan_fails: int = 0
static var dbg_plan_us: int = 0
## Plans answered "unreachable" by the island labels without an A* (2026-12-07).
static var dbg_island_skips: int = 0


## Computes and stores a path without touching the state (Brave sub-states
## use this too). Returns false if the target is unreachable. `allow_partial`
## (attack-move routes) accepts a path to the closest REACHABLE point toward
## an unreachable target instead of failing (phase 8.2).
func _plan_path_to(target: Vector3, allow_partial: bool = false) -> bool:
	if _can_fly and nav_grid != null:
		if _plan_flight(target, _flight_len > 0.0 or _flight_drop):
			return true
		if _flight_len > 0.0:
			_end_flight()
			_flight_drop = true
	if _can_swim and nav_grid != null:
		return _plan_swim_path(target, allow_partial)
	var path: PackedVector3Array
	var t0: int = Time.get_ticks_usec()
	if nav_grid != null and not allow_partial and not nav_grid.same_island(position, target):
		# Another island (perf 2026-12-07): the A* would fail — after exploring
		# the whole home island. same_island snaps both ends like find_path does.
		dbg_plan_calls += 1
		dbg_plan_fails += 1
		dbg_island_skips += 1
		return false
	if nav_grid != null:
		path = nav_grid.find_path(position, target, allow_partial)
	else:
		path = PackedVector3Array([target])
	dbg_plan_calls += 1
	dbg_plan_us += Time.get_ticks_usec() - t0
	if path.is_empty():
		dbg_plan_fails += 1
		return false
	_path = _trim_own_cell_waypoint(path)
	_path_index = 0
	return true


## Drops the redundant leading waypoint that find_path/find_vehicle_path place at
## the unit's OWN cell centre. Moving off-centre inside that cell, heading to the
## centre first is a backward/sideways dart before the real next cell — harmless
## for a one-shot move, but a combat approach re-plans on every tick against a
## MOVING target, so the dart repeats each re-plan and the unit jitters in place
## instead of pursuing (fire-ram / firewarrior / preacher wobble). The dropped
## point is the cell the unit already stands in, so the next real waypoint is
## always a walkable neighbour — safe to skip.
func _trim_own_cell_waypoint(path: PackedVector3Array) -> PackedVector3Array:
	if nav_grid != null and path.size() >= 2 \
			and nav_grid.world_to_cell(path[0]) == nav_grid.world_to_cell(position):
		path.remove_at(0)
	return path


## Directly injects a path (used by tests and by order handling).
func set_path(path: PackedVector3Array) -> void:
	_clear_soa_hold()   # a replaced path invalidates a running walk hold
	_pending_target = Vector3.INF  # cancel any queued request
	if _flight_len > 0.0:
		_end_flight()
		_flight_drop = true
	_path_fly = PackedByteArray()
	_path = path
	_path_index = 0
	if _path.is_empty():
		_set_state(State.IDLE)
	else:
		_set_state(State.MOVE)


## Not-yet-walked part of the current path (for route visualisation).
func get_remaining_path() -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	if state != State.MOVE:
		return points
	for i in range(_path_index, _path.size()):
		points.append(_path[i])
	return points


# --- Combat (phase 5b) --------------------------------------------------------

## Applies damage. `attacker` (untyped: may be a freed instance) drives brave
## retaliation. Lethal damage runs the combat cleanup and marks the unit DEAD;
## the UnitManager deregisters it via the died signal. While ROLLing, death is
## DEFERRED: the unit only dies once the roll ends (plan 5d).
func take_damage(amount: int, attacker = null) -> void:
	if state == State.DEAD or at_mercy or is_tower_crew():
		return
	if spare_life and amount >= health:
		_beg_for_mercy()
		return
	_wake_idle_hold()   # settle the held regen clock before resetting it
	var health_before: int = health
	if damage_probe.is_valid():
		damage_probe.call(self, amount, attacker)
	health -= amount
	_no_combat_timer = 0.0
	if attacker != null and is_instance_valid(attacker):
		if attacker is Unit:   # a spell node as the source must not break the typed field
			last_attacker = attacker
		note_harm(attacker)
	if health <= 0:
		# Already tumbling (thrown through the air or rolling): the damage still
		# lands but the DEATH is deferred to the end of the tumble. This makes a
		# falling unit unkillable in mid-air — e.g. the same catapult shot that
		# bursts an airship then sends a shockwave over the just-hurled deck crew
		# must not delete them at altitude; they die once they roll out below.
		if state == State.ROLL or state == State.THROWN:
			# Deferred: _end_roll / the landing roll finishes it. The unit is a
			# goner though, so it drops out of the simulation NOW and only
			# plays its ragdoll out (phase 10c, see _enter_ragdoll).
			if state == State.THROWN and not _landing_impact:
				# Struck dead in mid-air: the cry happens HERE, at altitude
				# (user request), while the death sound itself follows seconds
				# later where the body hits. A tumble on the ground is not "in
				# the air" and stays silent, and every FURTHER hit on the same
				# falling body stays silent too (_cry_air_death is one-shot).
				_cry_air_death()
			_enter_ragdoll()
			return
		# Deck passengers (airship): a lethal hit while riding at altitude is
		# converted into a fall — they leave the deck, tumble off and die at the
		# END of the roll (user spec), never standing dead at 12 m. The landing
		# roll scales with the drop like a cliff fall (min ~1 s): with the ship
		# hovering low the plain mini roll read as "spawns dead on the ground"
		# instead of a visible crash-tumble (user report).
		if _flight_len > 0.0:
			# Struck dead in flight (the harpy): she falls from where she is and
			# dies where she lands, like a body whirled through the air.
			_cry_air_death()
			_end_flight()
			throw_airborne(Vector3(_flight_dir.x, 0.0, _flight_dir.y) * speed * 0.5
				+ Vector3.UP * 1.0, 0, true)
			return
		if rides_airborne():
			# Same cry as a thrown body: he is hit at deck altitude and falls
			# from there (user decision), so it plays before he leaves the crew.
			# One-shot as well: the fall makes him THROWN with 0 HP, and the next
			# ball would otherwise let him cry a second time on the way down.
			_cry_air_death()
			var drop: float = position.y
			if terrain_data != null:
				drop -= terrain_data.get_height(position.x, position.z)
			_throw_roll_duration = clampf(maxf(drop, 3.0) * CLIFF_ROLL_PER_M,
				MINI_ROLL_DURATION, CLIFF_ROLL_MAX_DURATION)
			leave_crew()
			var out_angle: float = randf() * TAU
			throw_airborne(Vector3(cos(out_angle), 0.0, sin(out_angle))
				* randf_range(1.5, 3.0) + Vector3.UP * 2.0)
			return
		health = 0
		_die()
		return
	# Hurt sounds: the shaman calls out on every hit (throttled); everyone else
	# only once when dropping below the badly-hurt threshold.
	if unit_kind() == &"shaman":
		_play_sfx(&"shaman_hurt", 1200)
	else:
		var threshold: int = int(float(max_health) * BADLY_HURT_FRAC)
		if health <= threshold and health_before > threshold:
			_play_sfx(&"unit_injured", 300)
	_maybe_retaliate(attacker)


## Remembers `source` as the last one who harmed this unit (kill statistics):
## a unit, or a spell effect that carries a `tribe_id` (tornado, swarm, volcano).
## Sources without a tribe (lava, the fall itself) leave the record alone, so a
## unit that burns or falls to death after a blow counts for whoever struck it.
func note_harm(source) -> void:
	if source == null or is_tower_crew() or not is_instance_valid(source):
		return
	var t = source.get("tribe_id")
	if not (t is int):
		return
	last_harm_tribe = t
	last_harm_by_golem = source is Unit and (source as Unit).is_golem()


## Out of the world ON PURPOSE — held by something that brings it back: the
## crew of a hut (garrison_housed) or a melee raider inside a building it storms.
## Brave adds workshop, forester and training. A unit out of the world that no
## holder claims is an orphan (UnitManager._sweep_orphans).
func is_held_out_of_world() -> bool:
	if garrison_housed and garrison_target != null and is_instance_valid(garrison_target) \
			and garrison_target.health > 0:
		return true
	# Crew housed inside a steam tank (Paket 3).
	if siege_boarded and siege_engine != null and is_instance_valid(siege_engine) \
			and siege_engine.state != State.DEAD and siege_engine.houses_crew():
		return true
	return state == State.RAID and raiding_building != null \
		and is_instance_valid(raiding_building) and raiding_building.health > 0


## Clears every "inside something" binding of an orphan the UnitManager just put
## back into the world (it is registered again when this runs): idle, nothing held.
func reset_after_orphaned() -> void:
	garrison_target = null
	garrison_housed = false
	garrison_reached = false
	man_hut_manual = false
	push_immune = false
	station_channeling = false
	raiding_building = null
	waypoint_queue.clear()
	_clear_path()
	_sync_soa_flags()
	_set_state(State.IDLE)


## All three golems (normal, demon, Genesis) answer true — the kill statistics
## split by it.
func is_golem() -> bool:
	return false


## Lethal damage while tumbling through the air (or rolling): the death itself
## stays deferred to the landing — a body must never wink out at altitude — but
## everything the world still TRACKED about this unit is released right here.
## From now on it is pure ragdoll: it flies its arc, tumbles out and becomes a
## corpse, and in between it holds no orders, no fight, no target slot.
##
## This is a real saving in a mass battle: a doomed body used to keep a combat
## group bound (its attackers idled on a dead man for seconds), stayed in every
## enemy scan, and paid for regeneration, burn and knockback ticks it could
## never benefit from.
## Todesschrei fuer einen toedlichen Treffer IN DER LUFT — genau einmal je
## Einheit. Gibt zurueck, ob wirklich geschrien wurde (macht die Einmaligkeit
## headless pruefbar).
func _cry_air_death() -> bool:
	if _air_death_cried:
		return false
	_air_death_cried = true
	var key: StringName = air_death_sfx_key()
	if key != &"":
		_play_sfx(key, AIR_DEATH_SFX_INTERVAL_MS)
	return true


func _enter_ragdoll() -> void:
	if doomed:
		return
	doomed = true
	leave_crew()
	_end_attack()
	_clear_building_target()
	_dissolve_own_group()   # attackers retarget NOW, not when the body lands
	selected = false
	hop_visual = false
	waypoint_queue.clear()
	_clear_path()
	converting_preacher = null
	conversion_progress = 0.0
	_stumble_resume = -1
	_burn_time = 0.0        # nothing left to burn down
	_sync_soa_flags()       # no longer a valid target for anyone


func _die() -> void:
	# Release our own binding, then dissolve the fight around us so attackers
	# and the second row retarget onto fresh enemies right away.
	leave_crew()
	clear_buffs()   # nothing may cling to a corpse (auras, spells, sermon)
	# A forced death must still release the crew slot so the corpse can decay.
	# Deliberately NOT leave_garrison(): that hops through State.IDLE (an extra
	# state_changed emit right before DEAD) and clears push_immune, which some
	# units own for their own reasons. A corpse's push immunity is irrelevant —
	# the separation pass skips dead defenders anyway.
	if garrison_housed:
		garrison_housed = false
		garrison_target = null
		garrison_reached = false
		man_hut_manual = false
		_sync_soa_flags()
	_end_attack()
	_clear_building_target()
	_dissolve_own_group()
	# Corpse setup: no selection ring, no route, no hopping — the unit stays in
	# the world as a lying "dead" sprite until the decay timer removes it.
	selected = false
	hop_visual = false
	waypoint_queue.clear()
	_clear_path()
	_corpse_timer = 0.0
	_set_state(State.DEAD)
	# Lock in the "dead" pose here, once, so the per-tick corpse path can skip
	# _apply_animation entirely (see tick()) — a corpse never changes animation.
	_apply_animation(true)
	var killer = last_attacker   # untyped: may be freed
	if killer != null and is_instance_valid(killer):
		killer.on_kill(self)
	died.emit(self)


## `victim` died and this unit was the last to strike it (also when it dies later: burn,
## fall, drowning after the blow). The werewolf heals by it (Shaman.on_kill).
func on_kill(_victim: Unit) -> void:
	pass


## The same for an animal (AnimalManager.hurt). It counts for the shaman (the werewolf heals
## by it too, user spec 2026-12-22) and for nobody else: golems do not grow by animals.
func on_animal_kill(_victim: Animal) -> void:
	pass


## Corpse decay: lie for CORPSE_DURATION, sink into the ground over
## CORPSE_SINK_DURATION (the renderer reads corpse_sink_depth()), then fire
## corpse_expired exactly once.
## How long the corpse lies before it starts sinking (drowned units flail at
## the surface only briefly).
func _corpse_lie_duration() -> float:
	if _falling_into_void:
		return VOID_FALL_MAX_TIME   # removed by depth, not by this timer
	return DROWN_FLAIL_DURATION if _drowning else CORPSE_DURATION


func _corpse_sink_duration() -> float:
	if _falling_into_void:
		return 0.01
	return DROWN_SINK_DURATION if _drowning else CORPSE_SINK_DURATION


func _corpse_sink_distance() -> float:
	return DROWN_SINK_DEPTH if _drowning else CORPSE_SINK_DEPTH


func _tick_dead(delta: float) -> void:
	if _corpse_done:
		return
	_corpse_timer += delta
	if _corpse_timer >= _corpse_lie_duration() + _corpse_sink_duration():
		_corpse_done = true
		corpse_expired.emit(self)
		return
	if _falling_into_void:
		# Keeps falling through space, momentum and all. Two independent exits:
		# the depth (the normal one) and the timer above as a backstop for a fall
		# that somehow began without vertical speed. The early return also keeps
		# the body out of the C2 corpse hold below — the same reason _drowning is
		# excluded — because a held corpse would freeze in mid-air.
		_void_velocity.y -= THROW_GRAVITY * delta
		position += _void_velocity * delta
		_sync_soa_pos()
		if position.y <= _void_start_y - VOID_FALL_DEPTH:
			_corpse_done = true
			corpse_expired.emit(self)
		return
	if _drowning:
		# The flail is over: the body goes under. Edge-triggered off the timer,
		# so it needs no extra flag.
		if _corpse_timer >= DROWN_FLAIL_DURATION \
				and _corpse_timer - delta < DROWN_FLAIL_DURATION:
			_play_sfx(&"water_sink", 150)
		# Dragged out into real water, so the body goes under in the SEA instead
		# of on the waterline it happened to cross. Speed-limited (not spread
		# over a fixed time), so a short pull looks like a short pull.
		var dx: float = _drown_target.x - position.x
		var dz: float = _drown_target.z - position.z
		var dist: float = sqrt(dx * dx + dz * dz)
		if dist > 0.001:
			var step: float = minf(DROWN_DRAG_SPEED * delta, dist)
			position.x += dx / dist * step
			position.z += dz / dist * step
			_sync_soa_pos()
	# C2 corpse hold: a lying corpse only counts this timer — park the whole
	# LIE phase in the kernel (a mass battle carries hundreds of corpses).
	# The kernel drops us back exactly when the sink phase starts, which the
	# object ticks (corpse_sink_depth reads the live timer while sinking).
	# Sprite corpses only: the renderer PULLS their sink via corpse_sink_depth,
	# but vehicles PUSH their own sink from _tick_visual — holding them freezes
	# the wreck in plain sight. There are only a handful of vehicles, so their
	# dead object ticks cost nothing.
	# A DROWNING unit is never parked: its whole visible life is 1.8 s and the
	# hold would freeze it floating on the sea for the full CORPSE_DURATION.
	if _idx >= 0 and not _drowning and _corpse_timer < CORPSE_DURATION \
			and renders_as_sprite():
		_soa_hold[_idx] = CORPSE_DURATION - _corpse_timer
		_soa_mode[_idx] = UnitManager.HOLD_CORPSE
		_soa_scan[_idx] = -1.0
		_soa_kb[_idx] = knockback_accum


## 0.0 while the corpse lies, then how many metres it has sunk below its
## position (linear until fully submerged). Drowned units use the shorter,
## deeper DROWN_* curve so they end up well below the opaque water plane.
func corpse_sink_depth() -> float:
	if state != State.DEAD:
		return 0.0
	return _corpse_sink_distance() * clampf(
		(_corpse_timer - _corpse_lie_duration()) / _corpse_sink_duration(), 0.0, 1.0)


# --- Knockback (fireball, phase 5c) ----------------------------------------------

## Small instant displacement along dir (played out via the knockback system);
## used by fireball knockback and melee shoves.
func displace(dir: Vector3, dist: float) -> void:
	if state == State.DEAD or rides_airborne() or is_tower_crew():
		return   # deck passengers are carried by the airship, never shoved
	if cast_locked():
		return   # a shaman mid-incantation cannot be shoved off her spot
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.000001:
		return
	_clear_soa_hold()   # the knockback playout needs the object tick (C2)
	_knockback_remaining += flat.normalized() * dist


## Fireball knockback: the hit-density accumulator makes rapid successive hits
## shove progressively harder; it decays in _tick_knockback (or, while the
## unit is kernel-held, in the kernel — hence the clear FIRST, which writes
## the decayed value back into knockback_accum before it is read here).
## `scale` stretches the shove (the flak bolt rolls it at random, 2026-12-11).
func apply_knockback(dir: Vector3, scale: float = 1.0) -> void:
	if state == State.DEAD or is_tower_crew():
		return
	_clear_soa_hold()
	var dist: float = (KNOCKBACK_BASE + knockback_accum * KNOCKBACK_STACK_BONUS) * scale
	knockback_accum += 1.0
	displace(dir, dist)


## Plays out pending knockback displacement and decays the accumulator. Runs
## for every state except DEAD (a shove interrupts nothing by itself).
func _tick_knockback(delta: float) -> void:
	if knockback_accum > 0.0:
		knockback_accum = maxf(knockback_accum - KNOCKBACK_ACCUM_DECAY * delta, 0.0)
	if _knockback_remaining == Vector3.ZERO or state == State.DEAD:
		return
	var step_len: float = minf(KNOCKBACK_SPEED * delta, _knockback_remaining.length())
	var step: Vector3 = _knockback_remaining.normalized() * step_len
	_knockback_remaining -= step
	if _knockback_remaining.length_squared() < 0.0001:
		_knockback_remaining = Vector3.ZERO
	var nx: float = position.x + step.x
	var nz: float = position.z + step.z
	# Obstacles still stop the shove, and a downward cliff edge launches the unit
	# off it instead of stopping at the rim. WATER, however, no longer stops it
	# (phase 10a — this deliberately reverses the old "never shove into water"
	# rule of overview risk 6): the unit is pushed in and drowns. Pathfinding is
	# untouched, so only forced movement can ever reach the sea.
	if nav_grid != null and not nav_grid.is_cell_walkable(
			nav_grid.world_to_cell(Vector3(nx, 0.0, nz))):
		_knockback_remaining = Vector3.ZERO
		# Shoved over the rim (phase 10j): becomes a throw, exactly like a shove off
		# a cliff, so the fall has one implementation. MUST precede the water and
		# cliff branches — both read the clamped get_height and would misread the
		# void as sea or as level ground.
		if _leaves_the_disc(nx, nz):
			position.x = nx
			position.z = nz
			_sync_soa_pos()
			var over: Vector3 = Vector3(step.x, 0.0, step.z).normalized()
			throw_airborne(over * CLIFF_LAUNCH_SPEED + Vector3.UP * CLIFF_LAUNCH_UP,
				0, true)
			return
		if _is_water_at(nx, nz):
			position.x = nx
			position.z = nz
			drown()
			return
		var push_dir: Vector3 = Vector3(step.x, 0.0, step.z)
		var drop: float = _cliff_drop_ahead(push_dir)
		if drop > 0.0:
			fall_off_cliff(push_dir, drop)
		return
	position.x = nx
	position.z = nz
	_snap_to_ground()


# --- Cliff fall (combat shove / roll over a cliff edge) -----------------------------

## Height drop when a genuine cliff lies ahead along `dir`, else 0. A cliff is
## an UNWALKABLE steep FACE cell right ahead (~1 m) — this discriminates a real
## cliff from a merely steep but walkable slope, which must NOT trigger a fall.
## The drop that drives damage/roll duration is read from the lower ground
## CLIFF_PROBE_DIST beyond the face; water/building bases return 0 (the caller
## keeps its normal "don't shove into water" stop). Cheap: called only from the
## knockback clamp and the roll tick, never in the normal walk hot path.
func _cliff_drop_ahead(dir: Vector3) -> float:
	if terrain_data == null or nav_grid == null:
		return 0.0
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.000001:
		return 0.0
	flat = flat.normalized()
	var face_cell: Vector2i = nav_grid.world_to_cell(
		Vector3(position.x + flat.x, 0.0, position.z + flat.z))
	if nav_grid.is_cell_walkable(face_cell) or nav_grid.is_cell_blocked_by_building(face_cell):
		return 0.0   # walkable slope or a building ahead — not a cliff
	var below: Vector3 = Vector3(
		position.x + flat.x * CLIFF_PROBE_DIST, 0.0, position.z + flat.z * CLIFF_PROBE_DIST)
	var below_h: float = terrain_data.get_height(below.x, below.z)
	if below_h <= TerrainData.SEA_LEVEL + WATER_EPS:
		# Sea at the base (phase 10a): launch out over the water and let the
		# landing drown the unit, instead of stopping at the rim. The fall
		# damage never matters — the landing is lethal either way.
		below_h = TerrainData.SEA_LEVEL
	var drop: float = position.y - below_h
	return drop if drop >= CLIFF_FALL_MIN_DROP else 0.0


## Launches the unit off a cliff edge: a scripted throw arc in `horizontal_dir`
## carries it over the rim, then it takes drop-scaled fall damage (capped at
## 1/2 brave life) and rolls away for a drop-scaled duration (capped at 2 s).
func fall_off_cliff(horizontal_dir: Vector3, drop: float) -> void:
	if state == State.DEAD or state == State.THROWN:
		return
	var flat: Vector3 = Vector3(horizontal_dir.x, 0.0, horizontal_dir.z)
	if flat.length_squared() < 0.000001:
		flat = facing
	flat = flat.normalized()
	var dmg: int = mini(int(drop * CLIFF_FALL_DAMAGE_PER_M), CLIFF_FALL_MAX_DAMAGE)
	_throw_roll_duration = clampf(
		drop * CLIFF_ROLL_PER_M, MINI_ROLL_DURATION, CLIFF_ROLL_MAX_DURATION)
	throw_airborne(flat * CLIFF_LAUNCH_SPEED + Vector3.UP * CLIFF_LAUNCH_UP, dmg)


# --- Rolling (phase 5d) --------------------------------------------------------------

## Speed a running roll currently travels at: the decaying speed of a momentum
## roll (throw landing, boosted fireball roll), else the constant tumble speed.
## Public so a follow-up hit can build on the CURRENT speed instead of guessing
## it — see Fireball._steer_and_boost.
func roll_speed_now() -> float:
	return maxf(_roll_init_speed, _roll_floor_speed(ROLL_END_SLOPE))


## Speed a roll never drops below while its momentum bleeds off (bugfix
## 2026-12-11): a plain tumble keeps ROLL_SPEED; a MOMENTUM roll (throw landing,
## golem kick, flak bolt) slides out to a standstill and lies there for the rest
## of its minimum time. Before, a momentum roll fell back to the 5.5 m/s tumble
## the moment its momentum hit zero — the golem kick braked to 0.1 m/s and then
## shot off again for another 1.8 m. On a steep slope every roll still tumbles
## down the fall line at ROLL_SPEED.
func _roll_floor_speed(slope: float) -> float:
	if _roll_momentum and slope <= ROLL_END_SLOPE:
		return 0.0
	return ROLL_SPEED


## Starts (or extends) a roll along `dir`. Mini rolls on flat ground end after
## `duration`; on steep slopes the roll follows the fall line downhill until
## the ground flattens. `initial_speed` > 0 gives the roll momentum (throw
## landings) that bleeds off via ROLL_FRICTION — the unit tumbles on and only
## stands up once slow. Rolling suspends all orders and separation; rolling
## into water kills instantly; roll damage kills only at the roll's end.
## `stumble` marks a harmless downhill trip (steep-walk trigger, NO combat
## cause): orders and task fields survive, and the unit resumes them when it
## gets back up (phase 8.2 — see _resume_after_stumble).
func start_roll(dir: Vector3, duration: float = MINI_ROLL_DURATION,
		initial_speed: float = 0.0, stumble: bool = false) -> void:
	if state == State.DEAD or rides_airborne() or is_tower_crew():
		return   # nobody tumbles across an airship deck
	if cast_locked():
		return   # the incantation holds: nothing but death or a tornado breaks it
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() > 0.000001:
		roll_dir = flat.normalized()
	elif roll_dir == Vector3.ZERO:
		roll_dir = facing
	_no_combat_timer = 0.0
	if state == State.ROLL:
		# Another hit while tumbling (e.g. a follow-up fireball): extend.
		_roll_min_time = maxf(_roll_min_time, _roll_time + duration)
		_roll_init_speed = maxf(_roll_init_speed, initial_speed)
		# A plain tumble hit (no momentum, real extra time) turns a sliding
		# momentum roll back into a tumble; a momentum hit keeps the kind.
		if initial_speed <= 0.0 and duration > 0.0:
			_roll_momentum = false
		if not stumble and _stumble_resume >= 0:
			# A combat/spell hit extends a harmless stumble: from here on it
			# is a real combat roll — the saved orders are cleared like on a
			# fresh combat roll.
			_stumble_resume = -1
			_interrupt_for_recovery()
			waypoint_queue.clear()
		return
	if stumble:
		_stumble_resume = state
		_on_stumble()
	else:
		_stumble_resume = -1
		_interrupt_for_recovery()
		converting_preacher = null
		conversion_progress = 0.0
		waypoint_queue.clear()
	_clear_path()
	hop_visual = false
	_roll_time = 0.0
	_roll_min_time = duration
	_roll_damage_frac = 0.0
	_roll_init_speed = initial_speed
	_roll_momentum = initial_speed > 0.0
	_roll_probe_pos = position
	_roll_probe_timer = 0.0
	_set_state(State.ROLL)


## Hook for a harmless downhill stumble (start_roll with `stumble`); the
## Brave drops its carried wood here (and picks it back up on resume).
func _on_stumble() -> void:
	pass


func _tick_roll(delta: float) -> void:
	_roll_time += delta
	# Rolling into water drowns the unit right there (no deferral) — the roll
	# crosses the shoreline freely, it is the water itself that stops it.
	if _is_water_at(position.x, position.z):
		drown()
		return
	# Trapped-roll safety nets (phase 8.2, earthquake bowls — the fall line
	# there never flattens below ROLL_END_SLOPE, so the roll never ended and
	# the deferred-death rule made the unit IMMORTAL):
	# 1. Lethal damage is deferred only for the minimum tumble, not forever.
	if health <= 0 and _roll_time >= _roll_min_time:
		_end_roll()
		return
	# 2. No roll survives the hard time cap (dies as a corpse on the spot).
	if _roll_time >= ROLL_MAX_DURATION:
		health = 0
		_end_roll()
		return
	# 3. A roll that makes no net progress (bouncing between the bowl walls)
	# ends early — the unit stands back up instead of tumbling in place.
	_roll_probe_timer += delta
	if _roll_probe_timer >= ROLL_PROBE_INTERVAL:
		if _flat_dist(position, _roll_probe_pos) < ROLL_PROBE_MIN_DIST:
			_end_roll()
			return
		_roll_probe_timer = 0.0
		_roll_probe_pos = position
	# Follow the fall line while the ground is steep.
	var down: Vector3 = _downhill_vector()
	var slope: float = down.length()
	if slope > ROLL_END_SLOPE:
		roll_dir = down.normalized()
	# Momentum (throw landings, kicks, boosts) decays via friction; the roll never
	# drops below its floor — ROLL_SPEED for a tumble, standstill for a momentum
	# roll on flat ground (_roll_floor_speed, bugfix 2026-12-11).
	var speed_now: float = maxf(_roll_init_speed, _roll_floor_speed(slope))
	if _roll_init_speed > 0.0:
		_roll_init_speed = maxf(_roll_init_speed - ROLL_FRICTION * delta, 0.0)
	var step: float = speed_now * (1.0 + slope * 0.4) * delta
	var nx: float = position.x + roll_dir.x * step
	var nz: float = position.z + roll_dir.z * step
	# The rim is no wall any more (phase 10j): a roll that leaves the disc tumbles
	# over the edge. It turns into a THROW, so the arc and the fall live in exactly
	# ONE place (_tick_thrown). MUST be tested before _cliff_drop_ahead below —
	# that probe reads the clamped get_height and would read the rim as level ground.
	if _leaves_the_disc(nx, nz):
		position.x = nx
		position.z = nz
		_sync_soa_pos()
		throw_airborne(roll_dir * maxf(_roll_init_speed, ROLL_SPEED), 0, true)
		return
	# Buildings stop the roll; steep/unwalkable open ground is rolled across.
	if nav_grid != null and nav_grid.is_cell_blocked_by_building(
			nav_grid.world_to_cell(Vector3(nx, 0.0, nz))):
		_end_roll()
		return
	# Rolling over a real cliff edge (unwalkable, lower ground) turns into a fall.
	var drop: float = _cliff_drop_ahead(roll_dir)
	if drop > 0.0:
		fall_off_cliff(roll_dir, drop)
		return
	position.x = nx
	position.z = nz
	facing = roll_dir
	_snap_to_ground()
	# Rolling hurts over time; death is deferred to the roll's end.
	_roll_damage_frac += ROLL_DPS * delta
	if _roll_damage_frac >= 1.0:
		var dmg: int = int(_roll_damage_frac)
		_roll_damage_frac -= float(dmg)
		if not at_mercy:
			health -= dmg
	if slope <= ROLL_END_SLOPE and _roll_time >= _roll_min_time \
			and _roll_init_speed <= ROLL_STOP_SPEED:
		_end_roll()


## Lands the unit: clamp onto a walkable cell (overview risk 6), then either
## die (deferred roll damage) or get back up.
func _end_roll() -> void:
	# A roll that ended OVER water must not be snapped back onto land — that is
	# what used to save units from the sea. Only the exits that bypass the
	# per-tick water check can get here (building block, stall probe, time cap).
	if _is_water_at(position.x, position.z):
		drown()
		return
	if nav_grid != null:
		var cell: Vector2i = nav_grid.world_to_cell(position)
		if not nav_grid.is_cell_walkable(cell):
			var near: Vector2i = nav_grid.nearest_walkable_cell(cell)
			if near.x >= 0:
				var w: Vector3 = nav_grid.cell_to_world(near)
				position.x = w.x
				position.z = w.z
	_snap_to_ground()
	if health <= 0 and spare_life:
		_stumble_resume = -1
		_set_state(State.IDLE)
		_beg_for_mercy()
		return
	if health <= 0:
		health = 0
		_die()
		return
	if _stumble_resume >= 0:
		var resume: int = _stumble_resume
		_stumble_resume = -1
		_resume_after_stumble(resume)
		return
	_finish_recovery()


## Back on its feet after a harmless downhill stumble: continue what we were
## doing — the route to the next waypoint (fresh path from the landing spot),
## the running fight, or the worker task whose fields survived the tumble
## (the Brave picks its dropped wood back up via its normal task selection).
func _resume_after_stumble(prev: int) -> void:
	match prev:
		State.MOVE:
			if not waypoint_queue.is_empty():
				_start_path_to(waypoint_queue[0])
			else:
				_set_state(State.IDLE)
		State.ATTACK:
			if (_unit_target_attackable(attack_target) and attack_target.tribe_id != tribe_id) \
					or _building_target_valid():
				_set_state(State.ATTACK)
			else:
				_retarget_or_idle()
		State.IDLE, State.DEAD, State.ROLL, State.THROWN, State.SIT:
			_set_state(State.IDLE)
		_:
			# Worker/train/crew/garrison/panic sub-states: their fields
			# were preserved, the state tick carries on where it left off.
			_set_state(prev as State)


# --- Throw (phase 6) --------------------------------------------------------------------

## Launches the unit into a scripted arc (State.THROWN: no Y snapping, no
## orders, no separation). `velocity` is the initial world velocity (Y up).
## On landing the unit takes `fall_damage`, then tumbles on with the throw's
## horizontal speed (momentum roll) until it decays; landing or rolling into
## water kills instantly. Another throw mid-flight stacks onto the velocity.
## `force` is the tornado's key: it is the ONE thing besides death that may
## rip a casting shaman out of her incantation (phase 10c, user spec).
func throw_airborne(velocity: Vector3, fall_damage: int = 0,
		force: bool = false) -> void:
	if state == State.DEAD or rides_airborne() or is_tower_crew():
		return   # deck passengers stay aboard (the ship's explode() drops them)
	if cast_locked() and not force:
		return
	if state == State.THROWN:
		_throw_velocity += velocity
		_throw_fall_damage = maxi(_throw_fall_damage, fall_damage)
		return
	_interrupt_for_recovery()
	converting_preacher = null
	conversion_progress = 0.0
	waypoint_queue.clear()
	_clear_path()
	hop_visual = false
	_no_combat_timer = 0.0
	_stumble_resume = -1   # a throw is combat: any saved stumble order is void
	_throw_velocity = velocity
	_throw_fall_damage = fall_damage
	_throw_time = 0.0
	_set_state(State.THROWN)


## Knockback WITH lift (phase 10c): shoves the unit away along `dir` and lifts
## it off the ground in one go — the shared primitive behind the fireball
## spell, the firestorm bolts, the lightning shockwave and the firewarrior's
## occasional uppercut. `dir` may be unnormalised or even (near) zero (the
## lightning hands over raw difference vectors); a zero direction picks a
## random one so nobody is launched straight up out of a stack.
##
## A target that is ALREADY flying takes a WEAKER horizontal push but MORE
## height — every follow-up hit whirls it higher (throw_airborne stacks the
## velocity, so the arc keeps growing).
func apply_lift(dir: Vector3, horizontal: float, vertical: float,
		fall_damage: int = 0) -> void:
	if state == State.DEAD or rides_airborne():
		return   # deck passengers are carried by the airship, never thrown
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.000001:
		flat = Vector3(1, 0, 0).rotated(Vector3.UP, randf() * TAU)
	else:
		flat = flat.normalized()
	var h: float = horizontal
	var v: float = vertical
	if state == State.THROWN:
		h *= Balance.LIFT_AIRBORNE_PUSH_FACTOR
		v += Balance.LIFT_AIRBORNE_BONUS
		# The vertical part STACKS (throw_airborne adds it on top). Without a
		# budget a fireball combo builds up absurd speed — five hits in half a
		# second reached 34 m/s. Only as much is granted as still fits under
		# the ceiling from here; the clamp in _tick_thrown is the backstop.
		var budget: float = maxf(_launch_speed_budget() - _throw_velocity.y, 0.0)
		if v > budget:
			# Already at the ceiling: the push that no longer fits upward goes
			# SIDEWAYS instead of being thrown away (user spec, phase 10c) —
			# a pinned target gets driven across the field, not squeezed
			# against an invisible lid.
			h += (v - budget) * Balance.LIFT_SIDEWAYS_TRANSFER
			v = budget
	throw_airborne(flat * h + Vector3.UP * v, fall_damage)




## Vertical speed whose ballistic apex lands exactly on the throw ceiling,
## measured from where the unit is right now (0 at or above the ceiling).
func _launch_speed_budget() -> float:
	var head_room: float = LIFT_MAX_HEIGHT
	if terrain_data != null:
		head_room = terrain_data.get_height(position.x, position.z) \
			+ LIFT_MAX_HEIGHT - position.y
	if head_room <= 0.0:
		return 0.0
	return sqrt(2.0 * THROW_GRAVITY * head_room)


func _tick_thrown(delta: float) -> void:
	# Over the rim there is no ground, so the arc does not end — it becomes a fall
	# into space (phase 10j). THE single rim detector: rolls and shoves convert
	# themselves into a throw first, so this one test covers every way of leaving
	# the disc. Skipped while a carrier holds us: a tornado clamps ITSELF into the
	# disc, and its orbiting passenger slot must not kill the passenger.
	if throw_carrier == null and terrain_data != null \
			and not terrain_data.has_ground(position.x, position.z):
		fall_into_void()
		return
	_throw_time += delta
	if _throw_time >= THROWN_MAX_DURATION:
		# Safety net: a throw/carry that never lands (e.g. trapped over a
		# deformation pit) ends here — the unit dies and falls as a corpse.
		# Over the void _snap_to_ground starts the void fall instead, which is
		# exactly right, so this needs no special case.
		throw_carrier = null
		_snap_to_ground()
		if state == State.DEAD:
			return
		health = 0
		_die()
		return
	if throw_carrier != null:
		if is_instance_valid(throw_carrier):
			return   # the carrier moves us
		throw_carrier = null   # carrier vanished mid-air: fall from here
	var prev_y: float = position.y
	_throw_velocity.y -= THROW_GRAVITY * delta
	position += _throw_velocity * delta
	_sync_soa_pos()   # THROWN never snaps to ground — mirror here
	var flat: Vector3 = Vector3(_throw_velocity.x, 0.0, _throw_velocity.z)
	if flat.length_squared() > 0.000001:
		facing = flat.normalized()
	var ground: float = 0.0
	if terrain_data != null:
		ground = terrain_data.get_height(position.x, position.z)
	# Ceiling (phase 10c): stacked lifts must not fling anyone out of the
	# picture. A unit that was UNDER the ceiling is held at it; one that was
	# already ABOVE it (hurled off an airship deck) is never snapped down — it
	# just stops climbing and falls from up there.
	var ceiling: float = ground + LIFT_MAX_HEIGHT
	if position.y > ceiling:
		if prev_y <= ceiling:
			position.y = ceiling
			_sync_soa_pos()
		if _throw_velocity.y > 0.0:
			_throw_velocity.y = 0.0
	# Over the sea the arc ends AT the surface, not on the seabed — otherwise
	# the figure would flash down to the sea floor for one frame before drown()
	# lifts it back up. _land_from_throw still gets the true ground height, so
	# its water test is unaffected.
	var land_y: float = maxf(ground, TerrainData.SEA_LEVEL)
	if position.y > land_y and _throw_velocity.y > 0.0:
		return
	if position.y > land_y:
		return   # still falling
	position.y = land_y
	_sync_soa_pos()
	_land_from_throw(ground)


## The carrier (tornado) flings the carried unit away: it resumes the normal
## throw arc with the given velocity (fall damage was set at capture).
func fling_from_carry(velocity: Vector3) -> void:
	if state != State.THROWN:
		return
	throw_carrier = null
	_throw_velocity = velocity


## True while this unit is going under IN THE SEA, so the WaterFxRenderer draws
## a splash ring on the surface above it. Covers both drowned sprite bodies
## (which sink via corpse_sink_depth) and burnt-out vehicle wrecks (which push
## their own Y down). Presentation only — headless-safe, no renderer needed.
func water_splash_active() -> bool:
	if state != State.DEAD:
		return _swim_drop > 0.0   # a swimmer rings the water around her
	if _corpse_done or terrain_data == null:
		return false
	# Cheap float gate first: only a body at or below the waterline (and not yet
	# deep) can splash. A battlefield full of land corpses never reaches the
	# terrain sample below.
	var y: float = position.y - corpse_sink_depth()
	if y > TerrainData.SEA_LEVEL + WATER_EPS \
			or y <= TerrainData.SEA_LEVEL - SPLASH_MAX_DEPTH:
		return false
	return _is_water_at(position.x, position.z)


## Radius (metres) of that splash ring.
func water_splash_radius() -> float:
	return 0.9


## True when the sea covers the given world XZ. Single source of truth for
## every "is this water?" gameplay check (throw landing, roll, knockback,
## cliff probe).
## Phase 10j: the ground test comes FIRST. get_height() clamps its inputs, so
## without it every point in the void reads as the rim height — and wherever that
## rim sits below the waterline (the island, all the way round) the entire void
## would count as water. This is the single source of truth for "is this water?"
## (throw landing, roll, knockback, cliff probe), so one guard covers all of them.
func _is_water_at(x: float, z: float) -> bool:
	return terrain_data != null and terrain_data.has_ground(x, z) \
		and terrain_data.get_height(x, z) <= TerrainData.SEA_LEVEL + WATER_EPS


## Does a terrain change that leaves `td` like this drown the unit where it stands?
## A plain unit drowns as soon as the ground at its feet is at the waterline;
## the golem asks for more (Golem.is_flooded_on).
func is_flooded_on(td: TerrainData) -> bool:
	return td.get_height(position.x, position.z) <= TerrainData.SEA_LEVEL + WATER_EPS


## Death in water: landing in the sea after a throw, rolling or being shoved
## in, or the ground flooding away under the unit (terrain spells, 7c integrity
## rules). Sprite units flail at the surface for a moment and then sink below
## the opaque water plane, which is what makes the corpse disappear — no
## renderer work needed. Vehicles keep their own sink (CrewedVehicle._sinking)
## and the airship ignores water entirely.
func drown() -> void:
	if state == State.DEAD or is_tower_crew():
		return
	if _can_swim and health > 0:
		_start_swimming()
		return
	# Water kills all momentum: no knockback play-out, no throw arc, no rolling
	# slide. Whatever carried the unit in ends the moment it touches the sea.
	_knockback_remaining = Vector3.ZERO
	_throw_velocity = Vector3.ZERO
	_roll_init_speed = 0.0
	throw_carrier = null
	if renders_as_sprite():
		# MUST be set before _die(): _die() locks the corpse pose exactly once
		# and the per-tick dead path never refreshes the animation again.
		_drowning = true
		# The drag target is COMPUTED, not stepped toward, so it needs its own
		# clamp — radial since 10j, and via the shared helper rather than a
		# hand-written formula.
		var entry: Vector3 = _water_entry_target(position)
		var inside: Vector2 = TerrainData.clamp_into_world(
			terrain_data, entry.x, entry.z)
		_drown_target = Vector3(inside.x, entry.y, inside.y)
		position.y = TerrainData.SEA_LEVEL - DROWN_FLOAT_DEPTH
		_sync_soa_pos()
	health = 0
	# The splash itself rides on death_sfx_key() (one death sound, not two).
	_die()


## Does a hard landing hurt? The harpy shaman takes no fall damage (user spec
## 2026-12-12, Shaman override); the fall itself, the tumble and the roll stay.
func takes_fall_damage() -> bool:
	return true


## True for a unit that swims instead of drowning (the lamia).
func swims() -> bool:
	return _can_swim


## Turns swimming on or off (Shaman.apply_kind) and puts the unit back on the
## right height at once — on the water surface when she stands in the sea.
func set_can_swim(on: bool) -> void:
	_can_swim = on
	if not on:
		_swim_drop = 0.0
	if terrain_data != null and state != State.DEAD:
		_snap_to_ground()


## Height a swimmer stands at over `p`: the ground on land, the water surface over
## the sea (and then her sprite is drawn lower, _swim_drop). Only swimmers call it.
func _swim_surface(p: Vector3) -> float:
	if p.y < TerrainData.SEA_LEVEL:
		_swim_drop = figure_height() * swim_sink_frac()
		return TerrainData.SEA_LEVEL
	_swim_drop = 0.0
	return p.y


## Share of her drawn height a swimmer sinks below the water surface: the lamia's
## (LAMIA_SWIM_SINK_FRAC); the fairy queen hovers over it (Shaman.swim_sink_frac).
func swim_sink_frac() -> float:
	return Balance.LAMIA_SWIM_SINK_FRAC


## What drown() does to a swimmer: the water ends the shove, the throw or the roll
## like for anyone else, but she comes up and swims. Fire goes out.
func _start_swimming() -> void:
	_knockback_remaining = Vector3.ZERO
	_throw_velocity = Vector3.ZERO
	_roll_init_speed = 0.0
	throw_carrier = null
	_burn_time = 0.0
	_snap_to_ground()
	if state == State.THROWN or state == State.ROLL:
		if _stumble_resume >= 0:
			var resume: int = _stumble_resume
			_stumble_resume = -1
			_resume_after_stumble(resume)
		else:
			_finish_recovery()


## Route for a swimmer: the straight line when nothing but walkable ground and
## water lies on it (the direct way across a lake), else A* on the swim grid.
func _plan_swim_path(target: Vector3, allow_partial: bool = false) -> bool:
	dbg_plan_calls += 1
	if _swim_line_clear(position, target):
		_path = PackedVector3Array([target])
		_path_index = 0
		return true
	var path: PackedVector3Array = nav_grid.find_swim_path(position, target, allow_partial)
	if path.is_empty():
		dbg_plan_fails += 1
		return false
	_path = _trim_own_cell_waypoint(path)
	_path_index = 0
	return true


## Every cell on the straight line from `a` to `b` is swimmable (sampled every
## quarter metre, so a footprint corner cannot be cut).
func _swim_line_clear(a: Vector3, b: Vector3) -> bool:
	const STEP: float = 0.25
	var from: Vector2 = Vector2(a.x, a.z)
	var to: Vector2 = Vector2(b.x, b.z)
	var n: int = maxi(1, ceili(from.distance_to(to) / STEP))
	for k in range(n + 1):
		var p: Vector2 = from.lerp(to, float(k) / float(n))
		if not nav_grid.is_cell_swimmable(nav_grid.world_to_cell(Vector3(p.x, 0.0, p.y))):
			return false
	return true


## True for a unit that flies over cliffs (the harpy).
func flies_over_cliffs() -> bool:
	return _can_fly


## True while she is in the air on a cliff flight.
func in_flight() -> bool:
	return _flight_len > 0.0


## Turns cliff flight on or off (Shaman.apply_kind).
func set_can_fly(on: bool) -> void:
	_can_fly = on
	if not on and _flight_len > 0.0:
		_end_flight()


## Routes to `target` over the cliffs if that is the better way (user spec 2026-12-12):
## the straight line crosses a cliff, but no water, building or rim, and the walk is at
## least HARPY_FLIGHT_DETOUR times as long or impossible. She walks the line up to each
## cliff and flies only over it (_flight_bands). `forced` (a re-plan in mid-air) only
## asks whether the line can be flown at all. A goal on unwalkable ground moves to the
## nearest walkable cell, so she never lands on a cliff face.
func _plan_flight(target: Vector3, forced: bool) -> bool:
	if terrain_data == null:
		return false
	var goal: Vector3 = target
	var gcell: Vector2i = nav_grid.world_to_cell(goal)
	if not nav_grid.is_cell_walkable(gcell):
		var near: Vector2i = nav_grid.nearest_walkable_cell(gcell)
		if near.x < 0:
			return false
		goal = nav_grid.cell_to_world(near)
		gcell = near
	if _on_flight_route() and _path_index < _path.size() \
			and nav_grid.world_to_cell(_fly_route[_fly_route.size() - 1]) == gcell:
		return true   # same goal cell (an attack re-plans every tick): keep the route
	var straight: float = Vector2(goal.x - position.x, goal.z - position.z).length()
	if straight < 0.5:
		return false
	var bands: PackedVector2Array
	if not forced:
		var now: int = UnitManager.game_ms
		if gcell == _flight_no_cell and now - _flight_no_ms < 1000:
			return false
		bands = _flight_bands(position, goal, false)
		if bands.is_empty() or bands[0].x < 0.0 or ((_can_swim or nav_grid.same_island(position, goal))
				and _walk_is_fine(goal, straight)):
			_flight_no_cell = gcell
			_flight_no_ms = now
			return false
	else:
		bands = _flight_bands(position, goal, true)
		if bands[0].x < 0.0:
			return false
	_start_flight_route(goal, bands)
	return true


## The stretches of the line a→b she has to fly, as (take-off, landing) distances
## along it: from the last walkable sample before a run of cliff cells to the first
## walkable one after it. Runs less than HARPY_FLIGHT_MERGE_GAP apart become one
## flight. Empty: nothing to fly over. [(-1, -1)]: the line cannot be flown (water, a
## building, off the disc). `from_air` (she is still up) always starts with a flown
## stretch, at least the first metre, so she comes down.
func _flight_bands(a: Vector3, b: Vector3, from_air: bool) -> PackedVector2Array:
	const STEP: float = 0.25
	var from: Vector2 = Vector2(a.x, a.z)
	var to: Vector2 = Vector2(b.x, b.z)
	var length: float = from.distance_to(to)
	var n: int = maxi(1, ceili(length / STEP))
	var raw: PackedVector2Array = PackedVector2Array()
	var in_cliff: bool = false
	var band_start: float = 0.0
	var prev_d: float = 0.0
	for k in range(n + 1):
		var d: float = length * float(k) / float(n)
		var p: Vector2 = from.lerp(to, float(k) / float(n))
		if not terrain_data.has_ground(p.x, p.y):
			return PackedVector2Array([Vector2(-1.0, -1.0)])
		var cell: Vector2i = nav_grid.world_to_cell(Vector3(p.x, 0.0, p.y))
		# Water stops the flight — except for a swimmer (the fairy queen, user spec 2026-12-21): for her
		# it is ground she crosses on the surface, cliffs and sea on one line.
		var water: bool = terrain_data.get_height(p.x, p.y) <= TerrainData.SEA_LEVEL + WATER_EPS
		if water and not _can_swim:
			return PackedVector2Array([Vector2(-1.0, -1.0)])
		if not water and not nav_grid.is_cell_walkable(cell):
			if nav_grid.is_cell_blocked_by_building(cell):
				return PackedVector2Array([Vector2(-1.0, -1.0)])
			if not in_cliff:
				in_cliff = true
				band_start = prev_d
		elif in_cliff:
			in_cliff = false
			raw.append(Vector2(band_start, d))
		prev_d = d
	if in_cliff:
		raw.append(Vector2(band_start, length))
	if from_air and (raw.is_empty() or raw[0].x > 0.0):
		raw.insert(0, Vector2(0.0, minf(1.0, length)))
	var bands: PackedVector2Array = PackedVector2Array()
	for band in raw:
		if not bands.is_empty() and band.x - bands[bands.size() - 1].y \
				< Balance.HARPY_FLIGHT_MERGE_GAP:
			bands[bands.size() - 1] = Vector2(bands[bands.size() - 1].x, maxf(band.y,
				bands[bands.size() - 1].y))
		else:
			bands.append(band)
	return bands


## Is there a walking path to `goal` shorter than HARPY_FLIGHT_DETOUR times the line? (A swimmer's:
## her swim path.)
func _walk_is_fine(goal: Vector3, straight: float) -> bool:
	var walk: PackedVector3Array = nav_grid.find_swim_path(position, goal) if _can_swim \
		else nav_grid.find_path(position, goal)
	if walk.is_empty():
		return false
	var length: float = 0.0
	var prev: Vector2 = Vector2(position.x, position.z)
	for w in walk:
		var c: Vector2 = Vector2(w.x, w.z)
		length += prev.distance_to(c)
		prev = c
	return length < straight * Balance.HARPY_FLIGHT_DETOUR


## Lays the route along the straight line: a walked leg to each take-off point, a
## flown leg to its landing point, a walked leg to the goal. Takes off at once if the
## first stretch starts where she stands.
func _start_flight_route(goal: Vector3, bands: PackedVector2Array) -> void:
	var from: Vector2 = Vector2(position.x, position.z)
	var length: float = from.distance_to(Vector2(goal.x, goal.z))
	var dir: Vector2 = (Vector2(goal.x, goal.z) - from) / length
	var path: PackedVector3Array = PackedVector3Array()
	var fly: PackedByteArray = PackedByteArray()
	for band in bands:
		if band.x > 0.01:
			path.append(_route_point(from + dir * band.x))
			fly.append(0)
		path.append(_route_point(from + dir * band.y))
		fly.append(1)
	if bands[bands.size() - 1].y < length - 0.01:
		path.append(goal)
		fly.append(0)
	else:
		path[path.size() - 1] = goal
	if _flight_len > 0.0:
		_end_flight()
	_flight_drop = false
	_path = path
	_path_index = 0
	_path_fly = fly
	_fly_route = path
	if fly[0] == 1:
		_begin_flight_leg()


func _route_point(p: Vector2) -> Vector3:
	return Vector3(p.x, terrain_data.get_height(p.x, p.y), p.y)


## True while _path is the cliff route _start_flight_route laid (nothing replaced it).
func _on_flight_route() -> bool:
	return not _path_fly.is_empty() and _path_fly.size() == _path.size() \
		and _path == _fly_route


## Takes off for the flown leg to the current waypoint: from where she is (on the
## ground, or still up after a re-plan) along the hull of the terrain below.
func _begin_flight_leg() -> void:
	var to3: Vector3 = _path[_path_index]
	var from: Vector2 = Vector2(position.x, position.z)
	var to: Vector2 = Vector2(to3.x, to3.z)
	var length: float = from.distance_to(to)
	if length < 0.01:
		return
	_flight_from = position
	_flight_len = length
	_flight_dir = (to - from) / length
	_flight_hull = _flight_profile(from, position.y, to, to3.y)
	_sync_soa_flags()


## Share of her speed that goes over the map while climbing or diving the hull at
## `flat_pos`: she flies at walking speed along the slope, so a cliff face takes as
## long as its height.
func _flight_pace(flat_pos: Vector2) -> float:
	var d: float = (flat_pos - Vector2(_flight_from.x, _flight_from.z)).dot(_flight_dir)
	for k in range(1, _flight_hull.size()):
		var b: Vector2 = _flight_hull[k]
		if d < b.x or k == _flight_hull.size() - 1:
			var a: Vector2 = _flight_hull[k - 1]
			var g: float = (b.y - a.y) / maxf(b.x - a.x, 0.0001)
			return maxf(1.0 / sqrt(1.0 + g * g), 0.05)
	return 1.0


## Upper hull of the terrain along the line (and of the start and end heights):
## the straight segments she flies — diagonally up a cliff, along a plateau, down.
func _flight_profile(from: Vector2, y0: float, to: Vector2, y1: float) -> PackedVector2Array:
	const STEP: float = 0.5
	var length: float = from.distance_to(to)
	var pts: Array[Vector2] = [Vector2(0.0, y0)]
	var n: int = maxi(1, ceili(length / STEP))
	for k in range(1, n):
		var d: float = length * float(k) / float(n)
		var p: Vector2 = from.lerp(to, float(k) / float(n))
		pts.append(Vector2(d, terrain_data.get_height(p.x, p.y)))
	pts.append(Vector2(length, y1))
	var hull: PackedVector2Array = PackedVector2Array()
	for p in pts:
		while hull.size() >= 2:
			var a: Vector2 = hull[hull.size() - 2]
			var b: Vector2 = hull[hull.size() - 1]
			if (b - a).cross(p - a) >= 0.0:
				hull.remove_at(hull.size() - 1)   # b lies below the line a-p
			else:
				break
		hull.append(p)
	return hull


## Flight height over `p`: the hull at the distance travelled, lifted by up to
## `_flight_lift` in the middle of the flight (none at take-off and landing).
func _flight_height(p: Vector3) -> float:
	var d: float = clampf(Vector2(p.x - _flight_from.x, p.z - _flight_from.z).dot(_flight_dir),
		0.0, _flight_len)
	var h: float = _flight_hull[_flight_hull.size() - 1].y
	for k in range(1, _flight_hull.size()):
		var b: Vector2 = _flight_hull[k]
		if d <= b.x:
			var a: Vector2 = _flight_hull[k - 1]
			h = lerpf(a.y, b.y, (d - a.x) / maxf(b.x - a.x, 0.0001))
			break
	return h + minf(_flight_lift, minf(d, _flight_len - d) * 0.5)


## Up and away to `target` in one flight, `lift` metres above the ground, over buildings,
## trees and water alike: a beaten harpy leaves the field (campaign missions). False when she
## cannot fly or takes no orders now.
func fly_away_to(target: Vector3, lift: float) -> bool:
	if not _can_fly or terrain_data == null or nav_grid == null or not can_take_orders():
		return false
	order_move(target)
	var goal: Vector3 = nav_grid.cell_to_world(nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(target)))
	var length: float = _flat_dist(position, goal)
	if length < 1.0:
		return false
	_start_flight_route(goal, PackedVector2Array([Vector2(0.0, length)]))
	_flight_lift = lift
	_pending_target = Vector3.INF
	_set_state(State.MOVE)
	return true


func _end_flight() -> void:
	_flight_lift = Balance.HARPY_FLIGHT_LIFT
	_flight_len = 0.0
	_flight_hull = PackedVector2Array()
	_sync_soa_flags()


## A flight that ended in mid-air: she falls from where she is (the harpy takes no
## fall damage) and the throw's roll lands her. On the ground nothing happens.
func _drop_after_flight() -> void:
	_flight_drop = false
	if state == State.THROWN or state == State.DEAD or state == State.ROLL \
			or terrain_data == null:
		return
	if position.y > terrain_data.get_height(position.x, position.z) + 0.2:
		throw_airborne(Vector3(_flight_dir.x, 0.0, _flight_dir.y) * 1.0, 0, true)
	else:
		_snap_to_ground()


## True when this world XZ has no CELL — the next step would leave the disc.
##
## Deliberately NOT the same test as `TerrainData.has_ground()`, and the difference
## matters. `has_ground` is half a cell diagonal more generous, so a unit standing on
## the outer corner of the last walkable rim cell still has ground under it. Without
## two levels, a shove into that sliver stopped dead as if against the old invisible
## wall. So: LEAVING is decided per cell (is there anything to step onto?), FALLING
## per point (is there anything underneath?).
func _leaves_the_disc(x: float, z: float) -> bool:
	if terrain_data == null:
		return false
	return not terrain_data.in_disc(Vector2i(
		int(floor(x / TerrainData.CELL_SIZE)), int(floor(z / TerrainData.CELL_SIZE))))


## Went over the rim: out here there is no ground, so the unit falls into space.
##
## It dies IMMEDIATELY, at the rim, and only then keeps falling as a corpse. That
## ordering is deliberate: the mana bonus, the shaman's death cry and her respawn
## countdown all hang off `_die()`, and the player has to see and hear them happen
## where the unit went over — not three and a half seconds later, somewhere off
## screen. It also keeps the defeat check honest; a unit that is "alive" but
## unreachable in space for 30 s would stall the victory evaluation.
##
## Unlike drown(), the MOMENTUM is kept: the body sails on outwards and down.
func fall_into_void(velocity: Vector3 = Vector3.ZERO) -> void:
	if state == State.DEAD or is_tower_crew():
		return
	var v: Vector3 = velocity if velocity != Vector3.ZERO else _throw_velocity
	_knockback_remaining = Vector3.ZERO
	_throw_velocity = Vector3.ZERO
	_roll_init_speed = 0.0
	throw_carrier = null
	if renders_as_sprite():
		# MUST be set before _die(): _die() locks the corpse pose exactly once and
		# the per-tick dead path never refreshes the animation again.
		_falling_into_void = true
		_void_velocity = v
		_void_start_y = position.y
	health = 0
	_die()


## Where a body that went under right at the shoreline has to be nudged to:
## just far enough past the waterline to be IN the water, and no further.
##
## Water is defined by the sea-level threshold alone — there is no modelled
## depth, all water is equally "deep" — so this is a purely horizontal question.
## A unit that already drowns properly in the water is not moved at all, and a
## unit with no water within DROWN_DRAG_MAX stays where it fell rather than
## being yanked around. Called once per drowning: a handful of height samples.
func _water_entry_target(from: Vector3) -> Vector3:
	if terrain_data == null:
		return from
	# "Further into the sea" = downhill; at a shore that always points seawards.
	var dir: Vector3 = _downhill_vector()
	if dir.length_squared() < 0.000001:
		dir = _seaward_dir(from)
	if dir.length_squared() < 0.000001:
		return from
	dir = dir.normalized()
	if _past_waterline(from.x, from.z, dir):
		return from   # already properly in the water
	var step: float = DROWN_SHORE_MARGIN * 0.5
	var d: float = step
	while d <= DROWN_DRAG_MAX:
		var px: float = from.x + dir.x * d
		var pz: float = from.z + dir.z * d
		if _past_waterline(px, pz, dir):
			return Vector3(px, 0.0, pz)
		d += step
	return from


## Water here AND still water DROWN_SHORE_MARGIN further along `dir` — i.e. this
## spot lies behind the waterline rather than balancing on it.
func _past_waterline(x: float, z: float, dir: Vector3) -> bool:
	return _is_water_at(x, z) and _is_water_at(
		x + dir.x * DROWN_SHORE_MARGIN, z + dir.z * DROWN_SHORE_MARGIN)


## Fallback direction when the ground is flat: the lowest of eight probes.
func _seaward_dir(from: Vector3) -> Vector3:
	var best: Vector3 = Vector3.ZERO
	var best_h: float = INF
	for i in range(8):
		var a: float = TAU * float(i) / 8.0
		var dx: float = cos(a)
		var dz: float = sin(a)
		var h: float = terrain_data.get_height(
			from.x + dx * DROWN_DRAG_MAX, from.z + dz * DROWN_DRAG_MAX)
		if h < best_h:
			best_h = h
			best = Vector3(dx, 0.0, dz)
	return best


# --- Burning (7c lava) --------------------------------------------------------------

## Touching lava: instant contact damage, then the unit burns and scrambles
## around in panic for the whole burn (panic-immune units burn standing).
const LAVA_CONTACT_DAMAGE: int = Balance.LAVA_CONTACT_DAMAGE
const BURN_DURATION: float = Balance.BURN_DURATION
const BURN_TOTAL_DAMAGE: int = Balance.BURN_TOTAL_DAMAGE

var _burn_time: float = 0.0
var _burn_frac: float = 0.0


func is_burning() -> bool:
	return _burn_time > 0.0


## Damage per second while alight: the whole BURN_TOTAL_DAMAGE spread over
## BURN_DURATION (15/s — lethal to a brave). The FULL-GROWN golem overrides it
## with a trickle (2026-11-15; before that every golem did). The fire-resist buff caps it
## at the same trickle, but from OUTSIDE (effective_burn_dps) — a cap inside
## this virtual would be lost to every subclass that overrides it.
func burn_damage_per_second() -> float:
	return float(BURN_TOTAL_DAMAGE) / BURN_DURATION


## Damage a catapult stone's shock does to THIS unit when the impact lies
## `dist` metres (flat) from it. The golem overrides it: a direct hit hurts him
## more the bigger he is.
func siege_shock_damage(base: int, _dist: float) -> int:
	return base


## How far this unit's body reaches around its position for area hits that test
## a body rather than a point (catapult impact). 0 for man-sized units.
func body_hit_radius() -> float:
	return 0.0


## Radius of the hit circle that area spells and lava measure to (user spec 2026-12-22): the
## golem's body; 0 = the point she stands on, as for every man-sized unit and the vehicles.
func hit_radius() -> float:
	return 0.0


## How far the body can reach from its position (the coarse bound for body_covers).
func body_extent() -> float:
	return hit_radius()


## Does this unit's body cover the world point `at` (flat)? Lava contact asks this for the
## bodies larger than a point: golems (hit circle) and vehicles (hull rectangle).
func body_covers(at: Vector3) -> bool:
	var r: float = hit_radius()
	return r > 0.0 and Vector2(at.x - position.x, at.z - position.z).length_squared() <= r * r


## Damage a lightning bolt does to this unit (the golem takes double).
func lightning_damage(base: int) -> int:
	return base


## Size multiplier for the shared StatusFxRenderer flame (vehicles override).
func burn_fx_scale() -> float:
	return sprite_scale()   # foot units: the flame grows with the drawn body


## Flame anchor height; < 0 means "use the renderer's default".
func burn_fx_height() -> float:
	return -1.0


## Lava contact. Re-touching while already alight refreshes the burn instead
## of stacking it (and costs no second contact hit).
## `source` (optional, untyped): the object dealing the fire — subclasses that
## throttle fire per source (the fire ram's lives model) read its identity; the
## base ignores it.
func ignite(source_pos: Vector3, _source = null) -> void:
	if state == State.DEAD or at_mercy or is_tower_crew():
		return
	note_harm(_source)
	if damage_probe.is_valid():
		damage_probe.call(self, 0, _source)
	_clear_soa_hold()   # burn damage/panic re-assert need the object tick (C2)
	var fresh: bool = not is_burning()
	_burn_time = Weather.burn_duration()
	if fresh:
		_play_sfx(&"unit_burning", 200)
		take_damage(LAVA_CONTACT_DAMAGE)
		if state == State.DEAD:
			return
	if not is_fire_panic_immune():
		start_panic(source_pos, Weather.burn_duration())


## Seconds until lava may hurt this unit again, and how long the last contact still counts.
var _lava_wait: float = 0.0
var _lava_touch: float = 0.0


## Contact with molten lava (LavaSurge, LavaFlow, the volcano's vent), called at every contact
## check while it lasts (user spec 2026-12-22): one hit per Balance.LAVA_DAMAGE_INTERVAL, without
## a limit. The burn rests meanwhile (_tick_burning) and runs its full course afterwards.
## Fire resistance keeps its cap: the first touch costs the full hit, then its burn rate.
func lava_contact(source_pos: Vector3, source = null) -> void:
	if state == State.DEAD or is_tower_crew():
		return
	note_harm(source)
	if damage_probe.is_valid():
		damage_probe.call(self, 0, source)
	_clear_soa_hold()   # burn damage/panic re-assert need the object tick (C2)
	var fresh: bool = not is_burning()
	var due: bool = _lava_wait <= 0.0
	if due:
		# In a lasting contact the overshoot carries over: exactly one hit a second on average.
		_lava_wait = (_lava_wait if _lava_touch > 0.0 else 0.0) + Balance.LAVA_DAMAGE_INTERVAL
	_lava_touch = Balance.LAVA_TOUCH_GRACE
	_burn_time = Weather.burn_duration()
	if fresh:
		_play_sfx(&"unit_burning", 200)
	if due:
		var hit: int = lava_contact_damage()
		if not fresh and is_fire_resistant():
			hit = mini(hit, int(round(BUFF_FIRE_RESIST_DPS * Balance.LAVA_DAMAGE_INTERVAL)))
		take_damage(hit)
		if state == State.DEAD:
			return
	if not is_fire_panic_immune():
		start_panic(source_pos, Weather.burn_duration())


## Damage of one lava hit (the golem takes more).
func lava_contact_damage() -> int:
	return LAVA_CONTACT_DAMAGE


## Flame contact (fire ram): burn + panic exactly like lava, but WITHOUT the
## one-time contact hit — the ram's damage is the burn alone. Re-scorching
## refreshes the burn (no stacking). CrewedVehicle overrides this with a real
## ignite (wooden vehicles catch fire properly).
func scorch(source_pos: Vector3, _source = null) -> void:
	if state == State.DEAD or is_tower_crew():
		return
	note_harm(_source)
	if damage_probe.is_valid():
		damage_probe.call(self, 0, _source)
	_clear_soa_hold()   # burn damage/panic re-assert need the object tick (C2)
	if not is_burning():
		_play_sfx(&"unit_burning", 200)
	_burn_time = Weather.burn_duration()
	if not is_fire_panic_immune():
		start_panic(source_pos, Weather.burn_duration())


func _tick_burning(delta: float) -> void:
	if _burn_time <= 0.0 or state == State.DEAD:
		return
	_burn_time -= delta
	_lava_wait -= delta
	if _lava_touch > 0.0:
		_lava_touch -= delta   # standing in lava: its hits (lava_contact) instead of the burn
	else:
		_burn_frac += effective_burn_dps() * delta
	var whole: int = int(_burn_frac)
	if whole > 0:
		_burn_frac -= float(whole)
		take_damage(whole)
	# Invariant: burning ALWAYS panics (visible scramble). ignite()'s own
	# start_panic is refused while the unit is mid-air/tumbling — without this
	# re-assert such a unit finished its tumble, then burned standing around
	# and could even fight. Immune units (shaman) burn standing on purpose, and
	# so does anyone carrying the fire-resist buff.
	if _burn_time > 0.0 and state != State.PANIC and state != State.DEAD \
			and state != State.THROWN and state != State.ROLL \
			and not is_fire_panic_immune():
		start_panic(position, _burn_time)


## Landing: water kills instantly; building footprints are snapped out of;
## fall damage applies, then the momentum roll takes over.
func _land_from_throw(ground: float) -> void:
	var fall_damage: int = _throw_fall_damage if takes_fall_damage() else 0
	_throw_fall_damage = 0
	var momentum: Vector3 = Vector3(_throw_velocity.x, 0.0, _throw_velocity.z)
	_throw_velocity = Vector3.ZERO
	if terrain_data != null and ground <= TerrainData.SEA_LEVEL + WATER_EPS:
		drown()
		return
	if nav_grid != null:
		var cell: Vector2i = nav_grid.world_to_cell(position)
		if nav_grid.is_cell_blocked_by_building(cell):
			var near: Vector2i = nav_grid.nearest_walkable_cell(cell)
			if near.x >= 0:
				var wpos: Vector3 = nav_grid.cell_to_world(near)
				position.x = wpos.x
				position.z = wpos.z
	_snap_to_ground()
	if fall_damage > 0:
		# Der Aufprall ist kein Lufttreffer: waehrend dieses Aufrufs bleibt der
		# Zustand formal THROWN, also muss der Luftschrei ausgeschlossen werden.
		_landing_impact = true
		take_damage(fall_damage)
		_landing_impact = false
		if state == State.DEAD:
			return
	var land_key: StringName = land_sfx_key()
	if land_key != &"":
		_play_sfx(land_key, LAND_SFX_INTERVAL_MS)
	var roll_dur: float = _throw_roll_duration
	_throw_roll_duration = MINI_ROLL_DURATION
	start_roll(momentum, roll_dur, momentum.length())


# --- Panic (phase 6) --------------------------------------------------------------------

## Panics the unit (swarm effect): it flees in randomly changing directions
## away from `source_pos`, accepts no orders and does not fight back, until
## the effect runs out. Re-panicking refreshes the timer. Shamans are immune;
## thrown/rolling units finish their tumble first.
func start_panic(source_pos: Vector3, duration: float = PANIC_DURATION) -> void:
	if state == State.DEAD or state == State.THROWN or state == State.ROLL or at_mercy:
		return
	if rides_airborne():
		return   # deck passengers cannot scramble around at 12 m
	# Stationed tower crew NEVER panics (user report 2026-09-08). They are the
	# one in-building reserve that stays REGISTERED in the world (visible on the
	# platform), so the unfiltered radius queries of the swarm/firestorm find
	# them — but tick() gives them no world tick, so _tick_panic would never run
	# and _panic_time would sit at its start value FOREVER. Same class of trap as
	# the doomed ragdoll in HypnosisSpell.units_in_square (see hypnosis.gd).
	# Guarding here covers every source at once (swarm, firestorm, ignite,
	# scorch and the burn re-assert in _tick_burning).
	if garrison_housed:
		return
	if is_panic_immune():
		return
	panic_source = source_pos
	if state == State.PANIC:
		_clear_soa_hold()   # settle the held time BEFORE refreshing the timer
		_panic_time = maxf(_panic_time, duration)
		return
	_interrupt_for_recovery()
	converting_preacher = null
	conversion_progress = 0.0
	waypoint_queue.clear()
	_clear_path()
	hop_visual = false
	_panic_time = duration
	_panic_redirect = 0.0
	_set_state(State.PANIC)
	_play_sfx(&"unit_panic", 150)


func _tick_panic(delta: float) -> void:
	_panic_time -= delta
	if _panic_time <= 0.0:
		_clear_path()
		_finish_recovery()
		return
	# Only re-pick on the redirect timer — NOT when the path is empty. A flee
	# hop clamped short by a cliff (or blocked entirely) exhausts its path in a
	# frame; re-picking on `not _has_path()` then ran _pick_panic_target (with a
	# fresh PackedVector3Array) EVERY frame for every cliff-blocked panicker —
	# an allocation storm that lagged swarm casts near cliffs (phase 7i fix).
	_panic_redirect -= delta
	if _panic_redirect <= 0.0:
		_panic_redirect = PANIC_REDIRECT_INTERVAL + randf() * 0.3
		_pick_panic_target()
	if _has_path():
		_advance_path(delta)
		# C2 panic hold: the scramble hop is a plain one-point walk — the
		# kernel steps it and counts min(panic end, redirect) in the hold
		# value (entry parked in goal.x for the drop write-back). Burning
		# panickers keep their object tick (burn damage), via the entry gate.
		if state == State.PANIC and _has_path():
			_enter_soa_panic_hold()


## Short random flight hop, biased away from the panic source; clamped onto a
## walkable cell (direct waypoint, no A* — panic is headless scrambling).
func _pick_panic_target() -> void:
	var away: Vector3 = Vector3(
		position.x - panic_source.x, 0.0, position.z - panic_source.z)
	var base_angle: float
	if away.length_squared() > 0.01:
		base_angle = atan2(away.z, away.x)
	else:
		base_angle = randf() * TAU
	var angle: float = base_angle + randf_range(-1.2, 1.2)
	var dist: float = randf_range(2.0, 4.0)
	var target: Vector3
	if nav_grid != null:
		# March along the flee direction and stop before the first unwalkable
		# cell, so the straight (A*-less) panic hop never crosses a cliff/water
		# edge — panicking units used to clip up hard cliffs (phase 7i fix).
		target = _walkable_reach(Vector2(cos(angle), sin(angle)), dist)
	else:
		target = position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		if terrain_data != null:
			target.y = terrain_data.get_height(target.x, target.z)
	_path = PackedVector3Array([target])
	_path_index = 0


## Furthest point up to `max_dist` along `dir` (XZ unit vector) whose whole
## straight segment stays on walkable ground; falls back to the current
## position when even the first step is blocked. Y snapped to the terrain.
func _walkable_reach(dir: Vector2, max_dist: float) -> Vector3:
	var flat: Vector2 = Vector2(position.x, position.z)
	var reached: Vector2 = flat
	var step: float = 0.5
	var d: float = step
	while d <= max_dist:
		var p: Vector2 = flat + dir * d
		if not nav_grid.is_cell_walkable(nav_grid.world_to_cell(Vector3(p.x, 0.0, p.y))):
			break
		reached = p
		d += step
	var y: float = terrain_data.get_height(reached.x, reached.y) if terrain_data != null else 0.0
	return Vector3(reached.x, y, reached.y)


## Downhill direction at the current position; the vector length is the slope
## (rise per metre). ZERO without terrain.
func _downhill_vector() -> Vector3:
	if terrain_data == null:
		return Vector3.ZERO
	var e: float = 0.5
	var dx: float = terrain_data.get_height(position.x + e, position.z) \
		- terrain_data.get_height(position.x - e, position.z)
	var dz: float = terrain_data.get_height(position.x, position.z + e) \
		- terrain_data.get_height(position.x, position.z - e)
	return Vector3(-dx / (2.0 * e), 0.0, -dz / (2.0 * e))


# --- Regeneration & stars (phase 5d) ---------------------------------------------------

## Counts combat-free time and slowly heals past REGEN_DELAY. Rolling counts
## as combat.
func _tick_regen(delta: float) -> void:
	if state == State.DEAD:
		return
	if state == State.ROLL or state == State.THROWN:
		_no_combat_timer = 0.0
		return
	_no_combat_timer += delta
	if health >= max_health:
		return
	# The regeneration buff heals right through a fight — it is the ONE thing
	# that skips the out-of-combat delay (the fire ram's life regen does the
	# same for vehicles). The rate itself is unchanged.
	if _no_combat_timer < REGEN_DELAY and buff_mask & BUFF_REGEN == 0:
		return
	_regen_frac += REGEN_RATE * delta
	if _regen_frac >= 1.0:
		var heal: int = int(_regen_frac)
		_regen_frac -= float(heal)
		health = mini(health + heal, max_health)


## Circling stars = CRITICAL DAMAGE (below BADLY_HURT_FRAC of max health;
## HP itself is never shown). Burning has display priority and suppresses
## the stars; the siege engine's 1-HP convention never counts as hurt.
func has_stars() -> bool:
	return state != State.DEAD and renders_as_sprite() and not is_burning() \
		and health <= int(float(max_health) * BADLY_HURT_FRAC)


## Remaining health as a fraction in [0,1]. The maxi(max_health, 1) guard is the
## one from sidebar.gd; the same calculation was inlined in five places.
func health_fraction() -> float:
	return clampf(float(health) / float(maxi(max_health, 1)), 0.0, 1.0)


# --- Conversion (preacher, phase 5c) ----------------------------------------------

## Shamans and preachers can never be converted (original rule).
func is_conversion_immune() -> bool:
	return unit_kind() == &"shaman" or unit_kind() == &"preacher"


## Shamans are immune to the swarm's panic effect (phase 6, Shaman overrides).
## The panic-resist buff grants the same immunity — the DAMAGE of a swarm or a
## flame still lands, only the scramble is shrugged off.
func is_panic_immune() -> bool:
	return buff_mask & BUFF_PANIC_RESIST != 0


## Immune to the hypnosis spell (10k). Deliberately NOT is_conversion_immune():
## preachers are conversion-immune but hypnotizable (user spec). Only the shaman
## — and the golem, a construct nobody can lend (override).
func is_hypnosis_immune() -> bool:
	return unit_kind() == &"shaman"


## Pacified by an enemy preacher: stop everything and sit down. The conversion
## completes after `duration` seconds of uninterrupted channeling (_tick_sit).
## Returns false when this unit cannot be converted. Rolling, airborne and
## panicking units finish their tumble first (phase 7f roll hardening —
## a preacher must not yank a rolling unit into SIT mid-air).
func begin_conversion(preacher: Unit, duration: float,
		reach: float = Preacher.CONVERT_RANGE) -> bool:
	if state == State.DEAD or state == State.SIT or is_conversion_immune():
		return false
	if garrison_housed:
		return false   # tower crew are a protected reserve (phase 7h)
	if state == State.ROLL or state == State.THROWN or state == State.PANIC:
		return false
	if rides_airborne():
		return false   # airship passengers are out of a preacher's reach
	if _preach_disturbed_by_enemy_shaman(preacher):
		return false   # a fighting enemy shaman breaks the sermon (10i, part 2)
	# All sources (orders, automatic scans, towers and decks) share this gate.
	if preacher is Preacher and not preacher.reserve_sermon_target(self):
		return false
	# Conversion resistance: the preacher has to work on this one for
	# BUFF_CONVERT_DELAY seconds before it sits down at all. Checked AFTER every
	# other refusal and BEFORE the combat interrupt below — a mere warm-up must
	# not yet pull the target out of its fight.
	if is_conversion_resistant() and not _sermon_ready(preacher):
		return false
	reset_sermon()
	_on_combat_interrupt()
	_end_attack()
	waypoint_queue.clear()
	_clear_path()
	converting_preacher = preacher
	conversion_time = maxf(duration, 0.1)
	conversion_progress = 0.0
	conversion_reach = reach
	_set_state(State.SIT)
	return true


## Sitting under a preacher's spell: progress while the preacher keeps
## channeling in range; stand up when the spell breaks. If the preacher got
## drawn into a fight, the released units join in against him.
## Beaten, not killed (spare_life). In mid-air or tumbling it finishes that first; the script
## lets it kneel once it lies still.
func _beg_for_mercy() -> void:
	at_mercy = true
	health = 1
	_burn_time = 0.0
	_wake_idle_hold()
	_clear_soa_hold()
	_end_attack()
	_clear_building_target()
	_dissolve_own_group()   # whoever struck at it looks for somebody else
	clear_order_queue()
	_sync_soa_flags()
	kneel()


func kneel() -> void:
	if at_mercy and state != State.ROLL and state != State.THROWN and state != State.DEAD:
		_clear_path()
		_set_state(State.SIT)


## It may go: it takes orders again, and still nobody lays hands on it.
func rise_from_mercy() -> void:
	if at_mercy and state == State.SIT:
		_set_state(State.IDLE)


func strike_down(attacker = null) -> void:
	at_mercy = false
	spare_life = false
	_sync_soa_flags()
	take_damage(maxi(health, 1), attacker)


func _tick_sit(delta: float) -> void:
	if at_mercy:
		return
	var p = converting_preacher
	if p == null or not is_instance_valid(p) or p.state == State.DEAD:
		_stand_up(false)
		return
	if p.state == State.ATTACK:
		_stand_up(true)   # the preacher is fighting -> trance broken
		return
	if _preach_disturbed_by_enemy_shaman(p):
		# A fighting enemy shaman nearby breaks the sermon (10i, part 2).
		# _stand_up nulls conversion_progress: the progress is lost, as intended.
		_stand_up(false)
		return
	# Channeling either on the ground (CAST) or stationed on a tower platform /
	# airship deck (the station tick keeps station_channeling alive).
	var channeling: bool = p.state == State.CAST \
		or (p.station_channeling
			and (p.state == State.GARRISON or p.state == State.CREW))
	if not channeling \
			or _flat_dist(position, p.position) > conversion_reach * 1.3:
		_stand_up(false)
		return
	conversion_progress += delta
	if conversion_progress >= conversion_time and p.tribe != null:
		convert_to_tribe(p.tribe)


## True when an ENEMY shaman is fighting within PREACHER_SHAMAN_DISTURB_RANGE of
## `preacher`. Populous rule: her presence in a brawl breaks the sermon — and it
## breaks it for EVERY preacher in her radius, not just the one she attacks (the
## explicit case from the spec: she attacks preacher A, preacher B must not be
## able to carry on either).
##
## Deliberately NOT a grid query: there is exactly one shaman per tribe and
## Tribe.shaman is a direct pointer, so this is O(#tribes) — 2 to 4 iterations
## with one distance check each. Cheaper than any get_units_in_radius call, which
## matters because _tick_sit runs per sitting unit per tick (SIT has no SoA hold).
## No throttle on purpose: 300 sitting units x 4 tribes is 1200 distance checks a
## tick, which disappears next to the existing per-unit work, and a timer would
## make the disturbance unreliable.
##
## The distance is measured to the PREACHER, not to the victim. Both sit within
## conversion_reach (5 m) of each other, but code and test have to use the same
## reference or a 6 m radius test passes by accident.
func _preach_disturbed_by_enemy_shaman(preacher: Unit) -> bool:
	if preacher == null or not is_instance_valid(preacher):
		return false
	if path_service == null:
		return false   # bare tests without a manager: no tribe list to ask
	for t in path_service.tribes:
		if t == null or t.id == preacher.tribe_id:
			continue
		var sh: Unit = t.shaman
		if sh == null or not is_instance_valid(sh) or sh.state == State.DEAD:
			continue
		# "Fighting" = she is striking, or somebody is meleeing her. _in_melee
		# alone would be too narrow: it flickers per tick, and the sermon would
		# carry on between two blows.
		if sh.state != State.ATTACK and sh.melee_attackers.is_empty():
			continue
		if _flat_dist(sh.position, preacher.position) \
				<= Balance.PREACHER_SHAMAN_DISTURB_RANGE:
			return true
	return false


## A firewarrior's fireball hit interrupts the conversion: the progress is
## lost and the unit stands back up (combatants re-aggro on their own).
func reset_conversion() -> void:
	if state != State.SIT or at_mercy:
		return
	conversion_progress = 0.0
	_stand_up(false)


## Leaves SIT. A duel with the preacher comes first; otherwise the unit RESUMES
## a building assault it was pulled out of (begin_conversion ends the unit
## fight but deliberately keeps attack_building, exactly like a stumble does —
## see _resume_after_stumble). Without this a brave whose sermon was broken
## stood next to the tower for good: braves are no combatants, so their idle
## tick re-engages nothing, and they took no orders while sitting either
## (user report 2026-09-05: braves at a preacher tower that never converted
## and never did anything else again).
func _stand_up(fight_preacher: bool) -> void:
	var p = converting_preacher
	converting_preacher = null
	conversion_progress = 0.0
	reset_sermon()   # a broken-off sermon costs the resistant unit's warm-up too
	_set_state(State.IDLE)
	if fight_preacher and p != null and is_instance_valid(p) and p.state != State.DEAD:
		_begin_attack(p)
		return
	if _building_target_valid() and attack_building.is_attackable():
		_set_state(State.ATTACK)


## Switches this unit to `new_tribe` (conversion complete): tribe lists are
## re-hung, colour follows via the converted signal (UnitManager -> renderer),
## running orders are gone and everyone attacking it drops the (now friendly)
## target.
func convert_to_tribe(new_tribe: Tribe) -> void:
	route_end_action = Callable()   # the old owner's plans do not travel along
	order_queue.clear()
	leave_crew()   # a converted crew member no longer serves the old engine
	reset_sermon()
	if tribe != null:
		tribe.remove_unit(self)
	tribe_id = new_tribe.id
	new_tribe.add_unit(self)
	converting_preacher = null
	conversion_progress = 0.0
	last_attacker = null
	_end_attack()
	_clear_building_target()
	_dissolve_own_group()   # everyone fighting the (now friendly) unit retargets
	selected = false
	# NICHT aus einem laufenden Sturz reissen: ein rollender/fliegender Koerper
	# muss seine Bewegung beenden duerfen, weil erst _end_roll bzw. die Landung
	# den aufgeschobenen Tod vollstreckt. Ein Zustandswechsel nach IDLE liess
	# einen `doomed` Ragdoll ewig weiterleben (Nutzerreport 2026-09-02: der
	# brennende Hypnotisierte, der keinen Schaden nahm, nicht angegriffen wurde
	# und allein 100 Einheiten erledigte) — der doomed-Kurzschluss in tick()
	# ueberspringt danach Brand, Hypnose-Ablauf und Regeneration fuer immer.
	if state != State.ROLL and state != State.THROWN:
		_set_state(State.IDLE)
	# A preacher's conversion is FINAL and beats a running hypnosis (10k): the
	# unit belongs to the preacher's tribe now, so the timer must not drag it back.
	_hypnosis_time = 0.0
	_hypnosis_origin = null
	converted.emit(self)


# --- Hypnosis (spell 12, phase 10k) -----------------------------------------------

## Seconds of enemy control left, and the tribe the unit falls back to. Unlike
## convert_to_tribe the switch is TEMPORARY and remembers where it came from.
var _hypnosis_time: float = 0.0
var _hypnosis_origin: Tribe = null


func is_hypnotized() -> bool:
	return _hypnosis_time > 0.0


## Remaining seconds of foreign control (0 when not hypnotized) — read by the UI.
func hypnosis_remaining() -> float:
	return maxf(_hypnosis_time, 0.0)


## Puts this unit under `new_tribe`'s control for `duration` seconds. Returns
## false when it cannot be hypnotized.
##
## The tribe switch is DELIBERATELY the full one (convert_to_tribe): population,
## mana production and selection all move to the controller. That is the user's
## decision — hypnotizing a tribe's last units ends it, and it keeps the
## implementation free of a second membership list and of special cases in
## population(), mana_rate() and the victory check.
##
## Only the SHAMAN is immune (user spec). Preachers are NOT — unlike a preacher's
## conversion, where they are (is_conversion_immune).
func hypnotize(new_tribe: Tribe, duration: float) -> bool:
	if new_tribe == null or state == State.DEAD:
		return false
	if is_hypnosis_immune():
		return false
	if garrison_housed:
		return false   # tower crew are a protected reserve (7h), like conversion
	if doomed:
		# Ein Koerper, der seinen toedlichen Treffer schon hat, ist kein
		# Anhaenger, den man leihen kann — er spielt nur noch seinen Sturz aus.
		return false
	if new_tribe.id == tribe_id and not is_hypnotized():
		return false   # own units cannot be hypnotized
	# Re-hypnotizing refreshes the timer and may change the controller, but the
	# ORIGIN stays the tribe the unit really belongs to.
	var origin: Tribe = _hypnosis_origin if is_hypnotized() else tribe
	convert_to_tribe(new_tribe)          # clears _hypnosis_* — set them after
	_hypnosis_origin = origin
	_hypnosis_time = maxf(duration, 0.0)
	_wake_idle_hold()   # the countdown runs in the object tick
	return true


## Counts the control down and hands the unit back. Called from the state tick.
func _tick_hypnosis(delta: float) -> void:
	if _hypnosis_time <= 0.0:
		return
	_hypnosis_time -= delta
	if _hypnosis_time > 0.0:
		return
	_hypnosis_time = 0.0
	var origin: Tribe = _hypnosis_origin
	_hypnosis_origin = null
	# The origin tribe is gone (it may have fallen BECAUSE of this hypnosis):
	# handing the unit back to a dead tribe would strand it, so the switch
	# becomes permanent.
	if origin == null or origin.eliminated:
		return
	convert_to_tribe(origin)


# --- Buffs (generic effect system) -------------------------------------------------

## Timed unit effects. First user are the technician's vehicle auras, but all
## five effects are deliberately generic so later spells can hand them out.
##
## Design decisions worth knowing before touching this:
##  * ONE bit per effect, read straight out of `buff_mask` — no Dictionary in
##    the hot paths (melee_damage, _tick_regen, is_panic_immune, _tick_burning).
##  * TWO sources per bit, kept apart: a timed grant (spell) counts down, an
##    AURA (the technician aboard a vehicle) has no timer at all and is simply
##    re-stated every tick by its holder. An expiring spell therefore cannot
##    cancel a running aura, and an aura cannot leak: the moment its holder
##    stops stating it, it is gone.
##  * Countdowns, not absolute times. Almost every test ticks units directly
##    (unit.tick(0.1)) instead of driving a UnitManager, so a shared clock would
##    stand still there — and a static one would leak across the whole suite.
##    The price is the SoA hold: a unit the flat kernel holds gets no tick(), so
##    the six _enter_soa_* gates refuse to hold a unit with buff work pending,
##    exactly as they already do for `_burn_time`.
const BUFF_FIRE_RESIST: int = 1 << 0
const BUFF_CONVERT_RESIST: int = 1 << 1
const BUFF_PANIC_RESIST: int = 1 << 2
const BUFF_REGEN: int = 1 << 3
const BUFF_STRENGTH: int = 1 << 4
const BUFF_COUNT: int = 5
const BUFF_ALL: int = (1 << BUFF_COUNT) - 1

const BUFF_FIRE_RESIST_DPS: float = Balance.BUFF_FIRE_RESIST_DPS_CAP
const BUFF_STRENGTH_MULT: float = Balance.BUFF_STRENGTH_MULT
const BUFF_CONVERT_DELAY: float = Balance.BUFF_CONVERT_RESIST_DELAY
const BUFF_SERMON_GRACE: float = Balance.BUFF_CONVERT_RESIST_GRACE

## Effective mask = _buff_aura | _buff_timed, kept redundantly so the hot paths
## read ONE field instead of or-ing two.
var buff_mask: int = 0
var _buff_aura: int = 0
var _buff_timed: int = 0
## Remaining seconds per bit index, allocated LAZILY on the first timed grant —
## a unit that never sees a spell pays nothing for this.
var _buff_time: PackedFloat32Array = PackedFloat32Array()
## Strength stacks per source plus the cached factor 1.5^(aura + timed): the
## multiplier is recomputed on CHANGE, so melee_damage and the fireball read a
## plain float instead of calling pow() per hit.
var _strength_aura: int = 0
var _strength_timed: int = 0
var _strength_mult: float = 1.0

## Conversion-resistance warm-up, held on the TARGET because only the target
## sees all four begin_conversion callers (ground, ordered, tower, deck). The
## first preacher to start takes the slot; a second one has to wait until the
## incumbent gives up, otherwise two preachers would reset each other every
## scan and the unit would be unconvertible.
var _sermon_preacher = null   # untyped: the preacher may be freed
## Allocated only for contested warm-ups. Preacher validates the reverse links.
var _sermon_waiters = null
var _sermon_progress: float = 0.0
var _sermon_idle: float = 0.0


## True while `bit` (exactly ONE bit) is active, from either source.
func has_buff(bit: int) -> bool:
	return buff_mask & bit != 0


## Any buff at all — the overlay glyph's question.
func has_any_buff() -> bool:
	return buff_mask != 0


## Stack count. Only BUFF_STRENGTH really stacks; the others answer 1 or 0.
func buff_stacks(bit: int) -> int:
	if bit == BUFF_STRENGTH:
		return _strength_aura + _strength_timed
	return 1 if buff_mask & bit != 0 else 0


## Seconds left on a TIMED grant (0 for a pure aura). UI and tests only.
func buff_remaining(bit: int) -> float:
	var slot: int = buff_slot(bit)
	if slot < 0 or _buff_timed & bit == 0 or slot >= _buff_time.size():
		return 0.0
	return maxf(_buff_time[slot], 0.0)


## Slot index of a buff bit (1 -> 0, 2 -> 1, 4 -> 2 ...); -1 for a non-bit.
## Projectile damage after the friendly-fire cut (user spec 2026-12-12): a
## catapult or crossbow-flak hit on a unit of the shooter's own tribe deals
## FRIENDLY_PROJECTILE_DAMAGE_MULT of it, rounded up. `own` = same tribe.
static func projectile_damage(amount: int, own: bool) -> int:
	if not own:
		return amount
	return ceili(float(amount) * Balance.FRIENDLY_PROJECTILE_DAMAGE_MULT)


static func buff_slot(bit: int) -> int:
	match bit:
		BUFF_FIRE_RESIST: return 0
		BUFF_CONVERT_RESIST: return 1
		BUFF_PANIC_RESIST: return 2
		BUFF_REGEN: return 3
		BUFF_STRENGTH: return 4
	return -1


## Grants one TIMED buff (a spell). Refreshing keeps the LONGER time instead of
## stacking it, the same rule as ignite()/start_panic(). `stack` only means
## something for BUFF_STRENGTH: true adds a stack, false sets it to one.
## Returns false when the buff cannot land (dead, ragdoll, unknown bit).
func apply_buff(bit: int, duration: float, stack: bool = false) -> bool:
	var slot: int = buff_slot(bit)
	if slot < 0 or duration <= 0.0 or state == State.DEAD or doomed:
		return false
	if _buff_time.size() < BUFF_COUNT:
		_buff_time.resize(BUFF_COUNT)
	var running: bool = _buff_timed & bit != 0
	_buff_time[slot] = maxf(_buff_time[slot], duration) if running else duration
	_buff_timed |= bit
	if bit == BUFF_STRENGTH:
		_strength_timed = (_strength_timed + 1) if (stack and running) else maxi(_strength_timed, 1)
	_refresh_buff_state()
	# A timed buff needs the object tick to count down — the flat kernel would
	# freeze it (same reason ignite() drops the hold).
	_clear_soa_hold()
	return true


## AURA grant with REPLACE semantics: `mask` is the COMPLETE set of bits this
## unit's holder currently grants and `strength_stacks` its stack count. No
## timer, idempotent, cheap to call every tick — and the moment the holder
## stops calling it with the bit set (or calls set_aura_buffs(0)), it is gone.
func set_aura_buffs(mask: int, strength_stacks: int = 0) -> void:
	mask &= BUFF_ALL
	var stacks: int = maxi(strength_stacks, 0) if mask & BUFF_STRENGTH != 0 else 0
	if mask == _buff_aura and stacks == _strength_aura:
		return   # nothing changed: the common case, tick after tick
	_buff_aura = mask
	_strength_aura = stacks
	_refresh_buff_state()
	if mask != 0:
		_clear_soa_hold()


## Ends one buff completely (timed AND aura share of it).
func remove_buff(bit: int) -> void:
	if buff_mask & bit == 0:
		return
	var slot: int = buff_slot(bit)
	if slot >= 0 and slot < _buff_time.size():
		_buff_time[slot] = 0.0
	_buff_timed &= ~bit
	_buff_aura &= ~bit
	if bit == BUFF_STRENGTH:
		_strength_timed = 0
		_strength_aura = 0
	_refresh_buff_state()


## Wipes every buff and the sermon warm-up (death, tribe switch, test teardown).
func clear_buffs() -> void:
	_buff_timed = 0
	_buff_aura = 0
	_strength_timed = 0
	_strength_aura = 0
	if not _buff_time.is_empty():
		_buff_time.fill(0.0)
	_refresh_buff_state()
	reset_sermon()


## Recomputes the effective mask and the cached strength factor. The ONE place
## that writes buff_mask.
func _refresh_buff_state() -> void:
	buff_mask = _buff_aura | _buff_timed
	var stacks: int = _strength_aura + _strength_timed
	if buff_mask & BUFF_STRENGTH == 0 or stacks <= 0:
		_strength_mult = 1.0
	else:
		_strength_mult = pow(BUFF_STRENGTH_MULT, float(stacks))


## Damage multiplier from buffs. ONE entry point for melee AND ranged: melee_damage
## scales with it and the firewarrior's fireball takes it along at launch.
## Deliberately NOT folded into melee_strength() — warrior and shaman override
## that virtual with a constant and would swallow the buff.
func attack_multiplier() -> float:
	return _strength_mult


## Burn damage per second after buffs: the unit's own rate (overridden by the
## golem) capped by fire resistance. The cap sits here and not in the virtual
## burn_damage_per_second(), for the same reason as above.
func effective_burn_dps() -> float:
	var dps: float = burn_damage_per_second()
	return minf(dps, BUFF_FIRE_RESIST_DPS) if buff_mask & BUFF_FIRE_RESIST != 0 else dps


## Does fire hurt this unit at most BUFF_FIRE_RESIST_DPS a second (the buff; the dragon maid)?
func is_fire_resistant() -> bool:
	return buff_mask & BUFF_FIRE_RESIST != 0


## Must a preacher work on this unit for BUFF_CONVERT_DELAY seconds before it sits down (the
## buff; by nature the Hirschkrieger)?
func is_conversion_resistant() -> bool:
	return buff_mask & BUFF_CONVERT_RESIST != 0


## True when FIRE must not panic this unit. Deliberately separate from
## is_panic_immune(): fire resistance calms the flames, an insect swarm still
## scares its bearer.
func is_fire_panic_immune() -> bool:
	return buff_mask & BUFF_FIRE_RESIST != 0 or is_panic_immune()


## Does this unit need its object tick because of buffs? Asked by all six
## _enter_soa_* gates, exactly like `_burn_time > 0.0` next to it.
##  * a timed buff has to count down — held, it would never expire;
##  * a sermon warm-up has to count up and lapse;
##  * REGENERATION even as a pure aura: healing "through a fight" is worthless
##    if the fight is precisely when the melee hold takes _tick_regen away;
##  * a running HYPNOSIS (2026-12-11): _tick_hypnosis counts down in the object
##    tick only. Before, only the idle hold refused it, so a hypnotized unit that
##    walked or fought sat in the kernel 96-99 % of its ticks and stayed under
##    control for 12 to 60 minutes instead of 30 s (tests/diag_hypnosis_duration.gd).
func _has_pending_buff_work() -> bool:
	return _buff_timed != 0 or _sermon_preacher != null \
		or buff_mask & BUFF_REGEN != 0 or _hypnosis_time > 0.0


## Counts timed buffs down and lets the sermon warm-up lapse. Early-out like
## _tick_hypnosis: without buff work the call costs one comparison.
func _tick_buffs(delta: float) -> void:
	if _buff_timed != 0:
		var still: int = 0
		for i in BUFF_COUNT:
			var bit: int = 1 << i
			if _buff_timed & bit == 0:
				continue
			_buff_time[i] -= delta
			if _buff_time[i] > 0.0:
				still |= bit
			else:
				_buff_time[i] = 0.0
				if bit == BUFF_STRENGTH:
					_strength_timed = 0
		if still != _buff_timed:
			_buff_timed = still
			_refresh_buff_state()
	if _sermon_preacher == null:
		return
	# The warm-up runs on the TARGET's own clock: every attempt clears the idle
	# timer. Once the preacher fights, even the short grace period ends.
	var p = _sermon_preacher
	if not is_instance_valid(p) or p.state == State.DEAD or p.state == State.ATTACK:
		reset_sermon()
		return
	_sermon_idle += delta
	if _sermon_idle > BUFF_SERMON_GRACE:
		reset_sermon()   # sermon broken off: the slot is free again
		return
	_sermon_progress += delta


## Forgets a running sermon warm-up (conversion started, unit stood up, tribe
## switched, holder died).
func reset_sermon() -> void:
	_sermon_preacher = null
	_sermon_waiters = null
	_sermon_progress = 0.0
	_sermon_idle = 0.0


## True while `preacher` is still preaching this unit down but it has not sat
## yet — the tower and deck preachers ask this so they keep their chant
## animation and sound running through the warm-up.
func sermon_warming_for(preacher) -> bool:
	return preacher != null and _sermon_preacher == preacher


## Gate in front of begin_conversion for is_conversion_resistant(). The first preacher
## to start takes the slot and has to keep at it for BUFF_CONVERT_DELAY seconds;
## a competing preacher is turned away meanwhile (without the incumbent rule two
## of them would reset each other every scan and the unit could never be taken).
func _sermon_ready(preacher) -> bool:
	var inc = _sermon_preacher
	if inc != null and (not is_instance_valid(inc) or inc.state == State.DEAD):
		inc = null
	if inc != null and inc != preacher:
		return false
	if inc == null:
		_sermon_preacher = preacher
		_sermon_progress = 0.0
		_clear_soa_hold()   # the warm-up counts in the object tick
	_sermon_idle = 0.0
	return _sermon_progress >= BUFF_CONVERT_DELAY


# --- Siege crew (phase 7f) ---------------------------------------------------------

## Assigns this unit to a vehicle's crew (right-click on the vehicle, the
## workshop's auto-manning or the AI). The VEHICLE decides who may crew it
## (accepts_crew_unit — ground vehicles refuse the shaman, the airship takes
## everyone) and validates tribe/capacity; refused assignments are ignored.
func order_crew(engine) -> void:
	if not can_take_orders():
		return
	if engine == null or not is_instance_valid(engine) or engine.state == State.DEAD:
		return
	if not engine.accepts_crew_unit(self):
		return
	if siege_engine == engine and state == State.CREW:
		return
	route_end_action = Callable()
	clear_order_queue()
	_on_combat_interrupt()
	_end_attack()
	if not engine.add_crew(self):
		return
	leave_crew(engine)   # drop a previous engine's slot (keep the new one)
	siege_engine = engine
	siege_boarded = false
	_sync_soa_flags()
	waypoint_queue.clear()
	_clear_path()
	_set_state(State.CREW)


## Drops the crew membership (new order, conversion, death). `except` keeps
## a just-joined engine untouched when switching engines.
func leave_crew(except = null) -> void:
	var engine = siege_engine
	siege_engine = null
	siege_boarded = false
	_sync_soa_flags()   # no longer seated: separation applies again
	station_channeling = false
	crew_action_anim = &""
	# THE funnel every crew exit passes through (order, conversion, ragdoll,
	# death, prune, capture): the vehicle's aura ends here, no matter the path.
	set_aura_buffs(0)
	if engine != null and engine != except and is_instance_valid(engine):
		engine.remove_crew(self)
	if state == State.CREW:
		_clear_path()
		_set_state(State.IDLE)


## Walks to (and holds) the side slot the engine assigned. Boarding is flagged
## on first contact; the engine's tick handles ownership, leash and re-summons
## after self-defence fights. While following, the crew moves at the ENGINE's
## speed (with a small lag boost) so it glides in lockstep and shows the walk
## animation — a faster crew used to dash-and-wait, which looked like the
## crew teleporting alongside (user feedback).
func _tick_crew(delta: float) -> void:
	var engine = siege_engine
	if engine == null or not is_instance_valid(engine) or engine.state == State.DEAD:
		leave_crew()
		return
	# Not yet aboard: walk over to board — at the crew member's own speed.
	if not siege_boarded:
		if _flat_dist(position, engine.position) <= engine.board_range:
			engine.on_crew_boarded(self)
			if siege_engine != engine:
				return   # boarding was refused (enemy took it meanwhile)
		else:
			_crew_walking = true
			_approach(engine.position, delta)
			return
	# Deck vehicle (airship): ride pinned to the deck slot at altitude — no
	# ground glide, no Y snap (the vehicle carries the passenger).
	if engine.crew_rides_on_deck():
		position = engine.crew_slot_position(self)
		_sync_soa_pos()   # pinned at deck height, no ground snap
		if engine.facing.length_squared() > 0.000001:
			facing = engine.facing
		_crew_walking = false
		return
	# Boarded: keep the side slot, gliding at the engine's speed.
	var slot: Vector3 = engine.crew_slot_position(self)
	var flat: Vector2 = Vector2(position.x, position.z)
	var flat_slot: Vector2 = Vector2(slot.x, slot.z)
	var to: Vector2 = flat_slot - flat
	var d: float = to.length()
	if d <= 0.08:
		_crew_walking = false
		if engine.facing.length_squared() > 0.000001:
			facing = engine.facing   # stand aligned with the vehicle
		_snap_to_ground()
		return
	_crew_walking = true
	facing = Vector3(to.x, 0.0, to.y).normalized()
	# Engine speed keeps formation smooth; a boost recovers from turns/boarding.
	var spd: float = engine.speed if d < 1.2 else engine.speed * 2.0
	var step: float = minf(spd * delta, d)
	var nxt: Vector2 = flat + to.normalized() * step
	position.x = nxt.x
	position.z = nxt.y
	_snap_to_ground()


## Idle combatants scan for a nearby enemy (throttled) and engage it.
## Deliberately NOTHING else here — this is the hottest per-unit path with
## thousands idle. The 7b idle features (idle_seconds for regrouping, the
## brave's small guard scan) run in the UnitManager's sliced regroup pass.
func _tick_idle(delta: float) -> void:
	if _is_combatant() and _engage_on_sight(delta):
		return
	_enter_soa_idle_hold()


# --- Idle hold (perf 2026-12-07) ---------------------------------------------------

## Longest stretch an idle unit spends without an object tick (seconds). Its scan
## cadence (TARGET_SEARCH_INTERVAL) is shorter for combatants and wins there.
const IDLE_HOLD_SPAN: float = 0.5


## Opt-in per class: only units whose IDLE object tick does nothing but the enemy
## scan and the per-tick helpers (whose guards the entry checks) may be held.
## Golems, vehicles, preacher and shaman have their own idle work.
func _idle_hold_ok() -> bool:
	return false


## Parks an idle unit in the kernel (UnitManager.HOLD_IDLE) — an idle crowd of
## 1500 cost ~10 ms per tick in object ticks that did nothing (Inselreich late
## game). Refused while anything still needs the per-tick object code.
func _enter_soa_idle_hold() -> void:
	var i: int = _idx
	if i < 0 or state != State.IDLE or not _idle_hold_ok():
		return
	if _burn_time > 0.0 or _knockback_remaining != Vector3.ZERO \
			or _has_pending_buff_work() or _hypnosis_time > 0.0 \
			or health < max_health or not order_queue.is_empty() \
			or route_end_action.is_valid() or _busy_with_task():
		return
	var span: float = IDLE_HOLD_SPAN
	if _is_combatant():
		span = minf(span, _target_search_timer)
	if span <= 0.0:
		return
	_soa_hold[i] = span
	_soa_mode[i] = UnitManager.HOLD_IDLE
	_soa_scan[i] = -1.0
	_soa_goal[i] = Vector3(span, 0.0, 0.0)
	_soa_kb[i] = knockback_accum


## Held time of an idle hold, handed back to the object timers it skipped.
func _settle_idle_hold(elapsed: float) -> void:
	_target_search_timer -= elapsed
	_no_combat_timer += elapsed


## Event that gives an idle-held unit object work while it stays IDLE (damage,
## a timed buff, hypnosis, a queued order): back to the object tick now. Other
## holds are left alone — they have their own drop rules.
func _wake_idle_hold() -> void:
	var i: int = _idx
	if i >= 0 and _soa_hold.size() > i and _soa_hold[i] >= 0.0 \
			and _soa_mode[i] == UnitManager.HOLD_IDLE:
		_clear_soa_hold()


## Throttled enemy scan + engage; used from IDLE and while marching (MOVE,
## attack-move). Returns true when the unit switched into a fight.
func _engage_on_sight(delta: float) -> bool:
	if not _due_to_scan(delta):
		return false
	return _try_engage_unit() or _try_engage_building()


## Shared by the first sighting, retargeting and interruptions of a siege.
## Self-defence against an active attacker takes precedence over this scan.
func _try_engage_unit() -> bool:
	var enemy: Unit = _scan_for_enemy(aggro_radius())
	if enemy == null:
		return false
	_begin_attack(enemy)
	return true


## Pursues the current target and strikes it when in range. The combat-group
## binding (phase 8.2) decides the role: attackers hold a ring slot on the
## defender, the defender brawls its opponent directly (no slot needed — the
## pair IS the fight), waiters hold the second row until a slot frees. Bound
## fighters run NO enemy scans (the group is the target binding) — only the
## second row keeps its throttled look for a fight with room.
func _tick_attack(delta: float) -> void:
	# A converted target became friendly mid-fight -> drop it (or fall back to a
	# building assault, phase 7g). Same for a target that left the live world
	# (admitted into a building) or became a protected reserve.
	if not _unit_target_attackable(attack_target) or attack_target.tribe_id == tribe_id:
		_tick_no_unit_target(delta)
		return
	if _breaks_off_vs_sitting(attack_target):
		return
	if attack_target._flight_len > 0.0 and not _is_ranged():
		# The harpy in flight (2026-12-12): out of reach for melee.
		_retarget_or_idle()
		return
	var target: Unit = attack_target
	var g = combat_group
	# (Re)bind when the group link is missing or stale (target switched, the
	# group dissolved, direct set_path interference, ...).
	if g == null or (g.defender != self and g.defender != target):
		_bind_to_fight(target, true)
		g = combat_group
	_combat_waiting = false
	if g != null and g.defender == target and g.attacker_index(self) < 0:
		# Second row: hold the waiting ring; a throttled scan may find a fight
		# with a free seat instead (nearest group with room / fresh 1v1).
		_in_melee = false
		_combat_waiting = true
		if _due_to_scan(delta):
			var alt: Unit = _scan_for_enemy(aggro_radius())
			if alt != null and alt != target \
					and _melee_engage_cost(alt) < MAX_MELEE_ATTACKERS:
				_begin_attack(alt)
				return
		var wait_centre: Vector3 = _wait_center(target)
		var wait_dest: Vector3 = _wait_near(target, delta, wait_centre)
		# C2 wait hold: the second row has nothing to decide until its next
		# scan — the kernel keeps watch (target liveness, ring band, scan
		# cadence); a slot promotion clears the hold directly
		# (CombatGroup.promote_waiters). BOTH waiter situations go to the
		# kernel: standing settled in the band, and walking to the ring point.
		# Measured 2026-08-02 (plans/08e): the old gate compared to the
		# DEFENDER although the ring centres on the anchor (which trails by up
		# to 2x the wait radius), and it only ever covered the standing case —
		# in the stress battle 213 of ~225 waiters are permanently closing up
		# (the second row does not fit inside the ring) and paid a full object
		# tick every single tick.
		if state == State.ATTACK and attack_target == target:
			if wait_dest == Vector3.INF:
				_enter_soa_wait_hold(maxf(_target_search_timer, 0.0), wait_centre)
			else:
				_enter_soa_wait_hold(maxf(_target_search_timer, 0.0), wait_dest,
					UnitManager.HOLD_WAIT_WALK)
		return
	var dist: float = reach_dist_to(target)
	if dist > MELEE_RANGE:
		_in_melee = false
		var dest: Vector3 = target.position
		if g != null and g.defender == target:
			var slot: int = g.attacker_index(self)
			if slot >= 0:
				dest = target.melee_slot_position(slot)
		if not _melee_reachable(target) or not _approach(dest, delta):
			# Unreachable (A* failed, e.g. an enemy up on a cliff): remember it
			# briefly and disengage instead of running into the wall (phase 8.2).
			_mark_target_unreachable(target)
			_retarget_or_idle()
			return
		_face_point(target.position)
		# C2.4 chase hold: the kernel walks the pursuit. Planned-path leg
		# (goal = target position now: dest is target + a constant slot
		# offset, so target drift equals the object's re-plan check) or —
		# inside COMBAT_DIRECT_RANGE — the direct step at the slot position
		# (goal = the slot OFFSET; per-step walkability via the flat nav map).
		if state == State.ATTACK and attack_target == target:
			if dist > COMBAT_DIRECT_RANGE:
				if _has_path() and _combat_goal != Vector3.INF:
					_enter_soa_path_hold(UnitManager.HOLD_CHASE,
						_path[_path_index], target.position)
			elif nav_grid != null:
				_enter_soa_direct_hold(dest - target.position)
		return
	# In range: stand still, face the target and strike on cooldown.
	_in_melee = true
	if _has_path():
		_clear_path()
	_face_point(target.position)
	_attack_cooldown -= delta
	if _attack_cooldown <= 0.0:
		_attack_cooldown = ATTACK_COOLDOWN
		_do_strike(target)
	# Stable melee hold (Stufe C2, plans/08e): waiting out the cooldown in
	# range is the most common ATTACK situation — hand it to the manager's
	# flat kernel; the object tick resumes on strike/any change. The strike
	# above may have killed/rolled the target or retargeted us — re-validate.
	if _attack_cooldown > 0.0 and state == State.ATTACK \
			and attack_target == target and is_instance_valid(target) \
			and target.state != State.DEAD:
		_enter_soa_hold()


## Rolls an attack kind and applies its (strength-scaled) damage to the target.
func _do_strike(target: Unit) -> void:
	var kind: StringName = _roll_attack_kind()
	# Each kind has its own animation; restart it so the swing lands with the
	# hit (the punch/kick/shove cycles are tuned to ATTACK_COOLDOWN).
	attack_anim = kind_to_anim(kind)
	anim_base_name = attack_anim
	anim_start_ms = Time.get_ticks_msec()
	_no_combat_timer = 0.0   # dealing damage also blocks regeneration
	var at: Vector3 = target.position
	target._take_melee_hit(melee_damage(kind), self)
	if kind == &"shove" and is_instance_valid(target) and target.state != State.DEAD:
		_apply_shove(target)
	# Animals in the brawl take the blow as well (plans/10p stage 2: melee splash).
	AnimalHarm.damage_in_radius(at, MELEE_RANGE, melee_damage(kind), self)
	_emit_combat_hit(kind)


## Only direct blows. A projectile can name the very same attacker as its source.
func _take_melee_hit(amount: int, attacker: Unit) -> void:
	take_damage(amount, attacker)


## A shove always shifts the target slightly (the brawl moves around — the
## attackers close up on their ring slots automatically) and sometimes knocks
## it over into a very short roll, even on flat ground; on a slope the roll
## then follows the fall line downhill.
func _apply_shove(target: Unit) -> void:
	var dir: Vector3 = Vector3(
		target.position.x - position.x, 0.0, target.position.z - position.z)
	if dir.length_squared() < 0.000001:
		dir = facing
	target.displace(dir, SHOVE_DISPLACE)
	if randf() < SHOVE_ROLL_CHANCE:
		target.start_roll(dir, MINI_ROLL_DURATION)


## Plays a file-based one-shot at the unit's position via the AudioManager.
## Guarded like _emit_combat_hit: absent in headless tests without autoloads.
func _play_sfx(name: StringName, min_interval_ms: int = 0) -> void:
	if not _audio_checked:
		_audio_checked = true
		if is_inside_tree():
			_audio_node = get_node_or_null("/root/AudioManager")
	if _audio_node != null:
		_audio_node.play_sfx(name, position, min_interval_ms)


## Emits the hit on the Events bus (CombatAudio plays a matching sound).
## Guarded: absent in headless tests without autoloads.
func _emit_combat_hit(kind: StringName) -> void:
	if not _events_checked:
		_events_checked = true
		if is_inside_tree():
			_events_node = get_node_or_null("/root/Events")
	if _events_node != null:
		_events_node.combat_hit.emit(kind, position)


## Animation base for an attack kind (the anim names match the kinds).
static func kind_to_anim(kind: StringName) -> StringName:
	match kind:
		&"kick":
			return &"kick"
		&"shove":
			return &"shove"
		_:
			return &"punch"


## Picks punch / kick / shove for this strike. Shoves are rare (rarer still for
## the warrior); kicks are uncommon; most strikes are punches. Both
## probabilities are per-unit overridable (_shove_chance / _kick_chance); the
## remainder always falls back to a punch.
func _roll_attack_kind() -> StringName:
	var r: float = randf()
	if r < _shove_chance():
		return &"shove"
	if r < _shove_chance() + _kick_chance():
		return &"kick"
	return &"punch"


## Base (unscaled) damage for an attack kind. Pure + static so it is testable.
static func attack_base_damage(kind: StringName) -> int:
	match kind:
		&"kick":
			return MELEE_KICK
		&"shove":
			return MELEE_SHOVE
		_:
			return MELEE_PUNCH


## Damage this unit deals with the given attack kind (base * melee_strength()).
## Buffs multiply on top of the per-kind strength, so subclass overrides of
## melee_strength() stay untouched.
func melee_damage(kind: StringName) -> int:
	return int(round(float(attack_base_damage(kind)) * melee_strength()
		* _strength_mult))


# --- Target selection & slots -------------------------------------------------

## Starts (or switches to) meleeing `enemy`. Releases any previous slot and lets
## the current activity clean up (Brave releases worker claims).
func _begin_attack(enemy: Unit) -> void:
	if not can_take_orders():
		return   # a sitting (pacified) unit cannot be sent into a fight
	if enemy == null or not is_instance_valid(enemy) or enemy.state == State.DEAD:
		return
	# Never lock onto a non-targetable unit (a siege engine / a garrisoned tower
	# crew): attackers go for the crew instead, so a stray scan must not leave
	# them swinging at the vehicle for no damage. The only exception is a
	# catapult bombarding another vehicle (_may_target_vehicle) — and never a
	# NEUTRAL one (no active crew): neutral vehicles are nobody's target
	# (2026-09-06). `enemy` is a CrewedVehicle whenever _may_target_vehicle is true.
	if not enemy.is_targetable() \
			and not (_may_target_vehicle(enemy) and enemy.auto_attackable()):
		return
	# Airborne targets (airship deck crew, whirled units) are out of reach for
	# melee — only ranged attacks can touch them.
	if enemy.is_airborne() and not _is_ranged():
		return
	if attack_target == enemy:
		if state != State.ATTACK:
			_set_state(State.ATTACK)
		return
	garrison_target = null   # a fresh fight abandons a pending garrison approach
	man_hut_manual = false
	route_end_action = Callable()
	_on_combat_interrupt()
	_end_attack()
	attack_target = enemy
	_sync_soa_target()
	# Weapon cooldown: wiped only for a FRESH engagement (so an ordered attack
	# or an idle unit that spots an enemy strikes without an arbitrary delay).
	# A retarget while ALREADY fighting keeps it — a target that dies is not a
	# reloaded weapon. Wiping it there gave every unit a free extra shot per
	# kill or target switch, and since in mass the target dies well inside the
	# cooldown, firewarriors sustained a MEASURED 1.44x fire rate (0.963
	# instead of 0.667 shots/s per head) — the "gatling mode" of the user
	# report. State is still ATTACK on every retarget path (_on_target_died,
	# _retarget_or_idle, the firewarrior's threat/priest switch, the second
	# row's swap), and IDLE/MOVE/PANIC on every fresh one.
	if state != State.ATTACK:
		_attack_cooldown = 0.0
	_combat_goal = Vector3.INF
	# Melee units bind into the target's fight right away (pairing rules);
	# ranged units fire without a group seat and only brawl via
	# request_melee_slot when someone closes in.
	if not _is_ranged():
		_bind_to_fight(enemy, true)
	_set_state(State.ATTACK)


# --- Hunting and attacking animals (plans/10p stage 3) ----------------------------------

## The animal this unit chases (State.HUNT, right-click on an animal); null otherwise.
## Animals are nobody's automatic target: no combat group, no SoA hold, no aggro scan.
var hunt_animal: Animal = null:
	set(value):
		if value == hunt_animal:
			return
		if hunt_animal != null:
			hunt_animal.hunters -= 1
		hunt_animal = value
		if value != null:
			value.hunters += 1
## The quarry's herd when it was picked (a killed animal leaves its herd at once).
var _hunt_herd: int = -1
## Where the quarry was last seen; it slipped into the fog: walk there, then give up.
var _hunt_last_seen: Vector3 = Vector3.INF
var _hunt_repath: float = 0.0
## In reach and striking / walking (animation only).
var _hunt_striking: bool = false
var _hunt_walking: bool = false
## The hunt is a defence (_defend_hunt): afterwards the unit goes on with what it was doing.
var _hunt_defends: bool = false


## Whether this unit takes an attack order on an animal (user spec 2026-12-21: every unit
## with an attack). Units whose attack is not built for animals yet say no and simply
## walk to the click (golems and vehicles: plans/10p stage 3b).
func can_hunt_animals() -> bool:
	return true


## Right-click on an animal: chase it and strike it with the normal attack. Braves hunt it
## and bring the prey home (Brave); everyone else just kills it (no meat). Returns false
## when the unit cannot take it.
func order_attack_animal(a: Animal) -> bool:
	if a == null or not a.is_alive() or a.is_corpse() or a.guide or not can_hunt_animals():
		return false
	if not _clear_orders_for_hunt():
		return false
	_begin_hunt(a)
	return true


## A hunt order replaces whatever the unit was doing. False when it takes no orders.
func _clear_orders_for_hunt() -> bool:
	if not _leave_building_for_order() or not can_take_orders():
		return false
	clear_order_queue()
	_on_combat_interrupt()
	_end_attack()
	_clear_building_target()
	garrison_target = null
	route_end_action = Callable()
	waypoint_queue.clear()
	_clear_path()
	if state == State.HUNT:
		_clear_hunt()
	return true


func _begin_hunt(a: Animal) -> void:
	hunt_animal = a
	_hunt_herd = a.herd
	_hunt_last_seen = a.position
	_hunt_repath = 0.0
	_hunt_striking = false
	_hunt_walking = false
	if state != State.HUNT:
		_attack_cooldown = 0.0
	_set_state(State.HUNT)


## True while a hunt is under way; leaving HUNT then clears it.
func _hunt_active() -> bool:
	return hunt_animal != null or _hunt_goes_on()


## Brave: carrying a killed animal home, or an area hunt between two animals.
func _hunt_goes_on() -> bool:
	return false


func _clear_hunt() -> void:
	hunt_animal = null
	_hunt_herd = -1
	_hunt_last_seen = Vector3.INF
	_hunt_striking = false
	_hunt_walking = false
	_hunt_defends = false
	_on_hunt_cleared()


## Hook: the hunt is over (Brave drops its prey: it is lost, never left lying).
func _on_hunt_cleared() -> void:
	pass


## Ends the hunt and stands idle; after a defence on to the building it was attacking or the
## goal it was marching to (crew: idle, the vehicle calls it back, _resummon_crew).
func _end_hunt() -> void:
	var resume: bool = _hunt_defends
	_clear_hunt()
	if _has_path():
		_clear_path()
	if state != State.HUNT:
		return
	if resume and _building_target_valid():
		_set_state(State.ATTACK)
	elif resume and not waypoint_queue.is_empty():
		_start_path_to(waypoint_queue[0])
	else:
		_set_state(State.IDLE)


## A plague animal attacks this unit: it is an enemy like any other (user spec 2026-12-28).
## `bitten`: a blow fell; false: it is still on its way. Same rules as against units
## (_maybe_retaliate): idle, on an attack-move or attacking a building it fights back and then
## goes on; fleeing only after every FLEE_RETALIATE_HITS-th bite; busy workers keep working and
## whoever has a target already keeps it. A vehicle's crew fires at the animal as it comes
## (CrewedVehicle.fires_at_attacker); the bitten member fights by hand, as against units, and
## when the vehicle cannot fire at it the others help him (crew_helps_against).
func defend_against_animal(a: Animal, bitten: bool) -> void:
	if a == null or not a.is_alive() or rides_airborne() \
			or (attack_target != null and is_instance_valid(attack_target)):
		return
	match state:
		State.IDLE:
			order_attack_animal(a)
		State.CREW:
			if not is_crew_seated():
				return
			var fires: bool = siege_engine.fires_at_attacker(a)
			if bitten:
				_defend_hunt(a)
				if not fires:
					siege_engine.crew_helps_against(a)
		State.ATTACK:
			if _building_target_valid():
				_defend_hunt(a)
		State.MOVE:
			if move_aggressive:
				_defend_hunt(a)
			elif bitten:
				_flee_hits += 1
				if _flee_hits >= FLEE_RETALIATE_HITS:
					_flee_hits = 0
					_defend_hunt(a)


## Turns on `a` without dropping the route, the building target or the seat in a crew.
func _defend_hunt(a: Animal) -> void:
	if not can_hunt_animals() or not can_take_orders():
		return
	_on_combat_interrupt()
	_end_attack()
	_clear_path()
	_begin_hunt(a)
	_hunt_defends = true


func _tick_hunt(delta: float) -> void:
	var a: Animal = hunt_animal
	if a == null:
		_end_hunt()
		return
	if _hunt_busy(delta):
		return
	if not a.is_alive() or a.is_corpse():
		_on_hunt_quarry_gone()
		return
	_hunt_striking = false
	# In sight, or near enough to follow its trail through the fog: a sprinting deer gets
	# more than 20 m ahead, twice the sight of a brave (2026-12-21: with fog no hunt succeeded).
	if _flat_dist(position, a.position) <= Balance.HUNT_TRACK_RADIUS \
			or AnimalHarm.visible_to(tribe_id, a.position):
		_hunt_last_seen = a.position
	else:
		# Lost in the fog: to the last spot it was seen, then give up.
		if _flat_dist(position, _hunt_last_seen) <= ARRIVE_EPS * 2.0 \
				or not _hunt_walk(_hunt_last_seen, delta):
			_on_hunt_lost()
		return
	var flying: bool = a.state == Animal.State.FLY
	if _flat_dist(position, a.position) > _hunt_reach() or (flying and not _is_ranged()):
		# Out of reach, or in the air above a melee fighter: follow underneath.
		if not _hunt_walk(a.position, delta):
			_on_hunt_lost()
		return
	_hunt_walking = false
	if _has_path():
		_clear_path()
	_face_point(a.position)
	_hunt_in_reach(a, delta)


## Hook: the unit cannot act on the hunt this tick (a golem's blow on its way, a vehicle
## without its crew — which ends the hunt itself). True = skip the tick. Crew defending itself
## lets go before it strays off its vehicle (CREW_LEASH: it would lose its seat).
func _hunt_busy(_delta: float) -> bool:
	if is_crew_seated() and hunt_animal != null \
			and _flat_dist(hunt_animal.position, siege_engine.position) > Balance.SIEGE_CREW_LEASH - 2.0:
		_end_hunt()
		return true
	return false


## In reach and facing the quarry: strike on the cooldown. Golems and vehicles fire their
## own weapon here (plans/10p stage 3b).
func _hunt_in_reach(a: Animal, delta: float) -> void:
	_hunt_striking = true
	_attack_cooldown -= delta
	if _attack_cooldown <= 0.0:
		_attack_cooldown = _hunt_cooldown()
		anim_start_ms = Time.get_ticks_msec()
		if _hunt_strike(a):
			_on_hunt_kill(a)


## Steps toward `dest`: straight while the line is clear, otherwise along a path planned
## at most every HUNT_REPATH_INTERVAL. False when no way leads there.
func _hunt_walk(dest: Vector3, delta: float) -> bool:
	_hunt_walking = true
	if AnimalHarm.line_free(position, dest):
		if _has_path():
			_clear_path()
		_step_toward(dest, delta)
		return true
	_hunt_repath -= delta
	if not _has_path() or _hunt_repath <= 0.0:
		_hunt_repath = Balance.HUNT_REPATH_INTERVAL
		if not _plan_path_to(dest, true):
			return false
	if _advance_path(delta):
		_clear_path()
	return true


## How close the unit must be to strike (flat metres).
func _hunt_reach() -> float:
	return Balance.HUNT_MELEE_REACH


func _hunt_cooldown() -> float:
	return ATTACK_COOLDOWN


## One blow with the normal melee attack (punch, kick or shove: their damage, no shove
## push). Returns true when it killed the animal.
func _hunt_strike(a: Animal) -> bool:
	var kind: StringName = _roll_attack_kind()
	attack_anim = kind_to_anim(kind)
	anim_base_name = attack_anim
	_no_combat_timer = 0.0
	_emit_combat_hit(kind)
	return AnimalHarm.hurt(a, melee_damage(kind), self, position)


## Hook: this unit's blow killed the quarry. Military and everyone else stop (no meat).
func _on_hunt_kill(_a: Animal) -> void:
	_end_hunt()


## Hook: the quarry got away (out of sight and off the trail, or no way leads to it).
func _on_hunt_lost() -> void:
	_end_hunt()


## Hook: the quarry died by another hand (or fire, a fall ...). Default: stop.
func _on_hunt_quarry_gone() -> void:
	_end_hunt()


## Public order entry used by TribeCommands.order_attack (UI + AI). Marks the
## target as ORDERED so ranged units stick to it instead of auto-retargeting.
func order_attack(enemy: Unit) -> void:
	if not _leave_building_for_order():
		return
	clear_order_queue()
	_begin_attack(enemy)
	if attack_target == enemy:
		_target_ordered = true


## Whether this unit may attack a non-targetable vehicle directly. Only a
## catapult may bombard another catapult (its shot's splash hits the crew);
## every other unit targets the crew, never the vehicle. The siege engine
## overrides this.
func _may_target_vehicle(_enemy: Unit) -> bool:
	return false


# --- Building assault (phase 7g) ----------------------------------------------

## Untyped (freed-safe): true while our building target is a live enemy building.
func _building_target_valid() -> bool:
	return attack_building != null and is_instance_valid(attack_building) \
		and attack_building.health > 0 and attack_building.tribe_id != tribe_id


## Explicit order (right-click, AI, TribeCommands) to assault an enemy building.
## Every unit type accepts it (braves storm only on this explicit order); the
## route is cleared. Firewarriors bombard, everyone else storms the entrance.
func order_attack_building(building) -> void:
	if building == null or not is_instance_valid(building) or building.health <= 0:
		return
	if state == State.RAID and raiding_building == building:
		return   # already inside this very building, demolishing: stay
	if not _leave_building_for_order():
		return
	if building.tribe_id == tribe_id or not can_take_orders():
		return
	if not building.is_attackable():
		return   # e.g. the reincarnation site — units cannot assault it
	_on_combat_interrupt()
	clear_order_queue()
	_end_attack()
	waypoint_queue.clear()
	attack_building = building
	_set_state(State.ATTACK)


## Auto-engage a building found by the idle / attack-move scan: keeps the
## pending route (attack-move resumes after the building falls).
func _begin_attack_building(building) -> void:
	if not can_take_orders():
		return
	_on_combat_interrupt()
	_end_attack()
	attack_building = building
	_set_state(State.ATTACK)


func _clear_building_target() -> void:
	attack_building = null


## Throttled lowest-priority scan: engage the nearest enemy building within the
## (slightly larger) building-engage radius. Only reached when no enemy unit was
## found in the normal aggro radius (units always take priority).
func _try_engage_building() -> bool:
	var b = _scan_for_enemy_building(maxf(aggro_radius(), BUILDING_ENGAGE_RADIUS))
	if b == null:
		return false
	_begin_attack_building(b)
	return true


## Nearest living enemy building within `radius` (null without a manager /
## in bare tests). Iteration is capped like the unit scan (hot-path rule).
## Perf (2026-12-07, Inselreich late game): every idle combatant runs this four
## times a second over ALL buildings of the map. The distance is therefore tested
## FIRST, on the flat footprint centre (no height lookup) — the raider/island
## checks below cost about a microsecond per building and used to run for every
## building on the map, 135 us per scan at 130 buildings.
func _scan_for_enemy_building(radius: float):
	if building_manager == null or (tribe != null and tribe.holds_fire):
		return null
	var best = null
	var best_d: float = radius
	var checked: int = 0
	var ranged: bool = _is_ranged()
	var cs: float = TerrainData.CELL_SIZE
	var px: float = position.x
	var pz: float = position.z
	var all: Array[Building] = building_manager.buildings
	for bi in building_manager.building_indices_near(position, radius):
		var b = all[bi]   # untyped: freed-safe until is_instance_valid below
		if not is_instance_valid(b) or b.tribe_id == tribe_id or b.health <= 0:
			continue
		var bdx: float = (float(b.cell.x) + float(b.footprint.x) * 0.5) * cs - px
		var bdz: float = (float(b.cell.y) + float(b.footprint.y) * 0.5) * cs - pz
		if bdx * bdx + bdz * bdz > best_d * best_d:
			continue
		if not b.is_attackable():
			continue   # e.g. the reincarnation site — only spells/catapults harm it
		# Melee raiders skip a building with no room left (all raider slots taken)
		# so overflow units do not keep re-targeting a full building; firewarriors
		# bombard from range and are unaffected by the raider cap.
		if not ranged and not b.has_raider_room():
			continue
		# ... nor one whose door it cannot walk to (other island): it would only
		# pick it up, fail the path and drop it again (bug 2026-11-23).
		if not ranged and not b.worker_can_reach(position):
			continue
		checked += 1
		if checked > SCAN_MAX_CANDIDATES:
			break
		var d: float = sqrt(bdx * bdx + bdz * bdz)   # = _flat_dist(b.center_world(), position)
		if d <= best_d:
			best_d = d
			best = b
	return best


## No live unit target in ATTACK: fall back to the (lowest-priority) building
## assault, else re-target / idle. While sieging, an enemy unit that comes into
## aggro still takes precedence (buildings are always last).
func _tick_no_unit_target(delta: float) -> void:
	if attack_target != null:
		_end_attack()   # clear a stale/dead unit target and its slot
	if _building_target_valid():
		if _is_combatant() and _due_to_scan(delta) and _try_engage_unit():
			return
		_assault_building(delta)
		return
	_clear_building_target()
	_retarget_or_idle()


## Assault dispatch: firewarriors bombard from range, everyone else storms in.
func _assault_building(delta: float) -> void:
	if _is_ranged():
		_bombard_building(attack_building, delta)
	else:
		_storm_building(attack_building, delta)


## Melee raider. #2 (harder to raze): the entrance must be CLEAR of enemies
## before anyone demolishes — a live defender / ejected occupant near the door
## is fought first (preacher: converted). Only when clear does the unit enter as
## a raider (removed from the world, demolishing inside). Entry is ONLY through
## the entrance (RAID_ENTER_RANGE) — units path around the footprint to the door
## rather than clipping in through the nearest wall. When the building is FULL
## the unit gives up (idle / resume attack-move) instead of standing around.
func _storm_building(building, delta: float) -> void:
	var foe: Unit = building.nearest_entrance_threat()
	if foe != null:
		_engage_assault_foe(foe)   # clear the doorway first (keeps attack_building)
		return
	# The walkable approach point, not the raw entrance cell (bug 2026-11-23: a
	# door in the water or against a slope was never within RAID_ENTER_RANGE).
	var entrance: Vector3 = building.raid_entry_point()
	if _flat_dist(position, entrance) > RAID_ENTER_RANGE:
		_in_melee = false
		if not _approach(entrance, delta):
			# No path to the door at all (another island, walled in): give the
			# building up instead of walking on the spot forever.
			_clear_building_target()
			_retarget_or_idle()
			return
		_face_point(entrance)
		return
	if not building.has_raider_room():
		_clear_building_target()
		_retarget_or_idle()
		return
	building.begin_storm()   # throw occupants out (once) -> they become threats
	foe = building.nearest_entrance_threat()
	if foe != null:
		_engage_assault_foe(foe)   # fight the just-ejected occupants before entering
		return
	_in_melee = false
	building.admit_raider(self)   # entrance clear + room -> demolish inside


## Engages a threat encountered while assaulting a building. attack_building is
## preserved, so once the threat is cleared the assault resumes (via
## _retarget_or_idle). The preacher overrides this to CONVERT convertible foes.
func _engage_assault_foe(foe: Unit) -> void:
	_begin_attack(foe)


## Ranged building bombardment (firewarrior override). Base units do not bombard
## buildings.
func _bombard_building(_building, _delta: float) -> void:
	pass


## Enters `building` as a melee raider: already removed from the world by the
## building, so just settle the state (stops ticking until ejected/collapse).
func enter_building_as_raider(building) -> void:
	raiding_building = building
	attack_building = null
	waypoint_queue.clear()
	_clear_path()
	selected = false
	_set_state(State.RAID)


## Steps back out at `pos` (the building re-registered the unit). When a valid
## enemy `building` is given (ejected to fight a threat), the unit RESUMES the
## assault (fight the threat, then re-enter when clear); otherwise — the building
## collapsed — it goes idle.
func exit_building_as_raider(pos: Vector3, building = null) -> void:
	raiding_building = null
	position = pos
	_snap_to_ground()
	if building != null and is_instance_valid(building) and building.health > 0 \
			and building.tribe_id != tribe_id and building.is_attackable():
		attack_building = building
		_set_state(State.ATTACK)
	else:
		_set_state(State.IDLE)


# --- Watchtower garrison (phase 7h) -------------------------------------------

## True for units that may man a watchtower: combat units and the shaman, never
## braves or siege engines.
func can_garrison() -> bool:
	return _is_combatant() or unit_kind() == &"shaman"


## Orders the unit to garrison an own watchtower: it walks to the entrance and
## is admitted (up to the tower's crew capacity). Rejected for braves/siege, a
## foreign or unusable/full tower, or while the unit is beyond control.
func order_garrison(tower) -> void:
	if not can_take_orders() or not can_garrison():
		return
	if tower == null or not is_instance_valid(tower) or tower.health <= 0:
		return
	if tower.tribe_id != tribe_id or not tower.is_usable() or not tower.has_crew_room():
		return
	route_end_action = Callable()
	clear_order_queue()
	_on_combat_interrupt()
	_end_attack()
	_clear_building_target()
	waypoint_queue.clear()
	_clear_path()
	garrison_target = tower
	garrison_reached = false
	man_hut_manual = false
	_set_state(State.GARRISON)


## Walks to the tower entrance and waits there to be admitted. The tower does
## the actual admission on ITS tick (see Watchtower._admit_arrived_crew), so the
## live units list is never mutated from inside the unit loop. Gives up (idle)
## when the tower is gone / unusable / full.
func _tick_garrison(delta: float) -> void:
	var t = garrison_target
	if t == null or not is_instance_valid(t) or t.health <= 0 \
			or not t.is_usable() or t.tribe_id != tribe_id:
		garrison_target = null
		garrison_reached = false
		man_hut_manual = false
		_set_state(State.IDLE)
		return
	# Head for the door but count as "arrived" once anywhere at the building
	# (within interact_range of the centre): the direct-step approach can be
	# blocked by the footprint corner right at the entrance, which used to leave
	# the unit oscillating just outside the strict entrance range forever.
	if _flat_dist(position, t.center_world()) > t.interact_range():
		garrison_reached = false
		_in_melee = false
		_approach(t.entrance_world(), delta)
		_face_point(t.center_world())
		return
	if not t.has_crew_room():
		garrison_target = null
		garrison_reached = false
		man_hut_manual = false
		_set_state(State.IDLE)
		return
	if _has_path():
		_clear_path()
	_face_point(t.center_world())
	garrison_reached = true   # wait here; the tower admits us on its tick


## Called by the tower when admitted: the unit STAYS in the world (visible on
## the platform, rendered/animated by the renderer) but stops its own tick — the
## tower drives its position, facing, animation and ranged fire. It becomes a
## protected reserve (non-targetable, immune to the separation push, no orders).
func enter_garrison(tower, slot_pos: Vector3) -> void:
	garrison_target = tower
	garrison_housed = true
	# Extinguish an incoming burn, including any pending lava contact.
	_burn_time = 0.0
	_burn_frac = 0.0
	_lava_touch = 0.0
	_lava_wait = 0.0
	garrison_reached = false
	push_immune = true
	station_channeling = false
	waypoint_queue.clear()
	_clear_path()
	_end_attack()
	_clear_building_target()
	_dissolve_own_group()   # a protected reserve is no fight target (phase 8.2)
	selected = false
	position = slot_pos
	_sync_soa_pos()
	_sync_soa_flags()   # non-targetable + push-immune reserve
	anim_base_name = &"idle"
	anim_start_ms = Time.get_ticks_msec()
	_set_state(State.GARRISON)


## Released from the tower (ejection / storm / damage / destruction): back to a
## normal world unit, go idle. The tower repositions it on the ground first.
func leave_garrison() -> void:
	garrison_target = null
	garrison_housed = false
	garrison_reached = false
	man_hut_manual = false
	push_immune = false
	station_channeling = false
	_sync_soa_flags()   # targetable/pushable again
	if state == State.GARRISON:
		_clear_path()
		_set_state(State.IDLE)


## Orders a BRAVE to man an own hut as production crew (phase 7i): it walks to
## the entrance (reusing the garrison approach) and the hut admits it. Rejected
## for non-braves, a foreign/unusable/full hut, or while beyond control.
func order_man_hut(hut, manual: bool = false) -> void:
	if unit_kind() != &"brave" or not can_take_orders():
		return
	if hut == null or not is_instance_valid(hut) or hut.health <= 0:
		return
	if hut.tribe_id != tribe_id or not hut.is_usable() or not hut.has_crew_room():
		return
	route_end_action = Callable()
	clear_order_queue()
	_on_combat_interrupt()
	_end_attack()
	_clear_building_target()
	waypoint_queue.clear()
	_clear_path()
	garrison_target = hut
	garrison_reached = false
	man_hut_manual = manual
	_set_state(State.GARRISON)


## Called by a hut when admitted as crew: like a garrison, but the hut also
## removes the brave from the world (hidden reserve). It keeps counting toward
## population; reuses the garrison_housed machinery (leave_garrison releases it).
func enter_hut(hut) -> void:
	garrison_target = hut
	garrison_housed = true
	garrison_reached = false
	push_immune = true
	_sync_soa_flags()
	waypoint_queue.clear()
	_clear_path()
	_end_attack()
	_clear_building_target()
	selected = false
	_set_state(State.GARRISON)


## Clears our attack and releases our seat in the fight (attacker/waiter; a
## freed slot is back-filled from the second row). A DEFENDER keeps its group
## on _end_attack — the group is the others' fight against us and only
## dissolves when we die, convert or leave the world.
func _end_attack() -> void:
	_clear_soa_hold()
	_leave_combat_group()
	attack_target = null
	_retaliation_source = null
	_sync_soa_target()
	_target_ordered = false
	_in_melee = false
	_combat_waiting = false
	_combat_goal = Vector3.INF


## Our target died: drop it and (combatants) look for another; braves go idle.
func _on_target_died(target) -> void:
	if attack_target != target:
		return
	_clear_soa_hold()
	attack_target = null
	_sync_soa_target()
	_in_melee = false
	_combat_goal = Vector3.INF
	_retarget_or_idle()


func _retarget_or_idle() -> void:
	_end_attack()
	# Self-defence continuity: someone is still meleeing US — fight the nearest
	# of our own group's attackers (no scan; the fight stays in the group).
	var own = combat_group
	if own != null and own.defender == self:
		var foe = own.nearest_attacker(position)
		if foe != null:
			_begin_attack(foe)
			return
	if _is_combatant() and _try_engage_unit():
		return
	# No enemy unit left: keep sieging a targeted building (phase 7g) before
	# giving up. Buildings are always the lowest-priority target.
	if _building_target_valid():
		_set_state(State.ATTACK)
		return
	# Combat over: resume a pending (attack-)move to its destination instead of
	# stopping where the fight ended — an attack-move must carry on to its
	# target point once the area is clear (applies to every unit).
	if not waypoint_queue.is_empty():
		_start_path_to(waypoint_queue[0])
		return
	_set_state(State.IDLE)


## While a target is being converted (sitting), attackers break off — only a
## SIT_ATTACK_CONTINUE_CHANCE roll (once per attacker per sitting spell) keeps
## one fighting. Returns true when the attack was dropped.
func _breaks_off_vs_sitting(target: Unit) -> bool:
	if target.state != State.SIT:
		if _sit_decision_target == target:
			_sit_decision_target = null   # target stood up: fresh roll next time
		return false
	if _sit_decision_target == target:
		return false   # already rolled "keep fighting" for this spell
	if randf() < SIT_ATTACK_CONTINUE_CHANCE:
		_sit_decision_target = target
		return false
	_retarget_or_idle()
	return true


## A hit can start a counterattack and knock us down in the very same tick.
## Release the melee slot now. A throw, landing roll and burn panic can chain.
func _interrupt_for_recovery() -> void:
	var source = _retaliation_source
	_on_combat_interrupt()
	_end_attack()
	if is_instance_valid(source):
		_retaliation_source = source


func _finish_recovery() -> void:
	var source = _retaliation_source   # may have been freed
	_retaliation_source = null
	_set_state(State.IDLE)
	if state == State.IDLE and not at_mercy and is_instance_valid(source):
		_maybe_retaliate(source)


## Braves fight back when hit (from idle/moving only — busy workers keep working);
## combatants already have a target, so this is mostly a brave hook. FLEEING
## units (passive move) only fall back into the fight after every
## FLEE_RETALIATE_HITS-th melee hit — escaping a brawl usually works, but a
## cornered unit sometimes has to defend itself.
func _maybe_retaliate(attacker) -> void:
	if attacker == null or not is_instance_valid(attacker) or not (attacker is Unit) \
			or attacker.state == State.DEAD:
		return   # spell nodes (lava, fireball) are no one to fight back against
	if attacker.tribe_id == tribe_id:
		return   # friendly fire (e.g. a rescue fireball) is not retaliated
	if attack_target != null and is_instance_valid(attack_target):
		if attacker == attack_target or attacker == attack_target.siege_engine:
			_retaliation_source = attacker
		return
	if rides_airborne():
		return   # deck passengers never leave the airship; it returns fire itself
	# Ranged hits must not pull a crew member away from a ground vehicle,
	# even when a knockdown temporarily replaces the CREW state.
	if is_instance_valid(siege_engine) and siege_engine.crew_defends_melee_only() \
			and _flat_dist(position, attacker.position) > FLEE_MELEE_RANGE:
		return
	if state == State.ROLL or state == State.THROWN or state == State.PANIC:
		if _stumble_resume < 0 and not _target_valid(_retaliation_source):
			_retaliation_source = attacker
		return
	if state == State.IDLE or state == State.CREW or (state == State.MOVE and move_aggressive):
		_counterattack(attacker)
		return
	if state != State.MOVE:
		return
	# Fleeing: only melee-range pressure counts, and only every n-th hit.
	if _flat_dist(position, attacker.position) > FLEE_MELEE_RANGE:
		return
	_flee_hits += 1
	if _flee_hits >= FLEE_RETALIATE_HITS:
		_flee_hits = 0
		_counterattack(attacker)


func _counterattack(attacker: Unit) -> void:
	var target: Unit = attacker
	if attacker is CrewedVehicle and not attacker.is_targetable() \
			and not _may_target_vehicle(attacker):
		target = attacker.nearest_crew_target(position, tribe_id, _is_ranged())
		if target == null:
			return
	_begin_attack(target)
	if attack_target == target:
		_retaliation_source = attacker


## Nearest enemy in radius, scored by the group-slot cost (free enemies and
## open seats first — 1v1 preference structurally). Candidates come from the
## shared block scan cache (C3): one ring collection per 2x2-cell block and
## tribe per ~0.2 s instead of per scan; the exact radius/liveness filtering
## happens inside the cached query, scoring stays per scanner. The old
## `max_examined` budget lives in the cache collection now (the parameter is
## kept for the callers but no longer narrows individual scans).
## Distances run to the RIM of a big body's target circle (golem), like the
## attack ranges (reach_dist_to, user spec 2026-12-25).
func _scan_for_enemy(radius: float, _max_examined: int = 0) -> Unit:
	if path_service == null or (tribe != null and tribe.holds_fire):
		return null
	var mgr: UnitManager = path_service
	var idxs: PackedInt32Array = mgr.get_enemy_candidate_indices(
		position, radius, tribe_id)
	for b in mgr.big_enemy_indices(position, radius, tribe_id):
		if not idxs.has(b):
			idxs.append(b)
	if idxs.is_empty():
		return null
	var pos_arr: PackedVector3Array = mgr.soa_pos
	var reach_arr: PackedFloat32Array = mgr.soa_reach
	var sstate: PackedInt32Array = mgr.soa_state
	var sflags: PackedInt32Array = mgr.soa_flags
	var mgr_units: Array[Unit] = mgr.units
	var px: float = position.x
	var pz: float = position.z
	var st_sit: int = State.SIT
	var st_thrown: int = State.THROWN
	var self_idx: int = _idx
	var best: Unit = null
	var now: int = UnitManager.game_ms
	var check_unreach: bool = not _unreach_targets.is_empty()
	if _is_ranged():
		# Pure nearest-by-distance over the arrays; the object is only fetched
		# for the would-be best (and only when an unreachable cache exists).
		var best_d: float = INF
		for k in idxs:
			if k == self_idx or sstate[k] == st_sit:
				continue   # sitting converts are no threat
			var pk: Vector3 = pos_arr[k]
			var ddx: float = pk.x - px
			var ddz: float = pk.z - pz
			var d: float = maxf(sqrt(ddx * ddx + ddz * ddz) - reach_arr[k], 0.0)
			if d >= best_d:
				continue
			var u: Unit = mgr_units[k]
			if check_unreach \
					and int(_unreach_targets.get(u.get_instance_id(), 0)) > now:
				continue   # recently proven unreachable (up on a cliff)
			best_d = d
			best = u
		return best
	# Melee: score = distance + engage cost * 1000 (free enemies / open seats
	# first — the 1-vs-N pairing preference). The cost needs the group graph
	# (object), so candidates are visited in DISTANCE order (packed sort of
	# (quantised d | index) keys) with two early exits: the first cost-0
	# candidate wins outright, and once a candidate's plain distance exceeds
	# the best score no later one can win either. This bounds the expensive
	# per-candidate object work to a couple of fetches in the common case.
	var order: PackedFloat32Array = PackedFloat32Array()
	for k in idxs:
		var st_k: int = sstate[k]
		if k == self_idx or st_k == st_sit:
			continue
		if st_k == st_thrown or (sflags[k] & UnitManager.FLAG_AIRBORNE) != 0:
			continue   # melee cannot reach airship deck crew / whirled units
		var pk2: Vector3 = pos_arr[k]
		var dx2: float = pk2.x - px
		var dz2: float = pk2.z - pz
		# (quantised distance << 13) | slot index — exact in f32 (< 2^24).
		order.append(float(
			(int(maxf(sqrt(dx2 * dx2 + dz2 * dz2) - reach_arr[k], 0.0) * 64.0) << 13) | k))
	order.sort()
	var best_score: float = INF
	for v in order:
		var vi: int = int(v)
		var dq: float = float(vi >> 13) / 64.0
		if dq >= best_score:
			break   # sorted by distance: nothing later can win
		var u2: Unit = mgr_units[vi & 8191]
		# A surplus preacher must not turn a full warm-up into a melee target.
		if self is Preacher and (self as Preacher)._reserved_for_conversion(u2):
			continue
		if check_unreach \
				and int(_unreach_targets.get(u2.get_instance_id(), 0)) > now:
			continue
		var cost: int = _melee_engage_cost(u2)
		var score: float = dq + float(cost) * 1000.0
		if score < best_score:
			best_score = score
			best = u2
			if cost == 0:
				break   # nearest free enemy: unbeatable
	return best


# --- Combat groups (phase 8.2) --------------------------------------------------

## Cost of engaging `u` in melee under the pairing rules: 0 = free (ungrouped /
## waiter / one of our own attackers), 1..2 = joins or reshapes an existing
## fight, >= 10 = full group (second row). Used as the scan score's major key.
func _melee_engage_cost(u: Unit) -> int:
	var g = u.combat_group
	if g == null:
		return 0
	if g == combat_group and g.defender == self:
		return 0   # one of OUR own attackers — that is our fight anyway
	if g.defender == u:
		var n: int = g.attackers.size()
		if n < u.max_melee_attackers():
			return mini(n, MAX_MELEE_ATTACKERS - 1)   # a defender without a cap (golem) stays joinable
		return 10 + g.waiters.size()
	if g.is_waiter(u):
		return 0   # waiting around someone else's fight: free for a 1v1
	return 1   # fighting elsewhere: flip (1v1 -> 2v1) or pull (fresh 1v1)


## Binds this (melee) unit into `enemy`'s fight following the 1-vs-N pairing
## rules (phase 8.2): free enemy -> found a new group on it; enemy defending
## with a free seat -> take it; full -> second row (allow_wait) or -1; enemy
## fighting as attacker/waiter elsewhere -> flip its 1v1 into a 2v1, or PULL
## it out into a fresh 1v1 (latecomer rule: 1v3 -> 1v2 + 1v1). Returns the
## attacker slot index, or -1 (second row / no seat).
func _bind_to_fight(enemy: Unit, allow_wait: bool) -> int:
	if enemy == null or not is_instance_valid(enemy) or enemy.state == State.DEAD:
		return -1
	# A unit DEFENDING its own live fight keeps that seat, whoever it swings
	# at (retaliation may pick an outside enemy, e.g. a ranged attacker): the
	# pairing structure hangs on the defender seat, not on its target choice.
	# Only an empty leftover group is released so the seat frees up.
	var own = combat_group
	if own != null and own.defender == self:
		if own.is_alive():
			return 0
		own.release_all()
	var g = enemy.combat_group
	if g != null and g == combat_group:
		# Same fight already: we hold a seat / wait here.
		return g.attacker_index(self)
	if g == null:
		_found_group_on(enemy)
		return 0
	if g.defender == enemy:
		var idx: int = g.attacker_index(self)
		if idx >= 0:
			return idx
		g.prune()
		if g.attackers.size() < enemy.max_melee_attackers():
			_leave_combat_group()
			g.attackers.append(self)
			combat_group = g
			return g.attackers.size() - 1
		if allow_wait and not g.is_waiter(self):
			_leave_combat_group()
			g.waiters.append(self)
			combat_group = g
		return -1
	if g.is_waiter(enemy):
		# A second-row waiter is effectively free: grab it into a fresh 1v1.
		g.remove_member(enemy)
		_found_group_on(enemy)
		enemy._switch_target_to(self)
		return 0
	# Enemy fights as an ATTACKER in another group.
	g.prune()
	if g.attackers.size() <= 1:
		# FLIP: its 1v1 becomes a 2v1 on the enemy — the old defender turns
		# into a fellow attacker (if it is actually brawling back) and we join.
		var od = g.defender
		g.attackers.erase(enemy)
		for w in g.waiters:
			if w != null and is_instance_valid(w) and w.combat_group == g:
				w.combat_group = null   # rebind on their next tick
		g.waiters.clear()
		g.defender = enemy
		g.anchor = enemy.position
		if od != null and is_instance_valid(od) and od.combat_group == g:
			if od.state != State.DEAD and od.attack_target == enemy:
				g.attackers.append(od)   # stays bound, now as a fellow attacker
			else:
				od.combat_group = null   # was not fighting back: unbound
		_leave_combat_group()
		g.attackers.append(self)
		combat_group = g
		return g.attackers.size() - 1
	# PULL (latecomer of the outnumbered side): take the enemy out of its
	# crowded group (1v3 -> 1v2); it defends a fresh 1v1 against us.
	g.remove_member(enemy)
	_found_group_on(enemy)
	enemy._switch_target_to(self)
	return 0


## Founds a fresh group with `enemy` as its defender and us as the first
## attacker; registered with the manager for the anchor/min-distance pass.
func _found_group_on(enemy: Unit) -> void:
	_leave_combat_group()
	var fresh: CombatGroup = CombatGroup.new()
	fresh.defender = enemy
	fresh.anchor = enemy.position
	fresh.attackers.append(self)
	enemy.combat_group = fresh
	combat_group = fresh
	if path_service != null:
		path_service.register_combat_group(fresh)


## Direct opponent swap while already fighting (pulled out of a group /
## grabbed as a waiter): the puller becomes the new target, nothing else
## changes — the group bookkeeping happened at the pull site.
func _switch_target_to(u: Unit) -> void:
	if state != State.ATTACK or u == null or not is_instance_valid(u):
		return
	_clear_soa_hold()   # must react to the new opponent on its object tick
	attack_target = u
	_sync_soa_target()
	_in_melee = false
	_combat_goal = Vector3.INF


## Releases our attacker/waiter seat (never the defender role — see
## _end_attack); the group back-fills the slot from the second row.
func _leave_combat_group() -> void:
	var g = combat_group
	if g == null:
		return
	if g.defender == self:
		return
	combat_group = null
	g.remove_member(self)


## Dissolves the fight we DEFEND (death, conversion, leaving the world,
## engaging elsewhere): every attacker and waiter is unbound and retargets.
func _dissolve_own_group() -> void:
	var g = combat_group
	if g == null or g.defender != self:
		return
	combat_group = null
	g.defender = null
	var members: Array = g.attackers.duplicate()
	members.append_array(g.waiters)
	g.attackers.clear()
	g.waiters.clear()
	for m in members:
		if m != null and is_instance_valid(m) and m.combat_group == g:
			m.combat_group = null
			m._on_target_died(self)


## False when a melee attacker can never get into striking distance of `target`:
## a small target whose own cell and four neighbours hold no walkable ground of
## the attacker's island (a brave on a rock in the water, deep inside a footprint).
## A* does not catch that — find_path snaps to the nearest walkable cell, the
## "path" succeeds and the attacker stood at the shore forever (bug 2026-11-23,
## diag_building_stuck_village). Permissive without navigation, for big targets
## (a golem's reach is its radius) and when the attacker itself stands off-grid.
func _melee_reachable(target: Unit) -> bool:
	if nav_grid == null or target.target_radius() >= 1.0 or _can_fly:
		return true   # (the harpy flies to other islands; _plan_flight decides)
	var mine: int = nav_grid.island_at(nav_grid.world_to_cell(position))
	if mine < 0:
		return true
	var c: Vector2i = nav_grid.world_to_cell(target.position)
	for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = c + d
		if nav_grid.is_cell_walkable(n) and nav_grid.island_at(n) == mine:
			return true
	return false


## Remembers a combat target as unreachable for a short while (scans skip it,
## _tick_attack disengages) — bounded, so a mass of blocked chasers does not
## re-run the expensive failing A* every scan (Bergpass fix, phase 8.2).
func _mark_target_unreachable(target: Unit) -> void:
	var now: int = UnitManager.game_ms
	if _unreach_targets.size() >= UNREACHABLE_CACHE_MAX:
		# Evict expired entries; if none expired, drop the soonest-expiring
		# one. NEVER clear wholesale: with more unreachable enemies in aggro
		# range than the cap, the old clear() forgot everything and the
		# expensive failing A* re-ran forever (Ebene-Klippen lag).
		var soonest_key: int = 0
		var soonest_expiry: int = 9223372036854775807
		for key in _unreach_targets.keys():
			var expiry: int = int(_unreach_targets[key])
			if expiry <= now:
				_unreach_targets.erase(key)
			elif expiry < soonest_expiry:
				soonest_expiry = expiry
				soonest_key = int(key)
		if _unreach_targets.size() >= UNREACHABLE_CACHE_MAX and soonest_key != 0:
			_unreach_targets.erase(soonest_key)
	_unreach_targets[target.get_instance_id()] = now + UNREACHABLE_TARGET_MS


## Registers `attacker` as a melee attacker on this unit's fight (pairing
## rules; NO second-row fallback — the ranged self-defence brawl of the
## firewarrior fires from the reserve row instead of queueing). Returns the
## slot index (0..MAX-1) or -1. Untyped param (freed-safe).
func request_melee_slot(attacker) -> int:
	if attacker == null or not is_instance_valid(attacker) \
			or attacker.state == State.DEAD:
		return -1
	return attacker._bind_to_fight(self, false)


## Releases `attacker`'s seat on this unit's fight (a freed slot is
## back-filled from the second row).
func release_melee_slot(attacker) -> void:
	var g = combat_group
	if g != null and g.defender == self:
		g.remove_member(attacker)


func active_melee_attacker_count() -> int:
	var g = combat_group
	if g == null or g.defender != self:
		return 0
	g.prune()
	return g.attackers.size()


## How many may fight this unit in melee at once (the rest waits in the second row).
## MAX_MELEE_ATTACKERS; the golem has no cap (Golem.max_melee_attackers).
func max_melee_attackers() -> int:
	return MAX_MELEE_ATTACKERS


## How many seats the melee ring around this unit has (melee_slot_position).
func melee_slot_count() -> int:
	return MAX_MELEE_ATTACKERS


## Ring position for slot index around this (target) unit — outside its target
## radius (a golem is struck at the edge of it, not at its centre). More attackers
## than seats share them (round the ring again).
func melee_slot_position(slot: int) -> Vector3:
	var n: int = maxi(melee_slot_count(), 1)
	var angle: float = TAU * float(slot % n) / float(n)
	var r: float = MELEE_SLOT_RADIUS + target_radius()
	return position + Vector3(cos(angle) * r, 0.0, sin(angle) * r)


## Radius of the body others aim at: an attacker is in range once it is within
## its range of this circle's EDGE (2026-11-16, user spec). 0 = a point (every
## ordinary unit); the golem is a big object (Golem.target_radius).
func target_radius() -> float:
	return 0.0


## Flat distance from here to the edge of `u`'s target radius (never negative).
func reach_dist_to(u: Unit) -> float:
	return maxf(_flat_dist(position, u.position) - u.target_radius(), 0.0)


# --- Combat movement ----------------------------------------------------------

## Approaches `dest`: A* while far (avoids water/obstacles), direct step when
## close (combat is chaotic and short-range — no need to re-path every metre).
## Returns false when the destination is UNREACHABLE (A* failed) — the caller
## decides; the old blind direct-step fallback made blocked chasers run into
## cliff walls forever (Bergpass, phase 8.2).
## Point to walk to when a target only has to come INTO RANGE: on the line from
## `from` toward `target`, `reach` metres short of it.
##
## Bugfix (user report): both the shaman walking into cast range and the catapult
## closing on a building pathed to the TARGET ITSELF. That fails whenever the
## target stands on unwalkable ground — inside a building footprint, or on a
## mountain a volcano just raised. The unit then stood still, aimed at the target
## forever and never acted, although the spell/shot only needs the DISTANCE and
## does not care about the ground under the target at all.
##
## Pure and static, so the geometry is testable without a scene.
static func stand_off_point(from: Vector3, target: Vector3, reach: float) -> Vector3:
	var flat: Vector2 = Vector2(from.x - target.x, from.z - target.z)
	var d: float = flat.length()
	if d <= reach or d < 0.001:
		return from            # already in range: stay put
	var dir: Vector2 = flat / d
	return Vector3(target.x + dir.x * reach, from.y, target.z + dir.y * reach)


func _approach(dest: Vector3, delta: float) -> bool:
	if _flat_dist(position, dest) > COMBAT_DIRECT_RANGE and nav_grid != null:
		if not _has_path() or _flat_dist(_combat_goal, dest) > 1.0:
			# Failed-plan cooldown: a failing A* floods the whole reachable
			# region (worst case). One recent failure = report "unreachable"
			# cheaply instead of flooding again for every scanned enemy.
			var now: int = UnitManager.game_ms
			if now < _combat_path_fail_until_ms:
				return false
			_combat_goal = dest
			if not _plan_path_to(dest):
				_combat_path_fail_until_ms = now + COMBAT_PATH_FAIL_COOLDOWN_MS
				return false
		if _advance_path(delta):
			_clear_path()
		return true
	# Once the straight line was blocked, the path is followed to its end (the
	# direct step would win again one cell further and undo it — a standstill).
	if _approach_detour and _has_path() and _flat_dist(_combat_goal, dest) <= 1.0:
		if _advance_path(delta):
			_clear_path()
			_approach_detour = false
		return true
	_approach_detour = false
	var before: Vector3 = position
	_step_toward(dest, delta)
	if position != before or nav_grid == null or _flat_dist(position, dest) < DIRECT_STEP_DONE:
		return true
	# The straight line runs into an unwalkable cell (2026-12-12): beside a graded
	# doorway the neighbour cell is often too steep, and braves walking to man a
	# hut stood 2 m before its door for good. Walk the path around it instead.
	_approach_detour = true
	if not _has_path() or _flat_dist(_combat_goal, dest) > 1.0:
		var now: int = UnitManager.game_ms
		if now < _combat_path_fail_until_ms:
			return false
		_combat_goal = dest
		if not _plan_path_to(dest):
			_combat_path_fail_until_ms = now + COMBAT_PATH_FAIL_COOLDOWN_MS
			return false
	if _advance_path(delta):
		_clear_path()
	return true


## Second-row waiter holds position near its group's fight. Standing ANYWHERE
## close enough is fine: chasing an exact ring point that moves with the
## target coupled the movements (waiter follows its ring point, the pursuer
## follows the waiter's slot, ...) — whole blocks of units jogged after each
## other forever, never striking. Only units too far out close up (to a
## deterministic per-unit ring point, so they spread). The ring is centred on
## the group ANCHOR (follows the defender lazily) instead of sticking to the
## target's every step.
## Returns the ring point it is walking to, or Vector3.INF when it already
## stands settled in the band — the caller picks the matching kernel hold
## (walking vs. standing). `center` may be passed in when the caller already
## computed it.
func _wait_near(target: Unit, delta: float,
		center: Vector3 = Vector3.INF) -> Vector3:
	if center == Vector3.INF:
		center = _wait_center(target)
	var ring: float = MELEE_WAIT_RADIUS + target.target_radius()
	if _flat_dist(position, center) <= ring + 0.6:
		_face_point(target.position)
		return Vector3.INF
	var angle: float = float(get_instance_id() % 628) * 0.01
	var dest: Vector3 = center + Vector3(cos(angle) * ring, 0.0, sin(angle) * ring)
	_step_toward(dest, delta)
	_face_point(target.position)
	return dest


## The point the second row rings around: the group ANCHOR while it still
## tracks the fight, else the defender itself (see _wait_near).
func _wait_center(target: Unit) -> Vector3:
	var g = combat_group
	if g != null and g.defender == target \
			and _flat_dist(g.anchor, target.position) \
				<= MELEE_WAIT_RADIUS * 2.0 + target.target_radius():
		return g.anchor
	return target.position


## Moves directly toward a point on the XZ plane (no pathing), snapping Y.
## Uphill slopes slow the step like regular path movement. The step is
## dropped when it would leave walkable ground — direct combat pursuit must
## not drag brawls into the sea or off the map (the A* branch of _approach
## avoids those on its own; this is the short-range chase).
func _step_toward(point: Vector3, delta: float) -> void:
	var flat: Vector2 = Vector2(position.x, position.z)
	var flat_target: Vector2 = Vector2(point.x, point.z)
	var to_target: Vector2 = flat_target - flat
	if to_target.length_squared() > 0.000001:
		facing = Vector3(to_target.x, 0.0, to_target.y).normalized()
	var next: Vector2 = flat.move_toward(flat_target, _slope_speed(_slope_ahead(to_target)) * delta)
	if nav_grid != null:
		var cell: Vector2i = nav_grid.world_to_cell(Vector3(next.x, 0.0, next.y))
		if not nav_grid.is_cell_walkable(cell) \
				and not (_can_swim and nav_grid.is_cell_swimmable(cell)):
			return
	position = Vector3(next.x, position.y, next.y)   # one set (hot path)
	_snap_to_ground()


func _face_point(point: Vector3) -> void:
	var dir: Vector3 = Vector3(point.x - position.x, 0.0, point.z - position.z)
	if dir.length_squared() > 0.000001:
		facing = dir.normalized()


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


## Untyped param (freed-safe): true while the target is a live, non-dead unit.
func _target_valid(target) -> bool:
	return target != null and is_instance_valid(target) and target.state != State.DEAD


## _target_valid PLUS targetable: an ongoing attack must also drop a target
## that left the live world (building occupant) or turned into a protected
## reserve — otherwise the attacker keeps striking an invisible unit at its old
## position. Vehicles stay attackable for the units allowed to target them —
## until they turn NEUTRAL (whole crew out of action): then even a running
## bombardment drops the target (2026-09-06).
func _unit_target_attackable(target) -> bool:
	return _target_valid(target) \
		and (target.is_targetable() \
			or (_may_target_vehicle(target) and target.auto_attackable()))


## True at most every TARGET_SEARCH_INTERVAL (staggered per unit) — scans are
## never per-frame (Overview architecture rule).
func _due_to_scan(delta: float) -> bool:
	_target_search_timer -= delta
	if _target_search_timer <= 0.0:
		_target_search_timer = TARGET_SEARCH_INTERVAL + float(get_instance_id() % 50) * 0.002
		return true
	return false


# --- State & visuals -------------------------------------------------------------

func _set_state(new_state: State) -> void:
	if new_state == state:
		return
	# Leaving the hunt drops it — and a brave's prey with it (meat never lies around).
	# A harmless stumble keeps it: the unit gets up and hunts on (_resume_after_stumble).
	if new_state != State.HUNT and _hunt_active() \
			and not (new_state == State.ROLL and _stumble_resume == State.HUNT):
		_clear_hunt()
	if _flight_len > 0.0 and new_state != State.MOVE and new_state != State.ATTACK \
			and new_state != State.CAST:
		_end_flight()
		_flight_drop = new_state != State.THROWN and new_state != State.DEAD
	_clear_soa_hold()   # a held unit leaving ATTACK ticks itself again (C2)
	state = new_state
	if _idx >= 0:
		_soa_state[_idx] = new_state   # SoA mirror (sole state writer)
	idle_seconds = 0.0
	state_changed.emit(self, new_state)
	_update_animation()


func _update_animation() -> void:
	_apply_animation(true)


## Maps a 45-degree sector (0 = along camera forward = back view, +1 per 45 deg
## clockwise toward camera-right) to the matching PlaceholderSprites.VIEWS index.
## Index 0..3 stay front/back/right/left for compatibility; 4..7 are the
## diagonals. Lookup table = pure arithmetic on the hot path (no branch cascade).
const SECTOR_TO_VIEW: Array[int] = [1, 6, 2, 4, 0, 5, 3, 7]

## Which of the eight sprite views matches a facing direction, given the
## camera's forward and right vectors. Returns an index into
## PlaceholderSprites.VIEWS (0 = front, 1 = back, 2 = right, 3 = left,
## 4 = front_right, 5 = front_left, 6 = back_right, 7 = back_left).
## Static + camera-free so it is headless-testable. Runs per unit per frame:
## the sector comes from a single atan2 (22.5 deg boundaries), not a cascade.
static func view_index(p_facing: Vector3, cam_forward: Vector3, cam_right: Vector3) -> int:
	var flat_facing: Vector2 = Vector2(p_facing.x, p_facing.z)
	var flat_forward: Vector2 = Vector2(cam_forward.x, cam_forward.z)
	if flat_facing.length_squared() < 0.000001 or flat_forward.length_squared() < 0.000001:
		return 0
	# Normalise the camera axes (the flattened forward loses length when the
	# camera is pitched); the facing magnitude cancels inside atan2.
	flat_forward = flat_forward.normalized()
	var flat_right: Vector2 = Vector2(cam_right.x, cam_right.z).normalized()
	var dot_forward: float = flat_facing.dot(flat_forward)
	var dot_right: float = flat_facing.dot(flat_right)
	var sector: int = roundi(atan2(dot_right, dot_forward) / (PI / 4.0))
	return SECTOR_TO_VIEW[(sector + 8) % 8]


## StringName variant of view_index (kept for tests/readability).
static func view_suffix(p_facing: Vector3, cam_forward: Vector3, cam_right: Vector3) -> StringName:
	return PlaceholderSprites.VIEWS[view_index(p_facing, cam_forward, cam_right)]


## Animation base name for the current state; subclasses refine this for
## their sub-states (e.g. Brave chopping vs. walking while in GATHER).
func _anim_base() -> StringName:
	match state:
		State.MOVE, State.PANIC:
			return &"walk"
		State.ATTACK:
			# The rolled strike's animation while fighting; walk while closing
			# in; the second row stands calm instead of walking in place.
			if _in_melee:
				return attack_anim
			return &"idle" if _combat_waiting else &"walk"
		State.CAST:
			return &"cast"
		State.SIT:
			return &"sit"
		State.ROLL:
			return &"roll"          # tumbling ALONG the ground
		State.THROWN:
			return &"airborne"      # flying THROUGH the air
		State.DEAD:
			if _falling_into_void:
				return &"airborne"   # tumbling through space, not lying down
			return &"drown" if _drowning else &"dead"
		State.CREW:
			if crew_action_anim != &"":
				return crew_action_anim   # airship deck combat (throw / cast)
			return &"walk" if _crew_walking else &"idle"
		State.GARRISON:
			return &"walk"   # walking to the tower (housed units are not rendered)
		State.HUNT:
			if _hunt_striking:
				return attack_anim
			return &"walk" if _hunt_walking or _has_path() else &"idle"
		_:
			return &"idle"


## Refreshes the animation state consumed by the UnitRenderer: the base name
## follows the state (_anim_base hook); the timer restarts on a base change
## or an explicit restart, so frame timing starts at frame 0.
func _apply_animation(restart: bool) -> void:
	var base: StringName = _anim_base()
	if base != anim_base_name:
		anim_base_name = base
		anim_start_ms = Time.get_ticks_msec()
	elif restart:
		anim_start_ms = Time.get_ticks_msec()


## Marks the unit as selected. The rings are rendered centrally by the
## SelectionRingRenderer (one MultiMesh) — per-unit ring nodes caused a
## visible hitch when box-selecting hundreds of units.
func set_selected(p_selected: bool) -> void:
	selected = p_selected
