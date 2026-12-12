class_name ShamanKind extends RefCounted

## The four shamans a skirmish tribe can choose (phase 10n, user spec 2026-12-11):
## werewolf, harpy, fox mage and lamia, each with her own boons for herself and her tribe
## (plans/10n_shaman_kinds.md). Every shaman in a match is one of them (user spec
## 2026-12-12), in every mode; nothing chosen = random (Main._assign_shamans).
## CLASSIC is no shaman to choose any more: it marks a tribe WITHOUT a shaman (no
## boons: the survival waves, the golem survival, bare test tribes), and her sprite
## stays the fallback look. RANDOM is only a menu choice; Main resolves it.
##
## Static data only. The tribe stores the resolved id (Tribe.shaman_kind); the
## unit stays an ordinary Shaman with unit_kind() &"shaman".

const WEREWOLF: StringName = &"werewolf"
const HARPY: StringName = &"harpy"
const FOX_MAGE: StringName = &"fox_mage"
const LAMIA: StringName = &"lamia"
const CLASSIC: StringName = &"classic"
const RANDOM: StringName = &"random"

## The ones the skirmish menu offers (in this order, after "Zufällig").
const SELECTABLE: Array[StringName] = [WEREWOLF, HARPY, FOX_MAGE, LAMIA]


static func is_selectable(id: StringName) -> bool:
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
		RANDOM:
			return "Zufällig"
	return "Schamanin"


## Short German summary of her boons for tooltips (menu, sidebar).
static func description(id: StringName) -> String:
	match id:
		WEREWOLF:
			return "Selbst: +60 Leben, heilt immer 3 Leben/s (auch im Kampf), 10 % schneller, " \
				+ "doppelte Nahkampfstärke.\nStamm: Krieger werden doppelt so schnell ausgebildet, " \
				+ "die Försterei arbeitet doppelt so schnell."
		HARPY:
			return "Stamm: Werkstatt und Werft arbeiten doppelt so schnell, Techniker in 3,5 s, " \
				+ "ab Minute 3 alle 30 s 2 Holz am Reinkarnationsplatz, solange sie lebt."
		FOX_MAGE:
			return "Selbst: kehrt doppelt so schnell zurück, ihr Tod bringt dem Gegner kein Mana." \
				+ "\nStamm: +1,5 Mana/s, solange sie lebt; Ritualkammer 0,5 s je Opfer."
		LAMIA:
			return "Stamm: Tempel und Feuertempel bilden doppelt so schnell aus, Heilung außerhalb " \
				+ "des Kampfes +3 Leben/s.\nFeindliche Prediger brauchen an ihren Leuten 1,5-mal so lang."
		RANDOM:
			return "Eine der vier Schamaninnen, zufällig gewählt."
	return "Die Schamanin ohne besondere Gaben."


## One of the four, drawn (old save games, see GameSnapshot).
static func draw(rng: RandomNumberGenerator) -> StringName:
	return SELECTABLE[rng.randi_range(0, SELECTABLE.size() - 1)]


## Resolves one choice per tribe: a selectable id stays, RANDOM (or anything
## unknown) draws one, and the drawn entries get DIFFERENT shamans as long as any
## are left (pattern AIPersonality.resolve_ids).
static func resolve_ids(choices: Array[StringName], rng: RandomNumberGenerator) -> Array[StringName]:
	var pool: Array[StringName] = []
	for id in SELECTABLE:
		if not choices.has(id):
			pool.append(id)
	var out: Array[StringName] = []
	for choice in choices:
		if is_selectable(choice):
			out.append(choice)
			continue
		if pool.is_empty():
			pool = SELECTABLE.duplicate()
		var pick: int = rng.randi_range(0, pool.size() - 1)
		out.append(pool[pick])
		pool.remove_at(pick)
	return out
