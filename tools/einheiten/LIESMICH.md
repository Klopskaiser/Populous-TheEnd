# Fußeinheiten als 3D-Figur: Krieger und Techniker

Seit 2026-12-10. Krieger und Techniker entstehen aus einer gemeinsamen 3D-Figur statt aus dem
Bildgenerator: derselbe Körper mit demselben Lendenschurz wie der Brave, je Einheit andere
Ausrüstung. Figur, Bewegungen und Sheets kommen aus Code (Blender), es wird keine fremde Grafik
geladen. Der Ordner liegt unter `tools\` mit `.gdignore`, Godot importiert hier nichts.

| Datei | Inhalt |
|---|---|
| `einheit_bauen.py` | Blender: Körper, Skelett, Ausrüstung, Bilder, Sheets |
| `bewegung.py` | Haltungen und Clips (von `einheit_bauen.py` geladen), Tabelle `CLIPS` am Ende |
| `vorschau.py` | Python mit Pillow: Sheets vergrößert ansehen, GIF aller Animationen |
| `sheets\warrior`, `sheets\technician` | gerenderte Sheets, Masken und `manifest.json` |
| `bilder\` | Entwürfe, `bilder\vorschau\` die Vorschauen der Sheets |
| `werkbank\<name>.blend` | die Szene zum Ansehen in Blender (aus dem Modus `entwurf`) |

**Vorgaben des Auftraggebers (2026-12-10):** Krieger und Techniker sind derselbe Typ mit anderer
Ausrüstung. Der Lendenschurz ist bei allen gleich und trägt die **Stammesfarbe**. Füße stehen
fest und flach, Zehen leicht nach außen. Vorlage des Kriegers waren vier Bilder aus dem Generator.

**Vorgaben vom 2026-12-11:** Die Leichen sind schräg von der Seite aufgenommen, nicht von oben:
beide in Bauchlage, leicht schräg auf dem Boden, einmal mit dem Kopf links und näher an der
Kamera, einmal mit dem Kopf rechts und etwas weiter weg. Der Flug (Wirbel) sieht aus wie im
Windkanal: die Figur liegt waagerecht mit dem Bauch nach unten in der Luft, ebenfalls schräg von
der Seite gesehen, und dreht sich über die Bilderfolge um ihre Hochachse (keine flache Drehung
in der Bildebene); Arme und Beine bewegen sich leicht, als suche sie das Gleichgewicht. Das
Spiel kippt die Flug-Bilder wie bisher um 90° (ein Zwischenstand, der den Flug aufrecht zeigte,
war ein Missverständnis). Dasselbe gilt für
die Schamanin (`D:\game\gymnastikschuh\einheit_bewegung.mjs`, gerendert mit
`tests\tool_render_unit_sprites.gd`).

## Aufrufe

Der Store-Starter von Blender kehrt sofort zurück und gibt nichts aus. Fertig ist ein Lauf, wenn
in `bau_protokoll_<einheit>_<modus>.txt` die Zeile `fertig` steht; bei einem Fehler stehen dort
der Traceback und `ABBRUCH`. Zwei Läufe nebeneinander gehen (je Einheit einer).

```powershell
$B = "$env:LOCALAPPDATA\Microsoft\WindowsApps\BlenderFoundation.Blender_ppwjx1n5r4v9t\blender-launcher.exe"
```

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- krieger entwurf
```

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- krieger sheets
```

Einheit: `krieger`, `techniker` oder `grundfigur` (nur Körper, Haar, Lendenschurz; nur `entwurf`).
Modus `entwurf` (rund 1 min) schreibt `bilder\<einheit>_entwurf.png` (vier Ansichten der Ruhepose),
`_spielgroesse_x5.png` (acht Blickrichtungen in der Spielzelle, Blau und Rot) und `_ruhe.png`
(A-Pose). Modus `sheets` (rund 2 min je Einheit) schreibt alle Sheets nach `sheets\<ordner>`;
ein drittes Argument rendert nur einzelne (`-- krieger sheets punch,kick`).

Danach ansehen, prüfen, einbauen:

```powershell
python D:\game\Populous-TheEnd\tools\einheiten\vorschau.py D:\game\Populous-TheEnd\tools\einheiten\sheets\warrior D:\game\Populous-TheEnd\tools\einheiten\bilder\vorschau
```

```powershell
python D:\game\Populous-TheEnd\tools\sprites\sheets_pruefen.py D:\game\Populous-TheEnd\tools\einheiten\sheets
```

```powershell
Copy-Item D:\game\Populous-TheEnd\tools\einheiten\sheets\warrior\* D:\game\Populous-TheEnd\assets\units\warrior\
```

(ebenso `technician`), dann im Spiel `--headless --import`. `vorschau.py` nimmt auch einen Ordner
aus `assets\units` (etwa `shaman`); Leichen und Flug zeigt es gedreht, wie sie im Spiel liegen.

## Figur

- **Körper** (`koerper_bauen`): Rumpf, Kopf, Arme, Beine, Füße als Schläuche aus Ringen (Tabellen
  `RUMPF`, `KOPF`, Radien in der Funktion), zu einer Haut verschmolzen und geglättet. 1,75 m bis
  zum Scheitel; der Kopf ist um `KOPF_MASS` (1,15) vergrößert, damit er im Sprite lesbar bleibt.
  Gebaut in der A-Pose (Arme 45° abgespreizt), die Figur schaut nach −Y, links ist +X.
- **Skelett** (`skelett_bauen`): `hips`, `spine`, `chest`, `neck`, `head`, je Seite `shoulder`,
  `upper_arm`, `forearm`, `hand`, `thigh`, `shin`, `foot`, `toe`, dazu `flap_front`/`flap_back`
  für die Lappen des Lendenschurzes. Gewichte des Körpers aus Blender (Bone Heat), Kleidung
  übernimmt sie vom Körper (`Haut.gewichte`), starre Teile hängen an einem Knochen (`starr`).
- **Für alle gleich:** Gesicht, Haar (unter dem Helm enger), Gürtel, Lendenschurz.
- **Krieger:** Helm mit Kamm und Hörnern, Brustpanzer mit gezacktem Saum, Riemen, Schulterfell,
  Rundschild am linken Unterarm, Schwert (Klinge 55 cm) in der rechten Faust.
- **Techniker:** helles Stirnband, dunkle Lederschürze mit Halsband, Armstulpen, Werkzeugtasche
  hinten rechts, Hammer in der rechten Faust. In den Trage-Sheets ist der Hammer weg und ein
  Stamm liegt auf der rechten Schulter (`zeigen` in `CLIPS`).
- Farben stehen in `FARBEN` (sRGB). `STAMMESFARBE = 'tuch'`: dieses Material wird im Farbsheet
  fast weiß (`TUCH_HELL`) und in der Maske weiß; das Spiel multipliziert die Stammesfarbe darauf.

## Bewegungen (`bewegung.py`)

Eine Haltung ist eine Liste von Drehungen je Knochen, gebaut aus `arm()`, `bein()`, `rumpf()`
(was die Stellgrößen bedeuten, steht dort). Die Achsen gelten in der Ruhehaltung, gedreht wird
relativ zum Elternknochen. Ein Clip ist eine Funktion `(figur, einheit, bild, anzahl) -> Pose`;
`figur.folge([(zeit, haltung, kurve), …], t)` blendet zwischen Haltungen.

- **Feste Fußziele** (`fz`, `fuesse`): der Fuß bleibt an seinem Ort, das Bein folgt (das Knie
  beugt sich nach Bedarf). Alle Clips aus dem Stand nutzen das; verlagert sich der Körper
  (`ort`), bleiben die Füße stehen. Gehen, Sitzen, Purzeln, Flug rechnen die Beine direkt.
- **Boden:** nach jeder Haltung wird der tiefste Punkt des Körpers auf den Boden gesetzt
  (`boden=False` für Flug, Leichen, Ertrinken, Sprung). Das Wippen beim Gehen entsteht daraus.
- **Lendenschurz:** die Lappen hängen senkrecht und legen sich auf den Oberschenkel, der nach
  vorn oder hinten geht (`Figur._legen`).
- **Einpassen in die Zelle:** um die Körperachse passen nur 0,65 m in die 64 px breite Zelle.
  Ragt etwas hinaus, verschiebt `Figur._schub` den Körper (bei festen Fußzielen bleiben die Füße
  stehen); das Protokoll nennt die Verschiebung je Bild in cm. Liegt die Figur am Boden, hebt
  `Figur._heben` sie an, bis nichts unter den Zellrand reicht. Ein Schwert oder Hammer darf
  deshalb nie waagerecht gestreckt sein: die Hiebe enden steil nach unten, beim Purzeln liegt das
  Schwert quer vor dem Bauch.

| Sheet | Bilder × fps | Einheit | Inhalt |
|---|---|---|---|
| `stand` | 1 | beide | Ruhepose |
| `idle` | 8 × 6 | beide | Krieger sieht sich um und hebt den Schild; Techniker hebt den Hammer und sieht ihn an |
| `walk` | 8 × 10 | beide | Gehen auf der Stelle |
| `punch` | 8 × 10 (0,8 s) | beide | Hieb mit Schwert bzw. Hammer von der Schulter steil nach unten |
| `kick` | 8 × 10 (0,8 s) | beide | Tritt mit rechts |
| `sit`, `roll`, `drown` | 1, 8 × 8, 4 × 6 | beide | Sitzen, Purzeln, Ertrinken |
| `airborne` | 8 × 8 | beide | eine Zeile: waagerecht mit dem Bauch nach unten, je Bild 45° um die Hochachse weitergedreht, Arme und Beine rudern; liegend schräg von der Seite |
| `dead_back`, `dead_front` | 1, 1 | beide | eine Zeile: Bauchlage, liegend schräg von der Seite; Kopf links und näher bzw. Kopf rechts und weiter weg |
| `attack` | 6 × 6 | Techniker | Hämmern vor sich (Bauen, Reparieren) |
| `jump` | 2 | Techniker | Bild 1 Ruhepose, Bild 2 in der Luft |
| `carry`, `carry_walk` | 1, 8 × 10 | Techniker | Stamm auf der Schulter, stehend und gehend |

**Flug (`art='flug'`):** gerendert wie die Leichen, die Figur liegt aber in der Luft:
`liegen(-45 − 360·i/n, …, mitte=False)` dreht sie je Bild um die Hochachse durch die Hüfte
weiter, die Haltung schließt nach n Bildern. Kamerahöhe `FLUG_HOEHE` = 28° (flacher als bei den
Leichen, sonst passt die Figur der Länge nach nicht in die 64 px, wenn sie zur Kamera zeigt).
`flug_tief` misst vorab alle Bilder aus und legt sie zusammen mittig ins Querbild; das Protokoll
nennt die Lage und die Größe aller Bilder zusammen (Krieger 93 × 61, Techniker 93 × 57 von
96 × 64 px). Der Waffenarm liegt am Körper, nur der andere rudert: mit gestrecktem Schwert passt
die Figur nicht in jede Richtung.

**Leichen (`art='liegt'`):** `liegen(drehung, …)` kippt die Figur auf den Bauch und dreht sie um
die Hochachse (−70: Kopf links und näher, die linke Seite liegt zur Kamera; 110: Kopf rechts und
weiter weg). Gerendert wird quer (96 × 64) mit `LIEGE_HOEHE` = 32° Kamerahöhe und gegen den
Uhrzeigersinn in die Zelle gedreht; das Spiel dreht die Zelle zurück (`UnitRenderer.LIE_ROLL`).
Die Mitte der Figur liegt `LIEGE_TIEF` = 9 px unter der Mittellinie, dort ist im Spiel der
Fußpunkt. Arme liegen in der Bodenebene (`dreh=-85` beugt den Ellbogen zum Kopf statt in den
Boden); der Arm auf der Kameraseite liegt am Körper, sonst reicht er unter den Bildrand.
`udreh=-90` legt den Schild flach, `hand_kipp` das Schwert (−24) und den Hammer (−32) in die
Linie des Unterarms.

## Sheets rendern

Workbench, je Zelle zwei Durchgänge (`aufnehmen_comic`): flache Materialfarben, dazu das Licht
auf Weiß in drei Stufen (Schatten, Grundton, Glanz; Schwellen aus `LICHT_BEZUG`); wo zwei Farben
aneinanderstoßen, eine dunkle Linie. Gerechnet wie `tests\tool_render_unit_sprites.gd`: Kamera
22° über dem Horizont, achtfach gerendert und gemittelt, Alpha hart, 1 px Kontur. Maßstab
`PX_JE_M` = 46: der Krieger ist stehend 80–83 px hoch, der Techniker 78–81 (Feuerkrieger: 84).

Das Protokoll meldet je Sheet die Höhe der Figur und jede Zelle, in der oben oder seitlich
weniger als 2 px frei sind (`ANGESCHNITTEN`).

## Stand und Offenes (2026-12-11)

- Beide Einheiten sind eingebaut (`assets\units\warrior`, `assets\units\technician`).
  `sheets_pruefen.py`: Techniker in Ordnung; Krieger ein Hinweis (`walk`, Rückenansicht 4 % höher
  als die Ruhepose, weil der hintere Fuß zur Kamera hin tiefer reicht).
- Die vier Krieger-Sheets aus dem Generator (`airborne`, `dead_back`, `dead_front`, `sit`) sind
  durch die gerenderten ersetzt; die alten stehen in der Git-Historie.
- Angesehen sind die Sheets als Standbilder und im GIF, **nicht im laufenden Spiel**. Das gilt
  auch für Flug und Leichen vom 2026-12-11. Am Spielcode ist dafür nichts geändert: es kippt
  Leichen und Flug wie bisher um 90°.
- Brave, Feuerkrieger und Prediger kommen weiter aus dem Generator. Die Grundfigur könnte auch
  ihnen fehlende Sheets liefern, sähe aber anders aus als ihre vorhandenen.

## Stolpersteine

- Gleichmäßige Wandstärke (`dicke(..., gleich=True)`) zieht an Schalen mit geglätteten Rändern
  Stacheln. Helm und Brustpanzer nehmen deshalb `gleich=False`.
- Kleidung am Rumpf über `Haut.rumpf` bauen, nicht über die Tabelle `RUMPF`: Brust und Gesäß
  stehen über die Tabelle hinaus und drücken sonst durch.
- `haar_punkt` statt `kopf_punkt` fürs Haar: die Kopftabelle läuft unten ins Kinn, das Nackenhaar
  landete sonst dort.
- Die Fußdrehung `FUSS_AUSSEN` steht an zwei Stellen mit demselben Vorzeichen (Körper und
  Skelett). Am ersten Entwurf zeigten die Zehen nach innen.
- Zum Ansehen einer neuen Haltung reicht ein einzelnes Sheet (`-- krieger sheets punch`, 15 s).
