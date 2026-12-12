class_name Shaman extends Unit

## The tribe's single spell caster (exactly one per tribe). Casts the spell
## chosen by the player/AI at a target position, walking into cast range
## first; the charge is consumed only when the cast actually releases
## (Spell.cast — a failed effect keeps the charge). On death the killer's
## tribe receives a one-time mana bonus and the tribe's reincarnation site
## starts the respawn timer.

const HP: int = Balance.SHAMAN_HP                        # 4x brave life
const SHAMAN_MELEE_STRENGTH: float = Balance.SHAMAN_MELEE_STRENGTH
## Wind-up of the cast animation before the effect fires. The release range
## is per spell (Spell.cast_range).
##
## Anteil der Reichweite, auf den sie sich beim Anmarsch heranarbeitet — knapp
## innerhalb, damit ein Schritt Ungenauigkeit den Cast nicht wieder verhindert.
const APPROACH_RANGE_FRACTION: float = 0.85
const CAST_TIME: float = Balance.SHAMAN_CAST_TIME
## Walk-into-range watchdog: she must get CAST_PROGRESS_STEP metres closer within
## CAST_STALL_SECONDS, else the cast is called off (2026-12-07, see _cast_stall).
const CAST_STALL_SECONDS: float = 3.0
const CAST_PROGRESS_STEP: float = 0.5
## A stalled walk that ends at most this far OUTSIDE the range still casts
## (bugfix 2026-12-10: between huts she got stuck 10.0-10.5 m from a 10 m target).
const CAST_STALL_RANGE_SLACK: float = 0.75
## Killing an enemy shaman grants the killer's tribe bonus mana worth this
## share of its total charge capacity, paid straight into spell charges.
const KILL_BONUS_SHARE: float = Balance.SHAMAN_KILL_MANA_MINUTE_SHARE

var pending_spell: Spell = null
## Fraction carried between ticks of the werewolf's always-on healing (10n).
var _always_regen_frac: float = 0.0
var pending_target: Vector3 = Vector3.ZERO
var pending_ctx: SpellContext = null
## Optional locked target (enemy device): while set, pending_target is refreshed
## to its live position each cast tick so a moving airship/vehicle is still hit.
var pending_target_unit: Unit = null
var _cast_timer: float = 0.0
## Latched once the incantation for the CURRENT cast order was spoken. Needed
## because _casting flips back and forth every tick while she hovers on the edge
## of cast range — without the latch the incantation would stutter.
var _voice_played: bool = false
## True while standing in range playing the cast wind-up (vs. walking there).
var _casting: bool = false
## Walk-into-range watchdog (2026-12-07): the closest she got to the target so far and
## how long she has not got closer. A target across the water (another island, the
## shore in between) left her walking in place in State.CAST for ever — and the AI
## builds no landbridge while its shaman casts (AIController._tick_attack).
var _cast_best_dist: float = INF
var _cast_stall: float = 0.0
## Cached walk goal into cast range (_cast_approach_point) and the target it was
## picked for — re-picked once a locked target moved more than a metre.
var _cast_goal: Vector3 = Vector3.INF
var _cast_goal_for: Vector3 = Vector3.INF


func _init() -> void:
	max_health = HP
	health = HP
	speed = Balance.SHAMAN_SPEED


func unit_kind() -> StringName:
	return &"shaman"


## Drawn larger so she stands out in a crowd (user spec 2026-12-11 evening).
func sprite_scale() -> float:
	return Balance.SHAMAN_SPRITE_SCALE


## Her look follows her tribe's shaman (phase 10n): "shaman_werewolf" etc., the
## classic shaman keeps "shaman". The renderer asks on registration, inside
## spawn_unit BEFORE Tribe.add_unit sets `tribe` — so the owner is passed in.
func sprite_kind(owner: Tribe = null) -> StringName:
	var t: Tribe = owner if owner != null else tribe
	return look_for(t.shaman_kind if t != null else ShamanKind.CLASSIC)


## Sprite kind of a shaman kind: the classic one draws as "shaman".
static func look_for(kind: StringName) -> StringName:
	if kind == ShamanKind.CLASSIC or kind == &"":
		return &"shaman"
	return StringName("shaman_%s" % kind)


