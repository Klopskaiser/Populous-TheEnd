class_name Watchtower extends Building

## Wachturm (phase 7h): a small-footprint, tall building (4 wood) with two crew
## slots for combat units and the shaman — never braves. Stationed occupants are
## removed from the world (protected reserve): they are NOT a valid target for
## fireballs or preacher conversion while inside.
##
## Ranged crew fight FROM the tower with +3 m range (TOWER_RANGE_BONUS):
##   - Firewarrior: lobs fireballs from the platform at enemies in FIRE_RANGE+3.
##   - Preacher: converts enemies within CONVERT_RANGE+3 (tower-driven channel).
##   - Shaman: casts via the spell bar at cast_range+3 from the tower (handled in
##     Shaman.order_cast) — she never leaves.
##   - Warrior: NO action and NO bonus (user decision) — a protected reserve that
##     only fights once thrown out by a storm, then with normal warrior stats.
##
## The tower is the coordinator: housed crew have no world tick of their own.
## Only a USABLE tower keeps its crew: it stays manned and working until damage stage
## eject_stage() (2, the verstärkter Wachturm 3; user spec 2026-12-28, 1 before). That
## stage or destruction ejects them (base _on_disabled / destroy), and the 7g melee storm throws them
## out alive first (has_occupants -> begin_storm). Storming the tower is harder:
## max 5 melee raiders instead of 15.

const WOOD_COST: int = Balance.WATCHTOWER_WOOD_COST
const FOOTPRINT: Vector2i = Balance.WATCHTOWER_FOOTPRINT
const MAX_HEALTH: int = Balance.WATCHTOWER_HP
## Crew slots (combat units / shaman).
const CREW_CAPACITY: int = 2
## Extra range granted to ranged crew (fire / conversion / spells).
const TOWER_RANGE_BONUS: float = Balance.WATCHTOWER_RANGE_BONUS
## Fewer melee raiders fit (a tower is tougher to storm than a hut).
const TOWER_MAX_RAIDERS: int = Balance.WATCHTOWER_MAX_RAIDERS
## Height above the origin the crew fire/act from (platform level).
const PLATFORM_Y: float = 4.0
## Y (above the tower base) the crew sprites STAND at — on top of the platform,
## visibly manning the tower.
const PLATFORM_STAND_Y: float = 4.75

const C_SHAFT: Color = Color(0.5, 0.48, 0.44)
const C_PLATFORM: Color = Color(0.42, 0.3, 0.16)
const C_DOOR: Color = Color(0.16, 0.11, 0.06)

## Stationed units (combat / shaman), removed from the world. Untyped like the
## other occupant registries (entries may be freed).
var crew: Array = []
## Per-firewarrior fire cooldown (unit -> seconds remaining).
var _fire_cd: Dictionary = {}


func _init() -> void:
	wood_cost = WOOD_COST
	footprint = FOOTPRINT
	max_health = MAX_HEALTH
	health = MAX_HEALTH


func display_name() -> String:
	return "Wachturm"


func housing_capacity() -> int:
	return 0


## The tower is tall — the click/selection box must cover the whole structure so
## clicks on the upper shaft/platform still select it.
func _click_body_height() -> float:
	return 5.5


## A tower is tougher to storm: only 5 melee raiders fit.
func max_melee_raiders() -> int:
	return TOWER_MAX_RAIDERS


# --- Crew (garrison) -----------------------------------------------------------

## Housed crew are storm occupants (thrown out alive when the storm begins).
func has_occupants() -> bool:
	_prune_crew()
	return not crew.is_empty()


# --- Tower values (virtual: the verstärkter Wachturm overrides them, Paket 2) ----

## Crew slots.
func crew_capacity() -> int:
	return CREW_CAPACITY


## Radius of the spell ward around a manned tower.
func spell_ward_radius() -> float:
	return SPELL_WARD_RADIUS


## Fog-of-war sight radius of the finished tower (from its centre).
func sight_radius() -> float:
	return Balance.FOG_SIGHT_WATCHTOWER


## Destruction stage that throws the crew out and puts the tower out of use.
func eject_stage() -> int:
	return Balance.WATCHTOWER_EJECT_STAGE


func is_usable() -> bool:
	return not under_construction and health > 0 and not demolishing \
		and destruction_stage() < eject_stage()


func holds_occupants_after(count: int) -> bool:
	var left: int = health - int(ceil(STAGE_DAMAGE * float(max_health))) * count
	return is_usable() and left > 0 \
		and 1.0 - float(left) / float(max_health) < STAGE_DAMAGE * float(eject_stage())


## Height above the base the crew stand at (top of the platform).
func platform_stand_y() -> float:
	return PLATFORM_STAND_Y


func crew_count() -> int:
	_prune_crew()
	return crew.size()


