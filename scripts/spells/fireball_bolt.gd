class_name FireballBolt extends Node3D

## The shaman's fireball projectile (named "bolt" — scripts/units/fireball.gd
## is the firewarrior's projectile). Ticked by the UnitManager's projectile list;
## `done` marks it for removal.
##
## PARAMETERISED since 10k, because the firestorm rains dozens of these through
## the very same class and needs its own values: damage, whirl heights, ignite and
## building damage are per-INSTANCE fields with the fireball spell's numbers as
## defaults. Without that split every firestorm tweak silently changed the
## fireball spell too.
##
## Fireball spell (default): 20/10 damage, whirls the direct hit 4 m and splash
## victims 2 m up — they take fall damage on landing and roll on like any other
## fall. Firestorm: 20/10 too, but NO whirl, plus ignite and building damage.

const SPEED: float = Balance.FIREBALL_BOLT_SPEED
const ARC_HEIGHT: float = 2.5      # extra apex height of the flight arc
## Defaults; the per-instance fields below are what _explode actually reads.
const DIRECT_DAMAGE: int = Balance.FIREBALL_DIRECT_DAMAGE
const SPLASH_DAMAGE: int = Balance.FIREBALL_SPLASH_DAMAGE
const DIRECT_RADIUS: float = Balance.FIREBALL_DIRECT_RADIUS   # counts as a direct hit
const SPLASH_RADIUS: float = Balance.FIREBALL_SPLASH_RADIUS   # small area of effect
## Phase 10c: the blast SHOVES further than it burns — units between
## SPLASH_RADIUS and PUSH_RADIUS are thrown and lifted without taking damage.
const PUSH_RADIUS: float = Balance.FIREBALL_PUSH_RADIUS
const PUSH_SPEED: float = Balance.FIREBALL_PUSH_SPEED
const LIFT_SPEED: float = Balance.FIREBALL_LIFT_SPEED

var done: bool = false
var tribe_id: int = 0
var target_pos: Vector3 = Vector3.ZERO
var shooter = null   # untyped: the shaman may die mid-flight
var unit_manager: UnitManager = null
var terrain_data: TerrainData = null

var _start: Vector3 = Vector3.ZERO
var _travelled: float = 0.0
var _total: float = 0.0

# --- Per-instance effect values (10k) -----------------------------------------
var direct_damage: int = DIRECT_DAMAGE
var splash_damage: int = SPLASH_DAMAGE
## Radii (2026-12-11): per instance too, so the fireball's 1,0 / 3,0 / 3,5 m did not
## widen every firestorm ball (FIRESTORM_*_RADIUS keeps the rain at 0,8 / 2,5 / 3,2 m).
var direct_radius: float = DIRECT_RADIUS
var splash_radius: float = SPLASH_RADIUS
var push_radius: float = PUSH_RADIUS
## Whirl heights in metres (0 = no whirl, only the old ground shove).
var whirl_direct: float = Balance.FIREBALL_WHIRL_DIRECT
var whirl_splash: float = Balance.FIREBALL_WHIRL_SPLASH
## Sets victims on fire (firestorm) and damages buildings in the splash radius.
var ignites: bool = false
var building_damage: int = 0
## Friendly fire (firestorm, 2026-09-06): with this the bolt hits, burns and
## pushes the CASTER's own units and damages the caster's own buildings too —
## a rain of fire knows no friends. Off for the fireball spell and the
## firewarriors' bolts.
var friendly_fire: bool = false
## Explicitly handed in for the building damage (pattern: LavaSurge.setup) —
## relying on unit_manager.building_manager would make the effect depend on a
## wiring the caller cannot see, and it is not set in every test world.
var building_manager: BuildingManager = null

## Unit this bolt CHASES (10k): the enemy picked at cast time. The bolt follows it
## while it stays within FIREBALL_CHASE_MAX_DRIFT of the original target point;
## further away (or dead) it falls back to that fixed point. Untyped — the target
## may be freed mid-flight.
var chase_target = null
## Flight speed (m/s): SPEED for the firestorm, FIREBALL_SPELL_SPEED for the
## shaman's fireball (FireballSpell sets it, user spec 2026-12-12).
var speed: float = SPEED
var _anchor: Vector3 = Vector3.ZERO


## `launch_height`: how far above `from` the bolt starts (the shaman's hand, see
## FireballSpell; the firestorm keeps the old 1.2 m).
func setup(p_tribe_id: int, from: Vector3, to: Vector3, p_shooter,
		p_unit_manager: UnitManager, p_terrain_data: TerrainData,
		launch_height: float = 1.2) -> void:
	tribe_id = p_tribe_id
	_start = from + Vector3(0.0, launch_height, 0.0)
	target_pos = to
	shooter = p_shooter
	unit_manager = p_unit_manager
	terrain_data = p_terrain_data
	position = _start
	_anchor = to
	_total = maxf(Vector2(to.x - from.x, to.z - from.z).length(), 0.1)