func death_sfx_key() -> StringName:
	return &"shaman_death"


## Her own scream for a lethal hit in the air (2026-09-06) — the generic
## unit_air_death is for everyone else.
func air_death_sfx_key() -> StringName:
	return &"shaman_air_death"


func melee_strength() -> float:
	if tribe != null and tribe.shaman_kind == ShamanKind.WEREWOLF:
		return Balance.WEREWOLF_MELEE_STRENGTH
	return SHAMAN_MELEE_STRENGTH


# --- Her kind's stats (phase 10n) ------------------------------------------------

## Tribe.add_unit hands her over: she takes her kind's life cap and walk speed.
## Runs at every (re)spawn and when a save is loaded (the snapshot restores the
## current life right after, so a hurt werewolf stays hurt).
func on_joined_tribe(t: Tribe) -> void:
	apply_kind(t.shaman_kind)


## Life cap and walk speed of the given kind (the werewolf has more of both);
## full life stays full, a hurt shaman keeps her life (capped).
func apply_kind(kind: StringName) -> void:
	var werewolf: bool = kind == ShamanKind.WEREWOLF
	var cap: int = HP + (Balance.WEREWOLF_EXTRA_HP if werewolf else 0)
	var was_full: bool = health >= max_health
	max_health = cap
	health = cap if was_full else mini(health, cap)
	set_walk_speed(Balance.SHAMAN_SPEED * (Balance.WEREWOLF_SPEED_MULT if werewolf else 1.0))
	# The lamia swims (user spec 2026-12-12): Unit.drown/_snap_to_ground/_plan_path_to.
	set_can_swim(kind == ShamanKind.LAMIA)
	# The harpy flies over cliffs (user spec 2026-12-12): Unit._plan_flight.
	set_can_fly(kind == ShamanKind.HARPY)


## The harpy takes no fall damage (user spec 2026-12-12): thrown, blown off a cliff
## or dropped by a tornado she still tumbles, but the landing does not hurt.
func takes_fall_damage() -> bool:
	return tribe == null or tribe.shaman_kind != ShamanKind.HARPY


## The werewolf heals ALWAYS, even in a fight, on top of the normal out-of-combat
## healing (Tribe.shaman_always_regen).
func _tick_regen(delta: float) -> void:
	super._tick_regen(delta)
	if tribe == null or state == State.DEAD or health >= max_health:
		return
	var rate: float = tribe.shaman_always_regen()
	if rate <= 0.0:
		return
	_always_regen_frac += rate * delta
	if _always_regen_frac >= 1.0:
		var heal: int = int(_always_regen_frac)
		_always_regen_frac -= float(heal)
		health = mini(health + heal, max_health)


## A hurt werewolf keeps her object tick: held by a kernel (melee stand, walk)
## she would skip _tick_regen and not heal in exactly the fight it is meant for.
func _has_pending_buff_work() -> bool:
	if super._has_pending_buff_work():
		return true
	# The swimming lamia keeps her object tick: the kernels walk on the sea bed
	# and know nothing of the swim grid or the water surface.
	if _can_swim or _flight_len > 0.0 or _flight_drop or _on_flight_route():
		return true   # (the flying harpy too: the kernels walk on the ground)
	return health < max_health and tribe != null and tribe.shaman_always_regen() > 0.0


## The shaman shrugs off the swarm's panic effect (not its damage).
func is_panic_immune() -> bool:
	return true


# --- Casting ---------------------------------------------------------------------

