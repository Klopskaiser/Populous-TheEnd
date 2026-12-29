class_name FlakBolt extends Node3D

## Bolt of the crossbow flak (CrossbowFlak, test unit 2026-12-11).
##
## No physics: flies in tick(delta) (driven by the UnitManager's projectile list;
## tests tick it manually) STRAIGHT along its launch direction at a fixed SPEED
## until it has covered the flak's fire range, then it drops into the ground.
## Unlike the fireball it never homes — the flak leads its target instead.
##
## In height it GLIDES like the firewarrior fireball (user spec 2026-12-11): it
## keeps FLY_HEIGHT above the ground, rising over hills and sinking into dips
## (at most MAX_CLIMB_SLOPE per metre, see glide_y), so small terrain ripples no
## longer send it over the heads in the next hollow. A real wall stops it.
##
## On the way it PIERCES: every unit whose centre passes within HIT_RADIUS of the
## flight line takes a full hit (damage + the firewarrior fireball's hit reaction,
## see _react) and uses up one of MAX_HITS; units within GRAZE_RADIUS only take
## the graze damage. Friendly fire is on (like the catapult) — only the shooter's
## own crew is spared. A golem takes full damage without any reaction and stops
## the bolt; so do terrain walls (the fireball's wall rule). A building does too,
## but only after HALF its cut along the flight line (user spec 2026-12-11: units
## close to a wall were never hit, the footprint swallowed the bolt first); an
## enemy building takes FLAK_BOLT_BUILDING_DAMAGE once.
##
## Trees (user spec 2026-12-12): a tree whose trunk lies within HIT_RADIUS of
## the flight line (a full hit; grazes do nothing) loses one growth stage
## without giving wood (TreeManager.damage_tree) — on its last stage it is
## felled. Each struck tree uses up one of MAX_HITS like a unit; the bolt flies
## on. Hits are taken in flight order, trees and units mixed.
##
## Shooter references are untyped — the flak may be destroyed mid-flight.

const SPEED: float = Balance.FLAK_BOLT_SPEED
const DAMAGE: int = Balance.FLAK_BOLT_DAMAGE
const BUILDING_DAMAGE: int = Balance.FLAK_BOLT_BUILDING_DAMAGE
const MAX_HITS: int = Balance.FLAK_BOLT_MAX_HITS
const HIT_RADIUS: float = Balance.FLAK_BOLT_HIT_RADIUS
const GRAZE_RADIUS: float = Balance.FLAK_BOLT_GRAZE_RADIUS
const GRAZE_DAMAGE: int = Balance.FLAK_BOLT_GRAZE_DAMAGE
const FLY_HEIGHT: float = Balance.FLAK_BOLT_HEIGHT
const HIT_HEIGHT: float = Balance.FLAK_BOLT_HIT_HEIGHT
## Tree height per unit of model scale (trees are struck up to their top).
const TREE_HEIGHT_PER_SCALE: float = Balance.FLAK_BOLT_TREE_HEIGHT_PER_SCALE
const DROP_LENGTH: float = Balance.FLAK_BOLT_DROP_LENGTH
## Terrain is sampled this often along the flight (metres) — finer than a cell,
## so a one-cell wall or a building corner is never skipped.
const SAMPLE_STEP: float = 0.25
## Same wall limit as the fireball: rising ground steeper than this per metre
## travelled is a wall, not a slope.
const MAX_CLIMB_SLOPE: float = TerrainData.MAX_SLOPE

## Hit reactions (see _react); public for the tests.
const REACT_NONE: int = 0
const REACT_PUSH: int = 1
const REACT_ROLL: int = 2
const REACT_LIFT: int = 3

var shooter = null   # untyped: may be freed mid-flight
var shooter_tribe: int = -1
var path_service = null   # UnitManager (untyped: tests may pass null)
var terrain_data: TerrainData = null
var nav_grid: NavGrid = null
var building_manager = null
var done: bool = false
## How far (flat) the bolt flies before it lands in the ground.
var max_range: float = Balance.FLAK_BOLT_RANGE
## Full hits so far (the bolt stops at MAX_HITS).
var hits: int = 0

var _launch_from: Vector3 = Vector3.ZERO
## Flat flight direction (unit vector in XZ).
var _dir: Vector3 = Vector3.FORWARD
## Gliding height (before the drop at the end), see glide_y.
var _glide_y: float = 0.0
## Pitch of the last piece flown (visual only).
var _pitch: float = 0.0
## Flat distance flown.
var _travel: float = 0.0
## Inside a building footprint: flies on _pass_left metres, then sticks.
var _in_building: bool = false
var _pass_left: float = 0.0
## Units already hit or grazed by this bolt (instance ids) — once each.
var _touched: Dictionary = {}
var _mesh: MeshInstance3D = null

