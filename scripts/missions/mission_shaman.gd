class_name MissionShaman extends RefCounted

## A hostile shaman led by a mission's script instead of an AI (campaign I.6, the harpy). She
## stays behind her people, casts to a fixed rhythm whatever mana her tribe makes, and flies
## home beaten instead of dying. The mission calls tick() and moves `post` along with its army.

signal beaten   ## her last hit: she kneels, then flies home
signal got_home

enum Mode {
	WAIT,     ## does nothing of her own: the mission orders her about
	FIGHT,
	BEATEN,   ## on her knees
	FLEEING,  ## on her way home, nobody can hurt her
	HOME,
}

const THINK_INTERVAL: float = 0.25
## Directions she tries when she backs off, degrees from "straight away from the enemy".
const BACK_ANGLES: Array[float] = [0.0, 35.0, -35.0, 70.0, -70.0, 100.0, -100.0]

## Spell id -> seconds between two casts, and until the first one.
var rhythm: Dictionary = Balance.MISSION_SHAMAN_RHYTHM.duplicate()
## Her place on the field: here she stands while she sees nobody, and she backs off no further
## than MISSION_SHAMAN_LEASH from it (Vector3.INF: where the fight finds her).
var post: Vector3 = Vector3.INF
var home: Vector3 = Vector3.ZERO
var mode: Mode = Mode.WAIT
## Casts released so far, per spell id.
var casts: Dictionary = {}

var _d: MissionDirector = null
var _shaman: Shaman = null
var _spells: Dictionary = {}
var _left: Dictionary = {}
var _casting: Spell = null
var _pause: float = 0.0
var _back_left: float = 0.0   # until she may back off again
var _think: float = 0.0
var _kneeling: float = 0.0
## The one the last bolt was meant for: the next one goes elsewhere if it can.
var _struck: Unit = null


func _init(director: MissionDirector, shaman: Shaman, p_home: Vector3) -> void:
	_d = director
	_shaman = shaman
	home = p_home
	shaman.spare_life = true
	for spell in Spell.create_player_set():
		if rhythm.has(spell.id):
			_spells[spell.id] = spell


func shaman() -> Shaman:
	return _shaman if MissionDirector.is_alive(_shaman) else null


func fight() -> void:
	mode = Mode.FIGHT
	_casting = null
	if post == Vector3.INF:
		post = _shaman.position
	for id in rhythm:
		_left[id] = float(rhythm[id][1])


## Back under the mission's orders, a cast under way is called off.
func hold() -> void:
	mode = Mode.WAIT
	_casting = null


## Her army is gone: she breaks off and flies home, and nobody can hurt her on the way.
func leave() -> void:
	var s: Shaman = shaman()
	if s == null or mode not in [Mode.WAIT, Mode.FIGHT]:
		return
	_casting = null
	s.at_mercy = true
	s._sync_soa_flags()
	mode = Mode.FLEEING
	_d.see(s.position, Balance.MISSION_SHAMAN_SEEN_RADIUS, Balance.MISSION_SHAMAN_SEEN_TIME)
	_go_home(s)


## At `pos` at once, whole and under the mission's orders, wherever she was, in the air too.
func fetch(pos: Vector3) -> void:
	var s: Shaman = shaman()
	if s == null:
		return
	hold()
	_heal(s)
	if s.in_flight():
		s._end_flight()
	_d.bring_back(s, pos)
	s.order_move(s.position)


func tick(delta: float) -> void:
	var s: Shaman = shaman()
	if s == null or not s.in_world:
		return
	if s.at_mercy and (mode == Mode.WAIT or mode == Mode.FIGHT):
		mode = Mode.BEATEN
		_casting = null
		_kneeling = 0.0
		_d.see(s.position, Balance.MISSION_SHAMAN_SEEN_RADIUS, Balance.MISSION_SHAMAN_SEEN_TIME)
		beaten.emit()
	match mode:
		Mode.FIGHT:
			_pause -= delta
			_back_left -= delta
			for id in _left:
				_left[id] = maxf(0.0, _left[id] - delta)
			_think -= delta
			if _think <= 0.0:
				_think = THINK_INTERVAL
				_fight(s)
		Mode.BEATEN:
			if s.state == Unit.State.SIT:   # not while she still flies or tumbles
				_kneeling += delta
			if _kneeling >= Balance.MISSION_SHAMAN_KNEEL_TIME:
				s.rise_from_mercy()
				_go_home(s)
				mode = Mode.FLEEING
		Mode.FLEEING:
			if MissionDirector.flat_distance(s.position, home) < 2.5 and not s.in_flight():
				_heal(s)
				mode = Mode.HOME
				got_home.emit()
			elif s.state == Unit.State.IDLE:
				_go_home(s)


