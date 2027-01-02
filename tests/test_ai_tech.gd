extends TestBase

## KI-Ausbaulinien (Nutzervorgabe 2026-12-21): Dampf (Saegewerk + Dampfmaschinenhalle), Farm (Tierzucht)
## und Ritual (Opfern, Engelsgolemin) in der Reihenfolge der Persoenlichkeit, jede ab ihrer Bevoelkerung
## (Balance.AI_TECH_BRANCH_POPS), die Hauptlinie ab AI_TECH_LEAD_EXTRA_POP doppelt. Die Schamanin schiebt
## ihre Linie schwach (einen Platz) nach vorn. Die Engelsgolemin beschwoert und bespart die KI nur, solange
## sie opfert, und hoechstens AI_ANGEL_MAX zugleich.

const STEAM: StringName = AIPersonality.BRANCH_STEAM
const FARM: StringName = AIPersonality.BRANCH_FARM
const RITUAL: StringName = AIPersonality.BRANCH_RITUAL


func _p1() -> int:
	return Balance.AI_TECH_BRANCH_POPS[0]


func _p2() -> int:
	return Balance.AI_TECH_BRANCH_POPS[1]


func _p3() -> int:
	return Balance.AI_TECH_BRANCH_POPS[2]


func test_each_personality_has_its_order() -> void:
	check(AIPersonality.aggressive().tech_order == [STEAM, RITUAL, FARM], "aggressive: tanks, sacrifices, farm")
	check(AIPersonality.economic().tech_order == [FARM, RITUAL, STEAM], "economist: farm, sacrifices, tanks")
	check(AIPersonality.defensive().tech_order == [STEAM, FARM, RITUAL], "defender: boards, farm, sacrifices")


func test_branches_start_one_after_the_other() -> void:
	var p: AIPersonality = AIPersonality.economic()
	check(p.tech_rungs(_p1() - 1).is_empty(), "nothing below the first branch's population")
	check(p.tech_rungs(_p1()) == [[&"animal_farm", 1], [&"nature_grove", 1]], "the farm first, then its grove")
	check(p.tech_rungs(_p2()) == [[&"animal_farm", 1], [&"nature_grove", 1]],
		"the ritual branch builds nothing (chambers apart)")
	check(p.tech_rungs(_p3()) == [[&"animal_farm", 1], [&"nature_grove", 1], [&"sawmill", 1],
		[&"steam_factory", 1]],
		"in the endgame all three")
	check(p.tech_rungs(Balance.AI_TECH_LEAD_EXTRA_POP)[0] == [&"animal_farm", 2], "the lead doubles late")
	var a: AIPersonality = AIPersonality.aggressive()
	check(a.tech_rungs(_p1()) == [[&"sawmill", 1], [&"steam_factory", 1]], "aggressive: the boards first")
	var late: Array = a.tech_rungs(Balance.AI_TECH_LEAD_EXTRA_POP)
	check(late == [[&"sawmill", 2], [&"steam_factory", 2], [&"animal_farm", 1], [&"nature_grove", 1]],
		"aggressive late: two sawmills and factories, one farm and grove (%s)" % str(late))
	check(p.tech_rungs(Balance.AI_TECH_LEAD_EXTRA_POP)[1] == [&"nature_grove", 1],
		"the lead doubles the farm, never the grove")


func test_sacrifices_follow_the_ritual_branch() -> void:
	var a: AIPersonality = AIPersonality.aggressive()
	check(not a.sacrifices(_p2() - 1) and a.sacrifices(_p2()), "aggressive: second branch")
	var d: AIPersonality = AIPersonality.defensive()
	check(not d.sacrifices(_p2()) and d.sacrifices(_p3()), "defender: last branch")
	var f: AIPersonality = AIPersonality.defensive()
	f.apply_shaman(ShamanKind.FOX_MAGE)
	check(f.sacrifices(0), "the fox mage sacrifices from her first chamber on")
	check(a.ritual_target(1000) == Balance.AI_GOLEM_KEY_CHAMBERS, "aggressive: only the golem key")
	var e: AIPersonality = AIPersonality.economic()
	e.apply_shaman(ShamanKind.FOX_MAGE)
	check(e.lead_branch() == RITUAL, "economist with the fox mage: the ritual leads")
	check(e.ritual_target(Balance.AI_TECH_LEAD_EXTRA_POP) == 2, "ritual lead: a second chamber late")
	check(a.ritual_golem(_p2() - 1) == &"" and a.ritual_golem(_p2()) == &"demon_golem",
		"an aggressor waits for the ritual branch to raise a demon")
	check(d.ritual_golem(_p3()) == &"angel_golem", "a defender sustains an angel")
	check(f.ritual_golem(Balance.AI_GOLEM_RAISE_MIN_POP - 1) == &"" \
		and f.ritual_golem(Balance.AI_GOLEM_RAISE_MIN_POP) == &"golem",
		"even a fox mage needs an established village, then prefers a normal golem")
	check(AIPersonality.economic().ritual_golem(_p3()) == &"golem", "economists raise normal golems")


