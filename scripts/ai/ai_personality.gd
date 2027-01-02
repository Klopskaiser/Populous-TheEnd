class_name AIPersonality extends RefCounted

## Personality of ONE skirmish AI (user spec 2026-11-22): the same rules and the
## same controller for every AI, but different priorities — when it attacks, how
## many huts it builds before the army, how many towers and how early vehicles, and
## which big spells it saves its mana for.
##
## - AGGRESSIVE: the behaviour the AI had before (small early waves, the shaman
##   marches with every wave). Its values are the old constants, so a controller
##   without an explicit personality plays exactly as before.
## - ECONOMIC: builds its first defenders early as well, but does not attack until
##   its economy stands — many more huts early, faster housing growth, a bigger
##   first wave.
## - DEFENSIVE: like the economist, but more watchtowers (they grow with the
##   village), vehicles earlier, and it spreads out somewhat more slowly (fewer
##   huts first, a more compact village).
##
## Pure data plus a few pure helpers — no world access, headless-testable.

enum Kind { AGGRESSIVE, ECONOMIC, DEFENSIVE }

const IDS: Array[StringName] = [&"aggressive", &"economic", &"defensive"]

var kind: Kind = Kind.AGGRESSIVE

# --- Attack -----------------------------------------------------------------------
## First attack wave (open arena / cramped arena) and its growth per finished wave.
var first_wave: int = AIState.ARMY_ATTACK_SIZE
var first_wave_cramped: int = Balance.AI_ARMY_ATTACK_SIZE_CRAMPED
var wave_growth: int = AIState.ATTACK_WAVE_GROWTH
## TRAIN -> ATTACK additionally needs this population (0 = no condition).
var attack_min_pop: int = 0

# --- Economy ----------------------------------------------------------------------
## Huts the base build order puts up before the second and third camp.
var target_huts: int = AIState.TARGET_HUTS
## Housing-pressure trigger (share of the capacity) and the absolute headroom.
var housing_pressure: float = Balance.AI_HOUSING_PRESSURE
var housing_headroom: int = Balance.AI_MIN_HOUSING_HEADROOM
## Hut construction sites at the same time.
var max_hut_sites: int = Balance.AI_MAX_HUT_SITES
## One parallel construction site per this many braves.
var braves_per_site: int = Balance.AI_BRAVES_PER_SITE
## Braves kept out of training (share of the population).
var economy_brave_share: float = Balance.AI_ECONOMY_BRAVE_SHARE
## Share of the huts whose fresh braves walk straight into training (BUILD / army lag).
var training_share_build: float = Balance.AI_TRAINING_HUT_SHARE_BUILD
var training_share_army: float = Balance.AI_TRAINING_HUT_SHARE_ARMY
## Settlement anchors the plot search may spread over (open arena; the cramped arena
## keeps its own compact value). Fewer = a more compact village.
var settlement_anchors: int = Balance.AI_MAX_SETTLEMENT_ANCHORS

# --- Army mix ---------------------------------------------------------------------
var share_warrior: float = Balance.AI_ARMY_SHARE_WARRIOR
var share_firewarrior: float = Balance.AI_ARMY_SHARE_FIREWARRIOR
var share_preacher: float = Balance.AI_ARMY_SHARE_PREACHER

# --- Defence ----------------------------------------------------------------------
## Home guard: the standing army this AI trains even before its first attack (also
## in BUILD) — `guard_base` plus `guard_per_pop` per follower. 0 = none (aggressive:
## its waves are its defence). The economist's "early defenders".
var guard_base: int = 0
var guard_per_pop: float = 0.0
## Watchtowers: a base count plus one per `huts_per_tower` usable huts (0 = no
## growth), capped. The cramped arena adds one, as before.
var towers_base: int = Balance.AI_TARGET_WATCHTOWERS
var huts_per_tower: int = 0
var towers_max: int = Balance.AI_TARGET_WATCHTOWERS
## Defensive build order: first towers / the first workshops right after the
## firewarrior camp instead of at the end of the ladder.
var early_towers: int = 0
var early_workshops: bool = false
## Defence radius around the village (factor on AIState.defend_radius).
var defend_radius_mult: float = 1.0