func _go_home(s: Shaman) -> void:
	if not s.fly_away_to(home, Balance.MISSION_SHAMAN_FLIGHT_LIFT):
		s.order_move(home)


## Home again: whole, and mortal like before (spare_life stays).
func _heal(s: Shaman) -> void:
	s.at_mercy = false
	s.health = s.max_health
	s._sync_soa_flags()


# --- The fight -------------------------------------------------------------------------------

func _fight(s: Shaman) -> void:
	if _casting != null:
		if _casting.charges < 1:
			_left[_casting.id] = float(rhythm[_casting.id][0])
			_pause = Balance.MISSION_SHAMAN_CAST_GAP
			casts[_casting.id] = int(casts.get(_casting.id, 0)) + 1
			_casting = null
		elif s.pending_spell == _casting:
			return   # on it
		else:
			_left[_casting.id] = maxf(_left[_casting.id], Balance.MISSION_SHAMAN_RETRY)   # interrupted
			_casting = null
	if not s.can_take_orders():
		return
	var foes: Array[Unit] = _foes(s)
	if _pause <= 0.0 and _cast_due(s, foes):
		return
	if not s.in_flight():
		_keep_distance(s, foes)


## Whom she sees and may aim at: enemies on the map, siege engines and ships with a crew too.
func _foes(s: Shaman) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in _d.unit_manager.get_units_in_radius(s.position, Balance.MISSION_SHAMAN_SIGHT):
		if u.tribe_id != s.tribe_id and u.state != Unit.State.DEAD \
				and (u.is_targetable() or (u is CrewedVehicle and u.tribe_id >= 0)):
			out.append(u)
	return out


## The dearest spell that is due and finds a target.
func _cast_due(s: Shaman, foes: Array[Unit]) -> bool:
	for id in rhythm:
		if _left[id] > 0.0 or not _spells.has(id):
			continue
		var spell: Spell = _spells[id]
		var at: Vector3 = _target(s, spell, foes)
		if at == Vector3.INF:
			continue
		spell.charges = 1   # the script gives it, not her tribe's mana
		if s.order_cast(spell, at, _d.commands.spell_context):
			_casting = spell
			return true
	return false


## Where `spell` goes, Vector3.INF for nowhere: the bolt at the strongest one, the ball and the
## swarm into the thickest crowd; with nobody near, bolt and ball at a building.
func _target(s: Shaman, spell: Spell, foes: Array[Unit]) -> Vector3:
	var reach: float = spell.cast_range + Balance.MISSION_SHAMAN_STEP_UP
	# The swarm finds its crowd itself once it is near.
	var around: float = Balance.SWARM_RADIUS * 2.0 if spell.id == &"swarm" else Balance.FIREBALL_SPLASH_RADIUS
	var best: Unit = null
	var best_score: float = -INF
	for u in foes:
		var dist: float = MissionDirector.flat_distance(s.position, u.position)
		if dist > reach or _d.commands.spell_ward_at(s.tribe, u.position) != null:
			continue
		var crowd: int = 0
		for other in foes:
			if MissionDirector.flat_distance(u.position, other.position) <= around:
				crowd += 1
		var score: float = float(crowd) - dist * 0.15
		if spell.id == &"lightning":
			score += minf(float(u.health), float(Balance.LIGHTNING_UNIT_DAMAGE)) * 0.1
			if u is CrewedVehicle:
				score += 30.0
			if u == _struck:
				score -= 100.0
		elif spell.id == &"swarm" and crowd < Balance.SWARM_SEEK_MIN_UNITS:
			continue   # not for one or two
		if score > best_score:
			best_score = score
			best = u
	if best != null:
		if spell.id == &"lightning":
			_struck = best
		return best.position
	if foes.is_empty() and spell.id != &"swarm":
		return _building_near(s, reach)
	return Vector3.INF


