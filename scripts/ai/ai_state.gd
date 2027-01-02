class_name AIState extends RefCounted

## Pure decision logic of the skirmish AI (phase 7): the state machine with
## its threshold transitions. No node/world access — next_state() maps
## (state, tribe snapshot) to the follow-up state, so it is headless-testable
## with hand-made snapshots. The AIController builds real snapshots and
## executes the per-state behaviour.

enum State { BUILD, TRAIN, ATTACK }

## Full base the AI keeps building toward (in the background, in EVERY state).
## 10f: raised from 4 because a stage-0 hut only houses 10 (was 40) — six huts are
## 60 base places. The rest of the housing comes from upgrades, which run by
## themselves (Tribe.upgrades_allowed defaults to true).
const TARGET_HUTS: int = 6
const TARGET_CAMPS: int = 3
## BUILD -> TRAIN already when the essentials stand (training starts early,
## the remaining buildings go up in parallel).
const MIN_HUTS_FOR_TRAIN: int = 2
const MIN_CAMPS_FOR_TRAIN: int = 1
const POP_FOR_TRAIN: int = 16

## TRAIN -> ATTACK at this army size (warriors + firewarriors + preachers),
## with the shaman alive. This is the FIRST wave; the controller raises its
## per-tribe target after every attack (gradually bigger waves), passed in
## via the snapshot key "army_target". Raised in 10e: the AI attacks LATER and
## invests the early game into braves instead.
const ARMY_ATTACK_SIZE: int = 12
## Wave growth per finished attack and its cap (late-game waves scale far
## beyond the old 40).
const ATTACK_WAVE_GROWTH: int = 6
const ATTACK_WAVE_MAX: int = 120
## ATTACK -> fallback when the army drops below this (decimated) or the
## shaman dies.
const ARMY_RETREAT_SIZE: int = 4

## Braves kept out of training. Floor only — the real value scales with the
## population, see min_economy_braves().
const MIN_ECONOMY_BRAVES: int = Balance.AI_MIN_ECONOMY_BRAVES


## Snapshot keys (all int unless noted): "population", "braves", "army",
## "huts" (usable), "camps" (usable training buildings), "shaman_alive" (bool).
static func make_snapshot(population: int, braves: int, army: int, huts: int,
		camps: int, shaman_alive: bool) -> Dictionary:
	return {
		"population": population, "braves": braves, "army": army,
		"huts": huts, "camps": camps, "shaman_alive": shaman_alive,
	}


## Threshold transitions incl. fallback. Construction runs in EVERY state
## (the controller builds toward the full base in the background); the state
## only gates training and attacking.
static func next_state(state: State, snap: Dictionary) -> State:
	var huts: int = snap.get("huts", 0)
	var camps: int = snap.get("camps", 0)
	var army: int = snap.get("army", 0)
	var shaman_alive: bool = snap.get("shaman_alive", false)
	match state:
		State.BUILD:
			if huts >= MIN_HUTS_FOR_TRAIN and camps >= MIN_CAMPS_FOR_TRAIN \
					and snap.get("population", 0) >= POP_FOR_TRAIN:
				return State.TRAIN
			return State.BUILD
		State.TRAIN:
			# Losing the essentials (destroyed base) sends the AI back to BUILD.
			if huts < 1 or camps < 1:
				return State.BUILD
			var target: int = int(snap.get("army_target", ARMY_ATTACK_SIZE))
			# Personality (2026-11-22): the economist and the defender only march once
			# their village stands — unless the army has grown to twice the wave anyway.
			var pop_ok: bool = int(snap.get("population", 0)) >= int(snap.get("attack_min_pop", 0)) \
				or army >= target * 2
			if army >= target and shaman_alive and pop_ok:
				return State.ATTACK
			return State.TRAIN
		State.ATTACK:
			if army < ARMY_RETREAT_SIZE or not shaman_alive:
				if huts < 1 or camps < 1:
					return State.BUILD
				return State.TRAIN
			return State.ATTACK
	return State.BUILD


## Training kinds sorted by their deficit vs. the target mix
## (Balance.AI_ARMY_SHARE_*), biggest deficit first. Pure -> testable.
##
## The tiebreak is not cosmetic: with the 10e mix of 40/30/30 firewarriors and
## preachers hit EXACT deficit ties, and Array.sort_custom is not stable in
## Godot — without a deterministic tiebreak the army mix would jitter and the
## mix test would be flaky.
## `shares` = [warrior, firewarrior, preacher] of the personality (2026-11-22);
## empty = the Balance mix.
static func training_kind_order(warriors: int, firewarriors: int, preachers: int,
		shares: Array = []) -> Array[StringName]:
	var total: float = float(warriors + firewarriors + preachers) + 1.0
	var sw: float = float(shares[0]) if shares.size() == 3 else Balance.AI_ARMY_SHARE_WARRIOR
	var sf: float = float(shares[1]) if shares.size() == 3 else Balance.AI_ARMY_SHARE_FIREWARRIOR
	var sp: float = float(shares[2]) if shares.size() == 3 else Balance.AI_ARMY_SHARE_PREACHER
	var deficits: Array = [
		[sw - float(warriors) / total, 0, &"warrior"],
		[sf - float(firewarriors) / total, 1, &"firewarrior"],
		[sp - float(preachers) / total, 2, &"preacher"],
	]
	deficits.sort_custom(func(a: Array, b: Array) -> bool:
		if is_equal_approx(float(a[0]), float(b[0])):
			return int(a[1]) < int(b[1])   # warrior -> firewarrior -> preacher
		return float(a[0]) > float(b[0]))
	var order: Array[StringName] = []
	for entry in deficits:
		order.append(entry[2])
	return order


## The single most-wanted kind (biggest deficit).
static func next_training_kind(warriors: int, firewarriors: int, preachers: int) -> StringName:
	return training_kind_order(warriors, firewarriors, preachers)[0]


