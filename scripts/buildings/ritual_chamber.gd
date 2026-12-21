class_name RitualChamber extends TrainingBuilding

## Ritual chamber (Ritualkammer — user spec 2026-11-16, regular since 2026-11-22): built
## like a training building and fed like one (braves queue, one goes in), but
## nobody ever comes out — the brave is gone. Every RITUAL_CHAMBER_BRAVES_PER_REWARD
## braves the tribe sacrifices (counted per tribe, over all its chambers) either
## credit ONE kill to a random golemin of the tribe (golem or demon golem — with
## everything a kill brings: growth, healing, lifetime) or pay RITUAL_CHAMBER_MANA_REWARD
## mana into a spell.
##
## Since 2026-12-21 every sacrifice also counts for one angel golemin of the tribe (angel_for).
##
## Since 2026-12-06 (user spec) a tribe-wide switch (Tribe.ritual_feeds_golems) picks
## the reward: kills only count while it is set AND a golemin or demon golemin lives —
## otherwise the chambers make mana by themselves and switch back once one is summoned.
## The mana goes into a random spell with at most RITUAL_CHAMBER_MANA_MAX_CHARGES (2)
## charges that is switched on and not full (before: only the three golem spells);
## only when none is switched on, into any of those that is not full.
##
## Always in the build menu since 2026-11-22 (the experimental option was removed);
## the AI never builds it.
##
## Placeholder mesh: a dark stone ring with four obelisks around an altar and a
## violet glow — unmistakably not a barracks.

const WOOD_COST: int = Balance.RITUAL_CHAMBER_WOOD_COST
const FOOTPRINT: Vector2i = Balance.RITUAL_CHAMBER_FOOTPRINT
const TRAINING_TIME: float = Balance.RITUAL_CHAMBER_TRAINING_TIME

const C_STONE: Color = Color(0.26, 0.24, 0.28)
const C_ALTAR: Color = Color(0.38, 0.34, 0.36)
const C_GLOW: Color = Color(0.62, 0.22, 0.85)

## The violet glow of the model (altar, floating orb, rune ring, fire bowls) is lit only
## while the chamber is usable (user spec 2026-12-07): from destruction stage 1 on, while
## it is built or torn down it goes dark, so one sees at a glance whether it works.
const GLOW_MATERIAL: String = "violett"
## Albedo multiplier of the dark violet; the emission is switched off.
const GLOW_OUT_TINT: Color = Color(0.42, 0.38, 0.45)

## Shared dark variant per source material.
static var _glow_out_cache: Dictionary = {}

## Dice for the random golem / spell (seeded per chamber; tests set the seed).
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	wood_cost = WOOD_COST
	footprint = FOOTPRINT
	max_health = Balance.RITUAL_CHAMBER_HP
	health = max_health
	produces = null   # nobody comes out
	training_time = TRAINING_TIME
	rng.randomize()


func display_name() -> String:
	return "Ritualkammer"


func asset_kind() -> StringName:
	return &"ritual_chamber"


## Mana while a brave is inside: by time like every training building, times
## RITUAL_CHAMBER_MANA_MULT (user spec 2026-12-11) — 1,2 per sacrifice in 1 s as
## before, but a faster chamber makes each sacrifice cheaper. Until then the rate
## was scaled so a sacrifice cost 1,2 whatever the training time.
func training_mana_rate() -> float:
	return Balance.TRAINING_MANA_PER_BUILDING * Balance.RITUAL_CHAMBER_MANA_MULT


## The brave is gone (the base frees it and, with `produces` null, spawns
## nothing); then the tribe's sacrifice count goes up.
func _finish_one() -> void:
	var had_trainee: bool = is_instance_valid(trainee)
	super._finish_one()
	if had_trainee and tribe != null:
		tribe.ritual_sacrifices += 1
		var angel: AngelGolem = angel_for(tribe)
		if angel != null:
			angel.credit_sacrifice()
		if tribe.ritual_sacrifices % Balance.RITUAL_CHAMBER_BRAVES_PER_REWARD == 0:
			grant_reward()


## The angel golemin of `t` the tribe's latest sacrifice counts for (user spec 2026-12-21): every
## sacrifice counts for ONE of them, in turn (by the tribe's sacrifice count, in the order of its unit
## list), whatever the chamber's reward switch says and on top of that reward. Null without one.
static func angel_for(t: Tribe) -> AngelGolem:
	var angels: Array[AngelGolem] = []
	if t == null:
		return null
	for u in t.units:
		if is_instance_valid(u) and u is AngelGolem and u.state != Unit.State.DEAD and not u.doomed:
			angels.append(u as AngelGolem)
	if angels.is_empty():
		return null
	return angels[posmod(t.ritual_sacrifices - 1, angels.size())]


