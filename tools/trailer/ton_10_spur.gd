extends "einstellung_10.gd"
# From the standalone render project: godot --headless -s ../tools/trailer/ton_10_spur.gd -- OUTPUT_DIR
func _initialize():
	super._initialize()
	RenderingServer.frame_post_draw.disconnect(capture)
	call_deferred("export_positions")

func export_positions():
	var output=FileAccess.open(outdir.path_join("positionen.json"),FileAccess.WRITE)
	var data={"time":[],"action":[],"eye":[],"right":[],"forward":[],"tornado":[]}
	for key in sound_sources: data[key]=[]
	index=3
	for frame in range(24*DURATION):
		var seconds=frame/24.
		var action_time=keyframe(seconds,1,TIMING)
		pose(seconds)
		data.time.append(seconds)
		data.action.append(action_time)
		data.eye.append(coords(cam.position))
		data.right.append(coords(cam.basis.x))
		data.forward.append(coords(-cam.basis.z))
		data.tornado.append(coords(Ruins.path(action_time)+Vector3(-1.,7.,0)))
		for key in sound_sources:
			var s=sound_sources[key]
			data[key].append(coords(s if s is Vector3 else s.global_position))
	output.store_string(JSON.stringify(data))
	output.close()
	for m in models.values(): m.free()
	quit()

func coords(v:Vector3):
	return [v.x,v.y,v.z]