## Which kinds may fill a place of the WARRIOR share, best first (user spec 2026-12-29): with a
## usable Naturhain (`grove`) the Hirschkrieger takes AI_STAG_WARRIOR_SHARE of it; is he due but
## the grove full, a warrior steps in. Without a grove always the plain warrior.
static func warrior_share_kinds(warriors: int, stag_warriors: int,
		grove: bool) -> Array[StringName]:
	if grove and float(stag_warriors) \
			< Balance.AI_STAG_WARRIOR_SHARE * float(warriors + stag_warriors + 1):
		return [&"stag_warrior", &"warrior"]
	return [&"warrior"]


## Do `groves` working Naturhaine fall behind? The Hirschkrieger then miss more than AI_GROVE_LAG
## per grove of their share, so another grove is worth its wood (user spec 2026-12-29).
static func groves_lag(warriors: int, stag_warriors: int, groves: int) -> bool:
	return groves > 0 and float(stag_warriors + Balance.AI_GROVE_LAG * groves) \
		< Balance.AI_STAG_WARRIOR_SHARE * float(warriors + stag_warriors)


## Braves to send to a Naturhain with `queued` braves in line and inside, so that they always end
## up in pairs: a full pair, or the missing partner of one who is there alone.
static func grove_braves_needed(queued: int) -> int:
	var per: int = Balance.NATURE_GROVE_BRAVES_PER_UNIT
	return per - queued % per


# --- Scaling rules (pure, phase 10e) ---------------------------------------------

## Braves kept out of training and logistics: a floor plus a share of the tribe,
## so a 300-pop tribe keeps a real workforce instead of the old fixed 8.
## 20 -> 8 | 100 -> 35 | 400 -> 140
static func min_economy_braves(population: int,
		share: float = Balance.AI_ECONOMY_BRAVE_SHARE) -> int:
	return maxi(Balance.AI_MIN_ECONOMY_BRAVES, int(float(population) * share))


## Workers ONE construction site should get (10g). Two regimes, because the two
## construction phases are bottlenecked on different things:
##  * FLATTEN is CELL work — Building.claim_flatten_cell hands out one footprint
##    cell per worker at Brave.FLATTEN_RATE each, so an 8x8 camp (64 cells) wants
##    many hands and a 1x1 wood rack does not.
##  * After foundation_done the site only needs enough hands to keep the WOOD
##    coming: Balance.BUILD_WORK_PER_WOOD 2 worker-seconds per wood (plus the
##    BUILD_FINISH_TIME no extra hand shortens), while one trip carries at most
##    CARRY_CAPACITY wood (2 since 2026-12-20).
## The result stays BELOW Building.MAX_WORKERS (10) on purpose: the remaining
## slots are left to the passive BuildingManager._recruit_workers, so the two
## systems never crowd each other out.
static func site_worker_target(footprint_cells: int, needs_flatten: bool,
		wood_missing: int) -> int:
	if needs_flatten:
		var per: int = maxi(Balance.AI_FLATTEN_CELLS_PER_WORKER, 1)
		return clampi((footprint_cells + per - 1) / per,
			Balance.AI_SITE_WORKERS_MIN, Balance.AI_SITE_WORKERS_MAX)
	return clampi(Balance.AI_SITE_WORKERS_MIN
			+ maxi(wood_missing, 0) / maxi(Balance.AI_WOOD_PER_EXTRA_BUILDER, 1),
		Balance.AI_SITE_WORKERS_MIN, Balance.AI_SITE_WORKERS_BUILD_MAX)


## Braves the AI binds to construction this tick — claimed BEFORE training, wood
## crews and workshop staffing touch the idle pool (10g). `site_demand` is the
## summed deficit over the own sites.
##
## The budget lives INSIDE the economy crew that min_economy_braves() already
## keeps out of training: construction does not eat into the army share, it only
## decides what the economy does FIRST. Without that ceiling a wall of eight
## parallel sites could freeze army production entirely.
## braves 10 / pop 12 -> 4 | 40 / 60 -> 16 | 200 / 400 -> 80
static func builder_budget(braves: int, population: int, site_demand: int,
		economy_share: float = Balance.AI_ECONOMY_BRAVE_SHARE) -> int:
	var share: int = maxi(Balance.AI_MIN_BUILDER_BRAVES,
		int(float(braves) * Balance.AI_BUILDER_BRAVE_SHARE))
	return clampi(mini(maxi(site_demand, 0), share), 0,
		min_economy_braves(population, economy_share))


## Whether an existing site counts as supplied, i.e. may stop blocking a NEW one.
## Pure so the deadlock guard is testable without a world.
##
## Clause 2 hands a wood-starved site to the wood logistics instead of the build
## crews — putting workers on a site with no reachable wood just makes them set
## wood_stalled again and quit. Clause 3 is the deadlock guard: a site that can
## NEVER be supplied must not block construction forever (the 120-s construction
## decay clears it either way).
static func site_is_supplied(workers: int, wood_stalled: bool,
		waited_ticks: int) -> bool:
	return workers >= Balance.AI_SITE_SUPPLIED_WORKERS \
		or wood_stalled \
		or waited_ticks >= Balance.AI_SITE_SUPPLY_GRACE_TICKS


## Parallel construction sites. 8 -> 1 | 20 -> 2 | 64 -> 8 (cap).
static func parallel_site_count(braves: int,
		braves_per_site: int = Balance.AI_BRAVES_PER_SITE) -> int:
	return clampi(braves / maxi(braves_per_site, 1), 1, Balance.AI_MAX_PARALLEL_SITES)


## Standing wood crews. Deliberately 0 below AI_BRAVES_PER_WOOD_CREW braves:
## the early game keeps behaving exactly as before, and the parallel-site
## increase cannot starve it.
static func wood_crew_count(braves: int) -> int:
	return clampi(braves / Balance.AI_BRAVES_PER_WOOD_CREW, 0, Balance.AI_MAX_WOOD_CREWS)


## Braves sent into training per tick. < 60 braves -> 3 (as before) | 240 -> 12.
static func train_batch(braves: int) -> int:
	return clampi(braves / Balance.AI_BRAVES_PER_TRAIN_BATCH,
		Balance.AI_TRAIN_BATCH_MIN, Balance.AI_TRAIN_BATCH_MAX)


