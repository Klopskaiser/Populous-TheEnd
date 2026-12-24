extends TestBase

## Vier Schamaninnen zur Wahl (Phase 10n, Nutzervorgabe 2026-12-11), Schritt 1 und 2:
## Datenebene und Menue. Jeder Stamm traegt seine Schamanin (Tribe.shaman_kind), das
## Skirmish-Menue waehlt sie je Stamm (auch zufaellig), Spielstand und Partie-Konfiguration
## behalten sie. Die Boni selbst folgen in den Schritten 3-5.


func test_ids_and_names() -> void:
	check(ShamanKind.SELECTABLE == [ShamanKind.WEREWOLF, ShamanKind.HARPY, ShamanKind.FOX_MAGE,
		ShamanKind.LAMIA, ShamanKind.DRAGON_MAID, ShamanKind.FAIRY_QUEEN],
		"the menu offers werewolf, harpy, fox mage, lamia, dragon maid and fairy queen")
	check(ShamanKind.WITH_BOONS == ShamanKind.SELECTABLE, "all six have boons (since 2026-12-21)")
	check(not ShamanKind.is_selectable(ShamanKind.CLASSIC)
		and not ShamanKind.is_selectable(ShamanKind.RANDOM), "classic and random are no shamans to pick")
	check(ShamanKind.display_name(ShamanKind.WEREWOLF) == "Werwölfin"
		and ShamanKind.display_name(ShamanKind.HARPY) == "Harpie"
		and ShamanKind.display_name(ShamanKind.FOX_MAGE) == "Fuchsmagierin"
		and ShamanKind.display_name(ShamanKind.LAMIA) == "Lamia", "German names")
	for id in ShamanKind.SELECTABLE:
		check(ShamanKind.description(id) != ShamanKind.description(ShamanKind.CLASSIC),
			"%s explains her boons" % id)


## Drachenmaid und Feenkoenigin (angelegt 2026-12-12): seit 2026-12-19 im Skirmish-Menue
## waehlbar, seit 2026-12-21 mit Gaben (Nutzervorgabe) — der Zufall nimmt sie seitdem mit.
## Beide haben eigene Sheets (test_fairy_queen_look, test_dragon_maid_look); was fehlt, faellt
## auf die klassische zurueck.
func test_dragon_maid_and_fairy_queen_are_selectable_with_boons() -> void:
	for id in [ShamanKind.DRAGON_MAID, ShamanKind.FAIRY_QUEEN]:
		check(ShamanKind.is_known(id) and ShamanKind.is_selectable(id), "%s is offered" % id)
		check(ShamanKind.has_boons(id), "%s has boons" % id)
		check(not ShamanKind.description(id).contains("Gaben folgen"), "%s tooltip names them" % id)
		var entry: int = ShamanKind.SELECTABLE.find(id) + 1
		check(MainMenu.shaman_choice_for_index(entry) == id, "%s has menu entry %d" % [id, entry])
		check(UnitRenderer.KINDS.has(Shaman.look_for(id))
			and UnitSpriteLibrary.base_kind(Shaman.look_for(id)) == &"shaman",
			"%s has a look slot that falls back on the classic shaman" % id)
	check(ShamanKind.display_name(ShamanKind.DRAGON_MAID) == "Drachenmaid"
		and ShamanKind.display_name(ShamanKind.FAIRY_QUEEN) == "Feenkönigin", "German names")
	check(not ShamanKind.is_known(ShamanKind.CLASSIC) and not ShamanKind.is_known(ShamanKind.RANDOM),
		"classic and random are still no shamans")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var drawn_any: Dictionary = {}
	for i in range(40):
		var drawn: Array[StringName] = ShamanKind.resolve_ids(
			[ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM,
			ShamanKind.RANDOM] as Array[StringName], rng)
		for id in drawn:
			drawn_any[id] = true
	check(drawn_any.has(ShamanKind.DRAGON_MAID) and drawn_any.has(ShamanKind.FAIRY_QUEEN),
		"random draws them too (%s)" % [drawn_any.keys()])
	var named: Array[StringName] = ShamanKind.resolve_ids(
		[ShamanKind.DRAGON_MAID, ShamanKind.FAIRY_QUEEN, ShamanKind.RANDOM] as Array[StringName], rng)
	check(named[0] == ShamanKind.DRAGON_MAID and named[1] == ShamanKind.FAIRY_QUEEN
		and ShamanKind.has_boons(named[2]), "chosen they stay (%s)" % [named])
	var config: MatchConfig = MatchConfig.skirmish(1, "seenland", [] as Array[StringName],
		[ShamanKind.DRAGON_MAID, ShamanKind.FAIRY_QUEEN] as Array[StringName])
	check(MatchConfig.from_dict(config.to_dict()).shaman_choices == config.shaman_choices,
		"the match config keeps them")
	var t: Tribe = Tribe.new(1)
	t.shaman_kind = ShamanKind.FAIRY_QUEEN
	var back: Tribe = Tribe.new(1)
	GameSnapshot._restore_tribe(back, GameSnapshot._capture_tribe(t))
	check(back.shaman_kind == ShamanKind.FAIRY_QUEEN, "the save game keeps her")
	check(is_equal_approx(back.building_speed(&"animal_farm"), 2.0), "and her boons with her")