func has_crew_room() -> bool:
	_prune_crew()
	return is_usable() and crew.size() < crew_capacity()


# --- Spell ward (phase 10m, user spec 2026-12-07) -------------------------------

## A MANNED tower (any crew: warrior, firewarrior, preacher, shaman) bans every
## enemy spell whose target point lies within SPELL_WARD_RADIUS — for area spells
## the centre counts, not the reach of the effect. An unusable tower has already
## ejected its crew (eject_stage), so the ward drops with it; a construction
## site never has crew.
const SPELL_WARD_RADIUS: float = Balance.WATCHTOWER_SPELL_WARD_RADIUS


func wards_spells() -> bool:
	return is_usable() and crew_count() > 0


## True when this tower's ward covers `point` (flat x/z distance to the tower
## centre, boundary inclusive). Ignores the caster's tribe — see
## BuildingManager.spell_ward_at for the enemy filter.
func spell_ward_covers(point: Vector3) -> bool:
	if not wards_spells():
		return false
	var c: Vector3 = center_world()
	var dx: float = point.x - c.x
	var dz: float = point.z - c.z
	var r: float = spell_ward_radius()
	return dx * dx + dz * dz <= r * r


## Only own combat units and the shaman may garrison (no braves / siege).
func _crew_eligible(unit) -> bool:
	return is_instance_valid(unit) and unit.state != Unit.State.DEAD \
		and unit.tribe_id == tribe_id and unit.can_garrison()


## Admits a unit as crew: it stays in the world, VISIBLE on the platform, but is
## a protected reserve (non-targetable) fully driven by the tower. Refused when
## full, unusable or the unit is not eligible.
func admit_crew(unit) -> bool:
	_prune_crew()
	if unit in crew:
		return true
	if not is_usable() or crew.size() >= crew_capacity():
		return false
	if not _crew_eligible(unit):
		return false
	var slot: int = crew.size()
	crew.append(unit)
	unit.enter_garrison(self, crew_slot_position(slot))
	return true


## World position of the index-th crew slot, standing on top of the platform.
func crew_slot_position(index: int) -> Vector3:
	var c: Vector3 = center_world()
	var off_x: float = -0.45 if index == 0 else 0.45
	return Vector3(c.x + off_x, c.y + platform_stand_y(), c.z)


## Admits own units waiting at the entrance (State.GARRISON, garrison_reached).
## Runs in the building tick so removing them from the world does not mutate the
## live units list mid-iteration (same rationale as the training queue).
func _admit_arrived_crew() -> void:
	if unit_manager == null or crew.size() >= crew_capacity():
		return
	for u in unit_manager.get_units_in_radius(center_world(), interact_range() + 0.5):
		if crew.size() >= crew_capacity():
			break
		if u.state == Unit.State.GARRISON and u.garrison_target == self \
				and u.garrison_reached:
			admit_crew(u)


## Drops freed/dead crew and any that no longer point here (safety net).
func _prune_crew() -> void:
	var kept: Array = []
	for u in crew:
		if is_instance_valid(u) and u.state != Unit.State.DEAD and u.garrison_target == self:
			kept.append(u)
	if kept.size() != crew.size():
		var still: Dictionary = {}
		for u in kept:
			still[u] = true
		for key in _fire_cd.keys():
			if not still.has(key):
				_fire_cd.erase(key)
	crew = kept


## Ejects all crew: `killed` (ranged stage-1 fire / catapult hit) hurls them
## out with one brave life of damage — weak crew dies in the tumble; otherwise
## they are shoved out alive (melee storm / spell disable).
func eject_occupants(killed: bool) -> void:
	_eject_all(killed, Vector3.INF)


## Sidebar eject (7h): the slot-`index` crew member steps out ALIVE at the
## perimeter and, if a rally/delivery point is set, walks there. Same idea as
## the forester/workshop worker eject.
func eject_crew(index: int) -> void:
	_prune_crew()
	if index < 0 or index >= crew.size():
		return
	var u = crew[index]
	crew.remove_at(index)
	_fire_cd.erase(u)
	if not is_instance_valid(u):
		return
	if unit_manager != null:
		unit_manager.register(u)   # idempotent — crew stayed registered
	u.position = edge_spawn_position()
	u._sync_soa_pos()
	u.leave_garrison()
	if rally_point != Vector3.ZERO:
		u.order_move(rally_point)


func _eject_all(killed: bool, dest: Vector3) -> void:
	for u in crew.duplicate():
		if not is_instance_valid(u):
			continue
		if unit_manager != null:
			unit_manager.register(u)
		u.position = edge_spawn_position()
		u._sync_soa_pos()
		u.leave_garrison()
		if dest != Vector3.INF and not killed:
			u.order_move(dest)
		else:
			_eject_unit(u, killed)   # killed -> dies at the door, else shoved out
	crew.clear()
	_fire_cd.clear()