## `extra` = foresters on top (AIPersonality.extra_foresters, the werewolf: +1, also
## above AI_MAX_FORESTERS).
static func forester_target(braves: int, extra: int = 0) -> int:
	return clampi(1 + braves / Balance.AI_BRAVES_PER_FORESTER + extra, 1,
		Balance.AI_MAX_FORESTERS + extra)


## Workers per forester; capped at Forester.WORKER_SLOTS (4).
static func forester_workers(braves: int) -> int:
	return clampi(2 + braves / Balance.AI_FORESTER_WORKER_STEP, 2, 4)


## Target count PER workshop kind (catapult shop / fire-ram shop / wharf).
## `extra` = shops on top (AIPersonality.extra_shops, the harpy: +1, also above
## AI_MAX_SHOPS_PER_KIND).
static func workshop_target(braves: int, extra: int = 0) -> int:
	return clampi(1 + braves / Balance.AI_BRAVES_PER_WORKSHOP + extra, 1,
		Balance.AI_MAX_SHOPS_PER_KIND + extra)


## Per-tribe vehicle caps by brave count. Pure: reads only Balance and the Tribe
## DEFAULT constants. The CONTROLLER clamps against the Tribe MAX_*_LIMIT values
## — those limits belong to the tribe, not to the mix.
## 0 -> 3/3/2/3 (defaults) | 200 -> 8/8/4/8 | 400 -> 13/13/7/13
static func vehicle_caps(braves: int) -> Dictionary:
	var slots: int = braves / Balance.AI_BRAVES_PER_VEHICLE_SLOT
	return {
		&"catapults": Tribe.MAX_CATAPULTS_DEFAULT + slots,
		&"fire_rams": Tribe.MAX_FIRE_RAMS_DEFAULT + slots,
		&"airships": Tribe.MAX_AIRSHIPS_DEFAULT + slots / 2,
		&"flaks": Tribe.MAX_FLAKS_DEFAULT + slots,
	}


