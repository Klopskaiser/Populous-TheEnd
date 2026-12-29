class_name Tribe extends RefCounted

## One tribe (player or AI). Player and AI are identical Tribe instances —
## all mutations go through TribeCommands (or the tribe's own methods below).
## There is NO tribe wood stock: wood exists only physically as piles on the
## ground (WoodPileManager) and gets delivered to construction sites.
##
## Pure data class (no Node dependency) so it is headless-testable. Signals go
## through the Events autoload; the lookup is guarded so tests without
## autoloads work.

## Mana per second per population member.
const MANA_BASE_RATE: float = Balance.MANA_BASE_RATE
## Float slack for the charge arithmetic.
const MANA_EPS: float = 0.0001

## Hard unit cap per tribe (phase 7i): no hut spawn / training beyond this, on
## top of the housing capacity — whichever limits first.
const MAX_UNITS: int = Balance.TRIBE_MAX_UNITS

## Population-growth control (phase 7i): governs how huts are auto-manned by
## nearby idle braves. NONE empties all huts (no growth); MINIMAL keeps one crew
## per hut; MAXIMUM fills huts to capacity. Manual manning works in every mode.
enum GrowthMode { NONE, MINIMAL, MAXIMUM }

## Per-tribe growth setting (player drives it via the sidebar; AI keeps the
## default). MAXIMUM = grow like before (huts fill up from nearby idle braves).
var growth_mode: GrowthMode = GrowthMode.MAXIMUM

## Military units (warrior/firewarrior/preacher) auto-crew nearby GROUND vehicles
## whose crew is short, and take over neutral (unmanned) ones — see
## CrewedVehicle._tick_auto_recrew. Default on; the AI keeps the default (player
## and AI share the same Tribe struct, so no AI code reads this). Airships are
## excluded; the shaman and braves are never pulled in.
var auto_recrew_vehicles: bool = true

## Tribe-wide hut-upgrade lock (phase 10f): while off, huts whose upgrade is due
## simply wait (the due "progress" holds at 100 %) instead of sending their crew
## out for wood. Default on, so the AI upgrades without needing any own logic.
## Player toggles it in the sidebar header, next to the growth control.
var upgrades_allowed: bool = true

## Per-tribe catapult cap: every workshop of the tribe stops producing once
## owned_catapult_count() reaches it. Player adjusts it in the sidebar
## (followers tab); AI keeps the default.
const MAX_CATAPULTS_DEFAULT: int = 3
const MAX_CATAPULTS_LIMIT: int = 20
var max_catapults: int = MAX_CATAPULTS_DEFAULT

## Analoge Pro-Stamm-Limits für die weiteren Fahrzeugtypen (eigene Stepper).
const MAX_FIRE_RAMS_DEFAULT: int = 3
const MAX_FIRE_RAMS_LIMIT: int = 20
var max_fire_rams: int = MAX_FIRE_RAMS_DEFAULT

const MAX_AIRSHIPS_DEFAULT: int = 2
const MAX_AIRSHIPS_LIMIT: int = 10
var max_airships: int = MAX_AIRSHIPS_DEFAULT

const MAX_FLAKS_DEFAULT: int = 3
const MAX_FLAKS_LIMIT: int = 20
var max_flaks: int = MAX_FLAKS_DEFAULT

## Globale Fertigungsschalter je Fahrzeugtyp (Nutzervorgabe 2026-12-11): die
## Kombiwerkstätten (Werkstatt: Katapult + Feuerramme, Werft: Luftschiff + Flak)
## bauen nur eingeschaltete Typen; sind beide an, im Wechsel bzw. den, der sein
## Limit noch nicht erreicht hat (Workshop.pick_product).
var produce_catapults: bool = true
var produce_fire_rams: bool = true
var produce_airships: bool = true
var produce_flaks: bool = true
## Tierzucht (2026-12-20 night): remaining seconds of every active meat buff. One buff
## covers MEAT_BUFF_PEOPLE housed hut crew for MEAT_BUFF_TIME (tick_meat).
var meat_buffs: PackedFloat32Array = PackedFloat32Array()
## The same for hunted meat (plans/10p stage 4): weaker (HUNT_MEAT_BONUS) and only for the
## people the farm buffs leave uncovered.
var hunt_buffs: PackedFloat32Array = PackedFloat32Array()
## Breeding bonus of the huts this tick: bonus x share of the hut crew covered.
var meat_breeding_bonus: float = 0.0
## Dampfmaschinenhalle (Paket 3, 2026-12-20): one switch per tank; no tank limit.
var produce_tank_crossbows: bool = true
var produce_tank_cannons: bool = true

