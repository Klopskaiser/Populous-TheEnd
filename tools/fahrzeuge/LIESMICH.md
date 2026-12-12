# Fahrzeugmodelle bauen (Katapult, Feuerramme, Luftschiff, Bolzenwerfer)

Dieser Ordner macht aus den gelieferten Rohmodellen die Spielmodelle mit beweglichen Teilen.
Der Bolzenwerfer hat kein Rohmodell: ihn baut ein eigenes Skript komplett aus Code (Abschnitt
„Bolzenwerfer“ unten).
Er liegt unter `tools\` mit einer `.gdignore`, Godot importiert hier also nichts.

| | |
|---|---|
| Eingang | `quelle\siege_engine.glb`, `quelle\fire_ram.glb`, `quelle\airship.glb` (unverändert, wie geliefert) |
| Skript | `fahrzeuge_bauen.py` (Blender, Stellschrauben stehen oben im Skript) |
| Ausgang | `assets\models\units\siege_engine.glb`, `fire_ram.glb`, `airship.glb` |
| Protokoll | `bau_protokoll.txt` (Knoten, Achsen, Radien, Dateigrößen; Fehler stehen als Traceback darin) |

## Bauen

Blender 5.3 aus dem Store lässt sich nur über den Starter aufrufen und gibt nichts auf der
Konsole aus, deshalb das Protokoll. Der Starter kehrt sofort zurück; fertig ist der Lauf, wenn
im Protokoll `fertig` steht.

```powershell
& "$env:LOCALAPPDATA\Microsoft\WindowsApps\BlenderFoundation.Blender_ppwjx1n5r4v9t\blender-launcher.exe" --background --factory-startup --python D:\game\Populous-TheEnd\tools\fahrzeuge\fahrzeuge_bauen.py -- alle
```

Statt `alle` geht `katapult`, `ramme` oder `luftschiff`. Ein zweites Argument ist ein Ordner für
Vorschaubilder aus Blender (Ruhelage, Wurf, gedrehte Räder, Räder abgerückt).

Danach einmal importieren und im Spiel-Renderer ansehen:

```powershell
& $GODOT --path D:\game\Populous-TheEnd --headless --import
```

```powershell
& $GODOT --path D:\game\Populous-TheEnd -s res://tests/diag_vehicle_models.gd -- D:\game\Populous-TheEnd\tools\fahrzeuge\bilder
```

`diag_vehicle_models.gd` läuft ohne `--headless`, nutzt die echten Einheitenszenen und schreibt
acht Standbilder (7 und 8: Luftschiff in allen Stammesfarben und grau) und `messwerte.txt` (Radius, Seite und Drehwinkel jedes Rads; Lage des
fliegenden Steins neben der Geschossbahn).

## Was das Skript macht

**Katapult.** Das Rohmodell besteht aus 45 unverbundenen Einzelteilen in zwei Netzen (Holz und
Metall, Seile). Jedes Teil wird nach Lage und Größe seines Kastens einer Gruppe zugeordnet
(`katapult_gruppe`): vier Räder, Wurfarm (Balken, Schale, Gegengewicht, Lagerklotz), Stein,
Winde, Rumpf. Das Spannseil wird auf halber Höhe geteilt: die Schlinge um den Arm fliegt mit,
die Wicklung an der Winde bleibt stehen. Der Drehpunkt des Arms ist der Bolzen durch die
beiden Ständer, der Ursprung des Modells die Mitte der vier Radachsen.

**Feuerramme.** Das Rohmodell ist ein einziges verschmolzenes Netz. Die Räder werden an zwei
Ebenen knapp außerhalb des Rahmens abgeschnitten (`RAMME_SCHNITT`); Rad ist, was außerhalb
der Ebene und näher als `RAMME_RAD_RADIUS` an einer der beiden Achsen liegt. Die Schnittflächen
an Rad und Rumpf werden mit einer dunklen Fläche verschlossen (ein einziger UV-Punkt, der
dunkelste am Schnittrand). Die Schnauze liegt 1,15 m vor dem Ursprung, weil die Flamme im
Spiel 1,2 m vor der Mitte beginnt (`FireRam.NOZZLE_OFFSET`).

**Luftschiff.** Das Rohmodell (2026-12-07 geliefert) ist ein Netz mit fünf Materialien und
32-px-PNG-Texturen. Die beiden Materialien mit den blauen Texturen (`LUFTSCHIFF_BALLON_TEXTUREN`:
`tx210` Oberseite, `tx202` Seiten) werden als Knoten `Flag` abgetrennt, ihre Texturen zu
Graustufen umgerechnet (`graustufen`: Maximum der Kanäle, das hellste Zwanzigstel wird weiß,
`LUFTSCHIFF_GAMMA` 0,8) und die Materialien `balloon_*` genannt; Gondel, Deck und Streben bleiben
als `Hull` mit ihren Texturen. Das Spiel multipliziert die graue Hülle mit der Stammesfarbe
(`CrewedVehicle._paint_flag`), so bleibt das Wellenmuster sichtbar. Der Deckboden kommt auf
`LUFTSCHIFF_DECK_Y` = 0,6 m (`Airship.DECK_Y`, geliefert lag er bei 0,5 m), sonst bleibt die
Größe wie geliefert (`LUFTSCHIFF_MASSSTAB` 1,0: 2,4 m breit, 2,85 m lang, 3,85 m hoch). Export
mit `bildformat='AUTO'`, damit die PNGs PNG bleiben. Keine eigene Fahne: der Ballon ist sie.

**Katapult und Feuerramme.** Vorderseite +Z, Boden bei y = 0, ein Wimpel `Flag` für die Stammesfarbe (im
Rohmodell gibt es keinen), Texturen auf 1024 Pixel verkleinert.

## Knoten, die das Spiel sucht

| Knoten | Wer bewegt ihn | Was |
|---|---|---|
| `Wheel_FL` `Wheel_FR` `Wheel_RL` `Wheel_RR` | `CrewedVehicle._spin_wheels` | Ursprung auf der Achse; dreht um X um gefahrene Strecke / Radius. Radius = Achshöhe über dem Boden. Beim Drehen auf der Stelle laufen linke und rechte Räder gegeneinander. |
| `Arm` | `SiegeEngine._tick_visual` | Ursprung im Bolzen, Ruhelage gespannt. Schnellt in 0,12 s um 1,15 rad hoch, federt 0,25 s am Querholz, wird in 0,7 s zurückgespannt (`SiegeEngine.arm_snap`). |
| `Stone` (Kind von `Arm`) | `SiegeEngine._tick_visual`, `SiegeEngine._dress_shot` | Unsichtbar vom Abwurf bis der Arm wieder gespannt ist. Sein Netz fliegt als Geschoss (`SiegeShot.stone_mesh`): 0,1 s nach dem Schuss erscheint es dort, wo der Arm den Stein dann hält, 1,6-fach vergrößert (`SiegeShot.STONE_FLIGHT_SCALE`), und läuft auf die unveränderte Geschossbahn ein. Der Ursprung muss deshalb in der Steinmitte liegen (der Stein taumelt um ihn). |
| `Winch` | `SiegeEngine._tick_visual` | Dreht eine Umdrehung mit dem Arm mit. |
| `Flag` | `CrewedVehicle._refresh_flag_color` | Stammesfarbe, grau solange niemand das Fahrzeug bedient. Mit Textur (Luftschiff-Ballon) je Fläche Textur × Farbe, sonst flach. |

**Wrack (seit 2026-12-07):** Bei der Zerstörung an Land zerlegt `VehicleWreck` das Modell selbst,
es braucht dafür keine eigenen Knoten: jedes Mesh fliegt als eigenes Teil, größere Meshes in
räumlichen Stücken (Feuerramme 0,3 m, Katapult 0,55 m). Eigene Knoten für Bauteile (wie
`Arm`, `Winch`, Räder) machen das Wrack lesbarer. Prüfbilder: `tests\diag_vehicle_wreck.gd`
(ohne `--headless`, Bilder nach `bilder_wrack\`).

## Stolpersteine

- **Godot 4.7 lädt keine JPEGs mit ICC-Profil.** Blender bettet beim Neuschreiben einer
  sRGB-Textur eines ein, das Modell erscheint dann weiß bzw. silbern und der Import meldet
  `Couldn't load image index … image/jpeg`. `ausgeben()` markiert deshalb alle Bilder vor dem
  Export als „Non-Color“. Das muss **vor** dem Verkleinern passieren: der Farbraumwechsel lädt
  das Bild neu und verwirft die Verkleinerung (die Datei war dann 3,7 statt 0,8 MB groß).