func test_the_shaman_moves_her_branch_one_place() -> void:
	var cases: Dictionary = {
		ShamanKind.WEREWOLF: FARM, ShamanKind.FAIRY_QUEEN: FARM, ShamanKind.HARPY: STEAM,
		ShamanKind.DRAGON_MAID: STEAM, ShamanKind.FOX_MAGE: RITUAL,
	}
	for kind in cases:
		for id in AIPersonality.IDS:
			var plain: AIPersonality = AIPersonality.from_id(id)
			var p: AIPersonality = AIPersonality.from_id(id)
			p.apply_shaman(kind)
			var was: int = plain.tech_order.find(cases[kind])
			check(p.tech_order.find(cases[kind]) == maxi(was - 1, 0),
				"%s / %s: %s one place forward (%s)" % [id, kind, cases[kind], str(p.tech_order)])
			check(p.tech_order.size() == 3 and p.tech_order.has(STEAM) and p.tech_order.has(FARM)
				and p.tech_order.has(RITUAL), "%s / %s: all three stay" % [id, kind])
	for id in AIPersonality.IDS:
		var l: AIPersonality = AIPersonality.from_id(id)
		l.apply_shaman(ShamanKind.LAMIA)
		check(l.tech_order == AIPersonality.from_id(id).tech_order, "%s: the lamia changes no branch" % id)
	var dm: AIPersonality = AIPersonality.aggressive()
	dm.apply_shaman(ShamanKind.DRAGON_MAID)
	check(dm.shaman == ShamanKind.DRAGON_MAID, "the dragon maid's layer counts as applied")


func test_ladder_takes_the_rungs_in_order() -> void:
	var c: Dictionary = {"hut": 12, "warrior_camp": 1, "wood_depot": 1, "firewarrior_camp": 1,
		"temple": 1, "braves": 60, "population": 120, "housing_capacity": 400,
		"workshop": 1, "airship_wharf": 1, "training_hall": 1, "training_hall_ready": 1,
		"sawmill_unlocked": true, "steam_factory_unlocked": true, "animal_farm_unlocked": true,
		"tech_rungs": [[&"animal_farm", 1], [&"sawmill", 1], [&"steam_factory", 1]]}
	check(AIState.tech_rung(c) == &"animal_farm", "the first rung first")
	c["animal_farm"] = 1
	check(AIState.tech_rung(c) == &"sawmill", "then the next")
	c["sawmill"] = 1
	check(AIState.tech_rung(c) == &"", "no factory without the boards in store")
	c["boards_stored"] = Balance.STEAM_FACTORY_BOARD_COST
	check(AIState.tech_rung(c) == &"steam_factory", "with them it comes")
	c["animal_farm"] = 0
	c["animal_farm_unlocked"] = false
	check(AIState.tech_rung(c) == &"steam_factory", "a locked rung falls through")
	var old: Dictionary = c.duplicate()
	old.erase("tech_rungs")
	old["animal_farm_unlocked"] = true
	check(AIState.tech_rung(old) == &"steam_factory" or AIState.tech_rung(old) == &"animal_farm",
		"without tech_rungs the old fixed rungs")
	old["population"] = Balance.AI_FIRST_SHOPS_POP - 1
	check(AIState.tech_rung(old) == &"", "and those only from AI_FIRST_SHOPS_POP")