func tick(delta: float) -> void:
	if done:
		return
	_update_chase()
	_travelled += speed * delta
	var t: float = clampf(_travelled / _total, 0.0, 1.0)
	position = _start.lerp(target_pos, t)
	position.y += sin(t * PI) * ARC_HEIGHT   # simple ballistic arc
	_tick_look(delta)
	if t >= 1.0:
		_explode()


## Follows the chased unit as long as it has not run too far from the point the
## shaman actually aimed at. The parabola itself is unchanged — only its endpoint
## moves, which is why this is a two-line rule and not a new flight model.
func _update_chase() -> void:
	if chase_target == null:
		return
	if not is_instance_valid(chase_target) or chase_target.state == Unit.State.DEAD:
		chase_target = null
		return
	var pos: Vector3 = chase_target.position
	if Vector2(pos.x - _anchor.x, pos.z - _anchor.z).length() 			> Balance.FIREBALL_CHASE_MAX_DRIFT:
		chase_target = null   # ran out of the aimed area: keep the fixed point
		return
	if chase_target is Golem:
		# She is hit at her body, not at her middle (user spec 2026-12-22): the ball bursts
		# where it reaches her hit circle.
		var back: Vector3 = Vector3(_start.x - pos.x, 0.0, _start.z - pos.z)
		pos += back.limit_length((chase_target as Golem).hit_radius())
		if terrain_data != null:
			pos.y = terrain_data.get_height(pos.x, pos.z)
		_total = maxf(Vector2(pos.x - _start.x, pos.z - _start.z).length(), 0.1)
	target_pos = pos


func _explode() -> void:
	done = true
	# The impact IS the spell's sound (phase 10b). Throttled because a firestorm
	# rains twelve bolts through this very class.
	SpellAudio.play_effect(self, &"fireball", target_pos, 60)
	if stone_look:
		# A firestorm stone shatters like the catapult's (look only, 2026-12-22).
		ImpactBurst.spawn(self, target_pos, ImpactBurst.Style.STONE, BURST_POWER, terrain_data)
	if unit_manager == null:
		return
	# Fire sets nearby trees and wood piles alight (phase 7d).
	if unit_manager.tree_manager != null:
		unit_manager.tree_manager.ignite_in_radius(target_pos, splash_radius)
	if unit_manager.wood_pile_manager != null:
		unit_manager.wood_pile_manager.ignite_in_radius(target_pos, splash_radius)
	# ONE query over the wider push radius; the damage test below narrows it
	# back down to the splash radius.
	for u in unit_manager.get_units_touching(target_pos, maxf(splash_radius, push_radius)):
		if u.state == Unit.State.DEAD or (u.tribe_id == tribe_id and not friendly_fire):
			continue
		var flat_d: float = UnitManager.body_dist(target_pos, u)   # a golem: to her hit circle
		var away: Vector3 = Vector3(u.position.x - target_pos.x, 0.0,
			u.position.z - target_pos.z)
		if flat_d > splash_radius:
			# Rim of the blast: shoved and lifted, but unhurt (and vehicles
			# out there are neither hulled nor set alight).
			if not (u is CrewedVehicle):
				u.apply_lift(away, PUSH_SPEED, LIFT_SPEED)
			continue
		if u is Airship:
			# The airship's hull takes a counted hit instead of burning:
			# two fireball-spell/firestorm bolts (or catapult intercepts)
			# bring it down. Its deck crew takes the splash on its own.
			u.register_hull_hit(target_pos)
			continue
		if u is CrewedVehicle:
			# Fire spells set the wooden vehicle alight (7f): it burns and
			# then sinks; the crew takes the splash on its own.
			u.ignite(target_pos)
			continue
		var direct: bool = flat_d <= direct_radius
		var dmg: int = direct_damage if direct else splash_damage
		var attacker = shooter if (shooter != null and is_instance_valid(shooter)) else null
		u.take_damage(dmg, attacker)
		if ignites:
			u.ignite(target_pos, attacker)   # firestorm: the fire keeps burning
		if u.state == Unit.State.DEAD:
			continue
		var whirl: float = whirl_direct if direct else whirl_splash
		if whirl <= 0.0:
			# No whirl (firestorm): 67 bolts would otherwise keep a whole area in
			# the air — and near the disc edge that would be a mass killer.
			u.apply_knockback(away)
			continue
		# Whirled UP instead of only shoved (10k): the arc height is prescribed, so
		# the fall damage follows the game-wide per-metre rule and the landing rolls
		# on exactly like any other fall (Unit.throw_airborne).
		u.throw_airborne(_whirl_velocity(away, whirl),
			fall_damage_for_height(whirl))
	_blast_animals()
	if building_damage > 0:
		_damage_buildings()
	# After the units: whoever a burst cage sets free is not hit by the same blast.
	var bm: BuildingManager = building_manager if building_manager != null \
		else unit_manager.building_manager
	if bm != null:
		bm.fire_blast(target_pos, splash_radius, tribe_id)