## The complete build order as a PURE function — headless-testable without ever
## instantiating a scene; the controller maps the returned identifier onto a
## PackedScene.
##
## `counts` keys, all int and PLANNED (construction sites included): "hut",
## "hut_sites", "warrior_camp", "firewarrior_camp", "temple", "forester",
## "workshop", "fireram_workshop" (retired 2026-12-11, no longer built),
## "airship_wharf", "training_hall", "training_hall_ready" (finished halls),
## "watchtower", "wood_depot", "sawmill", "reinforced_watchtower",
## "forward_depot"; plus the situation: "braves", "population",
## "housing_capacity" (int) and "wood_thin", "grove_far" (bool).
## "forester_unlocked" (bool, default true; a finished barracks since 2026-12-20).
## Shaman layer (phase 10n, AIPersonality.apply_shaman): "early_temple",
## "early_vehicles", "ritual_unlocked" (bool), "ritual_chamber", "ritual_target",
## "watchtower_unlocked" (bool, default true; a finished temple or fire temple since 2026-12-21),
## "extra_foresters", "extra_shops" (int), "camp_speeds" (kind -> float).
## Bretter (Paket 2, 2026-12-20): "sawmill_unlocked", "reinforced_unlocked" (bool),
## "boards_stored" (int, boards in the own sawmills' stores).
## Paket 3: "steam_factory_unlocked" (bool), "steam_factory" (int);
## "animal_farm_unlocked" (bool), "animal_farm" (int);
## "nature_grove_unlocked" (bool, a finished animal farm), "nature_grove" (int).
## Tech branches (2026-12-21, AIPersonality.tech_rungs): "tech_rungs" (Array of [kind, target]
## in the personality's order); missing = the old fixed rungs (all three from AI_FIRST_SHOPS_POP).
## Returns the kind identifier, or &"" for "nothing to build".
static func next_building_kind(counts: Dictionary) -> StringName:
	var braves: int = int(counts.get("braves", 0))
	var huts: int = int(counts.get("hut", 0))
	if huts < 1:
		return &"hut"
	if int(counts.get("warrior_camp", 0)) < 1:
		return &"warrior_camp"
	# A base wood rack early (1 wood, practically free): it is what makes the
	# depot haul and the area-harvest delivery preference work at all.
	if int(counts.get("wood_depot", 0)) < 1:
		return &"wood_depot"
	# Wood around the base is thin and there is no forester AT ALL: sustainable
	# supply before expanding away. Only the FIRST forester pre-empts here — the
	# scaling ones come after housing further down, because forester_target grows
	# with the tribe and would otherwise outrank housing forever (a 200-brave
	# tribe wants four foresters and would never build another hut again).
	# Since 2026-12-20 only with a finished barracks ("forester_unlocked"); like the
	# ritual rung it does not block the ladder while the barracks is still a site.
	var forester_open: bool = bool(counts.get("forester_unlocked", true))
	if bool(counts.get("wood_thin", false)) and int(counts.get("forester", 0)) < 1 \
			and forester_open:
		return &"forester"
	# The best grove is far off: a forward rack so the crews stop walking the
	# whole way home with every load.
	# In einer ENGEN Arena kein vorgeschobenes Lager: AI_FORWARD_DEPOT_DISTANCE ist
	# 35, und bei 36 Zellen zur Nachbarbasis kann "ferner Hain" nur Feindgebiet
	# heissen — die KI wuerde ihr Lager vor die feindliche Tuer setzen (10g Teil 5).
	if bool(counts.get("grove_far", false)) \
			and int(counts.get("forward_depot", 0)) < 1 \
			and not bool(counts.get("cramped", false)):
		return &"wood_depot"
	# Housing pressure, pulled FORWARD from the end of the ladder — this is what
	# unlocks the high population at all.
	#
	# The two guards are mandatory: Hut.housing_capacity() returns 0 while the
	# hut is not usable, so construction sites do not count. Without
	# "housing_capacity > 0" the branch is TRUE from the very first tick
	# (population >= 0) and the AI would build nothing but huts and never a
	# warrior camp; without the hut-site cap it would fill every parallel site
	# with huts.
	# 10g: TWO triggers, because a pure percentage fails with the small 10f huts —
	# 80 % of 10 places is 8, i.e. the hut is nearly full before anything is even
	# planned, and the upgrade stages let capacity run ahead of the population so
	# the percentage branch often never fires at all (user report: "should have
	# built huts, wood was in reach"). The absolute headroom catches that.
	# The personality (2026-11-22, AIPersonality) moves the three thresholds: the
	# economist builds housing earlier and with more parallel hut sites.
	var housing: int = int(counts.get("housing_capacity", 0))
	var population: int = int(counts.get("population", 0))
	var pressure: int = int(float(housing) * float(counts.get("housing_pressure",
		Balance.AI_HOUSING_PRESSURE)))
	var headroom: int = housing - population
	# A growing village can otherwise keep adding huts until the unit cap
	# before ever reaching its ritual branch. Leave room for urgent housing.
	if counts.get("prepare_ritual", false) and int(counts.get("ritual_chamber", 0)) == 0 \
			and headroom >= int(counts.get("housing_headroom", Balance.AI_MIN_HOUSING_HEADROOM)):
		if counts.get("ritual_unlocked", false):
			return &"ritual_chamber"
		if counts.get("watchtower_unlocked", false) and int(counts.get("watchtower", 0)) == 0:
			return &"watchtower"
	# Housing that already covers the unit hard cap (TRIBE_MAX_UNITS) needs no pressure hut:
	# before 2026-12-21 a tribe near 1000 kept adding huts and never reached the tech rungs.
	if housing > 0 and huts < Balance.AI_MAX_HUTS and housing < Balance.TRIBE_MAX_UNITS \
			and int(counts.get("hut_sites", 0)) < int(counts.get("max_hut_sites",
				Balance.AI_MAX_HUT_SITES)) \
			and (population >= pressure or headroom < int(counts.get("housing_headroom",
				Balance.AI_MIN_HOUSING_HEADROOM))):
		return &"hut"
	# Base huts: the first TARGET_HUTS before the firewarrior camp as always; a
	# personality with more (the economist: 12) builds the rest right after it.
	var target_huts: int = int(counts.get("target_huts", TARGET_HUTS))
	if huts < mini(target_huts, TARGET_HUTS):
		return &"hut"
	if int(counts.get("firewarrior_camp", 0)) < 1:
		return &"firewarrior_camp"
	# Lamia (phase 10n): her temple trains twice as fast — right after the fire
	# temple instead of behind the rest of the huts.
	if bool(counts.get("early_temple", false)) and int(counts.get("temple", 0)) < 1:
		return &"temple"
	# The defender (2026-11-22): its first tower right after the firewarrior camp,
	# its first catapult shop right after its huts — both long before the end of
	# the ladder. (Two towers plus the shop BEFORE the huts starved its economy:
	# measured 32 followers at 300 s against 80 for the economist.)
	var early_towers: int = int(counts.get("early_towers", 0))
	var tower_open: bool = bool(counts.get("watchtower_unlocked", true))
	if early_towers > 0 and int(counts.get("watchtower", 0)) < early_towers and tower_open:
		return &"watchtower"
	if huts < target_huts:
		return &"hut"
	var early_shops: bool = bool(counts.get("early_workshops", false))
	if early_shops and int(counts.get("workshop", 0)) < 1:
		return &"workshop"
	if int(counts.get("temple", 0)) < 1:
		return &"temple"
	# Harpy (phase 10n): her shops work twice as fast — the first workshop and the
	# first wharf (hall first) right after the temple, not from AI_FIRST_SHOPS_POP.
	if bool(counts.get("early_vehicles", false)):
		if int(counts.get("workshop", 0)) < 1:
			return &"workshop"
		if int(counts.get("airship_wharf", 0)) < 1:
			var early_wharf: StringName = wharf_rung(counts)
			if early_wharf != &"":
				return early_wharf
	# Ritual chambers right after the temple: the fox mage's for sacrifices, since 2026-12-20
	# one for every AI as the key to the golem spells (Tribe.SPELL_PREREQUISITES). Unlike the wharf
	# this rung never blocks the ladder: while no watchtower is finished (since 2026-12-21; it
	# needs a temple or fire temple, Tribe.BUILDING_PREREQUISITES) the AI builds one first if it
	# may, otherwise builds on and comes back later.
	if int(counts.get("ritual_chamber", 0)) < int(counts.get("ritual_target", 0)):
		if bool(counts.get("ritual_unlocked", false)):
			return &"ritual_chamber"
		if int(counts.get("watchtower", 0)) < 1 and tower_open:
			return &"watchtower"
	# 10g: extra training camps moved from the very END of the ladder to HERE.
	# They used to sit behind up to twelve workshops, and workshop_target grows
	# with the braves while the hut count grows far more slowly — so the AI never
	# reached this branch and fielded exactly one camp of each kind forever (user
	# report). The target now comes from the BRAVE STREAM, not the hut count: a
	# camp trains ONE unit at a time, so throughput is the limit.
	# The FIRST shop of every vehicle kind once the tribe is established (2026-12-05):
	# the wharf used to be the very last rung, and a growing tribe always found another
	# hut or camp to build first — it never fielded a single airship.
	# Since 2026-12-11 two combination shops (the fire-ram workshop is retired);
	# the wharf needs a finished training hall (its technicians man it).
	if population >= Balance.AI_FIRST_SHOPS_POP:
		if int(counts.get("workshop", 0)) < 1:
			return &"workshop"
		if int(counts.get("airship_wharf", 0)) < 1:
			var first_wharf: StringName = wharf_rung(counts)
			if first_wharf != &"":
				return first_wharf
	# Tech branches (user spec 2026-12-21, AIPersonality.tech_rungs): sawmill and steam tank
	# factory, animal farm — in the personality's order, each from its branch's population.
	# None blocks the ladder: a locked one (no training hall, sawmill or forester yet) and a
	# factory without the boards in store (a site without boards would only stall) fall through.
	var tech: StringName = tech_rung(counts)
	if tech != &"":
		return tech
	var camp_kind: StringName = missing_camp_kind(counts)
	if camp_kind != &"":
		return camp_kind
	# Scaling foresters (see the first-forester note above): behind housing, so
	# they grow the wood supply without ever blocking population growth.
	if bool(counts.get("wood_thin", false)) and forester_open \
			and int(counts.get("forester", 0)) < forester_target(braves,
				int(counts.get("extra_foresters", 0))):
		return &"forester"
	# A rack for a shop that has none: 1 wood, 1x1, and it turns the shop's fetch
	# cycle into a standing feed — a rack inside the shop's ABSORB_RADIUS is counted
	# by Workshop.stock_wood() as its own stock, so the housed workers stop being
	# dispatched out at all. Deliberately BEFORE the next workshop: feeding the shops
	# that stand is worth more than adding an idle one (10g Teil 4).
	# 10h Teil 2: ein Regal an einer noch ausbaubaren Huette finanziert jede
	# Ausbaustufe mit NULL KI-Befehlen (Building._tick_upgrade_absorb zieht das Holz
	# selbst ein). Das steht VOR den Werkstatt-Zweigen — Wohnraum vor Fahrzeugen.
	if int(counts.get("huts_without_rack", 0)) > 0 \
			and int(counts.get("hut_rack", 0)) < Balance.AI_MAX_HUT_RACKS:
		return &"hut_rack"
	if int(counts.get("shops_without_rack", 0)) > 0 \
			and int(counts.get("shop_rack", 0)) < Balance.AI_MAX_SHOP_RACKS:
		return &"shop_rack"
	# Production shops scale with the tribe (7f): together with the vehicle caps
	# this is the actual fix for "the AI hardly ever fields vehicles". The FIRST
	# shop of a kind is never gated — only the second and later, so a tribe that
	# cannot keep its camps saturated still gets vehicles at all.
	var shops: int = workshop_target(braves, int(counts.get("extra_shops", 0)))
	if int(counts.get("workshop", 0)) < shops \
			and _may_add_shop(counts, int(counts.get("workshop", 0))):
		return &"workshop"
	if int(counts.get("watchtower", 0)) \
			< int(counts.get("watchtower_target", Balance.AI_TARGET_WATCHTOWERS)) and tower_open:
		return &"watchtower"
	# Board towers (Paket 2) on top of the normal ones, only with the boards for one
	# already in store — one site at a time (planned count includes the site).
	if bool(counts.get("reinforced_unlocked", false)) \
			and int(counts.get("reinforced_watchtower", 0)) < Balance.AI_TARGET_REINFORCED_WATCHTOWERS \
			and int(counts.get("boards_stored", 0)) >= Balance.REINFORCED_WATCHTOWER_BOARD_COST:
		return &"reinforced_watchtower"
	if int(counts.get("airship_wharf", 0)) < shops \
			and _may_add_shop(counts, int(counts.get("airship_wharf", 0))):
		var wharf: StringName = wharf_rung(counts)
		if wharf != &"":
			return wharf
	return &""


