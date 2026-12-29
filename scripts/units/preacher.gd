class_name Preacher extends Unit

## Converter unit trained at the temple (Tempel). Pacifies nearby enemy units
## (they sit down and are converted to his tribe after a random per-target
## time) while he stands and channels (CAST state, cast animation). Never
## converts shamans or other preachers; an enemy preacher in range triggers a
## melee PRIEST DUEL instead — the trance breaks and the released units join
## the fight against him (handled in Unit._tick_sit). Slightly tougher than a
## brave; brawls at brave strength.

## Conversion (channel) range — deliberately below the firewarrior's
## FIRE_RANGE, so fireballs can interrupt conversions from outside.
const CONVERT_RANGE: float = Balance.PREACHER_CONVERT_RANGE
## Random per-target conversion duration.
const CONVERT_TIME_MIN: float = Balance.PREACHER_CONVERT_TIME_MIN
const CONVERT_TIME_MAX: float = Balance.PREACHER_CONVERT_TIME_MAX
## Fight inertia: chance per pacify attempt that an already-fighting unit
## keeps brawling instead of sitting down (retried on the next scan).
const FIGHT_INERTIA_CHANCE: float = 0.4

## Seconds between chant sounds while standing and channeling.
const PREACH_SOUND_INTERVAL: float = 2.0

## Melee attack-kind chances (see Unit._roll_attack_kind): shoves much more
## often than the default and never kicks (the rest falls back to punch).
const PREACHER_SHOVE_CHANCE: float = Balance.PREACHER_SHOVE_CHANCE
const PREACHER_KICK_CHANCE: float = Balance.PREACHER_KICK_CHANCE

## Enemy this preacher walks toward to convert (untyped: may be freed).
var _convert_target = null
var _preach_sound_timer: float = 0.0
var _sermon_targets: Array[Unit] = []


## One slot per listener, including the warm-up against resistant units.
## Revalidate on admission so death, interruption and conversion free a slot
## without needing callbacks on every way a unit can leave SIT.
func reserve_sermon_target(target: Unit) -> bool:
	for i in range(_sermon_targets.size() - 1, -1, -1):
		var u: Unit = _sermon_targets[i]
		if not is_instance_valid(u) or u.state == State.DEAD \
				or not (u.sermon_warming_for(self) or (u.state == State.SIT and u.converting_preacher == self)):
			_sermon_targets.remove_at(i)
		elif u == target:
			return true
	if _sermon_targets.size() >= Balance.PREACHER_MAX_TARGETS:
		return false
	_sermon_targets.append(target)
	return true


## Sets the approach focus AND stamps the reverse claim on the target (see
## _claimed_by_peer: O(1) instead of a loop over the tribe's preacher list).
## The reverse field is validated back against this preacher at read time, so
## it never needs clearing — assigning null only drops our own side.
func _set_convert_target(t) -> void:
	_convert_target = t
	if t != null and is_instance_valid(t):
		t._convert_claim = self


func _init() -> void:
	max_health = Balance.PREACHER_HP
	health = max_health
	speed = Balance.PREACHER_SPEED


func unit_kind() -> StringName:
	return &"preacher"


## Chant kind for the channeling sermon: an ENEMY preacher sings a different,
## darker chant than our own, so a foreign sermon is audible as such (user
## request). Perspective is the local player — the same one the selection and
## move sounds use. A hypnotized enemy preacher counts as ours while the
## hypnosis lasts: he preaches for us. Single source of the rule, because the
## stationed preachers (watchtower, airship deck) chant through their own copies
## of the timer block.
func chant_sfx_kind() -> StringName:
	return &"preach" if tribe_id == GameState.PLAYER_TRIBE else &"preach_enemy"


func _is_combatant() -> bool:
	return true


func _shove_chance() -> float:
	return PREACHER_SHOVE_CHANCE


func _kick_chance() -> float:
	return PREACHER_KICK_CHANCE


func _tick_state(delta: float) -> void:
	if state == State.CAST:
		_tick_convert(delta)
	else:
		super._tick_state(delta)


