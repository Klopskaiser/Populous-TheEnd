class_name GodVisionSpell extends Spell

## Zauber 18 "Goettervision" (Nutzervorgabe 2026-12-22): am Zielpunkt wird
## Balance.GOD_VISION_SECONDS lang ein Kreis von Balance.GOD_VISION_RADIUS aufgedeckt, als
## stuende dort eine eigene Einheit. Es gelten die Regeln des Nebels (FogOfWar): das Gebiet
## ist danach erkundet, gesehene Feindgebaeude bleiben im Gedaechtnis, feindliche
## Einheiten sind fuer die Dauer sichtbar, anwaehlbar und angreifbar.
##
## Reichweite unbegrenzt (cast_range INF): jeder Punkt der Scheibe ist ein Ziel, auch
## unerkundeter, und die Schamanin laeuft nicht los. Ohne Nebel (FogOfWar fehlt oder ist
## aus) schlaegt der Zauber fehl und die Ladung bleibt; Main gibt ihn dort gar nicht erst
## aus. Laedt nur mit einem fertigen verstaerkten Wachturm (Tribe.SPELL_PREREQUISITES).


func _init() -> void:
	id = &"god_vision"
	display_name_de = "Göttervision"
	charge_cost = Balance.SPELL_GOD_VISION_CHARGE_COST
	max_charges = Balance.SPELL_GOD_VISION_MAX_CHARGES
	cast_range = Balance.SPELL_GOD_VISION_CAST_RANGE


func execute(tribe: Tribe, target: Vector3, ctx: SpellContext) -> bool:
	if tribe == null:
		return false
	var fog: FogOfWar = ctx.fog if ctx != null and ctx.fog != null else FogOfWar.active
	if fog == null or not fog.enabled:
		return false
	fog.add_eye(tribe.id, target, Balance.GOD_VISION_RADIUS, Balance.GOD_VISION_SECONDS)
	if ctx != null and ctx.unit_manager != null:
		SpellAudio.play_effect(ctx.unit_manager, id, target)
	return true
