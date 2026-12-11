# Gebäude- und Baummodelle bauen (alle Gebäude des Spiels; Tanne, Laubbaum, Bambus, Palme; Feldsteine)

Die Modelle entstehen komplett aus Code: Formen **und** Texturen rechnet `gebaeude_bauen.py`
in Blender selbst aus (Rauschen, Voronoi, eigene Stammeszeichen). Es wird keine fremde Grafik
geladen. Der Ordner liegt unter `tools\` mit einer `.gdignore`, Godot importiert hier nichts.

| | |
|---|---|
| Skript | `gebaeude_bauen.py` (Blender; Maße stehen in den Funktionen `ramme()`, `turm()`, `ritual()`, Materialien in `MATERIAL`) |
| Ausgang | `assets\models\buildings\fireram_workshop.glb`, `watchtower.glb`, `ritual_chamber.glb`, `wood_depot.glb`, dazu die Dorfgebäude aus `modelle\*.py` (Abschnitt „Dorfgebäude“); `assets\models\trees\tree.glb`, `tree_leaf.glb`, `tree_bamboo.glb`, `tree_palm.glb`; `assets\models\decor\stones.glb`; je Modell bei Bedarf `<modell>_skelett.json` und `<modell>_effekte.json` |
| Texturen | `texturen\*.png`, **64 px**, kachelbar (gerechnet auf 256 px und gemittelt, `TEX_PX`); dieselben Bytes stecken in den GLBs. `stamm_*_maske.png` = gemalte Fläche des Zeichens (nur zur Kontrolle, das Spiel braucht sie nicht) |
| Protokoll | `bau_protokoll.txt` (Maße, Dreiecke, Materialien, Dateigröße; Fehler als Traceback) |
| Prüfbilder | `bilder\` (aus `tests\diag_building_models.gd`) |

## Bauen

Der Store-Starter von Blender kehrt sofort zurück und gibt nichts aus; fertig ist der Lauf,
wenn im Protokoll `fertig` steht (gut 30 s für alle drei).

```powershell
& "$env:LOCALAPPDATA\Microsoft\WindowsApps\BlenderFoundation.Blender_ppwjx1n5r4v9t\blender-launcher.exe" --background --factory-startup --python D:\game\Populous-TheEnd\tools\gebaeude\gebaeude_bauen.py -- alle
```

Statt `alle` geht `ramme`, `turm`, `ritual`, `stapel`, `tanne`, `laub`, `bambus`, `palme`, `steine`
oder die Gruppen `gebaeude`, `baeume` und `deko`. Ein zweites Argument ist ein Ordner für
Vorschaubilder aus Blender (Workbench, ohne Leuchten; ein 1,44 m hoher Pfahl als Maßstab).

Danach importieren und im Spiel-Renderer ansehen (ohne `--headless`, ein Fenster öffnet sich kurz):

```powershell
& $GODOT --path D:\game\Populous-TheEnd --headless --import
```

```powershell
& $GODOT --path D:\game\Populous-TheEnd -s res://tests/diag_building_models.gd -- D:\game\Populous-TheEnd\tools\gebaeude\bilder
```

Die Diagnose stellt die echten Gebäudeszenen fertig gebaut auf: vorn Stamm 0 (blau), dahinter
Stamm 1 (rot, Werkstatt nach Osten gedreht), gelbe 1,44-m-Pfähle als Einheitengröße, zwei davon
auf den Besatzungsplätzen des Turms. Die Bilder 6–10 zeigen die Stammeszeichen aus der Nähe
(Werkstatt, Turm, Ritualkammer in Blau, Turm und Ritualkammer in Rot). `11_standard_sued`,
`12_standard_ost` und `13_standard_nord` zeigen die Standardzoomstufe des Spiels (Boom 45) aus
drei Kamerarichtungen, jeweils mit einem dreifach vergrößerten `_ausschnitt`. Daran wird geprüft,
ob die Stammesfarbe aus jeder Drehung zu erkennen ist. `14_bruestung` und `15_first` zeigen den
Anstrich aus der Nähe.

## Innenskelett (Bau- und Zerstörungsstufen)

Seit 2026-12-07 (Nutzervorgabe, Pilot **Feuerrammenwerkstatt**) kann eine Bau-Funktion ein
**Innenskelett** mitliefern: Balken, die knapp innerhalb der Hülle die Form des Gebäudes
nachbilden. Das Spiel zeigt es, wenn die Hülle kachelweise abfällt (Zerstörung) oder noch nicht
steht (Bau), und ersetzt damit Außengerüst und Würfel-Löcher (`scripts/buildings/building_skeleton.gd`,
Stufen in `docs/game_spec.md` §5 „Innenskelett“).

- In der Bau-Funktion ein `Skelett()` füllen (`balken_neu(a, b)`, `kette([...])`, Blender-Koordinaten)
  und unter dem Modellnamen in `SKELETTE` ablegen (Beispiel am Ende von `ramme()`).
- `skelett_schreiben()` legt das **obere Drittel** fest (nach Oberkante, bei Gleichstand fester
  Würfel), prüft, dass **kein Balken schwebt** (voll und in Stufe 3; sonst bricht der Lauf mit
  Traceback ab), und schreibt `assets\models\buildings\<modell>_skelett.json` (Spielkoordinaten).
  Das Protokoll nennt Balkenzahl und wie viele in Stufe 3 fallen.
- Pfosten **je Geschoss teilen** (Schwelle → Riegel → Rähm) und Sparren in Stücke: dann bleibt
  beim Abbau von oben alles getragen, und vom Dach stehen in Stufe 3 noch ein paar Stümpfe.
- Balkenstärke `SKELETT_D` = 0,15 m; dünner flimmert bei Standardzoom. Die Balken nehmen das
  Material `balken` des Modells.
- Das GLB selbst ändert sich dadurch nicht (die Werkstatt hat weiter 341 Dreiecke).
- Prüfen: `tests\diag_building_decay.gd -- <ordner> <art>` (ohne `--headless`, Bilder z. B. nach
  `bilder_zerfall\`): Baustufen, Zerstörungsstufen von vorn und hinten, Nahaufnahmen, Standardzoom,
  Splitter im Flug und am Boden. Arten: `fireram`, `watchtower`, `ritual` und seit 2026-12-10 alle
  Dorfgebäude (`hut`, `hut1` … `hut4`, `warrior_camp`, `firewarrior_camp`, `temple`, `forester`,
  `workshop`, `airship_wharf`, `reincarnation`, `training_hall`); der Abstand richtet sich nach dem
  Footprint. Hütten werden nur in Stufe 0 gebaut, für `hut1` … `hut4` zeigt die Bau-Reihe die
  Stufen deshalb direkt am Skelett.
- **Werkbank** (seit 2026-12-10): Hat ein Modell ein Skelett, prüft der Lauf es zusätzlich
  (`skelett_pruefen`, nur Warnungen im Protokoll): „draußen“ = Balkenpunkte, von denen weniger als
  sechs von neun Strahlen die Hülle treffen (in offenen Hallen auch harmlos), „zu nah“ = die
  Balkenkante steckt in der Hülle (harmlos, wenn in einem dickeren Hüllenpfosten). Die Werkstatt
  hat 0 draußen und 10 zu nah (Eckpfosten). Dazu Bilder `<auftrag>_skelett_vorn`, `_hinten`,
  `_oben` (Hülle durchscheinend, Balken der Stufe 3 orange) und `_skelett_stufe3` (was stehen
  bleibt).

Werkstatt: 102 Balken, in Stufe 3 fallen 34 (Dach, First, Kuppelrippen, bis auf drei Sparrenstümpfe).
Wachturm (seit 2026-12-07, Nutzer: Holzgerüst innen passt, „Balken reichen“): 59 Balken, sechs
Pfostenketten über die Geschossebenen, Ringe, drei Treppen-Diagonalen, Streben zum Deck; in Stufe 3
fallen 20 (Deck und oberstes Geschoss). Die Holzstation hat keins (Nutzervorgabe).

**Steinkreis (Ritualkammer):** keine Balken. `ritual()` gibt jeden Menhir (`stein_<grad>`) und die
`stele` als **eigenes Objekt** zurück (GLB mit mehreren Knoten, zusammen weiter 404 Dreiecke) und
trägt in `STEINKREISE` die Fallreihenfolge `STEIN_FOLGE` ein. `steinkreis_schreiben()` schreibt
`ritual_chamber_skelett.json` mit `"huelle_zerfaellt": false`, `weg_je_stufe` (Zerstörung 0–3:
0/2/4/6 Steine weg) und `weg_beim_bau` (Baustufe 1–4: 6/4/2/1). Die Plattform bleibt ganz; die
Spirale sitzt auf drei Steinen und dem Bodenring (vier `stamm_spirale`-Flächen).
Seit 2026-12-10 darf `STEINKREISE[modell]` auch ein Wörterbuch sein: `{'folge': [...],
'weg_je_stufe': [4 Zahlen], 'weg_beim_bau': [4 Zahlen]}`; die Liste allein nimmt die Zahlen der
Ritualkammer.

### Skelette der Dorfgebäude (seit 2026-12-10)

Jedes Modul legt sein Skelett am Ende der Bau-Funktion an (Nutzerauftrag: Zerstörungsmodelle für
alle übrigen Gebäude). Kleinkram (Fässer, Beete, Zäune, Stapel, Werkbank, Amboss, Übungspfahl)
bekommt keine Balken und zerfällt mit der Hülle. Ablauf wie bei den Modellen: ein Agent je Modul
auf eigener Werkbank, dann eine unabhängige Prüfung (sie fand und behob Diagonalbalken quer durch
Hütte 4, Palisadenriegel durch die Kasernenwand und frei endende Querfirste der Werkstatt).

| Modell | Balken (Stufe 3 weg) | Prüfung draußen / zu nah | Was nachgebildet ist |
|---|---|---|---|
| `hut` … `hut4` | 32 (11), 40 (14), 39 (13), 53 (18), 59 (20) | 0 / 0, nur `hut4` 11 zu nah (Laterne, Turmschaft, Kaminfuß, verdeckt) | je Stufe eigene Form: Pfostenkranz mit Kegelsparren, Oval mit Vordach, Langhaus, Fachwerkhaus mit Zwerchgiebel, Kreuzdach mit Kehlsparren, Dachreiter und Turmmast |
| `warrior_camp` | 111 (37) | 0 / 4 | Mannschaftshütte, Wehrturm (Pfosten, Achteckringe, Kegelrippen), Palisadenpfosten mit Riegel auf der Innenlinie, Torpfosten mit Sturz |
| `firewarrior_camp` | 108 (36) | 0 / 6 | Achteck-Pfostenkranz, Ringdach- und Zeltdachrippen, Trommel, Torhaus |
| `temple` | 107 (36) | 6 / 11 (Traufring unter dem offenen Überstand, Sparrenschwänze, verdeckt) | Zwölfeck-Pfostenkranz, Traufring, Glockensparren, Laterne, Vorbaubogen |
| `forester` | 35 (12) | 0 / 0 | Blockhütte: Schwellen, Eckpfosten, Rähm, Sparrenpaare, First |
| `workshop` | 104 (35) | 0 / 7 | Halle mit Bindungen, Quergiebel von Torhaus und Zwerchgiebel bis zum Hallensparren |
| `airship_wharf` | 90 (30) | 0 / 19 (Helling-Pfosten durchs Deck, Streben in den Hüllenstreben) | Schuppen, Helling-Unterbau mit Ringen, Streben zur Gondel, Kranmast mit Ausleger |
| `training_hall` | 62 (21) | 0 / 0 | Halle mit Bindungen, Sparren, First; Schornstein ohne Balken |
| `reincarnation_site` | Steinkreis | – | vier Zähne als eigene Knoten (`zahn_225`, `zahn_315`, `zahn_45`, `zahn_135`, in dieser Reihenfolge weg), Zerstörung 0/1/2/3, Bau 4/3/2/1 weg; Schale bleibt; zusammen weiter 268 Dreiecke |

## Arbeitseffekte (seit 2026-12-11)

Ein Gebäude raucht, sprüht Funken oder leuchtet, solange es besetzt ist und arbeitet
(`Building.is_working()`, Tabelle in `docs/game_spec.md` §5 „Arbeitseffekte der Gebäude“). Am Modell
ändert sich dafür nichts: die Bau-Funktion meldet nur, **wo** ein Effekt entsteht, und das Spiel
zeichnet ihn selbst (`scripts/buildings/building_work_fx.gd`).

```python
kamin(b, 0.95, 0.80, 3.30, 4.75)
effekt('hut3', 'rauch', (0.95, 0.80, 4.75), staerke=0.85)
```

- `effekt(modell, art, ort, staerke=1.0, farbe=None)`: `modell` ist der Dateiname ohne `.glb`, `ort`
  in Blender-Koordinaten. Der Aufruf steht neben dem Bauteil, zu dem er gehört; verschiebt man den
  Schornstein, wandert der Rauch mit. `trafo()` wirkt auf `effekt()` nicht, der Ort ist immer
  absolut.
- Arten: `rauch` (Schornstein, Rauchloch), `funken` (Amboss, Feuerschale; in Stößen), `flamme`
  (Feuerschale, Becken), `staub` (Sägestaub, Übungsplatz; in Stößen), `licht` (Lichtpunkte,
  braucht `farbe`), `blatt` (Blätter über einem Beet). `farbe=(r, g, b)` ersetzt die Farbe der
  Art, zum Beispiel weißer Dampf als `rauch`.
- `staerke` skaliert Größe und Steighöhe. 1,0 ist der Schornstein der Ausbildungshalle (Rauch
  steigt gut 3 m), Hütten liegen bei 0,7 bis 0,9, die große Feuerschale des Feuertempels bei 2,0.
- Der Lauf schreibt `assets\models\buildings\<modell>_effekte.json` (Spielkoordinaten) und nennt
  Zahl und Arten im Protokoll. Ein Modell ohne `effekt()` bekommt keine Datei und im Spiel keine
  Effekte: Wachturm, Holzstation und Reinkarnationsstätte bleiben so (Nutzervorgabe).
- Aussehen der Arten (Farbe, Größe, Lebensdauer, Zahl der Partikel) steht im Spiel in
  `BuildingWorkFx.KINDS`, nicht hier.
- Prüfen: `tests\diag_village_models.gd -- <ordner> arbeit` (ohne `--headless`, Bilder z. B. nach
  `bilder_arbeit\`) schaltet alle Effekte ein und wartet sechs Sekunden, bis die Rauchsäulen
  stehen. Maßgeblich ist der Standardzoom (`4_standard_sued_ausschnitt_*`): die erste Fassung des
  Rauchs war dort kaum zu sehen.

## Holzstation

Seit 2026-12-06 hat auch die Holzstation (`holzstation()` → `wood_depot.glb`, Footprint 1 × 1)
ein eigenes Modell statt Platzhalterbalken und Ersatzflagge. Ihr Vorrat sind echte
Holzstapel-Sprites des Spiels auf vier Plätzen bei ±0,28 m und seit 2026-12-06 einem fünften in der Mitte (`WoodDepot._pile_slot_pos`, 25 Holz). Das
Modell ist deshalb eine **offene Holzlege ohne Dach**: vier Pfosten mit Riegeln, hinten eine
Wand aus drei liegenden Stämmen (Hirnholz an den Enden, `hirnholz`), zwei Schwellen, darunter
ein unregelmäßiger Fleck aus Spänen (`spaene`, Grund nahe am Sand der Karte); Hackklotz und Axt
vorn rechts sind seit 2026-12-06 auf Nutzerwunsch entfernt. Farbmarker: bemalte Pfostenkappen
(`stamm_pfosten`) und ein kleines Schild mit drei Stammenden (`stamm_stapel`) an der Querlatte,
vorn und hinten. 214 Dreiecke. Prüfbilder `16_holzstation` und `17_holzstation_ost` (voll mit
25 Holz neben einer leeren), `18_holzstapel` (lose Stapel mit 1 bis 5 Holz auf je einer 1-m-Kachel).
Die Stapel selbst zeichnet das Spiel (`scripts/core/wood_pile.gd`), nicht dieses Skript.

## Bäume

Seit 2026-12-06 baut dasselbe Skript auch die drei Bäume (`tanne()`, `laubbaum()`, `bambus()`
→ `assets\models\trees\tree.glb`, `tree_leaf.glb`, `tree_bamboo.glb`), mit eigenen Texturen
`rinde`, `nadeln`, `laub`, `bambus`, `bambusblatt`. Sie ersetzen die alten Bäume aus dem
Download (`tx`-Kacheln mit bunten Markierungspixeln in den Ecken, am Modell helle Punkte).

- Ursprung am Fuß des Stamms; das Spiel skaliert je Wachstumsstufe
  (`Balance.TREE_TYPE_PARAMS.stage_scales`), Größe wie die alten: Tanne 2,2 m hoch, Laubbaum
  2,5 m hoch und gut 2,5 m breit, Bambus 1,95 m hoch und gut 1,3 m breit.
- Nutzervorgaben 2026-12-06: Low-Poly bleibt (Tanne 80, Bambus 88, Laubbaum 116 Dreiecke),
  Bambus schmaler, Tanne mit dickerem Stamm, Laubkrone weniger regelmäßig. Nachgebessert:
  Laubkrone mit 11 statt 9 Ecken je Ring und weniger Würfeln (rund 20 % mehr Dreiecke, „nicht
  ganz so kantig und unruhig“), `laub` im Ton der alten Bäume: warmes Oliv, geschwungene dunkle
  Furchen zwischen den Büscheln, feines Korn statt weicher runder Lichtflecken. Die Krone (`krone()`) setzt jeden Ring einen
  halben Schritt versetzt, würfelt Radius und Höhe jeder Ecke (`rauh`, `z_rauh`) und lässt die
  Unterkante in Lappen hängen (`lappen`).
- Prüfen: `tests\diag_tree_models.gd` (Bilder nach `bilder_baeume\`): alle Wachstumsstufen,
  ein Hain je Art, Nahaufnahmen, Standardzoom.
- **Palme** (seit 2026-12-11, `palme()` → `tree_palm.glb`, Texturen `palmstamm`, `palmwedel`,
  `kokos`): 2,75 m hoch, 154 Dreiecke. Der Stamm ist aus Ringen entlang einer gebogenen Achse
  gebaut, die acht Wedel sind in der Mittelrippe gefaltete Streifen (abwechselnd lang und hängend,
  kurz und steil), darunter drei Kokosnüsse. Im Spiel wächst sie nur auf Sand.
- **Größe im Spiel**: seit 2026-12-11 skaliert das Spiel ausgewachsene Bäume auf das Doppelte
  (`Balance.TREE_FULL_SCALE`; Bambus nur auf das 1,5-Fache), den Laubbaum dabei in der Breite auf 75 %. Die Modelle bleiben in
  der gebauten Größe; wer die Proportion ändern will, ändert sie hier und nicht über die Skalierung.
- **Einzeln bauen, ohne das Projekt anzufassen**: `bash tools/gebaeude/werkbank_bauen.sh kern baeume`
  (oder `kern deko`) baut nach `werkbank\kern\`; die GLBs von dort nach `assets\models\` kopieren.
  So stört der Lauf keinen zweiten, der gerade Gebäude baut.
- **Startwerte der Texturen** stehen fest in `SAAT_REIHE`. Neue Texturen hinten anhängen,
  sonst würfeln sich alle anderen neu aus.

## Bodendeko: Feldsteine (seit 2026-12-11)

`steine()` baut drei Feldsteine (`stone_1` bis `stone_3`, 25–30 Dreiecke, Textur `kiesel`) in eine
Datei `assets\models\decor\stones.glb`. Das Spiel liest nur die drei Netze und streut sie als
MultiMesh (`scripts/core/ground_decor.gd`); die Lage der Knoten in der Datei dient nur der Vorschau.
Ursprung am Boden, der Stein reicht 8 cm darunter, damit er an Hängen nicht schwebt. Gras und Dünen
der Bodendeko entstehen im Spiel (Shader), nicht hier. Prüfbilder:
`tests\diag_ground_decor_look.gd -- <ordner>`.

## Module: ein Gebäude je Datei (seit 2026-12-09)

Weitere Gebäude liegen als `modelle\<modul>.py` neben dem Kern. Ein Modul holt sich den
Baukasten mit `from gebaeude_bauen import *` (Namen mit Unterstrich über
`import gebaeude_bauen as G`, z. B. `G._basis`, `G._farbe_auf`) und meldet an, was es mitbringt:

```python
from gebaeude_bauen import *
import gebaeude_bauen as G