## Prefer converting over brawling — normal enemies pull the preacher into
## CAST (approach + channel); preachers/shamans are attacked in melee. Runs
## from IDLE and while marching (attack-move, Unit._tick_move). Multiple
## preachers spread out: the approach focus prefers a target no other own
## preacher is already handling (phase 7i).
func _engage_on_sight(delta: float) -> bool:
	if not _due_to_scan(delta):
		return false
	var enemy: Unit = _scan_for_enemy(AGGRO_RADIUS)
	if enemy == null:
		return _try_engage_building()   # lowest-priority fallback (phase 7g)
	if enemy.is_conversion_immune():
		_begin_attack(enemy)   # priest duel (or shaman) -> melee
		return true
	# Convertible: prefer an unclaimed target so preachers fan out instead of
	# piling onto the same crowd (falls back to the nearest if all are claimed).
	var focus: Unit = _pick_convert_focus()
	_set_convert_target(focus if focus != null else enemy)
	_set_state(State.CAST)
	return true


## True when another OWN preacher is already converting `u` (it sits under him)
## or walking toward it as its focus. O(1) via the target's fields (C2.5, was
## a loop over the tribe's preacher LIST — with ~100 preachers per army in the
## stress test that alone cost 150-300 us per scan): the sitting case reads
## u.converting_preacher, the approach case reads the reverse claim stamped by
## _set_convert_target. Both are validated back against the preacher, so stale
## fields never count. Known (rare) drift from the old loop: only the LAST
## claimer is remembered — if it gives the target up while an earlier claimer
## is still approaching, the target briefly reads as free again (the old
## nearest_any fallback double-teams in that situation anyway).
func _claimed_by_peer(u: Unit) -> bool:
	if u == null:
		return false
	if u.state == State.SIT:
		var cp = u.converting_preacher
		return cp != null and is_instance_valid(cp) and cp != self \
			and cp.state != State.DEAD and cp.tribe_id == tribe_id
	var c = u._convert_claim
	return c != null and is_instance_valid(c) and c != self \
		and c.state != State.DEAD and c.tribe_id == tribe_id \
		and (c as Preacher)._convert_target == u


## Nearest convertible enemy in range, preferring one no peer preacher has
## claimed; returns null when nobody convertible is in range.
func _pick_convert_focus() -> Unit:
	if path_service == null:
		return null
	var nearest_free: Unit = null
	var d_free: float = INF
	var nearest_any: Unit = null
	var d_any: float = INF
	# Enemies-only candidates from the shared block cache (C3; SIT included).
	for u in path_service.get_enemy_candidates_cached(
			position, AGGRO_RADIUS, tribe_id):
		if u == self or u.state == State.SIT or u.is_conversion_immune() \
				or not u.is_targetable() or u.is_airborne():
			continue   # deck crew are no legitimate target (user bug)
		var d: float = _flat_dist(position, u.position)
		if d < d_any:
			d_any = d
			nearest_any = u
		if not _claimed_by_peer(u) and d < d_free:
			d_free = d
			nearest_free = u
	return nearest_free if nearest_free != null else nearest_any


## Explicit attack order: convertible enemies are converted (walk into range,
## then channel); enemy preachers/shamans get the normal melee attack.
func order_attack(enemy: Unit) -> void:
	if not can_take_orders():
		return
	if enemy != null and is_instance_valid(enemy) and enemy.state != State.DEAD \
			and enemy.tribe_id != tribe_id and not enemy.is_conversion_immune() \
			and not enemy.is_airborne():
		_end_attack()   # clears _target_ordered — re-set it below (sticky order)
		_set_convert_target(enemy)
		_target_ordered = true   # march to THIS one; the auto-scan must not drop it
		_set_state(State.CAST)
		return
	# priest/shaman (conversion-immune) -> melee duel; an AIRBORNE enemy ends
	# up refused there too (_begin_attack: melee cannot reach a flyer).
	super.order_attack(enemy)


## While assaulting a building, clear the entrance by CONVERTING convertible
## defenders (enemy priests / shamans are fought in melee instead). The building
## stays the target, so the assault resumes once the doorway is clear.
## Exception: a garrisoned WATCHTOWER — its crew is a protected reserve that
## can't be converted while housed, so the preacher tears the tower down in
## melee (free-standing convertibles nearby are still handled by normal aggro).
func _engage_assault_foe(foe: Unit) -> void:
	var b = attack_building
	if b != null and is_instance_valid(b) and b is Watchtower:
		_begin_attack(foe)
		return
	if foe != null and is_instance_valid(foe) and not foe.is_conversion_immune():
		_set_convert_target(foe)
		_set_state(State.CAST)
	else:
		_begin_attack(foe)