var id: int = 0
var color: Color = Color.WHITE
var mana: float = 0.0
var units: Array[Unit] = []
## Believers among `units` (counts_population): vehicles are devices and stay
## out of population, mana and the defeat checks. Kept as a counter because
## population() runs every tick from the mana economy, the huts, the AI cache
## and the sidebar. Until 2026-09-06 population() was units.size() and the
## `counts_population` flag was dead code — every catapult/ram/airship produced
## mana and occupied hut housing.
var _population: int = 0
var buildings: Array[Building] = []
## The tribe's single spell caster; kept in sync by add_unit/remove_unit
## (null while she is dead — the reincarnation site respawns her).
var shaman: Unit = null
## The tribe's preachers, kept in sync by add_unit/remove_unit (phase 8.2):
## the firewarrior's priest-priority scan iterates THESE few units instead of
## an uncapped radius query over the whole battle (measured hotspot).
var preachers: Array[Unit] = []
## Spell set (charge system), installed via set_spells (cost-sorted).
var spells: Array[Spell] = []
## Unpaid forester upkeep (phase 10c: there is no mana pool to draw it from,
## so it is a debt the following income settles before anything charges).
var _upkeep_debt: float = 0.0
## Income share (mana/s) already reserved by upkeep this physics step (_open_upkeep_round).
var _upkeep_rate_claimed: float = 0.0
## The foresters' part of _upkeep_rate_claimed: they share one budget (Forester._paid_workers).
var _forester_rate_claimed: float = 0.0
## Physics frame of the current round of claims (_open_upkeep_round).
var _upkeep_frame: int = -1
## Wie _upkeep_rate_claimed, aber fuer Verbraucher OHNE Deckelung (aktive
## Ausbildung): sie zahlen in jedem Fall, brauchen aber trotzdem eine sichtbare
## Rate. Wird wie der Claim je Tick zurueckgesetzt.
var _upkeep_rate_booked: float = 0.0

## Out of the match (phase 10d): the tribe lost its last unit. Everything it
## still owned was razed by eliminate(); it takes no orders any more (UI and AI
## both bail out), produces nothing and charges no spells. The object itself
## stays around so the win evaluation and the statistics remain consistent.
## Irreversible.
var eliminated: bool = false
## Braves sacrificed in the tribe's ritual chambers (RitualChamber): every
## RITUAL_CHAMBER_BRAVES_PER_REWARD-th brings a reward.
var ritual_sacrifices: int = 0
## Followers given to the tribe's totem (Totem, volcano world): TotemWorld reads
## the count and calms the world on every new one.
var totem_sacrifices: int = 0
## Tribe-wide switch of all its ritual chambers (user spec 2026-12-06): true = the
## sacrifices credit kills to a golemin, false = they produce mana. It stores the
## CHOICE; without a living golemin or demon golemin the chambers fall back to mana
## on their own and return once one is summoned (RitualChamber.feeds_golems_now).
var ritual_feeds_golems: bool = true
## Personality of the AI driving this tribe (AIPersonality.display_name, set by
## Main in skirmish; empty for the player) — shown in the sidebar's tribe bars.
var ai_personality_name: String = ""
## Which shaman this tribe has (ShamanKind id, phase 10n): chosen in the skirmish
## menu or drawn, resolved by Main before the shaman appears (every mode, user spec
## 2026-12-12). CLASSIC (no boons) only for a tribe without a shaman.
var shaman_kind: StringName = ShamanKind.CLASSIC
## Tribe this AI's attack waves and spell raids currently go for (-1: none / not an
## AI; 2026-12-05). Public so the OTHER AIs can avoid ganging up on one victim
## (AIState.target_tribe_score); the AI controller saves it with its own state.
var ai_target_tribe: int = -1

# --- Statistics (end screen; saved with the game, 2026-11-23) ------------------------
## Enemy units this tribe killed — by its golems (all three kinds) and by anything
## else (units, vehicles, towers, spells). Vehicles do not count as kills or losses:
## they are devices, not living beings. See TribeStats.record_death.
var kills_by_golems: int = 0
var kills_other: int = 0
## Own units that died (vehicles excluded).
var units_lost: int = 0
## Most followers the tribe ever had at the same time.
var peak_population: int = 0

var _events: Node = null
var _events_resolved: bool = false


func _init(p_id: int = 0, p_color: Color = Color.WHITE) -> void:
	id = p_id
	color = p_color


# --- Derived values ---------------------------------------------------------

## Followers (believers) of the tribe — vehicles excluded, their crew counted
## like anyone else. Drives mana income and the hut housing limit.
func population() -> int:
	return _population


## At or above the hard unit cap (phase 7i). Deliberately counts EVERY unit,
## vehicles included (CLAUDE.md §4) — unlike population().
func at_unit_cap() -> bool:
	return units.size() >= MAX_UNITS


## Sum of the housing capacity of all (finished) buildings.
## Perf (2026-12-07): every hut asks this in every tick, and the sum walks all
## buildings — quadratic in the hut count (4 ms per tick at 120 huts). While a
## BuildingManager tick runs, the sum is taken once (begin_housing_cache /
## end_housing_cache); a hut finished or wrecked mid-tick shows up one tick later.
## Outside that window (tests, UI) it is always computed fresh.
func housing_capacity() -> int:
	if _housing_cache >= 0:
		return _housing_cache
	return _sum_housing_capacity()


var _housing_cache: int = -1


func begin_housing_cache() -> void:
	_housing_cache = _sum_housing_capacity()


func end_housing_cache() -> void:
	_housing_cache = -1


func _sum_housing_capacity() -> int:
	var total: int = extra_housing
	for building in buildings:
		total += building.housing_capacity()
	return total


## Catapults counting toward the tribe's cap: every own siege engine WITH crew
## (enemy-captured ones leave `units` via convert_to_tribe and stop counting
## automatically). Unmanned ones do not count (user spec 2026-12-21, _crewed).
func owned_catapult_count() -> int:
	var count: int = 0
	for unit in units:
		if is_instance_valid(unit) and unit is SiegeEngine \
				and unit.state != Unit.State.DEAD and _crewed(unit):
			count += 1
	return count