## The first tech building (AIPersonality.tech_rungs) that is short of its target and may be placed now,
## or &"". Without "tech_rungs" the fixed rungs from before 2026-12-21: one sawmill, one steam tank
## factory, one animal farm and (2026-12-29) one Naturhain, all from AI_FIRST_SHOPS_POP.
static func tech_rung(counts: Dictionary) -> StringName:
	var rungs: Array = counts.get("tech_rungs", []) as Array
	if not counts.has("tech_rungs"):
		if int(counts.get("population", 0)) < Balance.AI_FIRST_SHOPS_POP:
			return &""
		rungs = [[&"sawmill", Balance.AI_TARGET_SAWMILLS],
			[&"steam_factory", Balance.AI_TARGET_STEAM_FACTORIES],
			[&"animal_farm", Balance.AI_TARGET_ANIMAL_FARMS],
			[&"nature_grove", Balance.AI_TARGET_NATURE_GROVES]]
	for rung in rungs:
		var kind: StringName = rung[0]
		if int(counts.get(String(kind), 0)) >= int(rung[1]):
			continue
		if not bool(counts.get(String(kind) + "_unlocked", false)):
			continue
		if kind == &"steam_factory" \
				and int(counts.get("boards_stored", 0)) < Balance.STEAM_FACTORY_BOARD_COST:
			continue
		return kind
	return &""


## Is a steam-factory rung of `rungs` (AIPersonality.tech_rungs) still open, i.e. fewer halls
## planned than wanted and the hall unlocked? Then the AI's sawmills keep sawing past the
## reserve until the hall's boards are in store (AIController._tick_sawmills).
static func steam_factory_waits_for_boards(rungs: Array, planned: int, unlocked: bool) -> bool:
	if not unlocked:
		return false
	for rung in rungs:
		if rung[0] == &"steam_factory" and planned < int(rung[1]):
			return true
	return false


## The wharf rung (2026-12-11): a wharf may only be placed while a FINISHED
## training hall stands (Tribe.building_unlocked). No hall planned -> the hall
## first; one still under construction -> nothing on this rung yet (&"").
static func wharf_rung(counts: Dictionary) -> StringName:
	if int(counts.get("training_hall", 0)) < 1:
		return &"training_hall"
	if int(counts.get("training_hall_ready", 0)) < 1:
		return &""
	return &"airship_wharf"


## Whether another production shop of a kind that already has `have` of them may
## be planned. The first one always may; from the second on the training camps
## must have caught up with the brave stream — building vehicle shops while the
## army production lags was the user's "6 workshops, few vehicles, should have
## been huts".
## Nor while some kind is on hold for want of a plot ("plot_short", AIController._hold_kind): the
## extra shops would take the last ground and wood the missing building needs.
static func _may_add_shop(counts: Dictionary, have: int) -> bool:
	return have < 1 or (not bool(counts.get("plot_short", false))
		and missing_camp_kind(counts) == &"")


