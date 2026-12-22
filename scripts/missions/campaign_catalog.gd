class_name CampaignCatalog extends RefCounted

## The six main campaigns, one per shaman, six missions each (user spec 2026-12-22,
## docs/kampagne). This is what the campaign screen shows: order, texts, the look of each
## mission's world. MissionCatalog holds the missions that are BUILT; an entry here points
## to one through `mission` (missing = not built yet, title and texts are the draft from
## docs/kampagne/04_kampagne_1_woelfin.md).
##
## A campaign without missions here is not open yet; the screen shows its shaman as a
## medallion only.

const MISSIONS_PER_CAMPAIGN: int = 6

## In the order of the story (docs/kampagne/01_welt_und_rahmen.md).
const ORDER: Array[StringName] = [ShamanKind.WEREWOLF, ShamanKind.LAMIA, ShamanKind.DRAGON_MAID,
	ShamanKind.FAIRY_QUEEN, ShamanKind.HARPY, ShamanKind.FOX_MAGE]

## All campaigns share one solar system (user spec 2026-12-22): this many orbits, 1 next to
## the sun, ORBITS at the rim. The journey of the whole story leads from the rim inwards.
const ORBITS: int = 30

## `look`: the world on the solar system map (DiscPlanet). `orbit`: the world's orbit; two
## missions on the same world share it. `kind`: what sort of mission.
const CAMPAIGNS: Dictionary = {
	ShamanKind.WEREWOLF: {
		"title": "Die Werwölfin",
		"tagline": "Eine Welt weiter",
		"missions": [
			{"key": &"wolf_1", "mission": MissionCatalog.WOLF_1, "look": &"dornwildnis", "orbit": 30,
				"kind": "Flucht, Schleichen, Sturm",
				"intro": "Sie lebt allein in der Wildnis und weiß nicht, was sie ist. Für die Leute der "
					+ "Harpie ist sie ein Monster, und heute haben sie ihren Bau gefunden.\n\n"
					+ "Entkomme den Jägern über den Dornkamm. Dahinter liegt ihr Dorf und darüber ein "
					+ "altes Totem, das nach ihr zu rufen scheint.",
				"unlocks": "nichts, sie hat nur sich selbst"},
			{"key": &"wolf_2", "mission": MissionCatalog.WOLF_2, "look": &"spanwelt", "orbit": 29,
				"kind": "Ausbruch und Befreiung",
				"intro": "Der erste Sprung wirft sie mitten in eine Arbeitswelt der Harpie: Kahlschlag, "
					+ "Sägewerke, Zwangsarbeiter. Die Soldaten sperren sie in einen Käfig und rollen ihn "
					+ "zum großen Feuer.\n\n"
					+ "Was dort in ihr aufwacht, reicht für vier Käfige und zwei Katapulte. Befreie die "
					+ "Gefangenen und führe sie zum Sprungstein am anderen Ende der Welt.",
				"unlocks": "Zauber Feuerball"},
			{"key": &"wolf_3", "title": "Zweihundert Scheite", "world": "Nebeltal", "look": &"nebeltal", "orbit": 28,
				"kind": "Holzrennen, dann Verteidigung",
				"intro": "Ein stilles Waldtal. Die befreiten Arbeiter sind bei ihr geblieben, und zum "
					+ "ersten Mal erklärt ihr jemand, was sie ist: eine Schamanin.\n\n"
					+ "Sie brauchen Dächer und Holz, bevor die Streifen aus dem Fort am Talausgang "
					+ "merken, dass die Wölfin nicht mehr allein ist.",
				"unlocks": "Gebäude Hütte"},
			{"key": &"wolf_4", "title": "Aufstand an der Furt", "world": "Furtwacht", "look": &"furtwacht", "orbit": 27,
				"kind": "Angriff",
				"intro": "Am Nordufer hält eine Garnison der Harpie die übrigen Gefangenen fest. "
					+ "Dazwischen liegen ein Fluss und drei Furten.\n\n"
					+ "Bilde die ersten eigenen Krieger aus, stürme die Kommandohalle und öffne das Lager.",
				"unlocks": "Gebäude Kaserne"},
			{"key": &"wolf_5", "title": "Die drei Steine", "world": "Steinhain", "look": &"steinhain", "orbit": 26,
				"kind": "Totems einnehmen",
				"intro": "In einem lichten Hain graben die Kolonnen der Harpie drei alte Totems aus. Mit "
					+ "ihnen will sie die Mondgöttin rufen.\n\n"
					+ "Die Wölfin will wissen, was am ersten Totem mit ihr geschehen ist. Nimm alle drei "
					+ "ein und halte aus, während die Magie sie durchflutet.",
				"unlocks": "Gebäude Försterei, Zauber Baumwachstum"},
			{"key": &"wolf_6", "title": "Der weite Sprung", "world": "Kahle Höhe", "look": &"kahle_hoehe", "orbit": 25,
				"kind": "Durchhalten",
				"intro": "Eine kahle Kuppe, ein alter Steinkreis, ringsum der Abgrund. Die Harpie ist "
					+ "zurück und folgt ihr mit allem, was sie mitnehmen kann.\n\n"
					+ "Halte die Hänge, bis die Kraft für den weiten Sprung reicht, und bring so viele "
					+ "wie möglich zum Kreis.",
				"unlocks": "Gebäude Wachturm"},
		],
	},
	ShamanKind.LAMIA: {"title": "Die Lamia", "tagline": "Das Wort und das Wasser", "missions": []},
	ShamanKind.DRAGON_MAID: {"title": "Die Drachenmaid", "tagline": "Asche und Sonne", "missions": []},
	ShamanKind.FAIRY_QUEEN: {"title": "Die Feenkönigin", "tagline": "Die ohne Gesicht", "missions": []},
	ShamanKind.HARPY: {"title": "Die Harpie", "tagline": "Der Mond kommt", "missions": []},
	ShamanKind.FOX_MAGE: {"title": "Die Fuchsmagierin", "tagline": "Was vor den Göttinnen war", "missions": []},
}