func test_angel_goal_only_while_sacrificing() -> void:
	var a: AIPersonality = AIPersonality.aggressive()
	check(a.spell_goals.has(&"angel_golem"), "every personality knows her")
	check(not a.goals_for(_p2() - 1, 0).has(&"angel_golem"), "not before the AI sacrifices")
	check(a.goals_for(_p2(), 0).has(&"angel_golem"), "once it does, she is a goal")
	check(not a.goals_for(_p2(), Balance.AI_ANGEL_MAX).has(&"angel_golem"), "not while one lives")
	check(a.goals_for(_p2(), 0).size() == a.spell_goals.size(), "nothing else dropped")
	for id in AIPersonality.IDS:
		check(AIPersonality.from_id(id).spell_goals.has(&"angel_golem"), "%s: angel among the goals" % id)


func test_angel_summon_rules() -> void:
	check(AIGolems.summon_order(false)[0] == &"angel_golem", "out in the field she comes first")
	check(AIGolems.summon_order(true)[0] == &"genesis_golem" and AIGolems.summon_order(true).has(&"angel_golem"),
		"at home the Genesis golem first, she second")
	check(AIGolems.summon_health(&"angel_golem") == Balance.ANGEL_GOLEM_HP, "1200 health")
	check(AIGolems.may_summon_angel(0, true), "sacrificing, none alive: yes")
	check(not AIGolems.may_summon_angel(0, false), "no sacrifices: no")
	check(not AIGolems.may_summon_angel(Balance.AI_ANGEL_MAX, true), "one alive: no second")


func test_an_angel_keeps_the_chamber_running_while_gathering() -> void:
	var spare: int = Balance.AI_MIN_ECONOMY_BRAVES + 6
	check(AIState.ritual_batch(spare, Balance.AI_MIN_ECONOMY_BRAVES, false, true, false, 4) == 0,
		"gathering a wave without full housing: no sacrifice")
	check(AIState.ritual_batch(spare, Balance.AI_MIN_ECONOMY_BRAVES, false, true, false, 4, true)
		== Balance.AI_RITUAL_BATCH, "with an angel golem alive: the chamber runs")
	check(AIState.ritual_batch(spare, Balance.AI_MIN_ECONOMY_BRAVES, false, true, true, 4, true) == 0,
		"but never under a serious threat")


func test_the_sawmill_saws_for_a_pending_steam_factory() -> void:
	check(Balance.STEAM_FACTORY_BOARD_COST > Balance.AI_SAWMILL_BOARD_RESERVE,
		"premise: the hall costs more boards than the mill keeps without demand")
	var p: AIPersonality = AIPersonality.aggressive()
	var rungs: Array = p.tech_rungs(150)
	check(AIState.steam_factory_waits_for_boards(rungs, 0, true), "hall wanted, none planned: keep sawing")
	check(not AIState.steam_factory_waits_for_boards(rungs, 1, true), "hall planned: no extra demand")
	check(not AIState.steam_factory_waits_for_boards(rungs, 0, false), "hall locked: no demand")
	check(not AIState.steam_factory_waits_for_boards(p.tech_rungs(50), 0, true), "steam branch not started: no demand")


func test_no_pressure_hut_once_housing_covers_the_hard_cap() -> void:
	var c: Dictionary = {"hut": 30, "warrior_camp": 1, "wood_depot": 1, "firewarrior_camp": 1,
		"temple": 1, "braves": 300, "population": 890, "housing_capacity": 900,
		"workshop": 1, "airship_wharf": 1, "training_hall": 1, "training_hall_ready": 1,
		"sawmill": 1, "sawmill_unlocked": true, "steam_factory_unlocked": true,
		"animal_farm": 1, "animal_farm_unlocked": true, "ritual_chamber": 1, "ritual_target": 1,
		"boards_stored": Balance.STEAM_FACTORY_BOARD_COST,
		"tech_rungs": [[&"sawmill", 1], [&"steam_factory", 1], [&"animal_farm", 1]]}
	check(AIState.next_building_kind(c) == &"hut", "below the hard cap the housing pressure builds huts")
	c["housing_capacity"] = Balance.TRIBE_MAX_UNITS + 10
	c["population"] = Balance.TRIBE_MAX_UNITS - 5
	check(AIState.next_building_kind(c) != &"hut", "covering the hard cap: no more pressure huts")
	check(AIState.next_building_kind(c) == &"steam_factory", "so the ladder reaches the steam factory")


# --- Naturhain und Hirschkrieger (Nutzervorgabe 2026-12-29) ---------------------------

