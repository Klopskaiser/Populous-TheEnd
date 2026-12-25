extends SceneTree

## Optik-Diagnose (2026-12-22): das Kampagnenmenue als Bilder. Ohne --headless starten:
##   -s res://tests/diag_campaign_look.gd -- <ordner> [all] [open] [howl] [fps] [campaigns] [fuenf]
## Ohne Zusatz: erste Mission. all = alle Welten nacheinander (samt einem Bild aus dem Flug),
## open = alle Missionen freigeschaltet, howl = dazu die Geste der Schamanin, fps = 5 s messen,
## campaigns = von jeder Kampagne die erste Mission und die Geste ihrer Schamanin.
## Der Fortschritt des Spielers bleibt unberuehrt (eigene Datei).

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://"
	CampaignProgress.path = "user://campaign_diag.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CampaignProgress.path))
	CampaignProgress.reset_cache()
	if args.has("open"):
		for i in range(CampaignCatalog.mission_count(ShamanKind.WEREWOLF) - 1):
			CampaignProgress.mark_completed(CampaignCatalog.key(ShamanKind.WEREWOLF, i))
	root.size = Vector2i(1920, 1080)
	var screen: CampaignScreen = CampaignScreen.new()
	root.add_child(screen)
	var t0: int = Time.get_ticks_msec()
	screen.open()
	print("Aufbau: %d ms" % (Time.get_ticks_msec() - t0))
	if args.has("open"):
		screen.select_mission(0)
		await _wait(2.5)
	await _wait(3.4)
	await _shot(out, "kampagne_1")
	if args.has("fps"):
		var frames: int = 0
		var start: int = Time.get_ticks_msec()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		while Time.get_ticks_msec() - start < 5000:
			await process_frame
			frames += 1
		print("Bilder je Sekunde: %.1f" % (frames / 5.0))
	if args.has("howl"):
		screen._stage.play_clip(ShamanStage.CLIP_GESTURE)
		await _wait(2.6)
		await _shot(out, "kampagne_geste")
	if args.has("fuenf"):   # only the fifth world, from three sides
		screen.select_mission(4)
		for i in range(3):
			await _wait(4.5)
			await _shot(out, "kampagne_5_%d" % i)
	if args.has("all"):
		for i in range(1, CampaignCatalog.mission_count(ShamanKind.WEREWOLF)):
			screen.select_mission(i)
			if i == 1:
				await _wait(1.0)
				await _shot(out, "kampagne_flug")
			await _wait(2.8)
			await _shot(out, "kampagne_%d" % (i + 1))
	if args.has("campaigns"):
		for campaign in CampaignCatalog.ORDER:
			screen.open(campaign)
			await _wait(1.5)
			await _shot(out, "kampagne_%s" % campaign)
			screen._stage.play_clip(ShamanStage.CLIP_GESTURE)
			await _wait(2.6)
			await _shot(out, "kampagne_%s_geste" % campaign)
	quit(0)


func _wait(seconds: float) -> void:
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		await process_frame


func _shot(folder: String, file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, file])
	print("Bild: %s/%s.png" % [folder, file])
