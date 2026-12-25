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


## Drawn larger so she stands out in a crowd (user spec 2026-12-11 evening); the fairy queen and the
## dragon maid 1,1 times more (Balance.SHAMAN_KIND_SIZE_MULT, user spec 2026-12-21).
func sprite_scale() -> float:
	return Shaman.scale_for_kind(tribe.shaman_kind if tribe != null else ShamanKind.CLASSIC)


func render_scale_for(owner: Tribe = null) -> float:
	var t: Tribe = owner if owner != null else tribe
	return Shaman.scale_for_kind(t.shaman_kind if t != null else ShamanKind.CLASSIC)


static func scale_for_kind(kind: StringName) -> float:
	return Balance.SHAMAN_SPRITE_SCALE * float(Balance.SHAMAN_KIND_SIZE_MULT.get(kind, 1.0))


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
	# The harpy flies over cliffs (user spec 2026-12-12): Unit._plan_flight.
	# The fairy queen does both (user spec 2026-12-21), over the water without sinking in.
	set_can_swim(kind == ShamanKind.LAMIA or kind == ShamanKind.FAIRY_QUEEN)
	set_can_fly(kind == ShamanKind.HARPY or kind == ShamanKind.FAIRY_QUEEN)


## The harpy and the fairy queen take no fall damage (user spec 2026-12-12 / 2026-12-21): thrown,
## blown off a cliff or dropped by a tornado she still tumbles, but the landing does not hurt.
func takes_fall_damage() -> bool:
	return tribe == null or not (tribe.shaman_kind in [ShamanKind.HARPY, ShamanKind.FAIRY_QUEEN])


## The fairy queen hovers over the water instead of sinking in like the lamia.
func swim_sink_frac() -> float:
	if tribe != null and tribe.shaman_kind == ShamanKind.FAIRY_QUEEN:
		return Balance.FAIRY_SWIM_SINK_FRAC
	return super.swim_sink_frac()


## The werewolf's kills heal her (user spec 2026-12-22): WEREWOLF_KILL_HEAL at once and
## WEREWOLF_KILL_HEAL_OVER_TIME over WEREWOLF_KILL_HEAL_DURATION. Every enemy unit she struck
## last counts, also with a spell of hers, and every animal; own people do not.
func on_kill(victim: Unit) -> void:
	super.on_kill(victim)
	if victim.tribe_id != tribe_id and victim.last_harm_tribe == tribe_id:
		_heal_by_kill()


func on_animal_kill(victim: Animal) -> void:
	super.on_animal_kill(victim)
	_heal_by_kill()


func _heal_by_kill() -> void:
	if tribe == null or tribe.shaman_kind != ShamanKind.WEREWOLF or state == State.DEAD or doomed:
		return
	health = mini(health + Balance.WEREWOLF_KILL_HEAL, max_health)
	_kill_heals.append(Vector2(Balance.WEREWOLF_KILL_HEAL_DURATION,
		float(Balance.WEREWOLF_KILL_HEAL_OVER_TIME) / Balance.WEREWOLF_KILL_HEAL_DURATION))
	_clear_soa_hold()   # the healing runs in the object tick


## The heals over time still running, one per kill (x = seconds left, y = life per second);
## they run side by side like the demon golem's (Golem._heal_stacks).
var _kill_heals: Array[Vector2] = []
var _kill_heal_frac: float = 0.0


func _tick_regen(delta: float) -> void:
	super._tick_regen(delta)
	if not _kill_heals.is_empty():
		_tick_kill_heals(delta)


func _tick_kill_heals(delta: float) -> void:
	if state == State.DEAD:
		_kill_heals.clear()
		return
	for i in range(_kill_heals.size() - 1, -1, -1):
		var h: Vector2 = _kill_heals[i]
		_kill_heal_frac += h.y * minf(delta, h.x)
		h.x -= delta
		if h.x <= 0.0001:
			_kill_heals.remove_at(i)
		else:
			_kill_heals[i] = h
	# The epsilon keeps the last point from getting lost in the float sum.
	var heal: int = int(_kill_heal_frac + 0.001)
	if heal >= 1:
		_kill_heal_frac = maxf(_kill_heal_frac - float(heal), 0.0)
		health = mini(health + heal, max_health)