## CAST: channel on everything convertible in range; walk toward the focus
## target while nobody is in range; duel enemy preachers that come close.
func _tick_convert(delta: float) -> void:
	# Explicit order (right-click / AI / TribeCommands): march to the ordered
	# target and pacify it, regardless of the local auto-scan. Without this the
	# _refresh_conversion pass below discards a target outside AGGRO_RADIUS and
	# the preacher just stands there (user report). Priest/shaman orders never
	# reach here — they go to melee via super.order_attack.
	if _target_ordered:
		var ot = _convert_target
		if ot == null or not is_instance_valid(ot) or ot.state == State.DEAD \
				or ot.tribe_id == tribe_id or ot.is_conversion_immune() \
				or not ot.is_targetable() or ot.is_airborne():
			_target_ordered = false   # order void -> fall through to auto behaviour
		elif _flat_dist(position, ot.position) > CONVERT_RANGE * 0.85:
			if not _approach(ot.position, delta):
				_target_ordered = false   # unreachable (cliff) -> drop the order
				_resume_route_or_idle()
				return
			_face_point(ot.position)
			return   # still closing in — skip the auto-rescan that would drop it
		else:
			# Arrived: pacify the ordered target, then hand off to normal channeling.
			if ot.state != State.SIT:
				ot.begin_conversion(self,
					randf_range(CONVERT_TIME_MIN, CONVERT_TIME_MAX))
			_target_ordered = false
	if _due_to_scan(delta):
		_refresh_conversion()
		if state != State.CAST:
			return   # switched to duel/idle during the refresh
	var t = _convert_target
	if t != null and is_instance_valid(t) and t.state != State.DEAD:
		if _flat_dist(position, t.position) > CONVERT_RANGE * 0.85:
			_approach(t.position, delta)
			_face_point(t.position)
			return
	if _has_path():
		_clear_path()
	if t != null and is_instance_valid(t):
		_face_point(t.position)
	# Soft chant while standing and channeling (single sound file, throttled).
	_preach_sound_timer -= delta
	if _preach_sound_timer <= 0.0:
		_preach_sound_timer = PREACH_SOUND_INTERVAL
		_emit_combat_hit(chant_sfx_kind())
	# C2.5 cast hold: the pure channel stand (no approach focus) does nothing
	# until the next scheduled scan or chant — park it in the kernel; both
	# timers are reconstructed from the held time on drop (_on_hold_elapsed).
	if state == State.CAST and (t == null or not is_instance_valid(t)):
		_enter_soa_cast_hold(minf(_target_search_timer, _preach_sound_timer))


## Kernel-held time (HOLD_CAST) reaches the chant timer here (see
## Unit._on_hold_elapsed; the scan timer is handled generically).
func _on_hold_elapsed(elapsed: float) -> void:
	_preach_sound_timer -= elapsed


