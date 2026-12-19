class_name ShamanKind extends RefCounted

## The four shamans a skirmish tribe can choose (phase 10n, user spec 2026-12-11):
## werewolf, harpy, fox mage and lamia, each with her own boons for herself and her tribe
## (plans/10n_shaman_kinds.md). Every shaman in a match is one of them (user spec
## 2026-12-12), in every mode; nothing chosen = random (Main._assign_shamans).
## CLASSIC is no shaman to choose any more: it marks a tribe WITHOUT a shaman (no
## boons: the survival waves, the golem survival, bare test tribes), and her sprite
## stays the fallback look. RANDOM is only a menu choice; Main resolves it.
##
## Two more, the dragon maid and the fairy queen, were set up on 2026-12-12 and are offered
## in the skirmish menu since 2026-12-19 (user spec), still without boons: until they get
## them they play like a shaman without gifts. The random draw keeps to the four WITH_BOONS,
## so "Zufällig" never hands out a shaman without gifts. Both have their own sprites since 2026-12-19
## (assets/units/shaman_fairy_queen, assets/units/shaman_dragon_maid); the dragon maid's three
## attack sheets show her flame breath, her only attack (user spec 2026-12-19; look only, she
## still fights with the values of a shaman without gifts).
##
## Static data only. The tribe stores the resolved id (Tribe.shaman_kind); the
## unit stays an ordinary Shaman with unit_kind() &"shaman".

const WEREWOLF: StringName = &"werewolf"
const HARPY: StringName = &"harpy"
const FOX_MAGE: StringName = &"fox_mage"
const LAMIA: StringName = &"lamia"
const DRAGON_MAID: StringName = &"dragon_maid"
const FAIRY_QUEEN: StringName = &"fairy_queen"
const CLASSIC: StringName = &"classic"
const RANDOM: StringName = &"random"

## The ones the skirmish menu offers (in this order, after "Zufällig").
const SELECTABLE: Array[StringName] = [WEREWOLF, HARPY, FOX_MAGE, LAMIA, DRAGON_MAID, FAIRY_QUEEN]


## The ones with boons: the random draw picks only from these.
const WITH_BOONS: Array[StringName] = [WEREWOLF, HARPY, FOX_MAGE, LAMIA]


## Offered, but their boons are still to come (they play like a shaman without gifts).
static func has_boons(id: StringName) -> bool:
	return WITH_BOONS.has(id)


static func is_selectable(id: StringName) -> bool:
	return SELECTABLE.has(id)


## Any real shaman (CLASSIC and RANDOM are none).
static func is_known(id: StringName) -> bool:
	return SELECTABLE.has(id)


static func display_name(id: StringName) -> String:
	match id:
		WEREWOLF:
			return "Werwölfin"
		HARPY:
			return "Harpie"
		FOX_MAGE:
			return "Fuchsmagierin"
		LAMIA:
			return "Lamia"
		DRAGON_MAID:
			return "Drachenmaid"
		FAIRY_QUEEN:
			return "Feenkönigin"
		RANDOM:
			return "Zufällig"
	return "Schamanin"


## Short German summary of her boons for tooltips (menu, sidebar).
static func description(id: StringName) -> String:
	match id:
		WEREWOLF:
			return "Selbst: +60 Leben, heilt immer 3 Leben/s (auch im Kampf), 15 % schneller, " \
				+ "doppelte Nahkampfstärke.\nStamm: Krieger werden doppelt so schnell ausgebildet, " \
				+ "die Försterei arbeitet doppelt so schnell."
		HARPY:
			return "Stamm: Werkstatt und Werft arbeiten doppelt so schnell, Techniker in 3,5 s, " \
				+ "ab Minute 3 alle 30 s 2 Holz am Reinkarnationsplatz, solange sie lebt."
		FOX_MAGE:
			return "Selbst: kehrt doppelt so schnell zurück, ihr Tod bringt dem Gegner kein Mana." \
				+ "\nStamm: +1,5 Mana/s, solange sie lebt; Ritualkammer 0,5 s je Opfer; " \
				+ "Golem-Overdrive: die Golemin wächst ab 2000 Kills weiter, bis 1 km."
		LAMIA:
			return "Stamm: Tempel und Feuertempel bilden doppelt so schnell aus, Heilung außerhalb " \
				+ "des Kampfes +3 Leben/s.\nFeindliche Prediger brauchen an ihren Leuten 1,5-mal so lang."
		DRAGON_MAID:
			return "Echsenfrau mit Flammenatem. Ihre Gaben folgen; bis dahin spielt sie wie eine " \
				+ "Schamanin ohne besondere Gaben."
		FAIRY_QUEEN:
			return "Schwebt auf Feenflügeln. Ihre Gaben folgen; bis dahin spielt sie wie eine " \
				+ "Schamanin ohne besondere Gaben."
		RANDOM:
			return "Eine der vier Schamaninnen mit Gaben, zufällig gewählt."
	return "Die Schamanin ohne besondere Gaben."


## One of the four with boons, drawn (old save games, see GameSnapshot).
static func draw(rng: RandomNumberGenerator) -> StringName:
	return WITH_BOONS[rng.randi_range(0, WITH_BOONS.size() - 1)]


## Resolves one choice per tribe: a known id stays (the two without boons too), RANDOM
## (or anything unknown) draws one WITH_BOONS, and the drawn entries get DIFFERENT shamans
## as long as any are left (pattern AIPersonality.resolve_ids).
static func resolve_ids(choices: Array[StringName], rng: RandomNumberGenerator) -> Array[StringName]:
	var pool: Array[StringName] = []
	for id in WITH_BOONS:
		if not choices.has(id):
			pool.append(id)
	var out: Array[StringName] = []
	for choice in choices:
		if is_known(choice):
			out.append(choice)
			continue
		if pool.is_empty():
			pool = WITH_BOONS.duplicate()
		var pick: int = rng.randi_range(0, pool.size() - 1)
		out.append(pool[pick])
		pool.remove_at(pick)
	return out
