class_name StagWarrior extends Unit

## Hirschkrieger (user spec 2026-12-29): half stag, half ape, made of TWO braves in the
## Naturhain (NatureGrove). Faster, tougher and harder-hitting than the warrior, but a bigger
## target: attackers and shots reach him at the rim of his body, not at his middle.
## Melee only, punches and kicks, never shoves. Conversion-resistant by nature.


func _init() -> void:
	max_health = Balance.STAG_WARRIOR_HP
	health = max_health
	speed = Balance.STAG_WARRIOR_SPEED


func unit_kind() -> StringName:
	return &"stag_warrior"


## Idle crowd may sit in the kernel (Unit._enter_soa_idle_hold), like the warrior.
func _idle_hold_ok() -> bool:
	return true


func _is_combatant() -> bool:
	return true


func melee_strength() -> float:
	return Balance.STAG_WARRIOR_MELEE_STRENGTH


func _shove_chance() -> float:
	return 0.0


func _kick_chance() -> float:
	return Balance.STAG_WARRIOR_KICK_CHANCE


## Conversion-resistant for good (user spec 2026-12-29), like a technician serving a ground
## vehicle: a preacher works on him for BUFF_CONVERT_RESIST_DELAY seconds before he sits down.
func is_conversion_resistant() -> bool:
	return true


# --- The bigger body ---------------------------------------------------------------

func sprite_scale() -> float:
	return Balance.UNIT_SPRITE_SCALE * Balance.STAG_WARRIOR_SIZE


func selection_ring_scale() -> float:
	return Balance.STAG_WARRIOR_SIZE


func target_radius() -> float:
	return Balance.STAG_WARRIOR_BODY_RADIUS


func body_hit_radius() -> float:
	return Balance.STAG_WARRIOR_BODY_RADIUS
