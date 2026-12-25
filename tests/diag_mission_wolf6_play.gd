extends SceneTree

## Diagnose: Mission I.6 "Der weite Sprung" von einem einfachen Bot gespielt
## (2026-12-24). Kein test_-Praefix, laeuft nicht in der Suite; liefert Zahlen: Dauer der Abschnitte,
## Verluste, Rest am Ende.
##
##   godot --headless -s res://tests/diag_mission_wolf6_play.gd -- seed=1 warriors=30
##   ... -- early=1    (baut nichts und schickt die Krieger gleich zu den Serpentinen)
##   ... -- huts=2     (baut nur so viele Huetten)
##   ... -- trace=1    (was die Harpie in der Schlacht jede Sekunde tut)
##   ... -- wall=100   (hoechstens so viele Sekunden Rechenzeit)

## Der Bot steht in diag_mission_wolf6_bot.gd und wird erst geladen, wenn die Autoloads da sind:
## vorher waeren einige Gebaeudeszenen leer (Kreis aus preloads).

func _initialize() -> void:
	await process_frame
	load("res://tests/diag_mission_wolf6_bot.gd").new().play(self)
	quit(0)
