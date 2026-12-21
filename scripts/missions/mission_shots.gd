class_name MissionShots extends Node

## Picture check of a mission's screen (title card, text box, goal list, cutscene bars);
## nothing for the player. Not headless:
##
##   godot --path . -- mission=wolf_1 mission-shots=<folder> [shot-times=2.5,9,24,40]
##
## saves <folder>/mission_<n>.png at the given seconds of real time and quits after the
## last one. Main adds this node only when the argument is there.

const DEFAULT_TIMES: Array[float] = [2.5, 9.0, 24.0, 40.0]

var folder: String = ""
var times: Array[float] = DEFAULT_TIMES.duplicate()
var _clock: float = 0.0
var _index: int = 0


## The folder from the command line, "" when no pictures are asked for.
static func requested_folder() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("mission-shots="):
			return arg.get_slice("=", 1)
	return ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shot-times="):
			times.clear()
			for part in arg.get_slice("=", 1).split(","):
				times.append(float(part))


func _process(delta: float) -> void:
	_clock += delta / maxf(Engine.time_scale, 0.001)
	if _index >= times.size() or _clock < times[_index]:
		return
	await RenderingServer.frame_post_draw
	var path: String = "%s/mission_%d.png" % [folder, _index + 1]
	var err: Error = get_viewport().get_texture().get_image().save_png(path)
	print("Missionsbild %s: %s" % [path, "ok" if err == OK else "Fehler %d" % err])
	_index += 1
	if _index >= times.size():
		get_tree().quit()