## Whether a vehicle counts toward its cap (user spec 2026-12-21: unmanned siege units
## do not count as the tribe's own for the limits). Crew boarded OR on its way counts,
## so a fresh vehicle whose crew is walking over still holds its slot and the workshop
## does not start the next one at once. The tanks have no cap and count as they are.
## Duck-typed like the counts below, so tribe.gd does not depend on the vehicle classes.
static func _crewed(unit: Unit) -> bool:
	return not unit.has_method(&"has_own_crew") or bool(unit.call(&"has_own_crew"))


## Feuerrammen des Stamms (Zählung wie owned_catapult_count; über unit_kind,
## damit tribe.gd nicht von den Fahrzeugklassen abhängt).
func owned_fire_ram_count() -> int:
	var count: int = 0
	for unit in units:
		if is_instance_valid(unit) and unit.unit_kind() == &"fireram" \
				and unit.state != Unit.State.DEAD and _crewed(unit):
			count += 1
	return count


## Luftschiffe des Stamms (Zählung wie owned_catapult_count).
func owned_airship_count() -> int:
	var count: int = 0
	for unit in units:
		if is_instance_valid(unit) and unit.unit_kind() == &"airship" \
				and unit.state != Unit.State.DEAD and _crewed(unit):
			count += 1
	return count


## Armbrust-Flaks des Stamms (Zählung wie owned_catapult_count).
func owned_flak_count() -> int:
	var count: int = 0
	for unit in units:
		if is_instance_valid(unit) and unit.unit_kind() == &"flak" \
				and unit.state != Unit.State.DEAD and _crewed(unit):
			count += 1
	return count


## Vehicle kinds by unit_kind(): &"siege", &"fireram", &"airship", &"flak".
func owned_vehicle_count(kind: StringName) -> int:
	match kind:
		&"siege": return owned_catapult_count()
		&"fireram": return owned_fire_ram_count()
		&"airship": return owned_airship_count()
		&"flak": return owned_flak_count()
		&"steam_tank_crossbow", &"steam_tank_cannon": return _owned_unit_kind_count(kind)
	return 0


func _owned_unit_kind_count(kind: StringName) -> int:
	var count: int = 0
	for u in units:
		if is_instance_valid(u) and u.state != Unit.State.DEAD and u.unit_kind() == kind:
			count += 1
	return count


func vehicle_cap(kind: StringName) -> int:
	match kind:
		&"siege": return max_catapults
		&"fireram": return max_fire_rams
		&"airship": return max_airships
		&"flak": return max_flaks
		# No tank limit (user answer 2026-12-20): only the unit hard cap applies.
		&"steam_tank_crossbow", &"steam_tank_cannon": return Balance.TRIBE_MAX_UNITS
	return 0


## Whether the tribe's production switch for this vehicle kind is on.
func produces(kind: StringName) -> bool:
	if kind in locked_vehicles:
		return false
	match kind:
		&"siege": return produce_catapults
		&"fireram": return produce_fire_rams
		&"airship": return produce_airships
		&"flak": return produce_flaks
		&"steam_tank_crossbow": return produce_tank_crossbows
		&"steam_tank_cannon": return produce_tank_cannons
	return false


## Building prerequisites (user spec 2026-12-11, "muss stehen"): a kind may only
## be PLACED while a finished building of one of the listed kinds stands. If it
## falls, the kind is locked again; buildings already standing keep working.
## Keys and values are Building.asset_kind() identifiers.
## Since 2026-12-20 the forester needs a barracks (Natur path: Kaserne -> Försterei).
## Since 2026-12-21 the Mana path runs Tempel/Feuertempel -> Wachturm -> Ritualkammer
## (user spec: the tower's spell ward fits the theme).
const BUILDING_PREREQUISITES: Dictionary = {
	&"airship_wharf": [&"training_hall"],
	&"watchtower": [&"temple", &"firewarrior_camp"],
	&"ritual_chamber": [&"watchtower"],
	&"forester": [&"warrior_camp"],
	# Bretter (Paket 2, 2026-12-20): the sawmill follows the training hall, the
	# board tower the sawmill (it is the only source of boards).
	&"sawmill": [&"training_hall"],
	&"reinforced_watchtower": [&"sawmill"],
	# Paket 3 (2026-12-20 night): steam tanks need boards, the farm the forester.
	&"steam_factory": [&"sawmill"],
	&"animal_farm": [&"forester"],
	&"nature_grove": [&"animal_farm"],   # user spec 2026-12-29
}

## Zaubersperre (Nutzervorgabe 2026-12-20): a spell CHARGES only while a finished
## building of one of the listed kinds stands — same rule as BUILDING_PREREQUISITES.
## Locked, it takes no mana (Spell.locked); charges already stored stay castable.
## Keys are Spell.id, values Building.asset_kind() identifiers.
const SPELL_PREREQUISITES: Dictionary = {
	&"golem": [&"ritual_chamber"],
	&"demon_golem": [&"ritual_chamber"],
	# At the chamber again since 2026-12-29 (2026-12-21 to then the animal farm): every path
	# has its own growth, Natur the farm's offspring, Mana the genesis golem, boards the trees.
	&"genesis_golem": [&"ritual_chamber"],
	&"angel_golem": [&"ritual_chamber"],
	&"tree_growth": [&"sawmill"],   # user spec 2026-12-29, before that the forester
	&"stampede": [&"forester"],   # user spec 2026-12-29
	&"god_vision": [&"reinforced_watchtower"],   # Göttervision (user spec 2026-12-22)
}