func test_a_tribe_starts_with_the_classic_shaman() -> void:
	check(Tribe.new(0).shaman_kind == ShamanKind.CLASSIC,
		"a bare tribe has no shaman kind until Main draws one (CLASSIC = no shaman)")


## User spec 2026-12-12: there is no plain shaman any more. Every tribe that has a
## shaman in its mode gets one of the six; only tribes without one keep CLASSIC.
func test_every_mode_gives_its_shamans_a_kind() -> void:
	for config: MatchConfig in [MatchConfig.skirmish(3), MatchConfig.start_mission(),
			MatchConfig.debug_battle(), MatchConfig.stress_test()]:
		for id in range(4):
			check(config.has_shaman(id), "mode %d: tribe %d has a shaman" % [config.mode, id])
	for config: MatchConfig in [MatchConfig.survival(), MatchConfig.survival_endless(),
			MatchConfig.survival_large()]:
		check(config.has_shaman(0), "survival: the player has a shaman")
		check(not config.has_shaman(1), "survival: the wave tribe has none (no lamia healing)")
	check(not MatchConfig.survival_golems().has_shaman(0), "golem survival: nobody has a shaman")
	check(MatchConfig.survival().shaman_choice(0) == ShamanKind.RANDOM,
		"nothing chosen = random")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var seen: Dictionary = {}
	for i in range(40):
		var kind: StringName = ShamanKind.draw(rng)
		check(ShamanKind.has_boons(kind), "draw gives one of the six with boons (%s)" % kind)
		seen[kind] = true
	check(seen.size() == ShamanKind.WITH_BOONS.size(), "and every one of them comes up")


## A save from before 2026-12-12 may hold the plain shaman: a tribe with a shaman or
## a circle in the save draws one of the four on loading, the others keep CLASSIC.
func test_old_save_knows_which_tribes_have_a_shaman() -> void:
	var data: Dictionary = {
		"units": [{"scene": "res://scenes/units/shaman.tscn", "tribe": 0},
			{"scene": "res://scenes/units/brave.tscn", "tribe": 1}],
		"buildings": [{"scene": "res://scenes/buildings/reincarnation_site.tscn", "tribe": 2},
			{"scene": "res://scenes/buildings/hut.tscn", "tribe": 3}],
	}
	check(GameSnapshot._saved_tribe_has_shaman(data, 0), "her unit counts")
	check(not GameSnapshot._saved_tribe_has_shaman(data, 1), "a brave alone does not")
	check(GameSnapshot._saved_tribe_has_shaman(data, 2), "a circle counts (she may be dead)")
	check(not GameSnapshot._saved_tribe_has_shaman(data, 3), "a hut alone does not")


func test_random_choices_resolve_to_different_shamans() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var ids: Array[StringName] = ShamanKind.resolve_ids(
		[ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM,
		ShamanKind.RANDOM] as Array[StringName], rng)
	var each: bool = ids.size() == ShamanKind.WITH_BOONS.size()
	for id in ShamanKind.WITH_BOONS:
		each = each and ids.has(id)
	check(each, "six random slots = one of each (%s)" % [ids])
	var three: Array[StringName] = ShamanKind.resolve_ids(
		[ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM] as Array[StringName], rng)
	check(three.size() == 3 and three[0] != three[1] and three[0] != three[2] and three[1] != three[2],
		"three random AIs get three different shamans (%s)" % [three])
	var fixed: Array[StringName] = ShamanKind.resolve_ids(
		[ShamanKind.HARPY, ShamanKind.RANDOM, &"nonsense"] as Array[StringName], rng)
	check(fixed[0] == ShamanKind.HARPY, "a fixed choice stays")
	check(fixed[1] != ShamanKind.HARPY and fixed[2] != ShamanKind.HARPY and fixed[1] != fixed[2]
		and ShamanKind.has_boons(fixed[1]) and ShamanKind.has_boons(fixed[2]),
		"random and unknown draw the others (%s)" % [fixed])
	var five: Array[StringName] = ShamanKind.resolve_ids(
		[ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM,
		ShamanKind.RANDOM, ShamanKind.RANDOM, ShamanKind.RANDOM] as Array[StringName], rng)
	var all_valid: bool = true
	for id in five:
		all_valid = all_valid and ShamanKind.has_boons(id)
	check(five.size() == 7 and all_valid, "more slots than shamans: the pool refills")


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
	check(old.shaman_kind == ShamanKind.CLASSIC,
		"a save from before 10n reads CLASSIC (GameSnapshot.apply then draws one for her tribe)")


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