## A werewolf healing from a kill keeps her object tick: held by a kernel (melee stand,
## walk) she would skip _tick_regen and not heal in exactly the fight it is meant for.
func _has_pending_buff_work() -> bool:
	if super._has_pending_buff_work():
		return true
	# The swimming lamia keeps her object tick: the kernels walk on the sea bed
	# and know nothing of the swim grid or the water surface.
	if _can_swim or _flight_len > 0.0 or _flight_drop or _on_flight_route():
		return true   # (the flying harpy too: the kernels walk on the ground)
	if breathes_fire():
		return true   # the dragon maid's breath runs in her own tick (one unit, the cost does not matter)
	return not _kill_heals.is_empty()


## The shaman shrugs off the swarm's panic effect (not its damage).
func is_panic_immune() -> bool:
	return true


# --- Dragon maid: fire-proof, flame breath (user spec 2026-12-21) -----------------------

## Worker references (injected by UnitManager.spawn_unit via unit.set()): her flames light trees and piles.
var tree_manager = null
var wood_pile_manager = null
## Seconds of flame left in the running breath (0 = none), reload after it, the next area check.
var _breath_time: float = 0.0
var _breath_reload: float = 0.0
var _breath_check: float = 0.0
## Bumped at the start of each breath: one fire hit per breath on a vehicle (fire_attack_key).
var _breath_seq: int = 0
## Units the running breath already dealt its flat damage to; buildings of the current check.
var _breath_struck: Dictionary = {}
var _breath_flamed: Dictionary = {}

## The breath's sheet, her only attack (UnitSpriteLibrary.SHARED_ANIMS).
const BREATH_ANIM: StringName = &"shove"
## Range band and stand-off of the breath: the fire ram's (FlameBurst cone, 1-5 m, held from 4 m).
const BREATH_MIN_RANGE: float = Balance.FIRERAM_MIN_RANGE
const BREATH_HOLD_FRAC: float = 0.8


## Is she the dragon maid (her breath replaces every other attack)?
func breathes_fire() -> bool:
	return tribe != null and tribe.shaman_kind == ShamanKind.DRAGON_MAID


## Fire-proof: burning hurts her at most BUFF_FIRE_RESIST_DPS_CAP a second, like the fire-resist buff.
func effective_burn_dps() -> float:
	var dps: float = super.effective_burn_dps()
	return minf(dps, Balance.BUFF_FIRE_RESIST_DPS_CAP) if breathes_fire() else dps


func is_fire_resistant() -> bool:
	return breathes_fire() or super.is_fire_resistant()


## Animals (plans/10p stage 3b): the dragon maid breathes at them from her breath's range
## (FlameBurst hits animals in the jet); every other shaman strikes in melee.
func _hunt_reach() -> float:
	if breathes_fire():
		return FlameBurst.RANGE * BREATH_HOLD_FRAC
	return super._hunt_reach()


func _hunt_in_reach(a: Animal, delta: float) -> void:
	if not breathes_fire():
		super._hunt_in_reach(a, delta)
		return
	_hunt_striking = true
	_breathe_at(a.position)


## The breath is no melee: she takes no seat in a brawl and fights from range.
func _is_ranged() -> bool:
	return breathes_fire() or super._is_ranged()


## Her flames stay on the ground: nothing in the air is a target for her.
func _begin_attack(enemy: Unit) -> void:
	if breathes_fire() and enemy != null and is_instance_valid(enemy) and enemy.is_airborne():
		return
	super._begin_attack(enemy)


