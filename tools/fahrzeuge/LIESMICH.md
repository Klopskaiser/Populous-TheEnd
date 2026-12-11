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

## Bolzenwerfer (seit 2026-12-11)

Nutzervorgabe: eine dicke Armbrust mit einer Dampfmaschine, deren Riemen ein Rad zum
Zurückziehen der Sehne antreibt; Holz wie bei Feuerramme und Gebäuden; Animationen für Fahren,
Verankern, Feuern und Nachladen. Das Modell entsteht komplett aus Code, Formen und Texturen,
wie die Gebäude in `tools\gebaeude`.

| | |
|---|---|
| Skript | `bolzenwerfer_bauen.py` (Blender; Maße oben unter „Stellschrauben“, in Spielkoordinaten: x quer, y hoch, z vorn) |
| Ausgang | `assets\models\units\crossbow_flak.glb` (rund 4 000 Dreiecke, 2,4 m lang, 1,9 m breit über die Wurfarme, Schlot 1,4 m hoch) |
| Texturen | `texturen_bolzenwerfer\*.png`, gerechnet (Holz und Radscheibe 256 px, sonst 32 bis 128 px); dieselben Bytes stecken im GLB |
| Protokoll | `bau_protokoll_bolzenwerfer.txt` (Knoten, Dreiecke, Kurbeltrieb, die Vertragszahlen) |
| Prüfbilder | `bilder_bolzenwerfer\`: `blender_*.png` aus Blender, die übrigen aus `tests\diag_flak_model.gd` |

Bauen, importieren und die Bilder aus dem Spiel-Renderer schreiben in einem Lauf (Bash, wartet
auf Blender; `nur-bauen` als Argument lässt Import und Bilder weg):

```powershell
bash tools/fahrzeuge/bauen_und_zeigen.sh
```

### Aufbau

Lafette auf vier Bohlenrädern mit Eisenreifen, hinten ein Deck. Vorn die Armbrust: Schaft auf
einem Bock, zwei Wurfarme mit Eisenbändern in einer Klammer, darüber das offene Magazin. Hinten
die Dampfmaschine: stehender Kessel mit Schlot, Zylinder, Schwungrad und Riemenscheibe. Der Riemen
läuft auf das Spannrad links am Schaft. Das Spannrad dreht je Schuss einmal: Kurbelzapfen und
Pleuel schieben den Spannschlitten vor, er fasst die Sehne am vorderen Totpunkt (Phase 0,52) und
zieht sie zurück. Die Ruhelage des Modells ist die gespannte Armbrust mit eingeklappten Stützen.

### Knoten, die das Spiel bewegt

Das Spiel liest Kurbelradius, Pleuellänge, Auszug und Totpunkte aus der Ruhelage der Knoten
(`scripts\units\flak_rig.gd`, `FlakRig.setup`). Fest vereinbart sind nur die Winkel in der
letzten Tabelle; sie stehen oben im Bauskript und als Konstanten in `FlakRig`.

| Knoten | Bewegung (`CrossbowFlak._tick_visual` → `FlakRig`) |
|---|---|
| `Wheel_FL` `Wheel_FR` `Wheel_RL` `Wheel_RR` | rollen mit der Strecke (`CrewedVehicle._spin_wheels`). Spannrad und Schwungrad heißen bewusst nicht `Wheel…`. |
| `CockWheel` | Spannrad, Ursprung auf der Achse; dreht je Schuss einmal um +x (Phase 0 und 1 = gespannt). |
| `Rod` | Pleuel, Ursprung im Kurbelzapfen; das andere Ende liegt (in y und z) im Ursprung von `Slider`. |
| `Slider` | Spannschlitten, Ursprung im Pleuelzapfen; gleitet in z. Die Sehnenkerbe liegt 0,08 m dahinter. |
| `Limb_L` `Limb_R` | Wurfarme, Ursprung in der Wurzel; federn um y nach vorn, wenn die Sehne frei ist. |
| `String_L` `String_R` | Sehnenhälften, Kinder der Wurfarme, Ursprung in der Armspitze; das Netz ist 1 m lang entlang lokal +z und wird vom Spiel zur Kerbe gerichtet und gestreckt. |
| `Bolt` | Bolzen in der Rinne; unsichtbar vom Schuss bis Phase 0,9, bei leerem Magazin und beim Nachladen. |
| `Magazine`, `MagazineBolts` | Magazin, Ursprung im vorderen Gelenk, klappt beim Nachladen um x hoch; der Stapel (Kind, Ursprung am Boden) wird in y auf den Füllstand skaliert. |
| `Pulley`, `Belt` | Riemenscheibe und Riemen; das Spiel verschiebt die Riementextur in v (eigene Materialkopie je Fahrzeug). |
| `Flywheel`, `Piston` | Schwungrad und Kolbenstange der Dampfmaschine: Leerlauf, sobald jemand das Fahrzeug bedient, schneller bei Fahrt, am schnellsten beim Spannen. |
| `Anchor_FL` `Anchor_FR` `Anchor_Rear` | Stützbeine und Erdsporn; klappen um ihre **lokale x-Achse** aus (`FLAK_DEPLOY_TIME`). |
| `Chimney` | leerer Knoten an der Schlotmündung: dort entstehen die Dampfwolken (eine je Schwungradumdrehung). |
| `Flag` | Wimpel, helle Leinentextur × Stammesfarbe. |

| Vertragszahl | Bauskript | `FlakRig` | Wert |
|---|---|---|---|
| Federweg der Wurfarme | `ARM_FEDERWEG` | `LIMB_RELAX` | 0,168 rad |
| Schwenk von Stützen und Sporn | `ANKER_SCHWENK` | `ANCHOR_SWING` | 2,2 rad |
| Riemenscheibe je Spannrad-Umdrehung | `RIEMEN_UEBERSETZUNG` | `BELT_RATIO` | 3 |
| Riementextur je Spannrad-Umdrehung | Protokollzeile „Vertrag“ | `BELT_UV_PER_TURN` | 6,9093 (ändert sich mit Riemenlänge oder -dicke) |
| Magazin beim Nachladen | `MAGAZIN_KIPP` | `MAGAZINE_TILT` | 0,85 rad |
| Kolbenhub | `KOLBEN_HUB` | `PISTON_STROKE` | 0,06 m |

### Was die vier Animationen zeigen

- **Fahren:** Räder rollen, das Schwungrad läuft schneller, der Schlot pufft öfter.
- **Verankern:** zwei Stützbeine fallen vorn schräg nach außen, hinten der Erdsporn (langsam los,
  kleiner Rückprall am Boden); beim Aufnehmen umgekehrt.
- **Feuern:** die Sehne schnellt in 0,035 s nach vorn und zittert kurz; der Schlitten läuft vor,
  fasst sie und zieht sie zurück, die Wurfarme biegen sich mit; bei Phase 0,9 liegt der nächste
  Bolzen in der Rinne. Riemen und Riemenscheibe laufen dabei mit.
- **Nachladen:** das Magazin klappt in den ersten 15 % der Zeit hoch, der Stapel füllt sich,
  in den letzten 15 % klappt es zu (`FlakRig.reload_tilt`, `reload_fill`). Sonst zeigt die
  Stapelhöhe den Munitionsstand.

### Stolpersteine

- Texturen schreibt das Skript selbst als PNG ohne Farbprofil (wie `tools\gebaeude`); die
  ICC-Falle der JPEG-Modelle gibt es hier nicht.
- Flächen werden mit ausdrücklicher Außenrichtung angelegt (`Teil.flaeche(..., aussen)`), nicht
  nachträglich ausgerichtet. Ein neuer Drehkörper (`dreh`) braucht sein Profil so, dass die
  Außenseite rechts vom Profilweg liegt.
- Eisenbänder (`eisenband`) brauchen `v_fit=True`: v läuft einmal quer über das Band, sonst
  sitzen helle Kante und Nieten irgendwo.
- Nach dem Bau prüft `tests\test_flak.gd` (`test_flak_model_carries_the_cocking_mechanism`), dass
  alle Knoten da sind und die Ruhelage der hintere Totpunkt ist.
- Fehlt `crossbow_flak.glb`, zeigt das Spiel wieder den Platzhalter aus Grundkörpern.