## Accepts a cast order (from TribeCommands.cast_spell). Interrupts movement
## and combat; returns false while the shaman is beyond control (rolling etc.).
func order_cast(spell: Spell, target: Vector3, ctx: SpellContext,
		target_unit: Unit = null) -> bool:
	if spell == null:
		return false
	_voice_played = false
	# Locked device target: aim at its current position (kept fresh below while
	# walking into range).
	if target_unit != null and is_instance_valid(target_unit) \
			and target_unit.state != State.DEAD:
		target = target_unit.position
	else:
		target_unit = null
	# Spell ward (phase 10m): refused before anything changes — also for the
	# instant casts from a tower or an airship deck below (TribeCommands.cast_spell
	# checks the same; this guards direct callers).
	if ctx != null and ctx.building_manager != null \
			and ctx.building_manager.spell_ward_at(tribe_id, target) != null:
		return false
	# Stationed in a watchtower (phase 7h): cast straight from the tower with
	# +3 m range instead of walking there — she never leaves the tower. Out of
	# range = the cast fails silently (charge kept), she stays put.
	if garrison_housed and garrison_target != null and is_instance_valid(garrison_target):
		var origin: Vector3 = garrison_target.center_world()
		if _flat_dist(origin, target) > spell.cast_range + Watchtower.TOWER_RANGE_BONUS:
			return false
		# No wind-up here, so incantation and effect coincide — she still speaks
		# it, and its critical priority guarantees it a slot.
		_emit_spell_voice(spell)
		if spell.cast(tribe, target, ctx):
			_emit_spell_cast(spell, target)
			return true
		return false
	# Riding an airship deck: cast straight from the deck with +3 m range —
	# but only while the ship is STANDING (like all deck combat). Out of range
	# or mid-flight = the cast fails silently (charge kept).
	if rides_airborne():
		var ship = siege_engine
		if _flat_dist(ship.position, target) > spell.cast_range + Balance.AIRSHIP_RANGE_BONUS:
			return false
		if ship.state == State.MOVE and not (ship is Airship and ship.halt_for_deck_cast()):
			return false
		_emit_spell_voice(spell)
		if spell.cast(tribe, target, ctx):
			_emit_spell_cast(spell, target)
			return true
		return false
	if not _leave_building_for_order() or not can_take_orders():
		return false
	_end_attack()
	waypoint_queue.clear()
	_clear_path()
	pending_spell = spell
	pending_target = target
	pending_target_unit = target_unit
	pending_ctx = ctx
	_cast_timer = CAST_TIME
	_casting = false
	_cast_best_dist = INF
	_cast_stall = 0.0
	_cast_goal = Vector3.INF
	_set_state(State.CAST)
	return true


## Once the incantation itself has STARTED (in range, wind-up running), only
## death or a tornado may break it (phase 10c, user spec): shoves, knock-overs,
## fireball throws and lifts bounce off her. She still takes the damage — she
## is immune to the interrupt, not to the hit. While she is still WALKING into
## range (`_casting` false) she is an ordinary unit.
func cast_locked() -> bool:
	return state == State.CAST and _casting


## Movement orders cancel a pending cast (the charge is kept).
func order_move(target: Vector3, queue_up: bool = false, aggressive: bool = false) -> void:
	if state == State.CAST:
		_cancel_cast()
	super.order_move(target, queue_up, aggressive)


func _cancel_cast() -> void:
	pending_spell = null
	pending_ctx = null
	pending_target_unit = null
	_casting = false
	_voice_played = false


## Rolls, throws and fights interrupt a pending cast for good (the charge is
## kept). Without this the stale pending_spell survived the tumble (phase 7f
## roll hardening).
func _on_combat_interrupt() -> void:
	if pending_spell != null:
		_cancel_cast()


func _tick_state(delta: float) -> void:
	if _flight_drop:
		_drop_after_flight()
	if state == State.CAST:
		_tick_cast(delta)
		return
	super._tick_state(delta)


