class_name Armoury extends WarriorCamp

## Armoury (user spec 2026-12-22, campaign I.2): a barracks with a stock of swords. Braves
## sent in come out as warriors, exactly like in the barracks, until the swords are gone;
## the drill costs no mana, the swords are there already. Stone and iron: nobody storms
## it. It changes hands through BuildingManager.hand_over() (the mission does that once
## its guards are beaten). Not in the build menu.

## Swords left.
var stock: int = Balance.ARMOURY_STOCK


func display_name() -> String:
	return "Waffenkammer"


func is_attackable() -> bool:
	return false


func training_mana_rate() -> float:
	return 0.0


## Nobody lines up for a sword that is not there.
func queue_max() -> int:
	return mini(super.queue_max(), stock)


func _admit_front() -> void:
	var before: Brave = trainee
	super._admit_front()
	if trainee != null and trainee != before:
		stock -= 1


## Thrown out before he had his sword: it stays in the rack.
func eject_occupants(killed: bool) -> void:
	if is_instance_valid(trainee):
		stock += 1
	super.eject_occupants(killed)