- Der Importer von Blender legt die Meshdaten Z-oben ab und lässt Vertices an UV-Nähten
  doppelt. Alle Maße im Skript stehen im Rohsystem der glTF-Datei (`zu_gltf`, `zu_blender`),
  und vor dem Verschließen eines Schnitts werden die Vertices auf der Schnittebene verschweißt,
  sonst schließt sich der Rand nicht.
- Importierte Objekte haben Quaternion-Drehung; `rotation_euler` wirkt erst nach
  `rotation_mode = 'XYZ'`.
- Godot legt beim Import die Texturen neben das Modell (`siege_engine_Image_0.jpg` usw.). Sie
  gehören zum Modell und werden bei jedem Import neu geschrieben.
- Die Räder der Feuerramme sind nicht ganz rund und nicht gleich groß (Radius 0,225 bis
  0,238 m), und das gebackene Licht dreht sich mit. Bei Spielgröße fällt beides kaum auf.

## Bolzenwerfer (seit 2026-12-11, mit Drehturm seit 2026-12-12)

Nutzervorgabe 2026-12-11: eine dicke Armbrust mit einer Dampfmaschine, deren Riemen den
Spannmechanismus antreibt; Holz wie bei Feuerramme und Gebäuden; Animationen für Fahren,
Verankern, Feuern und Nachladen. Nutzervorgabe 2026-12-12: nur die Armbrust schwenkt, auf einem
Turm, 200° nach vorn; das Pleuel kommt aus dem Turm und **schiebt** die Sehne zurück (beim alten
Modell zog es); der Riemen ist hell. Das Modell entsteht komplett aus Code, Formen und Texturen,
wie die Gebäude in `tools\gebaeude`.