## Walks into the spell's cast range of the target, then plays the wind-up
## and releases it. The state ends in IDLE either way; a failed execute keeps
## the charge (Spell.cast).
func _tick_cast(delta: float) -> void:
	if pending_spell == null:
		_set_state(State.IDLE)
		return
	# Track a locked device target's live position (a moving airship/vehicle).
	if pending_target_unit != null:
		if is_instance_valid(pending_target_unit) \
				and pending_target_unit.state != State.DEAD:
			pending_target = pending_target_unit.position
		else:
			pending_target_unit = null
	# Spell ward (phase 10m, user spec 2026-12-07): a watchtower that got finished
	# and manned while she was on her way — or a locked target that moved into a
	# ward — calls the cast off. Checked every tick until the release, the wind-up
	# included (the one break besides death and tornado that cast_locked allows):
	# no charge is spent before the release.
	var ward: Watchtower = _spell_ward_on_pending()
	if ward != null:
		var spell_id: StringName = pending_spell.id
		_cancel_cast()
		_set_state(State.IDLE)
		_emit_spell_warded(spell_id, ward)
		return
	var dist: float = _flat_dist(position, pending_target)
	# A wind-up already running from a stalled spot just short of the range
	# (CAST_STALL_RANGE_SLACK) goes on; it is not reset every tick.
	var in_reach: bool = dist <= pending_spell.cast_range \
		or (_casting and dist <= pending_spell.cast_range + CAST_STALL_RANGE_SLACK)
	if _flight_len > 0.0:
		in_reach = false     # the harpy lands first, then casts
		_cast_stall = 0.0
	if not in_reach:
		_casting = false
		_cast_timer = CAST_TIME
		# Out of reach on foot: no closer for CAST_STALL_SECONDS (no path, or the
		# shore in the way) calls the cast off — the charge is kept, like any failed cast.
		if dist < _cast_best_dist - CAST_PROGRESS_STEP:
			_cast_best_dist = dist
			_cast_stall = 0.0
		else:
			_cast_stall += delta
		# NICHT auf das Ziel selbst zulaufen: steht es auf unbegehbarem Grund —
		# im Grundriss eines Gebaeudes oder auf einem Vulkanberg — scheitert der
		# A* und sie blieb fuer immer stehen, obwohl der Zauber es erreicht
		# (Nutzerreport). Sie laeuft bis knapp INNERHALB der Reichweite.
		_approach(_cast_approach_point(), delta)
		if _cast_stall < CAST_STALL_SECONDS:
			return
		if dist > pending_spell.cast_range + CAST_STALL_RANGE_SLACK:
			_cancel_cast()
			_clear_path()
			_set_state(State.IDLE)
			return
		# Stuck just short of the range (a hut corner, a footprint edge — 2026-12-10):
		# close enough, she casts from here instead of giving up.
	if _has_path():
		_clear_path()
	if not _casting:
		_casting = true
		_apply_animation(true)   # restart the cast wind-up at frame 0
		if not _voice_played:
			_emit_spell_voice(pending_spell)
	_face_point(pending_target)
	_cast_timer -= delta
	if _cast_timer > 0.0:
		return
	var spell: Spell = pending_spell
	var target: Vector3 = pending_target
	var ctx: SpellContext = pending_ctx
	_cancel_cast()
	if spell.effect_delay > 0.0 and ctx != null and ctx.unit_manager != null 			and spell.charges > 0:
		# Schwerer Zauber (Phase 10k-Nachtrag): die Ladung ist mit dem Wind-up weg,
		# der EFFEKT tritt spaeter ein. Die Schamanin ist sofort wieder frei — ein
		# Traeger auf der Projektilliste zuendet ihn.
		spell.consume_charge()
		var carrier: Spell.DelayedEffect = Spell.DelayedEffect.new()
		carrier.setup(spell, tribe, target, ctx, spell.effect_delay)
		ctx.unit_manager.register_projectile(carrier)
		_emit_spell_cast(spell, target)
	elif spell.cast(tribe, target, ctx):
		_emit_spell_cast(spell, target)
	_set_state(State.IDLE)


## Where she walks to get the pending target into range: the stand-off point on
## the straight line — or, when that lies on ground she cannot stand on or reach
## (a hut's footprint, a cliff, a pocket walled in by buildings), the reachable
## walkable cell within APPROACH_RANGE_FRACTION of the range nearest to her.
##
## Bugfix 2026-12-10 (user report: the golem spell could not be cast at some spots
## around the shaman circle, no reason given): the path search snaps an unwalkable
## goal to the NEAREST walkable cell, and between huts that cell often lay just
## outside the range (10.0-10.5 m for the 10 m golem spell). She arrived there —
## or was already standing there and did not move at all — and the stall watchdog
## called the cast off. Measured in a dense base: 23 of 192 casts failed.
func _cast_approach_point() -> Vector3:
	var reach: float = pending_spell.cast_range * APPROACH_RANGE_FRACTION
	if _cast_goal != Vector3.INF and _flat_dist(_cast_goal_for, pending_target) < 1.0:
		return _cast_goal
	_cast_goal_for = pending_target
	_cast_goal = _reachable_spot_in_range(
		stand_off_point(position, pending_target, reach), reach)
	return _cast_goal


