class_name StampedeSpell extends Spell

## Zauber 19 "Stampede" (Nutzervorgabe 2026-12-21/22): am Zielpunkt erscheinen
## Balance.STAMPEDE_ANIMALS Plagetiere, zur Haelfte Affen, zur Haelfte Rehe. Einen eigenen
## Schaden macht der Zauber nicht: die Tiere vermehren sich siebenmal so schnell wie wilde, und
## jedes Junge kostet zwei Holz des naechsten Baums (AnimalManager, Balance.PLAGUE_*). Sie
## fliehen vor niemandem und beissen zurueck.
##
## Laedt seit 2026-12-29 nur mit fertiger Foersterei (Tribe.SPELL_PREREQUISITES), 4 Ladungen. Findet kein Tier Platz (Wasser), scheitert der Zauber und die
## Ladung bleibt. Die KI nutzt ihn noch nicht (steht in keinem AIPersonality.spell_goals).


func _init() -> void:
	id = &"stampede"
	display_name_de = "Stampede"
	charge_cost = Balance.SPELL_STAMPEDE_CHARGE_COST
	max_charges = Balance.SPELL_STAMPEDE_MAX_CHARGES
	cast_range = Balance.SPELL_STAMPEDE_CAST_RANGE


func execute(_tribe: Tribe, target: Vector3, ctx: SpellContext) -> bool:
	if AnimalHarm.spawn_plague(target, Balance.STAMPEDE_ANIMALS) <= 0:
		return false
	if ctx != null and ctx.unit_manager != null:
		SpellAudio.play_effect(ctx.unit_manager, id, target)
	return true
