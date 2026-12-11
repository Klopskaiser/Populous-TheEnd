extends TestBase

## Vier Schamaninnen zur Wahl (Phase 10n, Nutzervorgabe 2026-12-11), Schritt 1 und 2:
## Datenebene und Menue. Jeder Stamm traegt seine Schamanin (Tribe.shaman_kind), das
## Skirmish-Menue waehlt sie je Stamm (auch zufaellig), Spielstand und Partie-Konfiguration
## behalten sie. Die Boni selbst folgen in den Schritten 3-5.


func test_ids_and_names() -> void:
	check(ShamanKind.SELECTABLE == [ShamanKind.WEREWOLF, ShamanKind.HARPY, ShamanKind.FOX_MAGE,
		ShamanKind.LAMIA], "the menu offers werewolf, harpy, fox mage and lamia")
	check(not ShamanKind.is_selectable(ShamanKind.CLASSIC)
		and not ShamanKind.is_selectable(ShamanKind.RANDOM), "classic and random are no shamans to pick")
	check(ShamanKind.display_name(ShamanKind.WEREWOLF) == "Werwölfin"
		and ShamanKind.display_name(ShamanKind.HARPY) == "Harpie"
		and ShamanKind.display_name(ShamanKind.FOX_MAGE) == "Fuchsmagierin"
		and ShamanKind.display_name(ShamanKind.LAMIA) == "Lamia", "German names")
	for id in ShamanKind.SELECTABLE:
		check(ShamanKind.description(id) != ShamanKind.description(ShamanKind.CLASSIC),
			"%s explains her boons" % id)


func test_a_tribe_starts_with_the_classic_shaman() -> void:
	check(Tribe.new(0).shaman_kind == ShamanKind.CLASSIC,
		"without a choice (every mode but skirmish) the shaman has no boons")


func test_random_choices_resolve_to_different_shamans() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var ids: Array[StringName] = ShamanKind.resolve_ids(
		[ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM] as Array[StringName], rng)
	check(ids.size() == 4 and ids.has(ShamanKind.WEREWOLF) and ids.has(ShamanKind.HARPY)
		and ids.has(ShamanKind.FOX_MAGE) and ids.has(ShamanKind.LAMIA),
		"four random slots = one of each (%s)" % [ids])
	var three: Array[StringName] = ShamanKind.resolve_ids(
		[ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM] as Array[StringName], rng)
	check(three.size() == 3 and three[0] != three[1] and three[0] != three[2] and three[1] != three[2],
		"three random AIs get three different shamans (%s)" % [three])
	var fixed: Array[StringName] = ShamanKind.resolve_ids(
		[ShamanKind.HARPY, ShamanKind.RANDOM, &"nonsense"] as Array[StringName], rng)
	check(fixed[0] == ShamanKind.HARPY, "a fixed choice stays")
	check(fixed[1] != ShamanKind.HARPY and fixed[2] != ShamanKind.HARPY and fixed[1] != fixed[2]
		and ShamanKind.is_selectable(fixed[1]) and ShamanKind.is_selectable(fixed[2]),
		"random and unknown draw the others (%s)" % [fixed])
	var five: Array[StringName] = ShamanKind.resolve_ids(
		[ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM,
		ShamanKind.RANDOM] as Array[StringName], rng)
	var all_valid: bool = true
	for id in five:
		all_valid = all_valid and ShamanKind.is_selectable(id)
	check(five.size() == 5 and all_valid, "more slots than shamans: the pool refills")


