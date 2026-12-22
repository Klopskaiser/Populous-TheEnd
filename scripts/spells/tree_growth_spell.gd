class_name TreeGrowthSpell extends Spell

## Zauber 16 "Baumwachstum" (Nutzervorgabe 2026-12-06): oeffnet am Zielpunkt einen
## Wachstumskreis (10 m Durchmesser) fuer 60 s. Baeume darin wachsen viermal so
## schnell, und die Chance auf einen neuen Baum steigt fuer Elternbaeume im Kreis
## um denselben Faktor (TreeManager.growth_factor_at). Mehrere Kreise am selben Ort
## multiplizieren sich (x4, x16, x64); die Dauer verlaengert sich nicht, jeder Kreis
## laeuft fuer sich ab.
##
## 210 Mana (Balance.SPELL_TREE_GROWTH_CHARGE_COST), 3 Ladungen. Jeder Stamm hat ihn im Satz; die KI haelt
## seit 2026-12-06 eine Ladung vorraetig (AIPersonality.spell_reserve) und wirkt ihn in
## ruhigen Momenten auf die wachsenden Baeume um ihre Basis (AIController._cast_tree_growth).


func _init() -> void:
	id = &"tree_growth"
	display_name_de = "Baumwachstum"
	charge_cost = Balance.SPELL_TREE_GROWTH_CHARGE_COST
	max_charges = Balance.SPELL_TREE_GROWTH_MAX_CHARGES
	cast_range = Balance.SPELL_TREE_GROWTH_CAST_RANGE


func execute(_tribe: Tribe, target: Vector3, ctx: SpellContext) -> bool:
	if ctx == null or ctx.tree_manager == null:
		return false
	ctx.tree_manager.add_growth_zone(target)
	if ctx.unit_manager != null:
		SpellAudio.play_effect(ctx.unit_manager, id, target)
	return true