## The blast on the animals (plans/10p stage 2), as on the units: the rim lifts them, the
## splash hurts them (direct or splash damage), sets them alight (firestorm) and whirls the
## survivors up — without a whirl (firestorm) the fire alone does it.
func _blast_animals() -> void:
	var attacker: Node = shooter if (shooter != null and is_instance_valid(shooter)) else null
	for a in AnimalHarm.near(target_pos, maxf(splash_radius, push_radius)):
		var away: Vector3 = Vector3(a.position.x - target_pos.x, 0.0, a.position.z - target_pos.z)
		var flat_d: float = away.length()
		if flat_d > splash_radius:
			AnimalHarm.lift(a, away, PUSH_SPEED, LIFT_SPEED)
			continue
		var direct: bool = flat_d <= direct_radius
		if AnimalHarm.hurt(a, direct_damage if direct else splash_damage, attacker, target_pos):
			continue
		if ignites:
			AnimalHarm.ignite(a, target_pos, attacker)
		var whirl: float = whirl_direct if direct else whirl_splash
		if whirl > 0.0 and a.is_alive():
			AnimalHarm.throw(a, _whirl_velocity(away, whirl), fall_damage_for_height(whirl))


## Upward velocity that reaches `height` metres, plus a little sideways drift so
## the victims do not land on the exact same spot they took off from.
static func _whirl_velocity(away: Vector3, height: float) -> Vector3:
	var up: float = sqrt(maxf(2.0 * Unit.THROW_GRAVITY * height, 0.0))
	var flat: Vector3 = away
	if flat.length_squared() > 0.000001:
		flat = flat.normalized() * PUSH_SPEED * 0.4
	else:
		flat = Vector3.ZERO
	return flat + Vector3.UP * up


## Fall damage for a drop of `height` metres — the same per-metre rule cliffs and
## the tornado use, so a whirl never has its own damage model.
static func fall_damage_for_height(height: float) -> int:
	return int(round(maxf(height, 0.0) * Balance.CLIFF_FALL_DAMAGE_PER_M))


## Buildings in the splash radius (firestorm only). HP damage, not destruction
## stages: that way the existing four-stage model of Building.take_damage decides
## what a hit looks like, and one bolt lands in the band of a warrior's melee
## strike (18-24) by construction.
func _damage_buildings() -> void:
	var bm: BuildingManager = building_manager
	if bm == null and unit_manager != null:
		bm = unit_manager.building_manager
	if bm == null:
		return
	for b in bm.buildings:
		if not is_instance_valid(b) or b.health <= 0 \
				or (b.tribe_id == tribe_id and not friendly_fire):
			continue
		if not b.is_attackable():
			continue   # the reincarnation circle is never a target (10g)
		if b.footprint_distance_to(Vector2(target_pos.x, target_pos.z)) > splash_radius:
			continue
		b.take_damage(building_damage)


# --- Visuals (in-game only) ---------------------------------------------------------

## Head radius of the comet for the shaman's fireball (m).
const LOOK_RADIUS: float = 0.5
## Firestorm stone: the comet behind it is the fire it trails, a little smaller
## than the stone's own fire would be so the rock stays readable.
const STONE_LOOK_RADIUS: float = 0.42
## Tumble of the falling stone (rad/s) and its size next to the one lying in the
## catapult's bucket — the same enlargement the catapult's own shot flies with.
const STONE_SPIN: float = 7.0
## Size of the shattering stone (ImpactBurst): dozens rain down, each a little smaller
## than the catapult's.
const BURST_POWER: float = 1.1

## The firestorm rains the CATAPULT's projectile (user spec 2026-12-10): with this
## set the bolt flies as the catapult stone (SiegeShot.catapult_stone) trailing
## fire. Look only — what a bolt does on impact is in the fields above. Without a
## stone in the catapult model it stays a fireball.
var stone_look: bool = false

var _look: FireballLook = null
var _stone: MeshInstance3D = null


func _ready() -> void:
	var stone: Dictionary = SiegeShot.catapult_stone() if stone_look else {}
	if stone.is_empty():
		_look = FireballLook.create(LOOK_RADIUS)
		add_child(_look)
		return
	_look = FireballLook.create(STONE_LOOK_RADIUS)
	add_child(_look)
	_stone = MeshInstance3D.new()
	_stone.mesh = stone.mesh
	_stone.scale = (stone.scale as Vector3) * SiegeShot.STONE_FLIGHT_SCALE
	# No real shadow (phase 8 rule): a glowing stone casts none.
	_stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.add_child(_stone)


func _tick_look(delta: float) -> void:
	if _look == null:
		return
	_look.step(global_position)
	if _stone != null:
		_stone.rotate_x(STONE_SPIN * delta)