## Feenkoenigin (Nutzervorgabe 2026-12-19): der Ballettgolem mit Feenfluegeln, eigene
## Sheets in assets/units/shaman_fairy_queen. Sie schwebt, ihre Idle laeuft daher ohne
## Pause als Schleife (UnitRenderer.LOOPING_IDLE_KINDS); alle anderen ruhen weiter.
func test_fairy_queen_look() -> void:
	var look: StringName = Shaman.look_for(ShamanKind.FAIRY_QUEEN)
	check(look == &"shaman_fairy_queen", "her look slot")
	var table: Dictionary = UnitSpriteLibrary.build_atlas(
		[&"shaman", &"shaman_werewolf", look] as Array[StringName]).table
	var fairy: Dictionary = table[look]
	check(fairy.keys().size() == table[&"shaman"].keys().size(),
		"the fairy queen has every animation of the shaman")
	for anim in [&"idle", &"walk", &"cast", &"punch", &"kick", &"stand", &"sit", &"dead"]:
		check(fairy.has(anim) and fairy[anim] != table[&"shaman"][anim]
			and fairy[anim] != table[&"shaman_werewolf"][anim],
			"%s comes from the fairy queen's own sheet" % anim)
	for anim in [&"attack", &"jump"]:
		check(fairy[anim] == table[&"shaman"][anim], "%s (no fairy sheet) points at the classic frames" % anim)
	check(UnitRenderer.idle_interval_ms(look, Balance.UNIT_IDLE_ANIM_INTERVAL) == 0,
		"she hovers: her idle never rests")
	check(UnitRenderer.idle_frame(1100, 4711, 0, 12, 10.0) == 11
		and UnitRenderer.idle_frame(1200, 4711, 0, 12, 10.0) == 0
		and UnitRenderer.idle_frame(1300, 4711, 0, 12, 10.0) == 1,
		"interval 0 loops the 12 idle frames without a pause")
	for other in [&"shaman", &"shaman_werewolf", &"shaman_dragon_maid", &"brave"]:
		check(UnitRenderer.idle_interval_ms(other, Balance.UNIT_IDLE_ANIM_INTERVAL)
			== int(Balance.UNIT_IDLE_ANIM_INTERVAL * 1000.0), "%s keeps the idle pause" % other)
	var shaman: Shaman = Shaman.new()
	var t: Tribe = Tribe.new(0)
	t.shaman_kind = ShamanKind.FAIRY_QUEEN
	check(shaman.sprite_kind(t) == look, "a fairy queen tribe draws her")
	shaman.free()


## Drachenmaid (Nutzervorgabe 2026-12-19): Echsenfrau mit kurzem Poncho, eigene Sheets in
## assets/units (UnitSpriteLibrary.art_folder). Ihr einziger Angriff ist der Flammenatem: punch und
## kick zeigen auf shove (SHARED_ANIMS, ohne eigene Zellen). Nur Aussehen; ihre Idle ruht wie bei den anderen.
func test_dragon_maid_look() -> void:
	var look: StringName = Shaman.look_for(ShamanKind.DRAGON_MAID)
	check(look == &"shaman_dragon_maid", "her look slot")
	var table: Dictionary = UnitSpriteLibrary.build_atlas(
		[&"shaman", &"shaman_werewolf", look] as Array[StringName]).table
	var dragon: Dictionary = table[look]
	check(dragon.keys().size() == table[&"shaman"].keys().size(),
		"the dragon maid has every animation of the shaman")
	for anim in [&"idle", &"walk", &"cast", &"punch", &"kick", &"stand", &"sit", &"dead"]:
		check(dragon.has(anim) and dragon[anim] != table[&"shaman"][anim]
			and dragon[anim] != table[&"shaman_werewolf"][anim],
			"%s comes from the dragon maid's own sheet" % anim)
	for anim in [&"punch", &"kick"]:
		check(dragon[anim] == dragon[&"shove"], "%s is her breath of fire, her only attack" % anim)
	var portrait: SpriteFrames = UnitSpriteLibrary.make_portrait_frames(look).frames
	check(portrait.get_frame_count(&"punch_front") == portrait.get_frame_count(&"shove_front"),
		"her portrait breathes fire as well")
	for anim in [&"attack", &"jump"]:
		check(dragon[anim] == table[&"shaman"][anim], "%s (no dragon sheet) points at the classic frames" % anim)
	check(UnitRenderer.idle_interval_ms(look, Balance.UNIT_IDLE_ANIM_INTERVAL)
		== int(Balance.UNIT_IDLE_ANIM_INTERVAL * 1000.0), "her idle rests like the others")
	var shaman: Shaman = Shaman.new()
	var t: Tribe = Tribe.new(0)
	t.shaman_kind = ShamanKind.DRAGON_MAID
	check(shaman.sprite_kind(t) == look, "a dragon maid tribe draws her")
	shaman.free()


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