def zeichen_baum():                       # bool-Feld über ZX, ZY (-1..1, y nach oben)
    return (np.abs(ZX) < 0.08) & (ZY < 0.1) & (ZY > -0.6) | ((ZX ** 2 + (ZY - 0.25) ** 2) < 0.16)

zeichen_neu('stamm_baum', zeichen_baum)   # Rundschild, Material heißt wie das Zeichen
textur_neu('foersterei_beet', lambda rng: tex_lehm(rng) * 0.6, kachel_m=1.0)

def foersterei():
    b = Bau()
    wand(b, [(-0.8, -1.8), (0.8, -1.8), (0.8, 1.8), (-0.8, 1.8), (-0.8, -1.8)], 0.0, 1.4, 'fachwerk', v_fit=True)
    dach_first(b, [(0.0, 2.3), (1.0, 1.3)], -1.95, 1.95, mat='moos')      # First trägt stamm_dach
    scheibe(b, (0, -1.83, 1.0), 0.3, 'stamm_baum', (0, -1, 0), seg=10, uv_rund=True)
    return b.objekt('forester')

auftrag_neu('foersterei', 'buildings/forester.glb', foersterei, footprint=(2, 4))
```

- Anmelden: `textur_neu`, `material_neu`, `zeichen_neu`, `anstrich_neu`, `auftrag_neu`. Namen
  sind einmalig; eigene Texturen heißen `<modul>_…`, eigene Anstriche `stamm_<modul>_…`.
  Startwerte kommen aus dem Namen, die Reihenfolge der Module ist egal.
- Gemeinsame Texturen für alle: `stein lehm fachwerk bretter balken stroh schindel moos platten
  fels eisen dunkel glut flechtwerk tuch rinde hirnholz spaene` und die Anstriche `stamm_dach`
  (Strohkappe mit Bogenlinie), `stamm_pfosten` (bemaltes Holz), `stamm_bruestung` (Bretter mit
  Farbklecksen).
- Dächer: `dach_rund` (Kegel, Zelt, Kuppel) und `dach_first` (Satteldach) legen das oberste
  Stück als `stamm_dach` an; so tragen alle Dächer denselben dezenten Anstrich wie der
  Werkstattfirst.
- Der Lauf ohne Werkbank (`-- alle`, `-- gebaeude` oder ein Kurzname) lädt alle Module und
  schreibt ins Projekt. Ein kaputtes Modul bricht ihn mit Traceback ab.

### Werkbank

```powershell
bash tools/gebaeude/werkbank_bauen.sh foersterei
```

baut nur dieses Modul nach `werkbank\foersterei\` (Texturen, GLB, Protokoll, Bilder), wartet
auf Blender und gibt das Protokoll aus. Mehrere Aufrufe dürfen nebeneinander laufen, es
arbeiten höchstens drei Blender gleichzeitig. `werkbank_bauen.sh kern` baut den Kern ohne
Module. Die Bilder zeigen die Stammesfarbe wie das Spiel (`vorn`, `hinten`, `spiel` blau,
`seite_rot` rot), den Footprint als Linie am Boden und in `zoom_sued` / `zoom_nord` die
Pixelgröße des Standardzooms, vierfach vergrößert. `werkbank\` ist nicht im Repo.

## Dorfgebäude (Module, seit 2026-12-09)

Alle Gebäude, die bis dahin Platzhalter hatten, sind Module. Die Download-Modelle des Nutzers
waren nur Vorlage für Rolle und Größe (Bilder davon: `werkbank/vorlage/`, nicht im Repo).

| Modul | Modell(e) | Footprint | Dreiecke | Zeichen | Eigene Texturen |
|---|---|---|---|---|---|
| `huette` | `hut.glb`, `hut1` … `hut4` | 4 × 4 | 196 / 226 / 248 / 195 / 259 | `stamm_huette` (Dachwinkel über Punkt) | `huette_tuer`, `huette_fenster` |
| `kaserne` | `warrior_camp.glb` | 5 × 5 | 382 | `stamm_axt` | `kaserne_palisade` |
| `feuertempel` | `firewarrior_camp.glb` | 8 × 8 | 391 | `stamm_feuerschale` | – (`feuertempel_fachwerk` = Material auf `fachwerk`) |
| `tempel` | `temple.glb` | 6 × 6 | 383 | `stamm_sonne` | – |
| `foersterei` | `forester.glb` | 2 × 4 | 274 | `stamm_baum` | `foersterei_block`, `foersterei_beet` |
| `werkstatt` | `workshop.glb` | 7 × 4 | 422 | `stamm_rad` | `werkstatt_rad` |
| `werft` | `airship_wharf.glb` | 8 × 8 | 530 | `stamm_ballon` | – |
| `reinkarnation` | `reincarnation_site.glb` | 3 × 3 | 268 | `stamm_mond` | `reinkarnation_licht` (leuchtet 0,30), `reinkarnation_zahn`, Anstrich `stamm_reinkarnation_rand` |
| `halle` | `training_hall.glb` | 4 × 4 | 367 | `stamm_hammer` | – |

- Hütte: der Grundriss wächst nicht (Wände höchstens ±1,85 m, Braves stehen an der Grenze), nur
  die Höhe; Silhouetten: Kegel, Kegel mit Haube und Vordach, steiles Langhaus mit Giebelhörnern,
  Fachwerkhaus mit Zwerchgiebel, Wohnpalast mit Kreuzdach, Dachreiter und Ecktürmchen (höchstens
  4,85 m, damit sie Tempel und Feuertempel nicht überragt).
- Reinkarnationsstätte: vier gebogene Steinzähne um eine leuchtende Schale, bewusst ohne Mauer und
  Stele, damit sie nicht wie die Ritualkammer aussieht. Füße reichen 0,25 m unter den Ursprung, weil
  der Boden vor dem Einebnen schräg sein kann.
- Werft: das fertige Luftschiff erscheint auf der Eingangszelle vor dem Footprint; vorn in der Mitte
  bleibt alles frei. Das halbfertige Schiff auf dem Deck steht immer da (nicht an die Produktion gekoppelt).
- **Zweites Produkt am Modell (seit 2026-12-11, Kombiwerkstätten):** Die Werkstatt baut auch
  Feuerrammen, die Werft auch Bolzenwerfer; beide Modelle zeigen das jetzt.
  - Werkstatt: hinten links eine gemauerte Esse im Dach (`esse()`, dunkler Schlund, endet bei
    4,30 m unter der Infoleiste, steht zwischen zwei Bindungen des Skeletts). Im Hof vorn eine
    aufgebockte Feuerramme im Bau, quer zur Kamera: Bohlenrumpf als liegendes Sechseck, eiserner
    Wolfskopf als stumpfer Kegel mit zwei Ohren, noch ohne Räder. Das halbfertige Katapult steht
    dahinter (es ist hoch genug, die Ramme nicht). Entfallen sind der Kantholzstapel und das
    liegende Rad; 422 statt 396 Dreiecke.
  - Werft: vorn links ein Bolzenwerfer im Bau, 1,2-fach: Lafette ohne Räder, Schaft, Bogen als
    flaches V zur Kamera, hinten der schwarze Dampfkessel. Das Trockengestell steht dafür mit
    einer statt zwei Tuchbahnen hinter der Helling, die Tuchrolle daneben; der Bretterstapel
    hinten rechts ist entfallen. 530 statt 499 Dreiecke. Hinten rechts stand der Bolzenwerfer
    zuerst und war aus der Standardkamera hinter Kran und Hülle kaum zu sehen.
  - Esse, Ramme und Bolzenwerfer haben keine Balken im Skelett, sie zerfallen mit der Hülle.
- Ablauf war: ein Agent je Gebäude auf eigener Werkbank, unabhängige Prüfung, Nacharbeit,
  Stilabgleich aller Gebäude nebeneinander (Palette, Höhenstaffelung, Zahl der Schilde, Dachsprache:
  auf Schindeln `first_m` 0,32, sonst bleibt ein Strohband stehen).
- Prüfen im Spiel: `tests\diag_village_models.gd` (ohne `--headless`), Bilder z. B. nach
  `bilder_dorf\`: ganzes Dorf blau/rot, alle Hüttenstufen, Nahaufnahmen vorn/hinten, Standardzoom
  aus Süd, Ost, Nord mit vergrößerten Ausschnitten.
- Nutzervorgaben 2026-12-10: **Schornsteine tragen keine Glut** (Schlund `dunkel`; Glut im Schlot
  sah aus wie Lava, gilt auch für die Esse der Feuerrammenwerkstatt; Feuerlöcher, Feuerschalen
  und Laternen leuchten weiter). **Keine Bäume auf dem Dach der Försterei** (die Bäumchen des
  Platzhalters waren ein Debug-Merkmal). **Ausbildungshalle:** vorn links ein Steinpodest mit dem
  heiligen Hammer (`hammerpodest()`, Wickel am Stiel in Stammesfarbe) statt des Schleifsteins; sie
  soll nach Lehr- und Weihestätte aussehen, nicht nach Rüstungsschmiede. **Reinkarnationsstätte
  ohne Bodenfleck:** kein Moos oder Gras am Modell, Zähne und Schale stehen direkt im Gelände,
  damit sie auf Sand, Gras und Fels gleich gut passt.
- Innenskelett: seit 2026-12-10 haben alle Dorfgebäude eins (Abschnitt „Innenskelett“, Tabelle
  „Skelette der Dorfgebäude“).

## Vertrag mit dem Spiel

- Meter, Ursprung am Boden in der Mitte des Footprints, Eingang +Z (in Blender: −Y, Z oben).
- Footprints aus `balance.gd`: Werkstatt **3 × 6** (schmale Front), Turm 2 × 2, Ritualkammer 3 × 3.
  Zierteile dürfen etwas überstehen (Rammbock vorn 0,44 m, Turmdeck 0,04 m), wie bei den alten Modellen.
- **Kein `Flag`:** das Stammeszeichen ist der Farbmarker (Nutzervorgabe 2026-12-06). Ein Modell
  mit `stamm_`-Material bekommt vom Spiel auch keine Ersatzflagge. Wimpel, Banner und Altartuch
  der ersten Fassung sind deshalb samt Stangen entfernt.
- Turm: Deck-Oberkante 4,75 m (`Watchtower.PLATFORM_STAND_Y`), Besatzung bei x = ±0,45 m. Das Deck
  bleibt deshalb offen (Bretterbrüstung 0,45 m, Pfosten 0,68 m, kein Dach).
- Materialien `stamm_flamme`, `stamm_auge`, `stamm_spirale`, `stamm_stapel`: Rundschild mit Eisenrand, die Fläche
  hell bemalt, das Zeichen als dunkles Holz ausgespart, dazu ein heller Ring (`tex_zeichen`). Die
  ganze Fläche wird so zur Stammesfarbe; ein heller Ring mit hellem Zeichen auf dunklem Holz war
  bei Standardzoom nur ein paar Pixel groß.
- **Wo die Schilde sitzen** (die Kamera dreht sich mit Q/E, also aus mehreren Richtungen):
  Werkstatt groß am Giebel, an der Apsis und an beiden Langseiten; Turm am Schaft und viermal außen
  an der Brüstung; Ritualkammer auf beiden Seiten der Stele und an zwei Menhiren. Ein Schild kostet
  8 Dreiecke.
- **Anstrich in Stammesfarbe** (Nutzervorgabe 2026-12-06, nach dem Vorbild alter Hüttendächer
  mit farbiger Spitze): `stamm_dach` = oberstes Dachband der Werkstatt samt Kuppelspitze
  (`tex_anstrich_dach`). Vorbild ist die alte Katapultwerkstatt: eine dunkle, geschnürte
  Strohkappe am First (`FIRST_KAPPE`, je Seite gut 0,2 m), gesäumt von einer schmalen
  Bogenlinie (`FIRST_ZACKEN` Bögen je Kachel); nur diese Linie ist bemalt. Den ersten,
  voll bemalten 0,3-m-Streifen fand der Nutzer „viel zu sehr on the nose“ (2026-12-06).
  `stamm_bruestung` = Turmbrüstung
  mit ein paar Farbklecksen, nicht voll bemalt (`tex_anstrich_bruestung`). Die Ritualkammer trägt
  das Spiralzeichen auf der Altarstufe; um die Trommel bleibt davon ein farbiger Ring sichtbar.
  Große Zusatzzeichen auf Deckboden, Dachflanken und Altarplatte hat der Nutzer als zu heftig
  verworfen.
- Das Spiel färbt jedes Material mit dem Präfix `stamm_` in der Stammesfarbe
  (`Building.tint_emblem_surfaces`, `shaders/tribe_emblem.gdshader`). Die Maske kommt aus der
  Helligkeit, der Shader blendet zwischen 0,40 und 0,52 linearer Leuchtdichte über. Gemessen: Farbe
  ≥ 0,59, Holz und Eisen der Schilde ≤ 0,05, Bretter ≤ 0,13, Stroh ≤ 0,37. Wer eine Farbfläche neu
  malt, nimmt dafür `FARBE_HELL` bzw. das Weiß der Schilde und lässt den Grund unter 0,40, sonst
  färbt er sich mit.
- `glut` und `violett` leuchten (glTF-Emission). Godot zeigt Emission deutlich heller als Blender:
  1,2 bzw. 0,9 sind nach Augenmaß im Spiel gewählt, 3,0 hat überstrahlt.

## Stolpersteine

- PNGs schreibt das Skript selbst (`png_schreiben`, ohne Farbprofil); der glTF-Export übernimmt
  die Bytes unverändert. Damit gibt es die ICC-Falle aus `tools\fahrzeuge` (weiße Modelle) hier nicht.
- Godot legt beim Import die Texturen neben das Modell (`watchtower_stein.png` usw.); sie werden
  bei jedem Import neu geschrieben.
- Wer die gelieferten Altmodelle aus dem Download nach `assets\models\buildings` kopiert,
  überschreibt `fireram_workshop.glb` wieder mit dem alten Fachwerkhaus.
- **Stil wie die alten Gebäude** (Nutzervorgabe 2026-12-06): höchstens rund 400 Dreiecke je Gebäude
  (jetzt Werkstatt 341, Turm 356, Ritualkammer 404; Ringmauer und Sockel der Ritualkammer haben
  für die zusätzlichen Schilde weniger Segmente) und Texturen nur wenig feiner
  als deren 32-px-Kacheln. Details gehören in die Textur, nicht ins Netz: die Fachwerkbalken der
  Werkstatt stecken in `fachwerk` (eine Wandhöhe = eine Kachel, `wand(..., v_fit=True)`), Pfosten
  sind Vierkante ohne Deckel (`pfosten`). Die erste, feine Fassung (1 700–2 700 Dreiecke, 256 px)
  hat der Nutzer als zu detailliert verworfen.
- `bretter` und `stroh` sind beidseitig: Torflügel und Dach sind einfache Flächen ohne Dicke.
  Für `stamm_`-Materialien zählt das nicht: das Spiel ersetzt sie durch
  `shaders/tribe_emblem.gdshader`, und der muss deshalb selbst `render_mode cull_disabled`
  haben (ohne das war die Turmbrüstung von innen unsichtbar, Fehler 2026-12-06).
- Gleich liegende Vorder- und Rückseiten verschweißt `Bau.objekt()` zu einer Fläche; deshalb nie
  zwei gegenläufige Flächen am selben Ort in einem `Bau`, sondern ein beidseitiges Material
  (oder `Bau.objekt(name, schweissen=False)` für ein eigenes Netz).
- Verschwindet ein Material aus einem Modell, bleibt Godots ausgepackte Textur
  (`<modell>_<material>.png`) liegen: von Hand löschen.