func test_match_config_keeps_the_choices() -> void:
	var config: MatchConfig = MatchConfig.skirmish(2, "seenland", [] as Array[StringName],
		[ShamanKind.WEREWOLF, ShamanKind.RANDOM, ShamanKind.FOX_MAGE] as Array[StringName])
	check(config.shaman_choice(0) == ShamanKind.WEREWOLF and config.shaman_choice(1) == ShamanKind.RANDOM
		and config.shaman_choice(2) == ShamanKind.FOX_MAGE, "one choice per tribe, the player first")
	check(config.shaman_choice(3) == ShamanKind.RANDOM and config.shaman_choice(-1) == ShamanKind.RANDOM,
		"missing entries are random")
	var back: MatchConfig = MatchConfig.from_dict(config.to_dict())
	check(back.shaman_choices == config.shaman_choices, "the choices survive the save game")
	var old: Dictionary = config.to_dict()
	old.erase("shaman_choices")
	check(MatchConfig.from_dict(old).shaman_choices.is_empty(), "a save from before 10n has none")


func test_the_tribe_snapshot_keeps_its_shaman() -> void:
	var t: Tribe = Tribe.new(1)
	t.shaman_kind = ShamanKind.HARPY
	var d: Dictionary = GameSnapshot._capture_tribe(t)
	var back: Tribe = Tribe.new(1)
	GameSnapshot._restore_tribe(back, d)
	check(back.shaman_kind == ShamanKind.HARPY, "the harpy survives the save game")
	d.erase("shaman_kind")
	var old: Tribe = Tribe.new(1)
	GameSnapshot._restore_tribe(old, d)
	check(old.shaman_kind == ShamanKind.CLASSIC, "a save from before 10n loads the classic shaman")


func test_menu_entries_map_to_shamans() -> void:
	check(MainMenu.shaman_choice_for_index(0) == ShamanKind.RANDOM, "entry 0 is random")
	for i in range(ShamanKind.SELECTABLE.size()):
		check(MainMenu.shaman_choice_for_index(i + 1) == ShamanKind.SELECTABLE[i],
			"entry %d is %s" % [i + 1, ShamanKind.SELECTABLE[i]])
	check(MainMenu.shaman_choice_for_index(99) == ShamanKind.RANDOM, "out of range falls back to random")


func test_end_screen_names_the_shaman() -> void:
	var a: Tribe = Tribe.new(0, Unit.TRIBE_COLORS[0])
	var b: Tribe = Tribe.new(1, Unit.TRIBE_COLORS[1])
	a.shaman_kind = ShamanKind.WEREWOLF
	b.ai_personality_name = "Ökonom"
	b.shaman_kind = ShamanKind.FOX_MAGE
	var rows: Array[Dictionary] = TribeStats.rows([a, b] as Array[Tribe], 0)
	check(rows[0]["name"] == "Blau (du, Werwölfin)" and rows[1]["name"] == "Rot (Ökonom, Fuchsmagierin)",
		"player and AI with their shamans (%s / %s)" % [rows[0]["name"], rows[1]["name"]])


# --- Aussehen der Schamaninnen (Werwoelfin-Sheets eingebaut 2026-12-11) ------------

func test_each_shaman_has_her_own_look() -> void:
	check(Shaman.look_for(ShamanKind.CLASSIC) == &"shaman", "the classic shaman keeps her sprites")
	check(Shaman.look_for(ShamanKind.WEREWOLF) == &"shaman_werewolf"
		and Shaman.look_for(ShamanKind.HARPY) == &"shaman_harpy"
		and Shaman.look_for(ShamanKind.FOX_MAGE) == &"shaman_fox_mage"
		and Shaman.look_for(ShamanKind.LAMIA) == &"shaman_lamia", "one look per shaman")
	for kind in ShamanKind.SELECTABLE:
		check(UnitRenderer.KINDS.has(Shaman.look_for(kind)), "%s is in the unit atlas" % kind)
		check(UnitSpriteLibrary.base_kind(Shaman.look_for(kind)) == &"shaman",
			"%s falls back on the classic shaman" % kind)
	check(UnitSpriteLibrary.base_kind(&"brave") == &"brave", "an ordinary kind is its own base")
	check(UnitRenderer.KINDS.find(&"shaman") < UnitRenderer.KINDS.find(&"shaman_werewolf"),
		"the base comes before its looks")


