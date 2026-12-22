class_name MissionScript extends RefCounted

## Base of a campaign mission's script (user spec 2026-12-20). MissionDirector owns the
## world access, the goals, the lines and the cutscenes; the script says what stands
## where, what the player has to do and what is said when. One subclass per mission
## (MissionCatalog.create).

## The director that runs this script (set by MissionDirector.setup).
var d: MissionDirector = null


## MissionCatalog id.
func mission_id() -> StringName:
	return &""


## Building kinds (Building.asset_kind) the player may place in this mission.
func allowed_buildings() -> Array[StringName]:
	return []


## Spell ids the player owns in this mission. The world jump between two missions is
## story and never a spell in the bar (user spec 2026-12-20).
func allowed_spells() -> Array[StringName]:
	return []


## The spoken lines: line id -> {"speaker": String, "text": String}. The id is also
## the file name of the recording (MissionVoice).
func lines() -> Dictionary:
	return {}


## Puts buildings and units on the map. Returns the cell the camera starts over.
func build_world() -> Vector2i:
	return Vector2i.ZERO


## Called once after build_world: the opening cutscene and the first goals.
func start() -> void:
	pass


## What of this mission goes into the next one (CampaignProgress.set_carry), read once it is
## won: whole numbers by name.
func carry_over() -> Dictionary:
	return {}


## One simulation step (not while a frozen cutscene holds the world).
func tick(_delta: float) -> void:
	pass
