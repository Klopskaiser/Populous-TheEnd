extends TestBase

## Vehicle scenarios (user spec 2026-12-12): one sandbox per ground vehicle kind.
## The setup itself runs in Main (checked by a headless start with
## `-- vehicles=<kind>`); here the match configuration.


func test_one_scenario_per_ground_vehicle() -> void:
	check(MatchConfig.VEHICLE_KINDS.size() == 3, "catapult, fire ram and bolt thrower — no airship")
	for kind in MatchConfig.VEHICLE_KINDS:
		var config: MatchConfig = MatchConfig.vehicle_battle(kind)
		check(config.mode == MatchConfig.Mode.VEHICLE_BATTLE, "%s: vehicle scenario mode" % kind)
		check(config.vehicle_kind == kind, "%s: keeps its vehicle kind" % kind)
		check(config.tribe_count() == 2, "%s: player against one enemy army" % kind)
		check(not config.has_shaman(0) and not config.has_shaman(1), "%s: no shamans" % kind)
		check(not config.can_save(), "%s: a sandbox, not saveable like the debug battle" % kind)
	check(MatchConfig.vehicle_battle(&"airship").vehicle_kind == MatchConfig.VEHICLE_CATAPULT,
		"an unknown kind falls back to the catapult")


func test_labels() -> void:
	check(MatchConfig.vehicle_label(MatchConfig.VEHICLE_CATAPULT) == "Katapult", "catapult label")
	check(MatchConfig.vehicle_label(MatchConfig.VEHICLE_FIRE_RAM) == "Feuerramme", "fire ram label")
	check(MatchConfig.vehicle_label(MatchConfig.VEHICLE_FLAK) == "Bolzenwerfer", "bolt thrower label")
	check(MatchConfig.vehicle_battle(MatchConfig.VEHICLE_FLAK).mode_label()
		== "Fahrzeugszenario (Bolzenwerfer)", "mode label names the vehicle")


func test_scenario_values() -> void:
	check(Balance.VEHICLE_SCENARIO_ARMY == 100, "own army of 100")
	check(Balance.VEHICLE_SCENARIO_ENEMIES == 200, "200 enemies")
	check(Balance.VEHICLE_SCENARIO_VEHICLES == 5, "five vehicles")