func test_the_shaman_takes_her_look_from_her_tribe() -> void:
	var shaman: Shaman = Shaman.new()
	var t: Tribe = Tribe.new(0)
	shaman.tribe = t
	check(shaman.sprite_kind() == &"shaman", "classic tribe, classic look")
	t.shaman_kind = ShamanKind.WEREWOLF
	check(shaman.sprite_kind() == &"shaman_werewolf", "a werewolf tribe draws the werewolf")
	check(shaman.unit_kind() == &"shaman", "the kind for the game logic stays shaman")
	shaman.tribe = null
	check(shaman.sprite_kind(t) == &"shaman_werewolf",
		"registered before Tribe.add_unit: the owner passed in decides")
	shaman.free()


func test_atlas_draws_the_werewolf_and_borrows_the_rest() -> void:
	var atlas: Dictionary = UnitSpriteLibrary.build_atlas(
		[&"shaman", &"shaman_werewolf", &"shaman_harpy", &"shaman_lamia"] as Array[StringName])
	var table: Dictionary = atlas.table
	var base: Dictionary = table[&"shaman"]
	var wolf: Dictionary = table[&"shaman_werewolf"]
	check(wolf.keys().size() == base.keys().size(), "the werewolf has every animation of the shaman")
	for anim in [&"idle", &"walk", &"cast", &"punch", &"stand", &"dead"]:
		check(wolf.has(anim) and base.has(anim) and wolf[anim] != base[anim],
			"%s comes from the werewolf's own sheet" % anim)
	for anim in [&"attack", &"jump"]:
		check(wolf[anim] == base[anim], "%s (no werewolf sheet) points at the classic frames" % anim)
	var harpy: Dictionary = table[&"shaman_harpy"]
	check(harpy.keys().size() == base.keys().size(), "the harpy has every animation of the shaman")
	for anim in [&"idle", &"walk", &"cast", &"punch", &"stand", &"dead"]:
		check(harpy.has(anim) and harpy[anim] != base[anim] and harpy[anim] != wolf[anim],
			"%s comes from the harpy's own sheet" % anim)
	for anim in [&"attack", &"jump"]:
		check(harpy[anim] == base[anim], "%s (no harpy sheet) points at the classic frames" % anim)
	var lamia: Dictionary = table[&"shaman_lamia"]
	check(lamia.keys().size() == base.keys().size(), "the lamia has every animation of the shaman")
	for anim in [&"idle", &"walk", &"cast", &"punch", &"stand", &"dead"]:
		check(lamia.has(anim) and lamia[anim] != base[anim] and lamia[anim] != harpy[anim],
			"%s comes from the lamia's own sheet" % anim)
	for anim in [&"attack", &"jump"]:
		check(lamia[anim] == base[anim], "%s (no lamia sheet) points at the classic frames" % anim)
	var fox_table: Dictionary = UnitSpriteLibrary.build_atlas(
		[&"shaman", &"shaman_werewolf", &"shaman_fox_mage"] as Array[StringName]).table
	var fox: Dictionary = fox_table[&"shaman_fox_mage"]
	check(fox.keys().size() == fox_table[&"shaman"].keys().size(), "the fox mage has every animation of the shaman")
	for anim in [&"idle", &"walk", &"cast", &"punch", &"stand", &"dead"]:
		check(fox.has(anim) and fox[anim] != fox_table[&"shaman"][anim]
			and fox[anim] != fox_table[&"shaman_werewolf"][anim],
			"%s comes from the fox mage's own sheet" % anim)
	for anim in [&"attack", &"jump"]:
		check(fox[anim] == fox_table[&"shaman"][anim], "%s (no fox mage sheet) points at the classic frames" % anim)
	var portrait: Dictionary = UnitSpriteLibrary.make_portrait_frames(&"shaman_werewolf")
	check((portrait.frames as SpriteFrames).has_animation(&"idle_front")
		and (portrait.frames as SpriteFrames).has_animation(&"jump_front"),
		"the portrait has her own idle and the borrowed rest")