# --- Magic ------------------------------------------------------------------------
## Charges the AI keeps in stock of its everyday spells; it charges these first.
var spell_reserve: Dictionary = {
	&"fireball": 3, &"lightning": 2, &"swarm": 1, &"hypnosis": 1, &"tornado": 1,
	&"landbridge": 1, &"tree_growth": 1,   # Baumwachstum since 2026-12-06
}
## The big spells it saves for, in order: the first one WITHOUT a charge is the
## current savings goal, so over time it collects one of each.
var spell_goals: Array[StringName] = [
	&"firestorm", &"earthquake", &"demon_golem", &"angel_golem", &"supertornado", &"golem", &"volcano",
]
## Takes the shaman (with an escort) out to an enemy village when a big spell is
## charged, even outside an attack wave.
var spell_raids: bool = true

# --- Shaman layer (phase 10n, apply_shaman) ---------------------------------------
## Shaman kind this personality was adapted to (&"classic" = no layer yet).
var shaman: StringName = &"classic"
## Foresters on top of AIState.forester_target (the werewolf's doubled forester).
var extra_foresters: int = 0
## Production shops per kind on top of AIState.workshop_target (the harpy).
var extra_shops: int = 0
## The first workshop and the first wharf (with its training hall) right after the
## first temple instead of from AI_FIRST_SHOPS_POP on (the harpy).
var early_vehicles: bool = false
## The first temple right after the firewarrior camp instead of behind the huts (lamia).
var early_temple: bool = false
## Ritual chambers wanted: the first one after the temple, a second from
## AI_RITUAL_SECOND_POP followers on (0 = never, every shaman but the fox mage).
var ritual_chambers: int = 0

# --- Tech branches (user spec 2026-12-21) -------------------------------------------
## The three late branches in the order this AI takes them: &"steam" (sawmill + steam
## tank factory), &"farm" (animal farm, nature grove) and &"ritual" (sacrifices:
## golemin kills, the angel golem). The first starts at AI_TECH_BRANCH_POPS[0] followers,
## the second at [1], the third at [2] — the AI specialises first, and in the endgame it has
## all three; from AI_TECH_LEAD_EXTRA_POP the first one gets a second building.
## The aggressor: tanks, then sacrifices for its golemins, the farm last.
var tech_order: Array[StringName] = [BRANCH_STEAM, BRANCH_RITUAL, BRANCH_FARM]

## Tree-growth charges cast onto ONE grove, followed by a wood crew (Balance.AI_TREE_GROWTH_STACK);
## 1 = single circles over the woods near the base.
var tree_growth_stack: int = 1

const BRANCH_STEAM: StringName = &"steam"
const BRANCH_FARM: StringName = &"farm"
const BRANCH_RITUAL: StringName = &"ritual"


static func aggressive() -> AIPersonality:
	return AIPersonality.new()