## Enemies at the door throw the crew out at once, however whole the tower is — also the
## crew that moved in again after an earlier storm was beaten off (Building.begin_storm
## fires only once per building).
func begin_storm() -> void:
	super.begin_storm()
	if has_occupants():
		eject_occupants(false)


func destroy() -> void:
	_eject_all(false, Vector3.INF)
	super.destroy()


# --- Crew range bonus (tower coordinates its ranged crew) ----------------------

## Drives the crew (they have no world tick of their own): pins them to their
## platform slot and, for ranged crew, auto-fires/converts at anything within
## the +3 m reach WITHOUT moving. Warriors/shaman just stand (a garrisoned
## warrior never attacks — it is a protected reserve). Only runs while the tower
## is usable and not being demolished (base tick() gate).
func _tick_active(delta: float) -> void:
	_prune_crew()
	_admit_arrived_crew()   # admitted here (building tick), not in the unit loop
	if crew.is_empty() or unit_manager == null:
		return
	for i in range(crew.size()):
		var u = crew[i]
		u.position = crew_slot_position(i)   # pin visibly to the platform slot
		u._sync_soa_pos()
		_tick_crew_member(i, u, delta)


## What the crew member in slot `index` does this tick.
func _tick_crew_member(_index: int, u, delta: float) -> void:
	match u.unit_kind():
		&"firewarrior":
			_tick_crew_firewarrior(u, delta)
		&"preacher":
			_tick_crew_preacher(u, delta)
		_:
			_set_crew_anim(u, &"idle")   # warrior / shaman: stand, no auto action


func _tick_crew_firewarrior(fw, delta: float) -> void:
	var cd: float = float(_fire_cd.get(fw, 0.0)) - delta
	var origin: Vector3 = fw.position   # fires from the platform slot
	var reach: float = Firewarrior.FIRE_RANGE + TOWER_RANGE_BONUS
	var target: Unit = _nearest_enemy(origin, reach)
	if target == null:
		# Nothing to shoot: the reload KEEPS RUNNING but is never wiped. Zeroing
		# it here handed the gunner a fully loaded weapon the moment its last
		# target died, so the next one that walked in ate an instant ball (same
		# free-shot bug as Unit._begin_attack, user report 2026-09-02).
		_fire_cd[fw] = maxf(cd, 0.0)
		_set_crew_anim(fw, &"idle")
		return
	fw.facing = _flat_dir(origin, target.position)
	_set_crew_anim(fw, &"throw")
	if cd <= 0.0:
		cd = Firewarrior.FIRE_COOLDOWN
		fw.anim_start_ms = Time.get_ticks_msec()   # sync the throw with the shot
		fw.fire_from(origin, target)
	_fire_cd[fw] = cd


## Pacifies up to PREACHER_MAX_TARGETS enemies within boosted reach via the standard
## begin_conversion/SIT path (ground-preacher pattern): the targets visibly
## sit down and Unit._tick_sit runs the per-target timer — it keeps ticking
## while this preacher stays garrisoned and channeling (station_channeling).
func _tick_crew_preacher(pr, delta: float) -> void:
	var origin: Vector3 = pr.position
	var reach: float = Preacher.CONVERT_RANGE + TOWER_RANGE_BONUS
	var channeling: bool = false
	var nearest: Unit = null
	var nearest_d: float = INF
	for u in unit_manager.get_units_in_radius(origin, reach):
		if u.tribe_id == tribe_id or u.state == Unit.State.DEAD \
				or u.is_conversion_immune() or not u.is_targetable() \
				or u.is_airborne():
			# is_airborne: airship deck crew (and whirled bodies) are no
			# legitimate conversion target — begin_conversion refuses them, so
			# the tower preacher must not even try (user bug); the deck
			# preacher tick has carried this guard from the start.
			continue
		var d: float = _flat_dist(origin, u.position)
		if d > reach:
			continue
		if u.state == Unit.State.SIT:
			channeling = channeling or u.converting_preacher == pr
			continue
		if FogOfWar.veiled(tribe_id, u):
			continue
		# Fight inertia like the ground preacher: an already-fighting unit
		# sometimes keeps brawling for now (retried on the next tick).
		if u.state == Unit.State.ATTACK and randf() < Preacher.FIGHT_INERTIA_CHANCE:
			continue
		if u.begin_conversion(pr, randf_range(
				Preacher.CONVERT_TIME_MIN, Preacher.CONVERT_TIME_MAX), reach):
			channeling = true
			if d < nearest_d:
				nearest_d = d
				nearest = u
		elif u.sermon_warming_for(pr):
			# Conversion-resistant target: it does not sit yet, but the sermon
			# IS running — keep the chant animation and sound going.
			channeling = true
	pr.station_channeling = channeling
	if channeling:
		if nearest != null:
			pr.facing = _flat_dir(origin, nearest.position)
		_set_crew_anim(pr, &"cast")
		# Chant sound like a ground preacher (throttled via the preacher's own
		# timer) — a stationed preacher was silent while converting (user bug).
		pr._preach_sound_timer -= delta
		if pr._preach_sound_timer <= 0.0:
			pr._preach_sound_timer = Preacher.PREACH_SOUND_INTERVAL
			pr._emit_combat_hit(pr.chant_sfx_kind())
	else:
		_set_crew_anim(pr, &"idle")