## Camp kind that is short of its stream target, or &"" when all three are met.
## Picks the kind with the biggest ABSOLUTE shortfall so a tribe that needs three
## more barracks does not build one of each first.
static func missing_camp_kind(counts: Dictionary) -> StringName:
	var targets: Dictionary = camp_targets(float(counts.get("brave_stream", 0.0)),
		counts.get("army_shares", []) as Array, counts.get("camp_speeds", {}) as Dictionary)
	# Lines full for a while (2026-11-23, "camp_backlog" from the controller): one
	# camp more of that kind rather than ever longer queues.
	var backlog: Dictionary = counts.get("camp_backlog", {}) as Dictionary
	var best: StringName = &""
	var worst: int = 0
	for kind in [&"warrior_camp", &"firewarrior_camp", &"temple"]:
		var target: int = int(targets[kind])
		if backlog.get(kind, false):
			target = maxi(target, mini(int(counts.get(kind, 0)) + 1, Balance.AI_MAX_CAMPS_PER_KIND))
		var short: int = target - int(counts.get(kind, 0))
		if short > worst:
			worst = short
			best = kind
	# One Naturhain more (user spec 2026-12-29) only on a backlog, never from the stream: the
	# first one is the farm branch's rung (tech_rung).
	if best == &"" and backlog.get(&"nature_grove", false) \
			and bool(counts.get("nature_grove_unlocked", false)) \
			and int(counts.get("nature_grove", 0)) < Balance.AI_MAX_NATURE_GROVES:
		return &"nature_grove"
	return best


## Camp count per kind from the BRAVE STREAM (braves per minute the huts deliver)
## instead of the hut count. A camp trains ONE unit at a time — barracks 3 s =
## 20/min, fire temple 4 s = 15/min, temple 5 s = 12/min — so throughput is what
## decides how many are needed. The stream is split by the army mix
## (Balance.AI_ARMY_SHARE_*), and every kind keeps at least the one camp the old
## TARGET_CAMPS guaranteed.
##
## The per-camp throughput is DERIVED from the training times, not a second set
## of constants: a balance change to WARRIOR_CAMP_TRAINING_TIME must not silently
## leave the AI planning for the old rate.
## `shares` = [warrior, firewarrior, preacher] of the personality; empty = Balance.
## `speeds` = kind -> work speed of the tribe (Tribe.building_speed, phase 10n: the
## werewolf's barracks, the lamia's temples train twice as fast, so half as many
## camps carry the same stream); a missing kind = 1.
static func camp_targets(brave_stream: float, shares: Array = [],
		speeds: Dictionary = {}) -> Dictionary:
	var ok: bool = shares.size() == 3
	return {
		&"warrior_camp": _camp_count(brave_stream,
			float(shares[0]) if ok else Balance.AI_ARMY_SHARE_WARRIOR,
			Balance.WARRIOR_CAMP_TRAINING_TIME
				/ float(speeds.get(&"warrior_camp", 1.0))),
		&"firewarrior_camp": _camp_count(brave_stream,
			float(shares[1]) if ok else Balance.AI_ARMY_SHARE_FIREWARRIOR,
			Balance.FIREWARRIOR_CAMP_TRAINING_TIME
				/ float(speeds.get(&"firewarrior_camp", 1.0))),
		&"temple": _camp_count(brave_stream,
			float(shares[2]) if ok else Balance.AI_ARMY_SHARE_PREACHER,
			Balance.TEMPLE_TRAINING_TIME / float(speeds.get(&"temple", 1.0))),
	}


static func _camp_count(brave_stream: float, share: float, training_time: float) -> int:
	if training_time <= 0.0:
		return 1
	var per_camp: float = 60.0 / training_time      # units per minute, one camp
	var wanted: float = brave_stream * share / per_camp
	return clampi(int(ceil(wanted)), 1, Balance.AI_MAX_CAMPS_PER_KIND)


## Share of the tribe's huts whose rally point is put ON a training building, so
## their fresh braves walk straight into the training queue
## (Hut._spawn_brave -> Building.rally_training_building, engine behaviour since
## phase 5d that the AI never used).
##
## MUST stay below 1.0: with every hut routed into a camp the tribe gets no free
## braves at all — no builders, no wood crews, no workshop staff — and the
## economy dies without a single error message. In BUILD the share is low; it
## rises with how far the army is below its wave target.
static func training_hut_share(state: State, army: int, army_target: int,
		share_build: float = Balance.AI_TRAINING_HUT_SHARE_BUILD,
		share_army: float = Balance.AI_TRAINING_HUT_SHARE_ARMY) -> float:
	if state == State.BUILD:
		return share_build
	var target: float = maxf(float(army_target), 1.0)
	var lag: float = clampf(1.0 - float(army) / target, 0.0, 1.0)
	return lerpf(share_build, share_army, lag)


## Braves the fox mage's AI sends into its ritual chambers this tick (phase 10n,
## AIController._tick_ritual). Only the SURPLUS over the economy crew, never under a
## serious threat, and while an attack wave is being gathered (`gathering`) only when
## the housing is full or a golem needs feeding. The huts grow the sacrificed braves back and the
## sacrifice costs the tribe next to nothing. `room` = free places in the chambers'
## queues (AI_RITUAL_QUEUE_PER_CHAMBER each, minus those already queued).
static func ritual_batch(braves: int, min_economy: int, housing_full: bool,
		gathering: bool, serious: bool, room: int, feed_golem: bool = false) -> int:
	if serious or room <= 0:
		return 0
	if gathering and not housing_full and not feed_golem:
		return 0
	var spare: int = braves - min_economy
	if spare <= 0:
		return 0
	return mini(mini(spare, room), Balance.AI_RITUAL_BATCH)


## fewest_camp_kind() was removed in 10g: missing_camp_kind() replaces it and picks
## by SHORTFALL against the stream target instead of by raw count. Keeping both
## would have left two nearly identical camp choosers side by side — exactly the
## kind of duplication that let the is_attackable() targeting bug survive.


# --- Arena-Enge: zwei Baumuster (10g Teil 5) -----------------------------------------
# Die KARTENGROESSE allein reicht nicht: Insel (144) mit 4 Staemmen ist eng (die
# naechste Nachbarbasis liegt 40,7 Zellen weg, MapGenerator._circle_anchors setzt
# die Anker auf einen Kreis mit Radius 0,2 * size), Plateau (144) mit seinen
# Eckankern dagegen nicht (80 Zellen). Maszgeblich ist der gemessene Basisabstand.
# Die Schwelle wuchs in Phase 10j mit den Kartenkanten mit (60 -> 68), damit die
# Einstufung je Karte gleich blieb.