static func economic() -> AIPersonality:
	var p: AIPersonality = AIPersonality.new()
	p.kind = Kind.ECONOMIC
	p.first_wave = 24
	p.first_wave_cramped = 16
	p.wave_growth = 10
	p.attack_min_pop = 70
	p.target_huts = 12
	p.housing_pressure = 0.55
	p.housing_headroom = 20
	p.max_hut_sites = 4
	p.braves_per_site = 6
	p.economy_brave_share = 0.45
	p.training_share_build = 0.12
	p.training_share_army = 0.45
	p.settlement_anchors = Balance.AI_MAX_SETTLEMENT_ANCHORS + 1
	p.guard_base = 6
	p.guard_per_pop = 0.12
	p.towers_base = Balance.AI_TARGET_WATCHTOWERS
	p.huts_per_tower = 10
	p.towers_max = 4
	p.spell_reserve = {
		&"fireball": 3, &"lightning": 2, &"swarm": 1, &"hypnosis": 2, &"tornado": 1,
		&"landbridge": 1, &"tree_growth": Balance.AI_TREE_GROWTH_STACK,
	}
	p.tree_growth_stack = Balance.AI_TREE_GROWTH_STACK   # the economist grows its woods hardest
	p.spell_goals = [
		&"earthquake", &"volcano", &"golem", &"angel_golem", &"firestorm", &"supertornado",
		&"genesis_golem",
	]
	# Growth first, then turning the surplus into golemins, the tanks last.
	p.tech_order = [BRANCH_FARM, BRANCH_RITUAL, BRANCH_STEAM]
	return p


static func defensive() -> AIPersonality:
	var p: AIPersonality = AIPersonality.new()
	p.kind = Kind.DEFENSIVE
	p.first_wave = 28
	p.first_wave_cramped = 18
	p.wave_growth = 10
	p.attack_min_pop = 80
	p.target_huts = 10
	p.housing_pressure = 0.58
	p.housing_headroom = 18
	p.max_hut_sites = 3
	p.braves_per_site = 6
	p.economy_brave_share = 0.42
	p.training_share_build = 0.15
	p.training_share_army = 0.45
	p.settlement_anchors = Balance.AI_MAX_SETTLEMENT_ANCHORS_CRAMPED
	p.share_warrior = 0.30
	p.share_firewarrior = 0.45
	p.share_preacher = 0.25
	p.guard_base = 6
	p.guard_per_pop = 0.15
	p.towers_base = 3
	p.huts_per_tower = 4
	p.towers_max = 10
	p.early_towers = 1
	p.early_workshops = true
	p.defend_radius_mult = 1.25
	p.spell_reserve = {
		&"fireball": 3, &"lightning": 2, &"swarm": 2, &"hypnosis": 2, &"tornado": 1,
		&"landbridge": 1, &"tree_growth": 1,
	}
	p.spell_goals = [
		&"genesis_golem", &"firestorm", &"earthquake", &"angel_golem", &"supertornado", &"golem",
		&"volcano",
	]
	p.spell_raids = false
	# Boards first (board towers, tanks at home), then the farm, sacrifices last.
	p.tech_order = [BRANCH_STEAM, BRANCH_FARM, BRANCH_RITUAL]
	return p


## Personality by id (&"aggressive", &"economic", &"defensive"); unknown -> aggressive.
static func from_id(id: StringName) -> AIPersonality:
	match id:
		&"economic":
			return economic()
		&"defensive":
			return defensive()
	return aggressive()


## Resolves the menu choice per AI slot: an id stays, &"random" (or anything unknown)
## draws one — and the drawn slots get DIFFERENT personalities as long as there are
## any left (three random AIs = one of each).
static func resolve_ids(choices: Array[StringName], rng: RandomNumberGenerator) -> Array[StringName]:
	var pool: Array[StringName] = []
	for id in IDS:
		if not choices.has(id):
			pool.append(id)
	var out: Array[StringName] = []
	for choice in choices:
		if IDS.has(choice):
			out.append(choice)
			continue
		if pool.is_empty():
			pool = IDS.duplicate()
		var pick: int = rng.randi_range(0, pool.size() - 1)
		out.append(pool[pick])
		pool.remove_at(pick)
	return out