## Campaign missions (user spec 2026-12-20): the tech tree opens over the journey. With
## `mission_limits` set the tribe may place only the kinds in `mission_buildings`
## (Building.asset_kind(); the prerequisites above still apply on top). Its spells are
## limited by the set it is handed (set_spells), so there is no second list for them.
var mission_limits: bool = false
var mission_buildings: Array[StringName] = []
## Vehicle kinds (unit_kind()) its shops do not know how to build in this mission.
var locked_vehicles: Array[StringName] = []
## Living space the mission gives the tribe beside its huts (I.5, 2026-12-24).
var extra_housing: int = 0
## Campaign missions (user spec 2026-12-23, I.4): the tribe's people on foot see at most
## `sight_cap` metres and attack on their own only from `aggro_cap` metres on. INF = the
## ordinary values. Set by the mission's script, never in a skirmish.
var sight_cap: float = INF
var aggro_cap: float = INF
## Campaign missions (I.6): while the two sides talk, nobody of this tribe picks a target of its
## own, on foot or in a vehicle. Orders and hitting back stay.
var holds_fire: bool = false


## Whether this tribe may place a building of `kind` (asset_kind) right now.
func building_unlocked(kind: StringName) -> bool:
	if mission_limits and kind not in mission_buildings:
		return false
	return _has_ready_building(BUILDING_PREREQUISITES.get(kind, []))


## Whether `spell_id` may charge right now (SPELL_PREREQUISITES).
func spell_unlocked(spell_id: StringName) -> bool:
	return _has_ready_building(SPELL_PREREQUISITES.get(spell_id, []))


## True when `needs` is empty or a finished, living building of one of its kinds stands.
func _has_ready_building(needs: Array) -> bool:
	if needs.is_empty():
		return true
	for b in buildings:
		if is_instance_valid(b) and b.health > 0 and not b.under_construction \
				and b.asset_kind() in needs:
			return true
	return false


## Sets Spell.locked from SPELL_PREREQUISITES; one pass over the buildings. Called
## at the start of every tick, so a lock follows the building within one tick.
## Emits spell_charges_changed when a lock flips (the spell bar greys out).
func refresh_spell_locks() -> void:
	if spells.is_empty():
		return
	var standing: Dictionary = {}
	for b in buildings:
		if is_instance_valid(b) and b.health > 0 and not b.under_construction:
			standing[b.asset_kind()] = true
	var changed: bool = false
	for spell in spells:
		var needs: Array = SPELL_PREREQUISITES.get(spell.id, [])
		var locked: bool = false
		if not needs.is_empty():
			locked = true
			for kind in needs:
				if standing.has(kind):
					locked = false
					break
		if spell.locked != locked:
			spell.locked = locked
			changed = true
	if changed:
		_emit_spell_charges()


func set_produces(kind: StringName, on: bool) -> void:
	match kind:
		&"siege": produce_catapults = on
		&"fireram": produce_fire_rams = on
		&"airship": produce_airships = on
		&"flak": produce_flaks = on
		&"steam_tank_crossbow": produce_tank_crossbows = on
		&"steam_tank_cannon": produce_tank_cannons = on


## Applies a new growth mode (sidebar slider): manual crew overrides on huts
## only hold until the player moves the slider again — clear them all so every
## hut follows the new mode. Direct `growth_mode =` assignment (tests, setup)
## deliberately skips this.
func set_growth_mode(mode: GrowthMode) -> void:
	growth_mode = mode
	for building in buildings:
		if building.has_method("clear_manual_override"):
			building.clear_manual_override()


## Current mana income per second: the population base rate since phase 10c
## (praying at the reincarnation site was dropped as a feature), plus the fox
## mage's own income while she lives (10n). Forester upkeep is booked as a debt
## against this income (consume_mana) and is not netted here.
func mana_rate() -> float:
	return mana_population() * MANA_BASE_RATE + shaman_mana_rate()


# --- Shaman boons (phase 10n) -----------------------------------------------------
# Each rule is one query here, so the buildings and units ask once instead of
# matching shaman kinds themselves. CLASSIC (a tribe without a shaman) gets the
# plain values everywhere.

## Work speed of one building kind (asset_kind) for this tribe: 1.0 normally,
## Balance.SHAMAN_BUILDING_SPEED per shaman. Training buildings run their timer
## this much faster, workshops count their worker-seconds this much faster.
func building_speed(kind: StringName) -> float:
	var table: Dictionary = Balance.SHAMAN_BUILDING_SPEED.get(shaman_kind, {})
	return float(table.get(kind, 1.0))


## True while the tribe's shaman is on the map and not dead.
func shaman_alive() -> bool:
	return shaman != null and is_instance_valid(shaman) and shaman.state != Unit.State.DEAD


## A mission keeps the shaman busy somewhere off the map (MissionDirector.send_shaman_away):
## what she is doing, shown at her picture, and the seconds left (below 0: no clock).
var shaman_away_text: String = ""
var shaman_away_left: float = -1.0


## True while the shaman takes orders and casts: alive and not kept off the map by a mission.
func shaman_at_hand() -> bool:
	return shaman_alive() and not shaman.held_by_mission


## Extra mana per second from the shaman herself (fox mage, only while she lives).
func shaman_mana_rate() -> float:
	if shaman_kind == ShamanKind.FOX_MAGE and shaman_alive():
		return Balance.FOX_MAGE_MANA_RATE
	return 0.0