static func campaign_title(campaign: StringName) -> String:
	return String(CAMPAIGNS[campaign]["title"])


static func tagline(campaign: StringName) -> String:
	return String(CAMPAIGNS[campaign]["tagline"])


static func mission_count(campaign: StringName) -> int:
	return (CAMPAIGNS[campaign]["missions"] as Array).size() if CAMPAIGNS.has(campaign) else 0


## Does the campaign have missions to show?
static func is_open(campaign: StringName) -> bool:
	return mission_count(campaign) > 0


static func entry(campaign: StringName, index: int) -> Dictionary:
	return CAMPAIGNS[campaign]["missions"][index]


static func key(campaign: StringName, index: int) -> StringName:
	return entry(campaign, index)["key"]


## The MissionCatalog id, &"" while the mission is not built.
static func mission_id(campaign: StringName, index: int) -> StringName:
	return entry(campaign, index).get("mission", &"")


static func is_built(campaign: StringName, index: int) -> bool:
	return mission_id(campaign, index) != &""


## Title and world of a built mission come from MissionCatalog, so they exist only once.
static func title(campaign: StringName, index: int) -> String:
	var id: StringName = mission_id(campaign, index)
	return MissionCatalog.title(id) if id != &"" else String(entry(campaign, index)["title"])


static func world_name(campaign: StringName, index: int) -> String:
	var id: StringName = mission_id(campaign, index)
	return MissionCatalog.world_name(id) if id != &"" else String(entry(campaign, index)["world"])


static func look(campaign: StringName, index: int) -> StringName:
	return entry(campaign, index)["look"]


## The orbit of the mission's world, 1 (next to the sun) .. ORBITS (the rim).
static func orbit(campaign: StringName, index: int) -> int:
	return int(entry(campaign, index)["orbit"])


## The progress key of a built mission (&"" for one outside the campaigns).
static func key_for_mission(id: StringName) -> StringName:
	for campaign in ORDER:
		for i in range(mission_count(campaign)):
			if id != &"" and mission_id(campaign, i) == id:
				return key(campaign, i)
	return &""
