# Bodentexturen und Wasser-Detailkarte

Hier entstehen `assets\textures\terrain\sand.png`, `grass.png`, `rock.png` und `water.png`.
Das Werkzeug ist ein Godot-Skript, Python wird nicht gebraucht.

```powershell
$GODOT = 'C:\Users\johannes.wutzke\Downloads\Godot_v4.7-stable_win64.exe\Godot_v4.7-stable_win64.exe'
& $GODOT --path D:\game\Populous-TheEnd --headless -s res://tests/tool_terrain_textures.gd
& $GODOT --path D:\game\Populous-TheEnd --headless --import
```

Ohne Argumente liest es `tools\terrain_textures\quelle\` und schreibt nach
`assets\textures\terrain\`. Andere Ordner gehen über `-- <quelle> <ziel>`. Je Bild meldet es
die Naht (Helligkeitssprung über die Kachelgrenze) neben dem Sprung im Bildinneren. Liegen
beide gleich auf, ist die Naht unsichtbar.

## Was mit den Fotos passiert

Die Fotos in `quelle\` stammen aus dem Asset-Paket des Spiels (Download vom 2026-12-05).

1. **Quadratisch zuschneiden.** Der Terrain-Shader kachelt ein Quadrat in Weltkoordinaten,
   ein 3:2-Foto wäre gestreckt.
2. **Auf Zweierpotenz skalieren:** Sand und Fels 512², Gras 1024².
3. **Helligkeitsverlauf herausrechnen.** Die Fotos sind auf einer Seite 10–15 % heller. Bei
   4-m-Kacheln wird daraus ein Schachbrett. Nur die Helligkeit wird angeglichen, der
   Farbton bleibt.
4. **Nahtlos machen.** Das Bild wird mit einer um eine halbe Kachel verschobenen Kopie
   überblendet, erst in x, dann in y. Die Überblendung erhält den Kontrast, damit die
   Mischzone nicht flau wird.

## Wasser

`water.png` ist kein Foto. Es ist eine erzeugte, nahtlose Graustufenkarte (Mittel 0,5) aus
periodischem Gradientenrauschen. Die Farbe des Meeres kommt aus `deep`/`crest` in
`shaders\water.gdshader`, denselben Werten wie beim Wasserfall. Die Karte verändert nur die
Helligkeit. Ein farbiges Bild hier würde wieder multipliziert und das Meer gegen den Wasserfall
verfärben.

Das Foto aus dem Asset-Paket (blau gestrichener Putz, 600×400) wird nicht mehr benutzt.

## Verbrannter Boden, Vulkanwelt

Drei weitere Bilder entstehen ganz ohne Foto (seit 2026-12-10):

- `scorched.png`: verbrannter Boden. Kohlschwarzer Grund, Aschefahnen, feine Risse mit etwas Glut.
- `water_blood.png`: das Meer der Karte Vulkanwelt. Anders als `water.png` ein Farbbild; der
  Wassershader nimmt die Farbe direkt daraus (`tint_tex`), statt sie zu multiplizieren.
- `..\sky\nebula_crimson.png`: lila-roter Sternennebel als Panorama (2048 × 1024). Alle Werte sind
  3D-Rauschen auf der Blickrichtung, darum gibt es keine Naht und keine Stauchung an den Polen. Die
  Sterne selbst zeichnet weiter der Himmelshader.

```powershell
& $GODOT --path D:\game\Populous-TheEnd --headless -s res://tests/tool_terrain_textures.gd -- only=scorched
```

```powershell
& $GODOT --path D:\game\Populous-TheEnd --headless -s res://tests/tool_terrain_textures.gd -- only=vulkanwelt
```

`only=vulkanwelt` braucht etwa 40 s (das Panorama). Danach einmal `--headless --import`.
Ansehen: `tests\diag_fire_look.gd` und `tests\diag_volcano_world_look.gd`, beide ohne `--headless`.

## Prüfen

```powershell
& $GODOT --path D:\game\Populous-TheEnd -s res://tests/diag_terrain_look.gd -- D:\temp\terrain_look
```

Ohne `--headless` starten, es öffnet sich kurz ein Fenster. `bilder\vergleich_vorher_nachher.png`
zeigt den Stand vom 2026-12-05: links vorher, rechts nachher. Die Zeilen sind Küste der
Standardkarte, große Insel und Rand mit Wasserfall. `bilder\kante_vorher_nachher.png` zeigt den
Übergang vom Meer zum Wasserfall aus der Nähe, vor und nach dem Wegfall des weißen Scheins.

## Herkunft

Die drei Fotos sind selbst erzeugt (Angabe des Nutzers vom 2026-12-24).
