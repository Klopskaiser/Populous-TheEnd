# Platzhalterstimmen der Missionen

Die Missionen spielen je Textzeile eine Datei ab (`MissionVoice`):
`assets/audio/voice/<mission>/<zeile>.ogg`, `.wav` oder `.mp3`. Solange es keine echten Aufnahmen
gibt, sprechen die deutschen Windows-Stimmen die Zeilen einmal vorab als `.mp3` ein. Im laufenden
Spiel wird die Systemstimme nicht benutzt: der Windows-Sprachtreiber von Godot 4.7 kann das Spiel
für immer anhalten (Fehlermeldung vom 2026-12-23, `plans/PROGRESS.md`).

Nach neuen oder geänderten Zeilen in `lines()` eines Missionsskripts, im Projektordner:

```powershell
powershell -ExecutionPolicy Bypass -File tools\stimmen\stimmen_erzeugen.ps1 -Godot <Godot-Exe>
```

Danach einmal `--headless --import`.

- Neu gesprochen werden nur neue und geänderte Zeilen (`stand.json` merkt sich Stimme, Tonhöhe und
  Text). Liegt eine echte Aufnahme als `.ogg` oder `.wav` da, wird die Zeile übersprungen; die
  `.ogg` und `.wav` gehen im Spiel vor.
- Welche Stimme und Tonhöhe ein Sprecher bekommt, steht oben in `zeilen.gd`. Gebraucht werden die
  Windows-Stimmen Katja, Hedda und Stefan (Sprachpaket Deutsch).
- Die Dateien sind Platzhalter zum Entwickeln. Vor einer Veröffentlichung durch eigene Aufnahmen
  ersetzen oder die Nutzungsrechte der Windows-Stimmen klären.