## Key her fire stamps on what it hits: one hit per breath on a vehicle (like the fire ram's bursts).
func fire_attack_key() -> String:
	return "%d:%d" % [get_instance_id(), _breath_seq]


func _tick_attack(delta: float) -> void:
	if not breathes_fire():
		super._tick_attack(delta)
		return
	if not _unit_target_attackable(attack_target) or attack_target.tribe_id == tribe_id:
		_tick_no_unit_target(delta)   # falls back to a building assault (_bombard_building)
		return
	var target: Unit = attack_target
	if target.is_airborne():
		_end_attack()
		_retarget_or_idle()
		return
	var dist: float = reach_dist_to(target)   # to the rim of a golem, like the fire ram (2026-12-25)
	if dist > FlameBurst.RANGE * BREATH_HOLD_FRAC:
		# Close in to 4 m; between 4 and 5 m she breathes on the move.
		_in_melee = false
		if not _approach(target.position, delta):
			_mark_target_unreachable(target)
			_retarget_or_idle()
			return
		_face_point(target.position)
		if dist <= FlameBurst.RANGE:
			_breathe_at(target.position)
		return
	if _flat_dist(position, target.position) < BREATH_MIN_RANGE:
		# Too close for the jet: step back from it, keep facing it.
		var away: Vector3 = Vector3(position.x - target.position.x, 0.0, position.z - target.position.z)
		if away.length_squared() < 0.0001:
			away = -facing
		_approach(position + away.normalized() * 1.5, delta)
		_face_point(target.position)
		return
	if _has_path():
		_clear_path()
	_in_melee = true
	_face_point(target.position)
	_breathe_at(target.position)


## Buildings: the breath gives them lava contact from up to 5 m away.
func _bombard_building(building, delta: float) -> void:
	if not breathes_fire():
		super._bombard_building(building, delta)
		return
	var center: Vector3 = building.center_world()
	var dist: float = building.footprint_distance_to(Vector2(position.x, position.z))
	if dist > FlameBurst.RANGE * BREATH_HOLD_FRAC:
		_in_melee = false
		if not _approach(center, delta):
			_clear_building_target()
			_retarget_or_idle()
			return
		_face_point(center)
		return
	if _has_path():
		_clear_path()
	_in_melee = true
	_face_point(center)
	_breathe_at(center)


func tick(delta: float) -> void:
	if _breath_time > 0.0 or _breath_reload > 0.0:
		_tick_breath(delta)
	super.tick(delta)


## Opens a breath toward `point` once the last one is over and reloaded.
func _breathe_at(point: Vector3) -> void:
	attack_anim = BREATH_ANIM
	_face_point(point)
	if _breath_time > 0.0 or _breath_reload > 0.0:
		return
	_breath_time = Balance.FIRERAM_FLAME_DURATION
	_breath_check = 0.0   # first area check right away
	_breath_seq += 1
	_breath_struck.clear()
	_show_breath_jet()
	_no_combat_timer = 0.0
	anim_base_name = attack_anim
	anim_start_ms = Time.get_ticks_msec() - BREATH_ANIM_OPEN_MS   # her mouth opens with the flames
	if is_inside_tree():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_sfx(&"fireram_burst"):
			audio.play_sfx(&"fireram_burst", position)
			return
	_emit_combat_hit(&"throw")