| | |
|---|---|
| Skript | `bolzenwerfer_turm_bauen.py` (Blender; Maße oben unter „Stellschrauben“, in Spielkoordinaten: x quer, y hoch, z vorn) |
| Ausgang | `assets\models\units\crossbow_flak.glb` (rund 4 900 Dreiecke, 2,4 m lang, 2,0 m breit über die Wurfarme, Schlot 1,4 m hoch) |
| Texturen | `texturen_bolzenwerfer_turm\*.png`, gerechnet; dieselben Bytes stecken im GLB |
| Protokoll | `bau_protokoll_bolzenwerfer_turm.txt` (Knoten, Dreiecke, Kurbeltrieb, Federweg, Freigang, Abstände, die Vertragszahlen) |
| Prüfbilder | `bilder_bolzenwerfer_turm\blender_*.png` aus Blender (Ansichten, Turm bei +60/+100/−100°, Mechanik in fünf Stellungen); `bilder_bolzenwerfer\` aus `tests\diag_flak_model.gd` (Spiel-Renderer, dazu `messwerte.txt`) |

Bauen, importieren und die Bilder aus dem Spiel-Renderer schreiben in einem Lauf (Bash, wartet
auf Blender; `nur-bauen` als Argument lässt Import und Bilder weg; `turm_bauen.sh` baut ebenfalls
nur in Blender):

```powershell
bash tools/fahrzeuge/bauen_und_zeigen.sh
```

### Aufbau

Lafette auf vier Bohlenrädern mit Eisenreifen, hinten ein Deck mit der Dampfmaschine: stehender
Kessel mit Schlot, Zylinder, Schwungrad und Riemenscheibe. Vorn auf einem Drehkranz der Turm mit
der Armbrust: Trommel, zwei Wangen, Schaft, zwei Wurfarme mit Eisenbändern in einer Klammer,
darüber das offene Magazin. Der Riemen läuft auf die Turmscheibe hinter dem Turm; Winkelgetriebe
und Schnecke führen (unsichtbar) durch die Turmachse auf die Kurbel in der linken Wange. Die Kurbel
dreht je Schuss einmal; das Pleuel schiebt den Spannschieber zurück, seine Klaue drückt die Sehne
in die Kerbe (hinterer Totpunkt, Phase 0,480), dann läuft er wieder vor. Die Ruhelage des Modells
ist die gespannte Armbrust mit dem Schieber vorn, geradem Turm und eingeklappten Stützen.

### Knoten, die das Spiel bewegt

Das Spiel liest Kurbelradius, Pleuellänge, Hub, Totpunkte, Kerbe und Klauenabstand aus der
Ruhelage der Knoten (`scripts\units\flak_rig.gd`, `FlakRig.setup`). Fest vereinbart sind nur
die Zahlen in der letzten Tabelle; sie stehen oben im Bauskript und als Konstanten in `FlakRig`,
das Bauskript schreibt sie in die Protokollzeile „Vertrag“.

| Knoten | Bewegung (`CrossbowFlak._tick_visual` → `FlakRig`) |
|---|---|
| `Wheel_FL` `Wheel_FR` `Wheel_RL` `Wheel_RR` | rollen mit der Strecke (`CrewedVehicle._spin_wheels`). Scheiben und Schwungrad heißen bewusst nicht `Wheel…`. |
| `Turret` | leerer Knoten in der Turmachse auf dem Drehkranz (x 0, y 0,52, z 0,62 = `CrossbowFlak.TURRET_PIVOT_OFFSET`); dreht um y (`pose_turret`, positiv nach links). Kinder: `TurretBody`, `Crank`, `Rod`, `Slider`, `Limb_L`, `Limb_R`, `Bolt`, `Magazine`. Alle Maße unten im Turmraum. |
| `Crank` | Kurbelscheibe, Ursprung auf der Achse; dreht je Schuss einmal um +x (Phase 0 und 1 = Ruhelage = vorderer Totpunkt). |
| `Rod` | Pleuel, Ursprung im Kurbelzapfen; das andere Ende liegt (in y und z) im Ursprung von `Slider`. |
| `Slider` | Spannschieber, Ursprung im Pleuelzapfen (hinter der Kurbel); gleitet in z. Die Klaue vorn liegt in der Ruhelage knapp vor der entspannten Sehne. |
| `Limb_L` `Limb_R` | Wurfarme, Ursprung in der Wurzel; federn um y nach vorn, wenn die Sehne frei ist. |
| `String_L` `String_R` | Sehnenhälften, Kinder der Wurfarme, Ursprung in der Armspitze; das Netz ist 1 m lang entlang lokal +z und wird vom Spiel zur Kerbe gerichtet und gestreckt. |
| `Bolt` | Bolzen in der Rinne; unsichtbar vom Schuss bis Phase 0,9, bei leerem Magazin und beim Nachladen. |
| `Magazine`, `MagazineBolts` | Magazin, Ursprung im vorderen Gelenk, klappt beim Nachladen um x hoch; der Stapel (Kind, Ursprung am Boden) wird in y auf den Füllstand skaliert. |
| `TowerPulley`, `Pulley`, `Belt` | Turmscheibe (fest am Wagen), Riemenscheibe der Maschine, Riemen; das Spiel dreht die Scheiben mit der Kurbel und verschiebt die Riementextur in v (eigene Materialkopie je Fahrzeug). |
| `Flywheel`, `Piston` | Schwungrad und Kolbenstange der Dampfmaschine: Leerlauf, sobald jemand das Fahrzeug bedient, schneller bei Fahrt, am schnellsten beim Spannen. |
| `Anchor_FL` `Anchor_FR` `Anchor_Rear` | Stützbeine und Erdsporn; klappen um ihre **lokale x-Achse** aus (`FLAK_DEPLOY_TIME`). |
| `Chimney` | leerer Knoten an der Schlotmündung: dort entstehen die Dampfwolken (eine je Schwungradumdrehung). |
| `Flag` | Wimpel, helle Leinentextur × Stammesfarbe. |

| Vertragszahl | Bauskript | `FlakRig` / Spiel | Wert |
|---|---|---|---|
| Federweg der Wurfarme | `ARM_FEDERWEG` (berechnet) | `LIMB_RELAX` | 0,0683 rad |
| Schwenk von Stützen und Sporn | `ANKER_SCHWENK` | `ANCHOR_SWING` | 2,2 rad |
| Turmscheibe je Kurbelumdrehung | `TURMSCHEIBE_UEBERSETZUNG` | `TOWER_PULLEY_RATIO` | 3 |
| Riemenscheibe je Turmscheibenumdrehung | `TS_R / SCHEIBE_R` | `ENGINE_PULLEY_SHARE` | 0,7386 |
| Riementextur je Turmscheibenumdrehung | Protokollzeile „Vertrag“ | `BELT_UV_PER_TURN` | 1,7975 (ändert sich mit Riemenlänge oder -dicke) |
| Magazin beim Nachladen | `MAGAZIN_KIPP` | `MAGAZINE_TILT` | 0,85 rad |
| Kolbenhub | `KOLBEN_HUB` | `PISTON_STROKE` | 0,06 m |
| Schwenkbereich des Turms | `SCHWENK_GRAD` | `Balance.FLAK_TURRET_ARC` | ±100° |
| Turmachse vor der Wagenmitte | `TURM_Z` | `CrossbowFlak.TURRET_PIVOT_OFFSET` | 0,62 m |

### Was die Animationen zeigen

- **Fahren:** Räder rollen, das Schwungrad läuft schneller, der Schlot pufft öfter; der Turm
  steht gerade.
- **Verankern:** zwei Stützbeine fallen vorn schräg nach außen, hinten der Erdsporn (langsam los,
  kleiner Rückprall am Boden); beim Aufnehmen umgekehrt.
- **Schwenken:** abgestellt schwenkt nur der Turm (5 rad/s, ±100°); liegt ein Ziel außerhalb,
  nimmt der Wagen die Stützen auf, dreht sich und stellt wieder ab (Spiellogik in
  `docs\game_spec.md`, Bolzenwerfer, „Drehturm“).
- **Feuern:** die Sehne schnellt in 0,035 s nach vorn bis an die Klaue und zittert kurz (nie
  durch die Klaue); das Pleuel schiebt den Schieber zurück, die Klaue drückt die Sehne in die
  Kerbe, die Wurfarme biegen sich mit; dann läuft der Schieber wieder vor. Bei Phase 0,9 liegt der
  nächste Bolzen in der Rinne. Turmscheibe, Riemen und Riemenscheibe laufen dabei mit.
- **Nachladen:** das Magazin klappt in den ersten 15 % der Zeit hoch, der Stapel füllt sich,
  in den letzten 15 % klappt es zu (`FlakRig.reload_tilt`, `reload_fill`). Sonst zeigt die
  Stapelhöhe den Munitionsstand.

### Turm und Mechanik im Einzelnen

- **Turm:** Achse x 0, z 0,62. Fest: runde Grundplatte auf den Holmen, eiserner Drehkranz.
  Drehend (Knoten `Turret`, dreht um y): Trommel, zwei Wangen neben dem Schaft, Schaft (jetzt
  z 0,02 bis 1,02), Bogenklammer, Abzug, Magazin, Wurfarme mit Sehnen, Kurbel, Pleuel, Schieber.
- **Antrieb:** Riemen von der Riemenscheibe der Maschine auf die Turmscheibe (`TowerPulley`) hinter
  dem Turm; daneben ein Winkelgetriebe, ein Wellentunnel unter der Grundplatte zur Turmachse.
- **Kurbeltrieb (schiebt):** Kurbelscheibe `Crank` außen vor der linken Wange (y 0,71, Radius
  0,125, Scheibe 3 mm vor der Wange), Pleuel `Rod` 0,40 m. Die Trommel ist schmaler als der
  Wangenabstand (Radius 0,16), damit Scheibe und Pleuel nicht in den Turm ragen. Der Schieber `Slider` läuft im Schaft; sichtbar sind sein Zapfen im
  Schlitz links und vorn die Klaue (zwei Finger beidseits der Bolzenrinne). Phase 0 = Ruhelage =
  vorderer Totpunkt, Schieber vorn, Sehne gespannt in der Kerbe. Nach dem Schuss liegt die Sehne an
  der Klaue; bis Phase 0,480 schiebt die Klaue sie in die Kerbe (Hub 0,254 m, Kerbe z 0,470), dann
  läuft der Schieber wieder vor.
- **Wurfarme:** Der Federweg wird so gerechnet, dass die Sehne gespannt so lang ist wie
  entspannt (0,068 rad; der kürzere Spannweg biegt sie weniger als beim alten Modell).
- **Freigang:** Das Skript schwenkt den Turm in 10°-Schritten über ±100°, in elf Phasen, mit
  Stützen ein und aus, und prüft mit BVH-Bäumen, ob ein Turmteil ein festes Teil berührt (gewollte
  Auflage auf dem Kranz ausgenommen). Danach misst es über eine ganze Umdrehung in 1-%-Schritten
  den wirklichen kleinsten Abstand von Kurbel und Pleuel zu Turmkörper und Wagen und markiert
  alles unter 2 mm mit „ZU NAH“. Die Überlappungsprüfung allein hatte im ersten Entwurf die in die
  Trommel ragende Scheibe nicht gefunden (Turmteile untereinander waren nicht geprüft, der tiefste
  Kurbelstand lag zwischen den Phasen). Stand: Pleuel ≥ 16 mm, Kurbelscheibe 3 mm zur Wange.
- Damit der Turm frei schwenkt, fällt das Dampfrohr jetzt hinten am Zylinder herab (z −0,45).


### Stolpersteine

- Texturen schreibt das Skript selbst als PNG ohne Farbprofil (wie `tools\gebaeude`); die
  ICC-Falle der JPEG-Modelle gibt es hier nicht.
- Flächen werden mit ausdrücklicher Außenrichtung angelegt (`Teil.flaeche(..., aussen)`), nicht
  nachträglich ausgerichtet. Ein neuer Drehkörper (`dreh`) braucht sein Profil so, dass die
  Außenseite rechts vom Profilweg liegt.
- Eisenbänder (`eisenband`) brauchen `v_fit=True`: v läuft einmal quer über das Band, sonst
  sitzen helle Kante und Nieten irgendwo.
- Nach dem Bau prüft `tests\test_flak.gd` (`test_flak_model_carries_the_cocking_mechanism`), dass
  alle Knoten da sind, die Turmteile am `Turret` hängen, die Ruhelage der vordere Totpunkt ist und
  die Sehne nie durch die Klaue geht.
- Fehlt `crossbow_flak.glb`, zeigt das Spiel wieder den Platzhalter aus Grundkörpern (dessen Bogen
  schwenkt ebenfalls mit dem Turmwinkel).
- Ein neuer Turmteil muss in `AM_TURM` des Bauskripts stehen, sonst dreht er nicht mit und die
  Freigangprüfung behandelt ihn als fest.

### Altes Modell ohne Turm

`bolzenwerfer_bauen.py` (bis 2026-12-12 das Spielmodell: Spannrad am Schaft, Pleuel zieht die Sehne,
Ruhelage hinterer Totpunkt) bleibt zum Vergleich. Es schreibt nur noch nach
`ausgang_alt\crossbow_flak_alt.glb` (mit `.gdignore`, Godot importiert es nicht), Texturen nach
`texturen_bolzenwerfer\`, Protokoll `bau_protokoll_bolzenwerfer.txt`. Aufruf wie oben im Abschnitt
„Bauen“ mit `bolzenwerfer_bauen.py`. Sein Vertrag (Federweg 0,168 rad, Riementextur 6,9093 je
Spannradumdrehung, Knoten `CockWheel`) passt nicht mehr zu `FlakRig`.