static var _shared_mesh: BoxMesh = null
static var _shared_mat: StandardMaterial3D = null
static var _tip_mesh: SphereMesh = null
static var _tip_mat: StandardMaterial3D = null

## Glowing tip (user spec 2026-12-11: the dark shaft alone was hard to see;
## 2026-12-12 larger, 0.07 -> 0.12 m, so the flight path reads better).
const TIP_COLOR: Color = Color(1.0, 0.82, 0.35)
## Whole flying bolt (shaft and tip) 15 % larger (user spec 2026-12-12, with the
## larger units and hit zones). Only the flying projectile, not the model's bolts.
const VISUAL_SCALE: float = 1.15
const TIP_RADIUS: float = 0.12 * VISUAL_SCALE
const SHAFT_SIZE: Vector3 = Vector3(0.05, 0.05, 0.7) * VISUAL_SCALE


## `from` is the muzzle (world, at FLY_HEIGHT), `aim` the lead point. The bolt
## flies flat along from->aim and on to `range`, gliding over the ground.
func setup(p_shooter, from: Vector3, aim: Vector3, p_range: float) -> void:
	shooter = p_shooter
	if p_shooter != null and is_instance_valid(p_shooter):
		shooter_tribe = p_shooter.tribe_id
		path_service = p_shooter.path_service
		terrain_data = p_shooter.terrain_data
		nav_grid = p_shooter.nav_grid
		building_manager = p_shooter.building_manager
	max_range = p_range
	position = from
	_launch_from = from
	_glide_y = from.y
	var flat: Vector3 = Vector3(aim.x - from.x, 0.0, aim.z - from.z)
	var d: float = flat.length()
	if d > 0.001:
		_dir = flat / d
	_orient()


func tick(delta: float) -> void:
	if done:
		return
	var remaining: float = SPEED * delta
	while remaining > 0.0 and not done:
		var step: float = minf(SAMPLE_STEP, remaining)
		remaining -= step
		_advance(step)


## Gliding height after a flat step from (wx, wz) to (x, z) at height `y`
## (user spec 2026-12-11, "half floating like the fireballs"): FLY_HEIGHT above
## the ground. Rising ground lifts the bolt — unless it rises more than
## MAX_CLIMB_SLOPE per metre, then it is a wall and the result is NAN. Falling
## ground lets it sink at most as steeply, so it neither drops off a cliff edge
## in one step nor sails on over the heads in a dip. Static: the flak runs the
## same rule before it fires (line_reaches).
static func glide_y(td: TerrainData, wx: float, wz: float, x: float, z: float,
		y: float, step: float) -> float:
	var ground: float = td.get_height(x, z)
	var floor_y: float = ground + FLY_HEIGHT
	if y < floor_y:
		# Hill or wall? Asked of the TERRAIN alone, like the fireball.
		if ground - td.get_height(wx, wz) > MAX_CLIMB_SLOPE * maxf(step, 0.001):
			return NAN
		return floor_y
	return maxf(floor_y, y - MAX_CLIMB_SLOPE * step)


## Flat length of the line from `entry` along `dir` through the building
## footprint(s) it has just entered (sampled like the flight, capped).
static func building_cut(nav: NavGrid, entry: Vector3, dir: Vector3) -> float:
	var cut: float = 0.0
	while cut < 12.0:
		var p: Vector3 = entry + dir * (cut + SAMPLE_STEP)
		if not nav.is_cell_blocked_by_building(nav.world_to_cell(p)):
			break
		cut += SAMPLE_STEP
	return cut + SAMPLE_STEP