## Seconds between the shaman's death and her reincarnation.
func shaman_respawn_time() -> float:
	if shaman_kind == ShamanKind.FOX_MAGE:
		return Balance.FOX_MAGE_RESPAWN_TIME
	return Balance.SHAMAN_RESPAWN_TIME


## Whether this tribe's golems have the golem overdrive (Balance.GOLEM_OVERDRIVE_*): the fox
## mage's boon (user spec 2026-12-15, before that an options switch), also while she is dead.
func golem_overdrive() -> bool:
	return shaman_kind == ShamanKind.FOX_MAGE


## Whether the reincarnation site drops the harpy's wood (Balance.HARPY_WOOD_*).
func shaman_brings_wood() -> bool:
	return shaman_kind == ShamanKind.HARPY


## Life per second every member of the tribe heals ALWAYS, even in a fight (lamia,
## user spec 2026-12-22), on top of the out-of-combat healing (tick_healing).
func always_regen() -> float:
	return Balance.LAMIA_REGEN if shaman_kind == ShamanKind.LAMIA else 0.0


## Wood a hut upgrade costs less for this tribe (fairy queen: 2, user spec 2026-12-22).
func hut_upgrade_discount() -> int:
	return Balance.FAIRY_HUT_UPGRADE_DISCOUNT if shaman_kind == ShamanKind.FAIRY_QUEEN else 0


## Seconds of the finishing stage at the end of a new building (Balance.BUILD_FINISH_TIME; none for the
## fairy queen's tribe, user spec 2026-12-21).
func build_finish_time() -> float:
	return 0.0 if shaman_kind == ShamanKind.FAIRY_QUEEN else Balance.BUILD_FINISH_TIME


## Factor on the out-of-combat repair of this tribe's steam tanks (dragon maid: 2, user spec 2026-12-21).
func tank_repair_mult() -> float:
	return Balance.DRAGON_TANK_REPAIR_MULT if shaman_kind == ShamanKind.DRAGON_MAID else 1.0


## Wirksame Bevölkerung für die Manaerzeugung (Phase 10k). Bis
## Balance.MANA_SOFT_CAP zählt jeder Anhänger voll, darüber dämpft eine
## logarithmische Kurve auf etwa ein Viertel je weiterem Kopf: 500 Anhänger
## liefern genau das Doppelte von 100. Ab Balance.MANA_LATE_CAP zählt jeder weitere
## fest Balance.MANA_LATE_SHARE (Nutzervorgabe 2026-12-29), 1000 liefern das 2,75-Fache.
##
## Rein und statisch gehalten (die Kurve ist erschöpfend headless prüfbar,
## Muster: Sidebar.pip_state, Fireball.lift_chance_for_health). Die Schamanin
## zählt mit — population() zählt alle Einheiten, und der Unterschied ist bei
## 100+ Anhängern ohnehin vernachlässigbar (Nutzerentscheidung).
static func mana_population_for(n: int) -> float:
	if n <= Balance.MANA_SOFT_CAP:
		return float(maxi(n, 0))
	var over: float = float(mini(n, Balance.MANA_LATE_CAP) - Balance.MANA_SOFT_CAP)
	var late: float = float(maxi(n - Balance.MANA_LATE_CAP, 0))
	return float(Balance.MANA_SOFT_CAP) * (1.0
		+ log(1.0 + over / Balance.MANA_LOG_SCALE) / log(Balance.MANA_LOG_BASE)) \
		+ late * Balance.MANA_LATE_SHARE


func mana_population() -> float:
	return mana_population_for(population())


# --- Tick (mana economy) ------------------------------------------------------

## Mana is NOT banked (phase 10c): the income of this tick is spread over the
## active, not-yet-full spells right away, and whatever finds no taker is
## discarded. `mana` therefore only carries what a pending upkeep debt has not
## eaten yet — it is a flow, not a stock.
##
## `new_round`: the upkeep claims start afresh, for whoever ticks the tribe by hand. In the game
## (GameState) the physics step decides, so that the claims of the last step are still there
## for the mana line and the charge forecast, which are read right after this.
func tick(delta: float, new_round: bool = true) -> void:
	if new_round:
		_clear_upkeep_round()
	else:
		_open_upkeep_round()
	refresh_spell_locks()   # Zaubersperre (2026-12-20): before anything charges
	var income: float = mana_rate() * delta
	# Forester upkeep is a debt against the income, not against a pool: the
	# foresters have to be paid before anything charges (their intended cost).
	if _upkeep_debt > 0.0:
		var pay: float = minf(_upkeep_debt, income)
		_upkeep_debt -= pay
		income -= pay
	_distribute_mana(income)   # the remainder overflows and is lost
	_emit_mana()
	tick_meat(delta)
	tick_healing(delta)


## Fraction of a life point the lamia's healing has built up (always_regen).
var _heal_frac: float = 0.0


## The lamia's healing: whole life points for everyone who counts as population (herself
## included; no golems, no vehicles), wherever they are — fighting, walking, housed in a
## building or a vehicle. It runs here and not in Unit._tick_regen because the hold kernels
## skip the object tick of a fighting unit; one pass every second costs less than
## taking every hurt fighter out of them.
func tick_healing(delta: float) -> void:
	var rate: float = always_regen()
	if rate <= 0.0:
		return
	_heal_frac += rate * delta
	var heal: int = int(_heal_frac)
	if heal < 1:
		return
	_heal_frac -= float(heal)
	for u in units:
		if not is_instance_valid(u) or u.health >= u.max_health or u.health <= 0 \
				or not u.counts_population or u.state == Unit.State.DEAD or u.doomed:
			continue
		u.health = mini(u.health + heal, u.max_health)


