class_name AngelGolemSpell extends GolemSpell

## Zauber 17 "Engelsgolemin beschwören" (Nutzervorgabe 2026-12-19): beschwoert am
## Zielpunkt eine Engelsgolemin (scripts/units/angel_golem.gd) — die Golemin im Ballett,
## 6 m gross. Kosten, Ladungen und Reichweite vorerst wie beim Golem; Ablauf (Zielpunkt
## auf die naechste begehbare Zelle, Ladung bleibt bei Fehlschlag) geerbt von GolemSpell.
##
## Im vollen Satz (Spell.create_player_set); die KI beschwoert sie seit 2026-12-21, solange sie opfert
## (AIGolems.may_summon_angel, AIPersonality.goals_for). Sounds: `spell_voice_angel_golem` (Zauberformel) und
## `spell_angel_golem` (Erscheinen); fehlen die Dateien, bleibt es stumm.

const ANGEL_GOLEM_SCENE: PackedScene = preload("res://scenes/units/angel_golem.tscn")


func _init() -> void:
	super._init()
	id = &"angel_golem"
	display_name_de = "Engelsgolemin beschwören"
	charge_cost = Balance.SPELL_ANGEL_GOLEM_CHARGE_COST
	max_charges = Balance.SPELL_ANGEL_GOLEM_MAX_CHARGES
	cast_range = Balance.SPELL_ANGEL_GOLEM_CAST_RANGE


func _scene() -> PackedScene:
	return ANGEL_GOLEM_SCENE