## Scan pass while channeling: duel-check, pacify up to the target limit in
## range (with fight inertia), pick a new approach focus, or go idle.
func _refresh_conversion() -> void:
	if path_service == null:
		_set_state(State.IDLE)
		return
	# A fighting enemy shaman in range breaks every sermon around her (10i, part
	# 2). The victims stand up on their own in _tick_sit; without this the
	# preacher would keep standing in CAST over nobody. Cheap here because the
	# whole scan is already throttled by _due_to_scan.
	if _preach_disturbed_by_enemy_shaman(self):
		_resume_route_or_idle()
		return
	# "Responsible" = at least one in-range convertible that is MINE to handle
	# (I just pacified it, or it already sits under me). A unit already sitting
	# under a PEER does NOT count — otherwise a second preacher pins itself
	# channeling next to a crowd another preacher is already converting instead
	# of fanning out (user report: several priests uselessly converting the same
	# person). With nobody of my own in range I walk to a free target, or — if
	# there is none — go idle rather than stand channeling over a peer's victim
	# (an idle preacher never re-grabs a SIT target, _scan_for_enemy skips them,
	# so this cannot oscillate).
	var responsible: bool = false
	# Approach focus for when nobody is MINE in range: prefer a target no peer
	# preacher has claimed (spread out), else the nearest one (phase 7i).
	var nearest_free: Unit = null
	var d_free: float = INF
	var nearest_any: Unit = null
	var d_any: float = INF
	# Enemies-only candidates from the shared block cache (C3): an uncapped
	# get_units_in_radius here once materialised HUNDREDS of units per casting
	# preacher per scan; the capped query fixed that, the cache now also
	# shares the collection between neighbouring preachers (SIT included).
	for u in path_service.get_enemy_candidates_cached(
			position, AGGRO_RADIUS, tribe_id):
		if u == self or u.state == State.DEAD or u.tribe_id == tribe_id:
			continue
		# Housed/protected units (e.g. a tower's crew reserve) are never a
		# conversion target — same guard as the tower/deck preacher ticks.
		if not u.is_targetable():
			continue
		# Airship passengers (and whirled bodies) are no legitimate target
		# either: begin_conversion refuses them, so latching on here only
		# pinned this preacher on something that can never say yes (user bug —
		# it stood channelling under a passing ship). Asked BEFORE the duel
		# check on purpose: a flying priest is out of melee reach as well,
		# _begin_attack would refuse him anyway.
		if u.is_airborne():
			continue
		var d: float = _flat_dist(position, u.position)
		if u.is_conversion_immune():
			# An enemy priest in range breaks the channel: melee duel. The
			# sitting units stand up and join in (see Unit._tick_sit).
			if u is Preacher and d <= CONVERT_RANGE:
				_convert_target = null
				_begin_attack(u)
				return
			continue
		if d <= CONVERT_RANGE:
			if u.state == State.SIT:
				# Already sitting: only one under MY spell keeps me here. A unit
				# sitting under a peer is not my job — don't get pinned on it.
				if u.converting_preacher == self:
					responsible = true
				continue
			# In range and NOT a peer's victim: this one is mine to work on, so I
			# stay and channel (responsible) even if fight-inertia holds the actual
			# pacify for a scan — leaving now would let it hit me and drag me into
			# a melee it never gets converted from (regression fix).
			responsible = true
			if u.state == State.ATTACK and randf() < FIGHT_INERTIA_CHANCE:
				continue
			u.begin_conversion(self, randf_range(CONVERT_TIME_MIN, CONVERT_TIME_MAX))
		elif u.state != State.SIT:
			if d < d_any:
				d_any = d
				nearest_any = u
			if not _claimed_by_peer(u) and d < d_free:
				d_free = d
				nearest_free = u
	if responsible:
		_convert_target = null   # stand and channel over my own target(s)
		return
	# Not tied to anyone in range: walk to a target of my own — prefer an
	# unclaimed one so preachers fan out (user report: no double-teaming).
	var nearest: Unit = nearest_free if nearest_free != null else nearest_any
	if nearest != null:
		_set_convert_target(nearest)
		return
	# Nothing of my own to convert (everyone in range is a peer's already, and
	# nothing free is near): resume a building assault or the pending
	# (attack-)move, else go idle — do NOT stand channeling over another
	# preacher's victim.
	_resume_route_or_idle()


## Leaves CAST the way every other unit leaves a fight (Unit._retarget_or_idle):
## a pending building assault first, then the pending (attack-)move route, else
## idle. Until 2026-09-06 every CAST exit was a bare IDLE — the attack-move's
## waypoint_queue survived untouched, but nothing ever restarted it, so a preacher
## sent on an attack-move stopped for good after its first conversion (user
## report) and a patrol route broke at the first sermon. Deliberately NOT the
## base _retarget_or_idle: that scans and _begin_attack()s the nearest enemy,
## which for a preacher means brawling a convertible instead of preaching — the
## resumed march re-enters CAST itself via _tick_move -> _engage_on_sight.
func _resume_route_or_idle() -> void:
	_convert_target = null
	if _building_target_valid():
		_set_state(State.ATTACK)
	elif not waypoint_queue.is_empty():
		_start_path_to(waypoint_queue[0])
	else:
		_set_state(State.IDLE)


## Cast frames only while standing and channeling; walk while approaching.
func _anim_base() -> StringName:
	if state == State.CAST:
		return &"walk" if _has_path() else &"cast"
	return super._anim_base()