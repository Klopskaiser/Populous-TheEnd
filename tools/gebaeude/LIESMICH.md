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

Statt `alle` geht `ramme`, `turm`, `ritual`, `stapel`, `bambus`, `palme`, `steine`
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
  Material `balken` des Modells (oder `tempel_holz`, Liste `BuildingSkeleton.BEAM_MATERIALS`).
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
| `training_hall` | 52 (18) | 0 / 0 | Halle mit Bindungen, Sparren, First; Torbogen, Zahnradgerüst, Sonnenuhr und Werkbank ohne Balken |
| `sawmill` | 39 (13) | 0 / 12 (Pfosten und Wandbalken an der Stelle der Hüllenpfosten, offener Schuppen) | Pfostenbau: Vorderpfosten, Pfosten an Rückwand und Seitenwänden, Schwelle und Riegel, Rahm vorn, Wandrahm hinten, Sparren unter dem Pultdach, Gattersäulen mit Gatterhaupt |
| `reinforced_watchtower` | 100 (34) | 4 / 4 (die vier Eckpfosten-Stümpfe über dem Deck, offen und durchs Deck) | acht Pfostenketten über fünf Ebenen, Ringe, vier Treppen-Diagonalen, Streben zum Deckring, vier Deckbalken, vier Eckpfosten-Stümpfe |
| `animal_farm` | 42 (14) | 0 / 0 | Scheune: Schwellen auf dem Sockel (vorn bis an die Torpfosten), Eck-, Bund- und Torpfosten, Rahm, Zange, drei Sparrenpaare in zwei Stücken, First, Königspfosten; Zaun, Trog, Heu, Kletterbaum, Fleischgestell, Fleisch und Tiere ohne Balken |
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
- `staerke` skaliert Größe und Steighöhe. 1,0 war der Schornstein der alten Ausbildungshalle (Rauch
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

**Seit 2026-12-28 baut das Modul `modelle\wald.py` die Nadel- und Laubbäume**, je zwei Variationen desselben Baumtyps:
Fichte (`tree.glb`, 148 Dreiecke) und Kiefer (`tree_pine.glb`, 164), Linde (`tree_leaf.glb`, 192) und Birke
(`tree_birch.glb`, 184). Einzeln: `bash tools/gebaeude/werkbank_bauen.sh wald`. Texturen `fichtenzweig`, `kiefernadeln`,
`lindenlaub`, `birkenlaub`, `kiefernrinde`, `birkenrinde`, dazu `rinde` aus dem Kern.

- Die Kronentexturen laufen je Kronenteil von unten (dunkel) nach oben (hell). So steht unter jedem Astkranz und jedem
  Laubballen ein Schatten, ohne zusätzliches Material.
- `weich()` setzt die Normalen der Krone halb vom Ballen, halb von der ganzen Krone weg: das Licht läuft weich darüber,
  obwohl ein Ballen nur 24 bis 32 Dreiecke hat.
- Seit 2026-12-28 dazu je eine Variation für **Bambus** (`goldbambus()` → `tree_bamboo_gold.glb`, 200 Dreiecke), **Palme**
  (`faecherpalme()` → `tree_palm_fan.glb`, 210) und **Farn** (`adlerfarn()` → `decor/ferns_bracken.glb` mit `bracken_1` und
  `bracken_2`, 125 und 174). Die bisherigen (`bambus()`, `palme()` im Kern, `farne()` in `wildnis.py`) bleiben daneben. Texturen
  `goldrohr`, `faecherblatt`, `trockenblatt`, `adlerfarn`. Neue Farnnetze in `TreeResource.FERN_MESHES` eintragen.
  Nebeneinander: `tests\diag_tree_models.gd`, Bild `8_varianten`.
- Eine weitere Variation: Modell in `wald.py` anmelden, Pfad in `Balance.TREE_TYPE_PARAMS.variants` eintragen.
- 8000 Bäume kosten auf dem Entwicklungsrechner rund 0,5 ms je Bild mehr als mit den alten Modellen (7,6 statt 7,1 ms).

`tanne()`, `laubbaum()` und `krone()` sind aus dem Kern entfernt; was unten über die beiden steht, ist Vorgeschichte. Die
Texturen `nadeln` und `laub` bleiben, die Försterei nutzt sie.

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

## Wildnis-Deko: Lagerfeuer, Sitzstamm, Farne (seit 2026-12-21)

Das Modul `modelle/wildnis.py` baut drei Aufträge: `lagerfeuer` (`decor/campfire.glb`, 485 Dreiecke, dazu
`buildings/campfire_effekte.json` mit Flammen, Funken und Rauch), `sitzstamm` (`decor/log_seat.glb`, 56) und
`farne` (`decor/ferns.glb` mit `fern_1` bis `fern_3`, 133 bis 189 Dreiecke; die Fiedern sind Dreiecke im
Sägezahn, keine Alphatextur). Eigene Texturen `wildnis_farn`, `wildnis_asche`, `wildnis_kohle` (leuchtet in den
Rissen), `wildnis_stammholz`. Bauen auf der Werkbank (`bash tools/gebaeude/werkbank_bauen.sh wildnis`), dann die
drei GLBs nach `assets\models\decor\` und die Effektdatei nach `assets\models\buildings\` kopieren. Im Spiel:
Farne über `GroundDecor`, Lagerfeuer und Sitzstamm als `DecorProp` (`docs/kampagne/05_deko_und_vegetation.md`).

Seit 2026-12-21 abends dazu `pilze` (`decor/mushrooms.glb` mit `mushroom_1` Steinpilze, `mushroom_2` Fliegenpilze,
`mushroom_3` Hallimasch; 144 bis 432 Dreiecke), `dornbusch` (`decor/thorn_bush.glb`, 898; im Spiel die Baumart
`THORN`, die Wege sperrt) und `stamm` (`decor/fallen_log.glb`, 211, liegt längs x, Wurzelteller bei -x). Texturen
`wildnis_pilzhut`, `wildnis_fliegenpilz`, `wildnis_pilzstiel`, `wildnis_hallimasch`, `wildnis_dornranke`,
`wildnis_dornlaub`, `wildnis_beere`. Einzeln bauen: `bash tools/gebaeude/werkbank_bauen.sh wildnis pilze` (nicht
zwei Aufträge desselben Moduls gleichzeitig: sie teilen die Werkbank).

Seit 2026-12-24 `magiedorn` (`decor/magic_thorn_bush.glb`, 898 Dreiecke, 2,3 m hoch; Baumart `MAGIC_THORN`): der Dornbusch mit
steileren Ranken und eigenen Texturen `wildnis_magielaub`, `wildnis_magieranke` und `wildnis_magiebeere` (die beiden letzten
leuchten). Bilder im Spiel: `tests\diag_thorns_look.gd -- <ordner>`.

## Requisiten der Spanwelt (Mission I.2, seit 2026-12-22)

Das Modul `modelle/spanwelt.py` baut neun Aufträge: `kaefig` (`buildings/prison_cage.glb`, 688 Dreiecke),
`kaefigwagen` (`decor/cage_wagon.glb`, 1432), `grossfeuer` (`decor/great_fire.glb`, 1350), `sprungstein`
(`decor/jump_stone.glb`, 763), `stumpf` (`decor/tree_stump.glb`, 40), `holzstapel` (`decor/wood_stack.glb`, 608) ,
`schwerter` (`decor/sword_rack.glb`, 361) und seit 2026-12-24 für die Grabung auf der Dornenwelt (I.5) `sockel`
(`decor/stone_socket.glb`, 478) und `grabkran` (`decor/dig_crane.glb`, 530). GLBs nach `assets\models\buildings\` und `decor\` kopieren, die drei
`_effekte.json` (großes Feuer, Sprungstein, Sockel) nach `assets\models\buildings\`. Namen, an denen das Spiel hängt: das
Netz `door` mit dem Ursprung in der Mitte des Türblatts (`PrisonCage.throw_door`), die Räder `Wheel1` bis `Wheel4` mit
dem Ursprung in der Nabe (`CageWagon`), das Material `runen` (`DecorProp.set_glowing`).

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
| `kaserne` | `warrior_camp.glb` | 5 × 5 | 590 | `stamm_axt` | `kaserne_palisade`; seit 2026-12-28 aus Holz: `kaserne_stammwand`, `kaserne_flamme` |
| `feuertempel` | `firewarrior_camp.glb` | 8 × 8 | 1004 (die fünf Flammen 285) | `stamm_feuerschale` | seit 2026-12-28 aus Holz: `feuertempel_bohlen`, `feuertempel_rahmen`, `feuertempel_blockwand`, `feuertempel_weg`, `feuertempel_fenster`, `feuertempel_flamme` |
| `tempel` | `temple.glb` | 6 × 6 | 544 | `stamm_sonne` | `tempel_kirchenglas` (seit 2026-12-20 abends statt `glut`: Kirchenfenster, Effekt `glanz`); seit 2026-12-28 aus hellem Holz: `tempel_bretter`, `tempel_dielen`, `tempel_holz`, `tempel_laterne`, `tempel_rand`, `tempel_schnitz` |
| `foersterei` | `forester.glb` | 2 × 4 | 274 | `stamm_baum` | `foersterei_block`, `foersterei_beet` |
| `werkstatt` | `workshop.glb` | 7 × 4 | 422 | `stamm_rad` | `werkstatt_rad` |
| `werft` | `airship_wharf.glb` | 8 × 8 | 530 | `stamm_ballon` | – |
| `reinkarnation` | `reincarnation_site.glb` | 3 × 3 | 268 | `stamm_mond` | `reinkarnation_licht` (leuchtet 0,30), `reinkarnation_zahn`, Anstrich `stamm_reinkarnation_rand` |
| `halle` | `training_hall.glb` | 4 × 4 | 840 | `stamm_hammer` | `halle_kammrad`, `halle_messing`, `halle_zifferblatt`, `halle_bretter`, `halle_hellholz` |
| `saegewerk` (Auftrag `saege`) | `sawmill.glb` | 7 × 7 | 1090 | `stamm_saege` | `saegewerk_stahl`, `saegewerk_kupfer`, `saegewerk_brett`, `saegewerk_rad`, `saegewerk_kessel` |
| `wachturm2` (Auftrag `turm2`) | `reinforced_watchtower.glb` | 3 × 3 | 676 (Turm 380, Plattform 296) | `stamm_auge` (wie Wachturm) | – |
| `dampfhalle` (Auftrag `dampf`) | `steam_factory.glb` | 8 × 10 | 2044 (Hülle 1814, fünf bewegte Teile 230) | `stamm_zahnrad` | `dampfhalle_wand` (Bretterwand), `dampfhalle_luefter`, `dampfhalle_rad`, `dampfhalle_kupfer`, `dampfhalle_stahl`, `dampfhalle_kessel`, `dampfhalle_riemen`, `dampfhalle_kohle` |
| `tierfarm` (Auftrag `tier`) | `animal_farm.glb` | 7 × 5 | 1294 (Hülle 539, Hirsch 167, Rehe je 103, Affen je 116, zehn Fleischstücke je 15) | `stamm_hufeisen` | `tierfarm_rehfell`, `tierfarm_geweih`, `tierfarm_affenfell`, `tierfarm_affengesicht`, `tierfarm_fleisch`, `tierfarm_streu`, `tierfarm_heu` |
| `totem` | `totem.glb` | 3 × 3 | 458 (Sockel mit unterem Kopf 184, Vogel 80, Flügel je 27, Maske 140) | – | `totem_holz`, `totem_holz_dunkel`, `totem_schnitz`, `totem_knochen`, `totem_auge`, Anstriche `stamm_totem_federn`, `stamm_totem_band` |

- Hütte: der Grundriss wächst nicht (Wände höchstens ±1,85 m, Braves stehen an der Grenze), nur
  die Höhe; Silhouetten: Kegel, Kegel mit Haube und Vordach, steiles Langhaus mit Giebelhörnern,
  Fachwerkhaus mit Zwerchgiebel, Wohnpalast mit Kreuzdach, Dachreiter und Ecktürmchen (höchstens
  4,85 m, damit sie Tempel und Feuertempel nicht überragt).
- Feuertempel (seit 2026-12-28 aus Holz): `eckpfosten` legt sich außen um die Wandecke, `leiste` liegt flach auf der
  Wand; innen bleibt so alles frei und das Skelett passt unverändert. Eine Strebe als gedrehter Vierkant verdreht sich
  gegen die Wand, deshalb `leiste` mit der Wandnormalen. `flamme` formt eine einzelne Flamme (Nutzer: eine große statt
  mehrerer kleiner). Steinanteil aus der Spielkamera 5 statt 28 %, Holz 23 statt 1 %.
- Tempel (seit 2026-12-28 aus hellem Holz): `terrasse` legt die Dielen in acht Feldern parallel zu den Kanten,
  `bohlenrand` malt die Stützen darunter, `bogenband` zieht ein Musterband mit ganzen Rauten um den Türbogen. Hell
  gegen den dunklen Feuertempel, damit man beide auseinanderhält. Stein 0 statt 26 %, Holz 35 statt 4 %.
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
- **Ausbildungshalle neu (Nutzervorgabe 2026-12-22):** die alte (Fachwerk, Schornstein mit Esse, Amboss, Steinpodest)
  sah aus wie eine Schmiede; gewünscht war mehr Holz, weniger Stein, in einer Reihe mit den übrigen
  Ausbildungsgebäuden, Mechanikertraining. Jetzt Bretterhalle mit Strohdach, hoher Torbogen als halbes Kammrad (sieben
  Kämme), Gerüst mit Holzkammrad und kleinem Messingrad (`zahnrad()` mit `dicke`), Sonnenuhr auf einem Baumstumpf
  (Zifferblatt 20° zur Südkamera geneigt), Werkbank. Der Hammer sitzt als Nabe in Kammrädern (`nabe()`). Damit sind
  Podest und Schornstein der Vorgaben vom 2026-12-10 überholt. Gebaut auf der Werkbank
  (`werkbank_bauen.sh halle`), GLB und beide JSON nach `assets\models\buildings\` kopiert, alte Texturen gelöscht.
- **Totem (seit 2026-12-25):** Bewegte Knoten `totem_mitte` und `totem_oben` (Ursprung im Modellursprung) und
  `totem_fluegel_l` / `_r` (Kinder von `totem_mitte`, Ursprung im Schultergelenk); das Spiel bewegt sie in
  `scripts\buildings\totem_look.gd`. Die Materialien `totem_auge` und `totem_kern` ersetzt `totem.gd` durch eigene (Stimmung,
  Glühen in den Fugen); der Kern ist in Ruhe von den Köpfen verdeckt. Kein Innenskelett, das Totem ist unzerstörbar.
  Die Augen stehen unten schräg vor, sonst verdecken die Brauen sie aus der Spielkamera. **Falle:** feine Muster in
  Stammesfarbe (Rauten, Kiele) mittelt Godot bei Standardzoom unter die Schwelle des Farbshaders, sie werden grau; deshalb
  geschlossene Farbflächen. Im Spiel prüfen: `tests\diag_totem_look.gd -- <ordner>` (z. B. `bilder_totem\`).
- Innenskelett: seit 2026-12-10 haben alle Dorfgebäude eins (Abschnitt „Innenskelett“, Tabelle
  „Skelette der Dorfgebäude“).

## Sägewerk und verstärkter Wachturm (seit 2026-12-20)

Zwei neue Gebäude für die Bretter-Wirtschaft (Nutzervorgabe 2026-12-20: Sägewerk kostet 12 Holz,
vier Arbeitsplätze; verstärkter Wachturm kostet 4 Bretter (seit 2026-12-28 sieben), eigenes, größeres Modell). Gebaut
und ins Projekt geschrieben werden sie einzeln, ohne die übrigen Modelle anzufassen:

```powershell
& "$env:LOCALAPPDATA\Microsoft\WindowsApps\BlenderFoundation.Blender_ppwjx1n5r4v9t\blender-launcher.exe" --background --factory-startup --python D:\game\Populous-TheEnd\tools\gebaeude\gebaeude_bauen.py -- saege D:\game\Populous-TheEnd\tools\gebaeude\bilder
```

(`turm2` statt `saege` für den Turm; zum Ausprobieren `bash tools/gebaeude/werkbank_bauen.sh saegewerk`
bzw. `wachturm2`.) Prüfbilder `bilder\saege_*`, `bilder\turm2_*` aus Blender; die Diagnose
`tests\diag_building_models.gd` kennt die beiden noch nicht (dafür fehlen die Spielszenen).

**Sägewerk** (`modelle\saegewerk.py` → `sawmill.glb`, Footprint 7 × 7, 1 265 Dreiecke, bis 2026-12-28 1 175, vor dem Stamm-Umbau 1090; seit
2026-12-20 abends, vorher 6 × 4 mit 838): Die Halle wird in den alten Maßen gebaut (`_halle`) und
mit `S` = 1,15 vergrößert um (`DX`, `DY`) = (0,10, 1,20) nach hinten geschoben; `T()` rechnet
Effekte und Skelett mit (`_SkelettT`). Davor ein Holzplatz (`_holzplatz`): Schienen bis an die
Vorderkante, rechts ein Polter aus fünf Stämmen, links ein Sägebock. Schornstein vor dem
Vergrößern 4,15 m, also 4,77 m (knapp unter dem Feuertempel, damals 4,95 m, seit 2026-12-28 mit größerer Flamme 5,58 m); seit 2026-12-28 rund wie an
der Dampfhalle (Nutzervorgabe): zwölf statt sechs Ecken (`SCHLOT_SEG`), glatt schattiert, oben ein
Kupferrand um den versenkten dunklen Schlund. Am selben Tag Kessel größer und Schornstein breiter
(Nutzervorgabe, Hallenmaß): Mantel Ø 1,44 m bis 2,62 m Höhe (`KM`, vorher 1,16 und 2,30), Feuerkasten Ø 1,60 m
(`KF`), Rohr Ø 0,48 m (`KS`, vorher 0,26), Mitte (`BX`, `BY`) = (2,14, 0,90), Schilde Ø 0,68 m; Gesamthöhe unverändert. Abgenommen 2026-12-28. Maße 6,88 × 6,92 × 4,80 m.
Die alten Maße unten gelten für die Halle vor dem Vergrößern. Offener
Bretterschuppen mit Pultdach (vorn 3,40 m, hinten 2,40 m; Rückwand, linke Wand und rechts eine
halbe Wand aus Brettern). Das Dach steigt nach vorn an und endet vorn bei y = −0,30 m, damit die
Standardkamera das Gatter bis zum Gatterhaupt sieht; ein Satteldach hätte es bis auf 0,5 m
verdeckt. Darin ein Bundgatter (gerade Säge, keine Kreissäge): zwei Gattersäulen bis 2,86 m,
Gatterhaupt bis 3,06 m, Streben, darin der Gatterrahmen mit vier senkrechten Blättern
(`saegewerk_stahl`). Davor ein Blochwagen auf Schienen (Schienen laufen längs Y durch das
Gatter) mit zwei Lagerböcken und Rungen, darauf ein Stamm (seit 2026-12-21 Ø 0,50 m, 1,50 m lang,
vorher Ø 0,58 m und 2,14 m, Hallenmaß); vor und hinter dem Gatter je eine eiserne Speisewalze zwischen
den Streben der Säulen, dahinter Schnittware. Antrieb rechts
daneben: Welle längs Y bei x = 0,08 m, z = 0,70 m, vorn das Schwungrad (Ø 1,24 m, zur Kamera),
hinten eine Kurbel, deren Pleuelstange senkrecht zum Treibarm des Gatterrahmens (1,55 m)
hochgeht. Auf der Rückseite des Schwungrads greift die Pleuelstange der Dampfmaschine an
(liegender Zylinder mit Schieberkasten auf einem Steinbett, Kreuzkopf, Kolbenstange). Rechts
hinten der stehende Kessel (Ø 1,16 m, bis 2,30 m) auf gemauertem Feuerkasten mit Feuertür
(`glut`, nach Süden), kupfernes Dampfrohr, Schornstein bis 4,30 m (unter der Infoleiste) mit
Kupferkranz und dunklem Schlund. Vorn links ein Stapel heller Bretter (`saegewerk_brett`, drei
Lagen auf Stapellatten), vorn rechts ein Wasserfass, hinten links ein Spänehaufen. Maße
5,90 × 4,00 × 4,32 m (Dach 0,04 m über die linke Footprintkante).
- Farbmarker: `stamm_saege` (gerade Handsäge mit Griff) vorn und rechts (leicht nach Südosten)
  am Kessel, an der linken Wand und an der Rückwand; das Stirnbrett unter der Dachvorderkante als
  `stamm_bruestung`. Kein `stamm_dach`, ein Pultdach hat keinen First.
- Effekte: `rauch` am Schornstein (0,9), weißer Dampf (`rauch`, Farbe 0,93/0,93/0,90, 0,45) am
  Schieberkasten, `staub` (1,0), wo die Blätter in den Stamm gehen.
- Animation (seit 2026-12-20 abends): die bewegten Teile sind eigene Objekte mit Ursprung im
  Modellursprung, in Ruhestellung gebaut (`TEILE`): `saege_gatter` (Gatterrahmen, Blätter,
  Treibarm; hebt sich), `saege_welle` (Welle, Kurbel, Schwungrad; dreht um die Achse längs Y),
  `saege_pleuel_gatter`, `saege_kreuzkopf` (mit Kolbenstange in Überlänge, 0,75 m),
  `saege_pleuel_dampf`. Gatterkurbel `KR` = 0,16 m bei `KW0` = 115°, Dampfkurbel `KRD` = 0,25 m
  bei `KWD0` = 25°; das Gatter läuft 0,30 m (Hallenmaß) unter die Ruhestellung, der Rahmen beginnt
  deshalb erst bei 0,49 m. Das Spiel rechnet die Kurbeltriebe in
  `scripts/buildings/sawmill_look.gd` aus denselben Maßen nach; ändert sich hier ein Maß, dort
  mitziehen (`tests/test_boards.gd` prüft die Bewegungsbereiche). Der Zerfall rechnet je Netz im
  Netzraum, die Teile zerfallen also mit.
- Stamm und Blochwagen (seit 2026-12-21, Nutzervorgabe: der Stamm fährt beim Sägen zur Säge, ein neuer
  erscheint, wenn der Arbeiter Holz abliefert): zwei weitere Teile, wie die übrigen mit Ursprung im
  Modellursprung, das Spiel verschiebt sie nur. Gebaut in der **Startstellung**: das Vorderende des
  Stamms liegt 0,08 m (Modell) vor den Blättern. Der alte feste Stamm auf dem Wagen ist entfernt, im
  Rumpf `sawmill` muss nichts ausgeblendet werden.

  | Knoten | Inhalt | Richtung (Godot, Modellraum) | Weg (Modell-m) |
  |---|---|---|---|
  | `saege_stamm` | Stamm (Rinde, Hirnholz an beiden Enden), 24 Dreiecke | (0, 0, −1), zum Gatter und nach hinten | **2,047** (`STAMM_WEG` 1,78 × 1,15): dann liegt das Hinterende 0,06 m hinter den Blättern, das Vorderende 0,06 m vor der Rückwand |
  | `saege_wagen` | Bett, vier Räder, zwei Lagerböcke mit Rungen, 86 Dreiecke | (0, 0, −1) | höchstens **0,661** (`WAGEN_WEG` 0,575 × 1,15), dann steht der vordere Bock vor der Speisewalze; weiter darf er nicht (Bett und Räder träfen Unterriegel und Schwelle des Gatters) |

  Vorschlag fürs Spiel: Stamm über die Sägezeit linear von 0 bis 2,047 m schieben, Wagen
  `min(Weg, 0,661)`; ist der Stamm durch, ausblenden und beide auf 0 zurücksetzen, sobald der Arbeiter
  neues Holz bringt. Der Stamm liegt 0,66 m (Halle) hoch, damit er durch das Gatterfenster passt: über dem
  Unterriegel in dessen oberster Stellung (Oberkante 0,63 m), unter dem Oberriegel in dessen unterster
  (2,10 m); die Blätter schneiden ihn in jeder Stellung über die ganze Höhe. Der Staub-Effekt sitzt auf
  der neuen Stammhöhe. Prüfbilder `bilder\saege_stamm_start`, `_mitte`, `_ende` (schräg) und `_seite`
  (Schnitt von Osten, Gatter unten bzw. `_gatter_oben`). `tests\diag_sawmill_look.gd` macht dazu
  `saege_stamm_start` / `saege_stamm_ende` im Spiel-Renderer, startet am 2026-12-21 aber nicht: mit
  `-s` bricht das Laden der Spielskripte ab (`Could not resolve class "Workshop"` in
  `scripts/buildings/animal_farm.gd`), auch mit der unveränderten Diagnose; der Ladecheck läuft durch.
- Dreiecke: Rumpf 867, Teile 88 + 76 + 8 + 18 + 8 + 24 + 86, zusammen 1 175 (vorher 1 090).

**Verstärkter Wachturm** (`modelle\wachturm2.py` → `reinforced_watchtower.glb`, Footprint 3 × 3,
676 Dreiecke): im Stil von `turm()`, alle Drehkörper Zwölfecke mit `a0` = 15°, damit Tür und
Schilde flach nach Süden, Norden, Osten und Westen liegen. Steinschaft mit Sockel (Ø 2,92 m am
Fuß, 2,52 m bei 2,40 m), darüber bis 4,85 m Verschalung aus senkrechten Brettern (Ø 2,56 → 2,44 m)
mit drei Eisenbändern (2,36, 3,55, 4,70 m), Holzkragen bis 5,30 m mit acht Kopfbändern, Deckkante
und Deck. **Deck-Oberkante 5,60 m**, Deckradius 1,50 m (Ø 3,0 m), Brüstung bei r = 1,46 m (innen
an den Flächen 1,41 m, Ø 2,82–2,92 m) für drei Einheiten im Dreieck mit 0,6 m Radius. Brüstung
0,50 m (`stamm_bruestung`), darüber sechs Zinnen bis 6,45 m und vier Eckpfosten (45°, 135° …) mit
bemalten Spitzkappen (`stamm_pfosten`) bis **7,30 m** Gesamthöhe. Tür mit Rundbogen nach Süden,
vier Scharten im Stein, drei in der Verschalung. Schilde `stamm_auge` (wie am Wachturm) am Schaft
vorn über der Tür und hinten, viermal außen an der Brüstung. Keine Effekte.
- Kein Dach über dem Deck: ein Spitzdach auf Stützen hätte die Besatzung aus der Spielkamera
  (55°) verdeckt; nachgerechnet verschwand die hintere Einheit ganz hinter der vorderen
  Dachflanke. Deshalb ist auch das Deck des alten Wachturms offen.
- Die Infoleiste des Spiels steht fest bei 4,4 m (`Building.OVERLAY_Y`), beim verstärkten Turm
  also auf der Verschalung unter dem Kragen.
- **Drehplattform (seit 2026-12-28):** Deck, Brüstung, Zinnen, Pfosten und Ausleger liegen im eigenen Knoten
  `turm_plattform` und drehen sich im Spiel um die Turmachse; fest bleiben Schaft und Eisenring darunter. Die Maße
  oben gelten weiter mit diesen Abweichungen: Brüstung vorn offen, fünf Zinnen, vier Pfosten bis **7,05 m**
  (Gesamthöhe), zusammen 676 Dreiecke (Turm 380, Plattform 296). Auf dem Ausleger steht ein Eisenständer, Drehpunkt
  der Armbrust 1,45 m vor der Achse in 6,55 m Höhe. Die Armbrust selbst ist **nicht** im GLB: `TowerBallistaLook.mount`
  hängt den Knoten `Elevation` aus `models/units/steam_tank_crossbow.glb` ein (Spiel, Handbuch, Kampagnenplanet).
- Zerstörungsstufen: Die Plattform ist im Skelett als `sk.ganz` gemeldet, bleibt in Stufe 1 und 2 ganz und
  verschwindet in Stufe 3 auf einmal (`BuildingSkeleton`, Schlüssel „steine“ neben „balken“).

## Dampfmaschinenhalle (seit 2026-12-20)

Produktionsstätte der Dampfpanzer (Nutzervorgabe 2026-12-20: Grundriss 10 × 8 längs, Hallenausgang,
aus dem die Panzer rollen, zwei bis drei große Schornsteine, ein paar bewegte Teile beim Produzieren).
Panzer und Spielcode fehlen noch; es gibt nur das Modell. Bauen und ins Projekt schreiben:

```powershell
& "$env:LOCALAPPDATA\Microsoft\WindowsApps\BlenderFoundation.Blender_ppwjx1n5r4v9t\blender-launcher.exe" --background --factory-startup --python D:\game\Populous-TheEnd\tools\gebaeude\gebaeude_bauen.py -- dampf D:\game\Populous-TheEnd\tools\gebaeude\bilder
```

(zum Ausprobieren `bash tools/gebaeude/werkbank_bauen.sh dampfhalle`). Prüfbilder `bilder\dampf_*`.

Überarbeitet am selben Abend (Nutzer: „passt mit den Ziegeln nicht zum Rest, mach Steine und Bretter
draus, mehr Bretter“; die Front beim Kessel war zu undefiniert, die breite Glutfront schwer zu lesen; die
Schornsteine wirkten rangepappt). Seitdem keine Ziegel mehr (`dampfhalle_ziegel` entfallen), statt des
Kesselhauses ein stehender Kessel auf gemauertem Feuerkasten und zwei eingebundene Bruchsteinschornsteine
statt drei loser.

Zweite Überarbeitung am späten Abend (Nutzer: „jetzt ist ein Schornstein zu wenig“, „die breite
Glutfront an der Tür ist geblieben“, „der Kessel kann größer“): wieder drei Schornsteine, alle
eingebunden (zweite Hallenesse durchs Ostdach); im Torschlund keine Glut mehr, stattdessen Laufkran
mit Kette und Werkzeugbrett; Kessel 1,5-mal so breit und höher.

Runde Schornsteine seit 2026-12-25 (Nutzer: „runde schornsteine, aber aus dem normalen stein, kein Ziegel“,
auch im Spiel; der am Dampfkessel „etwas höher als die anderen beiden“): alle drei als Drehkörper mit zwölf
Ecken, Kesselschornstein 9,00 statt 8,20 m. Dasselbe Modell ist die Fabrik im Trailer.
Am selben Tag die beiden Hallenessen rund 20 % dicker (Nutzer: „wieder kräftiger“).

**Modell** (`modelle\dampfhalle.py` → `steam_factory.glb`, Footprint 8 × 10, Maße 7,95 × 9,78 × 9,01 m,
von x −4,00 bis 3,95 und y −4,97 bis 4,81). Sechs Knoten: die Hülle `steam_factory` (1814 Dreiecke)
und die bewegten Teile (zusammen 230). Aufbau von links nach rechts, wie die Kamera es von Süden sieht:
- **Werkhalle** links, 4,40 × 8,00 m (x −3,75 … 0,65, y −4,30 … 3,70), Traufe 3,90 m. Bruchsteinsockel
  (`stein`) bis 1,00 m, Steinpfeiler an den vier Ecken und beiderseits des Tors, darüber Bretterwände:
  Pfosten (`balken`) an den Jochgrenzen (2 m); Bretter, Rahm, Schwelle, Riegel und je Joch ein Fenster
  mit Holzrahmen und Kreuzsprossen stecken in `dampfhalle_wand` (Sockel bis Traufe = eine Kachel, ein
  Joch = eine Kachelbreite). Giebel aus `bretter`.
  Satteldach aus Schindeln (35°) mit Lüftungsaufsatz längs des Firsts (Lamellen `dampfhalle_luefter`),
  First 5,85 m, Dachüberstand 0,25 m bis an die Footprintkante.
- **Hallentor** im Südgiebel: lichte Öffnung **3,60 × 3,20 m** (x −3,35 … 0,25) zwischen zwei Steinpfeilern,
  das Rolltor aufgewickelt als Eisenrolle über der Öffnung (Unterkante 3,21 m). Dahinter ein 2,0 m
  tiefer dunkler Hallenschlund ohne Glut mit einem genieteten Panzerrumpf auf Böcken (ohne Bezug zum
  Spiel, nur Kulisse), darüber ein Laufkran quer unter der Decke (Katze, Kette, Haken über dem Rumpf),
  an der linken Wand ein Werkzeugbrett. Davor ein Plattenvorplatz bis an die Kante (y −4,97),
  der nach rechts in den Hammerhof übergeht.
- **Drei runde Schornsteine** aus Bruchstein (`schlot()`: Ringe aus Radius, Höhe und Kachelzahl, zwölf
  Ecken und dadurch glatt schattiert, auskragender Kranz, dunkler Schlund ohne Glut). Um den Umfang liegt
  immer eine ganze Zahl Steinkacheln, die Höhe läuft im selben Maßstab: keine sichtbare Naht, nichts
  gestaucht; die Steine werden mit dem Schaft nur etwas kleiner. Zwei **Hallenessen** stehen in der Halle ab dem Boden
  und gehen durchs Dach: hinten auf der Westseite (x −2,95, y 2,60, **7,00 m**) und in der Mitte auf der
  Ostseite (x −0,15, y −1,30, **7,60 m**). Der breite Fuß (Ø 1,08 m, in der Halle bis 3,78 m nur 0,96 m wegen des Abstands zum Skelett) reicht bis 5,00 m, also über den
  höchsten Dachanschluss (4,84 m), darüber Schulter, verjüngter Schaft (Ø 0,92 auf 0,78 m), Kranz (Ø 1,00 m). Beide stehen zwischen
  zwei Bindern des Skeletts und meiden die Laterne. Der **Kesselschornstein** (x 2,95,
  y 4,10, **9,00 m**, `HK`) hat einen breiten runden Sockel (Ø 1,44 m bis 1,55 m) mit einer flachen
  Mauervorlage nach Osten für das Stammeszeichen, Schulter bis 2,12 m, ein schmales Gesims (Ø 1,12 m, es
  verdeckt den Wechsel von drei auf zwei Steinkacheln), Schaft (Ø 0,98 auf 0,76 m), Kranz (Ø 1,00 m); der
  Feuerkasten des Kessels ist über einen gemauerten Fuchs auf der Linie der beiden Mitten angeschlossen,
  und das eiserne Rauchrohr (Ø 0,28 m) führt vom Kesselscheitel in den Schaft (4,10 m).
- **Kessel** rechts hinten (Mitte x 2,40, y 2,30): stehend, genietet (`dampfhalle_kessel`, Ø 2,00 m bis
  3,86 m), auf gemauertem Feuerkasten (Zehneck, Ø 2,44 m, 0,90 m hoch, eine Fläche genau nach Süden).
  Darin eine kleine Feuertür: eiserner Rahmen 0,50 × 0,52 m, Glut nur 0,28 × 0,28 m, Flügel offen nach
  links. Oben ein Dampfdom aus Kupfer (bis 4,32 m), seitlich das Kupferrohr zum Zylinder. Von der
  Spielkamera liegt die Tür über dem Balancier (deshalb so weit hinten). Rechts davor, hinter dem
  Lagerbock des Schwungrads, ein Kohlehaufen mit Schaufel.
- **Balancier-Dampfmaschine** rechts in der Mitte im Freien, alle Teile in Ebenen parallel zur Front:
  stehender Zylinder (x 1,20, Ø 0,48 m bis 1,92 m) auf Steinsockel mit Schieberkasten und Kupferrohr
  vom Kessel, zwei Holzböcke mit Lager, darauf der Balancier, Pleuel zur Kurbel am Schwungrad
  (Ø 1,70 m). Hinter dem Rad die Riemenscheibe (Ø 0,70 m) und ein Treibriemen (fest), der schräg
  hoch durch einen dunklen Schlitz in der Ostwand in die Halle läuft; die Scheibe drinnen ist nicht
  gebaut.
- **Dampfhammer** rechts vorn im Hof: zwei schräge Gussständer, Führungen, Querhaupt bis 2,85 m,
  Zylinder bis 3,62 m, Kupferrohr von der Hallenwand; darunter Schabotte, Amboss und ein glühendes
  Werkstück. Daneben eine Esse aus Bruchstein mit Glut, dahinter ein Stapel Panzerplatten.

**Bewegte Teile** (eigene Knoten, Ursprung im Modellursprung, in Ruhestellung gebaut; das Spiel muss
um den Drehpunkt drehen, also T(p)·R·T(−p)). Blender-Koordinaten; im Spiel x = x, y = z, z = −y.
Ruhestellung: Kurbelzapfen bei 0° (östlich der Welle auf Wellenhöhe), Balancier waagerecht, Bär oben.

| Knoten | Dreiecke | Drehpunkt / Achse | Bewegung |
|---|---|---|---|
| `dampf_schwungrad` | 116 | Achse parallel zu Y durch (3,05, ·, 1,00) | volle Drehung, Winkel φ von +x nach +z gezählt; Kurbelzapfen (r 0,25) in Ruhe bei (3,30, −0,51, 1,00) |
| `dampf_balancier` | 44 | Achse parallel zu Y durch (2,00, ·, 3,00) | wippt −12,9° … +14,6° (+ = Ostende hoch); Arme 0,80 m (West, Kolben) und 1,05 m (Ost, Pleuel) |
| `dampf_pleuel` | 12 | oben am Balancier-Ostende (3,05, −0,51, 3,00), unten am Kurbelzapfen | ebene Bewegung in der x-z-Ebene, Länge 2,0156 m; Lage aus den beiden Gelenkpunkten |
| `dampf_kolben` | 18 | – | senkrecht, Δz = −0,80 · sin θ, also −0,20 … +0,18 m |
| `dampf_baer` | 40 | – | senkrecht nach unten 0 … −0,50 m; bei −0,50 liegt das Gesenk auf dem Werkstück |

- Kopplung: das Schwungrad treibt alles. Aus φ folgt θ über das Gelenkviereck (Ostende des Balanciers
  E = (2,00 + 1,05 cos θ, 3,00 + 1,05 sin θ), Kurbelzapfen K = (3,05 + 0,25 cos φ, 1,00 + 0,25 sin φ),
  |E − K| = 2,0156); bei kleinen Winkeln reicht θ ≈ asin(0,25 sin φ / 1,05). Der Hammer sollte
  einmal je Umdrehung schlagen, langsam heben und schnell fallen; im Schlag die Funken am Amboss.
- Durchdringung über einen ganzen Zyklus geprüft (24 Stellungen, Hammer mitgekoppelt): es berühren
  sich nur die gewollten Gelenke (Zapfen in Pleuel, Kreuzkopf und Balancier, Kolbenstangen in Zylinder
  und Querhaupt, Welle im Lagerbock, Riemen an der Scheibe).

**Effekte:** `rauch` an beiden Hallenessen (je 1,3) und am Kesselschornstein (1,5), weißer Dampf (`rauch`,
Farbe 0,93/0,93/0,90) am Maschinenzylinder (0,5), am Hammerzylinder (0,45) und am Dampfdom (0,35),
`funken` am Amboss (0,8), `flamme` auf der Esse (0,5).

**Farbmarker:** `stamm_zahnrad` (Zahnrad mit acht Zähnen und Nabenloch) am Torgiebel über dem
Firmenbrett, an der Westwand auf dem Sockel unter dem mittleren Pfosten (höher verdeckt ihn aus der
Spielkamera der Dachüberstand), am Hallengiebel hinten, am Kessel nach Süden und nach Ostsüdost
(r 0,40, 2,30 m hoch) und
am Sockel des Kesselschornsteins nach Osten. Das
Firmenbrett über dem Tor ist `stamm_bruestung`, der First des Lüftungsaufsatzes `stamm_dach`
(`first_m` 0,32 auf Schindeln).

**Skelett:** 114 Balken, in Stufe 3 fallen 38 (Laterne, First, obere Sparrenstücke); Prüfung 0 draußen,
0 zu nah. Halle: Pfosten je Joch und an den Ecken (je Geschoss geteilt), Schwelle und Riegel an den
Längswänden und am Rückgiebel (vorn ist das Tor), Rähm, Zangen (vorn als Torsturz über dem
Hallenschlund), Sparren in zwei Stücken, Laternenpfosten, Laternensparren, First, Laternenpfetten,
Königspfosten im Rückgiebel. Die Pfeiler und Pfosten greifen höchstens 0,10 m nach innen, das
Skelett hält 0,22 m Abstand. Schornsteine, Kessel, Maschine, Hammer und Esse zerfallen mit der Hülle.

## Tierzucht (seit 2026-12-20)

Endgebäude des Natur-Zweigs (Kaserne → Försterei → Tierzucht, Nutzervorgabe 2026-12-20): verarbeitet
angeliefertes Holz zu einem befristeten Buff auf die Vermehrungsrate. Spielcode, Szene und Werte fehlen
noch; es gibt nur das Modell. Bauen und ins Projekt schreiben:

```powershell
& "$env:LOCALAPPDATA\Microsoft\WindowsApps\BlenderFoundation.Blender_ppwjx1n5r4v9t\blender-launcher.exe" --background --factory-startup --python D:\game\Populous-TheEnd\tools\gebaeude\gebaeude_bauen.py -- tier D:\game\Populous-TheEnd\tools\gebaeude\bilder
```

(zum Ausprobieren `bash tools/gebaeude/werkbank_bauen.sh tierfarm`). Prüfbilder `bilder\tier_*` aus
Blender; im Spiel-Renderer `tests\diag_animal_farm_look.gd -- <ordner>` (ohne `--headless`, Bilder
`farm_*`: schräg vorn, Spielkamera nah und im Standardzoom mit Ausschnitt, Draufsicht, Ost, Nordwest
in Rot, Zerstörungsstufen 0–3 nebeneinander und Stufe 2 und 3 nah, alle Tiere um 90° gedreht,
Arbeitseffekte; dazu `messwerte.txt` mit Lage und Unterkante der Tierknoten). Die Diagnose lädt das GLB
roh und baut Stammesfarbe, Skelett und Effekte wie `Building._try_load_custom_model`.

**Modell** (`modelle\tierfarm.py` → `animal_farm.glb`, Footprint 7 × 5, breiter als tief, Eingang −Y;
Maße 7,00 × 4,80 × 4,00 m, von x −3,48 bis 3,52 (seit 2026-12-21 hängt der Schwanz von Affe 2 außen am Zaun) und y −2,38 bis 2,42; zweite Fassung nach den
Nutzervorgaben 2026-12-20 nachts: Hirsche und Affen statt Schafen und Schweinen, Fleischlager, freier Hof
für das Holzlager). Bei ungerader Breite liegt die Eingangszelle mittig vor dem Footprint (x = 0); dort
treffen Hofweg, Holzlager und Pferchgatter zusammen.
- **Scheune** links (Wände x −3,28 … −0,78, y −0,75 … 2,20): senkrechte Bretter auf einem Feldsteinsockel
  (0,30 m), Eckpfosten, Giebel nach Süden, steiles Strohdach (First 3,55 m, Traufe 1,70 m) mit
  `stamm_dach` am First und Windbrettern. Vorn das Scheunentor (1,24 × 1,62 m, dunkel, beide Flügel flach
  an die Wand geschlagen) mit Sturz, darüber die Heuluke mit heraushängendem Heu. Hinten rechts auf dem
  Dach ein Feldsteinkamin bis 4,00 m (Wohnteil des Hirten, dunkler Schlund).
- **Hof** aus Spänen vor Scheune und Fleischlager (y −2,38 … −1,14, vor der Scheune bis −0,74), ohne
  modellierten Holzstapel: hier setzt das Spiel die Stapel des Holzlagers (bis 25 Holz) selbst, wie das
  Sägewerk seine Bretter. Vorschlag für fünf Plätze, `HOLZ_PLAETZE` im Modul (Stapelmitte, je ein
  `WoodPile` mit bis zu 5 Holz; Abstand 0,85 m, Tor, Pferch und Scheune bleiben frei):

  | Platz | Blender (x, y) | Spiel (x, z) |
  |---|---|---|
  | 1 | (−0,40, −1,95) | (−0,40, 1,95) |
  | 2 | (−1,25, −1,95) | (−1,25, 1,95) |
  | 3 | (−2,10, −1,95) | (−2,10, 1,95) |
  | 4 | (−2,95, −1,95) | (−2,95, 1,95) |
  | 5 | (−2,95, −1,25) | (−2,95, 1,25) |

  Platz 1 liegt links neben der Eingangszelle, die Plätze 2–4 in einer Reihe vor dem Scheunentor (der
  Gang zwischen Reihe und Scheunenwand bleibt gut 0,7 m breit), Platz 5 vor der linken Scheunenecke. Im Spiel
  mit der Ausrichtung drehen wie `Sawmill._slot_world`.
- **Fleischlager** rechts vorn (x 1,05 … 3,38, y −1,72): zwei Pfosten, eine Stange auf 1,25 m mit zehn
  Fleischstücken, darüber ein schmales Strohvordach, das erst über der Stange beginnt und nach hinten
  reicht (nach vorn gezogen verdeckte es das Fleisch aus der Spielkamera). Die Stücke sind eigene Knoten
  `meat_01` … `meat_10` (je 15 Dreiecke, `tierfarm_fleisch`), **Nummer = Füllreihenfolge** von links nach
  rechts, Ursprung am Aufhängepunkt (x = 1,22 + 0,22·(n−1), y −1,72, z 1,25; Netz hängt 0,36 m nach
  unten). Nur Anzeige des Lagerstands (bis 10), keine Ressource: das Spiel blendet so viele ein, wie auf
  Lager sind.
- **Pferch** rechts dahinter (x −0,25 … 3,30, y −1,10 … 2,20): Pfähle (0,82 m) mit zwei Riegeln, vorn
  links ein geschlossenes Gatter mit Mittelholm und Strebe zwischen zwei höheren Torpfosten mit bemalter
  Kappe (`stamm_pfosten`); Boden helle Streu (`tierfarm_streu`), hinten ein Futtertrog voll Heu und ein
  Heuhaufen, hinten links ein Kletterbaum (Rindenpfahl mit Plattform auf 1,31 m und Aststummel).

**Tiere** (Nutzervorgabe: einzeln bewegbar, z. B. grasen und wackeln): jedes Tier ist ein eigener Knoten
mit **Ursprung unter dem Tier** (am Boden, bei den Affen auf der Sitzfläche), Blick lokal +X, in
Ruhelage, weich schattiert (`TIER_GLATT` 75°), etwas größer als echt, damit sie aus der Spielkamera
lesbar bleiben. Das Spiel kann sie also direkt am Knoten drehen, wippen oder versetzen, ohne einen
Drehpunkt zu kennen (anders als die Teile von Sägewerk und Dampfhalle, deren Ursprung im Modellursprung
liegt). Zerfall und Bau gehen trotzdem: der Shader und `BuildingSkeleton._sample_surface` rechnen beide im
Netzraum, die Splitter setzt das Spiel mit `global_transform` in die Welt (geprüft in `farm_7_zerfall`).
Lage im Modell (Blender-Koordinaten; im Spiel x = x, y = z, z = −y), Blick in Grad (0 = +X, 90 = Norden):

| Knoten | Ort (x, y, z) | Blick | Höhe | Dreiecke (mit Kindknoten) |
|---|---|---|---|---|
| `tier_hirsch_1` | (2,15, 0,20, 0) | 165° | 1,64 m (mit Geweih) | 87 + 118 (vorher 167) |
| `tier_reh_1` | (0,80, −0,45, 0) | 20° | 1,01 m | 87 + 54 (vorher 103) |
| `tier_reh_2` | (1,30, 1,22, 0) | 90° (frisst am Trog) | 1,01 m | 87 + 54 (vorher 103) |
| `tier_affe_1` | (0,22, 1,58, 1,31) | −65° (auf dem Kletterbaum) | 0,61 m sitzend | 203 (vorher 116) |
| `tier_affe_2` | (3,30, 0,55, 0,82) | −90° (auf dem Zaunpfahl, Blick zur Kamera) | 0,61 m sitzend | 165 + 48 (vorher 116) |
| `tier_hirsch_1_schlaf` | (2,15, 0,20, 0) | 165° | 0,73 m (Geweih) | 213 |
| `tier_reh_1_schlaf` | (0,80, −0,45, 0) | 20° | 0,31 m | 149 |
| `tier_reh_2_schlaf` | (1,38, 1,15, 0) | 185° (vor dem Trog, Kopf nach Westen) | 0,31 m | 149 |
| `tier_affe_1_schlaf` | (0,22, 1,58, 1,31) | 45° (diagonal auf der Plattform) | 0,20 m | 148 |
| `tier_affe_2_schlaf` | (2,84, 1,72, 0,50) | −20° (eingekuschelt im Heuhaufen) | 0,20 m | 148 |

Hirsch: Rumpf als geschlossener Drehkörper (`tierfarm_rehfell`), heller Spiegel, Stummelschwanz, vier
schlanke Beine; Hals (schräg, 55°, 0,50 m) und Kopf (Schlauch aus Sechsecken: Hinterkopf, Augen, schmales
Maul) mit Ohren und Geweih aus Stangen mit Enden (`tierfarm_geweih`) bilden den Kindknoten `_kopf`. Reh:
derselbe Bau 0,84-fach ohne Geweih. Affe (seit 2026-12-21 neu, `AFFE_S` = 1,3): sitzend, schlanker Rumpf,
runder Kopf (`tierfarm_affenfell`), helles Gesicht mit vorstehender Schnauze und schräg nach vorn
stehenden Henkelohren (`tierfarm_affengesicht`), Arme auf den Knien, Knie hoch, Füße nach vorn; Affe 1
mit eingerolltem Schwanz auf der Plattform, Affe 2 mit seitlich herabhängendem Schwanz (Kindknoten).
Alle Teile aus `glied()` (geschlossener Schlauch mit Deckeln) bzw. geschlossenen Drehkörpern: das Fell
hat keine offene Kante mehr. Die alten Affen hatten Löcher, weil Arme, Beine und Schwanz offene
Kanthölzer waren (`tierfarm_affenfell` ist einseitig) und `dreh(..., a0=…)` ohne `a1 = a0 + 2π` nur
330° herumläuft (Spalt vorn am Kopf; derselbe Spalt lag unten im Rumpf der Hirsche, auch behoben).

**Arbeitsanimation und Schlaf** (Nutzervorgabe 2026-12-20 nachts, Modell seit 2026-12-21). Das Spiel
bewegt die Knoten; alle Kindknoten stehen in Ruhe ohne Drehung (Basis = Einheitsmatrix) unter ihrem
Tier. Achsen in Godot-Lokalkoordinaten (Blender x → x, z → y, y → −z), Winkel mit Vorzeichen:

| Knoten (Eltern) | Ursprung (Godot lokal im Tier) | Bewegung |
|---|---|---|
| `tier_hirsch_1_kopf` (`tier_hirsch_1`) | Halsgelenk (0,30, 0,58, 0) | Grasen: Drehung um lokal **z**, **−87°** (−1,52 rad): Maul 3 cm über dem Boden, 1,0 m vor dem Ursprung; das Geweih zeigt dann nach vorn |
| `tier_reh_1_kopf` (`tier_reh_1`) | Halsgelenk (0,252, 0,487, 0) | Grasen: um lokal **z**, **−86°** (−1,50 rad) |
| `tier_reh_2_kopf` (`tier_reh_2`) | Halsgelenk (0,252, 0,487, 0) | frisst am Trog: um lokal **z**, **−48°** (Maul auf dem Heu, 0,30 m); bis −86° taucht es ins Heu und bleibt im Trog verborgen |
| `tier_affe_1` (Modell) | Sitzfläche auf der Plattform | Hüpfen: den ganzen Knoten 0,2–0,3 m entlang **+y** heben; nichts liegt unter dem Ursprung, der eingerollte Schwanz bleibt auf der Plattform |
| `tier_affe_2_schwanz` (`tier_affe_2`) | Schwanzwurzel (−0,0975, 0,065, 0) | Pendeln um lokal **x** (Blickachse des Affen), sinnvoll **±20°** (geprüft bis ±25°: frei von Pfahl und beiden Riegeln); positiv schwingt er nach außen (Osten) |
| `<tier>_schlaf` (Modell) | unter dem liegenden Tier | Pause/kein Betrieb: `visible` statt des wachen Tiers, ohne Animation; nie beide zugleich |

Grasen: Hals und Kopf drehen starr um das Halsgelenk im Brustkorb; die Halswurzel bleibt dabei im Rumpf.
Ein höheres Gelenk erreicht den Boden mit diesem kurzen Hals nicht. Winkel gemessen (Blender, tiefster
Punkt des Kopfnetzes bei 0,03 m): Hirsch 87,7°, Rehe 86,9°. Schlafend: Hirsch und Rehe liegen mit
untergeschlagenen Vorderläufen, ein Hinterlauf seitlich nach vorn, Hals lang nach vorn, Kinn auf dem
Boden, Ohren angelegt; die Affen liegen eingerollt auf der Seite, Kopf an den Bauch gezogen, Schwanz um
den Körper (Affe 1 auf der Plattform des Kletterbaums, Affe 2 im Heuhaufen, ein Zaunpfahl taugt nicht).
Aus Spielkamera-Sicht sind wach höchstens 1 592 Dreiecke zu sehen, schlafend 1 496; das GLB hat
2 399 (vorher 1 294).

Prüfbilder aus Blender (`bilder\tier_pose_*`, `tier_*_allein_*`, `tier_*_seite_*`, `tier_affe_2_schwanz_±15`,
`tier_affe_1_huepft`, `tier_*_schlaf_*`) stammen aus einem Hilfsskript, das das fertige GLB lädt und die
Knoten stellt; es liegt nicht im Projekt. Im Spiel-Renderer zeigt `tests\diag_animal_farm_look.gd` die
Posen (`farm_14_arbeit_pose`, `farm_15_arbeit_pose_seite`, `farm_16_schlaf`, `farm_17_schlaf_standard`);
alle übrigen Bilder der Diagnose zeigen nur die wachen Tiere.

Diagnose: zusätzlich `farm_12_lager` (vier Fleischstücke, fünf volle `WoodPile` auf den
Vorschlagsplätzen) und `farm_13_lager_standard` mit Ausschnitt; `messwerte.txt` nennt auch die
Fleischknoten.

**Effekte:** `rauch` am Kamin (0,6), `blatt` in Heufarbe (0,86/0,74/0,38) über dem Trog (0,7), `staub`
im Pferch (0,6). Keine neue Effektart.

**Farbmarker:** `stamm_hufeisen` (Hufeisen, offen nach oben, sechs Nagellöcher) vorn an den
Windbrettern unter dem First (an der Giebelwand verdeckten Heuluke und Torsturz es aus der Spielkamera
halb), am Giebel hinten und an beiden Längswänden; `stamm_dach` am First, `stamm_pfosten` an den
Torpfosten des Gatters.

**Skelett:** 42 Balken, in Stufe 3 fallen 14 (First, Königspfosten, obere Sparrenstücke und ein Teil der
unteren); Prüfung 0 draußen, 0 zu nah (Abstand 0,13 m innerhalb der Wände).

## Naturhain (`modelle/naturhain.py`)

Stand 2026-12-29: Modell `nature_grove` (5×5) im Spiel, Form abgenommen.
Zwei Stämme wachsen über dem Eingang zu einem zusammen und tragen ein Geweih (zwei Braves werden
ein Hirschkrieger). Dahinter die runde Halle, davor Hof mit Quelle und Totem
(geschnitzter Affenkopf, Stammesfarbe nur als Ring am Pfahl). Vorgabe 2026-12-29: Moos nur auf der
Kuppel, keine Büsche, keine Menhire, nichts Grünes am Geweih.
Das Geweih ist nach hinten geneigt, damit es in der steilen Spielkamera breit im Bild liegt. Es ist
ein eigenes Objekt `geweih` und steht unter `sk.ganz['steine']`: es bleibt bei Bau und Schaden ganz
und geht auf einmal. In der gemeinsamen Hülle zerfiel es in Dreiecke, einzelne Spitzen schwebten.

Bauen mit `bash tools/gebaeude/werkbank_bauen.sh naturhain`. Ein Lauf `-- alle` oder
`-- gebaeude` schreibt das Modell auch nach `assets/models/buildings/`.

## Vertrag mit dem Spiel

- Meter, Ursprung am Boden in der Mitte des Footprints, Eingang +Z (in Blender: −Y, Z oben).
- Bewegliche Knoten, die das Spiel animiert: entweder Ursprung im Modellursprung, in Ruhe- bzw.
  Startstellung gebaut, das Spiel verschiebt oder dreht mit eigenen Maßen (Sägewerk `saege_*`,
  Dampfhalle), oder eigener Drehpunkt als Ursprung (Tierzucht: Tiere am Boden bzw. auf der Sitzfläche,
  Kindknoten `_kopf` im Halsgelenk und `_schwanz` an der Wurzel, Basis in Ruhe = Einheitsmatrix).
  Blender-Achsen werden im GLB zu Godot-Achsen x → x, z → y, y → −z; eine Drehung um Blender +Y ist
  im Spiel eine Drehung um −Z. Knoten, die das Spiel wechselweise zeigt (`<tier>_schlaf`), dürfen sich
  im Raum überlappen.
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
