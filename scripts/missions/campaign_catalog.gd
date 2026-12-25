class_name CampaignCatalog extends RefCounted

## The six main campaigns, one per shaman, six missions each (user spec 2026-12-22,
## docs/kampagne). This is what the campaign screen shows: order, texts, the look of each
## mission's world. MissionCatalog holds the missions that are BUILT; an entry here points
## to one through `mission` (missing = not built yet, title and texts are the draft from
## docs/kampagne/04_kampagne_1_woelfin.md).
##
## The campaigns after the werewolf's have one PLACEHOLDER each for now (user request
## 2026-12-23): it makes the shaman, her world and her stretch of the solar system visible, and
## its button starts the old start mission. Title, world and orbit are the draft from
## docs/kampagne. A campaign without missions would be shown as a dark medallion only.

const MISSIONS_PER_CAMPAIGN: int = 6

## In the order of the story (docs/kampagne/01_welt_und_rahmen.md).
const ORDER: Array[StringName] = [ShamanKind.WEREWOLF, ShamanKind.LAMIA, ShamanKind.DRAGON_MAID,
	ShamanKind.FAIRY_QUEEN, ShamanKind.HARPY, ShamanKind.FOX_MAGE]

## All campaigns share one solar system (user spec 2026-12-22): this many orbits, 1 next to
## the sun, ORBITS at the rim. The journey of the whole story leads from the rim inwards.
const ORBITS: int = 30