## The shaman layer (phase 10n, plan 10n step 6): first the personality, then her
## shaman adapts a few values on top — the three personalities stay recognisable.
## Only once per personality object; &"classic" (and anything unknown) changes nothing.
##
## - werewolf: barracks and forester work twice as fast -> more warriors (cheaper in
##   mana now) at the expense of firewarriors, one forester more.
## - harpy: workshops and wharf twice as fast, technicians in half the time -> the
##   first workshop and wharf right after the temple, one shop more per kind.
## - fox mage: builds ritual chambers and sacrifices surplus braves
##   (AIController._tick_ritual); saves for the golem spells first.
## - lamia: temple and fire temple twice as fast -> the temple early, more preachers
##   and firewarriors at the expense of warriors.
## Tech branches (2026-12-21, deliberately weak — the shamans' boons are still to be reworked):
## her branch moves ONE place forward (favor_branch): werewolf and fairy queen the farm,
## harpy and dragon maid the boards, fox mage the sacrifices; the lamia none.
func apply_shaman(kind: StringName) -> void:
	if shaman != &"classic" or kind == shaman:
		return
	match kind:
		&"werewolf":
			_shift_share(&"warrior", &"firewarrior", Balance.AI_SHAMAN_SHARE_SHIFT)
			extra_foresters = 1
			favor_branch(BRANCH_FARM)
		&"harpy":
			early_vehicles = true
			extra_shops = 1
			favor_branch(BRANCH_STEAM)
		&"dragon_maid":
			favor_branch(BRANCH_STEAM)   # sawmill x 2, tanks repair twice as fast
		&"fairy_queen":
			favor_branch(BRANCH_FARM)    # animal farm x 2
		&"fox_mage":
			favor_branch(BRANCH_RITUAL)
			ritual_chambers = 2
			var goals: Array[StringName] = [&"golem", &"demon_golem"]
			for goal in spell_goals:
				if not goals.has(goal):
					goals.append(goal)
			spell_goals = goals
		&"lamia":
			early_temple = true
			_shift_share(&"preacher", &"warrior", Balance.AI_SHAMAN_SHARE_SHIFT)
			_shift_share(&"firewarrior", &"warrior", Balance.AI_SHAMAN_SHARE_SHIFT)
		_:
			return
	shaman = kind


## Moves `amount` of the army mix from `from` to `to`; `from` keeps at least
## AI_SHAMAN_SHARE_MIN (every kind still gets trained).
func _shift_share(to: StringName, from: StringName, amount: float) -> void:
	var have: float = _share(from)
	var moved: float = clampf(have - Balance.AI_SHAMAN_SHARE_MIN, 0.0, amount)
	_set_share(from, have - moved)
	_set_share(to, _share(to) + moved)


func _share(kind: StringName) -> float:
	match kind:
		&"warrior":
			return share_warrior
		&"firewarrior":
			return share_firewarrior
	return share_preacher


func _set_share(kind: StringName, value: float) -> void:
	match kind:
		&"warrior":
			share_warrior = value
		&"firewarrior":
			share_firewarrior = value
		_:
			share_preacher = value


## Ritual chambers wanted at this population: AI_GOLEM_KEY_CHAMBERS for every AI since 2026-12-20
## (the golem spells only charge while a finished chamber stands, Tribe.SPELL_PREREQUISITES); the
## fox mage's two (the second from AI_RITUAL_SECOND_POP); a second one when the ritual branch leads
## and the tribe has AI_TECH_LEAD_EXTRA_POP followers.
func ritual_target(population: int) -> int:
	var n: int = Balance.AI_GOLEM_KEY_CHAMBERS
	if ritual_chambers > 0:
		n = maxi(n, mini(ritual_chambers, 1 if population < Balance.AI_RITUAL_SECOND_POP else 2))
	if lead_branch() == BRANCH_RITUAL and population >= Balance.AI_TECH_LEAD_EXTRA_POP:
		n = maxi(n, 2)
	return n


# --- Tech branches (user spec 2026-12-21) -------------------------------------------

## Moves `branch` one place forward in tech_order (nothing if it leads already).
func favor_branch(branch: StringName) -> void:
	var at: int = tech_order.find(branch)
	if at <= 0:
		return
	tech_order[at] = tech_order[at - 1]
	tech_order[at - 1] = branch