func test_the_grove_follows_a_finished_farm() -> void:
	check(Tribe.BUILDING_PREREQUISITES[&"nature_grove"] == [&"animal_farm"], "premise: grove after farm")
	var c: Dictionary = {"population": 120, "animal_farm_unlocked": true, "nature_grove_unlocked": false,
		"tech_rungs": AIPersonality.economic().tech_rungs(_p1())}
	check(AIState.tech_rung(c) == &"animal_farm", "the farm first")
	c["animal_farm"] = 1
	check(AIState.tech_rung(c) == &"", "farm still a site: the grove stays locked, nothing blocks")
	c["nature_grove_unlocked"] = true
	check(AIState.tech_rung(c) == &"nature_grove", "farm finished: the grove")
	c["nature_grove"] = Balance.AI_TARGET_NATURE_GROVES
	check(AIState.tech_rung(c) == &"", "one grove is enough")
	c.erase("tech_rungs")
	c.erase("nature_grove")
	check(AIState.tech_rung(c) == &"nature_grove", "the fixed rungs know it too")


func test_stag_warriors_take_part_of_the_warrior_share() -> void:
	for n in range(6):
		check(AIState.warrior_share_kinds(n, 0, false) == [&"warrior"], "no grove: warriors only")
	var warriors: int = 0
	var stags: int = 0
	for i in range(40):
		if AIState.warrior_share_kinds(warriors, stags, true)[0] == &"stag_warrior":
			stags += 1
		else:
			warriors += 1
	check(absi(stags - roundi(40.0 * Balance.AI_STAG_WARRIOR_SHARE)) <= 1,
		"grove: AI_STAG_WARRIOR_SHARE of the warriors' places (%d of 40)" % stags)
	check(AIState.warrior_share_kinds(4, 0, true) == [&"stag_warrior", &"warrior"],
		"grove full: a warrior steps in")
	check(AIState.warrior_share_kinds(0, 4, true) == [&"warrior"], "enough of them: warriors")
	check(AIState.unit_spell_value(&"stag_warrior") > AIState.unit_spell_value(&"warrior"),
		"an enemy one is worth more mana than a warrior")


## Nutzervorgabe 2026-12-29: "mehr als einmal bauen, falls noetig".
func test_another_grove_only_when_the_stag_warriors_fall_behind() -> void:
	var lag: int = Balance.AI_GROVE_LAG
	check(not AIState.groves_lag(100, 0, 0), "no grove yet: the farm branch's business")
	check(not AIState.groves_lag(2 * lag, lag, 1), "a few short of their share: one grove copes")
	check(AIState.groves_lag(8 * lag, lag, 1), "far behind: one grove is not enough")
	check(not AIState.groves_lag(4 * lag, lag, 2), "a second one gets its own minute of slack")
	var c: Dictionary = {"warrior_camp": 1, "firewarrior_camp": 1, "temple": 1, "nature_grove": 1,
		"nature_grove_unlocked": true, "brave_stream": 0.0}
	check(AIState.missing_camp_kind(c) == &"", "no backlog: one grove is enough")
	c["camp_backlog"] = {&"nature_grove": true}
	check(AIState.missing_camp_kind(c) == &"nature_grove", "backlog: another grove")
	c["camp_backlog"] = {}
	check(AIState._may_add_shop(c, 1), "all camps stand: a second shop may come")
	c["plot_short"] = true
	check(not AIState._may_add_shop(c, 1), "a building waits for a plot: no extra shop takes the ground")
	check(AIState._may_add_shop(c, 0), "the first shop of a kind always may")
	c.erase("plot_short")
	c["camp_backlog"] = {&"nature_grove": true, &"temple": true}
	check(AIState.missing_camp_kind(c) == &"temple", "a camp that is short goes first")
	c["camp_backlog"] = {&"nature_grove": true}
	c["nature_grove_unlocked"] = false
	check(AIState.missing_camp_kind(c) == &"", "no farm any more: locked")
	c["nature_grove_unlocked"] = true
	c["nature_grove"] = Balance.AI_MAX_NATURE_GROVES
	check(AIState.missing_camp_kind(c) == &"", "capped at AI_MAX_NATURE_GROVES")


func test_grove_braves_come_in_pairs() -> void:
	check(AIState.grove_braves_needed(0) == 2 and AIState.grove_braves_needed(4) == 2, "even: a pair")
	check(AIState.grove_braves_needed(1) == 1 and AIState.grove_braves_needed(5) == 1, "odd: the partner")