## A started breath always finishes (like the fire ram's burst), in her facing at each check; then
## FIRERAM_COOLDOWN_FULL_CREW to reload.
func _tick_breath(delta: float) -> void:
	_breath_reload = maxf(_breath_reload - delta, 0.0)
	if _breath_time <= 0.0:
		return
	if state == State.DEAD:
		_breath_time = 0.0
		_hide_breath_jet()
		return
	_breath_time -= delta
	_breath_check -= delta
	if _breath_check <= 0.0:
		_breath_check = FlameBurst.CHECK_INTERVAL
		var forward: Vector3 = Vector3(facing.x, 0.0, facing.z)
		forward = forward.normalized() if forward.length_squared() > 0.000001 else Vector3(0, 0, 1)
		FlameBurst.apply(self, position, forward, _breath_struck, _breath_flamed, true,
			tree_manager, wood_pile_manager)
	if _breath_time > 0.0:
		_hold_breath_pose()
		_place_breath_jet()
	else:
		_hide_breath_jet()
		_breath_time = 0.0
		_breath_reload = Balance.FIRERAM_COOLDOWN_FULL_CREW
		if anim_base_name == BREATH_ANIM:   # on to the closing frames
			anim_start_ms = Time.get_ticks_msec() - BREATH_ANIM_OPEN_MS - BREATH_ANIM_OPEN_SPAN_MS


## The flames of the breath in the world (user spec 2026-12-22: visible like the fire ram's;
## the sprite only shows the spark at her mouth). In-game only, built with the first breath.
var _breath_jet: FlameJet = null
## Her mouth in the breath sheets: height and distance in front of her (metres at 2,2 m).
const BREATH_MOUTH_HEIGHT: float = 1.68
const BREATH_MOUTH_FORWARD: float = 0.60
## The sheet's frames with the open mouth: from this time on, for so long. They repeat while
## the breath lasts (1,1 s; the whole sheet runs 0,8 s and shows them only 0,3 s).
const BREATH_ANIM_OPEN_MS: int = 300
const BREATH_ANIM_OPEN_SPAN_MS: int = 300
## The frames after them, in which her mouth closes and she straightens up.
const BREATH_ANIM_CLOSE_MS: int = 200


## Keeps the sprite's mouth open: back to the first open frame when the last one is over.
func _hold_breath_pose() -> void:
	if anim_base_name != BREATH_ANIM:
		return
	var now: int = Time.get_ticks_msec()
	if now - anim_start_ms >= BREATH_ANIM_OPEN_MS + BREATH_ANIM_OPEN_SPAN_MS:
		anim_start_ms = now - BREATH_ANIM_OPEN_MS


func _show_breath_jet() -> void:
	if not is_inside_tree():
		return
	if _breath_jet == null:
		_breath_jet = FlameJet.create(self, FlameJet.BREATH_QUADS)
	_place_breath_jet()
	_breath_jet.visible = true


func _place_breath_jet() -> void:
	if _breath_jet == null:
		return
	var forward: Vector3 = Vector3(facing.x, 0.0, facing.z)
	forward = forward.normalized() if forward.length_squared() > 0.000001 else Vector3(0, 0, 1)
	_breath_jet.place_breath(position, forward, terrain_data, BREATH_MOUTH_HEIGHT,
		BREATH_MOUTH_FORWARD, Balance.FIRERAM_FLAME_DURATION - _breath_time, _breath_time)


func _hide_breath_jet() -> void:
	if _breath_jet != null:
		_breath_jet.visible = false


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
		if _cast_dist(origin, target, spell, target_unit, ctx) > spell.cast_range + Watchtower.TOWER_RANGE_BONUS:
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
		if _cast_dist(ship.position, target, spell, target_unit, ctx) > spell.cast_range + Balance.AIRSHIP_RANGE_BONUS:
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
	var dist: float = _cast_dist(position, pending_target, pending_spell, pending_target_unit, pending_ctx)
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
	var centre: Vector3 = pending_target
	var golem: Golem = aimed_golem(pending_target, pending_spell, pending_target_unit, pending_ctx)
	if golem != null:
		centre = golem.position   # up to the rim of her hit circle (see _cast_dist)
		reach += golem.hit_radius()
	if _cast_goal != Vector3.INF and _flat_dist(_cast_goal_for, centre) < 1.0:
		return _cast_goal
	_cast_goal_for = centre
	_cast_goal = _reachable_spot_in_range(stand_off_point(position, centre, reach), centre, reach)
	return _cast_goal