## Meat buff (Tierzucht, user spec 2026-12-20 night): each meat gives MEAT_BUFF_PEOPLE
## people housed in huts more breeding for MEAT_BUFF_TIME — +75 % below
## MEAT_BONUS_POPULATION, +50 % from there on (+50/+35 % until 2026-12-21). It does not
## stack: no hut worker counts twice, so new meat is only taken off the farm racks while
## the active buffs cover fewer people than the huts house (also right when a buff runs
## out). While the tribe is full (meat_paused) the huts breed nothing, so the meat is not
## wasted: running buffs stand still and no new meat is taken (user spec 2026-12-21).
## Hunted meat (hunt_buffs, plans/10p stage 4) runs on the same clock. The racks do not
## count it: farm meat is the stronger one and covers first, hunted meat the rest.
func tick_meat(delta: float) -> void:
	if meat_paused():
		return
	meat_buffs = _run_down(meat_buffs, delta)
	hunt_buffs = _run_down(hunt_buffs, delta)
	var housed: int = housed_breeders()
	while meat_buffs.size() * Balance.MEAT_BUFF_PEOPLE < housed:
		if not _take_farm_meat():
			break
		meat_buffs.append(Balance.MEAT_BUFF_TIME)
	meat_breeding_bonus = farm_meat_bonus(housed) + hunt_meat_bonus(housed)


## The buffs still running after `delta` seconds.
static func _run_down(buffs: PackedFloat32Array, delta: float) -> PackedFloat32Array:
	var kept: PackedFloat32Array = PackedFloat32Array()
	for t in buffs:
		if t - delta > 0.0:
			kept.append(t - delta)
	return kept


## Of `housed` hut people (housed_breeders) those under a farm meat buff.
func farm_meat_people(housed: int) -> int:
	return mini(meat_buffs.size() * Balance.MEAT_BUFF_PEOPLE, housed)


## Those under a hunted meat buff: only people the farm meat leaves uncovered.
func hunt_meat_people(housed: int) -> int:
	return mini(hunt_buffs.size() * Balance.MEAT_BUFF_PEOPLE, housed - farm_meat_people(housed))


## Share of the breeding bonus that comes from farm meat (bonus x share of people covered).
func farm_meat_bonus(housed: int) -> float:
	var people: int = farm_meat_people(housed)
	if people <= 0:
		return 0.0
	var bonus: float = Balance.MEAT_BONUS_SMALL_TRIBE \
		if population() < Balance.MEAT_BONUS_POPULATION else Balance.MEAT_BONUS_LARGE_TRIBE
	return bonus * float(people) / float(housed)


## Share of the breeding bonus that comes from hunted meat, the same for every tribe size.
func hunt_meat_bonus(housed: int) -> float:
	var people: int = hunt_meat_people(housed)
	return Balance.HUNT_MEAT_BONUS * float(people) / float(housed) if people > 0 else 0.0


## True while the huts cannot breed (housing or unit cap reached, Hut.production_progress):
## the meat buffs stand still then (tick_meat).
func meat_paused() -> bool:
	return population() >= housing_capacity() or at_unit_cap()


## People housed in the tribe's huts (they breed).
func housed_breeders() -> int:
	var n: int = 0
	for b in buildings:
		if b is Hut and is_instance_valid(b) and b.health > 0:
			n += (b as Hut).crew.size()
	return n


## Hunted meat handed in at the reincarnation site (plans/10p stage 3), forfeited meat
## included.
var hunt_meat_delivered: int = 0


## A brave brought a killed animal home (Brave._deliver_prey): one meat, whatever its size.
## It works at once — there is no store: a new buff while hut people are uncovered, else it
## renews the oldest hunt buff to the full time (user spec 2026-12-22; also while the tribe is
## full and the clocks stand still). Forfeited only when farm meat covers every hut worker or
## nobody lives in the huts.
func deliver_hunt_meat() -> void:
	hunt_meat_delivered += 1
	var housed: int = housed_breeders()
	var farm: int = farm_meat_people(housed)
	if farm >= housed:
		return
	if farm + hunt_meat_people(housed) < housed:
		hunt_buffs.append(Balance.MEAT_BUFF_TIME)
	else:
		var oldest: int = 0
		for i in range(1, hunt_buffs.size()):
			if hunt_buffs[i] < hunt_buffs[oldest]:
				oldest = i
		hunt_buffs[oldest] = Balance.MEAT_BUFF_TIME
	meat_breeding_bonus = farm_meat_bonus(housed) + hunt_meat_bonus(housed)


## One meat off the fullest farm rack; false when no farm has any.
func _take_farm_meat() -> bool:
	var best: AnimalFarm = null
	for b in buildings:
		if b is AnimalFarm and is_instance_valid(b) and b.health > 0 \
				and (b as AnimalFarm).meat > 0 \
				and (best == null or (b as AnimalFarm).meat > best.meat):
			best = b as AnimalFarm
	return best != null and best.take_meat()


## Meat lying on all farm racks of the tribe.
func stored_meat() -> int:
	var n: int = 0
	for b in buildings:
		if b is AnimalFarm and is_instance_valid(b) and b.health > 0:
			n += (b as AnimalFarm).meat
	return n