## True while the nearest ENEMY base is so close that expanding outward means
## expanding into enemy territory.
static func is_cramped(arena_span: float) -> bool:
	return arena_span < Balance.AI_CRAMPED_ARENA


## Defence radius around the own base anchor. Relative to the arena instead of the
## old fixed 32 m: on the island the neighbouring bases sat INSIDE that radius, so
## _detect_threat fired permanently — the wood logistics never ran, _tick_attack
## never ran at all, and every idle brave was thrown at the enemy as militia. That
## is the reported "on small maps it immediately attacks with braves".
## 41 -> 14 | 58 -> 20,2 | 80 -> 28 | 92+ -> 32 (the old value)
static func defend_radius(arena_span: float) -> float:
	return clampf(arena_span * Balance.AI_DEFEND_RADIUS_FACTOR,
		Balance.AI_DEFEND_RADIUS_MIN, Balance.AI_DEFEND_RADIUS_MAX)


## Ring search radius for build plots. 40 cells on a 144er map reaches PAST the
## neighbour's base; a cramped tribe keeps its base compact (and the sweep cheaper).
static func plot_search_radius(arena_span: float) -> int:
	return Balance.AI_PLOT_SEARCH_RADIUS_CRAMPED if is_cramped(arena_span) \
		else Balance.AI_PLOT_SEARCH_RADIUS


## Settlement anchors the plot search sweeps. A cramped tribe builds one compact,
## defensible village instead of a scattered one.
static func settlement_anchor_limit(arena_span: float) -> int:
	return Balance.AI_MAX_SETTLEMENT_ANCHORS_CRAMPED if is_cramped(arena_span) \
		else Balance.AI_MAX_SETTLEMENT_ANCHORS


## Forward wood racks are OFF in a cramped arena: AI_FORWARD_DEPOT_DISTANCE is 35,
## and with the nearest enemy base 36 cells away a "far grove" can only mean enemy
## ground — the AI would put its rack on the enemy's doorstep.
static func forward_depots_allowed(arena_span: float) -> bool:
	return not is_cramped(arena_span)


## More watchtowers when contact comes immediately.
static func target_watchtowers(arena_span: float) -> int:
	return Balance.AI_TARGET_WATCHTOWERS_CRAMPED if is_cramped(arena_span) \
		else Balance.AI_TARGET_WATCHTOWERS


## First attack wave. SMALLER in a cramped arena: contact comes early, so the AI
## needs a real army early instead of standing around with braves.
static func army_attack_size(arena_span: float) -> int:
	return Balance.AI_ARMY_ATTACK_SIZE_CRAMPED if is_cramped(arena_span) \
		else ARMY_ATTACK_SIZE


## Population at which BUILD hands over to TRAIN.
static func pop_for_train(arena_span: float) -> int:
	return Balance.AI_POP_FOR_TRAIN_CRAMPED if is_cramped(arena_span) \
		else POP_FOR_TRAIN


## Militia braves the defence may throw in: at most a share of the idle pool, but
## always at least one while any brave is idle.
##
## _tick_defend used to take ALL idle braves. A brave is worth BRAVE_POWER 0.5, so
## twenty die for ten combat power — and they are the tribe's whole economy at the
## same time. Hence the share.
##
## The "at least one" floor is deliberate: a raider standing IN the village has to
## be answered even by a five-brave tribe (test_defense_militia pins that). It is
## not the reported bug — that was braves being thrown at a NEIGHBOUR'S BASE,
## which the arena-relative defend_radius and the territory test fix instead.
## A minimum-brave-count gate would have left small tribes defenceless.
static func militia_count(idle_braves: int) -> int:
	if idle_braves <= 0:
		return 0
	return clampi(int(float(idle_braves) * Balance.AI_MILITIA_MAX_SHARE),
		1, idle_braves)


## Which spells the AI keeps CHARGING (phase 10k). `spells` is a list of
## {"id": StringName, "cost": float, "full": bool}; the return value are the ids
## to switch ON — everything else gets switched off and keeps its stored charges.
##
## Necessary because 10k made the high spells cost up to 1600 mana. All active
## spells share the income evenly, so with a full bar of twelve a volcano would
## need ~900 s at 500 followers: the AI would never reach one and would dribble
## its whole income into fireballs instead.
##
## ONE rule plus a floor, and the "avoid waste" requirement falls out of it:
##
## - Candidates are the spells that are NOT full — a full spell takes no mana
##   anyway (Spell.wants_mana), so keeping it on would only shrink everyone
##   else's share.
## - Of those, cost-sorted, keep the largest group k whose most expensive member
##   still fits the time budget at the resulting share: cost <= budget * income / k.
##   Bigger k means a smaller share, so the bound tightens monotonically and the
##   maximal k is unique.
## - FLOOR: if not even the cheapest candidate fits, keep the cheapest anyway.
##
## That floor is what avoids the waste the user asked about: there is no mana
## banking (10c), income without a taker is simply LOST. So as soon as the cheap
## spells are full, the expensive ones come on however slowly they charge — which
## is also the only way the AI ever collects a volcano: during build-up, when
## everything cheap has long been full.
static func spells_to_charge(spells: Array, income: float,
		budget: float = Balance.AI_SPELL_TIME_BUDGET) -> Array[StringName]:
	var open: Array = []
	for s in spells:
		if not bool(s.get("full", false)):
			open.append(s)
	var result: Array[StringName] = []
	if open.is_empty():
		return result           # everything full: nothing left to charge
	open.sort_custom(func(a, b) -> bool:
		var ca: float = float(a.get("cost", 0.0))
		var cb: float = float(b.get("cost", 0.0))
		if ca == cb:
			return String(a.get("id", &"")) < String(b.get("id", &""))
		return ca < cb)
	var best_k: int = 0
	if income > 0.0 and budget > 0.0:
		for k in range(1, open.size() + 1):
			var dearest: float = float(open[k - 1].get("cost", 0.0))
			if dearest <= budget * income / float(k):
				best_k = k
	# Floor: charge SOMETHING, otherwise the whole income is lost.
	best_k = maxi(best_k, 1)
	for i in range(best_k):
		result.append(open[i].get("id", &"") as StringName)
	return result