## Does a bolt fired from `from` reach `aim` (flat distance)? The same rules as
## the flight: a terrain wall stops it; a building stops it after half its cut.
## `building_target`: the aim is that building — entering its footprint counts
## as reached (any other building in front blocks). Used by CrossbowFlak so it
## does not fire into a cliff but moves up instead (user spec 2026-12-11).
static func line_reaches(td: TerrainData, nav: NavGrid, from: Vector3, aim: Vector3,
		building_target = null) -> bool:
	var flat: Vector3 = Vector3(aim.x - from.x, 0.0, aim.z - from.z)
	var dist: float = flat.length()
	if dist < 0.001:
		return true
	var dir: Vector3 = flat / dist
	var x: float = from.x
	var z: float = from.z
	var y: float = from.y
	var travel: float = 0.0
	while travel < dist:
		var step: float = minf(SAMPLE_STEP, dist - travel)
		var nx: float = x + dir.x * step
		var nz: float = z + dir.z * step
		travel += step
		if td != null:
			y = glide_y(td, x, z, nx, nz, y, step)
			if is_nan(y):
				return false
		x = nx
		z = nz
		if nav != null:
			var cell: Vector2i = nav.world_to_cell(Vector3(x, 0.0, z))
			if nav.is_cell_blocked_by_building(cell):
				if building_target != null:
					return is_instance_valid(building_target) \
						and building_target.footprint_rect().has_point(cell)
				var half_cut: float = building_cut(nav, Vector3(x, 0.0, z), dir) * 0.5
				return dist - travel <= half_cut + HIT_RADIUS
	return true


## One terrain sample further: move, glide over the ground (or die at a wall),
## sink at the end, pass into buildings, then hit units on the piece just flown.
func _advance(step: float) -> void:
	var was: Vector3 = position
	_travel += step
	position = Vector3(position.x + _dir.x * step, position.y, position.z + _dir.z * step)
	if terrain_data != null:
		if not _in_building:
			var gy: float = glide_y(terrain_data, was.x, was.z, position.x, position.z,
				_glide_y, step)
			if is_nan(gy):
				_hit_units(was, Vector3(position.x, was.y, position.z))
				done = true   # stuck in the cliff face
				return
			_glide_y = gy
		# Inside a building the bolt keeps its height (the ground there is the
		# flattened building plot anyway).
		var y: float = _glide_y
		var drop_from: float = max_range - DROP_LENGTH
		if _travel > drop_from:
			# The last stretch: the bolt sinks into the ground at the range limit.
			var ground: float = terrain_data.get_height(position.x, position.z)
			y = lerpf(_glide_y, ground, clampf((_travel - drop_from) / DROP_LENGTH, 0.0, 1.0))
		position.y = y
	_pitch = atan2(position.y - was.y, step)
	if _in_building:
		_pass_left -= step
	elif _enters_building():
		_in_building = true
		_pass_left = building_cut(nav_grid, position, _dir) * 0.5
	_hit_units(was, position)
	if _in_building and _pass_left <= 0.0:
		done = true   # half way through the building: stuck in it
	if _travel >= max_range:
		done = true   # landed in the ground at the range limit
	if _mesh != null:
		_orient()


## True when the bolt has just entered a building footprint; an ENEMY building
## takes the building damage once. Own buildings only stop it.
func _enters_building() -> bool:
	if nav_grid == null:
		return false
	var cell: Vector2i = nav_grid.world_to_cell(position)
	if not nav_grid.is_cell_blocked_by_building(cell):
		return false
	if building_manager == null:
		return true
	for i in building_manager.building_indices_touching(position, 0.5):
		var b = building_manager.buildings[i]
		if not is_instance_valid(b) or b.health <= 0:
			continue
		if not b.footprint_rect().has_point(cell):
			continue
		if b.tribe_id != shooter_tribe and b.is_attackable():
			b.take_damage(Weather.ranged_damage(BUILDING_DAMAGE), Building.DMG_RANGED)
		break
	return true