# --- Spell charges (phase 6) ---------------------------------------------------

## Installs the spell set, cost-sorted (cheapest first) — that is the order the
## sidebar shows and it keeps the tab readable; the charging itself no longer
## depends on the order (every active spell is fed at once).
func set_spells(p_spells: Array[Spell]) -> void:
	spells = p_spells.duplicate()
	spells.sort_custom(func(a: Spell, b: Spell) -> bool:
		return a.charge_cost < b.charge_cost)
	refresh_spell_locks()


func get_spell(spell_id: StringName) -> Spell:
	for spell in spells:
		if spell.id == spell_id:
			return spell
	return null


## Total mana the charge stores can hold (sum over all spells). Informational
## since phase 10c (the shaman-kill bonus is derived from the victim tribe's
## production now, not from this).
func charge_capacity_mana() -> float:
	var total: float = 0.0
	for spell in spells:
		total += spell.charge_cost * float(spell.max_charges)
	return total


## Books forester worker upkeep (phase 7d). With mana no longer banked
## (phase 10c) there is no pool to take it from: the amount becomes a DEBT that
## the next ticks' income pays off before any spell charges. Returns the amount
## booked, which is always the full amount — the cost cannot be dodged, it can
## only delay the charging.
func consume_mana(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	_upkeep_debt += amount
	return amount


## Outstanding upkeep debt (foresters, active training). Read-only view — the
## next ticks' income pays it off before any spell charges.
func upkeep_debt() -> float:
	return _upkeep_debt


# --- Charge forecast for the UI (phase 10k) -----------------------------------
# With the 10k costs a single charge can take minutes, so the spell bar has to
# say how long. All three helpers below are SNAPSHOTS of the current tick.

## Number of spells currently taking mana (active and not yet full). This is the
## divisor of the income share — _distribute_mana splits evenly among them.
func charging_spell_count() -> int:
	var n: int = 0
	for spell in spells:
		if spell.wants_mana():
			n += 1
	return n


## Continuous upkeep booked this tick (mana/s): forester workers claim theirs via
## claim_upkeep_rate, active training books its own through book_upkeep_rate.
## Read-only view for the UI.
func upkeep_rate() -> float:
	return _upkeep_rate_claimed + _upkeep_rate_booked


## Income (mana/s) that actually reaches the charge stores: gross minus the
## upkeep booked this tick (foresters, active training). Uses the current tick's
## bookings, so it lags by at most one tick — good enough for a display.
func charging_income() -> float:
	return maxf(mana_rate() - upkeep_rate(), 0.0)


func _clear_upkeep_round() -> void:
	_upkeep_rate_claimed = 0.0
	_forester_rate_claimed = 0.0
	_upkeep_rate_booked = 0.0


## Every physics step is a round of claims of its own. tick() runs once per DRAWN frame, buildings
## and golems 60 times a second: below 60 FPS the later steps of a frame found the income
## claimed already and the foresters stood idle in them (fixed 2026-12-24).
func _open_upkeep_round() -> void:
	var frame: int = Engine.get_physics_frames()
	if frame != _upkeep_frame:
		_upkeep_frame = frame
		_clear_upkeep_round()


## Books a CONTINUOUS upkeep: the debt against the income (consume_mana) plus the
## RATE, so the UI can show the net income.
##
## Bugfix 10k: the sidebar showed the gross mana_rate(), so staffing a forester or
## starting a training changed nothing on screen even though the cost was real.
## The forester's claim_upkeep_rate() already recorded a rate (it needs the
## granted amount to scale its workers); training only booked a debt, which is
## invisible. Both now land in upkeep_rate().
func book_upkeep_rate(rate: float, delta: float) -> void:
	if rate <= 0.0 or delta <= 0.0:
		return
	_open_upkeep_round()
	_upkeep_rate_booked += rate
	consume_mana(rate * delta)


## Seconds until `spell` gains its next charge at the current income share.
## INF when it is full, switched off, or nothing is coming in.
##
## SNAPSHOT, not a promise: the value jumps the moment another spell fills up or
## is switched off (the share grows), the population changes, or a forester
## starts working. Callers must present it as "at the current rate".
func seconds_to_next_charge(spell: Spell) -> float:
	if spell == null or not spell.wants_mana():
		return INF
	var sharers: int = maxi(charging_spell_count(), 1)
	var share: float = charging_income() / float(sharers)
	if share <= 0.0:
		return INF
	return maxf(spell.charge_cost - spell.charge_mana, 0.0) / share


## How much of the current income (mana/s) is still free for upkeep this tick.
func free_upkeep_rate() -> float:
	return maxf(mana_rate() - _upkeep_rate_claimed, 0.0)


## Reserves a slice of the income for a continuous upkeep (forester workers)
## and returns what was granted — less than asked for when the tribe simply
## does not earn that much, or when other foresters already claimed it. The
## claim is per tick; Tribe.tick() clears it. Since phase 10c upkeep is paid
## from the INCOME, not from a hoard: a tribe cannot bank mana and then run
## more foresters than it can sustain.
func claim_upkeep_rate(rate: float) -> float:
	_open_upkeep_round()
	var granted: float = minf(maxf(rate, 0.0), free_upkeep_rate())
	_upkeep_rate_claimed += granted
	return granted


## What the foresters of the tribe may spend together this tick (mana/s): the free income plus
## what some of them have claimed already, so every one of them sees the same budget.
func forester_budget() -> float:
	_open_upkeep_round()
	return free_upkeep_rate() + _forester_rate_claimed


## claim_upkeep_rate for a forester's workers.
func claim_forester_rate(rate: float) -> float:
	var granted: float = claim_upkeep_rate(rate)
	_forester_rate_claimed += granted
	return granted


## One-time mana injection (the shaman-kill bonus), spread over the active
## spells exactly like ordinary income. Whatever finds no taker is lost.
func grant_bonus_mana(amount: float) -> void:
	if amount <= 0.0:
		return
	_distribute_mana(amount)
	_emit_mana()


## Spreads `amount` mana over ALL spells that want it (active and not full),
## in equal shares. Returns how much was actually placed — the rest had nowhere
## to go and is DISCARDED by the caller (no mana banking, user spec).
##
## Repeats in rounds because a share can overfill a nearly-complete spell; the
## leftover then goes to the others. Each round fills at least one spell to the
## brim, so the round count is bounded by the number of spells.
func _distribute_mana(amount: float) -> float:
	if amount <= 0.0 or spells.is_empty():
		return 0.0
	var before_charges: int = _total_charges()
	var remaining: float = amount
	var rounds: int = 0
	while remaining > MANA_EPS and rounds <= spells.size():
		rounds += 1
		var takers: int = 0
		for spell in spells:
			if spell.wants_mana():
				takers += 1
		if takers == 0:
			break
		var share: float = remaining / float(takers)
		var used: float = 0.0
		for spell in spells:
			if spell.wants_mana():
				used += spell.add_charge_mana(share)
		if used <= MANA_EPS:
			break
		remaining -= used
	if _total_charges() != before_charges:
		_emit_spell_charges()
	return amount - remaining


func _total_charges() -> int:
	var total: int = 0
	for spell in spells:
		total += spell.charges
	return total


## Switches a spell's charging on or off (right-click on its button). Stored
## charges and the partial fill are untouched — only the income stops.
func set_spell_active(spell_id: StringName, value: bool) -> void:
	var spell: Spell = get_spell(spell_id)
	if spell == null or spell.active == value:
		return
	spell.active = value
	_emit_spell_charges()


func active_spell_count() -> int:
	var count: int = 0
	for spell in spells:
		if spell.wants_mana():
			count += 1
	return count


# --- Unit / building registry ---------------------------------------------------

func add_unit(unit: Unit) -> void:
	if unit in units:
		return
	units.append(unit)
	unit.tribe = self
	if unit.counts_population:
		_population += 1
		peak_population = maxi(peak_population, _population)
	if unit.unit_kind() == &"shaman":
		shaman = unit
		unit.on_joined_tribe(self)
	elif unit.unit_kind() == &"preacher" and unit not in preachers:
		preachers.append(unit)
	_emit_population()


func remove_unit(unit: Unit) -> void:
	if unit in units and unit.counts_population:
		_population -= 1
	units.erase(unit)
	if shaman == unit:
		shaman = null
	if not preachers.is_empty():
		preachers.erase(unit)
	_emit_population()


func add_building(building: Building) -> void:
	if building in buildings:
		return
	buildings.append(building)
	building.tribe = self
	_emit_population()


func remove_building(building: Building) -> void:
	buildings.erase(building)
	_emit_population()


## Called by buildings when their capacity changes (construction finished).
func notify_housing_changed() -> void:
	_emit_population()


# --- Elimination (phase 10d) ------------------------------------------------------

## The tribe is out: everything it still owns is razed and its magic goes dead.
## Called exactly once by GameState.check_defeats on the transition to "defeated".
## Buildings and vehicles go down so no orphaned base keeps standing on the map;
## the Tribe object itself lives on (see `eliminated`).
func eliminate() -> void:
	if eliminated:
		return
	eliminated = true
	# destroy() calls back into remove_building -> iterate a copy.
	for building in buildings.duplicate():
		if is_instance_valid(building) and building.health > 0:
			building.destroy()
	# Crewed vehicles (catapult, fire ram, airship) are units, not buildings —
	# with nobody left to man them they are scrap too.
	for unit in units.duplicate():
		if is_instance_valid(unit) and unit is CrewedVehicle \
				and unit.state != Unit.State.DEAD:
			unit.take_damage(unit.max_health)
	# No more magic: stored charges and the half-filled charge bars are void.
	for spell in spells:
		spell.charges = 0
		spell.charge_mana = 0.0
		spell.charge_progress = 0.0
	mana = 0.0
	_upkeep_debt = 0.0
	_emit_mana()
	_emit_spell_charges()
	_emit_population()


# --- Events bus (guarded: absent in headless tests) --------------------------------

func _bus() -> Node:
	if not _events_resolved:
		_events_resolved = true
		var loop: MainLoop = Engine.get_main_loop()
		if loop is SceneTree:
			_events = (loop as SceneTree).root.get_node_or_null("Events")
	return _events


func _emit_mana() -> void:
	var bus: Node = _bus()
	if bus != null:
		bus.mana_changed.emit(id, mana)


func _emit_population() -> void:
	var bus: Node = _bus()
	if bus != null:
		bus.population_changed.emit(id, population(), housing_capacity())


func _emit_spell_charges() -> void:
	var bus: Node = _bus()
	if bus != null:
		bus.spell_charges_changed.emit(id)