func _reachable_spot_in_range(stand_off: Vector3, reach: float) -> Vector3:
	if nav_grid == null:
		return stand_off
	var home: int = nav_grid.island_at(nav_grid.nearest_walkable_cell(
		nav_grid.world_to_cell(position)))
	var so_cell: Vector2i = nav_grid.world_to_cell(stand_off)
	if nav_grid.is_cell_walkable(so_cell) and nav_grid.island_at(so_cell) == home:
		return stand_off
	if _can_swim and nav_grid.is_cell_swimmable(so_cell):
		return stand_off   # the lamia casts from the water just as well
	var centre: Vector2i = nav_grid.world_to_cell(pending_target)
	var r: int = int(ceil(reach / TerrainData.CELL_SIZE))
	var best: Vector3 = stand_off
	var best_d: float = INF
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c: Vector2i = centre + Vector2i(dx, dz)
			if not nav_grid.is_cell_walkable(c):
				continue
			var w: Vector3 = nav_grid.cell_to_world(c)
			if _flat_dist(w, pending_target) > reach:
				continue
			if nav_grid.island_at(c) != home:
				continue
			var d: float = _flat_dist(w, position)
			if d < best_d:
				best_d = d
				best = w
	return best


## The manned enemy watchtower whose ward covers the pending target, or null
## (phase 10m). Needs the building registry from the cast context — bare test
## casts without one are never warded.
func _spell_ward_on_pending() -> Watchtower:
	if pending_ctx == null or pending_ctx.building_manager == null:
		return null
	return pending_ctx.building_manager.spell_ward_at(tribe_id, pending_target)


func _emit_spell_warded(spell_id: StringName, tower: Watchtower) -> void:
	if not is_inside_tree():
		return
	var events: Node = get_node_or_null("/root/Events")
	if events != null:
		events.spell_warded.emit(tribe_id, spell_id, tower)


## Announces a successful cast (charge consumed) on the Events bus. Carries no
## sound since phase 10b — the effect's own sound comes from the entity that
## produces it, when it actually happens.
func _emit_spell_cast(spell: Spell, target: Vector3) -> void:
	if not is_inside_tree():
		return
	var events: Node = get_node_or_null("/root/Events")
	if events != null:
		events.spell_cast.emit(spell.id, target)


## The incantation at the START of the cast, at HER position (AudioManager plays
## spell_voice_<id>). The latch is set unconditionally — also outside the scene
## tree — so the "spoken once per cast order" rule holds in headless tests too.
func _emit_spell_voice(spell: Spell) -> void:
	if spell == null:
		return
	_voice_played = true
	if not is_inside_tree():
		return
	var events: Node = get_node_or_null("/root/Events")
	if events != null:
		events.spell_cast_started.emit(spell.id, position)


## Walk frames while moving into range; the cast animation only during the
## wind-up.
func _anim_base() -> StringName:
	if _flight_len > 0.0:
		return &"fly"   # the harpy's cliff flight
	if state == State.CAST and not _casting:
		return &"walk"
	return super._anim_base()


# --- Death (kill bonus) -------------------------------------------------------------

func _die() -> void:
	_grant_kill_bonus()
	_cancel_cast()
	super._die()


## Pays the one-time mana boost to the killer's tribe: 10 % of the MINUTE
## production of the tribe that just lost its shaman, spread over the killer's
## active charge rates (phase 10c — it used to be 15 % of the killer's own
## charge capacity, which said nothing about the value of the kill). Killing
## the shaman of a big tribe is worth accordingly more. No bonus without a
## (living) attacker — e.g. drowning after a self-inflicted roll.
func _grant_kill_bonus() -> void:
	# The fox mage's death is worth nothing to her killer (10n).
	if tribe != null and not tribe.shaman_kill_bonus_allowed():
		return
	var killer = last_attacker
	if killer == null or not is_instance_valid(killer):
		return
	var killer_tribe: Tribe = killer.tribe
	if killer_tribe == null or killer_tribe == tribe or tribe == null:
		return
	killer_tribe.grant_bonus_mana(tribe.mana_rate() * 60.0 * KILL_BONUS_SHARE)