## Hits along the flown piece a->b, nearest first, until MAX_HITS or a golem.
## Trees on the line count as hits too (see the class comment).
func _hit_units(a: Vector3, b: Vector3) -> void:
	if path_service == null:
		return
	var seg: Vector2 = Vector2(b.x - a.x, b.z - a.z)
	var seg_len: float = seg.length()
	var mid: Vector3 = (a + b) * 0.5
	# [t along the piece, unit, flat distance to the line]
	var found: Array = []
	for u in path_service.get_units_in_radius(mid, seg_len * 0.5 + GRAZE_RADIUS + 0.05):
		if u is CrewedVehicle or u is Golem:
			continue   # vehicles: their crew is hit; golems: below
		_consider(u, a, seg, seg_len, 0.0, found)
	var trees: TreeManager = null
	if path_service is UnitManager:
		for v in (path_service as UnitManager).vehicles:
			if is_instance_valid(v) and (v is Golem or v is SteamTank):
				_consider(v, a, seg, seg_len, v.target_radius(), found)
		trees = (path_service as UnitManager).tree_manager
	if trees != null:
		for tree in trees.trees_along(a, b, HIT_RADIUS):
			_consider_tree(tree, a, b, seg, seg_len, found)
	for beast in AnimalHarm.near(mid, seg_len * 0.5 + GRAZE_RADIUS + 0.05):
		_consider_animal(beast, a, seg, seg_len, found)
	if found.is_empty():
		return
	found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var sounded: bool = false
	for entry in found:
		var u = entry[1]
		if not is_instance_valid(u):
			continue
		if u is Animal:
			# An animal in the line (plans/10p stage 2): hit or grazed like a unit, no reaction.
			_touched[u.get_instance_id()] = true
			var graze: bool = float(entry[2]) > HIT_RADIUS
			AnimalHarm.hurt(u, Weather.ranged_damage(GRAZE_DAMAGE if graze else DAMAGE), _attacker(), _launch_from)
			if graze:
				continue
			hits += 1
			if not sounded:
				sounded = true
				_emit_hit(u.position)
			if hits >= MAX_HITS:
				done = true
				return
			continue
		if u is TreeResource:
			_touched[u.get_instance_id()] = true
			var fern: bool = (u as TreeResource).is_undergrowth()
			if trees.damage_tree(u):   # one stage, no wood; may free the tree
				if fern:
					continue   # cut down in passing, the bolt loses nothing (2026-12-22)
				hits += 1
				if hits >= MAX_HITS:
					done = true
					return
			continue
		if u.state == Unit.State.DEAD:
			continue
		_touched[u.get_instance_id()] = true
		var own: bool = u.tribe_id == shooter_tribe   # friendly fire: half (2026-12-12)
		if u is Golem or u is SteamTank:
			_deal_damage(u, DAMAGE, own)
			hits += 1
			done = true   # a golem (and a steam tank's hull) stops the bolt
			_emit_hit(u.position)
			return
		if float(entry[2]) > HIT_RADIUS:
			u.take_damage(Unit.projectile_damage(Weather.ranged_damage(GRAZE_DAMAGE), own), _attacker())
			continue
		u.take_damage(Unit.projectile_damage(Weather.ranged_damage(DAMAGE), own), _attacker())
		hits += 1
		if not sounded:
			sounded = true
			_emit_hit(u.position)
		if u.state != Unit.State.DEAD:
			_react(u, u.position - _launch_from)
		if hits >= MAX_HITS:
			done = true
			return


## Adds `u` to `found` when it is close enough to the flown piece (flat, plus
## its target radius) and at the bolt's height. Skips what must not be hit.
func _consider(u, a: Vector3, seg: Vector2, seg_len: float, radius: float,
		found: Array) -> void:
	if not is_instance_valid(u) or u.state == Unit.State.DEAD:
		return
	if _touched.has(u.get_instance_id()):
		return
	if shooter != null and is_instance_valid(shooter) \
			and (u == shooter or u.siege_engine == shooter):
		# The own crew stands beside the flak; a steam tank's bolt starts inside its own
		# hull circle and shot the tank itself (user report 2026-12-21).
		return
	if u.rides_airborne() or u.garrison_housed:
		return   # airship deck and tower platform are out of the line of fire
	var rel: Vector2 = Vector2(u.position.x - a.x, u.position.z - a.z)
	if seg_len <= 0.0001:
		return
	# Only once the bolt PASSES the unit (its projection lies on this piece):
	# measured with a clamped t, a unit just ahead of the bolt read as "0.25 m
	# off the line" and was grazed before the bolt ever got there.
	# A golem (radius > 0) is struck where the bolt first touches its body circle.
	var t: float = rel.dot(seg) / (seg_len * seg_len)
	if radius > 0.0:
		t = clampf(t, 0.0, 1.0)
	elif t < 0.0 or t >= 1.0:
		return
	var dist: float = maxf((rel - seg * t).length() - radius, 0.0)
	if dist > GRAZE_RADIUS:
		return
	if radius <= 0.0:
		# Ordinary units: the chest must be near the bolt (no hits on units far
		# below a bolt fired off a ridge, or on bodies flying high overhead).
		var chest: float = u.position.y + FLY_HEIGHT
		var bolt_y: float = lerpf(a.y, position.y, t)
		if absf(chest - bolt_y) > HIT_HEIGHT:
			return
	found.append([t, u, dist])