## The wild werewolf (user spec 2026-12-23): same look id, her sheets and her 3D model come
## from other files; all her own animations are there.
func test_werewolf_art_is_the_wild_one() -> void:
	var folder: StringName = UnitSpriteLibrary.art_folder(&"shaman_werewolf")
	check(folder == &"shaman_werewolf_wild", "the werewolf's sheets come from the wild folder")
	check(UnitSpriteLibrary.art_folder(&"shaman_harpy") == &"shaman_harpy", "the others keep their own folder")
	var manifest: Dictionary = UnitSpriteLibrary.manifest_of(&"shaman_werewolf")
	for anim in [&"idle", &"walk", &"cast", &"punch", &"kick", &"shove", &"sit", &"roll",
			&"drown", &"airborne", &"stand", &"dead"]:
		var sheet: Dictionary = UnitSpriteLibrary._slice_sheet(&"shaman_werewolf", anim, manifest)
		check(not sheet.is_empty() and not (sheet.masks as Dictionary).is_empty(),
			"wild werewolf: %s with its mask" % anim)
	check(AssetLibrary.exists(ShamanStage.MODELS[ShamanKind.WEREWOLF]), "her model for the campaign menu is there")


## The natural fox mage (user spec 2026-12-23): same as with the werewolf.
func test_fox_mage_art_is_the_natural_one() -> void:
	check(UnitSpriteLibrary.art_folder(&"shaman_fox_mage") == &"shaman_fox_mage_natural",
		"the fox mage's sheets come from the natural folder")
	var manifest: Dictionary = UnitSpriteLibrary.manifest_of(&"shaman_fox_mage")
	for anim in [&"idle", &"walk", &"cast", &"punch", &"kick", &"shove", &"sit", &"roll",
			&"drown", &"airborne", &"stand", &"dead"]:
		var sheet: Dictionary = UnitSpriteLibrary._slice_sheet(&"shaman_fox_mage", anim, manifest)
		check(not sheet.is_empty() and not (sheet.masks as Dictionary).is_empty(),
			"natural fox mage: %s with its mask" % anim)
	check(AssetLibrary.exists(ShamanStage.MODELS[ShamanKind.FOX_MAGE]), "her model for the campaign menu is there")


## The graceful dragon maid (user spec 2026-12-23): a single attack sheet, no punch and kick; the
## natural version stays next to her as a variant.
func test_dragon_maid_art_is_the_graceful_one() -> void:
	check(UnitSpriteLibrary.art_folder(&"shaman_dragon_maid") == &"shaman_dragon_maid_graceful",
		"the dragon maid's sheets come from the graceful folder")
	var manifest: Dictionary = UnitSpriteLibrary.manifest_of(&"shaman_dragon_maid")
	for anim in [&"idle", &"walk", &"cast", &"shove", &"sit", &"roll",
			&"drown", &"airborne", &"stand", &"dead"]:
		var sheet: Dictionary = UnitSpriteLibrary._slice_sheet(&"shaman_dragon_maid", anim, manifest)
		check(not sheet.is_empty() and not (sheet.masks as Dictionary).is_empty(),
			"graceful dragon maid: %s with its mask" % anim)
	for anim in [&"punch", &"kick"]:
		check(UnitSpriteLibrary._slice_sheet(&"shaman_dragon_maid", anim, manifest).is_empty(),
			"graceful dragon maid: no own %s sheet" % anim)
	check(AssetLibrary.exists(ShamanStage.MODELS[ShamanKind.DRAGON_MAID]), "her model for the campaign menu is there")
	check(AssetLibrary.exists("units/shaman_dragon_maid_natural/shove.png")
		and AssetLibrary.exists("models/shamans/dragon_maid.glb"), "the natural version is still there")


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
