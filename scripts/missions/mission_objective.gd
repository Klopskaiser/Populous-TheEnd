class_name MissionObjective extends RefCounted

## One line of the mission's goal display (MissionHud). The mission script creates and
## settles it through MissionDirector (add_objective, complete, fail, set_progress).

enum State { OPEN, DONE, FAILED }

var id: StringName = &""
var text: String = ""
## A side goal: listed apart, never needed for the victory.
var optional: bool = false
var state: State = State.OPEN
## Progress "(2/5)" behind the text; `total` 0 = none.
var count: int = 0
var total: int = 0


func _init(p_id: StringName = &"", p_text: String = "", p_optional: bool = false) -> void:
	id = p_id
	text = p_text
	optional = p_optional


func is_open() -> bool:
	return state == State.OPEN


## The text as the display shows it, without the mark in front.
func label() -> String:
	var out: String = text
	if total > 0:
		out += " (%d/%d)" % [clampi(count, 0, total), total]
	return out


## The mark in front: open, done, failed.
func mark() -> String:
	match state:
		State.DONE:
			return "✔"
		State.FAILED:
			return "✖"
	return "•"