## Adds the animal `beast` to `found` like _consider a unit: passed by this piece, near the
## line, its body at the bolt's height (deer chest 0.6 m, monkey 0.35 m above its feet).
func _consider_animal(beast: Animal, a: Vector3, seg: Vector2, seg_len: float, found: Array) -> void:
	if _touched.has(beast.get_instance_id()) or seg_len <= 0.0001:
		return
	var rel: Vector2 = Vector2(beast.position.x - a.x, beast.position.z - a.z)
	var t: float = rel.dot(seg) / (seg_len * seg_len)
	if t < 0.0 or t >= 1.0:
		return
	var dist: float = (rel - seg * t).length()
	if dist > GRAZE_RADIUS:
		return
	var chest: float = beast.position.y + beast.lift + (0.35 if beast.is_monkey() else 0.6)
	if absf(chest - lerpf(a.y, position.y, t)) > HIT_HEIGHT:
		return
	found.append([t, beast, dist])


## Adds `tree` to `found` when its trunk lies within HIT_RADIUS of the flown
## piece a->b (only full hits count for trees) and the bolt passes below its top.
func _consider_tree(tree: TreeResource, a: Vector3, b: Vector3, seg: Vector2,
		seg_len: float, found: Array) -> void:
	if tree.felled_flag or tree.is_burning() or _touched.has(tree.get_instance_id()):
		return
	if seg_len <= 0.0001:
		return
	var rel: Vector2 = Vector2(tree.position.x - a.x, tree.position.z - a.z)
	var t: float = rel.dot(seg) / (seg_len * seg_len)
	if t < 0.0 or t >= 1.0:
		return   # only once the bolt passes the trunk (as for units)
	var dist: float = (rel - seg * t).length()
	if dist > HIT_RADIUS:
		return
	# Height: from the ground up to the tree top — but at least the unit chest
	# band, so a sapling or a small tree in the bolt's path is struck as well.
	var ground: float = terrain_data.get_height(tree.position.x, tree.position.z) \
		if terrain_data != null else tree.position.y
	var above: float = lerpf(a.y, b.y, t) - ground
	var top: float = maxf(tree.scale.y * TREE_HEIGHT_PER_SCALE, FLY_HEIGHT + HIT_HEIGHT)
	if above < -0.05 or above > top:
		return
	found.append([t, tree, dist])


## The firewarrior fireball's hit reaction (Fireball._impact), with a chance
## of no reaction at all and random strengths (user spec 2026-12-11):
## - not rolling: nothing / lift (uppercut) / roll (knock-over, topples tight
##   neighbours) / shove (stacking knockback);
## - already rolling: the roll is steered and sped up (extended on a roll
##   outcome), capped like the fireball's;
## - in the air: whirled higher.
## Golems never get here (immune to shoves, rolls and throws anyway).
func _react(u, dir: Vector3) -> void:
	if u.is_airborne():
		u.apply_lift(dir, Balance.FW_FIREBALL_LIFT_PUSH * _lift_scale(),
			Balance.FW_FIREBALL_LIFT_UP * _lift_scale())
		return
	var was_rolling: bool = u.state == Unit.State.ROLL
	var outcome: int = reaction_for(randf(), was_rolling)
	match outcome:
		REACT_NONE:
			return
		REACT_LIFT:
			u.apply_lift(dir, Balance.FW_FIREBALL_LIFT_PUSH * _lift_scale(),
				Balance.FW_FIREBALL_LIFT_UP * _lift_scale())
		REACT_ROLL:
			if was_rolling:
				_steer_and_boost(u, dir, _roll_duration())
				return
			u.apply_knockback(dir, _shove_scale())
			u.start_roll(dir, _roll_duration())
			if u.path_service != null:
				for n in u.path_service.get_units_in_radius(
						u.position, Balance.FW_FIREBALL_NEIGHBOR_ROLL_RADIUS):
					if n == u or n.state == Unit.State.DEAD \
							or n.state == Unit.State.THROWN \
							or n is CrewedVehicle or n is Golem:
						continue
					if randf() < Balance.FW_FIREBALL_NEIGHBOR_ROLL_CHANCE:
						n.start_roll(dir, Unit.NEIGHBOR_ROLL_DURATION)
		_:
			if was_rolling:
				_steer_and_boost(u, dir, 0.0)
				return
			u.apply_knockback(dir, _shove_scale())
	if u.state == Unit.State.SIT:
		u.reset_conversion()   # a hit breaks a preacher's trance, like fire