## The enemy golem a damage spell aims at (Spell.reaches_body): the locked one, else the one
## whose hit circle holds the aimed point (the nearest middle, if several do), or null.
func aimed_golem(target: Vector3, spell: Spell, locked: Unit, ctx: SpellContext) -> Golem:
	if spell == null or not spell.reaches_body:
		return null
	if locked != null:
		return (locked as Golem) if is_instance_valid(locked) and locked is Golem else null
	if ctx == null or ctx.unit_manager == null:
		return null
	var best: Golem = null
	var best_d: float = INF
	for u in ctx.unit_manager.vehicles:
		if not is_instance_valid(u) or not (u is Golem) or u.state == State.DEAD or u.tribe_id == tribe_id:
			continue
		var d: float = _flat_dist(u.position, target)
		if d <= u.hit_radius() and d < best_d:
			best_d = d
			best = u as Golem
	return best


## Distance that counts for the cast range: to the aimed point — for a damage spell on an enemy
## golem to the rim of her hit circle (user spec 2026-12-22), so a giant is cast at from farther off.
func _cast_dist(from: Vector3, target: Vector3, spell: Spell, locked: Unit, ctx: SpellContext) -> float:
	var d: float = _flat_dist(from, target)
	var golem: Golem = aimed_golem(target, spell, locked, ctx)
	return d if golem == null else minf(d, UnitManager.body_dist(from, golem))


func _reachable_spot_in_range(stand_off: Vector3, target: Vector3, reach: float) -> Vector3:
	if nav_grid == null:
		return stand_off
	var home: int = nav_grid.island_at(nav_grid.nearest_walkable_cell(
		nav_grid.world_to_cell(position)))
	var so_cell: Vector2i = nav_grid.world_to_cell(stand_off)
	if nav_grid.is_cell_walkable(so_cell) and nav_grid.island_at(so_cell) == home:
		return stand_off
	if _can_swim and nav_grid.is_cell_swimmable(so_cell):
		return stand_off   # the lamia casts from the water just as well
	var centre: Vector2i = nav_grid.world_to_cell(target)
	var r: int = int(ceil(reach / TerrainData.CELL_SIZE))
	var best: Vector3 = stand_off
	var best_d: float = INF
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c: Vector2i = centre + Vector2i(dx, dz)
			if not nav_grid.is_cell_walkable(c):
				continue
			var w: Vector3 = nav_grid.cell_to_world(c)
			if _flat_dist(w, target) > reach:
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
	if _flight_len > 0.0 and (tribe == null or tribe.shaman_kind != ShamanKind.FAIRY_QUEEN):
		return &"fly"   # the harpy's cliff flight (the fairy queen hovers all the time: no own clip)
	if state == State.CAST and not _casting:
		return &"walk"
	var base: StringName = super._anim_base()
	if base == BREATH_ANIM and _between_breaths():
		return &"idle"
	return base


## Reloading her breath: she closes her mouth, stands calm and draws breath again just before the
## next jet, instead of repeating the sheet without flames.
func _between_breaths() -> bool:
	return breathes_fire() and _breath_time <= 0.0 \
		and _breath_reload > BREATH_ANIM_OPEN_MS / 1000.0 \
		and _breath_reload < Balance.FIRERAM_COOLDOWN_FULL_CREW - BREATH_ANIM_CLOSE_MS / 1000.0


# --- Death (kill bonus) -------------------------------------------------------------

func _die() -> void:
	_breath_time = 0.0   # a dead dragon maid breathes no more fire
	_hide_breath_jet()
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
	var killer = last_attacker
	if killer == null or not is_instance_valid(killer):
		return
	var killer_tribe: Tribe = killer.tribe
	if killer_tribe == null or killer_tribe == tribe or tribe == null:
		return
	killer_tribe.grant_bonus_mana(tribe.mana_rate() * 60.0 * KILL_BONUS_SHARE)