## `mission` of a placeholder: not a MissionCatalog id, the main menu starts
## MatchConfig.start_mission() for it.
const PLACEHOLDER: StringName = &"start_mission"
const PLACEHOLDER_NOTE: String = "\n\nPlatzhalter: Die Kampagne folgt noch, der Knopf startet solange die Startmission."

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
			{"key": &"wolf_3", "mission": MissionCatalog.WOLF_3, "look": &"nebeltal", "orbit": 28,
				"kind": "Dorf bauen, dann Patrouille abfangen",
				"intro": "Ein stilles Waldtal im Nebel. Die Befreiten sind bei ihr geblieben, und "
					+ "niemand ist ihnen gefolgt. Zum ersten Mal können sie bauen.\n\n"
					+ "Gib ihnen fünf Hütten und lass das Dorf auf fünfzig Anhänger wachsen. Entdeckt "
					+ "eine Patrouille die Dächer, darf keiner von ihr das Signalfeuer am Talausgang "
					+ "erreichen.",
				"unlocks": "Gebäude Hütte"},
			{"key": &"wolf_4", "mission": MissionCatalog.WOLF_4, "look": &"furtwacht", "orbit": 27,
				"kind": "Wissen stehlen, dann eine Armee abwehren",
				"intro": "Am Nordufer hält eine Streitmacht der Harpie zwei Furten besetzt. Offen ist sie "
					+ "nicht zu schlagen, und niemand hier weiß, wie man eine Kaserne baut.\n\n"
					+ "Doch die Pläne liegen in der Technikerhütte am anderen Ufer. Finde einen Weg daran "
					+ "vorbei und mach dich bereit, denn danach kommt die ganze Armee.",
				"unlocks": "Gebäude Kaserne"},
			{"key": &"wolf_5", "mission": MissionCatalog.WOLF_5, "look": &"dornenwelt", "orbit": 26,
				"kind": "Weg freischlagen, Ring durchbrechen, Heer schlagen",
				"intro": "Der Sprung zur Ausgrabungsstätte endet im Dickicht. Rundum stehen Dornen, und die "
					+ "Harpie ist gewarnt.\n\n"
					+ "Schlag dir den Weg zum Hügel frei und sieh dich um. Durch den Ring aus magischen "
					+ "Dornen kommt keine Axt, aber im verlassenen Dorf liegen alte Pläne. Trödle nicht, "
					+ "denn dahinter wächst ein Heer.",
				"unlocks": "Gebäude Werkstatt mit der Feuerramme, Pläne der Försterei"},
			{"key": &"wolf_6", "mission": MissionCatalog.WOLF_6, "look": &"kahle_hoehe", "orbit": 25,
				"kind": "Wagen abfangen, Siedlung halten, allein entkommen",
				"intro": "Nackter Fels im Regen, und auf der Straße rollt der Wagen mit den Steinen zur "
					+ "Festung der Harpie. Hol ihn ein, bevor er das Tor erreicht.\n\n"
					+ "Danach kommt sie selbst, mit allem, was sie hat. Auf der kahlen Höhe wächst kein "
					+ "Baum von allein, also besetze die Förstereien, bau eine Siedlung und halte sie, "
					+ "bis die Kraft für den weiten Sprung reicht.",
				"unlocks": "Gebäude Försterei"},
		],
	},
	ShamanKind.LAMIA: {
		"title": "Die Lamia",
		"tagline": "Das Wort und das Wasser",
		"missions": [
			{"key": &"lamia_1", "mission": PLACEHOLDER, "title": "Die Stimme im Wasser", "world": "Perlgrund", "look": &"perlgrund", "orbit": 24,
				"kind": "Sammeln und Bekehren",
				"intro": "Ein flaches, helles Meer voller Sandinseln. Die Lamia schwimmt geradeaus, ihre Prediger "
					+ "brauchen die Sandbänke. Irgendwo dazwischen liegt ein versunkener Schrein." + PLACEHOLDER_NOTE,
				"unlocks": "steht noch nicht fest"},
		],
	},
	ShamanKind.DRAGON_MAID: {
		"title": "Die Drachenmaid",
		"tagline": "Asche und Sonne",
		"missions": [
			{"key": &"dragon_1", "mission": PLACEHOLDER, "title": "Feuerprobe", "world": "Glutpfad", "look": &"glutpfad", "orbit": 18,
				"kind": "Allein durch das Feuer",
				"intro": "Schwarzer Basalt, Lavaströme, wenige Brücken. Für die Drachenmaid ist die Glut eine "
					+ "Abkürzung, für ihre Verfolger das Ende. Am Ziel steht der Sonnenschrein." + PLACEHOLDER_NOTE,
				"unlocks": "steht noch nicht fest"},
		],
	},
	ShamanKind.FAIRY_QUEEN: {
		"title": "Die Feenkönigin",
		"tagline": "Die ohne Gesicht",
		"missions": [
			{"key": &"fairy_1", "mission": PLACEHOLDER, "title": "Besuch", "world": "Stillwinkel", "look": &"stillwinkel", "orbit": 13,
				"kind": "Aufbau auf Zeit, verdeckt",
				"intro": "Eine kleine, abgelegene Insel. Die Wölfin kommt mit erschöpften Leuten und bittet um "
					+ "Gehör, und am Himmel kreisen die Späherschiffe der Harpie." + PLACEHOLDER_NOTE,
				"unlocks": "steht noch nicht fest"},
		],
	},
	ShamanKind.HARPY: {
		"title": "Die Harpie",
		"tagline": "Der Mond kommt",
		"missions": [
			{"key": &"harpy_1", "mission": PLACEHOLDER, "title": "Die Anrufung", "world": "Hochhorst", "look": &"hochhorst", "orbit": 9,
				"kind": "Ritual verteidigen",
				"intro": "Hohe Plattformen über dem Meer, lange Rampen, vier Mondtotems. Die Harpie ruft ihre "
					+ "Göttin, und die Wölfin stürmt die Rampe." + PLACEHOLDER_NOTE,
				"unlocks": "steht noch nicht fest"},
		],
	},
	ShamanKind.FOX_MAGE: {
		"title": "Die Fuchsmagierin",
		"tagline": "Was vor den Göttinnen war",
		"missions": [
			{"key": &"fox_1", "mission": PLACEHOLDER, "title": "Scherben", "world": "Spiegelmoor", "look": &"spiegelmoor", "orbit": 5,
				"kind": "Wirtschaft unter Druck",
				"intro": "Ein Moor voller Spiegelteiche in violettem Dunst. Ihr Totem ist gesprungen, die Visionen "
					+ "schweigen, und die Plünderer haben es gemerkt." + PLACEHOLDER_NOTE,
				"unlocks": "steht noch nicht fest"},
		],
	},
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


static func is_placeholder(campaign: StringName, index: int) -> bool:
	return mission_id(campaign, index) == PLACEHOLDER


## Title and world of a built mission come from MissionCatalog, so they exist only once.
static func title(campaign: StringName, index: int) -> String:
	var id: StringName = mission_id(campaign, index)
	return MissionCatalog.title(id) if MissionCatalog.has(id) else String(entry(campaign, index)["title"])


static func world_name(campaign: StringName, index: int) -> String:
	var id: StringName = mission_id(campaign, index)
	return MissionCatalog.world_name(id) if MissionCatalog.has(id) else String(entry(campaign, index)["world"])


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