## Sets a crew member's animation (they do not tick themselves, so the tower
## drives their anim state directly for the renderer).
func _set_crew_anim(u, base: StringName) -> void:
	if u.anim_base_name != base:
		u.anim_base_name = base
		u.anim_start_ms = Time.get_ticks_msec()


func _flat_dir(from: Vector3, to: Vector3) -> Vector3:
	var d: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	return d.normalized() if d.length_squared() > 0.000001 else Vector3(0.0, 0.0, 1.0)


## Nearest living, targetable enemy within `radius` of `origin`. Sitting converts
## are skipped like everywhere else (Firewarrior._melee_threat, the airship deck):
## a unit under a preacher's spell is no valid target, and every ball on it reset
## the conversion — a tower with a preacher AND firewarriors on it kept knocking
## its own sermon over (user report 2026-09-05: braves that never converted).
## Distances run to the RIM of a big body's target circle (a golem, Unit.reach_dist_to),
## like for every ground shooter — before, a seated golem whose middle lay beyond the
## reach was never shot at (user report 2026-11-17).
func _nearest_enemy(origin: Vector3, radius: float) -> Unit:
	var best: Unit = null
	var best_d: float = radius
	for u in unit_manager.get_units_in_radius(origin, radius + unit_manager.max_target_radius()):
		if u.tribe_id == tribe_id or u.state == Unit.State.DEAD or not u.is_targetable():
			continue
		if u.state == Unit.State.SIT:
			continue   # sitting converts keep sitting
		if FogOfWar.veiled(tribe_id, u):
			continue
		var d: float = UnitManager.rim_dist(origin, u)
		if d <= best_d:
			best_d = d
			best = u
	return best


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


# --- Visuals (placeholder) -----------------------------------------------------

## A tall slim tower: a stone shaft, a wider timber lookout platform on top, a
## dark doorway at the base (south) and the tribe flag. Authored entrance south.
func asset_kind() -> StringName:
	return &"watchtower"


func _create_visuals() -> void:
	super._create_visuals()
	if _has_custom_model:
		return
	# Instance footprint and platform height: the verstärkter Wachturm reuses this
	# placeholder at its own size (Paket 2).
	var span: float = float(footprint.x)
	var k: float = platform_stand_y() / PLATFORM_STAND_Y

	var shaft: MeshInstance3D = MeshInstance3D.new()
	var sbox: BoxMesh = BoxMesh.new()
	sbox.size = Vector3(span * 0.6, 4.2 * k, span * 0.6)
	shaft.mesh = sbox
	shaft.material_override = _make_material(C_SHAFT)
	shaft.position.y = 2.1 * k
	_mesh_root.add_child(shaft)

	var platform: MeshInstance3D = MeshInstance3D.new()
	var pbox: BoxMesh = BoxMesh.new()
	pbox.size = Vector3(span * 0.9, 0.7, span * 0.9)
	platform.mesh = pbox
	platform.material_override = _make_material(C_PLATFORM)
	platform.position.y = 4.4 * k
	_mesh_root.add_child(platform)

	# Crenellations: four small merlons at the platform corners.
	for sx in [-span * 0.32, span * 0.32]:
		for sz in [-span * 0.32, span * 0.32]:
			var merlon: MeshInstance3D = MeshInstance3D.new()
			var mbox: BoxMesh = BoxMesh.new()
			mbox.size = Vector3(0.28, 0.5, 0.28)
			merlon.mesh = mbox
			merlon.material_override = _make_material(C_PLATFORM)
			merlon.position = Vector3(sx, 5.0 * k, sz)
			_mesh_root.add_child(merlon)

	# Dark doorway at the base, south side.
	var door: MeshInstance3D = MeshInstance3D.new()
	var dbox: BoxMesh = BoxMesh.new()
	dbox.size = Vector3(0.6, 1.1, 0.2)
	door.mesh = dbox
	door.material_override = _make_material(C_DOOR)
	door.position = Vector3(0.0, 0.55, span * 0.3)
	_mesh_root.add_child(door)

	_add_flag()