## The branch this AI takes first.
func lead_branch() -> StringName:
	return tech_order[0] if not tech_order.is_empty() else &""


## Has `branch` started at this population (its place in tech_order -> AI_TECH_BRANCH_POPS)?
func branch_active(branch: StringName, population: int) -> bool:
	var at: int = tech_order.find(branch)
	if at < 0:
		return false
	var pops: Array[int] = Balance.AI_TECH_BRANCH_POPS
	return population >= pops[mini(at, pops.size() - 1)]


## The tech buildings wanted at this population, in tech_order: [[kind, target], ...] for
## AIState.next_building_kind (the ritual branch builds nothing here: ritual_target).
func tech_rungs(population: int) -> Array:
	var out: Array = []
	for branch in tech_order:
		if not branch_active(branch, population):
			continue
		var extra: int = 1 if branch == lead_branch() \
			and population >= Balance.AI_TECH_LEAD_EXTRA_POP else 0
		match branch:
			BRANCH_STEAM:
				out.append([&"sawmill", Balance.AI_TARGET_SAWMILLS + extra])
				out.append([&"steam_factory", Balance.AI_TARGET_STEAM_FACTORIES + extra])
			BRANCH_FARM:
				out.append([&"animal_farm", Balance.AI_TARGET_ANIMAL_FARMS + extra])
				# Locked until a farm stands (Tribe.BUILDING_PREREQUISITES), then one grove;
				# more only when it falls behind (AIState.groves_lag, missing_camp_kind).
				out.append([&"nature_grove", Balance.AI_TARGET_NATURE_GROVES])
	return out


## Does this AI send braves into its ritual chambers? The fox mage always, every other one
## once its ritual branch has started.
func sacrifices(population: int) -> bool:
	return ritual_chambers > 0 or branch_active(BRANCH_RITUAL, population)


## A planned late-game summon. The fox mage favours the ordinary golem
## (overdrive), the defender can support an angel, the aggressor a demon.
func ritual_golem(population: int) -> StringName:
	if population < Balance.AI_GOLEM_RAISE_MIN_POP or not sacrifices(population):
		return &""
	if shaman == &"fox_mage" or kind == Kind.ECONOMIC:
		return &"golem"
	return &"angel_golem" if kind == Kind.DEFENSIVE else &"demon_golem"


## The spell goals for the charging plan: the angel golem only while the AI sacrifices (she grows
## and lives on sacrifices alone) and has fewer than AI_ANGEL_MAX of her.
func goals_for(population: int, angels: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for goal in spell_goals:
		if goal == &"angel_golem" and (angels >= Balance.AI_ANGEL_MAX or not sacrifices(population)):
			continue
		out.append(goal)
	return out


func id() -> StringName:
	return IDS[int(kind)]


func display_name() -> String:
	match kind:
		Kind.ECONOMIC:
			return "Ökonom"
		Kind.DEFENSIVE:
			return "Verteidiger"
	return "Aggressiv"


## First attack wave for the arena.
func first_wave_for(cramped: bool) -> int:
	return first_wave_cramped if cramped else first_wave


## Watchtower target for the current village size.
func tower_target(usable_huts: int, cramped: bool) -> int:
	var n: int = towers_base
	if huts_per_tower > 0:
		n += usable_huts / huts_per_tower
	n = mini(n, towers_max)
	return n + (1 if cramped else 0)


## Standing army wanted at home for this population (0 = no home guard).
func guard_size(population: int) -> int:
	if guard_base <= 0 and guard_per_pop <= 0.0:
		return 0
	return guard_base + int(float(population) * guard_per_pop)


## Braves kept out of training: the floor plus this personality's share.
func min_economy_braves(population: int) -> int:
	return maxi(Balance.AI_MIN_ECONOMY_BRAVES, int(float(population) * economy_brave_share))