## Golemins of `t` a sacrifice can credit a kill to: living golems and demon golems.
## The Genesis golemin does not grow by kills — a kill would be lost on her; the angel golemin grows
## by the sacrifices themselves (angel_for).
static func kill_targets(t: Tribe) -> Array[Golem]:
	var golems: Array[Golem] = []
	if t == null:
		return golems
	for u in t.units:
		if is_instance_valid(u) and u is Golem and not (u is GenesisGolem) and not (u is AngelGolem) \
				and u.state != Unit.State.DEAD and not u.doomed:
			golems.append(u as Golem)
	return golems


## Whether the tribe's sacrifices credit kills right now: the switch is on golemins
## and one lives (2026-12-06). False means mana — chosen or as the automatic fallback.
static func feeds_golems_now(t: Tribe) -> bool:
	return t != null and t.ritual_feeds_golems and not kill_targets(t).is_empty()


## One reward: with the switch on golemins and one alive, a kill for a random one of
## them; else mana for a random spell with at most RITUAL_CHAMBER_MANA_MAX_CHARGES
## charges that can still take some — among those switched on, and only when none is,
## among the rest. Returns what happened (&"kill", &"mana" or &"none" — all full).
func grant_reward() -> StringName:
	if tribe == null:
		return &"none"
	if tribe.ritual_feeds_golems:
		var golems: Array[Golem] = kill_targets(tribe)
		if not golems.is_empty():
			golems[rng.randi_range(0, golems.size() - 1)]._credit_kill()
			return &"kill"
	var spells: Array[Spell] = []
	var active: Array[Spell] = []
	for spell in tribe.spells:
		if spell != null and spell.max_charges <= Balance.RITUAL_CHAMBER_MANA_MAX_CHARGES \
				and not spell.is_full():
			spells.append(spell)
			if spell.active:
				active.append(spell)
	if spells.is_empty():
		return &"none"
	if not active.is_empty():
		spells = active
	spells[rng.randi_range(0, spells.size() - 1)].add_charge_mana(
		Balance.RITUAL_CHAMBER_MANA_REWARD)
	tribe._emit_spell_charges()
	return &"mana"


func _update_construction_visual() -> void:
	super._update_construction_visual()
	_update_glow()


func _update_damage_visual() -> void:
	super._update_damage_visual()
	_update_glow()


## True while the violet glow is lit.
func glow_lit() -> bool:
	return is_usable()


func _update_glow() -> void:
	if _mesh_root == null or not _has_custom_model:
		return
	var lit: bool = glow_lit()
	for node in _mesh_root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in range(mi.mesh.get_surface_count()):
			var src: Material = mi.mesh.surface_get_material(i)
			if src == null or src.resource_name != GLOW_MATERIAL:
				continue
			mi.set_surface_override_material(i, null if lit else _glow_out(src))


static func _glow_out(src: Material) -> Material:
	if _glow_out_cache.has(src):
		return _glow_out_cache[src]
	var dark: Material = src.duplicate()
	var base: BaseMaterial3D = dark as BaseMaterial3D
	if base != null:
		base.emission_enabled = false
		base.albedo_color = base.albedo_color * GLOW_OUT_TINT
	_glow_out_cache[src] = dark
	return dark


## Authored with the entrance facing south (+z); the base rotates the mesh root.
func _create_visuals() -> void:
	super._create_visuals()
	if _has_custom_model:
		return
	var span: float = float(footprint.x)

	# Low round stone floor.
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = span * 0.46
	disc.bottom_radius = span * 0.5
	disc.height = 0.3
	floor_mesh.mesh = disc
	floor_mesh.material_override = _make_material(C_STONE)
	floor_mesh.position.y = 0.15
	_mesh_root.add_child(floor_mesh)

	# Four obelisks on the diagonals.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var obelisk: MeshInstance3D = MeshInstance3D.new()
			var ob: CylinderMesh = CylinderMesh.new()
			ob.top_radius = 0.05
			ob.bottom_radius = 0.22
			ob.height = 2.0
			ob.radial_segments = 4
			obelisk.mesh = ob
			obelisk.material_override = _make_material(C_STONE)
			obelisk.position = Vector3(sx * span * 0.32, 1.15, sz * span * 0.32)
			_mesh_root.add_child(obelisk)

	# The altar in the middle and the glow above it.
	var altar: MeshInstance3D = MeshInstance3D.new()
	var ab: BoxMesh = BoxMesh.new()
	ab.size = Vector3(0.9, 0.6, 0.6)
	altar.mesh = ab
	altar.material_override = _make_material(C_ALTAR)
	altar.position.y = 0.6
	_mesh_root.add_child(altar)

	var glow: MeshInstance3D = MeshInstance3D.new()
	var gs: SphereMesh = SphereMesh.new()
	gs.radius = 0.28
	gs.height = 0.56
	glow.mesh = gs
	var mat: StandardMaterial3D = _make_material(C_GLOW)
	mat.emission_enabled = true
	mat.emission = C_GLOW
	mat.emission_energy_multiplier = 1.5
	glow.material_override = mat
	glow.position.y = 1.25
	_mesh_root.add_child(glow)

	_add_flag()