func _building_near(s: Shaman, reach: float) -> Vector3:
	var best: Vector3 = Vector3.INF
	var best_d: float = reach
	for b in _d.building_manager.buildings:
		if not is_instance_valid(b) or b.tribe_id == s.tribe_id or b.tribe_id < 0 or b.health <= 0 \
				or not b.is_attackable():
			continue
		var at: Vector3 = b.center_world()
		var dist: float = MissionDirector.flat_distance(s.position, at)
		if dist < best_d and _d.commands.spell_ward_at(s.tribe, at) == null:
			best_d = dist
			best = at
	return best


## Backs off from whoever comes close, closes up with her post, follows her own people when the fight moves on, and
## goes to her post when nobody is in sight.
func _keep_distance(s: Shaman, foes: Array[Unit]) -> void:
	if foes.is_empty():
		if MissionDirector.flat_distance(s.position, post) > 3.0:
			_walk(s, post)
		elif s.state == Unit.State.ATTACK:
			s.order_move(s.position)
		return
	var nearest: Unit = null
	var near: float = INF
	var away: Vector3 = Vector3.ZERO
	for u in foes:
		var from: Vector3 = (s.position - u.position) * Vector3(1, 0, 1)
		var dist: float = maxf(from.length(), 0.1)
		away += from / (dist * dist * dist)
		if dist < near:
			near = dist
			nearest = u
	if near < Balance.MISSION_SHAMAN_KEEP_MIN:
		if _back_left > 0.0:
			return   # caught up with: she stands and hits back
		var spot: Vector3 = _spot_back(s, away, nearest.position)
		if spot != Vector3.INF:
			_back_left = Balance.MISSION_SHAMAN_BACK_EVERY
			_walk(s, spot)
	elif MissionDirector.flat_distance(s.position, post) > Balance.MISSION_SHAMAN_LEASH:
		_walk(s, post)   # her people have moved on: alone she would be caught
	elif near > Balance.MISSION_SHAMAN_KEEP_MAX and _front(s, nearest) < near - Balance.MISSION_SHAMAN_KEEP_MIN:
		_walk(s, Unit.stand_off_point(s.position, nearest.position, Balance.MISSION_SHAMAN_KEEP_MAX - 2.0))
	elif s.state == Unit.State.ATTACK or (s.state == Unit.State.MOVE and near > Balance.MISSION_SHAMAN_KEEP_BACK):
		s.order_move(s.position)   # no brawl, no walking off further than she has to


func _walk(s: Shaman, to: Vector3) -> void:
	if s.state != Unit.State.MOVE or s.waypoint_queue.is_empty() \
			or MissionDirector.flat_distance(s.waypoint_queue[-1], to) > 3.0:
		s.order_move(to)


## A spot to back off to: about MISSION_SHAMAN_KEEP_BACK from the enemy, reachable in a
## straight line; Vector3.INF when she is cornered.
func _spot_back(s: Shaman, away: Vector3, foe: Vector3) -> Vector3:
	if away.length_squared() < 0.000001:
		away = home - s.position
	away = (away * Vector3(1, 0, 1)).normalized()
	var best: Vector3 = Vector3.INF
	var best_gain: float = MissionDirector.flat_distance(s.position, foe) + 1.0
	for angle in BACK_ANGLES:
		var dir: Vector3 = away.rotated(Vector3.UP, deg_to_rad(angle))
		var reach: float = 0.0
		while reach < Balance.MISSION_SHAMAN_KEEP_BACK - 2.0:
			var next: Vector3 = s.position + dir * (reach + 1.0)
			var out: float = MissionDirector.flat_distance(next, post)
			if not _d.nav.is_cell_walkable(_d.nav.world_to_cell(next)) or (out > Balance.MISSION_SHAMAN_LEASH \
					and out > MissionDirector.flat_distance(s.position, post)):
				break
			reach += 1.0
		var spot: Vector3 = s.position + dir * reach
		var gain: float = MissionDirector.flat_distance(spot, foe)
		if gain > best_gain:
			best_gain = gain
			best = spot
		if reach >= Balance.MISSION_SHAMAN_KEEP_BACK - 2.0:
			break
	return best


## How close her own people have got to `foe`.
func _front(s: Shaman, foe: Unit) -> float:
	var best: float = INF
	for u in _d.unit_manager.get_units_in_radius(foe.position, Balance.MISSION_SHAMAN_SIGHT):
		if u != s and u.tribe_id == s.tribe_id and u.state != Unit.State.DEAD:
			best = minf(best, MissionDirector.flat_distance(u.position, foe.position))
	return best