## Which reaction a roll `r` in [0,1) selects. Pure and static (testable): no
## reaction takes the bottom slice, then lift, then roll, the rest shoves.
static func reaction_for(r: float, rolling: bool) -> int:
	var none: float = Balance.FLAK_BOLT_NO_REACTION_CHANCE
	var lift: float = Balance.FLAK_BOLT_LIFT_CHANCE_ROLLING if rolling \
		else Balance.FLAK_BOLT_LIFT_CHANCE
	var roll: float = Balance.FLAK_BOLT_ROLL_CHANCE_ROLLING if rolling \
		else Balance.FLAK_BOLT_ROLL_CHANCE
	if r < none:
		return REACT_NONE
	if r < none + lift:
		return REACT_LIFT
	if r < none + lift + roll:
		return REACT_ROLL
	return REACT_PUSH


## Fireball._steer_and_boost with a random gain (same ceiling).
func _steer_and_boost(u, dir: Vector3, extend: float) -> void:
	var gain: float = randf_range(Balance.FLAK_BOLT_ROLL_BOOST_GAIN_MIN,
		Balance.FLAK_BOLT_ROLL_BOOST_GAIN_MAX)
	u.start_roll(dir, extend, minf(u.roll_speed_now() + gain, Balance.FLAK_BOLT_ROLL_BOOST_MAX))


func _shove_scale() -> float:
	return randf_range(Balance.FLAK_BOLT_SHOVE_SCALE_MIN, Balance.FLAK_BOLT_SHOVE_SCALE_MAX)


func _roll_duration() -> float:
	return randf_range(Balance.FLAK_BOLT_ROLL_DURATION_MIN, Balance.FLAK_BOLT_ROLL_DURATION_MAX)


func _lift_scale() -> float:
	return randf_range(Balance.FLAK_BOLT_LIFT_SCALE_MIN, Balance.FLAK_BOLT_LIFT_SCALE_MAX)


## Direct shots and the tower's burst use the same final damage against armour,
## even if the gunner is a firewarrior or the shooter has since died.
func _deal_damage(u: Unit, base: int, own: bool) -> void:
	if u is SteamTank:
		var damage := Weather.ranged_damage(Balance.FLAK_BOLT_VEHICLE_DAMAGE)
		u.take_bolt_hit(Unit.projectile_damage(damage, own), _attacker())
	else:
		u.take_damage(Unit.projectile_damage(Weather.ranged_damage(base), own), _attacker())


func _attacker():
	return shooter if shooter != null and is_instance_valid(shooter) else null


## One sound per bolt (the first person or golem it strikes). Own hit sound
## since 2026-12-11: a flak_hit asset takes over, otherwise the shared "punch"
## combat sound plays as before.
func _emit_hit(at: Vector3) -> void:
	if not is_inside_tree():
		return
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_sfx(&"flak_hit"):
		audio.play_sfx(&"flak_hit", at)
		return
	var events: Node = get_node_or_null("/root/Events")
	if events != null:
		events.combat_hit.emit(&"punch", at)


# --- Visual (in-game only) ------------------------------------------------------------

func _ready() -> void:
	if _shared_mesh == null:
		_shared_mesh = BoxMesh.new()
		_shared_mesh.size = SHAFT_SIZE
		_shared_mat = StandardMaterial3D.new()
		_shared_mat.albedo_color = Color(0.25, 0.18, 0.1)
		_shared_mat.roughness = 1.0
	if _tip_mesh == null:
		_tip_mesh = SphereMesh.new()
		_tip_mesh.radius = TIP_RADIUS
		_tip_mesh.height = TIP_RADIUS * 2.0
		_tip_mesh.radial_segments = 8
		_tip_mesh.rings = 4
		# Unshaded + emissive: reads bright in any light and blooms where the
		# environment has glow on. No light source per bolt (2.5 bolts/s per flak).
		_tip_mat = StandardMaterial3D.new()
		_tip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tip_mat.albedo_color = TIP_COLOR
		_tip_mat.emission_enabled = true
		_tip_mat.emission = TIP_COLOR
		_tip_mat.emission_energy_multiplier = 3.0
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _shared_mesh
	_mesh.material_override = _shared_mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	var tip: MeshInstance3D = MeshInstance3D.new()
	tip.mesh = _tip_mesh
	tip.material_override = _tip_mat
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tip.position.z = _shared_mesh.size.z * 0.5   # the front end (local +Z = flight)
	add_child(tip)
	_orient()


## Points the bolt along its flight (follows the glide; nose down on the drop).
func _orient() -> void:
	var pitch: float = _pitch
	if _travel > max_range - DROP_LENGTH:
		pitch = -0.6
	rotation = Vector3(-pitch, atan2(_dir.x, _dir.z), 0.0)