## The big spell the AI is saving for (2026-11-22): the first of `goals` the tribe
## owns WITHOUT a charge; once each has one, the first that is not full; &"" when
## all are full. `spells` entries: {"id", "cost", "full", "charges"}.
static func spell_goal(spells: Array, goals: Array) -> StringName:
	var by_id: Dictionary = {}
	for s in spells:
		by_id[s.get("id", &"")] = s
	for id in goals:
		var s = by_id.get(id)
		if s != null and int(s.get("charges", 0)) <= 0 and not bool(s.get("full", false)):
			return id
	for id in goals:
		var s = by_id.get(id)
		if s != null and not bool(s.get("full", false)):
			return id
	return &""


## Which spells the AI keeps charging — with a PERSONALITY (2026-11-22). Replaces
## the pure cheapest-first rule as the controller's decision; spells_to_charge stays
## the building block (and the fallback).
##
## Why: cheapest-first kept fireball and swarm on forever because they are used all
## the time, so the expensive spells (earthquake, volcano, firestorm, supertornado,
## golems) practically never charged — the reported "only fireball and swarm".
##
## 1. The everyday stock: spells below their `reserve` count, cheapest-first within
##    the time budget (spells_to_charge on that subset).
## 2. The savings goal (spell_goal) charges ALONGSIDE, as soon as the income could
##    fill it within goal_budget — it gets an even share, so it always progresses.
## 3. Nothing left (stock full, goals full or out of reach): the old rule over all
##    spells, so no income is lost (there is no mana banking).
static func spell_charge_plan(spells: Array, income: float, reserve: Dictionary,
		goals: Array, budget: float = Balance.AI_SPELL_TIME_BUDGET,
		goal_budget: float = Balance.AI_SPELL_GOAL_TIME_BUDGET) -> Array[StringName]:
	var short: Array = []
	for s in spells:
		if bool(s.get("full", false)):
			continue
		if int(s.get("charges", 0)) < int(reserve.get(s.get("id", &""), 0)):
			short.append(s)
	var result: Array[StringName] = []
	if not short.is_empty():
		result = spells_to_charge(short, income, budget)
	var goal: StringName = spell_goal(spells, goals)
	if goal != &"" and not result.has(goal):
		var cost: float = 0.0
		for s in spells:
			if s.get("id", &"") == goal:
				cost = float(s.get("cost", 0.0))
		if result.is_empty() or cost <= income * goal_budget:
			result.append(goal)
	if result.is_empty():
		result = spells_to_charge(spells, income, budget)
	return result


# --- Is the spell worth it? (user spec 2026-12-05) -------------------------------

## Enemy value a cast of `cost` mana must hit to be worth it: cost /
## Balance.AI_SPELL_MANA_PER_VALUE points, times AI_SPELL_HOME_WORTH_FACTOR at home
## (the village is worth defending) and AI_SPELL_OVERFLOW_WORTH_FACTOR once EVERY
## spell is full (then income is being lost, there is no mana banking). Before,
## head counts alone decided — the firestorm (775) fell on five braves, earthquake
## and sink on a single hut.
static func spell_worth_needed(cost: float, all_full: bool, at_home: bool) -> float:
	var need: float = cost / Balance.AI_SPELL_MANA_PER_VALUE
	if at_home:
		need *= Balance.AI_SPELL_HOME_WORTH_FACTOR
	if all_full:
		need *= Balance.AI_SPELL_OVERFLOW_WORTH_FACTOR
	return need


## Spell value of one enemy unit by its kind; `power` = AIGolems.power_of for golems.
static func unit_spell_value(kind: StringName, power: int = 1) -> float:
	match kind:
		&"brave":
			return Balance.AI_SPELL_VALUE_BRAVE
		&"warrior", &"firewarrior":
			return Balance.AI_SPELL_VALUE_SOLDIER
		&"stag_warrior":
			return Balance.AI_SPELL_VALUE_STAG_WARRIOR
		&"preacher":
			return Balance.AI_SPELL_VALUE_PREACHER
		&"shaman":
			return Balance.AI_SPELL_VALUE_SHAMAN
		&"golem":
			return Balance.AI_SPELL_VALUE_GOLEM_POWER * float(maxi(power, 1))
		&"siege", &"fireram", &"airship", &"flak":
			return Balance.AI_SPELL_VALUE_VEHICLE
	return Balance.AI_SPELL_VALUE_BRAVE


## Spell value of one enemy building. `kind`: &"hut", &"major" (camps, temple,
## workshops, wharf), &"tower", &"minor" (forester, wood rack); `stage` = hut upgrade
## stage; a construction site counts half.
static func building_spell_value(kind: StringName, stage: int = 0, site: bool = false) -> float:
	var v: float = Balance.AI_SPELL_VALUE_MINOR_BUILDING
	match kind:
		&"hut":
			v = Balance.AI_SPELL_VALUE_HUT + Balance.AI_SPELL_VALUE_HUT_STAGE * float(maxi(stage, 0))
		&"major":
			v = Balance.AI_SPELL_VALUE_MAJOR_BUILDING
		&"tower":
			v = Balance.AI_SPELL_VALUE_TOWER
	return v * 0.5 if site else v


# --- Target tribe (user spec 2026-12-05) ------------------------------------------

## Score of attacking a tribe — lower is better. `dist` = flat distance from the own
## anchor to that tribe's nearest attackable target; `others` = OTHER AIs already
## going for it; `current` = it is the present target; `revenge` = it attacked our
## territory recently. Distance alone made both neighbours of the player gang up
## on the tribe between them and then on the player (user report).
static func target_tribe_score(dist: float, others: int, current: bool, revenge: bool) -> float:
	var score: float = dist * (1.0 + Balance.AI_TARGET_GANGUP_PENALTY * float(maxi(others, 0)))
	if current:
		score *= Balance.AI_TARGET_KEEP_FACTOR
	if revenge:
		score *= Balance.AI_TARGET_REVENGE_FACTOR
	return score
