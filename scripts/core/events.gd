extends Node

## Global signal bus for decoupling gameplay systems. Autoload "Events".
## Signals are declared here as the project grows; emitters/listeners connect
## through this bus instead of referencing each other directly.

signal unit_died(unit: Node)
signal building_destroyed(building: Node)
## Total wood lying around in piles (there is no per-tribe wood stock).
signal stockpile_changed(total: int)
## Boards lying around in piles changed (Paket 2; HUD readout "Bretter").
signal boards_changed(total: int)
signal mana_changed(tribe_id: int, amount: float)
signal population_changed(tribe_id: int, population: int, capacity: int)
## Terrain heights changed in this cell rect (flattening, later Landbridge);
## Main rebuilds the affected mesh chunks + collision.
signal terrain_deformed(rect: Rect2i)
## A golem reached 1 km in the golem overdrive (2026-12-10): Main's WorldBreak breaks the
## world apart and ends the match in a draw.
signal golem_overdrive_complete(golem: Node)
## A combat hit landed (kind: punch/kick/shove/fireball); CombatAudio plays a
## matching procedural sound at the position.
signal combat_hit(kind: StringName, pos: Vector3)
## A tribe's stored spell-charge counts changed (conversion or cast); the
## sidebar refreshes its charge pips.
signal spell_charges_changed(tribe_id: int)
## A building finished construction (AudioManager plays building_complete).
signal building_completed(building: Node)
## A training building released a freshly trained unit at pos.
signal unit_trained(kind: StringName, pos: Vector3)
## The shaman began a cast at her own position: the wind-up started and she
## speaks the incantation (AudioManager plays spell_voice_<id>). Fires once per
## cast order, before the effect exists — for the instant casts from a tower or
## an airship deck it coincides with the release.
signal spell_cast_started(spell_id: StringName, pos: Vector3)
## A spell was successfully cast (charge consumed) at the target position.
## No sound hangs off this one: since phase 10b the effect's own sound is played
## by whatever entity produces it, when it actually happens (see SpellAudio).
signal spell_cast(spell_id: StringName, pos: Vector3)
## A pending cast was called off because its target point fell under the spell
## ward of a manned enemy watchtower (phase 10m) — while the shaman was still
## walking there or in the wind-up. No charge was spent. The targeting UI blinks
## that tower's ward ring for the player's tribe.
signal spell_warded(tribe_id: int, spell_id: StringName, tower: Node)
## A unit changed tribe (preacher conversion). Listeners that keep per-tribe
## unit lists — most importantly the selection — drop it right away instead of
## re-scanning every frame.
signal unit_converted(unit: Node)
