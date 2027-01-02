# Populous-TheEnd — Spielspezifikation

> **Maßgeblich dafür, *was* gebaut wird** (Mechaniken, Werte, Nutzervorgaben). Arbeitsweise,
> Befehle und Konventionen stehen in [../CLAUDE.md](../CLAUDE.md); Phasenpläne und Ist-Stand in
> `plans\00_overview.md` und `plans\PROGRESS.md`; eine knappere Werteübersicht in
> [game_mechanics.md](game_mechanics.md).
>
> **Herkunft:** Bis 2026-12-05 standen diese Abschnitte in der `CLAUDE.md`. Die Nummern sind
> unverändert, ältere Verweise wie „CLAUDE.md §4" meinen also §4 dieser Datei.
>
> **Pflege:** Neue Nutzervorgaben und geänderte Werte hier nachtragen (mit Datum und
> Code-Bezeichner), nicht in der `CLAUDE.md`.

---

## 3. Grafik & Rendering

- **Terrain:** 3D-Terrain. **Wichtig für die Architektur:** Das Terrain muss zur Laufzeit
  verformbar sein (Zauber *Landbridge* hebt Land an; optional später weitere Verformung).
  Deshalb kein statisches Mesh, sondern ein **Heightmap-basiertes Mesh**, dessen Höhenwerte
  zur Laufzeit geändert und neu vernetzt werden können (inkl. Aktualisierung von Kollision
  und Navigation).
- **Die Welt ist eine Scheibe im Weltall (Phase 10j).** Begehbar ist nur der in das
  quadratische Höhenraster **einbeschriebene Kreis**; außerhalb ist der **Void** —
  kein Boden, keine Zelle, kein Mesh. Einziger Hebel ist die Maske in
  `TerrainData.is_walkable()`/`is_grass()`: weil `NavGrid.update_region()` der
  **einzige** Solidity-Writer ist, ziehen A-Stern, PathWorker, Fahrzeuggitter,
  Insel-Labels, Baum-/Einheiten-Spawns und `can_place_at` automatisch mit. Ein
  Terrain-Zauber kann die Scheibe damit **nicht vergrößern**. **Bauplätze** brauchen
  zusätzlich, dass Grundriss **und ein Ring von einer Zelle darum** auf der Scheibe
  liegen (`TribeCommands.fits_on_disc`, `PLACE_RIM_MARGIN`, Bugfix 2026-11-16 — vorher
  ragte eine Baustelle über den runden Rand, hing halb im Leeren und die Bauarbeiter
  fielen hinunter). `has_ground(x, z)`
  antwortet auf „ist hier Boden?" — `get_height()` clampt seine Eingaben weiterhin
  und liefert draußen die Randhöhe, ist also KEINE Gültigkeitsprüfung.
  Rand: Die Silhouette ist **rund**, weil `vertex_mesh_xz()` die Mesh-Randvertices
  radial auf den Kreis zieht (Begehbarkeit bleibt zellbasiert). Darunter kurze
  Felskante und ein **umgedrehter Kegel mit abgerundeter Spitze** (`TerrainRim`);
  Wasserfall nur dort, wo der Rand unter der Wasserlinie liegt (heute nur die Insel) —
  er stürzt **senkrecht** und folgt dem Kegel bewusst nicht. Hintergrund ist ein
  **Sternenhimmel** (`shaders/starfield.gdshader`); das Ambient-Licht bleibt
  zwingend `AMBIENT_SOURCE_COLOR`, sonst wird die Karte unlesbar dunkel.
- **Gebäude:** 3D-Modelle (platzierbar auf dem Terrain, an Geländehöhe ausgerichtet).
- **Einheiten:** **2D-Sprites mit Billboarding** – `Sprite3D`/`AnimatedSprite3D` mit
  `billboard = BILLBOARD_ENABLED`, immer zur Kamera gedreht.
  Benötigte Animationen pro Einheit: **Idle, Walk, Attack, Cast** (Cast nur Schamanin/Prediger).
  **Idle läuft NICHT in Dauerschleife:** eine herumstehende Einheit hält ihre
  **Ruhepose** (`stand`, eine Spalte je Blickrichtung) und spielt die Idle-Animation
  im Schnitt alle 8 s **einmal** daraus heraus — gestreut über die Einheiten
  (`Balance.UNIT_IDLE_ANIM_INTERVAL`/`_JITTER`, `UnitRenderer.idle_frame`), weil
  hunderte dauernd wippende Figuren das Spielbild unruhig machten. Der Zeitpunkt ist
  **gehasht statt gewürfelt** (kein `randf()`, damit der geseedete Test-RNG-Strom
  unberührt bleibt) und deshalb zustandslos. Fehlt `stand.png`, ruht die Einheit auf
  **Frame 1 ihres eigenen `idle.png`** — die einzige Animation, deren Fehlen nicht
  auf den Platzhalter zurückfällt.
  **Liegende Posen (`dead`, `airborne`) stehen aufrecht in der hochkanten
  Sprite-Zelle und werden vom Renderer um 90° auf dem Bildschirm gerollt**
  (`PlaceholderSprites.FLAT_ANIMS`, `UnitRenderer.LIE_ROLL`): so wird die
  **lange** Zellachse zur Körperlänge und die Leiche ist so lang wie die Figur
  hoch — liegend in die Zelle gezeichnet wäre sie nur 0,96 statt 1,44 m. Der Roll
  ist **eine feste Richtung** (im Uhrzeigersinn, Zelloberkante nach rechts); welche
  Körperseite man sieht, trägt die **Zeichnung**. Beide liegenden Posen sind
  **blickrichtungslos** (`PlaceholderSprites.VIEWLESS_POSES`) — ein Körper am Boden
  oder in der Luft hat keine Vorderseite, um die die Kamera laufen könnte. Die acht
  Slots ihrer Atlas-Zeile tragen deshalb **Varianten** statt Ansichten, gespiegelt
  wird nichts, und ein geliefertes Sheet hat **eine Zeile je Variante**:
  - **`dead`** hat zwei Varianten — `dead_back.png` (liegt auf dem **Rücken**,
    also von der Vorderseite gezeichnet, Gesicht sichtbar) und `dead_front.png`
    (liegt auf dem **Bauch**, also ihr Rücken gezeichnet). Der Dateiname meint
    die **Lage**, nicht die sichtbare Seite. Welche eine Einheit bekommt, wird
    einmal je Einheit gewürfelt: **40 %** Bauchlage
    (`Balance.LIE_FACE_DOWN_CHANCE`). Beide Dateien oder keine.
  - **`airborne`** fällt immer bauchwärts und hat deshalb nur **eine** Variante
    (Platzhalter: die `back`-Ansicht, also der Rücken zum Betrachter).
  - **Leichen und Flug von Krieger, Techniker und Schamanin (Nutzervorgabe
    2026-12-11):** nicht von oben gezeichnet, sondern **liegend schräg von der
    Seite gerendert**. Das Querbild (96 × 64) steht um 90° gegen den Uhrzeigersinn
    gedreht in der Zelle, der Roll des Renderers legt es wieder hin — am Spielcode
    ändert sich dafür nichts.
    Leichen (Kamera 32° über dem Horizont): beide in **Bauchlage** und leicht
    schräg auf dem Boden, `dead_back.png` mit dem Kopf links und näher an der
    Kamera, `dead_front.png` mit dem Kopf rechts und weiter weg; die Dateinamen
    bezeichnen bei diesen Einheiten nur noch die zwei Varianten.
    Flug (Kamera 28°): wie im Windkanal — waagerecht, **Bauch nach unten**, und die
    Bilderfolge **dreht die Figur um ihre Hochachse** (8 Bilder = eine Umdrehung,
    8 fps), Arme und Beine rudern um das Gleichgewicht. Keine Drehung in der
    Bildebene. (Ein Zwischenstand vom selben Tag zeigte den Flug aufrecht und ohne
    Roll; das war ein Missverständnis und ist zurückgenommen.)
  `roll` (Purzeln am Boden) und `drown` bleiben aufrecht und behalten ihre acht
  Ansichten.
  **Krieger und Techniker aus einer 3D-Figur (Nutzervorgabe 2026-12-10):** beide sind
  derselbe Typ wie der Brave mit anderer Ausrüstung (Krieger: Helm, Brustpanzer, Schild,
  Schwert; Techniker: Stirnband, Lederschürze, Hammer) und tragen denselben Lendenschurz.
  **Der Lendenschurz trägt die Stammesfarbe** (`<anim>_mask.png`, im Farbsheet fast weiß).
  Die Sheets rendert `tools/einheiten` (Blender); Aufruf, Animationen und Einbau stehen in
  `tools/einheiten/LIESMICH.md`. Der Techniker hat damit erstmals eigene Sheets
  (`assets/units/technician`, auch `attack`, `jump`, `carry`, `carry_walk`).
  **Brave aus derselben Figur (Nutzervorgabe 2026-12-11):** auch der Brave wird gerendert
  (Einheit `brave` in `tools/einheiten`), die Sheets aus dem Bildgenerator sind ersetzt. Er
  trägt nur Haar und Lendenschurz, kein Werkzeug; alle 15 Animationen kommen jetzt aus
  Sheets (`assets/units/brave`, neu: `kick`, `shove`, `attack`, `jump`, `carry`,
  `carry_walk`, `drown`, echtes `stand` und `idle`, Masken für die Stammesfarbe). Leichen
  und Flug folgen der Vorgabe vom selben Tag (Bauchlage schräg von der Seite, Flug wie im
  Windkanal). Arbeiten (`attack`) ist ein „Lufthammer“: die Faust hämmert wie mit einem
  unsichtbaren Hammer (Nutzervorgabe; die erste Fassung mit zwei nach unten schlagenden
  Armen war abgelehnt). Beim Hüpfen (`jump`, Einebnen) sind die Knie hoch angezogen, und
  **das Hüpfen läuft langsamer** (Nutzervorgabe): `UnitRenderer.HOP_RATE` 0,008 rad/ms =
  393 ms je Sprung (vorher 0,012 = 262 ms), Höhe `HOP_HEIGHT` 0,35 m unverändert. Rein
  optisch, die Einebnungsdauer (`Brave.FLATTEN_RATE`) ändert sich nicht.
  **Feuerkrieger und Prediger aus derselben Figur (Nutzervorgabe 2026-12-11 abends):** beide
  werden nach Vorlagenbildern des Nutzers gerendert (Einheiten `feuerkrieger` und `priester`
  in `tools/einheiten`), ihre Sheets aus dem Bildgenerator sind ersetzt; damit kommt keine
  Fußeinheit mehr aus dem Generator. Grundlage ist der Brave. Der **Feuerkrieger** trägt
  einen offenen Helm mit Hörnern und den Lendenschurz in Stammesfarbe und **hat Feuerbälle
  als Hände**. Der **Prediger** trägt Doktorhut, eine ärmellose graue Robe mit Schärpe und
  ein rotes Buch in der Linken; die Robe verdeckt den Lendenschurz, bei ihm trägt die
  **Mütze die Stammesfarbe**. Animationen nach Vorgabe: Prediger `cast` (Predigen): das Buch
  aufgeschlagen in einer Hand, die andere gestikuliert, der Blick geht mit ein paar
  Kopfbewegungen in die Menge; `punch`: er haut mit dem Buch zu; `idle`: er wirft das Buch
  hoch und fängt es. Feuerkrieger `idle`: er steckt die Hände zusammen, daraus schießt eine
  Flamme bis zum Kopf hoch; `throw` (Fernangriff): leicht gebückt, fester Stand, die Arme
  angewinkelt und beide zusammen, daraus schießt der Feuerball. Weil das Spiel `throw` mit
  dem Schuss startet (`Firewarrior._tick_attack` setzt `anim_start_ms`), ist Bild 1 der
  Abschuss; über die restlichen 1,4 s (`Balance.FIREWARRIOR_FIRE_COOLDOWN`) wächst zwischen
  den Händen der nächste Ball. Beide haben jetzt alle Animationen als Sheet (neu beim
  Feuerkrieger: `kick`, `shove`, `punch`, `roll`, `drown`; beim Prediger: `walk`, `cast`,
  `punch`, `shove`, `kick`, `sit`, `roll`, `drown`, echtes `idle`), Leichen und Flug wie
  bei den anderen Einheiten (liegend schräg von der Seite). Die Leiche des Feuerkriegers
  ist ohne Flammen. Am Spielcode ist nichts geändert. Standbilder aus dem Renderer des
  Spiels: `tests/diag_unit_sprites_look.gd`.

- **Wirbelsturm-Optik (2026-11-15):** der Trichter ist reine Shader-Arbeit
  (`TornadoVisual`, `shaders/tornado_funnel.gdshader`, `tornado_specks.gdshader`) —
  vier Draw Calls je Tornado, kein Tick im Stand, keine Partikel, kein Bildschirm-
  oder Tiefenpuffer-Zugriff. **Hochgewirbelte Einheiten müssen erkennbar bleiben
  (Nutzervorgabe):** der dichte Kern bleibt innerhalb der Reiterbahn
  (`0,8 * radius_at_height`), und vor einem Reiter liegt höchstens die dünne
  kameranahe Schleierwand. Beide Regeln stehen als Konstanten in `TornadoVisual`;
  beim Nachstellen der Optik `tests/diag_tornado_look.gd` laufen lassen (rendert
  Standbilder mit Sprites auf der Reiterbahn, **ohne** `--headless`).

- **Katapult-Einschlag (Nutzervorgabe 2026-11-23):** Schockwelle **20 Schaden in 3 m** (`SIEGE_SHOT_SHOCK_*`, vorher
  15 in 2 m; der Luftschuss 6 m). Die Lavapfütze (0,8 m) zeigt seitdem genau ihren Zündradius: die Abdeckung der
  `LavaSurge`-Decke rechnet der Shader je Bildpunkt aus den echten Sektorfronten (`radial_cover`, `fronts`,
  `LavaSurge._update_material`) statt aus den Ecken des 1-m-Rasters, das eine 0,8-m-Pfütze auf 1,2–1,9 m verschmierte;
  der Rand liegt mit halber Deckkraft auf der Front (`EDGE_HALF_ALPHA_COVER`, vorher 0,28 m außerhalb), bei kleinen
  Decken schmaler (`EDGE_SMALL_SHARE`). Gilt für jede `LavaSurge` (auch Vulkan), nicht für `LavaFlow`.
- **Katapult-Überarbeitung (Nutzervorgaben 2026-12-06):** Schock **30 statt 20** (`SIEGE_SHOT_SHOCK_DAMAGE`; Brave in
  2 statt 3 Treffern) im Radius **3,5 statt 3 m** (`SIEGE_SHOT_SHOCK_RADIUS`; der Luftschuss damit 7 m), Nachladen bei voller Crew **2,5 statt 3 s** (`SIEGE_COOLDOWN_FULL_CREW`), Aggro **22 statt 20 m**
  (`SIEGE_AGGRO_RADIUS`, gilt für die Gebäudesuche — Einheiten nimmt es weiter erst im Feuerband). Der Rahmen dreht wie
  die Feuerramme mit **2 rad/s** (`SIEGE_TURN_RATE`, `SiegeEngine._slew_heading`) und schießt erst auf 0,15 rad
  ausgerichtet (`SIEGE_AIM_TOLERANCE`). Gegen Einheiten **Vorhalt**: Ziel = Position + geschätzte Geschwindigkeit ×
  Flugzeit (`SiegeEngine.lead_point`, löst |d + v·t| = 12 t; `SiegeShot.flight_time`), die Geschwindigkeit aus der
  Positionsänderung (anfangs Mittelwert, nach `SIEGE_LEAD_SMOOTH_TIME` gleitend, gedeckelt `SIEGE_LEAD_MAX_SPEED`),
  geschossen frühestens nach `SIEGE_LEAD_MIN_TRACK`; ein Vorhaltepunkt außerhalb des Bands wird auf das Band gezogen.
  Der Stein fliegt fest 12 m/s — Techniker ändern nur die Nachladezeit (Test `test_technicians_do_not_change_the_stone_speed`).
  Wirkung gemessen mit `tests/diag_siege_damage.gd` (Volltreffer = Schock + Lava-Kontakt + Brand ≈ 110: tötet alles bis
  Prediger, Krieger überlebt knapp).
- **Katapult gegen Luftschiff-Insassen (Bugfix 2026-12-07, Nutzerreport):** Ein Insasse auf dem Deck ist für das
  Katapult **seine Hülle** (`SiegeEngine._hull_for`): die Zielsuche (`_nearest_enemy_unit`), jedes Aufschalten
  (`_begin_attack`) und ein Angriffsbefehl auf einen Insassen gehen auf das Luftschiff, und ein Ziel, das nach der
  Zielwahl einsteigt, wechselt im nächsten Tick auf die Hülle (`_tick_attack`, ein Befehl bleibt ein Befehl). Vorher
  zielte es auf den Insassen — nach Bodenabstand oft das nächste Ziel, gerade frisch eingestiegene —, schoss auf den
  Boden unter dem Schiff (nur ein Luftschiff-Ziel ergibt einen Luftschuss), und die flache Schockwelle traf die
  Deckbesatzung 10 m darüber, bis sie tot herabfiel, während die Hülle heil blieb. Dazu erreicht ein
  **Bodeneinschlag** keine Deckinsassen mehr (`SiegeShot._shockwave(…, reaches_deck)`); nur der Luftschuss an der
  Hülle trifft sie. Tests in `test_airship.gd` (`test_catapult_shoots_the_hull_not_the_deck_crew`,
  `test_catapult_follows_its_target_onto_the_airship`, `test_ground_burst_below_the_ship_spares_the_deck_crew`).
- **Lava-Optik (2026-11-15):** jede Lava (Decke `LavaSurge`, Strom `LavaFlow`) zeichnet mit
  `shaders/lava.gdshader` (`LavaCommon.make_material`): träge wälzende Schmelze, Krustenplatten,
  glühende Adern, ausgefranster Rand. Die Altersfarbe aus `LavaCommon.color_for` bleibt die
  Grundfarbe (hell = frisch und tödlich); der Shader bekommt je Vertex `UV.x` = Hitze und
  `UV.y` = Deckung. **Die Decke liegt auf dem GITTER DES GELÄNDES** (`LavaSurge._rebuild_mesh`:
  dieselben Vertices und dieselbe Dreiecksteilung wie `Terrain`, um `SURFACE_LIFT` 8 cm
  angehoben) — vorher schnitt ein polares Ringnetz Sehnen durch das gewölbte Gelände und der
  Fels stach durch (zweimal gemeldet). Der ausgefranste Rand ist keine Geometrie mehr.
- **Wasserfall (2026-11-15):** `shaders/waterfall.gdshader` ist **unshaded** (er hing als
  beleuchtete Fläche im Void und war fast schwarz) und rechnet den Fallanteil aus
  `height_tiles` — vorher las die Ausblendung `UV.y` als 0..1, obwohl es in Kacheln läuft, und
  der 34-m-Fall war schon 8 m unter der Kante unsichtbar. Der Vorhang hängt weiter senkrecht
  (Netz, Tests); nur an der Kante schießt das Wasser im Shader in einem kurzen Bogen hinaus
  (`arc_out` 1,4 m), dafür hat das Netz `TerrainRim.WATERFALL_ROWS`. **Fließrichtung:** `UV.y` wächst nach unten, ein fallendes Muster braucht also `y - t` — mit `y + t` kletterten die Streifen den Vorhang hinauf (Bugmeldung 2026-11-15, behoben). Beides ansehen mit
  `tests/diag_lava_waterfall_look.gd` (ohne `--headless`).
- **Bodentexturen und Meer (2026-12-05, Nutzermeldung: „Wassertextur erzeugt unschöne
  Rechtecke und passt nicht zur Wasserfallfarbe“):** `assets/textures/terrain/` ist jetzt
  belegt. `sand.png` (512²), `grass.png` (1024²) und `rock.png` (512²) sind aus Fotos
  aufbereitet: quadratisch zugeschnitten, Helligkeitsverlauf herausgerechnet, nahtlos
  gemacht. `water.png` (512²) ist **kein Farbbild mehr**, sondern eine erzeugte, nahtlose
  **Graustufen-Detailkarte** (Mittel 0,5). Erzeugt werden alle vier mit
  `tests/tool_terrain_textures.gd`, die Fotos liegen in `tools/terrain_textures/quelle/`
  (Anleitung `tools/terrain_textures/LIESMICH.md`). Import mit Mipmaps
  (`mipmaps/generate=true`), vorher flimmerten die Kacheln in der Ferne.
  `shaders/water.gdshader`: die Farbe kommt nur aus `deep`/`crest`, also denselben Uniforms
  wie beim Wasserfall. Die Karte hebt und senkt nur die Helligkeit um `detail_strength`
  (0,16). Vorher wurde ein ultramarinblaues Foto hineinmultipliziert, und das Meer wurde fast
  schwarzblau. Die Kachel ist fest `detail_tile_m` 22 m groß, gelesen in zwei gedrehten,
  gegeneinander treibenden Lagen. Vorher hing die Kachelgröße an der Kartengröße
  (`1000/size` m: 6,9 m Standard, 2,3 m riesig) und zeichnete das Rechteckgitter. Ohne
  `water.png` bleibt das Meer einfarbig wie bisher. Ansehen mit
  `tests/diag_terrain_look.gd` (ohne `--headless`).
  **Meerfarbe dunkler (2026-12-05, Nutzervorgabe „dunkleres Wasser, mehr wie in der
  Vorlage“):** `Terrain.COLOR_WATER` jetzt (0,0/0,01/0,34), `COLOR_WATER_HIGHLIGHT`
  (0,01/0,05/0,48). Das ist ein gesättigtes Königsblau fast ohne Rot- und Grünanteil. Das
  bisherige Paar (0,055/0,16/0,40 und 0,13/0,30/0,58) wirkte gerendert milchig hellblau.
  Gerendert misst das Meer jetzt etwa sRGB 0,08/0,20/0,72, das Wasserfoto des Asset-Pakets
  0,04/0,09/0,72. Der Wasserfall nutzt dieselben Werte und wird mit dunkler. Die
  Minimap-Farben `Minimap.COLOR_WATER`/`COLOR_WATER_DEEP` sind mitgezogen.
  **Übergang Meer → Wasserfall (2026-12-05, Nutzermeldung „am Rand ist so ein weißer Schein,
  wo es zum Wasserfall übergeht, was unrealistisch wirkt“):** Zwei Ursachen.
  (1) `waterfall.gdshader` mischte die oberen 5 % des Falls zu 60 % nach Weiß, ein flaches
  helles Band ohne Struktur. Jetzt ist die Kante glattes Wasser in Meerfarbe:
  `mix(deep, crest) * lip_gain` (1,3), denn der Vorhang ist unbeleuchtet, das Meer daneben
  beleuchtet. Dort ist er deckend. Streifen und Schaum kommen erst über `break_up` (22 % des
  Falls) dazu. Gemessen im Nahbild: Meer 0,075/0,215/0,744, Kante 0,072/0,214/0,754.
  (2) Zwischen der Schnittkante des Meeres und dem Vorhang klaffte ein Spalt, durch den Fels
  oder All als graue Linie zu sehen war. Die oberste Reihe des Vorhangs liegt jetzt
  `TerrainRim.WATERFALL_TUCK` (0,25 m) innerhalb des Randes auf `SEA_LEVEL`, also unter der
  deckenden Meeresfläche. Das Wasser kommt so unter der Kante hervor.

### Größe der Fußeinheiten (Nutzervorgabe 2026-12-12)
Alle Fußeinheiten (Sprite-Einheiten) teilen einen Größenfaktor: Ein normaler Mensch wird **1,65 m** groß
gezeichnet (`Balance.UNIT_HEIGHT`, vorher 1,23 m; Faktor `UNIT_SPRITE_SCALE` ≈ 1,34 auf die
96-px-Zelle von 1,44 m, in der die Figur ~82 px hoch steht, `UNIT_FIGURE_HEIGHT_AT_SCALE_1`), die
Schamanin **2 m** (`SHAMAN_HEIGHT`, Faktor ≈ 1,63; vorher 1,5-fach, ~1,85 m). `Unit.sprite_scale()` und
`Unit.figure_height()` liefern Faktor und Körpergröße. Mit dem Faktor wachsen Sprite, Rundschatten,
liegende Posen, Klickfläche, Sterne und Statussymbole, Flammen (`Unit.burn_fx_scale`), die Hüpfhöhe und
die Abschusshöhen: der Feuerball der Feuerkrieger verlässt die Hand bei 1,1/1,23 der Körpergröße
(`FIREWARRIOR_THROW_HEIGHT_FRAC`, `Firewarrior.throw_point`, jetzt ~1,48 m), der Feuerball-Zauber der
Schamanin bei 1,2/1,845 ihrer Größe (`SHAMAN_CAST_HEIGHT_FRAC`, jetzt ~1,3 m). Unverändert bleiben
Laufwege, Abstände, Reichweiten, Treffer und wo Geschosse einschlagen, ebenso Fahrzeuge und Golems
(eigene Modelle) und die Feuerkrieger auf Turm und Luftschiffdeck, die wie bisher vom Standplatz werfen.

### Größere Schamanin (Nutzervorgabe 2026-12-11 abends; seit 2026-12-12 2 m, siehe oben)
Die Schamanin wird 1,5-mal so groß gezeichnet wie die übrigen Fußeinheiten
(`Balance.SHAMAN_SPRITE_SCALE`, `Unit.sprite_scale`), damit man sie in der Masse findet (zuerst 1,3,
am selben Abend nach dem Bildvergleich auf 1,5 erhöht). Der Faktor
reist als vierter Wert der Instanzdaten im gemeinsamen Einheiten-Zeichenaufruf mit
(`UnitRenderer`, `INSTANCE_CUSTOM.w`); er kostet keine Leistung. Mit ihr wachsen der Rundschatten, die
liegenden Posen (Flug, Leiche), die Klickfläche (`SelectionManager._unit_screen_rect`) und die Höhe von
Sternen und Statussymbolen. Die Bilder bleiben 64×96 Pixel; eine höhere Auflösung nur für sie bräuchte
einen eigenen Atlas und brächte erst in den nächsten Zoomstufen etwas (Untersuchung 2026-12-11). Ansicht
und Vergleich der Faktoren 1,0/1,3/1,5: `tests/diag_shaman_scale_look.gd` (ohne `--headless`).

### Verbrannter Boden, Feuerprojektile, Kartenaussehen (Nutzervorgabe 2026-12-10)

- **Verbrannter Boden** ist ein vierter Bodentyp über Sand, Gras und Fels. Er ist kein Höhenband, sondern eine
  Schicht je Zelle: `TerrainData.scorch` (ein Byte je Zelle, 255 = frisch verbrannt). Alles, worüber Lava läuft, wird
  verbrannt: die Lavadecke des Vulkans und die Pfütze des Katapults (`LavaSurge._scorch_ground`), der Lavastrom und
  die Spaltenlava des Erdbebens (`LavaFlow._scorch_ground`). Wasser und Leere verbrennen nicht.
- Ohne neue Lava erholt sich der Boden gleichmäßig in `Balance.SCORCH_RECOVER_TIME` (180 s) zu dem Boden, der dort
  nach der Höhe hingehört (`TerrainData.tick_scorch`, getaktet aus `UnitManager.tick`). Neue Lava setzt die Zelle
  wieder auf voll.
- Solange die Stufe mindestens `Balance.SCORCH_BLOCK_LEVEL` (0,35, also etwa die ersten 117 s) beträgt, gilt die
  Zelle als verbrannt (`TerrainData.is_scorched`): dort wird **nichts gebaut** (`TribeCommands.can_place_at`) und
  **nichts wächst** (kein Setzling, kein Spross, stehende Bäume wachsen nicht weiter: `TreeManager`). Gebäude, die
  schon stehen, bleiben unverändert.
- Darstellung: eigene Textur `assets/textures/terrain/scorched.png` (erzeugt, siehe
  `tools/terrain_textures/LIESMICH.md`), im Terrain-Shader über eine Brandkarte (`scorch_map`, ein Texel je Zelle,
  `Terrain._upload_scorch`) eingeblendet. Der Rand franst mit einem Rauschmuster aus, und die Fläche löst sich beim
  Erholen in Flecken auf. Die Minimap färbt verbrannte Zellen dunkel (`Minimap.COLOR_SCORCH`).
- **Feuerball** (Feuerkrieger `Fireball`, Schamanin `FireballBolt`): statt der orangen Kugel ein Komet mit
  weißglühendem Kopf und züngelndem Schweif (`FireballLook`, `shaders/fireball.gdshader`). Ein Streifen aus sechs
  Eckpunkten je Ball, ein gemeinsames Material ohne Textur, Licht und Partikel; nur `seed` ist je Ball verschieden.
  Der Streifen dreht sich um die Flugachse zur Kamera, der Kopf liegt in der Bildebene.
  Kopfradius: Feuerkrieger 0,22 m (`Fireball.LOOK_RADIUS`, am 2026-12-11 von 0,3 m verkleinert, Nutzervorgabe),
  Schamanin 0,5 m (`FireballBolt.LOOK_RADIUS`).
- **Feuerregen**: die Geschosse sehen aus wie das des Katapults, ein brennender, sich überschlagender Stein mit
  Feuerschweif (`FireballBolt.stone_look`, Modell aus `SiegeShot.catapult_stone()`). Nur das Aussehen; Schaden,
  Brand und Streuung des Feuerregens sind unverändert, es entstehen keine Lavapfützen.
- **Einschlag der Steine** (Nutzervorgabe 2026-12-22: „etwas mehr Wums“, wenig Leistung): Katapultstein,
  Vulkanbomben, Steine des Feuerregens und die Kugel des Dampfpanzers zerspringen beim Aufschlag
  (`ImpactBurst`, `shaders/impact_burst.gdshader`): kurzer Blitz, neun Brocken, die sich überschlagen, einmal
  hüpfen und liegen bleiben, 26 glühende Funken, Staub am Boden, nach 1,5 s vorbei. Der Stein bricht glühend auf
  und kühlt ab, die Eisenkugel wirft kalte Erde hoch und schlägt weniger Funken; im Wasser spritzt es nur. Größe:
  Katapult 1,5, Dampfpanzer 1,3, Feuerregen 1,1 (`BURST_POWER*`). Trifft das Geschoss ein Gebäude, sitzt der
  Einschlag an der Wand zum Schützen (`wall_point`), beim Luftschiff am Rumpf. Nur Aussehen: Lavapfütze, Druckwelle
  und Schaden sind unverändert, der Feuerball der Schamanin auch. Kosten: ein Netz mit rund 140 Dreiecken und ein
  gemeinsames Material, alle Bewegung im Shader, kein Licht, keine Partikelknoten; 40 Einschläge zugleich ergeben
  einen einzigen zusätzlichen Zeichenaufruf (`MAX_ALIVE` 40). Im Nebel des Krieges nur in Sicht. Prüfung:
  `tests/test_impact_burst.gd`, Optik `tests/diag_impact_look.gd`.
- **Brennen** (Nutzervorgabe 2026-12-12: „sieht noch sehr grob aus, gerade wenn es größer skaliert"): die
  spielweite Flamme auf Einheiten, Golems, Fahrzeugen, brennenden Bäumen und im Kegel der Feuerramme bleibt ein
  2D-Billboard, wird aber von `shaders/flame.gdshader` gezeichnet statt aus dem 14 × 18 Pixel großen Platzhalter:
  Tropfenform, von aufsteigendem Rauschen zerfressen, scharfe Kante in jeder Größe, fließendes Flackern; jede Flamme
  hat ihren eigenen `seed` (MultiMesh-Custom-Data, `StatusFxRenderer.flame_seed`). Ein großes Feuer ist nicht mehr
  eine aufgeblasene Flamme, sondern ein Bündel aus Zungen (`StatusFxRenderer.FLAME_TONGUES`, `write_fire`): ab
  `burn_fx_scale()` 1,6 drei (Fahrzeuge, kleiner Golem), ab 3,2 sechs (große Golems, Bäume). Die kleineren Zungen
  stehen vor dem Körper, die großen dahinter, und das ganze Feuer rückt mit seiner Größe zur Kamera. Gemeinsames
  Material `StatusFxRenderer.flame_material()`; `assets/textures/effects/burning.png` ersetzt es weiterhin (der
  Shader spielt dann den Streifen ab). Standbilder: `tests/diag_burn_look.gd`.
- **Kartenaussehen** (`WorldLook.for_map`): eine Karte kann Meer, Wasserfall, Minimap-Wasser und Himmel selbst
  festlegen. Alle Karten außer der Vulkanwelt nutzen die Vorgaben. Der Himmelshader kann dazu ein Nebelpanorama
  einblenden (`nebula_tex`), der Wassershader seine Farbe aus einer Farbtextur nehmen (`tint_tex`). Das Ambient
  bleibt `AMBIENT_SOURCE_COLOR`.
- **Licht der blauen Sonne (Nutzervorgabe 2026-12-25):** Das Licht auf den Karten passt zur blauen Sonne des
  Kampagnenmenüs, ohne die Welt blau zu färben. Farbe und Stärke stehen je Karte in `WorldLook` (`sun_color`, `sun_energy`;
  die Stärke gleicht aus, was die Farbe an Helligkeit nimmt), `sprite_tint` tönt die unbeleuchteten Sprites schwächer mit.
  Vulkanwelt und Spanwelt nehmen weniger Blau (`_soften_sun`). Ein Zehntel des Umgebungslichts kommt aus der
  Umgebungsfarbe statt aus dem Himmel (`ambient_light_sky_contribution = 0.9`), das hellt die Schatten auf. Die Faktoren
  des Wetters (`WeatherView.LOOKS`) bringen dafür kaum noch eigenes Blau mit, Nebel, Regen und Sturm sehen fast aus wie zuvor.
- Prüfung: `tests/test_scorched_ground.gd`, Optik `tests/diag_fire_look.gd`.

### Bodendeko: Gras, Steine, Dünen (Nutzervorgabe 2026-12-11)

Die Welten bekommen Deko, die nur zu sehen ist: keine Kollision, keine Navigation, nichts im
Spielstand, keine Änderung am Terrain. Alles wird aus Zelle und Kartensaat gehasht (kein `randf()`),
steht also bei jedem Start gleich.

- **Gras** (`GroundDecor`, `scripts/core/ground_decor.gd`, `shaders/ground_grass.gdshader`): Büschel
  aus sieben Halmen (je ein Dreieck), als MultiMesh je 32 × 32 Zellen. Sie stehen nur in Flecken
  (`GRASS_PATCH_*`, bis 4 Büschel je Zelle) auf begehbarem Gras ab `GRASS_MIN_HEIGHT`, also erst
  dort, wo der Boden nicht mehr nach Sand aussieht. Farbe aus dem Mittel der Grastextur. Der Shader
  bewegt die Spitzen im Wind, zieht die Büschel auf verbranntem Boden ein (Brandkarte des Terrains,
  sie wachsen mit der Erholung nach) und unter Gebäude-Footprints ebenso. Verformt sich das
  Gelände, werden die betroffenen Abschnitte nach 0,35 s neu gesetzt, drei je Bild.
- **Feldsteine**: drei Netze aus `assets/models/decor/stones.glb` (`tools/gebaeude`, `-- steine`),
  je Karte fest verteilt (`STONE_SITE_DENSITY`, viele auf Fels und an Hängen, wenige auf Wiese und
  Strand, einzeln oder mit ein bis zwei kleinen daneben). Höchstens rund 0,3 m hoch. Unter Wasser
  und unter Footprints fehlen sie; nach einer Verformung werden sie neu aufgesetzt.
- **Dünen**: nur Schattierung im Terrain-Shader (`dune_*` in `shaders/terrain_triplanar.gdshader`).
  Ein gerechnetes Höhenfeld (lange Luvseite, kurze Leeseite, Kämme quer zum Sonnenstand, durch
  Rauschen in einzelne Sicheln zerlegt) kippt die Normale und hellt Kamm bzw. dunkelt Lee ab. Nur
  auf trockenem, flachem Sand und nur in Dünenfeldern. `dune_strength = 0` schaltet sie ab.
- Headless (Tests, Benchmarks) legt `Main` keine Deko an. Gemessen auf der großen Insel (288):
  28 518 Büschel, 557 Steine, kein messbarer Unterschied in der Bildzeit (integrierte Radeon).
- **Farne** (Nutzervorgabe 2026-12-21): drei Netze aus `assets/models/decor/ferns.glb`
  (`tools/gebaeude/modelle/wildnis.py`), als MultiMesh wie die Steine (`GroundDecor.fern_list`). Nur auf Karten,
  deren `WorldLook.fern_density` über 0 liegt (Dornwildnis 0,02 Stellen je Zelle, rund 1 350 Farne). Auf den
  Skirmish-Karten sind Farne seit 2026-12-22 eine Baumart (§5 „Farn“), keine Deko. Sie wachsen im Grasband, wo ein eigenes Fleckenrauschen über `FERN_PATCH_THRESHOLD` liegt, eins bis vier je
  Stelle, Größe 0,75 bis 1,25.
- **Pilze** (Nutzervorgabe 2026-12-21): drei Gruppen aus `assets/models/decor/mushrooms.glb` (Steinpilze,
  Fliegenpilze, ein Hallimasch-Büschel; `tools/gebaeude/modelle/wildnis.py`), gesetzt wie die Farne, aber in
  eigenen, kleineren Flecken (`GroundDecor.mushroom_list`, `MUSHROOM_*`, eine bis drei Gruppen je Stelle). Nur
  wo `WorldLook.mushroom_density` über 0 liegt (Dornwildnis 0,008). Bewusst etwas zu groß (Hut bis 0,34 m),
  sonst sind sie aus der Spielkamera nicht zu sehen. Seit 2026-12-22 auch auf Skirmish-Karten, dort aber sparsam
  (Nutzervorgabe „weniger ist mehr“): eine Gruppe je Stelle, selten zwei, und nur in den Zonen der Karte
  (`WorldLook.mushroom_zones`, unten).
- **Abschnitte der Skirmish-Karten** (Nutzervorgabe 2026-12-22: ungleichmäßig verteilt, nicht jede Karte trägt
  alles): `MapFlora` legt je Karte fest, was wächst (`PLANS`) und wo (`share`). Farne und Dornbüsche sind echte
  Bäume und werden beim Start von Skirmish und Überleben gesetzt (nach den Basen, aus dem Kartenseed gehasht),
  Pilze sind Bodendeko.

  | Karte | Farne | Dornbüsche | Pilze |
  |---|---|---|---|
  | Insel | 40, eine Seite des Inneren | – (Basen zu eng) | wenige |
  | Plateau | – | 4 Dickichte zwischen den Plateaus | – |
  | Seenland | 150 rund um den See | – | West- und Ostufer |
  | Große Insel | 130 im Westen | 7 Dickichte im Osten | im Westen |
  | Flusstal | 140 am Fluss | 6 Dickichte am trockenen Rand | Nordosten |
  | Kontinent | 180 im Westen | 9 Dickichte im Osten, fern der Bergkämme | im Westen |
  | Inselreich | 180, auf jeder Insel | eins auf der neutralen Mitte | wenige, mehr auf der Mitte |
  | Vier Rampen | 120 im Fels der vier Plattformen | – (enge Wege) | – |
  | Vulkanwelt | 50 an den vier Seen | 8 um die Ascheebene, nicht auf den Wegen zu den Totems | – |

  Ein Dickicht hat zwei bis fünf Büsche, nur auf Gras, mindestens `THORN_BASE_CLEAR` (32, kleine Karten 20) Zellen
  von jeder Basis und nur, wo acht Zellen ringsum offener Boden sind: Pässe, Furten und Rampen bleiben frei.
  Prüfung: `tests/test_map_flora.gd`, Kartenpläne und Bilder `tests/diag_map_flora.gd -- <ordner> [karte …]`.
- **Props** (2026-12-21): `DecorProp` (Lagerfeuer, Sitzstamm; Modelle in `assets/models/decor/`) setzen Missionen
  mit `MissionDirector.place_prop`, `place_prop_at`, `place_fireplace`. Keine Kollision, nicht im Spielstand. Ein
  Feuer-Prop brennt dauerhaft: Flammen, Funken und Rauch aus `<art>_effekte.json` über `BuildingWorkFx`, dazu ein
  flackerndes `OmniLight3D`; Feuer und Licht stehen in `FogOfWar.FX_GROUP`, also nur in Sicht. Jeder Prop hält
  Steine und Farne um sich frei (`GroundDecor.clear_around`, Gruppe `ground_decor`).
- **Umgestürzte Stämme** (Nutzervorgabe 2026-12-21, nur Aussehen): Prop `fallen_log` (3,6 m mit Wurzelteller,
  Moos und Aststummeln). `MissionDirector.place_fallen_logs(anzahl, salz, meiden)` legt sie neben stehende Bäume,
  nur wo der Boden unter beiden Enden begehbar ist und die Enden höchstens `LOG_MAX_DROP` (0,9 m) auseinander
  liegen; der Stamm wird um seine Länge an den Hang gekippt (`DecorProp.create(..., tilt)`).
- Prüfung: `tests/test_ground_decor.gd`, Optik `tests/diag_ground_decor_look.gd -- <ordner> [karte]`.

### Hauptmenü: Kampagne und Szenarios (Nutzervorgabe 2026-12-12)

- Zwei Untermenüs im Hauptmenü (`MainMenu._build_campaign_page`, `_build_scenarios_page`,
  Seiten `CAMPAIGN_PAGE`, `SCENARIOS_PAGE`): **„Kampagne“** ist seit 2026-12-22 das Sonnensystem (nächster
  Abschnitt), die Startmission steht seitdem unter **„Szenarios“**. Dort auch der Eintrag
  „Survivalszenarien“, der weiter zur bisherigen Seite mit den Überleben-Szenarien führt. Beide Einträge stehen
  nicht mehr im Hauptmenü. „Zurück“ auf der Überleben-Seite führt nach „Szenarios“.
- Hauptmenü jetzt: Neues Skirmish, Kampagne, Szenarios, Debugschlacht, Spielstand laden, Stresstest, Handbuch,
  Optionen, Beenden. Die Direktstarts (`-- startmission`, `-- survival` …) bleiben.
- Prüfung: `tests/test_main_menu.gd`.

### Kampagnenmenü: das Sonnensystem (Nutzervorgabe 2026-12-22)

„Eine Karte des Sonnensystems, wo wir uns befinden; jede Mission hat einen Scheibenplaneten, der sich in seiner
Umlaufbahn dreht; man sieht nur den Planeten, wie er sich bewegt, nicht das gesamte System.“ Dazu links die Wahl der
Kampagne mit der Schamanin, rechts Einleitung und Startknopf, unten eine Perlenkette der Planeten auf einem Brett.
**Es sind immer sechs Missionen je Schamanin**, und sie werden nacheinander freigeschaltet. „Kampagne“ meint nur noch
diese sechs Hauptkampagnen.

- **Seite:** `CampaignScreen` (`scripts/ui/campaign/`), ganzer Bildschirm, gebaut erst beim ersten Öffnen. Solange sie
  offen ist, ruht die Schlacht hinter dem Hauptmenü (`MainMenu._rest_battle`). Pfeiltasten wechseln die Mission, Enter
  startet, Esc führt zurück.
- **Inhalt:** `CampaignCatalog` (`scripts/missions/campaign_catalog.gd`): Reihenfolge der Kampagnen, je Mission
  Schlüssel, Titel, Welt, Art, Einleitung, Neuerung, Aussehen des Planeten (`look`) und Bahn (`orbit`). `mission` verweist auf die
  gebaute Mission in `MissionCatalog`; ohne diesen Eintrag steht „In Vorbereitung“ auf dem Knopf. Ausgearbeitet ist die
  Werwölfin. **Die anderen fünf haben je eine Platzhalter-Mission** (Nutzervorgabe 2026-12-23, damit man jede Schamanin
  und ihre Bahn sieht): `mission` = `CampaignCatalog.PLACEHOLDER`, der Knopf heißt „Startmission starten“ und startet die
  alte Startmission, gewonnen wird dabei nichts. Lamia Perlgrund (Bahn 24), Drachenmaid Glutpfad (18), Feenkönigin
  Stillwinkel (13), Harpie Hochhorst (9), Fuchsmagierin Spiegelmoor (5); Titel, Welt und Bahn sind Entwürfe.
- **Freischaltung:** `CampaignProgress`, eigene Datei `user://campaign.cfg`. Offen ist die erste Mission und jede, deren
  Vorgängerin gewonnen ist; `Main._setup_mission` trägt den Sieg ein (nicht headless). Gesperrte Planeten kann man
  ansehen, sie liegen im Dunkeln und lassen sich nicht starten. **Vorübergehend (Nutzervorgabe 2026-12-23) sind alle
  Missionen offen:** `CampaignProgress.DEBUG_UNLOCK_ALL` = true; vor einer Veröffentlichung auf false setzen.
- **Gemerkte Entscheidungen** (Nutzervorgabe 2026-12-24): Mit dem Sieg speichert `Main._setup_mission` die Antworten der
  Mission in derselben Datei (`CampaignProgress.set_choices`), auch wenn sie noch nichts bewirken. Spätere Missionen lesen
  sie mit `CampaignProgress.choice(mission, frage)`; leer heißt nie entschieden. Wer die Mission noch einmal gewinnt,
  überschreibt seine Antworten; eine verlorene oder abgebrochene Mission ändert nichts.
- **Karte:** `SolarSystemView`. **Alle Kampagnen spielen im selben Sonnensystem** (Nutzervorgabe 2026-12-22): 30 Bahnen
  (`CampaignCatalog.ORBITS`) um eine riesige blaue Sonne (`SUN_RADIUS` 275), gezeichnet sind immer alle, Planeten stehen
  nur auf den Bahnen der gezeigten Kampagne. **Die Reise beginnt am äußeren Rand und führt nach innen:** Die Wölfin liegt
  auf den Bahnen 30 bis 25 (Bahn 1 ist die innerste). Die Bahn gehört zur Welt, nicht zur Mission: Missionen auf
  derselben Welt tragen im Katalog dieselbe `orbit`, teilen sich den Planeten, und zwischen ihnen gibt es keinen Flug.
- **Abstände:** Jede Bahn ist 7,5 % weiter als die nächste innere (`ORBIT_INNER` 390, `ORBIT_GROWTH` 1,075), innen also
  eng (29), außen weit (222). So wächst die Sonne je Mission um denselben Anteil, bei der Wölfin von rund 320 auf 460
  Pixel Breite in 1920 × 1080 (Nutzervorgabe: klein am Rand, deutlicher Unterschied je Mission).
- **Lage der Welten zueinander** (Nutzervorgabe 2026-12-22, „der Sprung soll nicht immer gleich aussehen“): Die Welten
  einer Kampagne bleiben in Sichtweite. Die nächste hängt klein in der Ferne, mal links, mal hinter der alten, mal rechts,
  mal weit weg auf ihrer Bahn (`SIDE_STEPS`, Anteile des Bahnabstands, + = links). Alle laufen gleich schnell um die
  Sonne, damit sie beieinander bleiben, und pendeln dabei langsam um ihren Platz (`SWING`).
- **Kamerafahrt:** `fly_to` steigt über die alte Welt und fliegt zur nächsten, 2,7 bis 3,2 s zur Nachbarwelt, 4 s von der
  ersten zur sechsten (`FLY_BASE`, `FLY_PER_ROOT`; „nicht zu rasant, aber auch nicht ewig“). **Mitten im Flug darf man
  eine andere Welt wählen:** Die Bahn der Kamera ist ein Polynom, das Ort, Tempo und Beschleunigung übernimmt.
- **Bewegung:** Die Kamera fährt mit dem gewählten Planeten mit und dreht sich mit ihm um die Sonne; Bahnmarken und
  Felsbrocken ziehen vorbei. Weil die Bahnen so weit sind, dreht sich der Sternenhimmel zusätzlich von selbst
  (`SKY_DRIFT`). Felsbrocken liegen nur neben dem Bahnstück, das ein Planet in 15 Minuten durchläuft (`ROCK_TIME`).
- **Vorschlag für die übrigen Kampagnen** (bis auf die Platzhalter nicht im Katalog, nur im Übersichtsbild `tests/diag_solar_system_concept.gd`):
  Lamia 24 bis 19, Drachenmaid 18 bis 14, Feenkönigin 13 bis 10, Harpie 9 bis 6, Fuchsmagierin 5 bis 1; 23 Welten,
  7 Bahnen frei.
- **Planeten:** `DiscPlanet`, eine Ähnlichkeit der Missionswelt aus Code (`LOOKS`, `height_at`, `_build_places`), nicht
  ihre Karte. Bäume und Gebäude sind die Modelle des Spiels. Eine neue Welt braucht dort einen Eintrag.
  Ausnahme Kahle Höhe (seit 2026-12-25, Nutzer: „planet passt nicht“; neue Fassung am selben Tag abgenommen): Sie liest die Orte aus `WorldKahleHoehe` (`_bare_height`, `_bare_heights`) und zeigt Festung,
  Straße mit dem Wagen und den Steinen, Geländestufe, Serpentinen, Siedlung und Totem statt der alten Kuppe mit Steinkreis.
- **Wasser der Planeten** (Nutzervorgabe 2026-12-24; abgenommen 2026-12-26): Der Fels unter der Scheibe ragt nie durch den Wasserfall
  (`_behind_fall`, Abstand `FALL_CLEARANCE`, geprüft in `test_campaign_screen.gd`), und keine Linie läuft gleichzeitig rund um die Kante: In
  `campaign_water.gdshader` hat jede Strähne eigene Phase und eigenes Tempo. Oben ist die Kante geschlossenes Wasser, darunter franst sie aus. Die Schaumfarbe
  steht als `water_foam` in `LOOKS` (Glutpfad gelb statt weiß). Bilder: `tests/diag_planet_water_look.gd`.
- **Schamanin:** `ShamanStage` zeigt sie in 3D (`assets/models/shamans/<name>.glb`, gebaut mit
  `tools/einheiten/menue.py`), seit 2026-12-23 alle sechs. Alle Clips beginnen und enden in derselben Haltung, die Bühne
  spielt Ruhe und Einlagen (`EXTRAS`) im Wechsel, **beides zufällig** (Nutzervorgabe 2026-12-24: nicht so repetitiv). Die Einlagen
  kommen in gemischter Reihenfolge, jede einmal je Runde, nie dieselbe zweimal hintereinander. Die Ruhe besteht aus drei Teilen (Nutzervorgabe
  2026-12-24): zwei unauffälligen (`idle`, `idle_c`, zusammen `CALM_IDLES`), in gut einem Drittel der Pausen beide (`BOTH_IDLES_CHANCE`), sonst nur einer, nie derselbe zweimal
  hintereinander, und einer kleinen Handlung (`idle_b`), die allein und nur in jeder vierten bis sechsten Pause läuft (`LIVELY_EVERY`), weil sie sich sonst abnutzt.
  `idle_c` (Abnahme offen): Die Wölfin wittert mit einem tiefen Atemzug, die Füchsin lauscht mit schräg gelegtem Kopf, die Lamia kreist langsam und fixiert den Betrachter, die
  Harpie sinkt ein und schließt die Lider, die Fee sinkt ein paar Zentimeter und wird wieder getragen, die Drachenmaid atmet tief und zieht den Schwanz in weitem Bogen. **Die Menüclips dürfen vom Sprite abweichen und länger
  sein** (Nutzervorgabe 2026-12-23). Die Werwölfin arbeitet mit den Beinen: `idle` (7 s, sieht sich im versetzten Stand
  um) und `idle_b` (10,5 s, tritt vor, Hand auf der Hüfte, knurrt), `track` (14 s, in die Hocke, Fährte aufnehmen), `gesture` (7 s, Heulen), `stretch` (10,5 s, strecken und
  ausschütteln), `itch` (10,5 s, kratzt sich am Ohr und schüttelt sich) und `swipe` (9 s, zwei Prankenhiebe aus der Hocke). Wer nur eine Einlage hätte, zeigte davor immer beide ruhigen
  Teile. **Der zweite Teil der Ruhe ist eine eigene Handlung, nicht der erste gespiegelt** (Nutzervorgabe 2026-12-24).
  Längen (`idle`, `idle_b`, `idle_c`): Wölfin 7, 10,5, 7 s; Fuchs 8, 10, 8; Lamia 6,5, 9, 9; Harpie 7, 7, 7; Fee 6, 10,7, 8; Drachenmaid 5,5, 8, 8,25. Das Fell besteht aus zwölf
  Schalen (`shaders/campaign_fur.gdshader`, `FUR_SHELLS`), Haut, Schuppen und Federn tragen Punktfarben.
- **Schwanz der Drachenmaid im Menü** (Nutzervorgabe 2026-12-24, „zu starr“): zwölf Knochen, er schwingt weich nach. In `stalk` bleibt er
  vorn ruhig, nur das hintere Stück schlägt deutlich; in `tail` hält sie das Ende mit der linken Hand und streicht mit der rechten darüber.
- **Bewegungen der Drachenmaid im Menü** (Nutzervorgabe 2026-12-24, „da passiert zu wenig“; vorerst in Ordnung (Nutzer, 2026-12-24), Änderungen folgen später): stolz, Raubkatze und
  Tänzerin. `idle` (5,5 s): wacher Blick zur Seite mit aufgestelltem, zitterndem Kragen, dann ein Blick auf den Betrachter mit zuckender
  Schwanzspitze; `idle_b` (8 s, vom Nutzer aus drei Vorschlägen gewählt): Gewicht auf dem anderen Bein als in `idle`, sie setzt den rechten Fuß vor, klopft ungeduldig mit den Zehenkrallen, und der Schwanz peitscht einmal. Nach jeder Ruhe kommt eine von acht Einlagen: `claws` (mustert ihre Krallen,
  sieht dann von oben herab auf den Betrachter), `stalk` (erstarrt, duckt sich wie vor dem Sprung, richtet sich gelassen auf),
  `gesture` (Brüllen), `turn` (7 s, schwungvolle Drehung auf den Zehenballen eines Fußes, siehe unten), `ember`
  (kleine Flamme mit Rauch, wischt sich danach mit dem Handrücken über das Maul), `tail` (holt den Schwanz nach vorn und streicht
  darüber), `dance` (9 s, Krallenbögen im Ausfallschritt, Drehung auf den Zehenballen, tiefe Endpose), `stretch` (Katzenstreckung). Ein Sonnengruß war
  vorgeschlagen und ist abgelehnt. Flamme und Rauch zeichnet `EmberBreath` (`shaders/ember_jet.gdshader`) nach der Zeit des Clips.
- **Einlagen der übrigen** (Nutzervorgabe 2026-12-24: mehr Bewegungen; vorerst abgenommen 2026-12-26, der Nutzer ändert später noch): Die **Fuchsmagierin** wirft ihr Fuchsfeuer hoch und fängt
  es mit der anderen Hand (`toss`, 8,4 s), macht einen Mäuselsprung und findet nichts (`pounce`, 11 s), putzt sich Ohr und Wange (`groom`, 8,2 s)
  und dreht sich mit kleiner Verneigung (`twirl`, 7,3 s). Die **Harpie** putzt ihren Flügel (`preen`, 9,6 s) und balzt mit aufgefächerten Flügeln und Ruf
  (`display`, 8,8 s). Die **Feenkönigin** landet zu einer Arabesque auf der Spitze (`arabesque`, 11 s).
- **Neue Einlagen und Drehungen** (Nutzervorgabe 2026-12-26, am selben Tag vorerst abgenommen, der Nutzer ändert später noch): Die Drehungen der **Drachenmaid** in `turn` und `dance` waren
  „viel zu clunky“; sie holt jetzt Schwung und dreht sich in einem Zug auf einem Fuß, der Schwanz zieht nach.
  Zehen und Zehenballen bleiben dabei auf dem Boden (Nutzervorgabe: nur auf der Krallenspitze hätte sie keine Balance), das Bein darf durchgedrückt sein. Neu sind 13 Clips.
  **Wölfin:** Spielaufforderung mit tiefer Brust und wedelnder Rute (`playbow`, 9,3 s), Krallen am Fels wetzen (`whet`, 10,5 s), die eigene Rute jagen
  (`chase`, 10,8 s). **Lamia:** Vorschnellen
  und Zubeißen (`strike`, 10 s). **Fuchsmagierin:** drei kreisende Fuchsfeuer, die sich in der Hand vereinen (`ring`, 10,6 s),
  sich auf der Seite einrollen und schlafen, einmal aufschrecken (`curl`, 13,6 s), sich hinter der eigenen Rute verstecken und hervorlugen (`peek`, 10,4 s). **Harpie:** Flügel und Bein
  strecken (`stretch`, 9,8 s), nach einer Fliege schnappen (`snap`, 8,6 s), auf einem Bein einnicken und fast umkippen (`doze`, 10,4 s).
  **Feenkönigin** (nichts mit Ballett oder Turnübungen, auch am Boden; sie hat kein Gesicht und lacht deshalb nur mit dem Körper): landen, Purzelbaum, benommen
  sitzen, Arme hochreißen (`tumble`, 9,8 s), anschleichen, erschrecken, lachen (`sneak`, 11,6 s), mit der Hand den Flügel glattstreichen (`preen`, 11,2 s).
  Damit haben alle acht Einlagen, nur die Lamia sieben; das Umschlingen für sie hat der Nutzer verworfen, eine andere Idee steht aus. Der Bildrand der Bühne ist breiter (`ShamanStage.MARGIN` 230 statt 136), sonst schnitte er die Schwanzspitze ab.
- **Flügel und Körper der Feenkönigin** (Nutzervorgabe 2026-12-25: die alten waren „ziemlich grob, clippen und sitzen nicht ganz richtig“; Form
  „Falter“ gewählt, abgenommen am selben Tag): breite, durchscheinende Flügel in Stammesfarbe mit Adern und Tupfen, die je nach Blickwinkel schimmern
  (`shaders/fairy_wing.gdshader`, `ShamanStage.wing_material`), aus einem Ansatz am Rücken. Die Spitzen biegen sich und laufen dem Schlag und jeder Drehung
  nach. Dazu glatte Schultern, eine saubere Hüftkante und Latex, Gummiband und Sohle mit ihren Texturen.
  Seit demselben Tag haben auch Sprites (vereinfacht, helle Adern vom Nutzer gewählt), Porträt und Handbuchbild diese Flügel.
  Seit 2026-12-28 ist ihr Kopf-Schuh 8 % breiter und 5 % kürzer (Nutzervorgabe), in Menü, Sprites, Porträt und Handbuch. Seit demselben Tag hat ihn auch die Engelsgolemin (Nutzervorgabe).
- **Hände der Feenkönigin** (Nutzervorgabe 2026-12-24, „total starr“; Abnahme offen): Die Hand-Schuhe biegen sich in allen Clips, in Ruhe leicht und links anders
  als rechts; das Handgelenk wird nie überstreckt. Ihr zweiter Ruheteil `idle_b` (Nutzervorgabe): Sie betrachtet ihre Hand, poliert deren Sohle am
  Anzug, sieht noch einmal hin und nickt einmal kurz. Nur im Menü, die Sprites haben weiter starre Hände.
- **Fuchsmagierin schlanker** (Nutzervorgabe 2026-12-24; Abnahme offen): dünnere Arme, kleinere Hände, schmalere Schultern; die Schnauze ist
  vorn breiter und kürzer zulaufend, die Nase größer. Seit dem selben Tag auch in den Sprites.
- **Haltung in den Menüclips** (Nutzervorgabe 2026-12-23): In Ruhe hängen die Arme entspannt, nicht abgespreizt wie vor einem
  Angriff. Die Fuchsmagierin lässt zwischendurch ein blaues Fuchsfeuer über der offenen Hand aufgehen (ersetzt die
  verschränkten Arme, vom Nutzer am 2026-12-23 abgelehnt), die Wölfin legt eine Hand auf die Hüfte. **Hände und Unterarme dürfen nirgends eindringen**; der Bau misst das bei jedem Lauf.
- **Ruten von Werwölfin und Fuchsmagierin** (Nutzervorgabe 2026-12-23, ersetzt „der Schwanz bewegt sich sichtbar“): Lage und Bewegung
  müssen natürlich sein, dauernd bewegen müssen sie sich nicht. Sie setzen am Ende des Kreuzbeins an, beginnen dünn, hängen
  hinter den Läufen und sind unterhalb der Mitte am vollsten. In Ruhe hängen sie still; bei Gewichtswechseln pendeln sie nach, und
  sie heben sich beim Knurren, Wittern, Strecken, Heulen und Zaubern. Das gilt nur für das Menü, die Sprites behalten ihre Ruten.
- **Die Schamanin lässt sich mit der Maus drehen** (Nutzervorgabe 2026-12-23): Linke Maustaste auf ihr oder der Insel ziehen dreht
  beide zusammen, das Licht bleibt stehen. Wer im Schwung loslässt, dreht sie kurz weiter. Beim Wechsel der Kampagne steht sie
  wieder in der Grundansicht (`ShamanStage.turn_by`, `DRAG_TURN`, `SPIN_KEEP`). Ihr Bild ist seitlich und oben größer als die Fläche,
  die die Maus annimmt (`ShamanStage.MARGIN`), damit ausgebreitete Flügel nicht abgeschnitten werden.
- **Lamia und Harpie sind für das Menü fein neu gebaut** (Nutzervorgabe 2026-12-23; die Sprites der Lamia folgten am 2026-12-24): eigenes Gesicht mit
  beweglichen Lidern und Kiefer, Haar aus einzelnen Strähnen, natürlicher Oberkörper mit Bauchnabel. Die Lamia hat menschliche
  Hände und zeigt ihre gespaltene Zunge; der Schwanz blieb (Gesicht und Oberteil der Lamia sind seit 2026-12-24 ersetzt, siehe
  nächster Punkt). Die Harpie hat flache, gefiederte Unterarme
  passend zu den Schwingen und sturmzerzaustes Haar mit Schopffedern; die Flügel blieben.
- **Schlangenkopf der Lamia** (Nutzervorgabe 2026-12-24, abgenommen am selben Tag; im Kampagnenmenü, im Icon der Kampagnenauswahl und in den
  Sprites): flacher, breiter Vipernkopf statt des Menschengesichts, groß genug für den Menschenoberkörper; **die Fangzähne sind
  immer sichtbar**, auch bei geschlossenem Maul. **Kein Oberteil, keine Halskette**: das Haar fällt über die Brust, Haut darf zu sehen sein. Rote Schuppen
  oben, rosa Kehle; sie reichen bis auf Brust und Schultern und verlieren sich dort einzeln in der Haut, ebenso die des Schwanzes an der
  Hüfte. **Klauenhände**: zwei starre, fingerlange Fingerklauen und innen an der Handfläche ihnen gegenüber eine Daumenklaue, keine Finger;
  die Hand ist bewusst groß, die Augen sind 15 % größer als im Entwurf. In den Sprites reißt sie bei Schlag, Stoß, Schwanzhieb und Zauber das
  Maul auf. **Einlagen im Kampagnenmenü** (Nutzervorgabe 2026-12-24, abgenommen am selben Tag; `EXTRAS` in `shaman_stage.gd`): Gähnen mit ausgehaktem
  Kiefer (`yawn`), Drohen mit zitternder Schwanzspitze und Scheinbiss (`threat`), Schlangentanz (`dance`), Schwanzpflege, für die sie sich
  bückt (`tail`), und Sprungfeder (`spring`): Sie wickelt den Schwanz eng unter sich, sinkt darauf ab, schnellt hoch, bis der ganze Schwanz in der
  Luft ist, und federt weich auf den Windungen aus. **Zweiter Ruheteil** `idle_b` (Nutzervorgabe 2026-12-24, Abnahme offen): Sie streicht sich mit der Klaue eine
  Haarsträhne über die Schulter und züngelt; nach einem kurzen Kopfschütteln rollt die Strähne wieder nach vorn. **Das Haar vor der Brust darf nicht durch den Körper kommen**
  (Nutzervorgabe 2026-12-24), es folgt deshalb der Haut darunter.
  Haar in Stammesfarbe, Stirnreif und Armreife bleiben. Sie züngelt bei
  geschlossenem Maul, am Ende ihrer Geste faucht sie mit offenen Armen.
  **Seit 2026-12-25** (Nutzervorgabe, Kopf und Haar aus Vorschlägen gewählt, abgenommen am selben Tag): sanftere, rundere Kopfform, **keine spitzen Ohren
  mehr**, Hals 1,5 cm kürzer und ohne Kante am Ansatz; das hintere Haar ist mit einem goldenen Ring zu einem **hohen Pferdeschwanz** gebunden, der
  in der Bewegung mitschwingt, die vorderen Strähnen bleiben. Menü, Sprites, Porträt und Handbuch; Clips und Werte unverändert.
- **Schultern und Rücken von Lamia und Harpie** (Nutzervorgabe 2026-12-25: „irgendwie wirkt das nicht ganz richtig“; abgenommen am selben Tag, Form aus Standbildern gewählt, die
  kräftigere): flache, deutliche Schulterblätter und Rückenmuskeln statt zweier Polster, der Arm setzt mit einem Schultermuskel am Rücken an, keine Naht
  an der Seite. In allen Clips **heben sich die Schultern mit den Armen** (`bewegung.SCHULTERHUB`). Menü und Sprites, Haltungen und Werte unverändert.
- **Körperform von Wölfin, Füchsin und Harpie** (Nutzervorgaben 2026-12-25, abgenommen am selben Tag, Menü und Sprites; Werte unverändert):
  auch bei Wölfin und Füchsin heben sich die Schultern mit den Armen. **Wölfin:** Brust deutlich weiblich, aber eher klein, ohne übermäßige Muskeln, Bauch
  nur angedeutet, Rücken und Po-Unterkante weich. **Füchsin:** Robe ohne Falten und Risse an Rücken und Brust. **Harpie:** voller Po in einem
  Stück mit den Beinen statt zweier Kugeln, eng anliegende Hotpants, bei denen sich von vorn Leiste und Oberschenkel abzeichnen.
- **Beine der Harpie im Menü** (Nutzervorgabe 2026-12-23 mit Vorlagenbild, nur die Beine zählen): sandfarbene Vogelhaut bis zum
  oberen Schenkel mit großen unregelmäßigen Platten, einer Platte auf dem Knie und Querschilden auf Lauf und Zehen. Drei Zehen mit
  dunklen Krallen nach vorn, **hinten keine Stützzehe; das Gewicht liegt deshalb immer auf dem Ballen**, auch auf einem Bein. In
  `idle` zieht sie das rechte Bein hoch und rollt die Krallen ein.
- **Vogelkopf und Bewegung der Harpie** (Nutzervorgaben 2026-12-23, Aussehen und Bewegungen abgenommen, im Menü und als Sprites im Spiel): Amselschnabel
  statt Mund und Nase, keine Kieferlinie, spitze Ohren, kurzer dicker Hals; Körper kürzer, Beine länger; die Federn laufen am
  Schlüsselbein allmählich in die Haut aus, Halsband und Träger liegen darüber; das Oberteil ist von der Seite rund ausgeschnitten.
  **Sie bewegt sich ruckartig wie ein Vogel**: hält still und springt in die nächste Haltung. Im Menü droht sie mit aufgerissenen
  Flügeln und kreischt dreimal (`gesture`).
  **Seit 2026-12-24 Adlerkopf** (Nutzervorgabe: der bisherige Kopf wirkte wie eine Taube; aus Rabe und Adler gewählt, Schnabel nicht zu kurz und
  nur leicht gebogen): gelber Hakenschnabel, tiefe Brauen, weiße Federn an Kopf und Hals, Oberteil aus braunem Leder mit
  goldener Borte. Seit 2026-12-25 (Nutzervorgabe: nicht braun in braun) weiße Schwingen mit braunen Spitzen, braun-weiß gescheckte Deckfedern und
  keine spitzen Ohren mehr. Er ersetzt den Amselschnabel in Menü, Sprites, Porträt und Handbuch; die Bewegungen sind dieselben. Sprites (`shaman_harpy`): beim Gehen bleibt der Kopf stehen und schnellt nach, der Hieb ist
  ein **Schnabelhieb**, der Stoß schlägt mit beiden Flügeln wie ein Hahn, der Tritt zeigt die Krallen, sitzend hockt sie wie ein
  Vogel. Haar und Scheitelfedern tragen die Stammesfarbe.
  Rückmeldung am selben Tag („schon recht gut“) und umgesetzt: der **Körper ist 15 % schmaler** (Kopf, Arme und Dicke der Beine bleiben);
  sie **scharrt mit den Krallen am Boden** (`scratch`, dreimal rechts, zweimal links; in den Sprites Teil von `idle`) und **springt in die
  Luft und fliegt sechs Flügelschläge auf der Stelle, die Beine angezogen** (`flutter`, nur im Menü). Harpie samt weißen Schwingen abgenommen 2026-12-26.
- **Bewegungen der Feenkönigin im Menü** (Nutzervorgabe 2026-12-23, abgenommen 2026-12-24): Sie **winkt dem Betrachter im Fliegen zu** (`wave`, 7,5 s, sie steigt
  und wendet sich ihm zu), **landet für eine Pirouette** (`pirouette`, 10,8 s, drei Umdrehungen **ganz auf der flachen Schuhspitze** (Nutzervorgabe am selben Tag; der Fuß wölbt sich dabei in einem leichten Bogen, der Knöchel knickt nicht ab, Nutzervorgabe 2026-12-24), der Kopf hält den Blick,
  Schlusspose und kleine Verneigung) und **landet für eine Dehnübung** (`stretch`, 16,5 s, lang strecken auf halber Spitze, zu beiden Seiten
  neigen, über das vorgestellte Bein beugen). Dazu bleibt das Port de bras (`gesture`). Zwischen zwei Clips läuft einmal `idle` (12 s),
  Reihenfolge `wave`, `pirouette`, `gesture`, `stretch`, also abwechselnd Luft und Boden. Nur im Menü, die Sprites bleiben.
  Im Schweben schlagen die **Flügel 1,5-mal je Sekunde** (vorher 0,67), und die gestreckten Füße **wölben sich im Bogen**, statt als gerades Brett
  im Knöchel abzuknicken (Nutzervorgabe 2026-12-24, `SCHLAEGE`, `fuesse_woelben` in `fee_menue.py`).
- Prüfung: `tests/test_campaign_screen.gd`; Bilder `tests/diag_campaign_look.gd -- <ordner> [all] [open] [howl] [fps] [campaigns]`
  (nicht headless; gemessen 95 Bilder je Sekunde in 1920 × 1080 auf der Radeon-Grafik des Prozessors).
- Offen: Abnahme des Aussehens; die echten Missionen der anderen fünf Kampagnen; nach einem Sieg führt
  der Endbildschirm weiter ins Hauptmenü, nicht zurück auf die Karte.

### Kampagnenmissionen und Mission I.1 „Gejagt“ (Nutzervorgabe 2026-12-20)

Konzept, Geschichte und die weiteren Missionen stehen in `docs/kampagne/` (Einstieg `00_roadmap.md`, Kampagne I in
`04_kampagne_1_woelfin.md`). Hier steht, was gebaut ist.

- **Modus:** `MatchConfig.Mode.MISSION` (zuletzt angehängt, Wert 7) mit `mission_id`; `MatchConfig.mission(id)`.
  Welt, Zahl der Stämme und Schamaninnen kommen aus `MissionCatalog`; Nebel des Krieges ist an; kein Spielstand
  (`can_save()` false). Start über Hauptmenü, Kampagne, oder `-- mission=wolf_1`.
- **Katalog:** `MissionCatalog` (`scripts/missions/mission_catalog.gd`): je Mission Kampagne, Nummer, Titel, Welt,
  Karten-ID, Stämme, Schamanin je Stamm (leer = keine) und das Skript (`create`).
- **Missionswelten** sind eigene Karten und im Skirmish nicht wählbar: `MapGenerator.mission_map_ids()`. Erste
  Welt: `WorldDornwildnis` (`scripts/missions/worlds/`, 288 Zellen, benannte Orte über `sites()`); Aussehen in
  `WorldLook.for_map`. Steckbrief in `docs/kampagne/04_kampagne_1_woelfin.md`.
- **Regie:** `MissionDirector` (Knoten, von `Main._setup_mission` angelegt) führt das Skript (`MissionScript`,
  eine Unterklasse je Mission): Gebäude und Einheiten setzen (`place`, `spawn`, `man_tower`, `clear_trees`), Ziele
  (`MissionObjective`: offen, erreicht, gescheitert, Nebenziel, Fortschritt „(2/5)“), Textzeilen (`say`,
  `say_once`), Zwischensequenzen (`play_cutscene`), Zielmarke auf der Karte (`set_marker`), Sieg und Niederlage
  (`win`, `lose` über `GameState.declare_winner`). Stämme ohne eigene Schamanin sind von der Niederlagenprüfung
  ausgenommen; die Niederlage des Spielers bleibt die gewöhnliche Regel (keine lebende Einheit).
- **Sperren:** „Gebäude und Zauber kommen über die Reise dazu, eines je Mission.“ `Tribe.mission_limits` mit
  `mission_buildings` begrenzt, was der Spieler setzen darf (`building_unlocked`, Baumenü); Zauber hat er nur die,
  die das Skript nennt (`allowed_spells`). Die Seitenleiste blendet alles andere aus
  (`Sidebar.apply_mission_limits`). Der Weltensprung ist nie ein Zauber in der Leiste.
- **Zwischensequenzen** (Anfang, Ende, selten dazwischen): Liste von Schritten `cam` (Kamerafahrt), `say`, `wait`,
  `call`, `title` (Titelkarte), `flash`. Währenddessen schwarze Balken, Seitenleiste und Zielliste ausgeblendet
  (Nutzervorgabe 2026-12-22, `MissionHud._fade_panels`), keine Befehle, Kamera gesperrt
  (`CameraRig.input_locked`, `set_view`). Leertaste, Enter oder Esc überspringen; alle `call`-Schritte laufen
  trotzdem. Was die Kamera zeigt, sieht der Spieler trotz Nebel (`FogOfWar.add_eye`, `reveal_area`).
- **Entscheidungen** (Nutzervorgabe 2026-12-24: „ab und zu in Missionen“): Schritt `ask` in einer Zwischensequenz oder
  `MissionDirector.ask` mitten im Spiel. Die Welt steht, in der Mitte erscheint eine Frage mit zwei, höchstens drei
  Antworten (`ChoicePanel.MAX_ANSWERS`), wählbar mit der Maus oder den Tasten 1 bis 3. Keine Zeitbegrenzung und kein
  Ausweg: Esc, Leertaste und Klicks daneben tun nichts, Überspringen hält an der Frage an. In der ersten halben Sekunde
  (`ChoicePanel.GRACE`) zählt keine Antwort, damit der Klick davor nichts entscheidet. Jede Antwort kann eigene Schritte
  haben (`steps`), danach läuft die Szene weiter. Das Skript fragt mit `answer(id)` ab (leer = nie gestellt), Signal
  `choice_made`. Bilder und Bedienprobe: `tests/diag_mission_choice.gd`.
- **Nahbereich der Kamera** (Nutzervorgabe 2026-12-22, für die Zwischensequenzen, auch mit dem Mausrad): unter 8 m
  (`CameraRig.min_boom`) geht es in Schritten von 0,5 m bis 4 m heran (`near_boom`). Dabei neigt sich die Kamera
  gleitend von 55° auf 20° (`near_pitch_degrees`) und blickt 1 m über den Boden (`near_focus_height`), man sieht also
  von der Seite. In Sequenzen genügt ein `cam`-Schritt mit `boom` unter 8. Steigt der Boden hinter der Kamera an,
  bleibt sie steiler (`near_ground_clearance`). Ab 8 m ist die Sicht unverändert; `near_boom` 0 schaltet den Bereich
  ab. Bilder: `tests/diag_near_zoom_look.gd`.
- **Nahe Einstellungen** (Nutzervorgabe 2026-12-22): ein `cam`-Schritt kann mit `yaw` die Blickrichtung setzen
  (`MissionDirector.look_yaw`) und mit `arc` zwischen zwei nahen Zielen ansteigen; danach gilt wieder Richtung und
  Abstand des Spielers. Mission I.1 nutzt das für die Wölfin im Bau (`NEAR_WOLF`), den Jagdtrupp von vorn
  (`NEAR_HUNTERS`; um seinen Halt stehen auf `HOLD_CLEARING` 7 m keine Bäume) und das Ende: sie geht bis 3 m ans Totem
  (`TOTEM_STAND`), Blick über ihre Schulter, mit dem Lichtblitz Schnitt auf beide von der Seite. Der Blick aufs Dorf
  bleibt weit. Bilder: `tests/diag_mission_cutscenes_look.gd`.
- **Anzeige:** `MissionHud`: Zielliste oben rechts (Hauptziele, darunter Nebenziele), Textbox unten in der Mitte
  mit Sprecher, Titelkarte, Lichtblitz.
- **Sprachausgabe:** `MissionVoice`. Aufnahme unter `assets/audio/voice/<mission>/<zeile>.ogg` (auch .wav, .mp3),
  in dieser Reihenfolge. Platzhalter sind vorab von den deutschen Windows-Stimmen gesprochene .mp3
  (`tools/stimmen/LIESMICH.md`, Tonhöhe je Sprecher). Die Systemstimme im laufenden Spiel ist seit 2026-12-23
  abgeschaltet (`audio/general/text_to_speech` = false), weil der Windows-Sprachtreiber von Godot 4.7 das Spiel
  einfrieren kann. Ohne Datei bleibt die Zeile
  `1,4 s + 0,062 s je Zeichen`, mindestens 2,4 s stehen.
- **Mission I.1 „Gejagt“** (`MissionWolf1`): die Werwölfin allein, ohne Zauber, ohne Gebäude, ohne
  Reinkarnationsplatz. Anfang seit 2026-12-23 siehe nächster Punkt. Ziele: dem Jagdtrupp (3 Krieger, 2 Feuerkrieger; verfolgt sie auf 40 m, nicht über den
  Kamm) über den Dornkamm entkommen; die Jagdhalle von Federhang niederreißen und alle Bewaffneten des Dorfes
  besiegen; zum Totem gehen. Nebenziel: die Holzfällerhütte niederreißen (sonst rüstet die Halle nach 150 s und
  dann alle 90 s einen Jäger aus, höchstens zwei). Missionswerte als Konstanten im Skript: `HALL_HP` 240,
  `TOWER_HP` 90, `LUMBER_HP` 120 (sie stürmt allein, nur in dieser Mission mit dreifachem Abrissschaden,
  Nutzervorgabe 2026-12-22: `RAID_MULT` 3 auf `Unit.raid_damage_mult`, 18 statt 6 Leben/s), `FEAR_RADIUS` 10 m (Unbewaffnete
  fliehen in Panik vor ihr, nur Bewaffnete kämpfen), `HUNT_SIGHT`, `REINFORCE_*`, `TOTEM_REACH` 7 m. Niederlage:
  sie stirbt.
- **Neuer Anfang von I.1 (Nutzervorgabe 2026-12-23:** „es ist momentan zu plötzlich, wie man da reingeworfen wird“):
  Die Wölfin hat Hunger, auf der Lichtung vor dem Bau (`WorldDornwildnis` Ort `clearing`) grast ein Reh. Phasen
  `HUNGER` (Ziel „Erlege das Reh auf der Lichtung“, Rechtsklick wie jede Jagd), `WITNESS` (Zwischensequenz: ein
  Sammler sieht den Riss und läuft in Panik davon, sie denkt sich nicht viel dabei), `SECOND` (Ziel „Erlege noch ein
  Reh“, `SECOND_DEER_DIST` 38 m Weg entfernt Richtung Holzweg), `HUNTERS` (Zwischensequenz: „Dieses Monster frisst uns
  unser Essen weg!“), dann `FLEE` wie bisher. Der Jagdtrupp entsteht erst jetzt, 46 m Weg vor ihr aus Richtung Holzweg,
  und hält bei 34 m. Er kommt, sobald das zweite Reh `GUARDS_AFTER` 3 s vor ihr geflohen ist, wenn sie es erlegt, nach
  `GUARDS_LATEST` 90 s oder wenn sie vorher in einen der Pässe läuft. Jedes Reh und jeder Hirsch zählt, Affen nicht;
  stirbt das markierte Reh anders, erscheint ein neues. Bausteine: `MissionDirector.spawn_animal`, `along_path`,
  `drop_objective` (überholtes Ziel von der Liste nehmen), `open_yaw` (Blickrichtung ohne Baum vor der Kamera).
- **Wachen-Ziel (Fehlerbericht 2026-12-21):** Der Zähler schien nicht zu laufen. Im Nachbau (Bot, Hauptszene)
  zählt er richtig; mitgezählt werden aber nur die vier Wachen von Federhang (zwei Feuerkrieger auf den
  Tortürmen, der Krieger am Tor, der Krieger an der Halle, dazu der Nachschub), nicht Hornposten, Holzfällerlager
  oder Jagdtrupp. Seitdem: Zieltext „Besiege die Wachen von Federhang an Tortürmen, Tor und Halle“; fällt ein
  Bewaffneter, der nicht dazugehört, sagt die Wölfin einmal, wen das Ziel meint (`w1_not_guard`); ab gefallener
  Halle oder zwei übrigen Wachen sieht der Spieler um jede übrige herum (`SEEK_*`), bei gefallener Halle steht der
  Zielmarker über der nächsten; sitzt sie auf einem stehenden Turm, sagt die Wölfin, dass sie den Turm einreißen
  muss (`w1_tower_crew`). Die Turmbesatzung hat ihren Posten an der Turmtür (nach dem Auswurf geht sie dorthin
  zurück), und wer nicht mehr zum Stamm des Dorfes gehört, zählt als besiegt (`MissionWolf1.armed_left`).
- **Wachen-Ziel zu früh erledigt (Fehlerbericht 2026-12-22, behoben):** Sobald die erste gefallene Wache
  freigegeben war, brach `MissionDirector.living` mit einem Skriptfehler ab und lieferte eine leere Liste; das Ziel
  sprang auf 4/4. `is_alive` und `stands` nehmen ihr Argument jetzt untypisiert (freigegebene Objekte erlaubt).
- **Mission I.2 „Funkenflug“** (`MissionWolf2`, Welt `WorldSpanwelt`): eigener Abschnitt unten.
- **Mission I.3 „Unter eigenem Dach“** (`MissionWolf3`, Welt `WorldNebeltal`): eigener Abschnitt unten.
- **Mission I.4 „Die Hintertür“** (`MissionWolf4`, Welt `WorldFurtwacht`): eigener Abschnitt unten.
- **Gebäude mitten in der Mission freischalten (2026-12-23):** `MissionDirector.unlock_building(kind)`; die Seitenleiste folgt
  über das Signal `building_unlocked`.
- **Sicht und Angriffslust je Stamm (2026-12-23):** `Tribe.sight_cap` und `Tribe.aggro_cap` begrenzen Sichtweite und
  Angriffsradius aller Einheiten eines Stammes (Vorgabe `INF`, also ohne Grenze).
- **Balken (2026-12-23):** `MissionDirector.set_bar(text, anteil)` / `clear_bar()` zeigen einen Balken unter den Zielen.
- **Feuerstellen (Nutzervorgabe 2026-12-21, nur Aussehen):** drei Lagerfeuer mit Sitzstämmen (Rastplatz der Jäger
  am Holzweg, Holzfällerlager, Dorfmitte) über `MissionDirector.place_fireplace`. Props: `DecorProp`
  (`scripts/core/decor_prop.gd`), siehe „Bodendeko“ und `docs/kampagne/05_deko_und_vegetation.md`.
- Prüfung: `tests/test_mission.gd`, `tests/test_world_dornwildnis.gd`; Probelauf mit Bot
  `tests/diag_mission_wolf1.gd`; Bildprüfung `-- mission=wolf_1 mission-shots=<ordner>` (`MissionShots`, nicht
  headless).
- Offen: Spielstand in der Mission, direkter Übergang zur nächsten Mission, eigenes Aussehen der
  Leute der Harpie, sichtbarer Sprung am Ende, Aufnahmen statt Platzhalterstimme.
- **Gelände der Dornwildnis überarbeitet (Nutzervorgabe 2026-12-21:** „extreme Spitzen bei den Bergen …
  der Bergpass hat komplett senkrechte Hänge, das muss realistischer sein“): Der Dornkamm ist eine Bergkette mit
  gerundetem Grat (`WorldDornwildnis.flank`, `RIDGE_CREST_ROUND`, weicher Fuß `RIDGE_TOE`), deren Höhe entlang
  der Kette zwischen etwa 14 und 29 m über dem Boden schwankt (`ridge_crest`, eigenes Rauschen). Die Flanken
  steigen im Mittel 1 m je Zelle (45°, `RIDGE_SLOPE`), aber in Stufen (`terrace`): Felsbänder von rund 64°
  (`TERRACE_CLIFF`, steiler als `TerrainData.MAX_SLOPE` in jede Richtung) und geneigte Absätze dazwischen, je
  `TERRACE_STEP` 5 m. Jeder Weg hinauf kreuzt ein Felsband, der Kamm bleibt außerhalb der Pässe geschlossen. Die
  Pässe sind Sättel zwischen Flanken gleicher Neigung, keine Schnitte. Der Kamm ist dadurch breiter
  (`RIDGE_HALF` 31 statt 22 Zellen), die Passenden liegen `PASS_END` von der Kammlinie. Die Felskuppen im Wald
  sind breit und niedrig (`ROCK_MAX` 4 m, langsames Rauschen, Seiten unter rund 1 m je Zelle, zu benannten Orten
  hin ausgeblendet über `ROCK_FADE`); vorher standen dort spitze Felsnadeln. Der Felsring um den Bau hat zackige,
  aber flachere Flanken, der Terrassenrand des Dorfes fällt über `VILLAGE_EDGE` statt einer Zelle.
- **Schnee (Nutzervorgabe 2026-12-21):** `WorldLook.snow_height` (Dornwildnis 27 m, sonst aus) schaltet im
  Terrain-Shader eine Schneeschicht (`assets/textures/terrain/snow.png`, gebaut von
  `tools/texturen/schnee_bauen.py`) ab dieser Höhe ein, mit welliger Grenze und nur auf nicht zu steilen Flächen
  (`snow_slope_min/max`): Schnee liegt auf den Gipfeln und auf den Absätzen der Felsstufen, die Felsbänder bleiben
  grau.
- **Zielmarker (Nutzervorgabe 2026-12-21):** Er verschwindet, sobald die Schamanin auf `MARKER_REACH` (8 m) an ihm
  war, und bleibt aus, solange das Ziel dasselbe ist (neue Position innerhalb `MARKER_NEW_TARGET` 15 m von der
  erreichten Stelle). Ein Ziel anderswo zeigt ihn wieder (`MissionDirector.marker_reached`, `marker_shown`).
- **Dornen-Dickichte und Stämme (2026-12-21):** `WorldDornwildnis.thicket_spots` legt auf einem groben Raster
  (`THICKET_GRID` 13 Zellen, Anteil `THICKET_SHARE`) Dickichte aus 4 bis 7 Dornbüschen (`MissionDirector.place_thorns`,
  siehe „Dornbusch“) in den Wald, fern vom Kamm, von Bau, Dorf, Lager, Teich und allen benannten Orten
  (`THICKET_KEEP_CLEAR` 20 m), sodass kein Weg der Mission durch eines führt. Dazu 14 umgestürzte Stämme
  (`FALLEN_LOGS`).

### Mission I.2 „Funkenflug“ (Nutzervorgabe 2026-12-22, gebaut 2026-12-22)

Vorgaben, Texte und Tabellen in `docs/kampagne/06_mission_1_2_funkenflug.md`. Start über die Kampagne (nach einem Sieg
in I.1) oder `-- mission=wolf_2`. Einziger Zauber ist der **Feuerball**, Gebäude keine.

- **Ablauf:** Eröffnung (rund 60 s, überspringbar): Sturz ins Lager, Gefangennahme, Fahrt im Käfigwagen (`CageWagon`)
  zum großen Feuer, Ausbruch mit dem ersten Feuerball, die sechs Bewacher sterben. Vier Arbeiter laufen über.
- **Ziele:** vier Käfige aufsprengen (je sechs Anhänger, jeder geöffnete gibt sofort eine Ladung Feuerball), zwei
  Katapulte anzünden, dann die Anhänger zum Sprungstein führen. Der Stein ist vorher dunkel. Erreicht ihn die Wölfin
  **mit mindestens einem Anhänger**, leuchtet er `GLOW_TIME` 20 s; mit kommt, wer dann im Umkreis `GATHER_RADIUS` 15 m
  steht. Nebenziel: die Wachen der Kaserne besiegen, dann gehört sie dem Spieler.
- **Niederlage:** Die Wölfin stirbt, oder kein Anhänger lebt mehr, weder frei noch im Käfig.
- **Druck:** zwei Streifen zu je zwei Kriegern, erst `PATROL_DELAY` 45 s nach dem ersten offenen Käfig; nach den beiden
  Hauptzielen acht langsame Verfolger (2,9 m/s, ihre Leute laufen 4).
- **Käfig als Baustein:** `PrisonCage` (`Balance.PRISON_CAGE_*`, 3 × 3 Zellen) ist ein gewöhnliches Gebäude und in
  späteren Missionen verwendbar: `imprison(art, zahl, stamm)`, Signal `opened(cage, freed)`. Ein Feuerball öffnet ihn
  (`Building.on_fire_blast`), den Gefangenen geschieht nichts. Andere Gebäude lässt der Feuerball weiter unberührt.
- **Kaserne** (Nutzervorgabe 2026-12-23, vorher eine Waffenkammer mit zwölf Schwertern): eine gewöhnliche `WarriorCamp`,
  bildet beliebig viele Braves zu den üblichen Kosten aus und ist angreifbar. Mit der Übernahme
  (`BuildingManager.hand_over`) hat sie wieder volles Leben. Wird sie vorher zerstört, ist das Nebenziel verloren.
- **Käfigfahrt** (Nutzermeldung 2026-12-23): Arbeiter gehen `LANE_AHEAD` 14 m vor dem Wagen aus dem Fahrstreifen
  (`LANE_HALF` 3,2 m) und warten, bis er vorbei ist. Die Bewacher bekommen keine Marschbefehle, sie gehen jeden Tick
  geradewegs auf ihren Platz neben dem Wagen zu und regeln dabei ihr Tempo. Messung: `tests/diag_wolf2_ride.gd`.
- **Gebundene Katapulte:** `CrewedVehicle.bound_to_tribe`: niemand übernimmt sie, ohne Besatzung zerfallen sie nicht.
- **Hinweis in der Leiste:** `MissionDirector.spell_hint` öffnet den Reiter „Zauber“ und lässt den Knopf pulsieren, bis
  der Zauber zum ersten Mal gewirkt ist.
- **Mitnahme:** `MissionScript.carry_over()` liefert beim Sieg die Geretteten und die Krieger darunter;
  `CampaignProgress.carry(key)` gibt sie der nächsten Mission (I.3).
- **Modelle:** `tools/gebaeude/modelle/spanwelt.py` (Käfig, Käfigwagen, großes Feuer, Sprungstein, Baumstumpf,
  Holzstapel, Schwertständer).
- **Prüfung:** `tests/test_mission_wolf2.gd`, `test_prison_cage.gd`, `test_world_spanwelt.gd`; Bot
  `tests/diag_mission_wolf2.gd -- seed=1 [barracks=0]`; Bilder `tests/diag_mission_wolf2_look.gd -- <ordner> [orte|ende]`
  und für die Eröffnung `-- mission=wolf_2 mission-shots=<ordner>`.
- **Stand:** vom Nutzer vorerst abgenommen 2026-12-26 (funktioniert; vor allem die Texte ändern sich noch). **Offen:** Sprachaufnahmen; Spielstand in der Mission.

### Mission I.3 „Unter eigenem Dach“ (Nutzervorgabe und gebaut 2026-12-23)

Vorgaben und Vorschläge in `docs/kampagne/07_mission_1_3_dorf.md`. Start über die Kampagne (nach einem Sieg in I.2) oder
`-- mission=wolf_3`. Baubar ist nur die **Hütte**, einziger Zauber der Feuerball.

- **Start:** die Geretteten aus I.2 (`CampaignProgress.carry`), mindestens `MIN_BRAVES` 4 Braves, auch wenn weniger oder
  nur Krieger mitkamen. Ohne gewonnene I.2 zwölf Braves (`DEFAULT_FOLLOWERS`). Der Reinkarnationsplatz steht.
- **Ziel 1:** `HUTS` 5 fertige Hütten und `FOLLOWERS` 50 Anhänger. Einmal erreicht, bleibt jedes erfüllt. Die Wölfin zählt nicht
  als Anhänger, belegt aber einen Platz: Fünf unausgebaute Hütten reichen allein nicht.
- **Ziel 2, Patrouille:** 6 Krieger, dazu einer je zwei mitgebrachte Krieger (`patrol_size`), Tempo 2,9 m/s. Weg
  `WorldNebeltal.TRAIL`: Pass im Nordwesten, im Bogen um das Dorf, Talausgang im Südosten, Signalfeuer. Dreimal Rast am
  Lagerfeuer, je `REST_TIME` 25 s. Rastplätze und Signalfeuer sind während der Jagd immer einsehbar (`REST_SIGHT` 11 m), der
  Zielstrahl steht neben der nächsten Rast, ein Balken zeigt den Weg. Wer angegriffen wird, kämpft und zieht danach weiter.
- **Spiegel** (`MirrorVision`, nur Figuren): Kommt die Wölfin dem alten Totem auf `MIRROR_REACH` 13 m nahe und kämpft nicht,
  hält die Welt an, und sie sieht sich mit Blitzen vor einem Heer. Sonst folgt die Szene beim Abschied.
- **Ziel 3, Abschied:** zum Totem gehen. Die `COMPANIONS` 8 nächsten **Braves** kommen mit, notfalls aus den Hütten. Krieger
  und Dorf bleiben. Mitnahme: `{followers: 8, warriors: 0}`.
- **Nebenziel:** in der Jagd keinen Anhänger verlieren.
- **Niederlage:** Ein Krieger erreicht das Signalfeuer, oder kein Anhänger lebt mehr. Stirbt die Wölfin, kehrt sie zurück.
- **Wetter:** beginnt im Nebel (`MissionCatalog` „weather“). Ist das Dorf groß genug, klart es auf, und die Patrouille sieht es.
- **Prüfung:** `tests/test_mission_wolf3.gd`, `test_world_nebeltal.gd`; Bot `tests/diag_mission_wolf3.gd` (Argumente im Kopf);
  Bilder `tests/diag_mission_wolf3_look.gd -- <ordner> <dorf|patrouille|spiegel|abschied>`.
- **Stand:** vom Nutzer vorerst abgenommen 2026-12-26 (funktioniert; vor allem die Texte ändern sich noch). **Offen:** Sprachaufnahmen; Spielstand in der Mission.

### Mission I.4 „Die Hintertür“ (Nutzervorgabe und gebaut 2026-12-23)

Vorgaben, Vorschläge und Bot-Zahlen in `docs/kampagne/08_mission_1_4_hintertuer.md`. Start über die Kampagne (nach einem Sieg
in I.3) oder `-- mission=wolf_4`. Baubar ist zuerst nur die **Hütte**, einziger Zauber der Feuerball.

- **Start:** die Mitgebrachten aus I.3, mindestens `MIN_BRAVES` 8 Braves. Der Reinkarnationsplatz steht. Wetter sonnig.
- **Gegner:** Stamm 1 ohne Schamanin und ohne KI, vom Skript geführt. `ARMY_WARRIORS` 30 und `ARMY_FIREWARRIORS` 10 stehen je zur
  Hälfte hinter den beiden Furten, eine Wache und fünf Arbeiter in der rechten Basis. Bis zum Angriff sehen sie `SIGHT` 6 m weit
  und greifen ab `AGGRO` 5 m an.
- **Ziel 1, Holzfäller:** mit ihm sprechen (Wölfin ab `TALK_WOLF` 13 m, Anhänger ab 8 m; seit 2026-12-24 auch, sobald jemand auf
  8 m an der Mitte der Lichtung ist). Er zeigt den Pfad über den Berg und schließt sich an. Er fällt nur im Umkreis `FELL_RADIUS`
  10 m und legt sein Holz auf der Lichtung ab. Vorher trug er es in die Hütten der rechten Basis und wurde dort eingespannt, das
  Gespräch kam dadurch Minuten zu spät (Nutzermeldung 2026-12-24).
- **Ziel 2, Technikerhütte** (`TrainingHall`, `HALL_HP` 150): Fällt sie, ist die **Kaserne** baubar, auch nach einem Alarm.
- **Alarm** (`raise_alarm`): wenn die Hütte fällt, ein Anhänger `NOTICE_TIME` 3 s in Sicht eines Kämpfers bleibt oder die Armee
  Schaden nimmt. Arbeiter und Gebäude bemerken nichts. Die Uhr läuft `ALARM_TIME` 300 s (Balken), in Zwischensequenzen steht sie.
- **Verstärkung:** Beim Alarm und beim Angriff wird die Armee auf `ARMY_PER_FOLLOWER` 0,5 je Anhänger aufgefüllt; Gefallene zählen mit.
- **Angriff** (`_march`, `_hunt`): über beide Furten ins Lager, ohne Kriegsnebel und ohne Sichtgrenze. Wer nichts zu tun hat, geht
  auf den nächsten Anhänger los, danach auf die Gebäude.
- **Ziel 3:** die Armee besiegen. **Ziel 4:** zum halb ausgegrabenen Stein der rechten Basis; nach `GLOW_TIME` 15 s kommt mit, wer im
  Umkreis von 15 m steht (`carry_over`), seit 2026-12-24 höchstens `STONE_CARRIES` 20, die nächsten am Stein (Nutzervorgabe: „das
  muss begrenzt sein“, vorher kamen 280 von 600 mit). Zielanzeige und Texte nennen die Zahl.
- **Nebenziel:** die Technikerhütte unbemerkt erreichen.
- **Niederlage:** Die Wölfin ist tot und kein Anhänger lebt mehr.
- **Quelle:** `SpringFall` (`scripts/core/spring_fall.gd`, Shader `spring_water`, `spring_foam`, `spring_mist`) zeigt Bach, Fall in
  zwei Stufen, Schaum und Gischt, nur Aussehen. Verlauf in `WorldFurtwacht.WATER_PROFILE`.
- **Prüfung:** `tests/test_mission_wolf4.gd`, `test_world_furtwacht.gd`; Bot `tests/diag_mission_wolf4.gd` (Argumente im Kopf);
  Bilder `tests/diag_mission_wolf4_look.gd -- <ordner> <anfang|holz|raub|marsch|ende>` und `tests/diag_spring_fall_look.gd`.
- **Stand:** vom Nutzer vorerst abgenommen 2026-12-26 (funktioniert; vor allem die Texte ändern sich noch). **Offen:** Sprachaufnahmen; Spielstand in der Mission.

### Mission I.5 „Der Dornenring“ (gebaut 2026-12-24)

Konzept und Vorgaben in `docs/kampagne/09_mission_1_5_drei_steine.md`. Spielbar von der Landung bis zum Sieg, Stärke vom Nutzer
bestätigt (2026-12-24), mit Szenen, Menütext und Planet (vorerst abgenommen 2026-12-26, Texte ändern sich noch). Seit 2026-12-24 (Freigabe des Nutzers) startbar aus dem Kampagnenmenü
(Planet `dornenwelt`) oder mit `-- mission=wolf_5`. Ein Sieg speichert die Mitgenommenen und die Antwort zum Hauptmann (`CampaignProgress`), I.6 kann beides abfragen.

- **Welt** `WorldDornenwelt` („dornenwelt“, 288 Zellen, kein Wasser, trockenes Gras, violetter Nebel): Landung im Süden, zugewachsenes
  Dorf 50 m südwestlich davon, Aussichtshügel (9 m hoch) mit Bauplatz in der Mitte, im Norden der Dornenring (Radius 55 m) mit drei
  Gruben. Alle Orte, auch die Plätze des Heerlagers, stehen in `WorldDornenwelt.sites`.
- **Hecken:** rund 2200 Dornbüsche und 480 magische. Das Dorf umschließt ein 5 m breiter Gürtel, die Landung einer von 8 m
  (`LANDING_BELT`). Die Landung hat nur 6 m Radius (`LANDING_R`, Nutzervorgabe 2026-12-24): Steinkreis und Leute passen hinein, eine Hütte nicht. Dazu Hecken quer
  durch die Wildnis und eine eigene zwischen Hügel und Ring. `plant` setzt so lange nach, bis jede geplante Zelle gesperrt ist.
- **Dorfruine:** `DecorProp`-Arten `ruin_hut`, `ruin_frame` und `ruin_workshop` aus den Innenskeletten der Gebäude.
- **Garantie (`tests/test_world_dornenwelt.gd`):** Ohne Roden führt kein Weg aus der Landung, ins Dorf oder zum Hügel, ohne Feuerramme keiner in den Ring.
- **Gruben:** in jeder ein leerer Steinsockel (`DecorProp`-Art `stone_socket`), am Rand ein Grabungskran (`dig_crane`), Holzstapel und Stämme. Die Rillen der Sockel
  sind dunkel und leuchten erst zum Sprung auf (`_wake_sockets`). Die zerstörte Försterei lässt Trümmer zurück (`ruin_lodge`).
- **Szenen:** Landung, Aussicht vom Hügel (Dorf, Ring, Heerlager), Fund der Pläne, Ende der Schlacht (der Hauptmann kniet), die drei leeren Gruben und das Gespräch,
  Försterei und Flucht, Aufbruch. Nach der Schlacht erscheint das Ziel „Hauptmann“ erst nach der Szene. Bilder aller Szenen: `tests/diag_mission_wolf5_scenes.gd -- <ordner> anfang|ende|aufbruch [kill]`.
- **Ablauf** (`MissionWolf5.Phase`): freischlagen, Hügel (nur die Wölfin löst aus), Pläne im Dorf (schalten die Werkstatt frei, auch vor dem
  Hügel), Feuerramme, Bresche, Schlacht, Gespräch mit dem Hauptmann, Försterei niederreißen, Flucht des Hauptmanns mit der Frage `w5_captain` (töten oder laufen lassen), Sprung.
- **Försterei** (Nutzervorgabe 2026-12-24): Ihre Pläne gibt es erst, wenn sie zerstört ist. Der Hauptmann lockt die Wölfin mit einem angeblichen Stein unter dem
  Boden hin (`w5_captain_5`); sie findet nur die Pläne und sagt, dass die Lüge doch etwas gebracht hat. Fällt die Försterei schon vorher, entfällt der Hinweis;
  ist der Hauptmann tot, kommt sie selbst darauf (`w5_lodge_alone`).
- **Flucht des Hauptmanns** (Nutzervorgabe 2026-12-24, `_flight_steps`): Nach dem Gespräch kniet er weiter. Ist die Försterei zerstört, meldet ein Anhänger, dass er
  fliehen will (`w5_flight`). Die Wölfin kommt `CHASE_GAP` 9 m hinter ihm ins Bild, egal wo sie vorher war, läuft mit mindestens 9 m/s (`CHASE_SPEED`) und steht nach 2,1 s neben ihm, so dass man beide sieht. Erst dann
  fragt das Fenster. Fiel die Försterei schon vor dem Gespräch, flieht er gleich danach. Lebt er nicht mehr, entfallen Flucht und Frage.
- **Mitgenommen** werden aus I.4 12 bis 20 Leute (`MIN_PEOPLE`, `MAX_PEOPLE`), nach I.6 höchstens 30 (`CARRIES`, Nutzer 2026-12-24, vorher 50): die nächsten um die
  Wölfin im Umkreis von 15 m, nach 15 s an den Gruben.
- **Heer:** 50 Leute am Anfang, fünf Hütten mit `HUT_CREWS` 1, 1, 1, 2, 2. Vier Hütten schicken in die Kaserne, eine in den Feuertempel. Es wächst ab dem
  Hügel oder ab einer früheren Bresche und hört bei 300 auf (gemessen: genau 18 Minuten). Nach der Bresche stößt ein Viertel nach, der Rest hält den Ring.
- **Bresche** gilt, sobald vom Vorplatz ein Weg zum Sammelplatz führt. Ein Auftrag der Ramme räumt nur eine Tasche, meist braucht es zwei.
- **Sieg:** Kein Krieger und kein Feuerkrieger der Harpie lebt mehr, danach Hauptmann, Försterei und Sprung. **Niederlage:** Die Wölfin ist tot und kein Anhänger
  lebt mehr. Vor der Bresche genügt es, dass kein Anhänger mehr lebt, denn allein kann sie keine Ramme bauen. Danach jagt sie das ganze Heer.
- **Neue Bausteine:** `Unit.spare_life` und `at_mercy` (wer sterben würde, kniet mit 1 LP, ist kein Ziel und nimmt keinen Schaden; `kneel`,
  `rise_from_mercy`, `strike_down`), `Tribe.locked_vehicles` (Werkstatt baut hier nur die Ramme), `Tribe.extra_housing` (Wohnraum bis 300).
- **Prüfung:** `tests/test_mission_wolf5.gd`; Bot `tests/diag_mission_wolf5_play.gd`; Bilder aus dem echten Spiel `tests/diag_mission_wolf5_look.gd -- <ordner>`.
- **Offen:** Sprachaufnahmen, Spielstand in der Mission; die Fassung mit Flucht und Szenen ist nicht von Hand gespielt.

### Mission I.6 „Der weite Sprung“: (gebaut 2026-12-24)

Konzept und Vorgaben in `docs/kampagne/10_mission_1_6_weiter_sprung.md`. Gebaut sind die Schritte 1 bis 4, die Mission läuft von Anfang bis Ende. Seit 2026-12-25 vom Nutzer abgenommen,
im Kampagnenmenü (Planet `kahle_hoehe`) und mit Platzhalterstimmen; auch mit `-- mission=wolf_6`: Die Festung steht, die Wölfin landet mit bis zu 30 Leuten auf der Straße, darunter mindestens 10 Braves (`MissionWolf6`).

- **Welt** `WorldKahleHoehe` („kahle_hoehe“, 432 Zellen, kein Wasser, Regen von Anfang an): oben grauer Fels, unten dürres Gras. Eine Geländestufe (11 m) trennt beide.
  Oben die Festung der Harpie auf einer Hochfläche (13 m) mit einer Rampe im Westen und die Straße des Wagens, unten im Südosten die Mulde für die Siedlung hinter
  einer Felswand mit zwei Lücken, eine Felsnische, der Baumklumpen und hinter einem Spalt der Platz des Totems. Alle Orte stehen in `WorldKahleHoehe.sites`.
- **Wege:** Tor bis Siedlung 457 m, davon 195 m Serpentinen (`TRAIL`, drei Kehren), Straße bis zum Tor 290 m, der Wagen steht 20 m vor der Landung.
- **Bäume** nur im Wald der Festung (46) und im Klumpen (12), `plant`. Die Mission setzt `TreeManager.max_trees` auf 0, darum wächst nichts von selbst nach;
  Förstereien pflanzen trotzdem.
- **Garantie (`tests/test_world_kahle_hoehe.gd`):** Die Rampe ist der einzige Weg in die Festung, die Serpentinen der einzige hinunter, der Spalt der einzige zum
  Totem; Katapulte kommen überall durch, wo das Heer marschiert. Bilder: `tests/diag_world_kahle_hoehe_look.gd -- <ordner> [oben|orte|spiel|tempo]`.
- **Offen:** Abnahme des Aussehens; Steinmännchen fehlen. Das Totem stellt die Mission auf.

**Bausteine (Schritt 2, gebaut 2026-12-24).** Werte in `Balance.MISSION_SHAMAN_*` und `MISSION_GUIDE_*`,
Tests in `tests/test_mission_parts.gd`, Bilder mit `tests/diag_mission_parts_look.gd -- <ordner> woelfin|harpie|reh`.

- **Schamanin ohne Verfügung** (`MissionDirector.send_shaman_away(text, sekunden)`, `set_shaman_left`, `call_shaman_back(ort)`): Sie ist von der Karte, lebt aber. Auswahl,
  Klick auf ihr Bild und Zauber sind gesperrt (`Tribe.shaman_at_hand`), ein laufendes Zielen bricht ab, Ladungen bleiben und laden weiter. Ihr Bild in der Leiste ist
  abgedunkelt, darunter stehen Tätigkeit und Restzeit („Studiert die Steine 3:20“). Die Uhr stellt das Skript.
- **Feindliche Schamanin per Skript** (`MissionShaman`): zaubert nach festem Takt ohne Mana (Feuerball 12 s, Schwarm 30 s, Blitz 45 s, gerechnet ab dem Zauber; ohne
  Ziel wartet er). Blitz auf den Stärksten, aber nicht zweimal nacheinander auf denselben; Feuerball ins Gedränge, Schwarm ab drei Leuten; ist niemand da, auf
  Gebäude. Der Turmbann gilt auch für sie. Unter 7 m Abstand weicht sie aus, höchstens alle 6 s und 15 m um ihren Platz (`post`), sonst wehrt sie sich; dem Gefecht folgt sie nur
  hinter ihren Leuten. Ist sie weiter als 15 m von `post` weg, geht sie dorthin zurück. Mit `leave()` bricht sie ab und fliegt heim. Bei null Leben kniet sie 1,5 s und fliegt 7 m hoch über alles hinweg nach Hause (`Unit.fly_away_to`), unverwundbar bis zur Landung, dort wieder gesund.
- **Reh als Führer** (`MissionGuide`, `Animal.guide`): läuft 6 m/s auf dem Weg voraus, wartet ab 16 m Abstand mit Blick zu ihr und läuft weiter, sobald sie auf 8 m heran ist. Es flieht nicht,
  gehört zu keinem Rudel, nichts verletzt, wirft oder erschreckt es, niemand kann es jagen oder anklicken. Zwischen beiden leuchtet eine Spur am Boden (`GlowTrail`), hinter ihr verlischt sie.

**Die erste Hälfte (Schritt 3, gebaut 2026-12-24).** `mission_wolf_6.gd`, Werte dort als Konstanten; Tests `tests/test_mission_wolf6.gd`, Bot `tests/diag_mission_wolf6_play.gd`,
Bilder `tests/diag_mission_wolf6_look.gd`.

- **Überfall** (`Phase.AMBUSH`): Wagen (`CageWagon.speed` 1,5 m/s) 20 m vor der Landung, 12 Krieger und 8 Feuerkrieger laufen neben ihm. Kommt jemand auf 11 m an eine Wache heran, greifen alle an;
  ist im Umkreis von 26 m niemand mehr, kehren sie zum Wagen zurück. Wagen am Tor oder Wölfin tot: verloren.
- **Rückzug** (`RETREAT`): Gezählt werden Sekunden, in denen ihr Weg zur Mulde kürzer wird; bei 20 kommt die Ankunftsszene. Sie stellt Steinkreis, zwei Förstereien und 17 Holz hin und holt alle
  Lebenden nach. Die Stapel liegen im Umkreis von 12 m um den Steinkreis, sonst zählt die Leiste sie nicht.
- **Ohne sie** (`BUILD`): Die Uhr der Harpie läuft ab der Landung (`clock`, in Szenen und oben nach 4:55 steht sie). 3:00 Szene am Tor, ab 3:05 Aufbruch in Gruppen, Lager über den Serpentinen, 7:00
  Ankunft (`ARRIVAL`). Der Spieler sieht Lager und Gruppen durch den Nebel. Alle außer Braves lösen an der Linie um `trail_foot` (7 m) dasselbe sofort aus.
- **Gespräch und Schlacht** (`TALK`, `BATTLE`): Das ganze Heer (35 Leute, Nutzervorgabe 2026-12-24, vorher 40: 19 Krieger, 8 Feuerkrieger, je 2 Katapulte und Bolzenwerfer mit 2 Mann) wird vor die Siedlung gestellt und greift durch beide Lücken an;
  Nach dem Gespräch läuft die Wölfin sichtbar zu ihren Leuten zurück (4 s in Waffenruhe, `STEP_BACK`; Nutzermeldung 2026-12-25: vorher stand sie plötzlich dort), erst dann beginnt die Schlacht.
  Untätige bekommen alle 3 s ein neues Ziel. Bei 4 Übrigen flieht der Rest, und die Harpie fliegt heim. Verloren ist, wer die Wölfin und alle Anhänger verliert.
- **Neu im Unterbau:** `Tribe.holds_fire` (niemand sucht sich selbst Ziele, für Szenen), das Ziel einer Mission als goldene Raute auf der Minikarte (alle Missionen mit Markierung),
  `MoonStones` (leuchtende Steinplatten).

**Die zweite Hälfte (Schritt 4, gebaut 2026-12-24).** Nach der Schlacht kommt schon das nächste Heer, die Wölfin kann wegen der Türme nicht springen, ein Reh führt sie zum Totem.

- **Vor dem Reh** laufen alle freien Leute zum Steinkreis und auf dessen Ostseite (Nutzervorgabe 2026-12-25, `_gather`), damit niemand das Reh verdeckt; wer noch im Bild steht, wird im Schnitt
  dorthin gestellt (`_clear_the_way`). Förster, Turmbesatzungen, Fahrzeuge und Leute in Ausbildung bleiben. Die Kamera sucht eine Seite ohne Baum davor (`open_yaw`).
- **Fährte** (`DEER`): `MissionGuide` von der Siedlung zum Totem (gut 120 m). Lebt die Wölfin am Ende der Schlacht nicht, wartet die Szene auf ihre Rückkehr am Steinkreis.
- **Wellen** (`RAID_*`): 8 Mann, je 3 mehr, höchstens 24; die erste startet im Lager über den Serpentinen, die zweite am Tor, dann alle 40 s eine. Sie greifen die Siedlung an und erst dann die
  Wölfin, wenn dort niemand mehr lebt.
- **Totem** (`TOTEM`): 1000 Kraft (`POWER_NEEDED`, Nutzervorgabe 2026-12-24, vorher 200, kurz 600), solange sie im Umkreis von 8 m steht: das ganze Manaeinkommen des Stammes ohne Abzüge (`Tribe.mana_rate`) und 1 je Sekunde vom Totem.
  Die Zauber laden daneben normal weiter. Wer mitgekommen ist, geht zur Siedlung zurück.
- **Sprung** (`JUMP`): Schlussszene. Ein Heer überrennt die Siedlung, mit den Steinen misslingt der Sprung, ohne sie gelingt er, die Harpie findet die Steine. Sieg „Die Wölfin ist entkommen. Allein.“
- **Neu im Unterbau:** `JumpLight` (Lichtsäule), `MissionShaman.fetch` (sofort an einen Ort, auch aus dem Flug), `MissionDirector.drop_waiting_lines` (überholte Hinweise fallen weg).

### Fahrzeugszenarien (Nutzervorgabe 2026-12-12)

- „Szenarios“ → **„Fahrzeugszenarien“** (`MainMenu._build_vehicles_page`, Seite `VEHICLES_PAGE`): je ein
  Szenario für **Katapult, Feuerramme und Bolzenwerfer** (kein Luftschiff), Modus `MatchConfig.Mode.VEHICLE_BATTLE`
  mit `vehicle_kind`, aufgebaut von `Main._setup_vehicle_battle`. Direktstart `-- vehicles=catapult|fire_ram|flak`.
- Eigene Seite: **100** Krieger, Feuerkrieger und Prediger im Wechsel (`Balance.VEHICLE_SCENARIO_ARMY`) und
  **5** Fahrzeuge der gewählten Art (`VEHICLE_SCENARIO_VEHICLES`), jedes **voll mit Technikern** besetzt.
  Feuerramme und Bolzenwerfer stehen in einer Reihe vor der Armee, Katapulte dahinter.
- Gegner: **200** aus demselben Mix (`VEHICLE_SCENARIO_ENEMIES`) östlich der Mitte, rund 44 Zellen entfernt; sie
  marschieren nach **8 s** (`VEHICLE_SCENARIO_ENEMY_DELAY`) mit Angriffsbewegung auf die eigene Armee los.
- Spielwiese wie die Debugschlacht: keine Basen, keine Schamaninnen (`MatchConfig.has_shaman`), keine
  Siegprüfung, nicht speicherbar.
- Prüfung: `tests/test_vehicle_scenario.gd`; der Aufbau per Headless-Start mit `-- vehicles=<art>`.

### Kampfszene hinter dem Hauptmenü (Nutzervorgabe 2026-12-12)

- Hinter den Menüseiten läuft eine **endlose Schlacht ohne Ton**: ein eigenes `scenes/main.tscn` im Modus
  `MatchConfig.Mode.MENU_BATTLE` (`MatchConfig.menu_battle()`), als Kind des Menüs gebaut
  (`MainMenu._start_background_battle`, ein Bild nach dem Menü). Ein Schleier (`BattleVeil`) blendet in 1,5 s von
  deckend auf Alpha 0,3 (`BATTLE_VEIL_ALPHA`, `BATTLE_FADE_IN`); die Seiten bleiben lesbar. `-- nomenubattle`
  zeigt das Menü ohne Schlacht.
- Gesteuert von `MenuBattle` (`scripts/core/menu_battle.gd`), Standardinsel: zwei Seiten (Stamm 0 und Stamm 1
  an den beiden Enden einer Kampfachse durch die Mitte) beginnen 8 Zellen vor der Mitte mit je **30** Fußeinheiten,
  einem Fahrzeug und ihrer Schamanin (Art zufällig). Danach kommen alle **5 s** je Seite **7** neue Fußeinheiten
  und alle **16 s** ein Fahrzeug. Für Start und Nachschub gelten dieselben Chancen. Auf Krieger und Hirschkrieger
  entfallen je 25 %, auf Feuerkrieger 30 % und auf Prediger 20 %. Katapult, Feuerramme, Bolzenwerfer Ausf. A,
  Bolzenwerfer Ausf. B und Dampfpanzer sind gleich wahrscheinlich und starten voll mit Technikern besetzt.
  Untätige Einheiten bekommen alle 3 s eine Angriffsbewegung zum gegnerischen Tor (22 Zellen
  vor der Mitte auf der Achse), neue sofort.
- **Nachschub außerhalb des Bildes (Nutzervorgabe 2026-12-12):** Verstärkung, Fahrzeuge und eine wiederkehrende
  Schamanin erscheinen nie im Bild, sondern laufen herein. Jeder Spawn sucht auf Ringen 18–64 Zellen um die Mitte,
  höchstens 80° neben dem eigenen Achsenende und auf der Insel der Mitte, die dem eigenen Tor nächste Zelle, die die
  Kamera nicht sieht: kein Punkt im Umkreis von 3 m und bis 3 m über dem Boden landet im um 48 px vergrößerten Bild
  (`MenuBattle._search_spawn`, `_hidden` über `Camera3D.unproject_position`, seitlicher Versatz eingeschlossen).
  Findet eine Seite keine verdeckte Zelle mehr, weil die kreisende Kamera inzwischen längs der Achse blickt, dreht
  sich die **Kampfachse** quer zur Blickrichtung (± 25° zufällig, höchstens alle 8 s; jede Seite behält ihr näheres
  Ende, `_turn_axis`). Zum Start steht die Achse quer zur Kamera; die Startarmee steht bewusst im Bild.
- **Obergrenze je Seite:** **70** Einheiten (Besatzung eingeschlossen, `MAX_UNITS`) und **3** Fahrzeuge
  (`MAX_VEHICLES`). Verstärkung kommt nur bis zur Grenze; so bekommt die schwächere Seite mehr Nachschub und die
  Zahl der Einheiten und Geschosse wächst nicht an. Durch Bekehren oder Kapern kann eine Seite kurz darüber liegen,
  beide zusammen nie über 140.
- **Zufällige Zauber:** alle 6 s zaubert abwechselnd eine Schamanin auf einen Gegner im Kampfgebiet (Ladung wird
  aufgefüllt): Feuerball, Blitz, Schwarm, Tornado, Feuerregen, Hypnose, Erdbeben, Vulkan, Landbrücke, Absenken,
  Ebnen (`MenuBattle.SPELLS`; keine Golems, kein Baumwachstum). Eine gefallene Schamanin kommt nach 12 s außerhalb
  des Bildes wieder.
- **Gelände wird wieder planiert:** `MenuBattle` merkt sich die Höhen der Karte beim Aufbau. Jede Verformung
  (`Events.terrain_deformed`) markiert Kacheln von 8 × 8 Zellen; eine Kachel, die 8 s lang nicht mehr verändert
  wurde und an der keine Lava (Vulkanzone, Lavastrom) und kein laufender Zauber-Morph mehr wirkt, wird über 4 s per
  `TerrainMorph` auf die ursprünglichen Höhen zurückgeführt (`REPAIR_DELAY`, `REPAIR_DURATION`, `repair_plan`).
- **Stumm:** `AudioManager.world_muted` verwirft alle Welt-Geräusche (Einzelklänge und Schleifen), keine
  `CombatAudio`. Bedienklänge und Musik des Menüs bleiben. Jede echte Partie setzt den Schalter in `Main._ready`
  zurück.
- **Ohne Bedienung:** HUD (`$UI`) unsichtbar und angehalten, kein eigener Mauszeiger, keine Tasten
  (`Main._unhandled_input`). Die Kamera kreist um die Mitte (`CameraRig.start_orbit`: 32 m Abstand, 30° Neigung,
  eine Runde in 3 min) und ist um 16 m seitlich versetzt (`Camera3D.h_offset`), damit das Gefecht rechts neben
  dem mittigen Menüfeld liegt statt dahinter. Keine Siegprüfung, nicht speicherbar.
- **Sauberer Wechsel:** Die Schlacht hängt am Menü und wird mit ihm freigegeben; sie hat keine Timer oder Tweens
  außerhalb ihrer Knoten. Beim Verlassen schaltet `MenuBattle._exit_tree` den Ton wieder an und leert `GameState`
  (nur wenn es noch ihre Welt hält).
- Prüfung: `tests/test_menu_battle.gd`; Dauerlauf und Szenenwechsel `tests/diag_menu_battle.gd -- seconds=<s>
  speed=<faktor>` (ohne `--headless` mit Standbildern und Bildrate).

### Animierter Mauszeiger (Nutzervorgabe 2026-12-12)

- Statt des Systempfeils ein **Blitz mit heller Spitze** (`scripts/ui/game_cursor.gd`, `GameCursor`). Die Spitze ist
  der Klickpunkt (`HOTSPOT`). Alles wird im Code gezeichnet, keine fremden Bilder: Polygon des Blitzes
  (`bolt_polygon`), Kantenglättung über Abstandsfelder. 48 × 48 px, 8 Animationsbilder im Abstand von 0,09 s
  (`FRAMES`, `FRAME_TIME`): die Spitze flackert, ein heller Puls läuft den Blitz entlang zur Spitze.
- **In Menüs mit Lichteffekt:** pulsierender Schein um den Blitz und ein Lichtpunkt an der Spitze. Gilt im Hauptmenü
  (`menu_mode`) und in der Partie, solange das Spiel angehalten ist (Pausenmenü, Handbuch aus der Pause,
  Endbildschirm; `GameCursor.glow_on`). **Im Spiel** derselbe Blitz ohne Licht.
- **Zusatzsymbol** rechts neben dem Blitz, nur wenn **Einheiten** angewählt sind (bei angewählten Gebäuden nie). Es
  zeigt, was ein Rechtsklick an dieser Stelle befehlen würde (`SelectionManager.cursor_badge`, dieselbe Reihenfolge
  der Prüfungen wie `_command_move`; für eigene Gebäude `GameCursor.building_badge`, das
  `_apply_building_command` nachbildet):
  - **Laufen** über der Karte (auch wo der Rechtsklick nur hinläuft, z. B. eine Werft für Braves, ein volles Haus,
    ein Holzlager, eine Wolkenkante zum Abwerfen getragenen Holzes).
  - **Schwert** über angreifbaren Gegnern: Einheiten, Fahrzeuge, angreifbare feindliche Gebäude; über einem eigenen
    Gebäude mit Plünderern, wenn Fahrzeuge dabei sind.
  - **Bei Braves zusätzlich:** **Hammer** über einer Baustelle (auch Ausbau und Abriss) und einem beschädigten,
    reparierbaren Gebäude; **Axt** über einem Baum oder Holzstapel (beim Baum auch für die Genesisgolemin, die ihn
    fällt); **Schild** über einem heilen Ausbildungsgebäude (auch Totem und Ritualkammer) und über Werkstatt,
    Wohnhaus oder Förster, solange dort Platz ist (`Hut.has_crew_room`, `Forester.has_free_slot`,
    `Workshop.has_free_slot_for`).
  - Ergänzung ohne eigene Vorgabe: **Schild** auch über einem eigenen Wachturm mit Platz, wenn Einheiten angewählt
    sind, die ihn besetzen können.
  - Maßgeblich ist, was der Strahl unter dem Zeiger zuerst trifft, wie beim Rechtsklick: steht ein Baum vor einer
    Baustelle, zeigt der Zeiger die Axt.
  - Kein Symbol über der Seitenleiste, beim Ziehen eines Rahmens, beim Platzieren, beim Zielen eines Zaubers und in
    den scharf geschalteten Modi (Angriffsmarsch, Ernte, Abwurf), die eigene Marken zeichnen.
- Technik: Hardware-Mauszeiger (`Input.set_custom_mouse_cursor`), damit er nie hinter der Maus herläuft. Jedes Bild
  wird einmal gerechnet und zwischengespeichert, gewechselt wird nur, wenn sich Bild, Licht oder Symbol ändern. Das
  Symbol fragt höchstens alle 0,1 s nach (`BADGE_INTERVAL`), weil die Auswahl unter dem Zeiger alle Einheiten
  durchgeht. Headless passiert nichts. Der Zähler der Auswahl am Zeiger (`CursorCountLabel.OFFSET`) rückt unter das
  Symbol (26, 24 statt 18, 14).
- Das Licht läuft bis `GLOW_REACH` (14 px) um den Blitz weich auf null aus; die Menübilder haben dafür ringsum
  `GLOW_MARGIN` (8 px) mehr Platz, der Klickpunkt rückt mit (`GameCursor.hotspot_for`). Vorher war es an der Spitze
  als Rechteck abgeschnitten (behoben 2026-12-23).
- Prüfung: `tests/test_game_cursor.gd` (Bilder, Symbolwahl); Optik `tests/diag_cursor_look.gd -- <bild.png>`
  (Bogen aller Bilder, läuft headless); in einer echten Partie `tests/diag_cursor_badge.gd` (Symbol über Baum,
  Ausbildungslager, Baustelle, Haus, Gegner, Boden).

### Nebel des Krieges (Nutzervorgabe 2026-12-20)

Jeder Stamm sieht nur, was seine Einheiten und Gebäude sehen. Grundsätzlich an: in **jedem Skirmish** (ohne
Menüschalter, `MatchConfig.fog_of_war`, im Spielstand; alte Skirmish-Stände bekommen ihn beim Laden) und für die
künftige Kampagne. **Aus** im Überleben, in der Startmission, den Sandkästen, den Fahrzeugszenarien und der
Menü-Kampfszene. Kern: `scripts/core/fog_of_war.gd` (`FogOfWar`, Kind von Main, `FogOfWar.active`); Darstellung
`scripts/ui/fog_view.gd` (`FogView`) und `shaders/fog_of_war.gdshader`; Tests `tests/test_fog_of_war.gd`,
Messung `tests/benchmark_fog.gd`.

- **Sichtweiten** (Radien ab der Einheit, ohne Sichtlinie: Hügel verdecken nichts; Werte `Balance.FOG_*`):
  Fußeinheiten 10 m (`FOG_SIGHT_UNIT`), Schamanin 15 m (`FOG_SIGHT_SHAMAN`), fertiger Wachturm 15 m ab der Mitte
  (`FOG_SIGHT_WATCHTOWER`), jedes andere eigene Gebäude und jede Baustelle 8 m über den Grundriss hinaus
  (`FOG_SIGHT_BUILDING_MARGIN`, Nutzerwahl 2026-12-20). Fahrzeuge so weit wie ihre Reichweite, mindestens 10 m
  (`FOG_SIGHT_VEHICLE_MIN`): Katapult 16 m, Bolzenwerfer 14 m, Feuerramme 10 m (Reichweite 5 m), Luftschiff 10 m;
  ein unbemanntes Fahrzeug sieht nichts. Goleminnen ihre Reichweite (`Golem.reach`, wächst mit), mindestens 10 m
  (`FOG_SIGHT_GOLEM_MIN`, Nutzerwahl 2026-12-20). Eingebaut sind sie nur über `FogOfWar.sight_of`.
- **Drei Zustände je Stelle:** unerkundet (nie gesehen), erkundet (einmal gesehen), sichtbar (jetzt gesehen).
  Verlässt die Sicht eine Stelle, deckt sich der Nebel wieder zu (Nutzervorgabe 2026-12-20): **Gelände, Bäume und
  zuletzt gesehene Gebäude bleiben, feindliche Einheiten, Fahrzeuge, Goleminnen, Zaubereffekte und Geschosse sieht
  man nur mit aktiver Sicht.**
- **Darstellung (Spieler):** unerkundet fast schwarz (Deckkraft 0,92), erkundet abgedunkelt (0,55), sichtbar normal
  (`FogOfWar.DARK_*`). Eine bildschirmfüllende Schicht liest die Tiefe jedes Pixels, rechnet die Weltposition zurück
  und dunkelt nach dem Sichtgitter des Spielers ab — Gelände, Bäume, Gebäude und Meer gleich; der Himmel bleibt.
  Die letzten zwei Gitter werden über das Auffrischintervall überblendet, der Rand der Sicht gleitet. Feindliche
  Sprites blendet der `UnitRenderer` aus (Transform auf null, auch der Schatten), Fahrzeuge und Goleminnen `FogView`
  je Bild, ebenso alles in der Gruppe `FogOfWar.FX_GROUP` (jedes Geschoss und jeder Zaubereffekt über
  `UnitManager.register_projectile`, nach seinem Ursprung), dazu Statussymbole, Sterne und Wasserspritzer.
  Feindliche Einheiten außer Sicht lassen sich nicht anwählen oder angreifen; ein nie gesehenes Feindgebäude ist
  für Zeiger, Rechtsklick und Hover nur Boden (`SelectionManager._fog_hides/_fog_shows`).
- **Minimap ebenso:** dieselbe Abdunklung (außerhalb der Scheibe durchsichtig), Feindgebäude erst nach Sichtung,
  Geister zerstörter als Quadrat, Feindeinheiten nur in Sicht.
- **Gedächtnis der Gebäude** (RTS-üblich; Vorschlag des Auftrags 2026-12-20, so umgesetzt): ein einmal gesehenes
  Feindgebäude bleibt bekannt (Mitte, Stamm, angreifbar, Reinkarnationsplatz). Wird es außer Sicht zerstört, bleibt
  es als **Geist** (Kopie seiner Modelle beim Spieler, Eintrag bei der KI), bis der Stamm die Stelle wieder sieht.
  Fällt ein Stamm, vergessen alle seine Gebäude (sein Ausscheiden ist öffentlich). Solange es steht, zeigt ein
  gemerktes Gebäude im Nebel seinen **aktuellen** Zustand (Schaden, Ausbau) — kein eingefrorenes Bild.
- **Startwissen** (Nutzerwahl 2026-12-20): jeder Stamm kennt von Anfang an die Reinkarnationsplätze der Gegner
  (`FogOfWar.reveal_start_sites`): gemerkt, ihr Grundriss erkundet, die Umgebung bleibt dunkel.
- **Technik:** Sichtgitter mit 2-m-Zellen (`FOG_CELL_SIZE`; 144er-Karte 72×72) als LA8-Bilder je Stamm; jede
  Sichtquelle ist ein nativer `Image.blit_rect_mask` eines zwischengespeicherten Kreises bzw. Gebäudeumrisses,
  Einheiten auf derselben Zelle mit gleicher oder kleinerer Sicht werden übersprungen. Neu berechnet wird nie je
  Bild, sondern höchstens ein Stamm je Physikschritt, der am längsten fällige: der Spieler alle 0,25 s
  (`FOG_UPDATE_INTERVAL`), die KIs alle 0,5 s (`FOG_UPDATE_INTERVAL_AI`). Gemessen (`benchmark_fog.gd`, 288er-Karte,
  4 × 1000 Braves): 1,3 ms je Auffrischung in den Basen, 2,1 ms über die Karte verteilt, zusammen rund 13–21 ms je
  Sekunde.
- **Bewusst nicht:** keine Sichtlinie über Hügel; Geländeverformungen und Bäume im Nebel zeigen den aktuellen
  Stand; Geräusche aus dem Nebel bleiben hörbar; die Stammesbalken der Seitenleiste bleiben. Nach dem Laden zeigt
  ein Geist sich nur auf der Minimap (sein Modell gibt es nicht mehr).
- **Vorschläge, offen:** Sichtweite der Goleminnen je nach Größe (statt nur Reichweite); große Goleminnen über den
  Nebel hinaus sichtbar machen.

### Wetter (Nutzervorgabe 2026-12-22, gebaut 2026-12-23)

Vier Arten: sonnig (wie zuvor), neblig, Regen, Sturm. Nacht und Beleuchtung sind zurückgestellt. Plan mit Messungen:
`plans/10q_weather.md`.

| Wirkung | Neblig | Regen | Sturm | Konstante |
|---|---|---|---|---|
| Sichtweite −3 m für Einheiten, Fahrzeuge, Goleminnen, Türme und Gebäude | ja | – | ja | `WEATHER_SIGHT_LOSS` |
| Schaden von Feuerkriegern, Katapulten, Bolzenwerfern und Dampfpanzern −20 % | – | ja | ja | `WEATHER_RANGED_FACTOR` |
| Branddauer von Einheiten und Tieren −50 %, Schaden je Sekunde gleich | – | ja | ja | `WEATHER_BURN_FACTOR` |
| Wachstum und Vermehrung der Bäume +50 % | – | ja | – | `WEATHER_TREE_FACTOR` |
| Alle 8 bis 18 s ein Blitzeinschlag | – | – | ja | `WEATHER_STRIKE_MIN`, `_MAX` |

- **Gilt für alle Stämme gleich.** Zerstörungsstufen durch Fahrzeuge, Lava und Zauber bleiben bei jedem Wetter
  gleich, ebenso die Bomben des Vulkans (`SiegeShot.weathered`) und der Untergang brennender Fahrzeuge.
- **Blitze** (Nutzervorgabe 2026-12-23): an zufälliger Stelle der Scheibe, auch über dem Meer. Ein Einschlag wirkt wie
  der Zauber Blitz (`LightningSpell.strike_from_storm`: Schaden, Schleudern, 2 Zerstörungsstufen, Brand an Bäumen und
  Stapeln, Luftschiffe explodieren), trifft aber jeden Stamm und verschont niemanden. Der Strahl ist auch im Nebel des
  Krieges zu sehen. Das Wetterleuchten dazwischen ist nur Licht.
- **Zielwahl:** Solange das Wetter die Sicht verkürzt, suchen sich Einheiten, Fahrzeuge, Türme und Goleminnen nur
  Ziele, die ihr Stamm sieht (`FogOfWar.veil`, `veiled`). Befehle und Gegenwehr gelten weiter, gemerkte Gebäude auch.
  Ohne Nebel des Krieges entfällt beides, dann ist der Nebel nur Optik.
- **Ablauf** (`Weather`): Übergang in 20 s (`WEATHER_FADE_TIME`), die Regeln wechseln in dessen Mitte mit einer Meldung.
  „Wechselhaft“ entscheidet alle 3 bis 5 Minuten über das Wetter. Der Spielstand speichert die Restzeit und
  die eigenen Zufallsgeneratoren für Wetter und Blitze.
- **Skirmish:** Schalter „Wetter“ im Menü, ab Werk aus; an mit Wechselhaft, Neblig, Regen oder Sturm
  (`MatchConfig.weather`). Bei „Wechselhaft“ ist es im Mittel 2/3 der Zeit sonnig, 1/6 regnet es, je 1/12
  entfallen auf Nebel und Sturm mit Blitzen. Dieselben Anteile gelten für die Startauswahl. Nach Regen,
  Nebel oder Sturm klart es auf. Bei Sonne bleibt es mit 50 % Wahrscheinlichkeit sonnig, ohne neue Meldung.
  Andernfalls folgen Regen, Nebel oder Sturm im Verhältnis 2:1:1. Überleben und Sandkästen bleiben sonnig.
  Direktstart z. B. mit `-- skirmish=1 weather=storm`.
- **Kampagne:** Startwetter je Mission über den Schlüssel `weather` im `MissionCatalog`, Wechsel aus dem Skript mit
  `MissionDirector.set_weather(art, sekunden)`, gezielter Blitz mit `Weather.strike_at(punkt)`. I.1 und I.2 sind sonnig.
- **Optik** (`WeatherView`, nicht headless): Licht als Faktor auf das der Karte, Nebelschwaden, Regen, nasser Boden mit
  Pfützen, Wind im Gras. Unbeleuchtete Sprites tönt der globale Shaderwert `weather_tint`. Die Szene nimmt ihr
  Umgebungslicht aus dem Himmel (`ambient_light_source = 3`); bei trübem Wetter mischt `diffuse` die Umgebungsfarbe zu.
  Optionen: „Wettereffekte“ voll oder reduziert (halber Regen, keine Pfützen, kein Aufleuchten).
- **Ton:** Dateiplätze für Donner, Regen und Wind in `assets/README.md`, bisher stumm.
- **Prüfung:** `tests/test_weather.gd`, `tests/diag_weather_look.gd` (Bilder), `tests/benchmark_weather.gd`,
  `tests/diag_ai_match.gd -- weather=storm`.

## 4. Einheiten & Steuerung

| Einheit | Rolle |
|---|---|
| **Schamanin** | Wichtigste Einheit, einzige Zauberwirkerin. **HP = 4 × Brave**, **Nahkampfschaden = 2 × Brave**. Stirbt sie, **respawnt** sie nach einer Wartezeit am **Reinkarnationsplatz** (Reincarnation Site); der Stamm des Tötenden bekommt einmalig **10 % der minütlichen Manaproduktion ihres Stammes** auf seine aktiven Aufladeraten verteilt. Pro Stamm genau eine. |
| **Brave (Gefolgsmann)** | Basis-Einheit. Sammelt **passiv Holz** und baut Gebäude aus. Wird von Hütten gespawnt. |
| **Techniker** | Ausbildung in der **Ausbildungshalle** (7 s seit 2026-12-10, davor 8 s, bis 2026-11-21 10 s). Werte wie ein Brave, aber **70 LP** (Nutzervorgabe 2026-12-07; 65 seit 2026-11-17, Brave 60), Nahkampf **50 % Tritt / 50 % Schlag** (kein Schubser). Zivil **baut und repariert** er wie ein Brave, **fällt aber nie einen Baum** und **bemannt keine Hütten** — er verbaut nur Holz, das schon in Reichweite liegt (Stapel/Holzstation). Sein Wert liegt an Bord: **jedes Fahrzeug mit mindestens einem Techniker fährt 33 % schneller** (einmalig, stapelt nicht — außer auf der Feuerramme: dort seit 2026-11-21 +5 % je weiterem Techniker, 4er-Crew +48 %). **Katapult:** vom ersten Techniker **keine** Feuerrate, stattdessen sind **die Techniker an Bord** (nur sie) feuer-, panik- und bekehrungsresistent wie auf der Feuerramme (Nutzervorgabe 2026-12-12, `SiegeEngine.crew_aura_for`; vorher +20 % Feuerrate vom ersten, bis 2026-11-21 +33 %), **+15 % je weiterem, additiv** (6er-Crew = +75 %, vorher +95 %), und der erste bringt **+1 m Reichweite** (`TECHNICIAN_SIEGE_RANGE_BONUS`, auch im Reichweitenring). **Feuerramme:** vom ersten **kein** Feuerratenbonus — stattdessen sind **die Techniker an Bord** (nur sie) feuer-, panik- und bekehrungsresistent; jeder weitere gibt +12 % (4er-Crew = +36 %; bis 2026-11-21 +10 %). **Luftschiff:** repariert die Hülle wie die Feuerramme ihre Feuer-Leben (1 Trefferpunkt je 30 s, bei `AIRSHIP_HULL_HITS = 2` also genau ein zurückgewinnbarer Treffer, das Hüllenfeuer geht dabei aus), und **jeder Techniker nach dem ersten** gibt **allen Insassen** einen **Stärke**-Stack (×1,8 je Stapel seit 2026-11-21, vorher ×1,5). Boni zählen nur für Techniker, die wirklich am Posten sind (dieselben Bedingungen wie `active_crew_count`) — ein bekehrter, panischer oder zu Fuß kämpfender Techniker zählt nicht. **Ein BRENNENDER Techniker auf der Feuerramme schon** (2026-09-10): die Ramme fährt durch ihren eigenen Flammenkegel und zündet dabei ihre Besatzung an, und mit der Feuerresistenz ist das folgenlos (5 statt 15 HP/s, keine Panik) — sie bedient und feuert weiter, statt die Ramme neutral werden zu lassen. Die Ausnahme hängt am **Buff**, nicht an der Einheitenart: ein brennender Brave auf derselben Ramme fällt wie bisher aus. Seit 2026-12-12 bleiben brennende Techniker auch auf Katapult und Bolzenwerfer am Posten, weil sie dort dieselbe Aura bekommen; auf dem Luftschiff gibt es sie nicht. **„Mit Technikern besetzen“** (Nutzervorgabe 2026-12-07, Knopf im Besatzungsreiter jedes eigenen Fahrzeugs, `CrewedVehicle.crew_with_technicians`, `TribeCommands.order_crew_technicians`): freie Techniker des Stammes im Umkreis von `Balance.VEHICLE_TECH_SWAP_RADIUS` (15 m; stehend oder laufend, keiner anderen Besatzung zugeteilt, nicht im Nahkampf), nächste zuerst, tauschen mit den Nicht-Technikern der Besatzung den Platz und füllen danach freie Plätze bis zur Höchstbesatzung auf. Reichen die Techniker nicht, gehen zuerst Braves, dann Krieger, Prediger, Feuerkrieger (`TECH_SWAP_ORDER`); die Schamanin wird nie ausgetauscht. Ein Ersetzter läuft dorthin, wo sein Techniker stand; vom Luftschiff wird er unter dem Schiff abgesetzt (`drop_member`). **Nicht im Kampf** (`is_in_combat`): eigenes Angriffsziel oder Gebäudeziel, Luftschiff mit befohlenem Ziel, ein Besatzungsmitglied kämpft zu Fuß, steht im Nahkampf oder feuert/predigt vom Deck — der Knopf ist dann grau. |
| **Krieger** | Nahkampf-Einheit. Ausbildung in der **Kaserne** (Krieger-Trainingslager). Nahkampf-Multiplikator **2,5 x Brave** (2026-09-07, vorher 3,0), dafuer haeufiger der harte Tritt: **65 % Schlag / 35 % Tritt**, er **schubst nicht mehr**. |
| **Hirschkrieger** | Schnelle, schwere Nahkampf-Einheit des Naturzweigs, halb Hirsch, halb Affe (Nutzervorgabe 2026-12-29). Aus **2 Braves** im **Naturhain** (§5). 200 LP, 6 m/s, Nahkampf **4 x Brave**, 65 % Schlag / 35 % Tritt, bekehrungsresistent. Einzelheiten unten „Hirschkrieger“. |
| **Feuerkrieger** | Fernkampf-Einheit (ein Feuerball alle **1,4 s** am Boden, im Wachturm und an Deck). Ausbildung im **Feuertempel** (Feuerkrieger-Trainingslager). **Zielwahl: Reichweite schlägt Priorität** (2026-09-06, `Firewarrior._retarget_by_reach`/`_scan_for_enemy`): ein Priester **innerhalb** der Feuerreichweite (9 m, seit 2026-09-06; vorher 8) geht immer vor; steht das Ziel außer Reichweite, wird geschossen, wer schon in Reichweite steht, statt zu verfolgen; erst wenn niemand schießbar ist, wird ein Priester bis zum Aggro-Radius (13 m) gejagt. Vorher zog ein Priester irgendwo im Aggro-Radius die Feuerkrieger an den Gegnern vor ihrer Nase vorbei. Der Feuerball macht **Flächenschaden** (**30 %** des Hauptschadens im Umkreis von **1,3 m**, **nur Feinde**, kein Rückstoß auf Umstehende) — ohne ihn teilten Feuerkrieger viel Schaden aus und töteten fast nichts. Der Radius ist an der Einheitengeometrie ausgerichtet: 1,3 m fasst **ein 6er-Pack** (max. 1,10 m breit) bzw. eine Nahkampfgruppe (0,9-m-Ring) und lässt die Nachbargruppe (2,2 m) draußen. Gemessen **flach in XZ**, der Bereich ist also ein senkrechter Zylinder. **Die Wirkung skaliert mit der Dichte:** im 200er-Klumpen nimmt fast jeder Ball ~3 Umstehende mit, bei 20 gegen 20 meist keinen — Feuerkrieger sind damit bewusst eine **Masseneinheit**. **Der Ball gleitet ueber den Boden** (2026-09-07, `Fireball._follow_ground_or_block`): der Boden ist eine **Untergrenze**, keine Wand — der Ball wird auf 0,8 m ueber Grund angehoben und nimmt Kuppen, Rampenkanten und Heightmap-Wellen mit, wie die Flamme der Feuerramme. Vorher flog er auf einer geraden 3D-Linie mit knapp einem Meter Bodenfreiheit und **verpuffte still** an jeder Erhebung dazwischen. Nach **unten** wird er nie gedrueckt: Schuesse vom Wachturm/Luftschiffdeck und die Jagd auf Luftziele behalten ihre Hoehe. Eine echte **Steilwand blockt weiter** — Grenze ist `TerrainData.MAX_SLOPE` (1,5 m je Meter), also genau die Begehbarkeitsgrenze: *der Ball kommt ueber alles, was eine Einheit hochlaufen koennte.* Im **Nahkampf** schubst (40 %) und tritt (60 %) er nur noch — den Faustschlag hat er nicht mehr. |
| **Prediger** | **Konvertiert bis zu 10 Gegner gleichzeitig** pro Prediger, auch im Wachturm und an Deck. Der Vorlauf bei resistenten Zielen belegt bereits einen Platz. Ausbildung im **Tempel**. **Zielwahl am Boden** (2026-12-29, `Preacher._try_engage_unit`). Bei automatischer Zielwahl haben bekehrbare Gegner Vorrang vor näheren immunen Gegnern. Ohne bekehrbares Ziel greift der Prediger an. Ein gegnerischer Prediger in der Nähe allein beendet keine Predigt mehr. Der erste direkte Nahkampftreffer zwingt den Prediger zur Gegenwehr (`Preacher._take_melee_hit`). Die Zuhörer stehen auf, auch der Vorlauf gegen resistente Ziele verfällt. Ein erneuter Angriffsbefehl kann im Nahkampf keine Predigt starten. Fernkampfschaden allein unterbricht die Predigt nicht, Umwerfen und Wegschleudern schon. Im Nahkampf **schubst** er (60 %) statt zu verletzen und **tritt gar nicht** (2026-09-07); 40 % bleiben der Faustschlag. Am Boden teilen Prediger neue Ziele möglichst gleichmäßig auf. Bei einem resistenten Gegner bleiben während des Vorlaufs höchstens drei Prediger, davon bekehrt einer. Die beiden anderen bevorzugen freie Ziele und ziehen spätestens weiter, sobald der Gegner sitzt. **Einheiten in Bekehrung sind kein gültiges Ziel** für Nah-/Fernkampf (Katapult ausgenommen). Eine **kämpfende feindliche Schamanin** im Umkreis von 6 m **unterbricht die Predigt** — laufende Bekehrungen brechen ab, neue beginnen nicht, und das gilt für alle Prediger in ihrem Radius. Bloßes Herumstehen stört nicht. **Gegnerische Prediger singen hörbar anders** als die eigenen (`preach_enemy` statt `preach`, Perspektive Spieler) — eine fremde Predigt soll man erkennen. **Luftschiffinsassen sind kein Bekehrungsziel** (am Deck unerreichbar) und werden gar nicht erst gewählt — weder vom Prediger am Boden noch von einem im Wachturm oder auf einem Deck, und ein Rechtsklick darauf wird abgewiesen. **Im Angriffsmove bekehrt der Prediger, was er trifft, und marschiert danach weiter** zum Zielpunkt wie jede andere Einheit (`Preacher._resume_route_or_idle`, 2026-09-06 — vorher endete jede Predigt in IDLE und die Route war vergessen); die KI schont Prediger mitten in der Bekehrung bei ihrem Wellen-Refresh (`_marching_only` überspringt `State.CAST`). |
| **Belagerungswaffe (Katapult)** | Fernkampf-Fahrzeug mit Crew, gebaut in der **Werkstatt** (Phase 7f). **Zielsuche wie bei den Fußtruppen** (2026-09-08): Katapult, Feuerramme und Luftschiff scannen über `UnitManager.get_enemy_candidates` — dort verbrauchen eigene Einheiten und Leichen keine Kandidatenplätze. Vorher fraß die eigene Welle das Budget der gekappten Abfrage auf, und ein Fahrzeug im Angriffsmove fuhr mitten durch erreichbare Feinde hindurch. Feindliche **Fahrzeuge** kommen aus einem zweiten Durchgang (`get_enemy_vehicles_in_radius`), weil sie nicht anvisierbar sind und der Zellenvorfilter sie sonst wegmaskiert. |
| **Golem** | **Beschworene Riesin** (Zauber 13, 2026-09-06), neben den Fahrzeugen die einzige Einheit mit **3D-Modell**: seit 2026-11-15 eine **schlanke Figur, mit der Statur einer wachturmhohen Figur (`GOLEM_BUILD_HEIGHT` 5,25 m: Körperbox 1,55 m breit × 1,22 m tief), aber 10 % niedriger (`GOLEM_HEIGHT` 4,73 m — sie wirkte zu schlank)** (vorher ein 4 m hoher, 4 × 3 m breiter Klotz), `models/units/golem.glb` optional mit Skelettanimation (`idle`/`walk`/`slam`/`kick`/`kick_l`/`swat`/`swipe`/`drum`/`death`, dazu für die gebückte Haltung `crouch_idle`/`crouch_down`/`crouch_up`/`slam_low`/`drum_low` fürs Wachsen `grow`, für den Sprungangriff `stomp` und seit 2026-11-17 fürs Sitzen `sit_down`/`sit_idle`/`sit_up` — dritte Haltung `Golem.STANCE_SIT`, nur über die gebückte erreichbar, **noch ohne Auslöser** (`Golem.sit_down()` ruft bisher niemand; jeder Befehl und jedes Ziel holen sie wieder hoch); in der gebückten Haltung stehen die Knie seitdem außen neben dem Oberkörper; `idle` ist seit 2026-11-15 das auf 20,5 s gekürzte **Idle 1** der Figur: Gewicht wandert von Bein zu Bein, das entlastete hebt die Ferse, der Kopf legt sich zur Seite, die Hände spreizen sich ab), sonst prozeduraler Platzhalter gleicher Größe. Das Modell ist auf 4 m gebaut. **Seit 2026-12-06 nicht mehr gestaucht** (Nutzervorgabe: „im spiel die 10% skalierung wieder rausgenommen … breite und tiefe wieder normal gesetzt, auch im spiel für den golem“; zusammen mit dem überarbeiteten Modell „Golem fein“, 21.460 Dreiecke, eigene Ledertextur `golem_leder_narbung.png`): das Spiel skaliert den Golem gleichmäßig mit `GOLEM_HEIGHT` (`Golem.model_scale()` = `MODEL_SCALE_Y` in allen Achsen) — Höhe unverändert 4,73 m, Breite und Tiefe des Modells 10 % schmaler als bis dahin. **Farben je Punkt (Bugfix 2026-12-06):** Godots glTF-Import lässt `vertex_color_use_as_albedo` an der Hautschicht „Schulter“ (Schultern und Oberkörper, keine Textur, Hautfarbe je Punkt) aus — sie war im Spiel weiß, im Betrachter hautfarben; `Golem.use_vertex_colors` (in `_create_model`, für alle drei Golems) schaltet die Punktfarben für jede Fläche ein, die welche hat (glTF verrechnet `COLOR_0` immer mit der Grundfarbe), eine Materialkopie für alle Golems; `tests/diag_golem_model.gd` macht es ebenso. Körperbox, Auswahl, Schatten, Trampelradius und die ab 30 m am Körper bemessenen Flächen und Reichweiten rechnen weiter mit der Breite der alten Statur (`Golem.body_width_scale()` = `MODEL_SCALE`), an den Werten ändert sich nichts; was am Modell liegt (Sitzfläche, Hände und Füße im Sitzen, Krebsgang, Schrittweite), folgt dem Modell und liegt 10 % näher am Körper . **Grundfläche (Nutzervorgabe 2026-12-06, „der trefferkreis sollte nicht zu groß bleiben, wenn ihre statur sich geändert hat“; „ja, beide 0,95“):** in der Draufsicht ist das neue Modell bei 31,3 m nur ~5 % schmaler als die alte gestauchte Statur (Fläche stehend 37,7 → 33,7 m², sitzend 87,5 → 78,2 m²; Radius gleicher Fläche −5 / −5,5 %; Rumpfbreite −5 / −9 %), weil es voller gebaut ist. Mit `Balance.GOLEM_FINE_BODY_SCALE` 0,95 (`Golem.body_footprint_scale()`; Dämonen- und Genesisgolem 1) schrumpfen der **Zielkreis** (`Golem.target_radius()`, stehend und sitzend — damit auch der Einebnungskreis und der Nahkampfring: sitzend bei 31,3 m 4,16 statt 4,38 m, 18 statt 19 Nahkämpfer) und die **Größe der Sitzflächen** (`Golem.sit_body_ratio()`). Anlass: die Lagen der Sitzzonen waren 10 % näher gerückt, die Flächen nicht — sie traf sitzend weit mehr (`diag_golem_sit_waves.gd`, 8 Seeds: +13 % Kills ohne Wachstum, +52 % mit); mit 0,95 für beides etwa wie vor dem Modellwechsel (Überlebenszeit 159 statt 174 s ohne, 163 statt 165 s mit Wachstum). Die stehenden Flächen ab 30 m (`body_anchor_ratio`) bleiben. **Einzelne Sitzflächen der Golemin** (Nutzervorgabe 2026-12-06, nach der Draufsicht bei 31,3 m, `Balance.GOLEM_FINE_SIT_AREA`, `Golem.sit_area_factor()` in `GolemSitCombat.area_of`; Dämonen- und Genesisgolem 1): **Handstampfer hinten** (`sit_clap`) 10 % kleiner (Radius bei 31,3 m 5,72 → 5,14 m), **Arm-Wischer** (`sit_wipe`) 10 % weniger Reichweite (14,86 → 13,38 m), **Handschlag seitlich** neben Hüfte und Knie (`sit_hand_slam`) 10 % größer (3,29 → 3,62 m). **Trittzonen gegen das neue Modell geprüft** (gleicher Tag, `tests/diag_golem_zone_map.gd`, Bein aus dem Skelett über den ganzen Clip; Ansicht `tools/golem_zonen/zonen_31m.html`): stehend reicht die Schneise wie die Schuhspitze beim Treffer bis 18,7 m vor und wie das ausholende Bein bis 12,4 m zurück, der Fuß liegt beim Treffer innerhalb der 4,1 m breiten Bahn; sitzend liegt das gestreckte Bein in der 2,65 m breiten Bahn (nur der Oberschenkel am Becken 0,25 m außerhalb), die Bahn endet wie gewollt 1,1 m hinter der Schuhspitze (0,14 Modellmeter, Spieltest 2026-11-18) — keine Änderung. **Eigene Maße des Golem-Modells** (Nutzervorgabe 2026-12-06, „zonen für den golem anpassen auf die jetzige statur“ — die Größe der Flächen bleibt, die Lagen folgen seinem Modell; `Balance.GOLEM_FINE_*`, abgefragt über `Golem.sit_kick_from/sit_kick_to/sit_hand_back/sit_level_back/crab_air_back`, Dämonen- und Genesisgolem überschreiben sie mit den gemeinsamen Maßen ihres alten Modells): Bein-Schneise im Sitzen vom Hüftgelenk bis knapp hinter die gestreckte Schuhspitze (1,13 / 1,40 statt 1,25 / 1,1724; bei 31,3 m 8,9 m hinter bis 11,0 m vor den Füßen — vorher endete sie 0,7 m vor der Spitze), Hände im Sitzen 2,2 statt 2,1 hinter den Füßen, Einebnen hinten bis 2,45 statt 2,35, Kopfstoß-Zone im Krebsstand 2,4 statt 2,2 hinter der Sitzmitte (sie beginnt wieder an der Spitze des Kopf-Schuhs). **Neue Sitzhaltung und Genesisgolem (2026-12-07, Nutzer: „füge beide files ins spiel ein“):** Golem und Genesisgolem kommen neu aus der Werkstatt; im Sitz kippt das Becken mit, die Füße stehen weiter vor (Werkstatt: „die beinhaltung finde ich grundsätzlich beim genesisgolem etwas besser“). Der Körper liegt dadurch 0,27–0,29 weiter hinter den Füßen; neu gemessen: Bein-Schneise 1,42 hinter / 1,11 vor den Füßen (bei 31,3 m 11,1 m hinter bis 8,7 m vor ihnen), Hände 2,5, Einebnen hinten bis 2,72, Kopfstoß-Zone 2,67 hinter der Sitzmitte. Der **Genesisgolem** hat seitdem das überarbeitete Modell, ist wie der Golem gleichmäßig skaliert (`Golem.model_scale`) und nimmt dieselben Maße `GOLEM_FINE_*` (sein Modell misst 1–2 cm anders); Zielkreis und Sitzflächen bleiben bei ihm wie vorher (Faktor 1 — ob auch 0,95: offen). Schrittweg `walk` 2,681 m, `crab_walk` 1,038 m je Durchlauf. Im Krebsgang trampelt sie seitdem bis dorthin, wo ihre Glieder reichen (die Hände liegen knapp außerhalb des Körperkreises `GOLEM_CRAB_BODY_RADIUS`, der Kollision und Treffer bestimmt). Der Dämonengolem behält die gestauchte Statur (Breite/Tiefe mit `GOLEM_BUILD_HEIGHT`, Höhe mit `GOLEM_HEIGHT`; bis 2026-12-06 galt das für alle drei, bis 2026-12-07 auch für den Genesisgolem), bis sein Modell überarbeitet ist. **Stammesfarbe trägt eine Raute auf der Brust** (Netz `Flag`; seit 2026-11-17 trägt die Figur einen weißen Gymnastikanzug, vorher Schuluniform mit Krawattenschleife); die Schuhe bleiben weiß, mit grau abgesetzten Kreuzbändern. Beim Beschwören **steigt sie in 0,9 s aus dem Boden** (nur Optik). **800 LP**, 3,5 m/s, lebt **180 s + 6 s je Kill**, dann zerfällt er (400/+3 nach dem ersten Spieltest verdoppelt). **Stufenheilung** (Nutzervorgabe 2026-12-11, `Balance.GOLEM_STAGE_HEAL`): jeder Stufenaufstieg heilt **100 LP sofort** (Stufen 1–7 und die Wachstumsstufen danach, nicht die Overdrive-Schritte; auf die Kill-Heilung obendrauf). Jeder Kill **heilt ihn zusätzlich um 15 LP** (`Balance.GOLEM_HP_PER_KILL`, seit 2026-11-18, vorher 10) und **hebt seine Lebensobergrenze um 5** (`GOLEM_MAX_HP_PER_KILL`, 2026-11-15) — **höchstens bis 1000** (`GOLEM_MAX_HP_CAP`, nach 40 Kills). **Auch ein vom Golem zerstörtes Gebäude zählt als ein Kill.** Die Obergrenze **gilt**: Kill-Heilung und Dauerheilung enden an ihr — sie wächst nur über Kills (sonst heilte er sich passiv unendlich hoch). **Stufen (Nutzervorgabe 2026-11-15):** er beginnt auf **Stufe 0** und steigt nach **5, 6, 7, 7, 8 und 9 Kills** je eine Stufe auf (`Balance.GOLEM_LEVEL_KILLS`, 2026-11-15 — vorher 6 je Stufe; aufsummiert 5, 11, 18, 25, 33, 42), bis **Stufe 6** (`Golem.level`, `level_for_kills`); **Stufe 7** braucht 20 weitere (62, s. u.; bis 2026-11-17 45); Kills durch Angriffe und durch Trampeln zählen. **Je Stufe:** +20 s Lebenszeit (einmalig), **+3 LP/s Dauerheilung** auf die **Grundheilung von 6 LP/s**, die jeder Golem schon auf Stufe 0 hat (`GOLEM_BASE_REGEN`, Nutzervorgabe 2026-11-18, alle drei Golems; Stufe 1: 9/s, Stufe 6: 24/s — auch im Kampf, bis zur Lebensobergrenze; die Erholung gewöhnlicher Einheiten, 5 LP/s nach 8 s ohne Kampf, gilt für Golems seitdem nicht mehr, `Golem._tick_regen`), **+5 Schaden** auf Handschlag und Tritt, und der **Körper wird 20 % größer als auf der Stufe davor** (aufgezinst, Nutzervorgabe: 1,2 hoch Stufe — Stufe 6 ist das 2,99-Fache, 14,1 m; das Modell wächst sichtbar). **Beim Wachsen streckt er sich** (`_tick_stretch`, 2026-11-16): bei jedem Stufenaufstieg und jedem Wachstumsschritt nach Stufe 7 reckt er sich einmal (Clip `grow`; Sounds seit 2026-12-06 zwei: sofort `golem_grow_deep`, tiefer je größer — Tonhöhe 1 bis zur Startgröße, dann logarithmisch bis 0,5 bei 120 m (`Golem.grow_pitch`, `Balance.GOLEM_GROW_PITCH_AT_LOW`/`GOLEM_GROW_PITCH_LOW_HEIGHT`) —, und `Balance.GOLEM_GROW_SFX_DELAY` (0,5 s) später `golem_grow` in normaler Tonhöhe, beide dürfen sich überlappen, je eigene Dateien ohne Rückfall) — **1 s bei Startgröße, mit der Größe leicht exponentiell länger bis 4 s bei 120 m** (`grow_time()`, `GOLEM_GROW_TIME`, `GOLEM_GROW_TIME_MAX`, Nutzervorgabe 2026-11-18: 30 m 1,36 s, 80 m 2,47 s, 100 m 3,14 s; für alle Golems gleich, im Stehen und im Sitzen), in denen er weder angreift noch läuft. Eine laufende Angriffsanimation wird vorher zu Ende gespielt, und solange das Strecken aussteht, beginnt er keinen neuen Angriff; danach **steht** er (aus der gebückten Haltung richtet er sich dabei auf) und darf sofort weitermachen, auch sich sofort wieder bücken. **Ab 30 m wachsen Wirkflächen und Reichweiten genau mit dem Körper** (Nutzervorgabe 2026-11-18, alle drei Golems, `Golem.body_scaled`, `GOLEM_BODY_*`: die Anteile des normalen Golems bei 31,3 m an der Körperbreite — 80 m: Reichweite 40 statt 34,5 m, Handschlag-Radius 18 statt 12 m, Schneise 10,5 statt 5,2 m breit; der Dämonengolem ist 25 % breiter, seine Flächen auch). Darunter gilt: **Die Wirkflächen wachsen langsamer als der Körper: 10 % je Stufe** (`reach_factor()`, 1,1 hoch Stufe, skaliert den Radius des Handschlags und die Breite der Schneise — Stufe 6: 1,77-fach, also Kreis 4,6 m, Schneise 3,2 m breit). **Die Reichweite wächst dagegen mit den Gliedern** (`limb_factor()` = Größenfaktor hoch 0,83, 2026-11-16 — vorher wuchs auch sie nur 10 % je Stufe und der große Golem musste fast auf sein Ziel treten): der Exponent ist so gewählt, dass bei 100 m **60 %** des rein körperproportionalen Werts herauskommen (`GOLEM_LIMB_SHARE_AT_MAX`; der Anker `GOLEM_LIMB_ANCHOR_HEIGHT` bleibt bei 100 m, obwohl der Golem seit 2026-11-17 bei 80 m endet — so bleiben Stufe 1–6 unverändert). Der **Zuwachs** daraus fällt über alle Stufen noch einmal **10 % stärker** aus (`GOLEM_LIMB_GROWTH_BONUS`, 2026-11-16: Gliederfaktor = 1 + (Größe^0,83 − 1) × 1,1). Am Gliederfaktor hängen die **Reichweite** (Stufe 6: 7,9 m, Stufe 7: 9,25 m, 80 m: 34,5 m), die **Länge der Tritt-Schneise** (gedämpft: `kick_limb_factor()`, beim Anker 100 m 90 % des Gliederfaktors, `GOLEM_KICK_LENGTH_SHARE_AT_MAX`, 2026-11-16 — Stufe 6: 10,5 m vor und 7,3 m zurück, Stufe 7: 12,2 / 8,5 m, 80 m: 44,1 / 30,8 m) und der **Abstand des Handschlag-Aufschlagpunkts** (Stufe 6: 3,2 m vor ihr), das **Tempo mit der Wurzel der Größe** (3,5 → 6,05 m/s auf Stufe 6 — die Schritte werden länger, die Schrittfolge etwas ruhiger). **Jede Angriffsanimation füllt genau ihre Abklingzeit** (`attack_speed()` = Cliplänge / Abklingzeit, Nutzervorgabe 2026-11-19 — vorher Abspieltempo 1/Wurzel der Größe, höchstens bis zur Abklingzeit): kein Herumstehen im Kampf, und der Aufschlag — mit ihm der Schaden — fällt beim selben Anteil der Abklingzeit wie im Clip (`ATTACK_CLIP`, Modelldaten; frischer Golem: Handschlag 0,49 s, Tritt und Luftschlag 0,75 s, Trommeln 0,37 s, Sprung 0,6 s). Gilt ebenso für die Sitzangriffe (`GolemSitAnim.SIT_CLIP_LENGTH` / `SIT_CLIP_IMPACT`) und den Kopfstoß im Krebsstand. **Die Abklingzeit ist damit der einzige Zeitwert fürs Balancing.** **Der Angriffstakt wächst mit** (`strike_cooldown()`, 2026-11-15 — ersetzt „der Takt bleibt 1,8 s“): linear in der Körperhöhe von 1,8 s bei Startgröße bis **3 s bei 80 m** (`GOLEM_STRIKE_COOLDOWN_MAX`, Nutzervorgabe 2026-11-17 — vorher 4 s bei 100 m, bei 80 m also 3,54 s; Stufe 7: 1,99 s); die Animationen strecken sich mit und füllen ab den mittleren Stufen die ganze Abklingzeit, ohne Idle dazwischen. **Drehrate** (`turn_rate()`, `_slew_heading`): der Körper folgt der Blickrichtung nicht mehr augenblicklich, sondern mit **70 % der Feuerrammen-Drehrate bei 80 m** (1,4 rad/s = 80°/s; 2026-11-16 um 10 % langsamer auf 63,6 %, 2026-11-19 wieder 10 % schneller), **darunter und darüber mit der Wurzel der Größe** (Nutzervorgabe 2026-11-19, `Golem.standing_turn_rate`, unter 4,73 m wie dort: frisch 330°/s, Stufe 7 175°/s, 31,3 m 128°/s, 50 m 101°/s; vorher linear von 8 rad/s = 458°/s bei Startgröße, bei 31,3 m noch 322°/s; einen Drehclip im Stand gibt es nicht); angegriffen wird erst, wenn er bis auf 25° zum Ziel gedreht ist (`is_turned_to_facing`) — **außer mit dem Sprung**, der kein Anvisieren braucht (Nutzervorgabe 2026-11-16, `_stomp_while_turning`), **und dem Tritt, wenn die Schneise eines Beins das Ziel in der echten Körperrichtung schon erreicht** — vorn oder in der hinteren Schneise (Nutzervorgabe 2026-11-19, `_kick_while_turning`): der Tritt jetzt (Schaden je Abklingzeit, ohne Drehung) wird gegen den besten Plan nach der Drehung gerechnet; ist er mindestens so gut, tritt sie sofort mit diesem Bein zu und hält die Blickrichtung, bis er landet (`_kick_holds_heading`), sonst dreht sie sich wie bisher; nur im Stand: die Wahl rechnet jedem gerichteten Angriff die noch nötige Drehzeit (`turn_time_needed()`) wie einen Haltungswechsel an (verteilt auf 3 Angriffe), dem Sprung nicht — seinen Folgeangriffen nur den Teil der Drehung, der über den Sprung hinausgeht; ist der Sprung so der beste Plan, springt sie, während sie sich noch dreht, Angriffe landen in der echten Körperrichtung (`heading()`), und solange er sich dreht, läuft er langsamer (mindestens 20 % seines Tempos). **Ab Stufe 1** ignoriert er die **Kollision mit Einheiten** (`UnitManager.FLAG_NO_COLLISION`: er nimmt an der Abstandsregelung nicht mehr teil und schiebt niemanden weg; **Golems untereinander halten dagegen immer Abstand** — `_tick_golem_separation`, 2026-11-16: zwei Golems, egal welcher Stufe und welchen Stamms, können nicht ineinander stehen, sie halten 90 % der Summe ihrer Körperradien Abstand (`GOLEM_BODY_GAP` 0,9, seit 2026-11-18; vorher 100 %; reicht der kleinere höchstens bis zu den Knien des größeren — 28 % seiner Höhe —, zählt von diesem nur der Beinbereich, 60 % seines Körperradius: `Golem.golem_pair_need`, `GOLEM_KNEE_HEIGHT_SHARE`, `GOLEM_LEG_RADIUS_SHARE`, Schätzwerte) und schieben sich sonst auseinander, der kleinere weicht stärker aus; **Bewegungsfreiheit** (Nutzervorgabe 2026-11-17): ist der Zielort eines Marschs von anderen Golems belegt, gilt sie als angekommen, sobald sie bis auf 2 eigene Körperradien an die Berührungsstelle heran ist (`blocked_goal_reached`, `GOLEM_BLOCKED_ARRIVE_BODIES`) — sie schiebt die Golems dort nicht weg; und ein **untätiger, stehender Golem tritt einem laufenden Golem oder Bodenfahrzeug quer zu dessen Laufrichtung aus dem Weg** (`_tick_golem_yield`, ab 3 Körperradien des Läufers Vorlauf, mit 60 % seines Tempos), außer der Läufer will genau an seine Stelle; Fahrzeuge am Zielort zählen dabei wie Golems — dieselben Regeln gelten auch für Fahrzeuge, s. „Bewegungsfreiheit großer Körper“ unter der Einheitentabelle) und **trampelt**: jeder Feind unter seinem Körper (Radius 0,78 m × Größe) nimmt **Trampelschaden nach Größe** (`trample_damage()`, 2026-11-15: Körperhöhe in Metern / (80/30) — seit 2026-11-23 30 bei 80 m, davor / 3,2 = 25, vorher / 5 —, gerundet, mindestens 1 — Stufe 1: 2, Stufe 6: 5, Stufe 7: 6, 31,3 m: 12, bei 80 m: 30; kein Stufenbonus; **ein Golem, der mindestens ein Viertel so groß ist wie der Trampelnde, nimmt davon keinen Schaden** (`tramples_off`, `GOLEM_TRAMPLE_IMMUNE_SHARE`, Nutzervorgabe 2026-11-23); **alle drei Golems trampeln ab ihrer ersten Stufe**, Gebäude und Fahrzeuge trampeln nur die Riesen (`tramples_structures`: Golem ab Stufe 7, Dämon ab 30 m, Genesis ab 30 m, also Stufe 8)), solange er **läuft** (schneller als 0,5 m/s) — im Stehen nie, eigene Einheiten nie, dasselbe Opfer höchstens einmal je Sekunde. **Die Endboni gibt es ab Stufe 6 (`GOLEM_FINAL_BONUS_LEVEL`): die Lebenszeit läuft nicht mehr ab, und er jagt Luftschiffe:** steht ein bemanntes feindliches Luftschiff in seiner Reichweite (flach gemessen, dieselbe wie am Boden — auf Stufe 6 also 5,3 m), holt er mit einem eigenen Schlag nach oben aus (`Golem.ATTACK_SWAT`, Clip `swat`, Aufschlag nach 0,5 s; im selben 1,8-s-Takt, auch im Gehen und Stehen, und vor den Feinden am Boden). Jeder Treffer ist **ein Hüllentreffer wie beim Katapult** (`Airship.register_hull_hit`) — **zwei zerstören das Schiff**. Eigene und neutrale (unbemannte) Schiffe schlägt er nie. **Die Animation richtet sich nach der Höhe des Schiffs am Körper** (`_clip_for`, 2026-11-15 — Luftschiffe fliegen auf 10 m, ein Schlag nach oben passt beim 14-m-Golem nicht mehr): über 80 % der Körperhöhe der Schlag nach oben (`swat`), zwischen 40 und 80 % ein waagerechter Schwinger (`swipe`), darunter ein Tritt; Wirkung, Reichweite und Ausholzeit sind dieselben. **Befohlener Luftschiffangriff** (Nutzermeldung 2026-11-19, `Golem.order_attack_airship`): ein Rechtsklick auf ein feindliches Luftschiff oder einen seiner Deck-Passagiere schickt Golems gegen das Schiff selbst (`TribeCommands.order_attack`; vorher bekamen sie wie Fernkämpfer einen Passagier als Ziel, den der Krebsgang für eine Einheit am Boden hielt). Stehend (sobald sie Luftschiffe schlagen kann) läuft sie ohne Radiusgrenze und ohne sich unterwegs zu wehren darunter und schlägt es (`_ordered_ship`, geht im Luftschlag vor); sitzend mit „Stationär“ aus wird es ihr befohlenes Krebsgang-Ziel (aufstehen, rückwärts heranrobben, Kopfstoß; kein Hinsetzen für andere Feinde, kein Aufgeben). Jeder andere Befehl beendet ihn. **Er verfolgt Luftschiffe** (`_tick_air_chase`): steht er untätig, läuft er einem bemannten feindlichen Schiff im Umkreis von 25 m (`GOLEM_AIR_CHASE_RADIUS`) im Angriffsmove nach und zielt alle 0,7 s neu — aber nur, wenn er eine Stelle in Schlagweite des Schiffs **zu Fuß erreichen** kann (`_chase_point`: begehbar und dieselbe Insel; ein Schiff über offenem Wasser lässt er ziehen). Jeder Befehl von außen beendet die Verfolgung. **Kein Vorrang für Luftschiffe (Nutzervorgabe 2026-12-10;** vorher schlug sie ein Schiff in Reichweite immer zuerst und lief ihm nach, auch mitten in einer Menge, und wurde dabei gegrillt): in der Abwägung zählt ein Schiff als **7 Einheiten** (`GOLEM_AIRSHIP_UNIT_COUNT`, sechs an Bord und das Schiff). Sie schlägt es nur, wenn ihr bester Bodenangriff von hier weniger träfe (`Golem.airship_beats_ground` / `best_ground_count`: jede Einheit mit ihrem `foe_weight` — wer sie angreift, zählt doppelt, die Schamanin gewinnt immer —, ein Gebäude `GOLEM_BUILDING_VALUE_SHARE`, ein Fahrzeug 1, nach der Zielgrenze; Gleichstand geht an den Boden). Das gilt im Nahkampf (`_attack_or_switch`, auch das Hindrehen `_aim_at_airship`) und außerhalb (`_tick_air_strike`, sonst neuer Blick nach 0,7 s). Nachlaufen nur, wenn weniger als 7 Gegner (gleich gezählt) in ihrem Aggroradius stehen (`ground_foes_in_aggro`); sonst bricht sie eine laufende Verfolgung ab. Ein befohlenes Schiff (`_ordered_ship`) geht weiter vor; im Sitzen gingen Einheiten in Reichweite schon vorher vor. **Stufe 7, der Gigant** (62 Kills; Nutzervorgabe 2026-11-17 — vorher 87 Kills, +50 % Körper, +25 % Flächen, kein Schaden): eine Stufe wie die anderen — der Körper wächst um **20 %** (3,58-fach, 16,9 m), Reichweite und Wirkflächen um **10 %** (1,95-fach: Kreis 5,1 m, Schneise 3,5 m breit; Reichweite 9,25 m, Schneise 12,2 m vor und 8,5 m zurück, Aufschlagpunkt 3,7 m vor ihr), die Dauerheilung auf 21/s, **+5 Schaden** (+35; Trommeln +8 wie jede Stufe), das Tempo folgt der Größe (6,6 m/s), die Lebensobergrenze ist flat 1000. Das Riesenpaket (Einebnen, Gebäude und Fahrzeuge niedertrampeln, gerade Wege) bleibt. **Wo sie steht, wird der Boden eben — seit 2026-11-18 bei allen Golems erst ab 30 m Körperhöhe** (`Golem.flattens()`, `GOLEM_FLATTEN_MIN_HEIGHT`; Golem ab 31,3 m statt Stufe 7, Dämon ab 32 m, Genesis ab 33 m statt Stufe 4) (`_tick_flatten`, `Golem.flatten_plan`): alle 0,6 s senkt sich alles in seinem **Zielradius** (seit 2026-11-16, Nutzervorgabe — vorher die ganze Körperbox) **allmählich** (höchstens 0,1 m je Sekunde, `GOLEM_FLATTEN_RATE` — schlagartig war es zu stark; **nie unter die Wasserlinie**: kein Punkt sinkt tiefer als 0,15 m über `SEA_LEVEL`, und Meeresboden wird gar nicht angefasst, weder gesenkt noch gehoben; **Ecken direkt am Wasser** — ein Nachbar auf Wasserhöhe — **bleiben ganz stehen**, `_next_to_water`, Bugfix 2026-11-16: sonst wanderte die Uferlinie unter ihn und er ertrank) auf die **tiefste NATÜRLICHE Stelle** dort (`_flatten_natural` merkt sich die Höhen vor seinem Eingriff — sonst zählte seine eigene Mulde als tiefste Stelle, wanderte mit und er schnitt den ganzen Weg auf das Uferniveau herunter, Bugmeldung 2026-11-15); ringsum bleibt eine begehbare Böschung (höchstens 1 m Anstieg je Meter), es wird nur gesenkt, nie gehoben. **Grenzen (Nutzervorgabe 2026-12-06):** um **jedes Gebäude — eigene wie gegnerische**, sonst wären gegnerische viel zu leicht zu zerstören — bleibt eine **Schutzzone** mit **doppelter Breite und Tiefe** der Grundfläche stehen, mittig (`Golem.level_guard_rect`, `Balance.GOLEM_LEVEL_GUARD_SCALE` 2; Hütte 4×4 → 8×8, Tempel 6×6 → 12×12, mindestens 1 Zelle Rand) — im Stehen wie im Sitzen (`_sit_blocked_cells`; im Stehen gab es vorher gar keinen Schutz, im Sitzen nur Grundfläche + 1 Zelle); ihre Ecken zählen weder für die tiefste Stelle noch werden sie gesenkt. Und eingeebnet wird nur Gelände, das **höchstens 4 m über dem Einebnungspunkt** liegt (`GOLEM_LEVEL_MAX_SPAN`; im Stehen die tiefste natürliche Stelle, im Sitzen die Fußhöhe) — höhere Klippen bleiben stehen (`flatten_plan`/`sit_level_plan`, Parameter `blocked`, `max_span`). **Nur zusammenhängend (Nutzervorgabe 2026-12-10):** gesenkt wird nur Gelände, das vom Bezugspunkt aus — der nächste freie Punkt im eingeebneten Bereich, unter ihren Füßen bzw. unter ihm — über Punkte erreichbar ist, die die Einebnung selbst anfassen darf (Kante an Kante, nicht diagonal). Schutzzonen, zu hohe Klippen, Ufer und Meeresboden sind Sperren; was dahinter liegt und nur über sie erreichbar wäre, bleibt unverändert, damit hinter einem Gebäude keine gesenkte Insel mit Lücke entsteht. Führt ein Weg um die Sperre herum, wird dahinter wie bisher gesenkt (`Golem._reachable_plan`). **Auch die Einebnungshöhe im Stehen** (tiefste natürliche Stelle) und die Prüfung, ob noch etwas uneben ist, zählen seitdem nur Stellen unter ihm, die mit seinem Standpunkt zusammenhängen (`Golem._flatten_reached`, Nutzervorgabe 2026-12-10): eine tiefe Stelle hinter einer Schutzzone oder Klippe zieht die Höhe nicht mehr herunter. Weil die Klippengrenze von der Höhe abhängt, wird sie in höchstens vier Runden bestimmt. Wasser und Ufer sperren dabei nicht: grenzt sein Gelände ans Meer, ebnet er wie bisher bis knapp über die Wasserlinie ein (gesenkt wird trotzdem nur zusammenhängendes Land). Das ist ein normaler `TerrainMorph` — Gebäude auf einer neuen Kante bersten, Überflutete ertrinken. **Der Gigant trampelt auch Gebäude nieder** (2026-11-15): jedes feindliche Gebäude unter seinem Körper nimmt **jede Sekunde die Hälfte des Trampelschadens** in Lebenspunkten (`GOLEM_TRAMPLE_BUILDING_INTERVAL` 1 s, `GOLEM_BUILDING_DAMAGE_SHARE`, Nutzervorgabe 2026-11-18 — vorher eine ganze Stufe alle 4 s; 80 m: 12 LP/s; Fahrzeuge weiter alle 2 s ein Schadensschritt, `GOLEM_TRAMPLE_VEHICLE_INTERVAL`), solange er läuft; ein so zerstörtes Gebäude zählt als Kill. **Und er läuft gerade** (`walks_straight()`, `Golem.giant_line_clear`): Gebäude, Bäume und normales Gelände — auch Hänge, die für alle anderen zu steil sind — sind für ihn kein Hindernis mehr; ist die Luftlinie frei, nimmt er sie sofort (ein einziges Wegstück, ohne Wegsuche). Aufgehalten wird er nur noch vom **Meer**, vom **Kartenrand** und von **großen Klippen** (mehr als **15 %** seiner Körperhöhe auf einem Meter Weg, `GOLEM_GIANT_STEP_SHARE` — Nutzervorgabe 2026-12-07, vorher 20 %; Stufe 7 mit 16,9 m: 2,5 m, 80 m: 12 m, Dämonengolem mit 120 m: 18 m). Ist die Luftlinie versperrt, wird normal gesucht und der Weg danach **begradigt** (`_straighten`: nur die Knicke bleiben, die Wasser oder Klippe erzwingen — kein Zickzack am Gitter, kein Umweg ums Haus). Ein Ziel IN einem Gebäude wird auf die nächste freie Zelle gelegt; er läuft hindurch, bleibt aber nicht darin stehen. **Fahrzeuge (2026-11-15):** Tritt, Handschlag und Trampeln des Giganten treffen auch **Bodenfahrzeuge, die nicht unter der eigenen Flagge stehen** (bemannt oder verlassen; eigene nie) — mit den Schadensstufen des Fahrzeugs (`CrewedVehicle.take_crush_hit`): das **Katapult ist sofort zerstört**, die **Feuerramme verliert eines ihrer 3 Leben**; getrampelt wird je Fahrzeug höchstens alle 2 s. Ein zerstörtes Fahrzeug zählt als Kill, die Besatzung kommt lebend frei. Luftschiffe bleiben Sache des Luftschlags. **Luftschlag erst nach dem Ausrichten (Nutzervorgabe 2026-12-06, „ja, erst ausrichten“):** wie jeder gerichtete Angriff holt sie erst aus, wenn ihr Körper bis auf `GOLEM_ATTACK_ALIGN_DEG` (25°) zum Schiff gedreht ist (`Golem._swat` gibt sonst nur die Blickrichtung vor); ist im Nahkampf ein Angriff fällig und ein Luftschiff in Reichweite, dreht sie sich zu ihm statt zum Bodenziel (`Golem._aim_at_airship`; Tritt und Sprung während des Drehens wie bisher). Vorher holte sie sofort aus und traf ein Schiff genau hinter sich nach einer Teildrehung (bei 31,3 m ~120° in 0,93 s). Gehend schlägt sie damit nur noch Schiffe ungefähr in Laufrichtung. **Wachstum nach Stufe 7** (Nutzervorgabe 2026-11-17 — vorher alle 15 Kills +3 % bis 100 m): ein Schritt ohne neue Stufe (`growth_steps`); **seit 2026-11-18 kostet jeder Schritt 8 % mehr Kills als der davor, abgerundet** (`Golem.kills_for_growth_step`, `GOLEM_GROWTH_KILLS_RISE`, ausgehend von den 20 der Stufe 7: 21, 22, 23, 24, 25, 27, 29, 31 … 73; die Golemin sitzt mit 31,3 m nach 264 Kills, 80 m nach 912 Kills — vorher je Schritt 20, 222 bzw. 482): Körper **+8 %** (aufgezinst) — und mit ihm der **Körperradius** (Trampeln, Einebnen; `trample_radius()` = Körperbox × Größe, am Ende 13,1 m) —, die Breite der Schneise mit der Potenz `GOLEM_GROWTH_AREA_EXPONENT` des Körperwachstums (**+1,96 %** je Schritt, dasselbe Verhältnis wie früher 0,75 % je 3 %), Tempo mit `GOLEM_GROWTH_SPEED_EXPONENT` (**+0,65 %**), **Lebensobergrenze +40** (`GOLEM_GROWTH_MAX_HP`, 2026-11-19, vorher 30; Stufe 7 selbst bringt +40 über die 1000, `GOLEM_GIANT_MAX_HP`; bei 80 m +120, `GOLEM_FULL_SIZE_MAX_HP`; am Ende 2000) und **Dauerheilung +3 LP/s** (`GOLEM_GROWTH_REGEN`, 2026-11-19, vorher 1; am Ende 6 + 21 + 63 + 10 = 100 LP/s), **+1,5 Ziele** je Schritt, aufsummiert und abgerundet (seit 2026-11-23; vorher 2, davor 1, davor 1 je 3 Schritte), und der **Radius von Handschlag und Trommeln** (das Trommeln seit 2026-11-16 auf allen Stufen 10 % größer, `ground_radius()`: Stufe 0 2,9 m, Stufe 7 5,6 m, 80 m 13,2 m) **wächst dort 4,2 % je Schritt bis 12 m bei 80 m** (`slam_radius()`, `GOLEM_SLAM_RADIUS_AT_MAX`); der Schaden bleibt. Schluss bei **80 m** Körperhöhe (`GOLEM_MAX_HEIGHT`, nach 21 Schritten = 850 Kills über Stufe 7, 912 insgesamt (seit 2026-11-18; vorher 482); dann Reichweite 34,5 m, Tempo 7,55 m/s) — dort kommen **mehr Schaden je Kategorie** (Handschlag +5, Tritt +10, Trommeln +8, im Stand und im Sitzen; `GOLEM_FULL_SIZE_DAMAGE`, Nutzervorgabe 2026-11-19), **Härtung**, **+120 Lebensobergrenze**, **+10 LP/s** (100/s, `GOLEM_FULL_SIZE_REGEN`, s. Konter) (alles Nutzervorgabe 2026-11-19; das eine Ziel mehr, `GOLEM_FULL_SIZE_TARGETS`, entfiel 2026-11-23). **Tempo aller Golems** (`Golem.speed_for_size`, 2026-11-17): Wurzel der Größe bis zur Größe der Stufe 7, darüber nur die Potenz `GOLEM_GROWTH_SPEED_EXPONENT` — Golem und Genesisgolem gleicher Größe laufen gleich schnell, der Dämonengolem 15 % schneller. **Angriffstabelle** (Nutzervorgabe 2026-11-19): Schaden, Zielanteil, Abklingzeit und Fläche jedes Angriffs stehen für alle drei Golems in `Balance.GOLEM_STAND_ATTACKS` (Stand) und `Balance.GOLEM_SIT_ATTACKS` (Sitz, eigene Angriffe mit eigenen Grundwerten); darauf gelten für **jeden** Sitzangriff ohne Ausnahme die Sitzfaktoren `GOLEM_SIT_MULT_DAMAGE/_COOLDOWN/_AREA/_TARGETS` (1 / 0,8 / 1,0 / 1,3; Ziele seit 2026-11-23 1,3 statt 1,2; Stand 2026-11-19, Fläche vorher 0,9, Ziele neu). Jeder Angriff hat seinen **eigenen Grundschaden** (Stufe 0), unabhängig von allen anderen und ohne Wachstum mit der Größe; jeder Golem gibt seine Boni nach der **Kategorie** des Angriffs dazu (`category`: slam/kick/drum/swat/trample; normaler Golem flach je Stufe `GOLEM_LEVEL_DAMAGE` = 5/5/8/5/0, Dämonen- und Genesisgolem halber Grundwert + Startbonus + Wachstum über `DemonGolem.damage_exact_at`; trample = Vielfaches des Trampelschadens aus der Höhe; Nutzervorgabe 2026-11-19, `Golem.damage_value`), die Abklingzeiten wachsen mit dem Takt (`strike_cooldown`), die Animationen füllen sie, die Flächen nach `grow`. **Sitzangriffe und Kopfstoß haben ihre Grundwerte bei 30 m** (Nutzervorgabe 2026-11-19, gesessen wird erst ab 30 m): für alle drei Golems gleich (aus dem normalen Golem bei 31,3 m zurückgerechnet), Abklingzeit wächst mit dem Takt des Golems (gemessen am Takt des normalen Golems bei 30 m, `Golem.sit_rhythm`), Fläche genau mit der Körperbreite (`sit_body_ratio`), Schaden nur durch Wachstumsstufen, die bei mindestens 30 m beginnen (`sit_damage_growth`: normaler Golem keines, Dämon und Genesis ihr Wachstum je Kategorie); dazu die Sitzfaktoren und Sitz-Modifikatoren je Golem (`GOLEM_SIT_MOD`, `DEMON_GOLEM_SIT_MOD`, `GENESIS_GOLEM_SIT_MOD`; alle 1, außer dem Schaden des Dämonengolems: **0,7 — er macht im Sitzen immer 30 % weniger Schaden**, Nutzervorgabe 2026-11-22). Ziele wie im Stand. Alle Werte aus dem Code druckt `tests/diag_golem_attack_table.gd`. **Zwei Flächenangriffe** (Nutzervorgabe 2026-11-15), ab 3 m Abstand alle **1,8 s** einer von beiden: der **Handschlag** (`slam`) — sie bückt sich und schlägt beide Hände auf den Boden — trifft **rundherum**, einen **Kreis mit 2,6 m Radius** um den Aufschlagpunkt 1,2 m vor ihr (`Golem.in_slam_area`, 21 m² wie der alte Schlag): **25 Schaden**, ein Überlebender wird **je nach Größe** hochgewirbelt bzw. ins Rollen gebracht (vom Golem weg, s. „Rückstoß nach Größe“). Der **Tritt** (`kick`, wie beim Fußball) trifft eine **Schneise 1,8 m breit, 4,25 m nach vorn und — das Bein holt aus — 70 % davon (2,98 m) nach hinten** (`Golem.in_kick_lane`, `GOLEM_KICK_BACK_SHARE`, 13 m²; bis 2026-11-15 nur 5 m nach vorn): **45 Schaden**, und **geworfen wird je nach Größe** — vorn in Trittrichtung, hinten nach hinten weg (9 m/s waagerecht — dreimal der Wurf des Handschlags). **Rückstoß nach Größe** (Nutzervorgabe 2026-11-16, `Golem.knock_chance`, `GOLEM_KNOCK_*`; ersetzt „Tritt wirft jeden, Handschlag 30 % / 30 %“): **unter 8 m Körperhöhe wirft und rollt nichts**; ab genau 8 m steigt jede Chance stufenweise — **Tritt wirft +10 % je 5 m** (8 m 10 %, 13 m 20 % … ab 53 m jeden), **Handschlag wirft +8 % je 10 m** und **rollt +8 % je 10 m** (je höchstens 40 %, ab 48 m), **Trommeln wirft nie und rollt +8 % je 10 m ohne eigene Grenze** (98 m 80 %, ab 128 m jeden — nur der Dämonengolem wird so groß), der Sprung wie bisher gar nicht. Beim Handschlag wird je Opfer einmal gewürfelt (unter der Wurfchance fliegt es, bis Wurf + Roll rollt es); bei 0 % und 100 % wird nicht gewürfelt. Stufe 3 (8,2 m): 10 / 8 / 8 / 8 %, Stufe 7 (16,9 m): 20 / 8 / 8 / 8 %, 80 m: 100 / 40 / 40 / 64 %. Wie weit geworfen und gerollt wird, bleibt fest. **Im Sitzen** (Nutzervorgabe 2026-11-19, `GolemSitCombat._knock`, mit den Chancen des Stands bei derselben Größe): **Bein strecken** und der **Wachstumsschub** (`GROW`) werfen wie der Tritt (vor dem Sitz nach vorn, dahinter nach hinten), **Doppelstampfer** und **Handschlag seitlich** rollen wie das Trommeln (nie werfen), der **Arm-Wischer** wirft oder rollt wie der Handschlag (ein Wurf); jeweils vom Sitz weg. Fuß-Stampfer, Po-Klatscher, Handstampfer hinten, Kopfstoß und Sitzschaden machen nur Schaden. 31,3 m: Bein 50 % Wurf, Doppelstampfer/Handschlag seitlich 24 % Rollen, Wischer 24 % / 24 %; 80 m: 100 %, 64 %, 40 % / 40 %. **Wahl nach Schaden** (`_choose_attack`, `attack_value`, 2026-11-16 — ersetzt die festen Zielzahlen 3 / 5): für Tritt, Handschlag und Trommeln wird gerechnet, was der Angriff **jetzt** treffen würde (dieselbe Fläche und Zielobergrenze wie beim Aufschlag): Summe über die Einheiten von **min(Schaden, deren Leben)** — kein Überschaden — plus `GOLEM_STRUCTURE_VALUE` (30) je Gebäude/Fahrzeug, geteilt durch die Abklingzeit des Angriffs plus ein Drittel des Haltungswechsels, falls er dafür wechseln müsste (`GOLEM_STANCE_PLAN_ATTACKS`). Der höchste Wert je Sekunde gewinnt; Gleichstand: der Angriff der aktuellen Haltung. Schaden je Sekunde und gesundem Ziel (Tritt stehend, Bodenangriffe gebückt; Tritt / Handschlag / Trommeln): Stufe 0: 25,0 / 20,0 / 23,3 — Stufe 1: 27,5 / 23,7 / 27,5 — Stufe 3: 31,9 / 30,6 / 35,1 — Stufe 6: 37,1 / 39,2 / 44,6. Folgen: auf Stufe 0 tritt sie, wenn in der Schneise so viel steht wie im Kreis, und der Bodenangriff lohnt ab **2 gegen 1**; **ab Stufe 2 ist das Trommeln auch je Einzelziel der stärkste Angriff** (Nutzerwerte vom 2026-11-16), sie bückt sich dann auch für ein einzelnes gesundes Ziel. Gegen angeschlagene Ziele gewinnt der schnelle Handschlag (Grenze: Restleben unter Handschlag-Schaden × 1,44 — Stufe 0: 36, Stufe 6: 79). Der Tritt bleibt für Ziele, die nur die Schneise erreicht, und solange der Haltungswechsel nicht lohnt. **Das Trommeln wird Schlag für Schlag bewertet** (`_drum_unit_worth`, Bugfix 2026-11-16): jeder der drei Schläge sucht seine Ziele neu, wer vom ersten stirbt, wird beim nächsten durch weitere Einheiten der Fläche ersetzt — vorher zählte die Wahl es als einen Schlag mit dem Gesamtschaden und unterschätzte es gegen Gruppen schwacher Einheiten. Ein einzelnes Gebäude nimmt von jedem Angriff eine Stufe, dort gewinnt also der schnellste: der gebückte Handschlag (alle 1,25 s statt Tritt alle 1,8 s). **Trommeln** (`Golem.ATTACK_DRUM`, Clip `drum_low`, 2026-11-15): drei Schläge auf den Boden — linke Hand, rechte Hand, linke Hand, aus der gebückten Haltung 0,35 / 0,8 / 1,25 s nach Beginn —, **jeder Schlag 14 Schaden** (zusammen 42; Werte vom 2026-11-16, vorher 40 gesamt) in der Fläche des Handschlags; je Stufe bekommt **jeder Schlag +1** (`GOLEM_DRUM_LEVEL_DAMAGE_PER_HIT`) **zusätzlich** zum normalen Stufenbonus von +5 für den ganzen Angriff (auf die drei Schläge verteilt) — also +8 je Stufe: Stufe 1: 16 / 16 / 18 = 50, Stufe 6: 3 × 30 = 90, Stufe 7: 98. Rollen (nach Größe, hochgewirbelt wird beim Trommeln nie), Gebäudestufe und Fahrzeugtreffer gibt es nur beim letzten Schlag. **Abklingzeit: der normale Angriffstakt** (1,8 s bei Startgröße), nicht der verkürzte der gebückten Haltung. Jeder der drei Schläge ist ein eigener Schadenstick mit eigener Zielobergrenze. **Sprung** (`Golem.ATTACK_STOMP`, Clip `stomp`, 2026-11-16): sie springt auf der Stelle und landet auf beiden Füßen — **Schaden rundherum um sie selbst**, ein Kreis mit dem Trampelradius mal 5/3 (`stomp_radius()`: Stufe 0 1,29 m, Stufe 6 3,87 m, Stufe 7 4,64 m). **Schaden: doppelter Trampeltick** (aus der Größe, ohne Stufenbonus: Stufe 0 2, Stufe 1–2 4, Stufe 3–4 6, Stufe 5–6 8, Stufe 7 10, 80 m 50), **doppelt so viele Ziele** wie die Grundzahl, also wie das Trampeln (2026-11-16, vorher die Hälfte mehr); niemand wird geworfen, jedes Gebäude in der Fläche verliert eine Stufe (`GOLEM_STOMP_BUILDING_STAGES`), der Gigant trifft auch Fahrzeuge. **Nur aus dem Stand.** Der Schaden fällt bei der **Landung nach 0,6 s**; der Clip fängt den Sprung danach in die gebückte Ruhe ab (bis 1,0 s; beides seit 2026-11-16 0,2 s schneller, vorher 0,8 / 1,2 s) — **nach dem Sprung ist sie gebückt.** Steht sie im Kampf und ihr bester Angriff von dort ist ein Bodenangriff, bleibt sie unten und schlägt ohne Haltungswechsel weiter; sonst **richtet sie sich sofort wieder auf** (`_stays_down_after_stomp`, `_tick_stance`) — das dauert so lange wie ein Haltungswechsel, gehört noch zum Angriff und wartet nicht auf die Mindestzeit der Haltung. Abklingzeit **1,0 s** (die Länge des Clips; wächst mit der Größe wie der normale Takt). **Die Wahl rechnet in Plänen** („Einleitung + 3 Angriffe“, Schaden je Sekunde über den ganzen Plan, `_choose_attack`, `stomp_plan_value`): ohne Einleitung der Angriff der aktuellen Haltung, der Haltungswechsel als Einleitung ohne Schaden (das ist die bisherige Formel), und der Sprung als Einleitung, die ihren eigenen Schaden bringt und gebückt endet. Er wird nur erwogen, wenn er selbst etwas trifft, nur im Stand und nicht in den 3 s nach einem Haltungswechsel; bei Gleichstand gewinnen die anderen Angriffe. Mit den jetzigen Werten lohnt er sich vor allem **zwischen Gebäuden** (zwei Hütten im Kreis: 50,5 gegen 43,4 je Sekunde für „erst bücken“); gegen Einheiten allein ist er auf den unteren Stufen zu schwach. `Golem.stomp_enabled = false` schaltet ihn ab (Tests). Sound `golem_stomp`. **Jedes Bein hat seine eigene Schneise** (Nutzervorgabe 2026-11-18, `kick_side`, `kick_leg_offset()`, `_pick_kick_leg`): die Schneise liegt um den Abstand des Beins zur Seite versetzt (rechtes Bein Clip `kick`, linkes `kick_l`); der Abstand wächst mit dem Körper, ab 30 m berühren sich die beiden Schneisen in der Mitte genau, darunter überlappen sie (beim Dämonen- und Genesisgolem berühren sie sich auch zwischen etwa 17 und 30 m: der Beinabstand ist nie größer als die halbe Schneisenbreite, Bugfix 2026-11-22 — vorher klaffte dort eine Lücke, ein Ziel genau vor ihr wurde nie getroffen). Getreten wird mit dem Bein, das mehr trifft; bei Gleichstand das auf der Seite des Ziels, sonst abwechselnd; ein Ziel genau vor ihr liegt in beiden. Ab 30 m folgt die Schneise **dem Clip `kick`** (Nutzervorgabe 2026-11-22, ersetzt „vorn 5 % kürzer“): vorn bis zur Fußspitze beim Treffer, hinten so weit, wie das Bein ausholt (`GOLEM_KICK_ANIM_TOE` 2,291 m / `GOLEM_KICK_ANIM_BACK` 1,563 m im 4-m-Modell, daraus `GOLEM_BODY_KICK_FRONT_SHARE` 0,986 und `GOLEM_BODY_KICK_BACK_SHARE` 0,961; 31,3 m: 19,9 m vor statt 19,2, 13,6 m zurück statt 14,2); darunter unverändert. **Seit 2026-12-06 beim Golem bis zur Spitze seines eigenen Modells** (Nutzervorgabe „zonen für den golem anpassen auf die jetzige statur“; `Golem.kick_front_share`/`kick_back_share` mit `GOLEM_FINE_KICK_ANIM_TOE` 2,391 / `GOLEM_FINE_KICK_ANIM_BACK` 1,582 und dem Modellmaßstab: 31,3 m 18,7 m vor, 12,4 m zurück; an der 30-m-Schwelle wird die Schneise dadurch kürzer als knapp darunter); Dämonen- und Genesisgolem behalten die Maße von oben. Gezählt werden Feinde **und feindliche Gebäude** (2026-11-15 — vorher trat sie Gebäude immer einzeln, auch wenn drei in der Fläche standen), für den Giganten auch Fahrzeuge. **Trefferzonen und Körper** (`_in_hit_zone`, Nutzervorgabe 2026-11-15, geändert 2026-11-18): der **Handschlag** trifft **nur den Kreis um die Hände** (der vordere Halbkreis des eigenen Körpers zählt seit 2026-11-18 nicht mehr — die Flächen wachsen ab 30 m mit dem Körper); **hinter ihr, an den Fersen, trifft nur, was der Kreis der Hände von sich aus erreicht**. **Anlauf in Schlagdistanz** (Nutzervorgabe 2026-11-17, `strike_distance()`, `_keeps_closing_in`): muss sie zu ihrem Ziel hinlaufen — Einheit oder Gebäude — oder nimmt sie es aus einem Angriffsmove heraus an, läuft sie nicht nur bis an den Rand ihrer Reichweite, sondern bis das Ziel gut im Kreis des Handschlags liegt (Aufschlagpunkt der Hände plus halber Handschlag-Radius, `GOLEM_CLOSE_IN_SLAM_SHARE`, höchstens die Reichweite; Stufe 0 2,5 statt 3 m, Stufe 6 5,5 statt 7,9 m). **Aus dem Stand** greift sie weiter auf volle Reichweite an, und **steht beim Heranlaufen ein anderer Golem im Weg** (berührt sie, vor ihr), reicht ebenfalls die volle Reichweite (`_golem_in_the_way`). Gebückt läuft sie nicht nach. Der **Tritt** trifft **nur seine Schneise** — sie läuft durch den ganzen Körperkreis (und ist nie kürzer als er, `_kick_extent`), wird dort aber nicht auf den Körper verbreitert. Gilt für Einheiten, Gebäude und Fahrzeuge. **Zielobergrenze** (`max_targets()`, `Balance.GOLEM_MAX_TARGETS`, 2026-11-15 — gegen dichte Nahkampfhaufen eskalierte der Flächenschaden): jeder Schadenstick trifft höchstens **5 / 6 / 6 / 6 / 7 / 8 / 8 / 8** Ziele (Stufe 0–7), nach Stufe 7 **jeder Wachstumsschritt 1,5 mehr**, aufsummiert und abgerundet (Nutzervorgabe 2026-11-23, `GOLEM_GROWTH_TARGETS_PER_STEP`; vorher zwei, davor einer, davor einer je 3 Schritte), bei 80 m kein Zusatz mehr (80 m: 39, vorher 51; 31,3 m: 20, vorher 24). **Das ist die Grundzahl; jeder Angriff trifft seinen Anteil davon, abgerundet** (`max_targets_of`, Spalte `targets` der Angriffstabelle, 2026-11-16 — ersetzt „der Tritt trifft eines weniger“): Handschlag und Trampeln 100 %, **Tritt 60 %** (Stufe 0: 3, Stufe 7: 4), **Trommeln 125 %** je Schlag (6 bzw. 10), **Sprung 200 %** (10 bzw. 16). Das gilt für Handschlag und Tritt je Aufschlag und fürs **Trampeln je Sekunde** (was getrampelt wurde, belegt seinen Platz 1 s, Fahrzeuge 2 s, Gebäude 4 s). **Einheiten gehen vor** Fahrzeugen und Gebäuden, die nächsten zuerst; **das Ziel, das er gerade angreift — Einheit oder Gebäude — wird immer getroffen** und zählt mit. **Haltung (2026-11-16, `Golem.stance`):** sie **steht** oder ist **gebückt**. Stehend tritt sie, schlägt nach Luftschiffen und läuft; **Handschlag und Trommeln schlägt sie nur gebückt** — von dort schneller: 0,35 s Ausholzeit statt 0,8 s, und der Handschlag kommt alle **1,25 s** wieder (2026-11-16; wächst mit der Größe wie der normale Takt). Dafür kann sie gebückt weder laufen noch treten. **Der Wechsel kostet Zeit** (`stance_switch_time()`: 0,4 s × Wurzel der Größe — 2026-11-16 von 0,45 auf 0,4 —, höchstens 2 s; Stufe 6: 0,69 s, Stufe 7: 0,76 s, 80 m: 1,65 s) — in der Zeit greift sie nicht an und bewegt sich nicht; aus dem Stand dauert der erste Handschlag also 0,75 s. **Sie wechselt von selbst** (`_attack_or_switch`, `_tick_stance`): sie nimmt den Angriff mit dem meisten Schaden je Sekunde (s. „Wahl nach Schaden“) und wechselt dafür die Haltung; weil der Wechsel in der Rechnung Zeit kostet, hat die aktuelle Haltung einen kleinen Vorteil. Außerdem steht sie auf, wenn ein Luftschiff in Schlagweite kommt oder wenn sie laufen muss. Freiwillige Wechsel frühestens **3 s** nach dem letzten (`GOLEM_STANCE_MIN_TIME` — sonst pendelte sie; in der Zwischenzeit nimmt sie den besten Angriff ihrer Haltung — außer sie kann aus ihrer Haltung gar nichts treffen, dann wechselt sie sofort); wer laufen **muss** (Bewegungsbefehl, Ziel außer Reichweite), steht sofort auf. **Steht ihr Ziel in Reichweite, bleibt sie unten** — auch im Moment eines Zielwechsels (`_target_in_reach()`, Bugfix 2026-11-16: vorher stand sie bei jedem Zielwechsel kurz auf und trat danach mangels Mindestzeit der Haltung). Die Haltung steht mit im Besatzungsfeld. Beide haben eine **Ausholzeit** (seit 2026-11-19 aus dem Clip: der Aufschlag bei 0,35 / 0,9 bzw. 0,5 / 1,2 der Abklingzeit): der Angriff wird angesetzt, der Schaden fällt erst beim Aufschlag der Animation, in der dann aktuellen Blickrichtung; solange steht sie und wechselt kein Ziel. Jedes feindliche Gebäude in der Wirkfläche nimmt seit 2026-11-18 **Lebenspunkte: die Hälfte dessen, was der Angriff einer Einheit nähme** (`GOLEM_BUILDING_DAMAGE_SHARE`, `building_damage_for`, abgerundet, mindestens 1; das Trommeln mit jedem Schlag) — die Zerstörungsstufe fällt erst, wenn genug Schaden beisammen ist, wie unter allen anderen Angreifern (vorher eine ganze Stufe je Treffer; von außen, nie als Raider). In der Wahl zählt ein Gebäude mit diesem Schaden statt pauschal 30; gegen ein einzelnes Gebäude gewinnt so auf Stufe 0 der Tritt. Auch das Trampeln nimmt seit 2026-11-18 Lebenspunkte (s. u.). Eigene Einheiten trifft er nie, Sitzende (Bekehrung) schon. **Hält sich nicht an die Kampfgruppenregeln** (`_is_ranged()` als Schalter: kein 3er-Ring, Nächster-nach-Distanz-Scan). **Aggro wächst mit dem Körper** (`Golem.aggro_radius()`, 2026-11-15): 8 m × Größenfaktor, also immer rund 1,7 Körperhöhen (Stufe 6: 23,9 m, Stufe 7: 28,7 m), gedeckelt bei 60 m (`GOLEM_AGGRO_MAX`) — vorher lagen die festen 8 m beim großen Golem innerhalb seiner eigenen Reichweite, er griff kaum noch etwas von sich aus an. Die Werte aller Stufen druckt `tests/diag_golem_values.gd`. **Marsch ohne Angriffsbefehl (2026-11-15):** auf einem einfachen Bewegungsbefehl läuft er zum Ziel und wehrt sich unterwegs NICHT (`Golem._maybe_retaliate` — die Grundregel „nach jedem dritten Treffer zurückschlagen“ hielte ihn an jedem Gefecht auf); im Angriffsmove und im Stand kämpft er wie bisher. **Zieldisziplin:** ein **befohlenes** Ziel (Angriffsbefehl auf eine Einheit) bleibt — sie läuft durch die Menge hin und wird nicht im Nahkampf gebunden (Bugfix 2026-11-16, `_target_ordered`); bei einem **befohlenen Gebäudeangriff** kämpft er nur gegen Einheiten in seiner Reichweite des Gebäudes und kehrt danach zum Gebäude zurück (Bugfix 2026-11-16, `has_ordered_building()`; ein selbst gewähltes Gebäude weicht weiter jedem Feind im Aggro-Radius); für selbst gewählte Ziele gilt: steht ein Feind in Reichweite, wird der geschlagen — einem weggeschleuderten Ziel läuft er erst nach, wenn niemand mehr nah ist; ein fliegendes Ziel wartet er ab. **Zielpriorität (Nutzervorgabe 2026-12-06):** ein Gegner, der die Golemin gerade **aktiv angreift** (`Golem.fights_me`: sein Ziel ist sie, er kämpft — schlägt oder schießt, läuft nicht erst heran —, nicht in der zweiten Reihe), bekommt **doppelt so viel Aufmerksamkeit** wie andere (`Balance.GOLEM_ATTACKER_WEIGHT` 2, `Golem.foe_weight`); die **gegnerische Schamanin ist immer das Topziel** (`GOLEM_SHAMAN_WEIGHT` 1.000.000). Wirkt überall, stehend und sitzend, für alle drei Golems: in der **Angriffswahl** zählt ihr Schaden so viel mehr (`_worth_now`, `_drum_unit_worth`, `GolemSitCombat._value` — ein Angriff, der die Schamanin trifft, schlägt jeden, der sie verfehlt); bei der **Zielwahl** zählt ihre Entfernung so viel weniger (`attention_dist`: `_scan_for_enemy`/`_priority_foe`, `_nearest_enemy_in_reach`, sitzend `_maybe_turn` und das Ziel des Krebsgangs in `sit_nothing_in_reach`); im **Zieldeckel** stehen sie vorn (`_ordered_victims`: Schamanin, dann das aktuelle Ziel, dann nach gewichteter Entfernung; sitzend `GolemSitCombat.victims`). Im **selbst gewählten** Kampf prüft sie alle `GOLEM_PRIORITY_RECHECK` (0,5 s), ob ein Angreifer im Aggro-Radius oder die Schamanin **in ihrer Angriffsreichweite** mehr Aufmerksamkeit verdient als ihr Ziel, und wechselt dann (`_priority_recheck`, `_priority_foe(aggro_radius(), reach())` — Nutzervorgabe 2026-12-06: sie lässt nicht jedes Ziel liegen, nur weil die Schamanin außer Reichweite in den Aggro-Radius marschiert; ohne Ziel, etwa nach einem Kill, wählt die Suche sie im Aggro-Radius weiterhin zuerst); ein selbst gewähltes Ziel außer Reichweite weicht einem Feind in Reichweite seitdem nur, wenn der mehr Aufmerksamkeit verdient (`attention_dist` — bei gleichem Gewicht wie bisher immer; die Schamanin verfolgt sie, statt sich von einem Brave zu ihren Füßen aufhalten zu lassen). **Befohlene Ziele** und der befohlene Gebäudeangriff bleiben unberührt. Wie jede Einheit steuerbar, KI schickt ihn mit der Welle. **Ausgewählt zeigt das Besatzungsfeld der Seitenleiste seine Werte** (`Golem.status_text()`, `Sidebar._crew_view`; seit 2026-11-18 bei allen drei Golems dieselben Zeilen, `Golem.status_lines`): Name, Stufe und was bis zur nächsten fehlt; Größe in Metern, Leben; Heilung in LP/s, Tempo beim Gehen; dann Lebenszeit (ab Stufe 6 „unbegrenzt“) bzw. Holz (Genesisgolem) und seit 2026-11-23 bei allen dreien die **maximalen Ziele** (Grundzahl, ab 30 m zusätzlich „sitzend“ = Grundzahl × `GOLEM_SIT_MULT_TARGETS` 1,3, abgerundet, `Golem.sit_max_targets`), dann Kills, Haltung. **Zielradius (Nutzervorgabe 2026-11-16, `Unit.target_radius()`, `Golem.target_radius()`):** Angreifer behandeln ihn als großes Objekt — in Reichweite ist, wer seine Reichweite vom **Rand eines Kreises mit dem halben Radius seines Auswahlkreises** entfernt steht (`GOLEM_TARGET_RADIUS_SHARE` 0,5; Startgröße 0,41 m, Stufe 7 1,48 m, 80 m 7,0 m; der Dämon wegen seiner Breite 25 % mehr). Gemessen mit `Unit.reach_dist_to()` im Nahkampf, bei den Feuerkriegern und in der Kampfschleife des UnitManagers (`soa_reach`); die Nahkampfplätze und der Wartering liegen um den Radius weiter draußen. So schlagen sie von weiter weg und drängen sich nicht unter ihm. Gewöhnliche Einheiten haben Radius 0 (unverändert). **Nahkampfgrenze an Golems nach Größe** (Nutzervorgabe 2026-11-18, `Unit.max_melee_attackers()`, `Golem.max_melee_attackers()` / `melee_slot_count()`; sonst 3 je Verteidiger, der Rest wartet): Umfang ihres Nahkampfrings (Zielradius + 0,9 m) abgerundet auf ganze Meter, geteilt durch 0,5 m (`GOLEM_MELEE_CALC_SPACING`, nur zum Rechnen), davon 30 % (`GOLEM_MELEE_SLOT_SHARE`), abgerundet, mindestens 3 — frisch beschworen 4, bei 31,3 m stehend 13, sitzend 19, bei 80 m stehend 29, sitzend 45 (sitzend seit 2026-11-20 mit dem kleineren Zielkreis, vorher 24 / 55); so viele Plätze liegen gleichmäßig rund um den Ring; der Po-Klatscher reicht bei allen drei Golems und jeder Sitzgröße über diesen Ring (31,3 m: Po-Klatscher 6,60 m gegen Ring 5,28 m, seit 2026-11-20). Seit 2026-11-17 messen auch die Schützen auf Wachturm und Luftschiffdeck zum Rand (`UnitManager.rim_dist`, Suchradius um `max_target_radius()` erweitert; Nutzermeldung: sie schossen nicht auf eine sitzende Golemin). Seit 2026-11-23 messen auch **Golems untereinander** zum Rand (Bugmeldung: kleine Golems konnten große nicht angreifen — der Körperabstand ließ sie nie nah genug an die Mitte): Angriffsreichweite (`_tick_attack`, `_target_in_reach`, `_nearest_enemy_in_reach`), Zielsuche (`_scan_for_enemy` + `_nearest_enemy_golem`) und Trefferzonen (`_victims` prüft den Punkt des Zielkreises, der der Zone am nächsten liegt, `_zone_point_of`); Feuerbälle fliegen auf den Rand des Zielkreises (`Fireball._aim_point`), weite Schüsse bekommen die nötige Flugzeit. Die Sitzangriffe brauchten das nicht (Zonen groß genug, gemessen). **Reichweite gegen Golems** (Nutzervorgabe 2026-11-23, `Golem.ranged_reach_bonus`, `GOLEM_RANGED_REACH_STEP/_BONUS`): Katapulte (`SiegeEngine.fire_range_vs`, seit 2026-12-25 zum Rand, vorher zur Mitte) und die Feuerkrieger an Deck eines Luftschiffs (zum Rand) reichen gegen einen Golem je volle 10 m seiner Höhe 2 m weiter (31,3 m: +6, 80 m: +16) — nur gegen Golems. Die Feuerramme misst seit 2026-12-25 ebenfalls zum Rand, ohne Zuschlag. **Gemeinsamer Bewegungsbefehl (Bugfix 2026-11-16, `TribeCommands.golem_slots`):** mehrere Golems bekommen eigene Zielpunkte — der größte den Klickpunkt, jeder weitere den ersten Punkt auf Ringen darum, der von allen anderen die Summe beider Körperradien plus 0,5 m (`GOLEM_SLOT_MARGIN`) entfernt liegt; vorher galten die festen Packabstände der Fußtruppen und die Golems liefen sich in den Weg. **Immun** gegen Bekehrung, Hypnose, Panik, Wurf und Rollen (`Unit.is_hypnosis_immune()`); **ab 30 m ertrinkt kein Golem mehr und läuft durchs Wasser** (Nutzervorgabe 2026-11-18, `crosses_water()`, `GOLEM_WATER_WALK_HEIGHT`: auf dem Meeresboden — Insel bis 2 m, Seen bis 8 m tief —, gerade Linien mit der Klippenregel des Giganten, `giant_line_clear(…, allow_water)`; ein Bewegungsbefehl aufs offene Wasser schickt ihn hin, `TribeCommands._wades`; die normale Wegsuche kennt weiter nur Land, ein Umweg über Wasser wird nicht gesucht; der Genesisgolem nimmt die gerade Linie nur, wo sie übers Wasser führt); darunter **ertrinkt** er bei Geländeänderungen erst, wenn der Boden unter ihm **0,8 m unter der Wasserlinie** liegt (`Golem.is_flooded_on`, `GOLEM_DROWN_DEPTH`, Bugfix 2026-11-16 — vorher reichten nasse Füße am Ufer, und jede Geländeänderung nebenan ertränkte ihn; eine begehbare Zelle reicht nie tiefer als 0,75 m, ein Sink unter ihm tötet ihn weiter); **Konter (Nutzervorgabe 2026-11-15):** **Feuer** macht wieder den vollen Brandschaden (15/s, weiter ohne Panik); der **Blitz** trifft ihn **doppelt** (480, `Unit.lightning_damage`); ein **Katapult-Volltreffer** (Einschlag im Körperkreis — getroffen wird sein Körper, nicht nur der Mittelpunkt, `SiegeShot._shockwave`) macht umso mehr Schaden, je größer er ist: von 20 bei Startgröße (seit 2026-11-23, vorher 15) linear bis **80** kurz vor 80 m (Stufe 7: 30; `Golem.siege_shock_damage`). **Golem gegen Golem** (Nutzervorgabe 2026-11-23, `Golem.golem_damage_mult`, `GOLEM_VS_GOLEM_DAMAGE_MULT`): von den Angriffen anderer Golems — Stand, Sitz, Trampeln, Sitzschaden — nimmt ein Golem umso mehr Schaden, je größer **der angreifende Golem** ist: 1-fach bei Startgröße, 4-fach bei 80 m, 6-fach bei 120 m, dazwischen linear (gilt für alle drei Golems, auch für eigene unter dem Sitzschaden; gegen andere Einheiten bleibt der Schaden normal; die Angriffswahl rechnet mit dem vervielfachten Schaden, `golem_hit_mult`). **Der ausgewachsene Golem (80 m, `is_full_size()`) ist dagegen gehärtet:** feuerresistent (5/s), nur einfacher Blitzschaden, höchstens **40** je Katapulttreffer. **Mana-Unterhalt aller Golems** (Nutzervorgabe 2026-11-18, `Golem._pay_upkeep`, `mana_upkeep_rate`): solange er lebt, ein Anteil des Brutto-Manaeinkommens seines Stammes (`Tribe.mana_rate`, nur die Bevölkerung — Bonusmana wie das der Ritualkammer zählt nicht) — **Golem und Dämonengolem 8 %, Genesisgolem 5 %** (`GOLEM_MANA_UPKEEP_SHARE`, `GENESIS_GOLEM_MANA_UPKEEP_SHARE`) — plus **2 Mana je Sekunde** (`GOLEM_MANA_UPKEEP_FLAT`); wie die Försterei ein Anspruch auf das laufende Einkommen, bevor die Zauber laden; verdient der Stamm weniger, nimmt er, was da ist, ohne Schuld über seinen Tod hinaus. **Kein Anhänger** (`counts_population = false`): kein Mana, kein Wohnraum, hält keinen Stamm am Leben; zählt gegen den Hardcap. Kann weder Fahrzeuge bemannen noch Türme besetzen **und steigt auf kein Luftschiff** (`Airship.accepts_crew_unit`, Bugfix 2026-11-15 — das Luftschiff nimmt sonst jeden). **Sitzen** (Nutzervorgabe 2026-11-17, erste Stufe, `plans/10l_golem_sitting.md`; gilt für **alle drei Golems**): dritte Haltung ab **30 m** Körperhöhe (`can_sit()`, `GOLEM_SIT_MIN_HEIGHT`; Golem nach 222 Kills, Dämonengolem mit der 32-m-Stufe nach 60, Genesisgolem auf Stufe 8), **nur von Hand**: Taste **V** (`golem_sit_toggle`, `TribeCommands.toggle_golem_sit` — sitzt einer der gewählten Golems, stehen alle auf, sonst setzen sich alle, die können) oder der Knopf „Hinsetzen (V)“ / „Aufstehen (V)“ in der Golem-Ansicht der Seitenleiste; die KI seit 2026-11-21 situativ über dieselben Befehle (`AIGolems`: ab 8 Feinden in Reichweite der Sitzangriffe setzt sie sich, nach 6 s ohne Feind darin steht sie auf). Weg: stehen → bücken → sitzen (`sit_down`, `_tick_stance`), zurück denselben Weg und **stehend** (`stand_up`); Hinsetzen und Aufstehen dauern je **3 s × Wurzel(Höhe / 30 m)** (`sit_switch_time()`, ohne Obergrenze; 80 m: 4,9 s; Dämonengolem 15 % schneller), dazu der Bück-Wechsel. Von der Bitte bis zum Stehen ist sie **gesperrt** (`is_sit_locked()`, `can_take_orders()` falsch): Bewegungs- und Angriffsbefehle werden ignoriert (nur sitzende Golems gewählt: Abgelehnt-Ton), sie läuft nicht, greift nur mit den Sitzangriffen an (`GolemSitCombat`, seit 2026-11-17: Fuß-Stampfer, Bein strecken, Arm-Wischer, Po-Klatscher, Doppelstampfer, Handstampfer hinten, seit 2026-11-18 Handschlag seitlich (`sit_hand_slam_l/_r`, Armangriff in den Fleck neben den Knien, Kreis 0,7 des Fuß-Stampfers, bei 31,3 m 75 Schaden und 1,33 s Abklingzeit (Tabellenwert seit 2026-11-20 um 0,1 s gesenkt); der Wischer seitdem 1,3 s); Zonen an den Clips gemessen und seit 2026-11-18 **genau mit dem Körper wachsend** (gleiche Aufteilung über alle Größen und alle drei Golems, `GOLEM_SIT_*_REF`), an feindlichen Gebäuden je Treffer die Hälfte des Schadens in Lebenspunkten, feindliche Bodenfahrzeuge (keine Luftschiffe) nehmen je Treffer einen Schadensschritt wie unter den Schlägen der Riesin, bei allen sitzenden Golems (2026-11-18); Einzelheiten `plans/10l_golem_sitting.md`), schlägt nicht zurück, jagt keine Luftschiffe, trampelt nicht (außer **während sie sich im Sitzen dreht**: dann unter Füßen und Händen wie die Glieder im Krebsgang, `Golem.sit_turn_tramples`, Nutzervorgabe 2026-11-20) und ebnet nicht ein, andere Golems schieben sie nicht (sie weichen ganz aus), der Genesisgolem fällt kein Holz. **Wächst** sie im Sitzen, bleibt sie sitzen und streckt die Beine (Clip `sit_grow`, Dauer wie im Stand); das Strecken reiht sich ein wie im Stand: erst wenn kein Angriff mehr aussteht und keine Bein-, Arm- oder Körperanimation läuft, solange es aussteht oder läuft, kein neuer Angriff und keine Drehung (2026-11-18; Größe und Leben wachsen sofort). **Sitzfläche** (`GOLEM_SIT_SEAT_*`): ein Rechteck unter dem Po, gemessen am Clip `sit_idle` — die Mitte 1,3 m (4-m-Modell) hinter den Füßen, 0,6 × 0,6 m, skaliert wie das Modell (bei 31 m: 5,2 × 5,2 m, 11,3 m hinter den Füßen); Hände und Füße zählen nicht. **Beim Hinsetzen zählt nur das Gelände, Gebäude sind egal** (Nutzervorgabe 2026-11-23, wie beim Hinsetzen aus dem Krebsgang; eine Suche für beide Wege, `Golem.seat_spot_near`; bis dahin durfte die Sitzfläche kein Gebäude und keine Baustelle berühren, `seat_free` — jetzt nur noch Abfrage): sie muss auf der Scheibe liegen, Wasser ist erlaubt (`seat_on_disc`, seit 2026-11-18); **Füße und Hände müssen auf Boden aufsetzen, den sie erklimmen könnte** (Nutzervorgabe 2026-11-18, `sit_contacts`, `sit_pose_ok`: kein Void, von der Sitzmitte bis zu jedem Aufsetzpunkt keine Klippe über der Laufregel des Giganten, `GOLEM_GIANT_STEP_SHARE`; Wasser zählt nicht); ist ihr Platz unmöglich, rückt sie beim Bücken bis zu einem **halben Körperradius** zur Seite (`find_seat`), sonst setzt sie sich nicht. **Im Sitzen dreht sie sich nur über mögliche Richtungen** (`GolemSitCombat.free_arc`, `turn_way`, `_turn_step`, geprüft alle 10°): ist der kurze Weg blockiert, dreht sie sich den langen herum; ist die Zielrichtung unerreichbar, dreht sie sich nicht dorthin und greift dort nicht an. Gebäude zählen beim Drehen nicht (seit 2026-11-23 auch beim Hinsetzen nicht). **Wird die Sitzlage unmöglich** (gewachsen, Boden verändert), dreht sie sich zur nächsten möglichen Richtung, gibt es keine, steht sie auf (`_escape_pose`). Gegen grundloses Drehen (Bugmeldung 2026-11-18): gedreht wird für einen Plan nur, wenn er mindestens 20 % mehr bringt (`GOLEM_SIT_TURN_PLAN_MARGIN`), und die Ausweichdrehung nur zu Zielen, die eine Zone nach dem Drehen erreichen könnte; während des Drehens greift sie nicht an — die Drehung ist Ergebnis der Schadensrechnung —, es sei denn, die Lage ändert sich: lohnt der Rest der Drehung nicht mehr oder wird bei einer Ausweichdrehung etwas erreichbar (ein Feind unter ihr), hört sie auf und wählt neu (`_situation_changed`). Sie dreht immer den kurzen Weg, sobald er frei ist, auch wenn das Ziel auf die andere Seite läuft (Bugfix 2026-11-18: sie drehte sonst fast eine ganze Runde falsch herum). **Im Sitzen liegt ihr Standpunkt auf der Mitte der Sitzfläche** (`_on_seated` / `_on_rising`; das Modell wird um denselben Abstand nach vorn gezeichnet, der Zielkreis, der Auswahlkreis und der Abstand der Golems sitzen dort) und ihr **Zielradius wächst auf das 1,6-Fache** (der **Auswahlkreis** zeigt sitzend und im Krebsstand seit 2026-11-20 genau diesen Zielkreis, `Golem.selection_ring_extents`; stehend bleibt er doppelt so groß wie der Zielkreis) (`GOLEM_SIT_TARGET_RADIUS_FACTOR`; bis 2026-11-20 das Doppelte, dann 1,8, dann 1,6 auf Nutzervorgabe; 31,3 m 4,4 m, 80 m 11,2 m); der Standpunkt (und mit ihm der Auswahlkreis) wechselt schon **0,5 s vor dem Aufsetzen** dorthin (`GOLEM_SIT_SEAT_LEAD`, `_move_onto_seat`). **Höhe:** sitzend liegt die Figur nie tiefer als der Boden unter Füßen, Po und Händen (`_seat_floor_height`, `settle_on_ground` — sonst verschwanden Arme und Beine im Hang), höher darf sie liegen. **Einebnen beim Sitzen** (Nutzervorgaben 2026-11-17/18, `_start_sit_levelling`, `_tick_sit_levelling`, `sit_level_plan`): während `sit_down` senkt sich **sofort der Auswahlkreis** um die Sitzmitte auf die Höhe ihrer Füße; danach senkt sich **nach und nach** (0,1 m/s, alle 0,6 s) der Rest der Figur (0,35 m vor bis 2,35 m hinter den Füßen, je 0,8 m zur Seite, 4-m-Modell, `GOLEM_SIT_LEVEL_*`) in ihrer **aktuellen Blickrichtung** — dreht sie sich, wandert die Fläche mit. **Nur gesenkt, nie gehoben:** Gelände tiefer als ihre Füße bleibt; ihre Liegehöhe (nie tiefer als der Boden unter Füßen, Po und Händen) folgt dem sinkenden Boden; begehbare Böschung; die Schutzzonen der Gebäude (seit 2026-12-06 doppelte Breite und Tiefe, alle Stämme — vorher Grundfläche + 1 Zelle), Gelände mehr als 4 m über ihrer Fußhöhe, Ufer und Meeresboden bleiben, nichts sinkt unter die Wasserlinie. **Sitzschaden** (`_sit_damage_tick`): wer beim Aufsetzen unter der Sitzfläche steht — **alle Stämme** —, nimmt **4 × Trampelschaden** (`GOLEM_SIT_DAMAGE_MULT`; 31 m: 40), sofort und dann **alle 5 s**, solange er noch darunter steht; wer herausläuft, fällt heraus, wer später kommt, wird nicht getroffen; feindliche Bodenfahrzeuge darunter nehmen je Tick einen Treffer wie unter dem Trampeln, **feindliche Gebäude** unter der Sitzfläche je Tick den halben Sitzschaden in Lebenspunkten (eigene nichts) — dieselben Ticks beim Hinsetzen aus dem Stand und aus dem Krebsgang (`_on_seated`, `_sit_damage_tick`; seit 2026-11-23 erreichbar, vorher saß sie aus dem Stand nie auf Gebäuden); die Fläche wächst im Sitzen nicht mit; **eigene Opfer zählen nicht als Kill**. Bäume und Einebnen: nichts. **Sitzangriffe** (Vorarbeit 2026-11-17, `GolemSitCombat`, Clips fehlen noch — sie wirken ohne Bild): sie greift im Sitzen von selbst an, was ihre Glieder erreichen, in **zwei Kanälen** (Beine, Arme, gleichzeitig möglich): **Fuß-Stampfer** (gezielt wie der Luftschlag, Kreis des Handschlags am Ziel, Reichweite von den Füßen nur nach vorn im Halbkreis, linker/rechter Fuß nach Seite), **Bein strecken** (Schneise 2 × Reichweite geradeaus, Arme frei), **Arm-Wischer** (immer nur ein Arm, links/rechts nach Seite, Kegel seitlich und leicht hinter dem Körper von der Ruhelage der Hand), und die großen Flächenangriffe ab 3 Feinden: **Po-Hüpfer** (doppelte Sitzfläche, sperrt alles), **Doppelklatscher** (neben beiden Händen, sperrt die Füße), **Doppelstampfer** (um die Füße, sperrt die Arme). Werte vorerst von Handschlag/Tritt/Trommeln/Sprung geborgt (`GOLEM_SIT_*`, Vorschläge). **Die Drehung zählt in der Wahl** (2026-11-18, `_turn_sweep`): sie rechnet auch die Pläne von 16 Richtungen rundum, die Drehzeit als Vorlauf wie im Stand, und dreht sich, wenn ein gedrehter Plan mehr bringt; weil die Runde über etwa 1 s verteilt rechnet, wird die gewählte Richtung vor dem Losdrehen frisch nachgerechnet (`_fresh_turn_plan`, Nutzermeldung 2026-11-18 — sonst drehte sie sich auf veraltete Werte). Erreicht kein Angriff einen Feind, **dreht sie sich** langsam zum nächsten im Aggro-Radius, ohne Feind zum nächsten feindlichen Gebäude darin (Nutzervorgabe 2026-11-19, `Golem.sit_turn_rate_at`: **28,1°/s bei 80 m (danach noch einmal −10 %), darunter und darüber mal (80 m / Höhe) hoch 0,1651** (`GOLEM_SIT_TURN_EXPONENT`, 2026-11-20: bei 30 m erst 20 % langsamer als mit der Wurzel, dann noch einmal −10 %; bei 80 m gleich) — 30 m 33,0°/s, 31,3 m 32,8°/s, 50 m 30,4°/s, 120 m 26,3°/s; vorher linear von 99°/s bei 30 m, dort viel zu schnell; der Drehclip `sit_turn_l/_r` läuft mit der echten Drehrate / 11,9°/s, `GolemSitAnim.TURN_CLIP_RATE`, damit die Füße nicht rutschen — 31,3 m rechnerisch 3,8×, 80 m 2,35× —, **Animationsbremse:** Sitz- und Krebsgang-Drehclip laufen höchstens einmal je Sekunde durch (`GOLEM_SIT_TURN_CLIP_MAX_LOOPS` / `GOLEM_TURN_CLIP_MAX_LOOPS`, seit 2026-11-20; Sitzclip also höchstens 2×, Krebsclip 1×; bei 31,3 m bräuchte der Sitzclip 2,75×, die Füße rutschen dort etwas) — `Golem.sit_turn_rate_at`; um den Po; währenddessen keine Angriffe, auch nicht der Po-Klatscher, und eine Drehung beginnt erst, wenn kein Angriffsclip mehr läuft; stirbt das Ziel oder verlässt es den Aggro-Radius, hört sie auf zu drehen; Clip `sit_turn_l/_r` in Schleife). Animation über eigene Ebenen (`GolemSitAnim`: AnimationTree mit Bein-, Arm- und Körper-OneShot), aktiv nur mit den Clips — Clipvertrag in `plans/10l_golem_sitting.md`. **Kampfruhe** (Nutzermeldung 2026-11-19: zwischen zwei Angriffen zuckte der Kopf in die Idle-Bewegung und wurde wieder herausgerissen): solange Angriffe eines Kanals möglich sind — ein Feind in Reichweite eines seiner Angriffe oder sein letzter Angriff liegt weniger als Abklingzeit + 1,5 s zurück (`GolemSitCombat.rest_wanted`, `COMBAT_REST_HOLD`) —, halten Beine bzw. Arme mit Nacken, Kopf und Oberkörper die Ruhehaltung (erstes Bild von `sit_idle`, darin beginnen und enden alle Sitzangriffsclips: `tests/diag_golem_sit_rest_pose.gd`) statt `sit_idle` zu spielen; ein 0,15 s, aus 0,4 s (`GolemSitAnim.REST_FADE_IN/_OUT`). Nur über `sit_idle`: während sie sich dreht, ist sie aus (`Golem.sit_rest_wanted`; der Drehclip bewegt Arme, Beine und Kopf — Bugmeldung 2026-11-19: die Drehanimation war verschwunden), ausgeblendet so schnell wie der Grundclip überblendet. Ein frei gewordener Kanal wählt sofort neu, nicht erst im 0,25-s-Takt — außer er wartet auf den anderen Kanal für einen großen Angriff (Po-Klatscher, Handstampfer hinten, Doppelstampfer), wenn der spätestens nach 1,5 s frei wird und der große Angriff samt Wartezeit mehr Schaden je Sekunde bringt als beide Kanäle getrennt (`GolemSitCombat._wait_for_big`, Nutzervorgabe 2026-11-19; vorher kamen die großen Angriffe fast nie). Standbilder: `tests/diag_golem_sit.gd` (ohne --headless). **Sterben im Sitzen, Krebsgang, Zeppelin-Zerstoerer** (Nutzervorgaben 2026-11-18, `plans/10l_golem_sitting.md`): sitzend und im Krebsstand stirbt sie mit `sit_death`. Schalter **„Stationär“** in der Golem-Ansicht (`Golem.sit_stationary`, Standard an = wie bisher). Aus: die Sitzende nimmt Bewegungs- und Angriffsbefehle an — auch schon auf dem Weg ins Sitzen, dann wartet der Befehl, bis sie sitzt (`crab_takes_orders`, Bugfix 2026-11-18); mit einem offenen Befehl setzt sie keine neuen Sitzangriffe an und steht auf, sobald die angesetzten gelandet sind (`crab_order_pending`) — und krabbelt im **Krebsgang** (Füße voran, `crab_up` → `crab_idle`/`crab_walk`, beim Drehen `crab_turn_l`/`_r` nach der echten Drehrate → `crab_down`, Haltung bleibt `STANCE_SIT`, `Golem._crab`) mit **50 % des Lauftempos** (2026-11-20; davor 40 %, zuerst 1/3) und denselben Wegregeln wie beim Laufen zum Ziel, bis ein Sitzangriff ihr Ziel erreicht, oder von selbst zu Feinden im Aggro-Radius, wenn sie im Sitzen nichts erreicht (`sit_nothing_in_reach`); dort setzt sie sich (auch auf Gebäude — seit 2026-11-23 wie beim normalen Hinsetzen; Terrainregeln, Einebnen und Sitzschaden wie beim Hinsetzen, feindliche Gebäude unter der Sitzfläche nehmen je Tick den halben Sitzschaden). Unterwegs trampelt sie nur unter den vier Gliedern (gemeinsame Zielobergrenze; seit 2026-11-20 auch, wenn sie sich im Krebsstand auf der Stelle dreht), Kollisions- und Trefferkreis decken den ganzen Körper (`collision_radius`, `crab_body_radius`), kein Sitzschaden, keine Sitzangriffe. **Zeppelin-Zerstörer:** nur im Krebsstand, Zielbereich hinter dem Kopf (`crab_air_center`), ein Hüllentreffer wie der Luftschlag — der einzige Weg, aus dem Sitzen ein Luftschiff zu treffen (Clip `crab_headbutt`: Kopfstoß nach hinten, Aufschlag bei 0,4 s auf die Ausholzeit gelegt). Ein Luftschiff wird erst Ziel, wenn sie im Sitzen nichts erreicht; sie krabbelt heran, bis es so weit weg ist wie die Zone hinter ihrem Kopf, und dreht ihm den Rücken zu (`_crab_ship_goal`). Krabbelt sie von selbst und kommt ein Feind in Reichweite eines Sitzangriffs, setzt sie sich; 4 s still im Krebsstand ohne Feind im Aggro-Radius ebenfalls (`GOLEM_CRAB_IDLE_SIT_TIME`). Drehrate im Krebsgang wie im Sitzen; die Abklingzeiten der Sitzangriffe laufen beim Krabbeln weiter; für eine Einheit knapp außer Reichweite steht sie erst nach 3 s auf (`GOLEM_CRAB_PATIENCE`), und kommt eine feindliche Einheit in ihrem Aggro-Radius näher, steht sie von selbst gar nicht auf, auch nicht für ein Luftschiff (`Golem._foe_closing_in`, `GOLEM_CRAB_CLOSING_MIN`, Nutzermeldung 2026-11-19; befohlene Ziele weiter sofort) — ebenso, solange eine geworfene oder rollende feindliche Einheit in ihrem Aggro-Radius ist (seit 2026-11-20: ihr Rückstoß wirft Feinde aus der Reichweite, die gleich zurückkommen) und setzt sich erst, wenn das Ziel ein Stück in der Zone liegt (30 % der Sitzlänge tiefer, seit 2026-11-19, vorher 20 %; `GOLEM_CRAB_REACH_DEPTH`; seit 2026-11-20 auch bei Gebäuden — vorher setzte sie sich, sobald die Spitze der Beinschneise ein Gebäude berührte, `_crab_reaches_building_deep`). Debugansicht: Taste **G** zeigt die Sitzzonen eigener Golems auf dem Gelände (`Golem.debug_zone_outlines`); stehend und gebückt seit 2026-11-21 die Zonen der Standangriffe (`Golem.stand_zone_outlines`: Tritt-Schneisen beider Beine orange, Kreise von Handschlag und Trommeln türkis, Sprung violett, ab den Endboni die Reichweite des Luftschlags blau — dieselben Maße wie `_in_hit_zone`). Im Krebsgang krabbelt sie auch **rückwärts** (Kopf voran, gleich schnell), wenn das Drehung spart, zum Luftschiff immer mit dem Rücken voran; Zeppelinzone seit Runde 2: 2,2 m hinter der Mitte, Radius 0,8 m (4-m-Modell). Ist nichts erreichbar und keine Einheit und kein Luftschiff da, krabbelt sie zum nächsten Feindgebäude im Aggro-Radius. Vorrang im Sitzen: Einheiten in Reichweite > Luftschiff im Aggro-Radius > Gebäude und Fahrzeuge in Reichweite; liegt der Anflugpunkt zum Schiff über dem Rand, nimmt sie einen anderen rund um das Schiff (`_crab_ship_goal`). **Angriffswahl:** ein Gebäudetreffer zählt halb so viel wie derselbe Treffer gegen eine Einheit (`GOLEM_BUILDING_VALUE_SHARE`, Stand und Sitz). Werte `Balance.GOLEM_CRAB_*`. |
| **Dämonengolem** | **Zweiter Golem** (Zauber 14, Nutzervorgabe 2026-11-16, `scripts/units/demon_golem.gd`, erbt von `Golem`; die Ladung kostet **580** Mana (seit 2026-12-29, vorher 600), `SPELL_DEMON_GOLEM_CHARGE_COST` — anfangs ein Drittel weniger als der Golem mit 900; seit der Golem 800 kostet, 2026-11-18, fest 600; am 2026-12-11 kurz alle Golems +50, dann Golem und Dämon wieder 800 / 600): die Figur mit den **Jeansschuhen**, muskulöser und **25 % gedrungener** (bei gleicher Höhe breiter und tiefer, `DEMON_GOLEM_WIDTH_FACTOR`), eigenes Modell `models/units/golem_demon.glb` mit denselben 16 Clips (`grow` und `stomp` seit 2026-11-17 bei **allen drei Golems** in einer niedlichen Fassung: Schuhspitzen nach innen, graziles Strecken, Mädchensprung — Zeiten unverändert). Angriffe, Haltung, Zielwahl, Immunitäten, Konter, Stimme und der Abstand der Golems untereinander kommen unverändert vom Golem; `unit_kind()` bleibt `golem` (Zeile „Golems“ der Seitenleiste). **Anders:** **keine Stufen, keine Lebenszeit.** Er wird seit 2026-11-18 **mit seiner ersten Wachstumsstufe beschworen: 5 m, 520 LP** und allen Boni dieser Stufe (Leben, Heilung, Schaden, Ziele, Größe; `DEMON_GOLEM_START_STEPS`; die Stufen zählen weiter ab 2 m, Grundwert 500 LP, 2026-11-16, vorher 400) und wächst je **Wachstumsstufe um genau 3 m** (Nutzervorgabe 2026-11-17, vorher 1 m; kein Prozentwert); die Stufe kostet **4 Kills, alle 2 Stufen 2 mehr bis 62 m, danach alle 2 Stufen 2 weniger** (Nutzervorgabe 2026-11-18, `DemonGolem.kills_for_step`, `slow_step`; seit dem Start mit Stufe 1 um eine Stufe weitergerückt: die ersten beiden Stufen nach dem Beschwören (8 und 11 m) je 4, dann je 2 Stufen 6, 8 … 22 (Stufe 20–21), danach 20 … 2 (Stufe 40); 32 m nach 80, 62 m nach 260 Kills; vorher alle 2 Stufen einer mehr, 540 bis 120 m). **Mit 120 m zerfällt er** (40. Stufe, 478 Kills; lebend höchstens 119 m; vorher 150 m nach 1614 Kills). **Alles je Stufe ist seit 2026-11-17 verdreifacht** — bei 3 m je Stufe bleibt der Zuwachs **je Meter** wie vorher: je Stufe **+20 Lebensobergrenze, +0,5 LP/s Dauerheilung (2026-11-18, vorher +15 / +0,45), +2 Ziele** (Nutzervorgabe 2026-11-23, vorher +3; Grundzahl ab 3; Anteile je Angriff wie beim Golem; **ab 60 m nur noch +1 alle 2 Stufen**, 2026-11-18: 62 m 43, 80 m 46, 119 m 52 — vorher 63 / 66 / 72; der Genesisgolem rechnet weiter mit 3 je Dämonen-Stufe, `GENESIS_GOLEM_TARGETS_PER_DEMON_STEP`) und Schaden auf den **halben Startschaden des Golems plus Startbonus** (Handschlag +3, Tritt +2, Trommeln +3: 15,5 / 24,5 / 24): **Handschlag +2,25, Tritt +2,4, Trommeln +3,6** für alle drei Schläge zusammen (je Meter +0,75 / +0,8 / +1,2; das Trommeln 2026-11-16 von +1 auf +1,2 — mit +1 überholte der schnellere Handschlag es ab ~22 m je Einzelziel, und er trommelte nicht mehr) — Bruchteile zählen mit, gerundet wird beim Treffer (`damage_exact`). Trampel- und Sprungschaden aus der Höhe wie beim Golem. **Alles, was beim Golem an der Größe hängt, nimmt dieselbe Formel mit seiner Größe** (`size_factor()` = Höhe / `GOLEM_HEIGHT`): Reichweite, Länge der Schneise, Aufschlagpunkt, Tempo, Haltungswechsel, Drehrate, Katapult-Volltreffer — bei 80 m hat er die Reichweite des 80-m-Golems (34,5 m). Die **Flächen** (Radius von Handschlag und Trommeln, Breite der Schneise) wachsen **wie beim Golem nach Stufe 7, von Anfang an** (`area_exponent` = `GOLEM_GROWTH_AREA_EXPONENT`, `slam_exponent` = `DEMON_GOLEM_SLAM_EXPONENT`, fest auf dem Wert von vor der 80-m-Umstellung: je 3 % Körper 0,75 % bzw. 1,4 %); bei 4,7 m sind sie so groß wie die eines frischen Golems (2 m: Kreis 1,74 m, 80 m: 9,8 m). **Alles 15 % schneller als beim Golem gleicher Größe** (Nutzervorgabe 2026-11-17): Abklingzeit, Ausholzeit, Animationen und **Haltungswechsel** mal 0,85 (`DEMON_GOLEM_ATTACK_SPEEDUP`), **Drehrate** im Stand und im Sitzen mal 1,15 (`DEMON_GOLEM_TURN_SPEEDUP`, 2026-11-18), **Lauftempo** mal 1,15 (`DEMON_GOLEM_MOVE_SPEEDUP`; die frühere Untergrenze von 4 m/s ist entfallen — bei 2 m 2,6 m/s, bei 80 m 8,7 m/s); bei 80 m 2,55 statt 3 s Takt, über 80 m hinaus im selben Anstieg weiter (119 m: 3,08 s), unter 4,7 m zurück (2 m: 1,49 s). **Kill** (Nutzervorgabe 2026-11-17): er heilt die **Lebensobergrenze des Opfers**, die Hälfte (abgerundet) sofort, den Rest über 5 s, stapelbar (`kill_heal_for`; der Golem gibt sie über `_credit_kill(victim_hp)` mit, gelesen vor dem Schlag, `Golem.kill_hp_of`) — Brave 30 + 30, Techniker 32 + 33, ein 1378-LP-Golem 689 + 689; **ohne Lebenspunkte** (Gebäude, Fahrzeug, Belohnung der Ritualkammer) die alten 10 sofort und 15 über 5 s. **Jede Wachstumsstufe** heilt zusätzlich **90 LP sofort und 135 LP über 5 s** (`DEMON_GOLEM_GROWTH_HEAL*`, 2026-11-17 verdreifacht) (`_tick_kill_heal`). **Unterhalt:** wie jeder Golem (s. Golem), **8 % des Brutto-Manaeinkommens + 2 Mana je Sekunde** (seit 2026-11-18; vorher fest 5 Mana/s, 2026-11-16) — wie die Försterei ein Anspruch auf das laufende Einkommen vor dem Aufladen der Zauber; verdient der Stamm weniger, nimmt er das ganze Einkommen, ohne Schuld über seinen Tod hinaus. **Schwellen:** ab **20 m** schlägt er nach Luftschiffen, ab **30 m** (also mit der 32-m-Stufe) gilt das Riesenpaket des Golems (`is_giant()`): Boden einebnen, gerade Wege, Gebäude niedertrampeln, Fahrzeuge treffen. **Nie gehärtet** (`is_full_size()` immer falsch): voller Brand, doppelter Blitz und bis 80 Katapultschaden bleiben bis zum Ende. Untergrenze, solange er klein ist (Annahme, vom Nutzer nicht beanstandet): Aggro mindestens 8 m. Dafür fragt `Golem` seine Stufenschalter seit 2026-11-16 über `tramples()` / `is_giant()` / `has_lifetime()` und seine Statur über `model_file()` / `model_scale()` / `body_half_width()` ab. Werte aller Größen: `tests/diag_demon_golem_values.gd`. |
| **Genesisgolem** | **Dritter Golem** (Zauber 15, Nutzervorgabe 2026-11-17, `scripts/units/genesis_golem.gd`, erbt von `Golem`; Ladung **720** Mana (`SPELL_GENESIS_GOLEM_CHARGE_COST`, seit 2026-12-11 eigener Wert, bis 2026-12-29 650; vorher wie der Dämonengolem), 2 Ladungen, 10 m; Taste **Y**; seit 2026-11-21 auch bei der KI, die ihn als Hauswache daheim beschwört). Eigenes Modell `models/units/golem_genesis.glb` (seit 2026-11-17: die Figur mit den rosa Schuhen in Shorts und Top, Stammesfarbe als Raute auf der Brust), skaliert wie der Golem (10 % niedriger als breit). **Wächst nicht durch Kills** (sie werden nur gezählt, kein Heilen), sondern durch die **Braves seines Stammes**: jeder Brave, den eine Hütte erzeugt (`Hut._spawn_brave` → `GenesisGolem.credit_brave_to_tribe`), ist ein Erfahrungspunkt für **genau einen** lebenden Genesisgolem des Stammes — den mit den wenigsten Braves, bei Gleichstand den älteren (Nutzervorgabe 2026-11-22; vorher geteilt) — und **heilt ihn um 10 LP sofort und 10 LP über 5 s** (stapelbar, `GENESIS_GOLEM_BRAVE_HEAL*`; Nutzervorgabe 2026-12-11, vorher 15 + 15, davor 30 + 30; **Stufenheilung** (Nutzervorgabe 2026-12-11, `Balance.GOLEM_STAGE_HEAL`): jeder Stufenaufstieg heilt **100 LP sofort** zusätzlich zu den +40 der Obergrenze, nur bei Stufen aus Braves, nicht beim graduellen Holzwachstum; die Heilung über Zeit liegt seitdem in `Golem`, der Dämonengolem nutzt dieselbe). Start **5 m, 1000 LP, keine Lebenszeit**. **8 Stufen** für 10 / 12 / 14 / 17 / 20 / 23 / 27 / 31 Braves (zusammen 154; die neunte fiel 2026-11-17 weg, ihre Boni rückten eine Stufe vor), jede **+3,5 m** (`GENESIS_GOLEM_STAGE_HEIGHT`, 2026-11-17 von 5 über 4 auf 3,5 m), **+40 LP** (Obergrenze und Leben), **+2 LP/s** — Stufe 8 = 33 m, 1320 LP, 16 LP/s. **Aggroreichweite: die halbe der anderen Golems** gleicher Größe (`GenesisGolem.aggro_radius`, `GENESIS_GOLEM_AGGRO_SHARE`, 2026-11-17: 4 m × Größenfaktor, höchstens 30 m). **Werte:** Schaden des frisch beschworenen Dämonengolems (15,5 / 24,5 / 24), Reichweite, Flächen und Ziele des frischen Golems; mit der Größe steigen Schaden, Flächen, Reichweite, Zielzahl und Trampelschaden wie beim Dämonengolem, aber nur **2/3 so stark** (`combat_factor()`, `combat_metres()`, `combat_demon_steps()` = Meter / 3 m der Dämonen-Stufe: je Meter Handschlag +0,5, Tritt +0,53, Trommeln +0,8, Ziele +4/9 (seit 2026-11-23, `GENESIS_GOLEM_TARGETS_PER_DEMON_STEP` 2 statt 3, vorher +2/3; 33 m 17, 80 m 38, 100 m 47); Trampelschaden auf Stufe 8: 7). **Tempo wie der Golem gleicher Größe** (`Golem.speed_for_size`). Was am Körper hängt (Modell, Körperkreis für Trampeln/Sprung, Tempo, Takt, Drehrate, Haltungswechsel), folgt der echten Größe. **Trampeln ab Stufe 1** (seit 2026-11-23, vorher ab Stufe 4), seit 2026-12-12 auch Kollision mit Einheiten ignorieren (vorher ab Stufe 4, siehe „Durchmarschieren ab Stufe 1“). **Ab Stufe 4** (vorher 5): Luftschlag (Boden einebnen seit 2026-11-18 erst ab 30 m, also ab Stufe 8), Luftschlag; **ab 30 m (Stufe 8) trampelt er Gebäude und Bodenfahrzeuge nieder** wie der Gigant (seit 2026-11-23, `tramples_structures`, `GENESIS_GOLEM_STRUCTURE_TRAMPLE_HEIGHT`); **ab 30 m (Stufe 8) läuft er auch gerade Wege** mit derselben Klippenregel (Nutzervorgabe 2026-12-07, `walks_straight`, `GENESIS_GOLEM_STRAIGHT_HEIGHT`); das übrige Riesenpaket (Fahrzeuge mit Schlägen) nicht. **Ab 100 m gehärtet** wie der ausgewachsene Golem (Brand 5/s, einfacher Blitz, höchstens 40 je Katapulttreffer; `GENESIS_GOLEM_HARDEN_HEIGHT`, Nutzervorgabe 2026-11-22, vorher nie) — ohne dessen Leben-, Heilungs- und Schadensboni. **Holz:** Rechtsklick auf einen Baum oder **B**-Bereich (`TribeCommands.order_chop`/`order_chop_area`, `SelectionManager.selected_harvesters`) — er läuft hin und **fällt den Baum mit einem Schlag** (stehend Tritt, gebückt Handschlag, trifft dabei, was in der Fläche steht; `TreeManager.fell_tree`). **Beim Bereichsbefehl nutzt er Flächenangriffe** (2026-11-17, `_harvest_attack`): er nimmt den Schlag, der von seinem Standort die meisten Bäume des Auftrags je Sekunde fällt — Schneise des Tritts, Kreis des Handschlags oder des Trommelns —, und **alle Bäume des Auftrags in der Fläche fallen mit dem Schlag**; ein Schlag der anderen Haltung muss Bücken und Aufstehen mitbezahlen (er bückt sich also nur, wo der Bodenangriff deutlich mehr fällt als der Tritt), und solange er aus der gebückten Haltung fällt, bleibt er unten. Der Einzelbefehl bleibt beim einfachen Schlag und fällt nur den einen Baum und bekommt sein Holz **plus 50 %, abgerundet** (`harvest_yield`: 4 → 6). **Fällen ist eine Arbeit wie bei den Braves** (Nutzervorgabe 2026-11-26): solange er fällt, greift er keine Feinde von sich aus an, schlägt nicht zurück, jagt und schlägt keine Luftschiffe und läuft zum nächsten Baum im einfachen Marsch (`GenesisGolem._engage_on_sight`/`_maybe_retaliate`/`_tick_air_*`; vorher ging ein Kampf vor); **untätig (IDLE) wehrt er sich gegen jeden Angriff, den er erreichen kann**, auch weit außerhalb seiner halben Aggroreichweite (Nutzervorgabe 2026-12-12, Anlass: er stand und wurde von Katapulten und Luftschiffen beschossen; `GenesisGolem._retaliate_against_vehicle`): trifft ihn ein Bodenfahrzeug, greift er die nächste Besatzung an (das Fahrzeug selbst ist kein Ziel), trifft ihn ein Schuss vom Deck eines Luftschiffs, geht er auf das Luftschiff los (`order_attack_airship`), sobald er Luftschiffe schlagen kann (ab Stufe 4), vorher bleibt er stehen; **nach dem Fällen läuft er zur Tür des nächsten eigenen Gebäudes zurück** (`_return_home`, nicht wenn er schon dort ist — `GENESIS_GOLEM_HOME_RADIUS` — oder Shift-Befehle warten); jeder Befehl von außen beendet das Fällen. **Ab Stufe 7** (vorher 8) fällt er auch alles, was er beim Laufen zertrampelt. Das Holz trägt er bei sich; bis zu 5 davon liegen als **unsichtbarer Stapel vor seinem Körperrand** (`pile_spot()`, nicht anklickbar; seit 2026-11-17 nicht mehr gezeichnet — das Holz steht nur als Zahl im Besatzungsfeld) — dort holen es Braves wie von jedem Stapel (Bauholz, B-Befehl, Holzstationen saugen ihn an), er füllt nach. **Wird 30 s kein Holz genommen und kommt keins dazu**, verbraucht er **15 Holz/s** und wächst dabei um **1 %/s** (aufgezinst, `grow_by_wood`; seit 2026-11-18, vorher 2 %/s) bis **100 m** (2026-11-17, vorher 200 m); je Meter daraus **+20 LP** (Obergrenze und Leben; seit 2026-11-22, vorher 4, davor 3 und 2) und **+1 LP/s** (seit 2026-11-22, vorher 0,3, davor 0,15) — auf jeder Stufe. Die Stufen gehen dabei weiter (Leben und Heilung), die Höhe bleibt bei 100 m. Getragenes Holz ist beim Tod verloren, der Stapel bleibt liegen. **Holz aus Gebäuden (2026-11-17):** ein Gebäude, das er zerstört, bringt ihm **50 % seiner Baukosten** als Holz, abgerundet (`_strike_building`, `GenesisGolem.building_wood`, `GENESIS_GOLEM_BUILDING_WOOD_SHARE`; bei einer Baustelle zählt das gelieferte Holz, fertige Ausbaustufen einer Hütte zählen mit). **Holz aus Fahrzeugen (Nutzervorgabe 2026-12-07):** ein Fahrzeug, das er zerstört — Trampeln, Sitzen, Luftschlag oder Kopfstoß —, bringt ihm **50 % seiner Holzkosten**, abgerundet: Katapult 6 → 3, Feuerramme 3 → 1 (erst wenn sie abbrennt), Luftschiff 7 → 3 (`Golem._on_vehicle_wrecked`, `CrewedVehicle.build_wood`, `GenesisGolem.vehicle_wood`, `GENESIS_GOLEM_VEHICLE_WOOD_SHARE`; eigene Fahrzeuge nichts). Die Ritualkammer gibt ihm keine Kills. Mana-Unterhalt 5 % des Brutto-Einkommens + 2 Mana/s (s. Golem). Werte `Balance.GENESIS_GOLEM_*`, Tests `tests/test_genesis_golem.gd`. |

> **Fahrzeuge sind Geräte, keine Anhänger (2026-09-06):** Katapult, Feuerramme und
> Luftschiff zählen **nie** zur Bevölkerung, erzeugen kein Mana, belegen keinen
> Wohnraum und halten einen Stamm in der Siegprüfung nicht am Leben (Stamm mit nur
> noch einem Fahrzeug ist besiegt, der Reinkarnationsplatz versinkt). Die
> **Besatzung** zählt weiter wie jede Einheit. Einziger Schalter ist
> `Unit.counts_population` (auf Fahrzeugen `false`), ausgewertet in `Tribe.add_unit`/
> `remove_unit` (Zähler), `GameState.is_tribe_defeated` und
> `ReincarnationSite._tribe_has_no_followers`. Der Einheiten-Hardcap (unten) zählt
> Fahrzeuge dagegen bewusst mit.
>
> **Neutral-Status:** Ein Fahrzeug ohne **handlungsfähige** Besatzung ist **neutral**
> (`CrewedVehicle.is_neutral()`) — niemand an Bord in `State.CREW`: unbemannt, oder die
> ganze Crew sitzt in Bekehrung, paniert, brennt (**außer mit Feuerresistenz**, s.
> `_crew_serves`), rollt oder **kämpft einzeln zu Fuß** daneben. Neutral heißt: **kein Angriffsziel** für irgendwen (Auto-Zielwahl **und**
> Rechtsklick, alle Fahrzeugtypen — die alte Ausnahme „leerer Zeppelin bleibt
> beschießbar" ist weg; ein laufender Beschuss lässt das Ziel fallen), **inert** (fährt
> und feuert nicht, alle Befehle werden gelöscht) und **graue Flagge**. Zauber treffen
> es weiterhin. Ein neutrales Fahrzeug ist beim Anwaehlen ausserdem **stumm**
> (2026-09-07, `SelectionManager._selection_has_audible_unit`) — niemand an Bord kann
> antworten; eine daneben mitselektierte Einheit bringt den Ruf zurueck. Wieder bemannt
> wird es durch die Rückkehr der alten Crew an ihren Platz, eigenes Nachbesetzen oder
> Kapern. **Kapern** (`capturable_by`): Sobald
> **niemand an Bord** ist, darf jeder einsteigen — einlaufende Rekruten des Besitzers
> zählen nicht (Luftschiff-Regel „alle Plätze frei", gilt auch am Boden). Ist die Crew
> nur **außer Gefecht** (sitzt/paniert/kämpft), fällt das Bodenfahrzeug erst nach
> **10 s** Neutralität an den ersten fremden Einsteiger (`Balance.
> VEHICLE_NEUTRAL_TAKEOVER_TIME`); die alte Crew verliert dann ihre Plätze. Das
> **automatische** Nachbesetzen durch fremdes Militär ist strenger und wartet auch bei
> lediglich einlaufenden Besitzer-Rekruten auf den Timer.
>
> **Herrenlose Fahrzeuge sprengen sich nach 3 Minuten** (`CrewedVehicle.
> UNCREWED_LIFETIME` = 180 s, Schalter `destroys_when_uncrewed`): sobald die
> Crewliste **leer** ist — anlaufende Rekruten zählen mit und setzen den Zähler
> zurück — läuft die Uhr, danach zerplatzt das Fahrzeug. Das gilt seit
> 2026-09-10 **auch für das Luftschiff**, das sich vorher als einziger Typ davon
> ausgenommen hatte: ein leerer Zeppelin treibt weiter heim (`_tick_drift`),
> aber das ist eine Gnadenfrist und kein Freibrief. Der Zeppelin stirbt dabei
> über seine **eigene** `explode()` (Hüllentrümmer in der Luft) statt als
> Bodenwrack zu versinken.
>
> **Wrack zerfällt in Stücke (Nutzervorgabe 2026-12-07):** Wird ein Bodenfahrzeug an Land
> zerstört (ausgebrannt, Geländebruch, herrenlos, zertrampelt, Tornadospitze), zerlegt
> `VehicleWreck` sein echtes Modell: jedes Teil (Rad, Fahne, Wurfarm …) und der Rumpf in
> räumlichen Stücken fliegen als eigene Teile (`BuildingShards`), landen gekippt, liegen kurz
> und versinken. Die **Feuerramme fliegt auseinander** (`VehicleWreck.BLAST`: viele kleine
> Stücke, hoch und weit), das **Katapult zersplittert nur leicht** (`SPLINTER`: wenige große
> Stücke, fällt in sich zusammen). Ein ausgebranntes Katapult versinkt damit nicht mehr; im
> Wasser versinken Fahrzeuge weiter. Schalter je Fahrzeug: `CrewedVehicle.wreck_style()`.
> Auch das **Luftschiff** explodiert so wie die Feuerramme (`Airship.explode()`, Nutzervorgabe
> 2026-12-07): Ballon- und Gondelplatten fliegen in Reiseflughöhe auseinander und regnen ab;
> wegen des groben Modells mit größeren Stücken (`wreck_cell()` 0,7 m).
>
> **Feuerramme und Bolzenwerfer explodieren (Bolzenwerfer: Nutzervorgabe 2026-12-11):** Beide
> brennen in der letzten Stufe nicht ab, sondern explodieren sofort, wenn sie an Land zerstört
> werden — die Feuerramme beim letzten ihrer 3 Feuerleben, der Bolzenwerfer schon beim ersten
> Feuertreffer (Feuerzauber, Lava, Flammen, Blitz), dazu bei Geländebruch, Riesentritt und als
> herrenloses Fahrzeug. Schalter `CrewedVehicle.explodes_on_destruction()`; das Wrack fliegt dann
> immer als `VehicleWreck.BLAST` auseinander, und `CrewedVehicle._death_blast` trifft nach der
> Freigabe der Besatzung alles in einem Rechteck um den Rumpf, 3 m breit, 2 m nach vorn und 4 m
> nach hinten: Einheiten 30 HP und Rückstoß wie ein Feuerball, Gebäude eine Zerstörungsstufe,
> Bodenfahrzeuge einen Feuertreffer, ein tief stehendes Luftschiff einen Hüllentreffer. Auch die
> eigene Besatzung und eigene Einheiten im Feld werden getroffen. Beide nutzen dieselben Werte
> (`Balance.FIRERAM_DEATH_BLAST_DAMAGE`, `_FRONT`, `_BACK`, `_HALF_WIDTH`). Ertrinken und die
> Tornadospitze lösen keine Explosion aus. Das Katapult brennt weiter erst ab und zersplittert.

> **Eigenbeschuss halbiert (Nutzervorgabe 2026-12-12):** Geschosse treffen eigene Einheiten weiter,
> aber nur mit der Hälfte, aufgerundet (`Balance.FRIENDLY_PROJECTILE_DAMAGE_MULT` 0,5,
> `Unit.projectile_damage`): die Druckwelle des Katapults 15 statt 30, ein Bolzen 10 statt 20, ein
> Streifschuss 5 statt 10 (Stand 2026-12-12 abends; beim Festlegen galten Bolzen 15, Streifschuss 5). Der Flachschaden des Flammenstoßes der Feuerramme entfällt bei eigenen
> Leuten ganz (`FIRERAM_FRIENDLY_BURST_DAMAGE` 0). Feuer und Brand bleiben voll, ebenso die
> Explosion beim Zerstören. Anlass war das Balance-Labor: 3 Katapulte in einer 100er-Armee töteten
> je Gefecht 43 eigene Leute, 3 Bolzenwerfer 24, 3 Feuerrammen 32 (`plans/PROGRESS.md`).
>
> **Fahrzeugbesatzung wehrt sich nur gegen Nahkampf** (2026-09-09,
> `CrewedVehicle.crew_defends_melee_only`, ausgewertet in
> `Unit._maybe_retaliate`): Beschuss aus der Ferne zieht **niemanden** vom
> Fahrzeug. Vorher galt das nur für die Feuerramme — ein Nutzerreport aus der
> Debugschlacht zeigte, warum es für alle gelten muss: ein weit hinten
> stehendes Katapult verlor durch **einen** Feuerball auf ein Crewmitglied
> plötzlich 2–4 Mann, die quer über das Feld zum Schützen rannten. Jenseits der
> Leine (`SIEGE_CREW_LEASH`, 8 m) wird ein Mitglied nämlich **aus der Crew
> gelöscht** (`_prune_crew`) — mit ihm gehen Feuerrate, Technikerboni und unter
> `min_fire_crew` die Schussfähigkeit. **Nahkampf am Fahrzeug wird weiter
> beantwortet**; dieser Kampf bleibt mit `FLEE_MELEE_RANGE` (1,8 m) innerhalb
> der Leine. Luftschiff-Deckbesatzung wehrt sich ohnehin nie (`rides_airborne`).
>
> **Werkstatt-Bemannung:** Die Werkstatt rekrutiert **wiederholt** (jede Sekunde) bis zu
> zwei untätige eigene Braves im 12-m-Radius für das fertige Fahrzeug, solange es
> unbemannt am Ausgang steht — nicht mehr nur einmalig im Moment der Fertigstellung.

> **Bewegungsfreiheit großer Körper (Nutzervorgabe 2026-11-17, `CrewedVehicle.big_bodies_near` /
> `clearance` / `yield_offset`):** Golems, Katapulte und Feuerrammen am Boden, Luftschiffe unter
> sich. **Belegter Zielort:** liegt der Zielpunkt eines Marschs so nah an einem anderen großen
> Körper, dass er nicht hinpasst, endet der Marsch, sobald er bis auf Berührungsabstand plus
> eigenen Abstandsradius heran ist (`CrewedVehicle.blocked_goal_reached`,
> `VEHICLE_BLOCKED_ARRIVE_SHARE`; Golems: 2 Körperradien) — niemand wird vom Platz geschoben.
> **Ausweichen:** ein untätiges Fahrzeug **mit Fahrbesatzung** (`min_move_crew` aktiv) fährt einem
> marschierenden großen Körper quer zu dessen Kurs aus dem Weg (`_tick_yield`, Vorlauf 3 halbe
> Abstandsradien bzw. Körperradien des Läufers, 60 % des eigenen Tempos, nur auf Fahrzeugzellen;
> `BODY_YIELD_*`) — außer der Läufer will genau an seine Stelle. Ein unbemanntes Fahrzeug weicht
> nicht aus, es bleibt ein geparktes Hindernis im Fahrzeuggitter. Berührungsabstand: zwei Golems
> die Summe ihrer Körperradien, sonst der größere der beiden Abstandsradien (das Gleichgewicht der
> Abstandsregel im UnitManager).

> **Einheiten-Hardcap:** max. **1000 Einheiten pro Stamm** (`Balance.TRIBE_MAX_UNITS`,
> zusätzlich zum Bevölkerungslimit der Hütten). *(In Phase 10e von 1500 auf 1000
> korrigiert — der Code stand immer auf 1000; Nutzerentscheidung 2026-08-04.)*
> Der Cap zählt **alle** Einheiten, also auch Armee, Schamanin, Fahrzeuge und
> Hütten-Besatzung — als reine Zivilbevölkerung sind damit realistisch ~700
> erreichbar, nicht 1000.

**Steuerung:**
- **Rechtsklick** bewegt selektierte Einheiten (Standard-RTS-Selektion: Klick + Box-Select).
- **Wegpunkt-Routen:** Für Einheiten können Routen aus mehreren Wegpunkten festgelegt werden
  (Patrouillen oder einmalige Bewegungsabläufe).
- **Shift reiht Befehle ein (2026-11-26, `Unit.order_queue`/`queue_order`):** Shift+Rechtsklick auf Baum,
  Holzstapel, Gebäude oder Fahrzeug und das **B-Rechteck mit Shift** laufen erst, wenn die Einheit fertig ist
  (Route, Holzarbeit, die vorher eingereihten Befehle) — mehrere Shift-Befehle laufen nacheinander. Ein
  Shift-Bewegungsbefehl wartet ebenfalls hinter Arbeit oder einer vorhandenen Reihe. Warten weitere Befehle,
  fällt ein Einzel-Baumbefehl nur diesen Baum und ein Stapel wird abgeliefert statt gehalten. Jeder Befehl ohne
  Shift verwirft die Reihe. Sie wird nicht gespeichert.
  **Nur wer den Befehl ausführen kann, bekommt ihn eingereiht (Fehlerbehebung 2026-12-10):** Baum und Stapel
  gehen an Braves (Bäume auch an den Genesisgolem), Gebäude an Braves, ein Wachturm an Einheiten, die ihn
  besetzen können. Alle anderen bekommen einen normalen Shift-Wegpunkt am Klickpunkt. Kann es niemand, gilt
  der Klick als Wegpunkt (`SelectionManager._queue_route_action`). Vorher reihte ein Shift-Klick, der einen
  Baum traf, „Baum fällen“ auch bei einer Golemin ein. Danach landete jeder weitere Shift-Wegpunkt in ihrer
  unsichtbaren Befehlsreihe statt auf der angezeigten Route.
  **Das B-Rechteck endet, wo der sichtbare Boden endet (Fehlerbehebung 2026-12-10):** Die oberen Ecken werden
  entlang der Rechteckseiten abgetastet und vor der ersten Stelle abgeschnitten, an der Boden hinter einer
  Geländekante verschwindet (`SelectionManager._visible_far_corner`,
  `TribeCommands.ground_hidden_between`). Kleine Hügel zählen nicht: Geprüft wird die Sicht auf einen Punkt
  3 m über dem Boden. Vorher lagen die Ecken eines Rechtecks über eine Plateaukante hinweg weit unten auf der
  Rampe. Das Viereck deckte die unsichtbare Schräge mit ab, wurde größer als 80 m und auf diese Schräge
  zentriert gekürzt. Die Braves fällten dann ungesehene Bäume und ließen die auf dem Plateau stehen.
- **Auswahlrechteck Golems:** angewählt wird über die 3D-Körperbox (an der Kamera abgeschnitten, nur der Teil im
  Bild), nicht über die Sprite-Formel — sonst landeten Riesen unterhalb des Bildrands in jeder Auswahl.
- **Rally Points (Pflicht-Feature):** Für **alle Gebäude** – insbesondere Trainingshütten –
  müssen Sammelpunkte per UI oder Rechtsklick setzbar sein. Neu erzeugte/ausgebildete
  Einheiten laufen automatisch zum Rally Point.
  **Rechtsklick auf ein Gebäude setzt den Sammelpunkt in dessen Mitte** (Nutzervorgabe 2026-12-06,
  `SelectionManager.rally_point_for`): blinkt das angeklickte Gebäude, liegt der Punkt auf seiner
  Grundfläche (`Building.center_world()`). Ein Hütten-Sammelpunkt auf Kaserne, Tempel,
  Ausbildungshalle, Feuertempel oder Ritualkammer schickt die neuen Braves so wirklich in deren
  Schlange (`Building.rally_training_building`). Vorher galt der Terrain-Treffer. Der Strahl lief
  durch den 2,5 m hohen Klickkörper und traf bei einem Klick auf Dach oder hintere Hälfte den Boden
  **hinter** dem Gebäude. Das Gebäude blinkte zwar, die Braves blieben aber davor stehen. Ein Klick
  auf das selektierte Gebäude selbst setzt weiter den Terrain-Treffer. Verdeckt ein Hügel vor dem
  Gebäude den Klick, zählt ebenfalls der Boden.
  **Volle Schlange am Sammelpunkt (Fehlerbehebung 2026-12-10):** Nimmt die Schlange des Lagers den
  neuen Brave nicht mehr auf, läuft er trotzdem zum Sammelpunkt. Die Hütte bietet ihn dem Lager
  jede Sekunde erneut an, bis er sich anstellen kann (`Hut._rally_waiters`, `_tick_rally_waiters`).
  Vorher blieb er für immer untätig an der Hüttentür stehen. Bekommt er unterdessen einen anderen
  Befehl, fällt er aus der Warteliste. Die Liste wird nicht gespeichert.
  **Werkstätten schicken ein fertiges Fahrzeug an einen freien Platz (Fehlerbehebung 2026-12-10):**
  Steht am Abstellpunkt (`Workshop._dispatch_point`) schon ein Fahrzeug, sucht
  `_free_dispatch_point` in Ringen einen freien, befahrbaren Platz daneben. Bleibt das Fahrzeug
  trotzdem untätig auf dem Torplatz stehen, wird es nach einer Sekunde erneut losgeschickt. Vorher
  endete die Fahrt sofort am besetzten Ziel (`CrewedVehicle.blocked_goal_reached`). Das neue
  Fahrzeug blieb dann vor dem Tor stehen, `exit_blocked()` sperrte die Fertigung dauerhaft, und
  auch ein höheres Fahrzeuglimit half nicht.
- **Doppelklick auf ein eigenes Gebäude wählt alle Gebäude desselben Typs im Bild** (Nutzervorgabe
  2026-12-11, `SelectionManager._double_click_select_buildings` / `filter_buildings_of_type`), wie der
  Doppelklick auf eine Einheit. Gleicher Typ heißt gleiche Klasse: Hütten zählen unabhängig von der
  Ausbaustufe zusammen, Werkstatt, Feuerrammen-Werkstatt und Werft bleiben getrennt. Im Bild ist ein
  Gebäude, sobald ein Teil seiner Klickbox (`Building.pick_world_points()`) im Kameraausschnitt liegt.
  Das angeklickte Gebäude bleibt das Hauptgebäude für die Seitenleiste. Baustellen und fertige Gebäude
  werden getrennt gewählt: der Doppelklick auf ein fertiges Gebäude lässt Baustellen aus, der auf eine
  Baustelle wählt die Baustellen dieses Typs. Ein **Rechtsklick setzt danach den Sammelpunkt aller
  angewählten Gebäude zugleich** (`_set_rally`, wie schon bei den Typ-Tasten).
- **`Entf` reißt alle selektierten eigenen Gebäude ab** (Details in §5).
- **Ein expliziter Befehl holt eine Einheit aus einem Gebäude zurück:** Wer gerade
  ein feindliches Gebäude von innen demoliert (`State.RAID`, aus der Welt entfernt,
  nicht anklickbar), kommt bei Bewegungs-, Angriffs- oder Zauberbefehl am
  Gebäuderand wieder heraus und führt den Befehl aus (`Building.release_raider`,
  `Unit._leave_building_for_order`). Praktisch betrifft das die **Schamanin**, die
  über ihr Portrait auch im Gebäude anwählbar bleibt — alle anderen fallen beim
  Betreten aus der Selektion (`UnitManager.unit_left_world`). Die KI schickt ihren
  Demolierern bewusst keine Marschbefehle nach (`_marching_only`). Ebenso wenig Kämpfern mit gültigem
  Angriffsziel (2026-12-07): der alle 4 KI-Ticks erneuerte Angriffsmove brach sonst jeden Kampf ab.
- **Beim Platzieren selektierte Braves bauen automatisch mit** — kein zusätzlicher
  Rechtsklick nötig. Braves auf einer **anderen Insel** werden nicht mitgeschickt
  (sie könnten den Bauplatz nie erreichen).
- **`B` zieht ein Holzfäll-Rechteck** (`Shift+B` beauftragt alle Hütten): die Braves
  fällen jeden Baum darin und sammeln **auch die Holzstapel** im Rechteck ein — für
  diese Stapel gilt weiter die **automatische** Ablieferung (anders als beim
  Einzel-Rechtsklick, der Holz aufnimmt und *hält*). Wohin geliefert wird, hängt
  davon ab, wo der Stapel liegt:
  - **an einem eigenen Gebäude** (also bereits „abgeliefertes" Holz): in die
    **nächste Holzstation**. Gibt es keine, bleibt der Stapel liegen — ihn zum
    Gebäude zu tragen, an dem er schon liegt, wäre ein Weg im Kreis.
  - **frei im Gelände:** zum nächsten eigenen Gebäude, mit Vorrang für den größten
    offenen Bedarf (siehe §5) bzw. eine Holzstation in Reichweite.
  - Der **eigene Bestand einer Holzstation** ist nie Sammelziel, sonst würden zwei
    Stationen ihren Bestand endlos hin- und herschaffen.
  - **Was zählt (2026-11-26):** ein Baum oder Stapel, dessen **weißer Ring** ins Rechteck reicht
    (`ring_touch`). Ecken über dem Void bleiben, wo sie gezogen wurden; nur die Hülle wird auf die
    Scheibe beschnitten (`TribeCommands.crop_to_disc`) — vorher machte das radiale Klemmen die Kante
    am Kartenrand zur Sehne und Randbäume fehlten.

> **Bewegungsbefehle und Wasser (2026-11-15):** eine Fußeinheit bekommt nie ein Ziel im
> Wasser. `TribeCommands.order_move` prüft den Klickpunkt mit `land_point()`: ein Klick auf
> **offenes Wasser** schickt keine Fußeinheit los (Rückgabe 0, die UI spielt den
> Abgelehnt-Ton; Luftschiffe fliegen trotzdem), ein Klick **am Ufer** — an Land oder bis
> 1,5 m ins Wasser (`SHORE_SNAP`) — geht an Land, und jeder Formationsplatz, der im Wasser
> läge, wird auf das nächste Land gezogen (`_land_slot`): die Gruppe stellt sich **am Ufer
> entlang** auf. Wasser = Geländehöhe am Punkt ≤ `SEA_LEVEL` (der Mausstrahl trifft den
> Meeresgrund).
>
> **Wegfindung meidet Lava (Nutzervorgabe 2026-12-07):** Einheiten laufen nicht sehenden
> Auges in flüssige Lava, wenn es einen anderen Weg zum Ziel gibt. Jede flüssige Lava —
> Vulkanwelle (`LavaSurge`), Lavastrom/Erdbebenteppich (`LavaFlow`), Katapultpfütze
> (`LavaSurge`), brennender Krater (`VolcanoZone`) — meldet die Felder, die sie gerade
> verbrennt, plus `LAVA_PATH_MARGIN` (0,7 m) als **Gefahrenfelder** an
> (`NavGrid.replace_hazard_cells`, Referenzzähler, erkaltet/vergangen = wieder frei). Sie
> bleiben **begehbar**, kosten im A* (Einheiten-, Fahrzeug- und Worker-Gitter) aber das
> `LAVA_PATH_WEIGHT`-fache (20): ein Umweg bis 19 m je Meter Lava wird vorgezogen; ohne
> anderen Weg geht es notfalls geradewegs hindurch (Ziele hinter Lava bleiben erreichbar).
> **Wer schon läuft**, prüft beim nächsten Wegpunkt, ob neue Lava auf den nächsten
> `LAVA_AVOID_LOOKAHEAD` (8 m) seiner Route liegt, und plant dann neu
> (`Unit._avoid_hazard_ahead`, nur wenn sich `NavGrid.hazard_version` geändert hat;
> danach frühestens nach `LAVA_REPLAN_WAYPOINTS` = 3 Wegpunkten wieder). Flieger
> (`Unit.flies`) ignorieren Lava. Nicht abgedeckt: wer **steht** (Idle, Arbeit), weicht
> nicht von selbst aus.
>
> **Portrait der Schamanin:** zeigt für eine stehende Schamanin dasselbe Bild wie die Welt —
> Ruhepose, und die Idle-Animation nur dann, wenn sie in der Welt gerade läuft
> (`Sidebar._sync_portrait_rest` fragt `UnitRenderer.idle_frame` mit denselben Werten).
>
> **Ruhende Kämpfer im Kernel (Leistung, 2026-12-07):** Braves, Krieger und Feuerkrieger
> (`_idle_hold_ok()`), die ohne Auftrag, Buff-Arbeit, Brand, Rückstoß, Hypnose und bei voller
> Gesundheit stehen, parken bis zu `Unit.IDLE_HOLD_SPAN` (0,5 s; Kämpfer höchstens bis zur
> nächsten Feindsuche) im SoA-Hold `UnitManager.HOLD_IDLE` statt jeden Tick ihren Objekt-Tick
> zu laufen. Der Kernel verwirft den Hold, sobald der Zustand nicht mehr IDLE ist; Schaden,
> Hypnose und eingereihte Befehle wecken sofort (`_wake_idle_hold`), die abgelaufene Zeit wird
> auf Suchtimer und Kampfruhe gebucht (`_settle_idle_hold`). Verhalten unverändert, nur seltener
> gerechnet. **Hypnose sperrt seit 2026-12-11 JEDEN SoA-Hold** (`Unit._has_pending_buff_work`), nicht nur
> den Ruhe-Hold: `_tick_hypnosis` zählt nur im Objekt-Tick herunter, und eine hypnotisierte Einheit, die lief
> oder kämpfte, steckte 96–99 % der Ticks im Kernel — die Kontrolle hielt 12 bis 60 Minuten statt 30 s
> (gemessen mit `tests/diag_hypnosis_duration.gd`, Test `test_control_returns_on_time_while_walking_or_fighting`).
> Ebenfalls rein technisch: Gebäudesuche von Einheiten und Golem-Treffzonen über
> das Raster `BuildingManager.building_indices_near`/`building_indices_touching` (16 m),
> Wohnplatz-Summe je Stamm einmal pro Gebäudetick (`Tribe.begin_housing_cache`), Inselzählung
> im Navigationsgitter über Zeilenläufe (`NavGrid._ensure_islands`).
>
> **Wege über Wasser und Kampfpausen (2026-12-07, Inselreich-Belagerung):**
> - Ein **Angriffsmove auf eine andere Insel** endet für jede Fußeinheit an dem Punkt **ihrer
>   eigenen Insel**, der dem Ziel am nächsten liegt (`TribeCommands._shore_anchor`,
>   `NavGrid.nearest_cell_on_island`); die Formation wird dorthin verschoben. Vorher lief für
>   jede Einheit ein Teilweg-A*, der die ganze Heimatinsel absuchte. Ist die Brücke geschlagen,
>   geht der nächste Befehl bis ans Ziel.
> - **Wegsuche zu einer anderen Insel** (ohne Teilweg) gilt sofort als „unerreichbar“, ohne A*
>   (`Unit._plan_path_to`, `Unit._submit_path_request`; Inselvergleich wie `find_path` mit
>   eingerastetem Start und Ziel; bis zu 1 s alte Inselbeschriftung möglich).
> - Die **Kampf-Abklingzeiten** (unerreichbare Ziele `UNREACHABLE_TARGET_MS`, gescheiterte
>   Kampfwege `COMBAT_PATH_FAIL_COOLDOWN_MS`) zählen **Spielzeit** (`UnitManager.game_ms`),
>   nicht mehr die Wanduhr — sonst liefen sie bei niedriger Bildrate nach weniger Ticks ab, was
>   mehr Suchen je Tick und noch niedrigere Bildraten erzeugte.

### Durchmarschieren ab Stufe 1 (Nutzervorgabe 2026-12-12)

- **Alle Goleminnen** laufen ab ihrer ersten Stufe durch Einheiten hindurch (`ignores_unit_collision()`,
  `UnitManager.FLAG_NO_COLLISION`) und trampeln (`tramples()`): die Golemin ab Stufe 1, die Dämonengolemin ab
  der ersten Wachstumsstufe, mit der sie beschworen wird (also sofort), die Genesisgolemin ab Stufe 1. Die
  Schwelle steht in `Balance.GOLEM_TRAMPLE_STAGE` (1).
- Durchmarschieren und Trampeln sind seitdem ein Schalter: `Golem.ignores_unit_collision()` gibt `tramples()`
  zurück, Dämon und Genesis überschreiben nur noch `tramples()`. Vorher lief die Dämonengolemin erst ab 30 m
  (Riesenpaket) und die Genesisgolemin erst ab Stufe 4 durch Einheiten, obwohl beide schon trampelten. Luftschlag
  (Genesis ab Stufe 4, Dämon ab 20 m) und das Riesenpaket bleiben unverändert.
- Handbuch: das Durchmarschieren steht einmal in der Einleitung der Goleminnen als Eigenschaft aller, nicht
  mehr bei den einzelnen; der Satz, dass sich die Genesisgolemin untätig gegen jeden Angriff wehrt, ist
  entfallen (das tun alle).
- Prüfung: `tests/test_golem.gd`, `test_demon_golem.gd`, `test_genesis_golem.gd`
  (`test_walking_through_units_goes_with_trampling_from_level_one`, `test_summoned_he_walks_through_units`,
  `test_from_stage_one_he_walks_through_units`), `tests/test_handbook.gd`.

### Dämonengolemin mit Ballerinas (Nutzervorgabe 2026-12-25)

Schalter in den Optionen, „Dämonengolemin mit Ballerinas“, **aus** als Vorgabe (`GameSettings.demon_ballerina`, gespeichert in
`user://settings.cfg`, `display/demon_ballerina`). An: `models/units/golem_demon_ballerina.glb` mit der Sneaker-Ballerina an Füßen, Händen und
Kopf statt `golem_demon.glb` mit den Jeansschuhen.

- **Nur das Aussehen**, für alle Stämme gleich. Werte, Reichweiten, Flächen und Clipzeiten bleiben; allein die Schrittlängen der Clips gehören
  zum Modell (`WALK_CLIP_STRIDE_BALLERINA` 2,668 m, `CRAB_CLIP_STRIDE_BALLERINA` 1,033 m).
- Jede Dämonengolemin liest den Schalter einmal beim Erscheinen; wer schon steht, behält sein Modell. Ein geladener Spielstand zeigt, was
  gerade eingestellt ist.
- Prüfung: `tests/test_demon_golem.gd` (`test_the_ballerina_look_changes_only_the_model`), `tests/test_main_menu.gd`. Der Testrunner stellt den
  Schalter je Datei aus, damit die Einstellung des Spielers nicht mitspielt.

### Golem-Overdrive (Nutzervorgabe 2026-12-10; seit 2026-12-15 Gabe der Fuchsmagierin)

Seit 2026-12-15 (Nutzervorgabe) **kein Schalter mehr**, sondern eine Gabe der **Fuchsmagierin**: Der
Overdrive gilt für die Golems ihres Stammes (`Tribe.golem_overdrive`, `Golem.overdrive_active`), auch
während sie tot ist; die Golems anderer Stämme bleiben bei 80 m. Entfallen sind der Schalter in den
Optionen (`GameSettings.golem_overdrive`; der alte Schlüssel in `user://settings.cfg` wird beim nächsten
Speichern gelöscht), `MatchConfig.golem_overdrive` (alte Spielstände laden, der Eintrag wird übergangen)
und der Direktstart `-- overdrive` (stattdessen `-- shamans=fox_mage,…`). Vorher galt der Schalter für
alle Stämme einer Partie.

- **Nur die normale Golemin** (`Golem.overdrive_capable()`; Dämon und Genesis `false`).
- **Wachstum:** ab `GOLEM_OVERDRIVE_START_KILLS` (2000) Kills alle weiteren `GOLEM_OVERDRIVE_KILLS` (250)
  ein Overdrive-Schritt (`Golem.overdrive_steps_for_kills`; erster Schritt bei 2250; bis 2026-12-15 ab
  3000 alle 150), der Körper je
  Schritt `GOLEM_OVERDRIVE_GROWTH` (8 %, aufgezinst ab 80 m) größer, bis `GOLEM_OVERDRIVE_MAX_HEIGHT`
  (1 km) nach 33 Schritten = **10250 Kills** (vorher 7950). Die Schritte folgen aus den Kills; zwischen
  912 Kills (80 m) und 2250 wächst sie nicht. Das Panel der Golemin zeigt ab 80 m, wie viele Kills bis
  zum nächsten Wachstumsschub fehlen („noch N Kills bis zum Wachstumsschub (Overdrive k/33)“,
  `Golem.status_text`, seit 2026-12-15); ohne Overdrive steht dort ab 80 m nichts mehr.
- **Je Schritt flach:** +`GOLEM_OVERDRIVE_DAMAGE` (1) Schaden für jeden Angriff außer dem Trampeln,
  stehend wie sitzend (`overdrive_damage_bonus`; Trommeln +1 für alle drei Schläge zusammen; der
  Trampelschaden wächst weiter mit der Höhe, seit 2026-12-15 über `GOLEM_TRAMPLE_SLOW_HEIGHT` (200 m)
  nur noch mit `GOLEM_TRAMPLE_SLOW_SHARE` (halb so schnell, `Golem.trample_damage_for_height`): 200 m 75,
  1 km 225 statt 375), +`GOLEM_OVERDRIVE_TARGETS` (2) Ziele,
  +`GOLEM_OVERDRIVE_MAX_HP` (100) Lebensobergrenze, +`GOLEM_OVERDRIVE_REGEN` (6, seit 2026-12-15; vorher
  10) Leben/s. Bei 1 km: 5300 LP, 298 LP/s.
- **Aggro (Nutzervorgabe 2026-12-15):** Der Aggro-Radius deckt immer mindestens
  `GOLEM_AGGRO_MIN_REACH_SHARE` (3/4) der eigenen Angriffsreichweite ab, auch über `GOLEM_AGGRO_MAX`
  (60 m) hinaus (`Golem.aggro_radius`, ebenso die Dämonengolemin). Bis 80 m ändert das nichts
  (Reichweite 40 m); im Overdrive wächst er mit, bei 1 km rund 375 m statt 60 m.
- **Aggro der anderen gegen Goleminnen (Nutzervorgabe 2026-12-25):** Fußeinheiten und Feuerramme messen ihren
  Aggro-Radius zum **Rand des Zielkreises** (`Golem.target_radius`), wie schon ihre Angriffsreichweite, nicht mehr zur
  Mitte (`Unit._scan_for_enemy`, `UnitManager.big_enemy_indices`, `FireRam._nearest_enemy_unit`). Bei der Feuerramme gilt
  das auch für die Flammenreichweite: Sie hält 4 m vor dem Rand, und der Flammenkegel trifft eine feindliche Golemin,
  sobald er ihren Zielkreis berührt (`FlameBurst.apply`; ebenso der Feueratem der Drachenmaid). Eigene Goleminnen
  zählen für die Flammen weiter mit der Mitte, ebenso der tote Winkel vor der Düse.
- **Katapult und Luftschiff gegen Goleminnen (Nutzervorgabe 2026-12-25):** auch sie messen zum Rand des Zielkreises.
  Katapult: Suche, Verfolgung und Schuss (`SiegeEngine._nearest_enemy_unit`, `_bombard_unit`), der Zuschlag von 2 m je
  volle 10 m Golemhöhe bleibt und kommt obendrauf (16 m, bei 31 m Höhe 22 m, bei 80 m 32 m ab Rand); der Stein
  fliegt weiter auf die Mitte, die Mindestreichweite zählt zur Mitte. Luftschiff: Suche und Deckschüsse galten schon
  ab Rand, jetzt auch der Anflug auf Befehl mit einem Prediger an Bord (`Airship._golem_reach_extra`; dann ohne Zuschlag).
- **Dampfpanzer gegen Goleminnen (Nutzervorgabe 2026-12-25):** die Kanone reicht **1,5 m weiter je volle 10 m
  Golemhöhe** (`STEAM_TANK_CANNON_GOLEM_REACH_BONUS`, `SteamTank.fire_range_vs`), aufgeschlagen auf ihre 15 m ab
  Rand des Zielkreises: 31 m → 19,5 m, 80 m → 27 m; auch Zielsuche und Verfolgung wachsen mit. Bolzenwerfer
  Ausf. A und B haben keinen Bonus. **Fehler behoben:** Dampfpanzer und beide Bolzenwerfer hielten in Reichweite
  des Randes, prüften vor dem Schuss aber den Abstand zur Mitte und feuerten auf große Goleminnen (gemessen ab
  17 m) nie. Jetzt gilt auch dort der Rand.
- Was an der Größe hängt (Reichweite, Flächen, Lauftempo, Körperbox), wächst mit. Angriffstakt, Ausholen,
  Drehen stehend und sitzend, Haltungswechsel, Hinsetzen und Krebsgang-Wechsel nehmen die Höhe seit
  2026-12-21 höchstens mit **120 m** (`Golem.tempo_height()`, `Balance.GOLEM_TEMPO_MAX_HEIGHT`, für alle
  Goleminnen, siehe „Tempodeckel“ unten; vorher 80 m und nur im Overdrive): zwischen 80 und 120 m wird sie
  noch langsamer (Takt 3,0 → 3,64 s, Hinsetzen 4,9 → 6,0 s), darüber nicht mehr.

**Tempodeckel (Nutzervorgabe 2026-12-21).** Weil es viele Goleminnen über 80 m gibt, werden alle Zeiten, die
mit der Größe langsamer werden, bis `GOLEM_TEMPO_MAX_HEIGHT` (120 m) gerechnet und bleiben darüber stehen
(`Golem.tempo_height()` = min(Höhe, 120 m), `Golem.tempo_t()`): `strike_cooldown` (linear wie bisher, ab 80 m
weiter bis 3,64 s bei 120 m; davon hängen Abklingzeiten, Ausholen und Clipgeschwindigkeit ab),
`stance_switch_time` (2-s-Deckel wie bisher), `sit_switch_time` (bis 6,0 s), `crab_switch_time` (bis 2,0 s),
`turn_rate` (stehend bis 65°/s, sitzend 26,3°/s). Unter 80 m ändert sich nichts; das Lauftempo bleibt wie
bisher. Folgen: Dämonengolemin (`DemonGolem.strike_cooldown` rechnete ungedeckelt weiter: 120 m 3,09 s)
ist jetzt in jeder Größe genau 15 % schneller als die gleich große Golemin; die Genesisgolemin schlägt
bei 100 m mit 3,32 statt 3,0 s; die Overdrive-Golemin ist zwischen 80 und 120 m langsamer als zuvor.
`Golem.growth_t()` entfiel (nicht mehr benutzt).

**Stufenanzeige (Nutzervorgabe 2026-12-21, nur Anzeige).** Das Panel zeigt „Stufe x/max“ mit der aktuellen
Gesamtstufe x: Golemin `Golem.panel_stage()` = Stufe (0–7) + Wachstumsstufen + Overdrive-Schritte, max
(`panel_max_stage()`) **28** (80 m), mit dem Overdrive der Fuchsmagierin **61** (1 km); dahinter „noch N Kills
bis Stufe x+1“ (im Overdrive mit „(Overdrive)“). Die Werte und Kills je Stufe bleiben unverändert. Die
Dämonengolemin zeigt „Stufe x/40“ statt „Wachstumsstufe x/40“, die Genesisgolemin bleibt wie sie war.
- **Friendly Fire** ab `GOLEM_OVERDRIVE_FRIENDLY_FIRE_HEIGHT` (150 m, Schritt 9 = 160 m;
  `Golem.hits_friends()`): Stehangriffe (`_strike_friends`), Trampeln (`_trample_friends`, eigene
  Abklingliste `_trampled_friends`), Sitzfläche und Sitzangriffe (`GolemSitCombat._land_on_friends`)
  treffen auch eigene Einheiten, Bodenfahrzeuge und Gebäude im Bereich — außerhalb der Zielgrenze, ohne
  Wurf/Rollen, nie als Kill und ohne sich als Angreifer einzutragen. Eigene Golems bleiben verschont.
  Eigene Einheiten auf der Sitzfläche nahm sie schon vorher mit (ohne Kill).
- **Weltbruch und Unentschieden:** erreicht eine Golemin 1 km, meldet sie
  `Events.golem_overdrive_complete`; `Main` startet einmal einen `WorldBreak` (`scripts/core/world_break.gd`):
  die Kamera gleitet in 1,5 s auf die ganze Golemin hinaus (`CameraRig.glide_to`, 2000 m Abstand,
  `WorldBreak.EXPLODE_BOOM`/`CAMERA_OUT_TIME`); sobald sie dort ist und die Figur ihre volle Größe zeigt
  (höchstens `WORLD_BREAK_MAX_WAIT`), **explodiert die Golemin** (Nutzervorgabe 2026-12-10, sonst
  verdeckt ihr Körper den Riss): `Golem.explode_overdrive` zerlegt das Modell in der aktuellen Pose
  (`VehicleWreck.shatter` mit `bake_pose`) wie die Feuerramme (`BLAST`) in bis zu
  `GOLEM_OVERDRIVE_BURST_PIECES` Brocken (`GOLEM_OVERDRIVE_BURST_CELL` 0,2 Netzeinheiten, ≈ 60 Brocken),
  Würfe im Verhältnis zur Figur und um `GOLEM_OVERDRIVE_BURST_SLOWDOWN` (×3) langsamer
  (`BuildingShards.gravity`/`rest_time`/`max_time`, neben der Scheibe fallen sie ins All weiter,
  `fall_off_disc`); sie stirbt ohne Explosionsschaden, als niemandes Kill (`last_harm_tribe = -1`),
  Todeston `siege_death_burst`. `WORLD_BREAK_EXPLODE_DELAY` 3 s später gleitet die Kamera in 2 s zurück
  über die Scheibe (Abstand 0,6 × Durchmesser) und ein
  gezackter Riss sinkt quer durch die Mitte der Scheibe auf den Meeresgrund (`WorldBreak.rift_plan`,
  `TerrainMorph` wie beim Absinken, `WORLD_BREAK_HALF_WIDTH` 6 m + `WORLD_BREAK_FALLOFF` 8 m Rand, über
  `WORLD_BREAK_DURATION` 4 s; Gebäude darauf bersten, Einheiten ertrinken nach den üblichen Regeln),
  `WORLD_BREAK_END_DELAY` später `GameState.declare_draw()` → `match_ended(GameState.DRAW)` (-2), der
  Endbildschirm zeigt „Unentschieden“ mit „Die Golemin ist bei 1 km zerborsten — die Welt ist zerbrochen.“ Das Handbuch erklärt das bei der Fuchsmagierin.
- **Kamera:** Über die ferne Stufe hinaus zoomt sie in Schritten von ×1,4 bis 2500 m Abstand, die
  Sichtweite wächst mit (`CameraRig.enable_overdrive_zoom`, `Main.OVERDRIVE_CAMERA_MAX_BOOM`). Seit
  2026-12-15 (Nutzervorgabe) nur, **solange eine Golemin im Overdrive lebt und größer als 80 m ist** —
  gleich welchen Stammes, also auch die einer gegnerischen Fuchsmagierin. `Main._tick_overdrive_zoom`
  prüft das alle 0,5 s (`Golem.overdrive_giant_in`); fällt die Bedingung weg, gleitet die Ansicht in
  0,6 s auf die ferne Stufe zurück (`CameraRig.disable_overdrive_zoom`). Während des Weltbruchs führt
  `WorldBreak` die Kamera selbst. Sonst bleibt es bei 117 m.
- **Startmission, blaue Luftschiffwerft:** steht seit 2026-12-13 im Westen der blauen Basis
  (`Main._setup_chamber_blue`, Anker −14/+14). Vorher stand ihr Eingang etwa 11 m vor dem südlichen
  roten Wachturm (Feuerkrieger und Prediger, 12 m Reichweite): Die Techniker brannten an der Tür,
  ließen die Arbeit fallen, starben, und die Werft baute praktisch nichts (Nutzerbericht).
  Ein fertiges Fahrzeug wartet weiter am Ausgang auf Besatzung, bevor das nächste beginnt.
- **Startmission, rote Türme (Nutzervorgabe 2026-12-28):** Die beiden äußeren der drei roten Wachtürme sind verstärkte
  mit voller Besatzung (Norden: zwei Feuerkrieger am Bolzenwerfer, dazu ein Priester; Süden: drei Feuerkrieger), der
  mittlere bleibt ein normaler mit zwei Feuerkriegern (`Main._setup_chamber_red`).
- **Startmission:** seit 2026-12-10 abends ohne Golems (Nutzerwunsch; vorher standen dort zwei, mit Overdrive die
  große einen Schritt vor 1 km). Den Overdrive probiert man an einer selbst beschworenen Golemin.
- Bekannt: der Brandeffekt ist bei dieser Größe grob gepixelt; steht die Kamera in ihrem Körper, ist sie
  von innen nicht zu sehen. Die Brocken sind offene Schalen wie bei der Feuerramme. Verliert während der
  Sequenz ein Stamm seine letzte Einheit, gilt dieses Ergebnis vor dem Unentschieden.

### Engelsgolemin (Nutzervorgabe 2026-12-19, eigene Stufen seit 2026-12-21)

Die vierte Golemin: der Ballettgolem aus der Figuren-Werkstatt (Albino-Haut, rosa Anzug, Ballettschuhe an
Füßen, Händen und als Kopf; `assets/models/units/golem_angel.glb`, 33.225 Dreiecke, 24 Knochen, dieselben
Clipnamen wie die anderen). Klasse `AngelGolem extends Golem` (`scripts/units/angel_golem.gd`), Szene
`scenes/units/angel_golem.tscn`, Zauber 17 „Engelsgolemin beschwören" (`AngelGolemSpell`, Id `angel_golem`,
Taste **M**), im vollen Satz `Spell.create_player_set` wie Dämonen- und Genesisgolemin. Die KI beschwört sie
seit 2026-12-21 (§7 „Ausbaulinien der KI“).

Bis 2026-12-21 war sie eine normale Golemin mit 6 m Start und 1,31 Stufen Startbonus (835 LP, Wachstum durch
Kills bis 80 m). Seit 2026-12-21 (Nutzervorgabe) gilt:

- **Wachstum nur durch Opfer.** Jedes Opfer in einer Ritualkammer ihres Stammes zählt für **eine**
  Engelsgolemin (`RitualChamber.angel_for`: reihum nach dem Opferzähler des Stammes, in der Reihenfolge der
  Einheitenliste; mehrere teilen sich die Opfer) — **immer**, auch wenn die Kammer auf Mana steht, und
  zusätzlich zu dem, was die Opfer sonst bringen (je 2 Opfer ein Kill für eine andere Golemin oder Mana).
  Den Belohnungs-Kill bekommt sie nie (`RitualChamber.kill_targets` lässt sie aus).
  `AngelGolem.credit_sacrifice()`: +`ANGEL_GOLEM_SACRIFICE_HEAL` (10) LP sofort, +`ANGEL_GOLEM_SACRIFICE_LIFE`
  (7 s; Nutzervorgabe 2026-12-29, vorher 8 s, bis 2026-12-22 10 s) Lebenszeit. **Kills bringen ihr nichts** (Nutzervorgabe 2026-12-29, sie zählen nur in der Statistik; vorher 15 LP und 6 s je Kill).
- **31 Stufen** (`growth_steps` = Stufe, `level` bleibt 0; `sacrifices` zählt die Opfer). Stufe s kostet
  `ANGEL_GOLEM_SACRIFICES_FIRST` + `ANGEL_GOLEM_SACRIFICES_RISE` × (s − 1) = 10, 11, … 40 Opfer, zusammen
  **775** bis 140 m. Höhe (`height_for_stage`): 6 m × 1,15^s bis 60 m (Stufe 17), danach +10 m je Stufe bis
  80 m (Stufe 19) und ab da +5 m (`ANGEL_GOLEM_SLOW_GROWTH_M`) bis **140 m** (Stufe 31). Nutzervorgabe
  2026-12-22, sie war zu stark; vorher +10 m je Stufe bis 200 m. Leben, Heilung, Schaden und Ziele je Stufe
  sind gleich geblieben, kleiner sind Reichweite, Schlagflächen (im Endausbau halb so groß) und Trampelschaden
  (53 statt 75):

| Stufe | 0 | 1 | 4 | 7 | 10 | 12 | 14 | 16 | 17 | 19 | 21 | 24 | 27 | 31 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Höhe (m) | 6,0 | 6,9 | 10,5 | 16,0 | 24,3 | 32,1 | 42,5 | 56,1 | 60 | 80 | 90 | 105 | 120 | 140 |
| Opfer gesamt | 0 | 10 | 46 | 91 | 145 | 186 | 231 | 280 | 306 | 361 | 420 | 516 | 621 | 775 |

- **Leben** `ANGEL_GOLEM_HP` (1200) + `ANGEL_GOLEM_STAGE_HP` (60) je Stufe (140 m: 3060), **Heilung**
  `ANGEL_GOLEM_BASE_REGEN` (10) + `ANGEL_GOLEM_STAGE_REGEN` (3) LP/s je Stufe (140 m: 103), jeder Stufenaufstieg
  heilt `ANGEL_GOLEM_STAGE_HEAL` (200).
- **Lebenszeit** 180 s (`GOLEM_LIFETIME`), läuft **immer** ab (`has_lifetime` true).
- **Schaden** (Nutzervorgabe 2026-12-21): der Startgolemin (Handschlag 25, Tritt 45, Trommeln 42, Luftschlag 25)
  plus je Stufe `ANGEL_GOLEM_STAGE_DAMAGE` (+3, Trommeln +4), höchstens `ANGEL_GOLEM_MAX_DAMAGE`
  **70 / 100 / 110 / 70** (Handschlag und Luftschlag ab Stufe 15, Trommeln ab 17, Tritt ab 19 = 80 m).
  Trampeln = Höhe / 2,67 m, Sprung doppelt. **Sitzend** die Tabellenwerte für 30 m plus das Wachstum der
  Stufen, die bei mindestens 30 m beginnen (ab Stufe 13, `AngelGolem.sit_steps`), wie bei Dämonen- und
  Genesisgolemin, nie mehr als bis zur Obergrenze im Stand (+45 / +55 / +68 / +45).
- **Ziele** (Nutzervorgabe 2026-12-21): 5 + `ANGEL_GOLEM_STAGE_TARGETS` (2) je Stufe, 67 bei 140 m (Sprung 134).
- **Schlagflächen** (Nutzervorgabe 2026-12-21): Radius und Breite `ANGEL_GOLEM_AREA_FACTOR` (×0,85) der
  **gleich großen Golemin**, in jeder Größe, im Stand (`reach_factor`, `slam_scale`) und im Sitzen
  (`sit_area_factor`); getroffene Fläche ~28 % kleiner. Unter 30 m folgt sie dabei der Kurve der Golemin über
  die Höhe (`AngelGolem.golemin_reach_for_size`, `golemin_slam_for_size`: bis 16,9 m wie deren Stufen, danach
  wie deren Wachstumsschritte), ab 30 m dem Körper. Trampel- und Sprungkreis bleiben am Körper.

| Stufe | 0 | 1 | 4 | 7 | 10 | 12 | 14 | 15 | 17 | 19 | 21 | 24 | 27 | 31 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Höhe (m) | 6,0 | 6,9 | 10,5 | 16,0 | 24,3 | 32,1 | 42,5 | 48,8 | 60 | 80 | 90 | 105 | 120 | 140 |
| Hand / Tritt / Trommeln / Luft | 25/45/42/25 | 28/48/46/28 | 37/57/58/37 | 46/66/70/46 | 55/75/82/55 | 61/81/90/61 | 67/87/98/67 | 70/90/102/70 | 70/96/110/70 | 70/100/110/70 | ← | ← | ← | ← |
| Ziele | 5 | 7 | 13 | 19 | 25 | 29 | 33 | 35 | 39 | 43 | 47 | 53 | 59 | 67 |
| Flächenmaß Golemin → Engel (×0,85) | 1,13 → 0,96 | 1,22 → 1,04 | 1,52 → 1,29 | 1,89 → 1,61 | 2,13 → 1,81 | 2,33 → 1,98 | 3,08 → 2,62 | 3,55 → 3,02 | 4,36 → 3,71 | 5,81 → 4,94 | 6,54 → 5,56 | 7,63 → 6,48 | 8,72 → 7,41 | 10,17 → 8,65 |

- Trampelt und läuft durch Einheiten ab dem Beschwören; **Riesenpaket** der Golemin (Gebäude und Fahrzeuge
  zertrampeln, gerade Wege, Einebnen) ab `ANGEL_GOLEM_GIANT_HEIGHT` (30 m, Stufe 12), Sitzen ab 30 m wie alle;
  **gehärtet** (Brand ≤ 5/s, einfacher Blitz, Katapult ≤ 40) ab `ANGEL_GOLEM_HARDENED_HEIGHT` (60 m, Stufe 17)
  über den neuen Schalter `Golem.is_hardened()` (Standard `is_full_size()`), ohne die Ausgewachsen-Boni;
  Luftschlag ab der Höhe der Golemin auf Stufe 6 (14,1 m, bei ihr Stufe 7). Kein Overdrive.
- **20 % schneller in jeder Größe** (`ANGEL_GOLEM_MOVE_SPEEDUP`): Lauftempo und Drehrate × 1,2, Haltungswechsel,
  Hinsetzen/Aufstehen und Krebsgang-Wechsel × 0,8 der Zeit der gleich großen Golemin (mit dem Tempodeckel
  bei 120 m gilt das auch bei 140 m: Haltungswechsel 1,6 statt 2,0 s, Hinsetzen 4,8 statt 6,0 s). Angriffstakt
  wie die gleich große Golemin, außer dem Sprung. Lauftempo 4,7 m/s am Start, 9,5 m/s bei 140 m.
- **Sprung** (Nutzervorgabe 2026-12-29; vorher sprang sie bis etwa 20 m fast nie, weil sich neben ihrem schnellen
  Bücken der Sprung als Weg nach unten kaum lohnte): Abklingzeit und Clip × `ANGEL_GOLEM_STOMP_COOLDOWN_FACTOR`
  (0,8) der gleich großen Golemin, Schaden unverändert. **Keine Mindestzeit** zwischen zwei Haltungswechseln
  (`AngelGolem.stance_settled()` immer wahr, `GOLEM_STANCE_MIN_TIME` gilt für sie nicht). Sie springt weiter nur aus
  dem Stand, **richtet sich dafür aber aus der gebückten Haltung auf** (`rises_to_stomp()`, `Golem.may_plan_stomp()`),
  wenn der Plan samt ganzer Aufstehzeit der beste ist (`stomp_plan_value()`), auch direkt nach einem Sprung.
- **Kosten:** `SPELL_ANGEL_GOLEM_CHARGE_COST` **1000 Mana**, 1 Ladung, 10 m; Unterhalt
  `ANGEL_GOLEM_MANA_UPKEEP_SHARE` (10 %) des Einkommens + `ANGEL_GOLEM_MANA_UPKEEP_FLAT` (4 Mana/s)
  (`Golem.mana_upkeep_flat()` neu).
- Panel: „Engelsgolemin   Stufe x/31   noch N Opfer bis Stufe x+1“, Zeile 4 „Lebenszeit … Opfer: n“.
- Spielstand: `angel_sacrifices` (Stufe über `growth_steps`). Katapult-Abfrage (`SiegeShot._shockwave`)
  berücksichtigt ihren größten Körper (`AngelGolem.max_body_radius`).
- Offen: weiter hinauszoomen über 80 m (heute nur im Overdrive, `Golem.overdrive_giant_in`).

### Kollisionsabstand der Fahrzeuge (Nutzervorgabe 2026-12-12)

`Unit.vehicle_separation` ist der Mittenabstand, bei dem sich zwei Fahrzeuge berühren; Fußeinheiten weichen
ab der Hälfte aus (`CrewedVehicle.body_radius`). Kleinere Kollisionsfläche für die Bodenfahrzeuge:
Bolzenwerfer 3,0 → 2,0 m (`Balance.FLAK_SEPARATION`), Feuerramme 3,0 → 2,5 m (`FIRERAM_SEPARATION`), Katapult
3,2 → 2,8 m (`SIEGE_SEPARATION`). Luftschiffe bleiben bei 2,0 m (`AIRSHIP_SEPARATION`). Klickfläche und
Auswahlring sind unverändert. Prüfung: `tests/test_flak.gd`.

### Fahrzeuge als Angriffsziel (Nutzervorgabe 2026-12-11)
- Ein Rechtsklick auf ein **bemanntes feindliches Bodenfahrzeug** ist ein Angriffsbefehl
  (`SelectionManager._enemy_vehicle_under_cursor`, vorher nur Luftschiffe; `TribeCommands.order_attack`).
- **Katapult und Feuerramme** nehmen das Fahrzeug selbst ins Ziel und halten drauf
  (`_may_target_vehicle`); das Katapult wie bisher auch ein Luftschiff.
- **Der Bolzenwerfer** kann das Fahrzeug nicht beschießen: Sie nimmt das nächste Besatzungsmitglied und danach
  das nächste, bis niemand mehr an Bord ist (`CrossbowFlak.order_attack`, `_focus_next_crew`,
  `CrewedVehicle.nearest_crew_target`).
- **Fußeinheiten** gehen ebenfalls auf die nächste Besatzung, das Fahrzeug selbst bleibt unangreifbar.
- **Luftschiffe** greifen weder Feuerramme noch Bolzenwerfer an, weder den Rumpf noch die Deckbesatzung.

### Befohlenes Gebäude hat Vorrang (Bugfix 2026-12-11)
- Ein **Angriffsbefehl auf ein Gebäude** wird von Katapult, Feuerramme und Bolzenwerfer befolgt, bis das
  Gebäude fällt oder ein neuer Befehl kommt. Feindliche Einheiten in Reichweite lenken das Fahrzeug nicht
  mehr ab. Vorher wechselte es bei jeder Zielsuche auf eine Einheit in der Nähe und beschoss die Einheiten
  rund um das Gebäude statt das Gebäude selbst.
- Ein **selbst gewähltes** Gebäude (Leerlauf, Angriffsmarsch) gibt wie bisher nach, sobald eine Einheit in
  Reichweite kommt: Einheiten gehen vor Gebäuden.
- Code: `CrewedVehicle._building_ordered` (gesetzt in `_set_building_target` ohne `keep_route`, also nur
  über `order_attack_building`), abgefragt über `_building_yields_to_units()` im `_tick_attack` der drei
  Fahrzeuge.
- **Luftschiff:** Die Feuerkrieger an Deck beschießen das befohlene Gebäude schon vorher zuerst, solange es
  in Reichweite ist, auch wenn Einheiten näher stehen (`Airship._tick_deck_firewarrior`). Getestet in
  `test_airship.gd` (`test_deck_firewarriors_keep_to_the_ordered_building`).

### Luftschiff: Angriff im Flug (Nutzervorgabe 2026-12-20)
- Die **Feuerkrieger an Deck** werfen jetzt auch, während das Luftschiff fliegt, nicht mehr nur im Stand.
  Ziele, Reichweite (8 + 3 m) und Nachladezeit bleiben wie bisher; die Reihenfolge ist weiter: befohlene
  Einheit, befohlenes Gebäude, sonst freies Feuer auf Einheiten, zuletzt Gebäude in Reichweite.
- Ein **normaler Flugbefehl** hält dafür nicht an: das Schiff fliegt weiter und die Feuerkrieger
  beschießen, was unterwegs in Reichweite kommt. Der **Angriffsmarsch** hält wie bisher an, sobald ein Ziel in
  Reichweite ist.
- **Prediger** an Deck bekehren weiter nur, solange das Schiff steht (die Bekehrung ist ein Kanal, der beim
  Losfliegen abbricht). Die **Schamanin** hält das Schiff zum Zaubern wie bisher an (`halt_for_deck_cast`).
- Code: `Airship._tick_deck_combat` (Prediger nur bei `state != MOVE`). Test:
  `test_airship.gd`, `test_deck_firewarrior_fires_while_flying_preacher_does_not_convert`.
- Für die **Dampfpanzer** (Paket 3) gilt später dasselbe Prinzip, dort schießt aber das Fahrzeug selbst
  im Fahren.

### Bolzenwerfer (Nutzervorgabe 2026-12-11)
Schnellfeuer-Armbrust auf Rädern (`CrossbowFlak`, `FlakBolt`, Werte `Balance.FLAK_*`). Hieß bis
2026-12-11 abends „Armbrust-Flak“; die Code-Bezeichner bleiben `flak`.
- **Bau:** in der Luftschiffwerft (Kombiwerft, §5), **5 Holz**, 60 Arbeiter-Sekunden, Limit je Stamm
  `Tribe.max_flaks` (Standard 3).
- Die Startmission stellt dem Spieler weiterhin einen voll besetzten Bolzenwerfer hin (dazu eine beim roten
  Gegner), die Debug-Schlacht je Seite zwei.
- **Zerstörung** (Nutzervorgabe 2026-12-11): explodiert sofort wie die Feuerramme, ohne vorher zu
  brennen, mit demselben Schaden (`CrossbowFlak.explodes_on_destruction()`, siehe „Feuerramme und
  Bolzenwerfer explodieren“ oben).
- **Sounds** (Nutzervorgabe 2026-12-11): eigene Slots `flak_fire` (Schuss, `CrossbowFlak._fire`) und
  `flak_hit` (ein Sound je Bolzen beim ersten Treffer, `FlakBolt._emit_hit`). Fehlt die Datei, klingen
  wie bisher die Kampfsounds `throw` bzw. `punch`. Seit 2026-12-12 dazu `flak_reload`
  (`CrossbowFlak._play_reload_sound`): startet mit dem Nachladen, sobald das Magazin leer ist; das
  stille Auffüllen in einer Feuerpause hat keinen Sound; ohne Datei stumm. Ebenfalls seit 2026-12-12
  `flak_reload_done`, wenn das Nachladen fertig und das Magazin wieder voll ist (gleiche Regeln). Brand und Zerstörung teilt er mit Katapult und
  Feuerramme (`siege_burning`, `siege_death_burn`, `siege_death_burst`). Liste: `assets/README.md`, Audio.
- **Modell und Animationen** (Nutzervorgabe 2026-12-11 nachts, seit 2026-12-12 mit Drehturm): eine
  dicke Armbrust mit Dampfmaschine; Holz wie bei Feuerramme und Gebäuden.
  `assets/models/units/crossbow_flak.glb` aus `tools/fahrzeuge/bolzenwerfer_turm_bauen.py`, bewegt
  von `FlakRig` (`scripts/units/flak_rig.gd`, aufgerufen aus `CrossbowFlak._pose_rig`); alles reine
  Optik außer dem Schwenken des Turms (siehe „Drehturm“ unten). Das alte Modell ohne Turm
  (`bolzenwerfer_bauen.py`) schreibt nur noch nach `tools/fahrzeuge/ausgang_alt/`.
  - **Fahren:** Räder rollen; die Dampfmaschine läuft, sobald jemand das Fahrzeug bedient
    (Leerlauf `ENGINE_IDLE`, Fahrt `ENGINE_DRIVE`, Spannen `ENGINE_FIRE`), je Schwungradumdrehung
    eine Dampfwolke aus dem Schlot. Unbemannt steht sie.
  - **Verankern:** zwei Stützbeine vorn und ein Erdsporn hinten klappen mit `deploy_fraction()` aus.
  - **Feuern:** die Kurbel in der linken Turmwange dreht je Schuss einmal (Dauer =
    Schussintervall). Die Sehne schnellt vor bis an die Klaue des Spannschiebers; das sichtbare
    Pleuel schiebt den Schieber zurück, seine Klaue drückt die Sehne in die Kerbe (bei 48 % des
    Zyklus, `FlakRig._phase_rear`), dann läuft der Schieber wieder vor. Bei 90 % liegt der nächste
    Bolzen in der Rinne. Turmscheibe, Riemen und Riemenscheibe laufen mit (Turmscheibe 3 Umdrehungen
    je Schuss).
  - **Nachladen:** das Magazin klappt hoch, der Bolzenstapel füllt sich, es klappt zu. Die
    Stapelhöhe zeigt sonst den Munitionsstand.
  - Fehlt die Modelldatei, erscheint der alte Platzhalter aus Grundkörpern.
  - **Riemen hell** (Nutzervorgabe 2026-12-12): Rohhaut statt dunklem Leder, damit er sich vom
    Holz abhebt (`tex_riemen` im Bauskript).
  - **Drehturm** (Nutzervorgabe 2026-12-12, seit demselben Tag im Spiel): Vorher drehte sich im
    Stand der ganze Wagen sehr schnell, das wirkte unruhig und passte nicht zum Verankern. Jetzt
    schwenkt nur die Armbrust auf einem Turm vorn (Achse 0,62 m vor der Wagenmitte), 200° nach vorn
    (±100°); Wagen, Stützen und Maschine bleiben stehen. Der Riemen treibt die Turmscheibe hinter dem
    Turm, Winkelgetriebe und Schnecke führen durch die Turmachse (nicht sichtbar). Die Kurbel sitzt
    in der linken Turmwange, das Pleuel ist außen sichtbar und **schiebt** (Ruhelage: Schieber vorn,
    Sehne in der Kerbe). Spannweg 0,25 m statt 0,46 m. Spiellogik unter „Abstellen/Aufnehmen“.
- **Besatzung** bis 4, 1 zum Fahren, 2 zum Feuern. **Tempo 3,5 m/s**, langsamer als ein Brave (bis
  2026-12-11 abends 4,0 m/s).
- **Techniker:** Der erste gibt die Boni wie auf der Feuerramme, also +33 % Tempo und für die Techniker
  an Bord Feuer-, Panik- und Bekehrungsresistenz. Jeder weitere verkürzt das Nachladen um 20 % und
  erhöht die Feuerrate um 15 %, beides additiv (4 Techniker: Nachladen 1,6 s, Feuerrate +45 %). Der
  Technikerabzug wirkt zusätzlich zum Besatzungsfaktor beim Nachladen. Der erste Techniker bringt
  außerdem **+1 m Reichweite** (Nutzervorgabe 2026-12-12, `FLAK_TECH_RANGE_BONUS`,
  `CrossbowFlak.fire_range()` / `bolt_range()`, auch im Reichweitenring): er schießt bis 15 m und der
  Bolzen fliegt 15 m; das Heranrücken auf 12 m bleibt, weitere Techniker bringen keine Reichweite.
  Auf-/Abbau blieben dabei 0,5 s. Bis 2026-12-11 abends galten Nachladen 3 s und Auf-/Abbau 0,3 s ohne
  Tempobonus.
- **Abstellen/Aufnehmen:** Zum Feuern wird er abgestellt (**1 s**, `FLAK_DEPLOY_TIME`, Nutzervorgabe
  2026-12-12, vorher 0,5 s), zum Fahren aufgenommen (0,5 s, `FLAK_PACK_TIME`), und zwar von selbst: Ein Fahrbefehl baut erst ab, ein Ziel in Reichweite baut auf. Aufgenommen dreht
  der Wagen mit 2 rad/s wie die übrigen Fahrzeuge (`FLAK_TURN_RATE`).
- **Drehturm** (Nutzervorgabe 2026-12-12; bis dahin drehte der ganze Wagen abgestellt mit 8 rad/s,
  `FLAK_TURN_RATE_DEPLOYED`): Beim Abstellen, abgestellt und beim Aufnehmen bleibt der Wagen stehen
  (`CrossbowFlak._heading`); nur der Turm schwenkt auf das Ziel, bis **±100°** (`FLAK_TURRET_ARC`)
  mit **5 rad/s** (`FLAK_TURRET_TURN_RATE`; am selben Tag erst 3, dann 6 rad/s, dann auf Nutzervorgabe 5;
  `CrossbowFlak._turret_yaw`, `turret_heading()`).
  Der Turm zielt von seiner eigenen Achse aus (`_turret_aim`, gemerkt in `_face_point`), der Bolzen
  startet vor dem Turm (`_muzzle_along`: Turmachse `TURRET_PIVOT_OFFSET` 0,62 m vor der Mitte, Mündung
  1 m vor der Mitte bei geradem Turm).
  **Schwenkfeuer** (Nutzervorgabe 2026-12-12): Der Bolzen fliegt entlang der Armbrust, nicht auf den
  Zielpunkt. Gefeuert wird, sobald diese Linie höchstens `FLAK_SWING_FIRE_OFFSET` (= Streifschussradius,
  seit 2026-12-12 abends 0,7 m, vorher 0,6 m; Nutzervorgabe: schon ein Streifschuss reicht; zuerst am
  selben Tag der Volltrefferradius 0,4 m) flach am Zielpunkt bzw. Vorhaltepunkt vorbeigeht (`_aimed_at`, `swing_miss`). Auf kurze
  Entfernung feuert er dadurch schon früher im Schwenk (5 m: ~6,9°), auf weite erst genauer
  ausgerichtet (14 m: ~2,5°). Vorher galt eine feste Toleranz von 0,08 rad und der Bolzen flog genau
  auf den Zielpunkt. Der Vorhalt rechnet ab der Mündung. `FLAK_AIM_TOLERANCE` gilt nur noch für das
  Ausrichten des Wagens auf ein Ziel außerhalb des Bogens. Liegt ein Ziel außerhalb des Bogens (`_frame_allows`), nimmt er
  die Stützen auf, dreht den Wagen, bis er auf das Ziel zeigt, und stellt wieder ab. Beim Aufnehmen
  und aufgenommen schwenkt der Turm zurück nach vorn. Die Besatzung steht 0,3 m weiter hinten als
  auf den übrigen Fahrzeugen (`CrewedVehicle.crew_rank_shift`), außerhalb des Schwenkkreises der
  Wurfarme (Radius ~1 m um die Turmachse).
- **Schalter „Verankern“** (Nutzervorgabe 2026-12-12, wie „Stationär“ der Golemin;
  `CrossbowFlak.anchor_held`, `set_anchor_held`, `TribeCommands.set_flak_anchored`,
  `SelectionManager.toggle_flak_anchor`, Knopf „Verankern: an/aus“ im Besatzungsreiter): An stellt
  er sich ab, auch ohne Ziel, und bleibt verankert, bis man den Schalter ausschaltet. Er fährt dann
  nicht, Fahrbefehle werden ignoriert, und der Wagen dreht nicht; er nimmt nur Ziele, die der Turm
  von seinem Platz aus erreicht (±100° und Reichweite), auch beim Nachzielen nach einem verlorenen
  Ziel (`_accepts_scanned_building`; bis 2026-12-12 prüfte nur die automatische Suche Gebäude, sodass
  er sich danach ein unerreichbares Gebäude nehmen konnte). Ein automatisches Ziel, das den Bereich
  verlässt, gibt er auf; ein befohlenes behält er, schießt aber erst, wenn es wieder erreichbar ist.
  Der Schalter gilt nur, solange seine eigene Besatzung ihn bedient (mindestens ein aktives Mitglied,
  nicht neutral); ohne sie geht er von selbst aus und lässt sich nicht einschalten. Ausgeschaltet
  bleibt er stehen und nimmt mit dem nächsten Fahrbefehl auf. Der Spielstand speichert den Schalter.
  Mehrere eigene Bolzenwerfer (und nichts anderes) angewählt: der Besatzungsreiter öffnet sich als
  Gruppe („N Bolzenwerfer“, nur der Schalter, keine Plätze und kein Technikertausch; Nutzermeldung
  2026-12-12). Der Knopf zeigt „an“, wenn alle verankert sind, sonst „aus“ oder „teils (k/N)“. Ein Klick
  löst alle, wenn alle verankert sind, und verankert sonst alle mit eigener Besatzung.
- **Feuer:** 160 Schuss/min (`Balance.FLAK_SHOT_INTERVAL`, Nutzervorgabe 2026-12-12; vorher 150, bis 2026-12-11 abends 180), unabhängig von der Besatzung. Reichweite
  **14 m** (bis 2026-12-11 abends 13 m). Vorhalt wie beim Katapult (gerader Flug mit 40 m/s).
  Mindestabstand **0,5 m ab der Turmachse** (`FLAK_MIN_RANGE`, `CrossbowFlak.too_close`; Nutzervorgabe
  2026-12-12, vorher 1,5 m ab der Wagenmitte aus der Zeit ohne Turm): die Mündung liegt 0,38 m vor der Achse,
  so nimmt er auch Gegner, die sich direkt an den Wagen drängen.
- **Magazin 25** (Nutzervorgabe 2026-12-12 abends; am selben Tag vorher 20, bis dahin 30, bis 2026-12-11 abends 40). Das Nachladen dauert mit voller Besatzung (4) 4 s, mit 2
  doppelt so lange (8 s), mit 3 dann 6 s (`CrossbowFlak.crew_reload_factor`,
  `FLAK_RELOAD_MULT_MIN_CREW`). Dieselbe Zeit ohne Schuss (Fahrt oder Stand) füllt das Magazin
  ebenfalls auf.
- **Heranrücken** (Nutzervorgabe 2026-12-11 abends, `CrossbowFlak._closing_in`, `_attack_reach`):
  Muss er zu einem Ziel fahren, rückt er bis auf **12 m** heran (`FLAK_CLOSE_IN_RANGE`), bevor er
  abstellt. Das gilt auch, wenn er auf der Fahrt ein Ziel aufnimmt. Steht er schon, schießt er bis
  14 m. So baut er nicht ständig ab und auf, wenn ein Ziel am Rand der Reichweite steht (wie der
  Krebsgang der Golemin, die bis tief in die Reichweite krabbelt).
  Zu einem Gebäude fährt er einen Punkt `CLOSE_IN_MARGIN` (1 m) innerhalb der 12 m an und stellt
  ab, sobald er die 12 m unterschreitet (Fehlerbehebung 2026-12-13: Mit genau 12 m als Fahrziel
  blieb er bei einem Angriffsbefehl auf ein Gebäude knapp außerhalb stehen und schoss nie).
  **Angriffsbefehl im Stand (Nutzervorgabe 2026-12-28, `CrossbowFlak._fire_from_here`, `_hunt_reach`):**
  Ist er abgestellt und das angeklickte Ziel (Einheit, Tier oder Gebäude) in Reichweite, schießt er sofort
  von dort und rückt nicht erst heran. Vorher nahm er für Tiere jenseits von 90 % der Reichweite (12,6 m)
  auf und fuhr näher, bei Gebäuden jenseits von 12 m, wenn vom vorigen Ziel noch eine Anfahrt offen war.
  Nur für ein Ziel außerhalb des Turmbogens (±100°) nimmt er weiterhin auf und dreht den Wagen.
- **Aggro 16 m** (bis 2026-12-11 abends: nur Einheiten in Reichweite, Gebäude nur auf Befehl):
  - **Was er von hier treffen kann, zuerst (Nutzervorgabe 2026-12-13,
    `CrossbowFlak._engage_nearest`, `_hold_position_for`):** Er wählt in dieser Reihenfolge eine
    Einheit in Reichweite mit freier Schusslinie, ein Gebäude in Reichweite mit freier Linie, erst
    dann eine Einheit bis 16 m, der er nachfährt, und zuletzt ein Gebäude bis 16 m. Eine Einheit,
    die kein Bolzen erreicht (hinter einem Wall), blockiert also kein Gebäude, das er treffen
    könnte.
  - **Stellung halten:** Abgestellt schießt er immer bis zur vollen Reichweite (14 m), auch wenn er
    das Ziel auf der Fahrt aufgenommen hat (`_attack_reach`). Läuft ein selbst gewähltes Ziel aus
    der Reichweite oder hinter Deckung (oder schiebt ein Bolzen es hinaus), wechselt er auf eine
    andere Einheit oder ein Gebäude, das er von hier trifft; nur wenn es nichts mehr zu treffen
    gibt, baut er ab und rückt nach. Ein Gebäudeziel löst nur eine Einheit ab, die er von hier
    trifft (`_unit_to_leave_building_for`; vorher jede Einheit bis 16 m, und er baute für eine
    Einheit in 15 m ab, um 1 m heranzufahren).
  - **Keine Ziele an eigenen Gebäuden (Nutzervorgabe 2026-12-13, `CrossbowFlak._storms_own_building`):**
    Gegnerische Nahkämpfer, die ein eigenes Gebäude stürmen (bis 1,5 m am Grundriss,
    `STORM_MARGIN`) oder auf einer Gebäudezelle stehen, nimmt er nicht ins Ziel und lässt sie
    fallen, sobald sie dort ankommen; die Bolzen blieben nur in den eigenen Wänden stecken.
    Plünderer im Gebäude sind ohnehin aus der Welt. Fernkämpfer, die das Gebäude beschießen,
    bleiben Ziele. Einen Befehl auf ein eigenes Gebäude (Anti-Plünderer-Schuss des Katapults)
    nimmt er nicht an; beim Rechtsklick auf das eigene geplünderte Gebäude stellt er sich mit den
    übrigen Einheiten am Rand auf.
  - Befohlene Ziele behält er. **Lufteinheiten trifft er nie** (Luftschiff samt Deck); ein Wachturm ist ein
  Gebäude und fängt den Bolzen ab (5 HP), seine Besatzung auf der Plattform erreicht er nicht.
- **Bolzen:** fliegt **14 m** weit (`FLAK_BOLT_RANGE`), so weit wie die Angriffsreichweite, und senkt
  sich auf den letzten 1,5 m in den Boden. Auch dort trifft er noch auf Brusthöhe.
  Wer bis **0,5 m** neben der Bahn steht, nimmt einen **Volltreffer** (20 HP; Trefferreaktion, zählt);
  nach **6** Volltreffern ist der Bolzen verbraucht. Bis **0,7 m** gibt es **Streifschaden** (10 HP seit
  2026-12-12 abends, vorher 5 HP; keine Reaktion, zählt nicht). Größeres Projektil seit 2026-12-12 (Nutzervorgabe, `FLAK_BOLT_HIT_RADIUS`,
  `FLAK_BOLT_GRAZE_RADIUS`, `FLAK_BOLT_DAMAGE`; seit 2026-12-12 abends 0,5 / 0,7 m mit den 1,65 m großen
  Einheiten, vorher 0,4 / 0,6 m, davor 0,3 / 0,5 m und 15 HP, davor 10 / 3 HP). **Friendly Fire** wie beim Katapult (seit 2026-12-12 halber Schaden, siehe „Eigenbeschuss halbiert“), nur die eigene Besatzung bleibt
  verschont. Golems nehmen vollen Schaden ohne Rückstoß und halten den Bolzen auf. Feindliche Gebäude
  verlieren **5 HP pro Bolzen**, gepanzerte Fahrzeugrümpfe **10 HP**. Das gilt für Ausf. A, Ausf. B und Turmbolzen. Der Bolzen hat eine leuchtende Spitze (`FlakBolt.TIP_RADIUS`, seit 2026-12-12 0,12 m statt 0,07 m, Nutzervorgabe: man sieht besser, wohin er fliegt). Seit 2026-12-12 abends ist der fliegende Bolzen samt Spitze 15 % größer (`FlakBolt.VISUAL_SCALE` 1,15: Spitze 0,138 m, Schaft 0,0575 × 0,0575 × 0,805 m; die Bolzen im Modell bleiben).
- **Bäume** (Nutzervorgabe 2026-12-12, `FlakBolt._consider_tree`, `TreeManager.damage_tree`): Steht ein
  Stamm bis 0,5 m neben der Bahn (Volltreffer, `FLAK_BOLT_HIT_RADIUS`; Streifen zählt bei Bäumen nicht), verliert der Baum eine
  Wachstumsstufe. Holz gibt es dafür keines, das verlorene Holz ist weg; die übrigen Stufen lassen sich normal
  fällen. Auf der letzten Stufe (1 Holz) und als Setzling wird der Baum ganz gefällt. Jeder getroffene Baum
  zählt wie eine Einheit gegen die 6 Volltreffer, der Bolzen fliegt weiter. Getroffen wird vom Boden bis zur
  Krone (Modellmaßstab × `FLAK_BOLT_TREE_HEIGHT_PER_SCALE`, mindestens das Brustband), ein brennender Baum
  nicht. Bäume versperren die Schusslinie weiterhin nicht.
- **Gleitflug** (Nutzervorgabe 2026-12-11 abends, `FlakBolt.glide_y`): Der Bolzen hält wie der Feuerball
  0,9 m über dem Boden. Er steigt über Hügel und sinkt in Senken, beides höchstens 1,5 m je Meter
  (`TerrainData.MAX_SLOPE`). Eine steilere Kante ist eine Wand und stoppt ihn. Vorher flog er auf der
  geraden Linie zum Ziel und wurde nur angehoben. Nach jeder kleinen Kuppe blieb er oben und flog
  über die Köpfe in der nächsten Senke hinweg.
- **Gebäude** (Nutzervorgabe 2026-12-11 abends): Der Bolzen fliegt noch die halbe Schnittlänge seiner
  Bahn durch die Grundfläche weiter (`FlakBolt.building_cut`), trifft dabei Einheiten und steckt dann
  fest. Vorher hielt ihn die erste Zelle der Grundfläche auf, und Einheiten direkt an der Wand blieben
  unversehrt.
- **Schusslinie** (Nutzervorgabe 2026-12-11 abends, `FlakBolt.line_reaches`, `CrossbowFlak._line_clear`):
  Der Bolzenwerfer schießt nur, wenn der Bolzen das Ziel nach denselben Regeln erreicht. Steht eine Wand oder
  mehr als ein halbes Gebäude dazwischen, fährt er stattdessen heran. Bei der Wahl eines eigenen
  Ziels bevorzugt er Einheiten in Reichweite mit freier Linie (höchstens 8 Prüfungen je Suche). Ein
  automatisches Ziel ohne freie Linie gibt er für eines mit freier Linie auf.
- **Trefferreaktion** wie beim Feuerkrieger-Feuerball (`FlakBolt._react`): 20 % gar keine, 5 %
  Uppercut, 25 % Umwerfen (Rolle 0,35–0,65 s, reißt eng stehende Nachbarn mit), sonst (50 %) Schubser
  (Feuerball-Schubser mit Stapelzähler × 0,7–1,4). Trifft er eine schon rollende Einheit: 20 % gar
  keine, 10 % Uppercut, 55 % verlängern, sonst (15 %) lenken und beschleunigen (+1,5–2,5 m/s, Deckel
  12 m/s); Fliegende werden höher gewirbelt. Chancen seit 2026-12-12 (Nutzervorgabe; vorher stehend
  25 / 4 / 15 / 56 %, rollend 25 / 8 / 50 / 17 %), `Balance.FLAK_BOLT_*_CHANCE*`.

### Rollen mit Schwung (Bugfix 2026-12-11)
Eine Rolle mit Anfangsschwung (`start_roll(..., initial_speed)`: Wurflandung, Golem-Treffer,
Lenken/Beschleunigen) bremst über `ROLL_FRICTION` ab und **bleibt dann liegen**, bis die Mindestdauer um
ist (`Unit._roll_floor_speed`, `_roll_momentum`). Vorher sprang sie nach dem Abbremsen wieder auf die
Rollgeschwindigkeit 5,5 m/s: Der Golem-Treffer (1 s, 4 m/s) rollte 1,3 m aus und schoss dann noch
1,8 m weiter, jetzt sind es 1,4 m. Eine gewöhnliche Rolle, die beschleunigt wird, fällt nie unter
5,5 m/s (vorher bremste sie unter 5,5 und sprang dann zurück). Am steilen Hang rollt jede Rolle wie
bisher mit 5,5 m/s die Falllinie hinab.

### Vier Schamaninnen zur Wahl (Nutzervorgabe 2026-12-11, Phase 10n)
Im **Skirmish** hat jeder Stamm eine von vier Schamaninnen: **Werwölfin**, **Harpie**,
**Fuchsmagierin** oder **Lamia** (seit 2026-12-11 spätabends wählbar; `ShamanKind`, `scripts/core/shaman_kind.gd`; gespeichert als `Tribe.shaman_kind`).
Die Boni stehen in `plans/10n_shaman_kinds.md`. **Stand 2026-12-11:** Wahl, Spielstand und Anzeige sind
umgesetzt (Schritt 1 und 2), die Boni und das Umplanen der KI noch nicht; bis dahin spielen sich alle
vier wie die bisherige Schamanin.
- **Boni (Nutzervorgabe 2026-12-11, vereinfacht; alle vier seit 2026-12-11 nachts gebaut, die KI plant
  noch nicht um):** Das Tempo je Gebäude steht in `Balance.SHAMAN_BUILDING_SPEED`
  (Schamanin → Gebäudeart → Faktor, `Tribe.building_speed`, `Building.work_speed`): Ausbildungsgebäude
  zählen ihren Timer schneller herunter, Werkstätten die Arbeiter-Sekunden schneller hoch; das Mana läuft
  weiter je Sekunde, schnellere Ausbildung ist also billiger.
  - *Werwölfin:* +60 Leben (300), 20 % schneller (4,8 m/s; Nutzervorgabe 2026-12-22, vorher 15 %, zuerst
    10 %), doppelte Nahkampfstärke (×4,0). **Heilung je Kill** (Nutzervorgabe 2026-12-22, ersetzt die
    Dauerheilung von 3 Leben/s): 20 Leben, 10 sofort (`WEREWOLF_KILL_HEAL`) und 10 über 5 s
    (`WEREWOLF_KILL_HEAL_OVER_TIME`, `_DURATION`); mehrere laufen nebeneinander wie bei der
    Dämonengolemin. Es zählt jede feindliche Einheit, die sie zuletzt getroffen hat, auch mit einem Zauber
    und auch, wenn das Opfer erst danach stirbt (Brand, Sturz); Tiere, Gebäude und eigene Leute nicht
    (`Unit.on_kill` aus `Unit._die`, `Shaman.on_kill`). Solange die Heilung läuft, verweigert sie die
    Kernel-Holds. Ihr Stamm bildet Krieger in 1 s statt 2 s aus, die Försterei arbeitet doppelt so schnell
    (Nachtrag 2026-12-11 spätabends). `WEREWOLF_*`, `Shaman.apply_kind` (beim Beitritt zum Stamm, auch nach
    Wiederbelebung und Laden).
  - *Harpie:* Werkstatt, Feuerrammenwerkstatt, Werft und seit 2026-12-22 (Nutzervorgabe) die
    Dampfmaschinenhalle arbeiten doppelt so schnell (halbe Bauzeit; Dampfpanzer mit 3 Technikern 5,8 statt
    11,7 s, Bolzenwerfer Ausf. B 4,2 statt 8,3 s; Bretterbedarf und Sägewerk unverändert),
    Techniker in 3,5 s statt 7 s, ab Beginn (0:30, 1:00 …; bis 2026-12-21 erst ab Minute 3) alle 30 s 2 Holz als Bodenstapel am
    Reinkarnationsplatz, solange sie lebt; die Zeit, in der sie tot ist, zählt nicht
    (`ReincarnationSite._tick_harpy_wood`, `HARPY_WOOD_*`; Uhr und Zähler im Spielstand).
    Seit 2026-12-12 nimmt sie selbst **keinen Fallschaden** (Wurf, Klippensturz, Tornado, Anheben): sie
    fliegt, landet und purzelt wie alle, die Landung verletzt sie nicht (`Unit.takes_fall_damage`,
    `Shaman.takes_fall_damage`, ausgewertet in `Unit._land_from_throw`). Ihre Einheiten nehmen weiter
    Fallschaden.
    **Sie fliegt über Klippen (Nutzervorgabe 2026-12-12):** Bei jedem Weg (Bewegungsbefehl, Anlauf zum
    Angriff, Anlauf zum Zaubern, damit auch die KI) prüft sie die gerade Linie zum Ziel. Sie fliegt nur,
    wenn diese Linie eine unbegehbare Zelle (Klippe) quert **und** der Fußweg fehlt oder mindestens
    `HARPY_FLIGHT_DETOUR` (1,5) mal so lang ist wie die Gerade; sonst läuft sie. Über Wasser, Gebäude
    und den Scheibenrand fliegt sie nicht (Stichprobe alle 0,25 m, `Unit._flight_bands`). Liegt das Ziel
    auf einer unbegehbaren Zelle, nimmt sie die nächste begehbare.
    **Geflogen wird nur über die Klippe (Nutzervorgabe 2026-12-12, zweite Fassung):** Sie läuft die
    Gerade bis an den Klippenfuß bzw. die Kante, fliegt nur über die unbegehbaren Zellen, landet an
    der ersten begehbaren Stelle dahinter und läuft weiter. Ein Plateau überquert sie also mit zwei
    kurzen Flügen (hinauf, hinunter); Klippenstrecken, die weniger als `HARPY_FLIGHT_MERGE_GAP`
    (1 m) Boden trennen, fliegt sie in einem Zug (`_start_flight_route`, `_path_fly`,
    `_begin_flight_leg`). Sie fliegt mit ihrem Lauftempo (4 m/s) **entlang der Flugbahn**, eine
    7-m-Wand dauert also so lange wie 7 m Weg (`_flight_pace`). Die Bahn ist die obere Hülle des
    Geländeprofils plus bis zu `HARPY_FLIGHT_LIFT` (0,6 m) Abstand, der zu Start und Landung hin
    auf 0 ausläuft (`_flight_profile`, `_flight_height`). Ein Angriff auf einen Gegner auf einem
    Plateau gilt für sie nicht als unerreichbar (`_melee_reachable`); greift sie ein sich bewegendes
    Ziel an, bleibt die Route, solange die Zielzelle gleich bleibt. Im Flug gilt sie als in der Luft (`is_airborne`, `FLAG_AIRBORNE`/`FLAG_FLIES`):
    Nahkampf erreicht sie nicht (Angreifer suchen sich ein anderes Ziel), Fernkampf und Zauber
    treffen sie, Feuerbälle wie bei allen Fliegern doppelt, Prediger bekehren sie nicht, Golems und
    Lava übergehen sie. Bild ist der Clip `fly` (8 Bilder, 10 fps, `assets\units\shaman_harpy`).
    Sonderfälle: Halt, neuer Befehl, der nicht fliegbar ist, Hypnose oder Panik mitten im Flug
    beenden den Flug, sie fällt von der aktuellen Höhe (Wurf ohne Fallschaden, das Purzeln danach
    kostet wie bei allen ein paar HP, `_drop_after_flight`); der nicht fliegbare Befehl verfällt
    dabei. Zwischen zwei Flügen läuft sie am Boden und ist normal angreifbar. Tödlich getroffen
    fällt sie und stirbt am Boden. Ein Spielstand speichert den Flug nicht:
    beim Laden steht sie auf der nächsten begehbaren Zelle (`GameSnapshot._restore_unit`). Ein
    „lieber laufen“-Urteil wird je Zielzelle 1 s gemerkt (`_flight_no_cell`), damit die Prüfung nicht
    jeden Tick einen A*-Weg rechnet. Prüfung `tests/test_shaman_movement.gd`, Standbilder
    `tests/diag_harpy_flight_look.gd`.
  - *Fuchsmagierin:* +1,5 Mana/s, solange sie lebt; Ritualkammer 0,75 s je Opfer (Mana nach Zeit wie
    bei allen, also 0,9 statt 1,8 je Opfer); Wiederbelebung nach 10 s statt 20 s
    (`FOX_MAGE_MANA_RATE`, `FOX_MAGE_RESPAWN_TIME`, `Tribe.shaman_mana_rate`, `shaman_respawn_time`). Ihr Tod
    bringt dem Gegner seit 2026-12-22 (Nutzervorgabe) denselben Kill-Bonus wie jede Schamanin (vorher keinen). Seit 2026-12-15
    (Nutzervorgabe) haben die Golems ihres Stammes den **Golem-Overdrive** (§4 „Golem-Overdrive“,
    `Tribe.golem_overdrive`); der Schalter in den Optionen ist entfallen.
  - Entfallen: Besatzung +30 % Leben, Luftschiff zum halben Holz, Ritualkammer ohne Mana.
  - *Lamia* (vierte Schamanin, Nutzervorgabe 2026-12-11 spätabends, religiöser Schwerpunkt;
    `LAMIA_*`): Tempel und Feuertempel bilden doppelt so schnell aus (Prediger 2 s, Feuerkrieger 1,5 s);
    alle Mitglieder ihres Stammes, sie selbst inbegriffen, heilen **immer 1 HP/s**, auch im Kampf
    (`LAMIA_REGEN`; Golems und Fahrzeuge ausgenommen), außerhalb des Kampfes zusammen mit der normalen
    Heilung 6 HP/s. Nutzervorgabe 2026-12-22 (am selben Tag von 2 auf 1 HP/s gesenkt); davor +3 HP/s nur außerhalb des Kampfes, dazu ein
    Bekehrschutz ×1,5, der entfallen ist. Die Heilung läuft im Stammes-Tick (`Tribe.tick_healing`, je
    Sekunde 1 Leben), nicht in `Unit._tick_regen`: Kämpfende bleiben so in den Kernel-Holds, und auch
    Einquartierte und Besatzungen heilen. Der angefangene Lebenspunkt steht im Spielstand (`heal_frac`).
    **Sie schwimmt (Nutzervorgabe 2026-12-12):** Wasser tötet sie nicht. Was andere ertränkt (Wurf,
    Stoß, Purzeln ins Wasser, überflutender Boden), beendet nur den Schwung; sie taucht auf und
    schwimmt (`Unit.drown` → `_start_swimming`, Feuer geht aus). Im Wasser steht sie auf der
    Wasseroberfläche (`_snap_to_ground` → `_swim_surface`), ihr Bild wird um ein Viertel ihrer Größe
    tiefer gezeichnet (0,5 m, `LAMIA_SWIM_SINK_FRAC`, `Unit._swim_drop`), der Rest verschwindet unter der
    Wasserfläche; ein Wasserring zeigt sie (`water_splash_active`). Wege: die gerade Linie, wenn auf ihr
    nur begehbarer Boden oder Wasser liegt (der Direktweg über einen See, auch zu einer anderen Insel),
    sonst A* auf einem eigenen Schwimmnetz (`NavGrid.find_swim_path`, `is_cell_swimmable`): begehbare
    Zellen plus Wasserzellen und flache Uferzellen (`TerrainData.is_swimmable_cell`); Klippen und
    Gebäude bleiben zu. Das Netz entsteht erst bei der ersten Lamia und wird von `update_region`
    mitgeführt; sie plant ohne den PathWorker und verweigert die Kernel-Holds. Ein Klick aufs offene
    Wasser schickt sie genau dorthin (`TribeCommands.order_move`, `Unit.swims`), Fußeinheiten bleiben
    wie bisher stehen. Ein Spielstand stellt sie auf die Wasseroberfläche zurück. Standbilder:
    `tests\diag_lamia_swim_look.gd`.
- **Wahl:** im Skirmish-Menü „Deine Schamanin“ und je KI neben dem Wesen eine Schamanin, jeweils auch
  „Zufällig“. Zufall löst `Main._match_shamans` auf: die KIs gemeinsam (verschiedene, solange welche
  übrig sind, `ShamanKind.resolve_ids`), der Spieler für sich. Headless
  `-- shamans=werewolf,harpy,fox_mage,random` in Stammreihenfolge (der Spieler zuerst).
- Die Partie-Konfiguration speichert die **Wahl** (`MatchConfig.shaman_choices`, Index = Stamm), der
  Stamm das **Ergebnis**.
- **Immer eine der vier (Nutzervorgabe 2026-12-12):** Eine Schamanin ohne Typ gibt es nicht mehr. In jedem
  Modus bekommt jeder Stamm, der eine Schamanin hat, eine der vier; was nicht festgelegt ist, wird gelost
  (`Main._assign_shamans` vor dem Aufbau, `MatchConfig.has_shaman`). Das sind Skirmish, Startmission (blau und
  rot), Debugschlacht, Stresstest und im Überleben der Spieler. Die Wellen im Überleben und das
  Golem-Überleben haben keine Schamanin und behalten `ShamanKind.CLASSIC` (keine Gaben; sonst heilten etwa die
  Wellen wie bei der Lamia). Spielstände von vor dem 2026-12-12 mit der klassischen Schamanin losen für jeden
  Stamm mit Schamanin oder Kreis beim Laden eine der vier (`GameSnapshot._saved_tribe_has_shaman`,
  `ShamanKind.draw`). `CLASSIC` bleibt intern der Wert „keine Schamanin“, ihr Sprite der Rückfall für fehlende
  Bilder. Das Handbuch nennt keine Schamanin ohne Gaben mehr.
- **Drachenmaid und Feenkönigin (Nutzervorgabe 2026-12-12):** angelegt
  (`ShamanKind.DRAGON_MAID` `&"dragon_maid"`, `FAIRY_QUEEN` `&"fairy_queen"`). **Seit 2026-12-19 im Skirmish
  wählbar (Nutzervorgabe „erstmal einbauen, dass man sie im Skirmish auswählen kann“):** beide stehen in
  `ShamanKind.SELECTABLE` hinter der Lamia (Menüeinträge 5 und 6, Tooltip „Ihre Gaben folgen …“), das
  Handbuch führt sie mit Bild unter „Die Schamaninnen“. Bis 2026-12-20 wählte der Zufall („Zufällig“, `draw`,
  `resolve_ids`) nur unter den vier mit Gaben (`ShamanKind.WITH_BOONS`, `has_boons`); seit 2026-12-21 haben
  beide Gaben (unten) und der Zufall wählt unter allen sechs. Gewählt im Menü, mit `-- shamans=dragon_maid,fairy_queen,…` oder aus dem
  Spielstand bleiben sie (`GameSnapshot.apply` lost nur unbekannte Kennungen neu aus). Die KI plant für sie
  nicht um (keine eigene Schicht in `AIPersonality.apply_shaman`). Die frühere Liste
  `ShamanKind.UNRELEASED` ist entfallen. Je ein Platz im Einheiten-Atlas (`shaman_dragon_maid`, `shaman_fairy_queen`),
  seit 2026-12-19 beide mit eigenen Sheets (unten); was fehlt, fällt auf die klassische Schamanin zurück.
  **Aussehen der Feenkönigin (Nutzervorgabe 2026-12-19):** der Ballettschuh-Golem mit Feenflügeln auf dem
  Rücken; sie schwebt knapp über dem Boden. Eigene Sheets seit 2026-12-19 in `assets/units/shaman_fairy_queen`
  (gebaut in `tools/einheiten`, `fee.py`, `fee_clips.py`); Flügelhaut und Brust-Raute tragen die Stammesfarbe.
  Weil sie schwebt, ruht ihre Idle nie: sie läuft ohne Pause als Schleife (`UnitRenderer.LOOPING_IDLE_KINDS`,
  `UnitRenderer.idle_interval_ms`; das Aussehen entscheidet, nicht `Unit._idle_anim_interval`, weil der
  Renderer das Intervall bei der Anmeldung liest, bevor die Schamanin ihren Stamm kennt). Nur Aussehen: Gaben,
  Spielwerte und Wählbarkeit unverändert; ansehen mit `-- shamans=fairy_queen` oder
  `tests/diag_shaman_looks.gd -- <ordner> fairy_queen` (ohne `--headless`).
  Konzept ihrer Boni (2026-12-15, nur festgehalten, nicht umgesetzt): `plans/10n_shaman_kinds.md`,
  Nachtrag 2026-12-16.
  **Angriff der Drachenmaid (Nutzervorgabe 2026-12-19):** ihr einziger Angriff ist ein Flammenatem; er
  ersetzt alle anderen Angriffe (Schlag, Tritt, Stoß). Für die Sheets heißt das: `punch`, `kick` und `shove`
  zeigen den Flammenatem. Die Spielmechanik dazu steht seit 2026-12-21 unter „Gaben von Drachenmaid und
  Feenkönigin“.
  **Aussehen der Drachenmaid (Nutzervorgabe 2026-12-19):** Echsenfrau, schlank und hochgewachsen, mit
  kurzem Poncho in der Stammesfarbe. Eigene Sheets seit 2026-12-19 in `assets/units/shaman_dragon_maid`
  (gebaut in `tools/einheiten`, `echse.py`, `echse_clips.py`; die Flamme steckt im Sprite). Nur Aussehen,
  ihre Idle ruht wie bei den anderen; ansehen mit `-- shamans=dragon_maid` oder
  `tests/diag_shaman_looks.gd -- <ordner> dragon_maid`. Die Feenkönigin ist am selben Tag auf dem
  geänderten Ballettgolem neu gerendert (Flügel unverändert). Am 2026-12-20 sind beide noch einmal neu gerendert und
  eingespielt: die Feenkönigin auf dem zuletzt gebauten Ballettgolem (2026-12-19, 18:16), die Drachenmaid mit fest
  sitzenden Poncho-Fransen (Baukette jetzt reproduzierbar, `tools/einheiten/LIESMICH.md`, „Stolpersteine“).
  **Natürliche Drachenmaid (Nutzervorgabe 2026-12-23), ersetzt dieses Aussehen im ganzen Spiel:** nach Vorlagenbildern des
  Nutzers eine Echsenfrau mit grüner Schuppenhaut, dunklen Panzerplatten, Kopfkamm und gezacktem Kragen. Die Stammesfarbe trägt
  die Haut des Kragens, der Poncho entfällt. Sie läuft wie ein Model (ruhiger Oberkörper, geschmeidige Hüfte), kämpft elegant wie
  Raubkatze und Tänzerin und steht mit großem Hohlkreuz, ein Arm angewinkelt, der andere lang. Im Sprite ist die Flamme nur kurz,
  den Strahl zeichnet die Spielwelt. Größe, Werte und Gaben bleiben. Sheets in `assets/units/shaman_dragon_maid_natural`
  (`UnitSpriteLibrary.ART_FOLDERS`, Kennung bleibt `shaman_dragon_maid`), 3D-Modell für das Kampagnenmenü
  `assets/models/shamans/dragon_maid.glb`, Baukette `tools/einheiten/echse_natur.py`.
  **Stolze Drachenmaid (Nutzervorgabe 2026-12-23, abends), im Spiel, abgenommen 2026-12-23; die natürliche bleibt als Variante liegen:**
  Schenkel leicht nach vorn, Brust weit zurückgelehnt, sehr großes Hohlkreuz, der Hals gleicht aus und der Kopf bleibt gerade; der
  hängende Arm geht hinter dem Oberschenkel vorbei. Platten dunkelgrau und narbig wie auf den Vorlagenbildern. In der Bewegung darf sich
  die Haltung lösen, die Bewegungen sollen möglichst elegant sein. **Ein einziger Angriff:** nur noch das Sheet `shove` (Flammenatem);
  `punch` und `kick` zeigen darauf (`UnitSpriteLibrary.SHARED_ANIMS`). Beim Nachladen steht sie ruhig und holt vor dem nächsten Strahl
  Luft (`Shaman._between_breaths`). Sheets in `assets/units/shaman_dragon_maid_graceful`, Menümodell
  `assets/models/shamans/dragon_maid_graceful.glb`, Baukette `tools/einheiten/echse_anmut.py`. Zurück zur natürlichen:
  `UnitSpriteLibrary.ART_FOLDERS`, `ShamanStage.MODELS` und das Medaillon umstellen.
  **Feuer nur im Kampf und beim Zaubern (Nutzervorgabe 2026-12-24):** Das Sprite zeigt in `idle` keine Flamme mehr. Sie mustert die
  Krallen der linken Hand und sieht dann hochmütig weg.
- **Gaben von Drachenmaid und Feenkönigin (Nutzervorgabe 2026-12-21):** ersetzt das Konzept vom 2026-12-16
  (`plans/10n_shaman_kinds.md`). Beide stehen in `ShamanKind.WITH_BOONS`; der Zufall wählt unter allen sechs.
  - **Größe:** beide 1,1-mal so groß wie die anderen Schamaninnen (2,2 statt 2 m;
    `Balance.SHAMAN_KIND_SIZE_MULT`, `Shaman.scale_for_kind`). Der Renderer liest die Größe bei der Anmeldung,
    bevor die Schamanin ihren Stamm kennt; dafür gibt es `Unit.render_scale_for(owner)` (Shaman nimmt die Art
    aus `owner`).
  - **Feenkönigin, Bewegung:** die der Harpie und der Lamia zusammen — fliegt über Klippen ohne Fallschaden
    und ertrinkt nicht, nimmt die gerade Linie übers Wasser (`set_can_fly`, `set_can_swim` in
    `Shaman.apply_kind`). Anders als die Lamia sinkt sie im Wasser nicht ein (`Unit.swim_sink_frac`,
    `Balance.FAIRY_SWIM_SINK_FRAC` 0: kein Tieferzeichnen, keine Wasserringe) und hat keine eigene
    Fluganimation (`Shaman._anim_base`). Liegen Wasser und Klippe auf einer Linie, bricht der Flugplan für
    Schwimmer am Wasser nicht ab (`Unit._flight_bands`, `_plan_flight`, `_walk_is_fine` mit
    `find_swim_path`). Spielstand: im Wasser bleibt sie auf der Oberfläche (`GameSnapshot`).
  - **Feenkönigin, Stamm:** Tierzucht ×2 (`SHAMAN_BUILDING_SPEED`); Hüttenausbau 2 Holz billiger (2 statt 4; bis 2026-12-22 3,
    4 statt 8 Arbeitersekunden; `Balance.FAIRY_HUT_UPGRADE_DISCOUNT`, `Tribe.hut_upgrade_discount`,
    `Hut.upgrade_wood_cost`); alle Neubauten ihres Stammes ohne den 4-s-Abschluss — fertig mit dem letzten
    Holzanteil (`Tribe.build_finish_time` 0, `Building.build_finish_time`).
  - **Drachenmaid, Stamm:** Sägewerk ×2 (`SHAMAN_BUILDING_SPEED`); Dampfpanzer und Bolzenwerfer Ausf. B
    (`SteamTankCrossbow`, erbt die Reparatur) reparieren sich außerhalb des Kampfes doppelt so schnell,
    10 statt 5 Leben/s (`Balance.DRAGON_TANK_REPAIR_MULT`,
    `Tribe.tank_repair_mult`, `SteamTank._tick_regen`).
  - **Drachenmaid, Feuerschutz:** dauerhaft, Brand höchstens `BUFF_FIRE_RESIST_DPS_CAP` 5 Leben/s
    (`Shaman.effective_burn_dps`); Feuerpanik hat sie als Schamanin ohnehin nicht.
  - **Drachenmaid, Feueratem:** ersetzt alle ihre Angriffe (`Shaman.breathes_fire`, `_tick_attack`,
    `_bombard_building`, `_breathe_at`, `_tick_breath`). Er ist der Flammenstoß einer Feuerramme mit vier
    normalen Leuten: 1,1 s Stoß (`FIRERAM_FLAME_DURATION`), danach 1,4 s Nachladen
    (`FIRERAM_COOLDOWN_FULL_CREW`, keine Technikerzuschläge), 1–5 m, Kegel 2 → 3 m breit, je Stoß 5
    Flachschaden und Brand, Gebäude Lavakontakt ×5, Bäume und Holzstapel fangen Feuer. Die Flammenlogik teilen
    Ramme und Drachenmaid (`FlameBurst.apply`, `scripts/units/flame_burst.gd`). Eigene Leute und eigene
    Gebäude verschont sie ganz (`spare_own`). Sie hält 4 m Abstand, weicht unter 1 m zurück und nimmt
    keine Ziele in der Luft (Harpie im Flug, Luftschiff). Gegen Fahrzeuge zählt je Stoß ein Feuertreffer
    (`fire_attack_key`). Animation: ihr Clip `shove` (Atem), Ton `fireram_burst`. Während des Atems und
    des Nachladens nimmt sie keinen SoA-Hold an (`_has_pending_buff_work`).
  - **Drachenmaid, Flammen in der Welt (Nutzervorgabe 2026-12-22):** Der Atem ist wie der Strahl der
    Feuerramme zu sehen: 20 Flammen aus dem gemeinsamen Flammenmaterial schießen in 0,18 s aus dem Maul, fallen
    zum Boden (ab 60 % der Länge) und laufen dort bis ans Ende der 5 m, so breit wie der brennende Kegel
    (`FlameJet.place_breath`, `scripts/units/flame_jet.gd`; der Strahl der Ramme nutzt dieselbe Klasse,
    `place_beam`). Nur Optik, die Trefferfläche bleibt `FlameBurst`. Der Strahl beginnt am Maul der Figur (seit 2026-12-23 für das
    neue Aussehen nachgemessen, `Shaman.BREATH_MOUTH_FORWARD` 0,60, `BREATH_MOUTH_HEIGHT` 1,68); die drei
    Bilder mit offenem Maul wiederholen sich, solange sie speit (`Shaman._hold_breath_pose`). Der Nebel des
    Krieges verbirgt die Flammen mit ihr. Standbilder: `tests/diag_dragon_breath_look.gd`.
- **Anzeige:** Tooltip der Stammesbalken in der Seitenleiste („KI – Ökonom, Harpie“) und Endbildschirm
  („Rot (Ökonom, Fuchsmagierin)“); die klassische Schamanin wird nicht genannt.
- **Aussehen (2026-12-11 abends):** jede Schamanin zeichnet aus ihrem eigenen Sprite-Ordner
  (`Shaman.sprite_kind` → `shaman_werewolf`, `shaman_harpy`, `shaman_fox_mage`; `unit_kind()` bleibt
  `shaman`); was dort fehlt, kommt von der klassischen Schamanin (`UnitSpriteLibrary.base_kind`, im
  Atlas ohne Kopie). Das Porträt in der Seitenleiste wechselt mit, sobald die Partie die Schamanin des
  Spielers kennt. Werwölfin, Harpie und Lamia (beide seit 2026-12-11 spätabends) und die Fuchsmagierin
  (seit 2026-12-11 nachts) haben eigene Sheets.
  Der Stamm wird beim Anmelden im Renderer mitgegeben (`UnitRenderer.register_unit(unit, owner)`), weil
  `spawn_unit` vor `Tribe.add_unit` registriert; beim Laden setzt `GameSnapshot.apply` die Schamaninnen
  der Stämme vor den Einheiten.
- **Eigene Sprites je Schamanin (Nutzervorgabe 2026-12-11):** jede bekommt ein 3D-Modell mit
  Animationen, aus dem die Sheets gerendert werden; erst das Modell zur Abnahme, dann die Animationen.
  **Werwölfin:** weibliche Figur, **silbergraues Fell**, keine Kleidung außer **Halsband und zwei
  Armreifen**, die die **Stammesfarbe** tragen. Grobvorlage war ein früherer Entwurf des Auftraggebers
  (`ronja.blend`). **Stand 2026-12-11:** Modell abgenommen (zweite, kräftigere Fassung; `tools\einheiten\wolf.py`,
  Einheit `werwoelfin`, Abschnitt „Werwölfin“ in `tools\einheiten\LIESMICH.md`), 13 Sheets gerendert
  nach `tools\einheiten\sheets\shaman_werewolf` (im Spiel vom 2026-12-11 bis 2026-12-23, danach gelöscht).
  **Wilde Werwölfin (Nutzervorgabe 2026-12-23), ersetzt dieses Aussehen im ganzen Spiel:** die erste war zu
  comicartig, besonders der Kopf. Jetzt realistischer, mit fast schwarzem Fell nach einem Referenzbild, passender Kopfgröße und
  Halslänge; **Zähne sichtbar, aber nicht dauernd gefletscht** (in Ruhe nur die oberen Eckzähne, voll bei Angriff, Zauber und
  Heulen), **Augen leuchtend gelb**, Körper etwas muskulöser, **kein goldener Anhänger** am Halsband; im Sitzen
  liegt je eine Hand auf jedem Knie. Am selben Tag nachgebessert: **Augen 15 % größer**, **Oberkiefer dünner**,
  **Beine und Pfoten nach einem zweiten Referenzbild** (kräftige Schenkel, Sprunggelenk nach hinten, große Pfoten mit vier Zehen),
  **Hinterkopf größer**, Augen höher und ohne Brauenwulst.
  Halsband und Armreifen tragen weiter die Stammesfarbe. Werte und Gaben sind unverändert.
  `UnitSpriteLibrary.ART_FOLDERS` (Kennung bleibt `shaman_werewolf`), `ShamanStage.MODELS`; Baukette
  `tools\einheiten\wolf_wild.py`.
  **Lamia (Nutzervorgabe 2026-12-11):** „etwas religiös angehaucht“; ab der Hüfte ein **roter
  Schuppenschwanz mit rosa Unterseite**, länger als Beine, aber etwas geschlängelt, damit er nicht zu viel
  Platz braucht; darüber ein menschlicher, weiblicher Oberkörper; **Haare in Stammesfarbe**, keine
  Kleidung, lange Kopfhaare verdecken die Brust etwas; **spitze Ohren**, die unter dem Haar hervorragen.
  Rückmeldung zum ersten Entwurf (2026-12-11): der Schwanz **noch etwas länger, dafür mehr gekringelt**
  (jetzt 2,80 m als Schnecke). Modell abgenommen 2026-12-11. **Vorgaben zu den Animationen
  (2026-12-11):** den Schwanz für die Beinarbeit benutzen: **Schlängeln statt Laufen**, der **Tritt ist
  ein Hauen mit dem Schwanz**, im **Idle** bewegt sich auch der Schwanz; beim **Rollen und im Flug bleibt
  der Schwanz im Bild**, darf es aber ausnutzen.
  **Stand 2026-12-11 nachts:** alle 13 Sheets gerendert (`tools\einheiten\lamia.py`, `lamia_clips.py`,
  Einheit `lamia`, Abschnitt „Lamia“ in `tools\einheiten\LIESMICH.md`; Sheets in
  `tools\einheiten\sheets\shaman_lamia`), Abnahme der Animationen offen, im Spiel noch nicht eingebaut
  (die Sheets liegen noch nicht in `assets\units\shaman_lamia`; bis dahin zeigt sie die klassische). Nicht vorgegeben
  und zur Abnahme vorgelegt: das Religiöse als Schmuck (goldener Stirnreif mit Sonnenscheibe, Gebetskette
  mit Amulett, goldene Armreife) und in den Gesten (Idle: Andacht mit gefalteten Händen, das Schwanzende
  richtet sich wie ein Krummstab auf; Zaubern: Anrufung mit erhobenen Händen); der Tritt als Rundschlag,
  das Purzeln als Rad.
  **Harpie (Nutzervorgabe 2026-12-11, nach einem Vorlagenbild):** **Flügel wachsen aus den Unterarmen**,
  keine richtigen Hände; **Vogeltextur auf den Beinen**, **Vogelkrallen als Fuß**; Beine „low
  digitigrade“: sie **steht auf dem Fußballen, der Fuß ist lang**; Kleidung **Shorts und Crop-Top**;
  **Haare in Stammesfarbe**. Zuerst nur das stehende Modell. Rückmeldung zum ersten Entwurf
  (2026-12-11): **Beine im Vergleich zum Körper rund 10 % länger** und etwas dünner, die Füße bleiben.
  **Stand 2026-12-11:** zweite Fassung gebaut (Beine 9 cm länger, die Figur dadurch rund 1,89 m)
  (`tools\einheiten\harpie.py`, Einheit `harpie`, Abschnitt „Harpie“ in `tools\einheiten\LIESMICH.md`)
  und **als Modell abgenommen („Passt, animieren“)**. Seit 2026-12-11 abends sind die 13 Sheets
  gerendert (`tools\einheiten\harpie_clips.py`, `tools\einheiten\sheets\shaman_harpy`; Zaubern als
  Flügelschlag, Hieb mit dem Flügel, Krallentritt); Abnahme der Animationen offen, im Spiel noch
  nicht eingebaut. Nicht vorgegeben und mit dem Modell abgenommen: helle
  Haut, weißes Gefieder mit dunklen Spitzen, gelbe Vogelhaut ab halber Höhe des Oberschenkels,
  schieferblaues Neckholder-Top, braune Shorts, schulterlanges Haar mit Federschopf, bernsteinfarbene
  Augen, zwei kleine Krallen an der Flügelhand. **Seit 2026-12-23 abgelöst** durch die Fassung mit Vogelkopf (§ Kampagnenmenü,
  Einheit `harpie_fein`).
  **Fuchsmagierin (Nutzervorgabe 2026-12-11):** **Statur der Werwölfin** (die abgenommene, kräftigere
  Fassung), aber eine **andere Felltextur**; eine **Robe, nicht zu lang, die Beine bleiben zu sehen**,
  mit **kurzen Ärmeln**; **kein Halsband und keine Armreife**; die **Stammesfarbe liegt auf der Robe**.
  Rückmeldung zum ersten Entwurf (2026-12-11): **den Hals etwas kürzen** (jetzt 3,5 cm kürzer als bei
  der Werwölfin, `fuchs.HALS_KUERZER`).
  **Stand 2026-12-11:** Modell abgenommen (`tools\einheiten\fuchs.py`, Einheit `fuchsmagierin`,
  Abschnitt „Fuchsmagierin“ in `tools\einheiten\LIESMICH.md`), die 13 Sheets gerendert
  (`fuchs_clips.py`) und vom Nutzer zum Einbau freigegeben; im Spiel vom 2026-12-11 nachts
  bis 2026-12-23, danach gelöscht. Idle und Zaubern sind die einer Magierin
  (Hand mit Zauberlicht betrachten; Kraft sammeln, heben, mit der Rechten vorstoßen), sie geht statt zu
  rennen, und sie sitzt im Fersensitz, damit der Rock über den Oberschenkeln liegt. Nicht vorgegeben und
  mit dem Modell abgenommen: Fuchsrot mit weißer Kehle, Backen und Rutenspitze, dunkle Hände und Unterarme
  und dunkle „Strümpfe“ bis über das Sprunggelenk, dunkle Ohrspitzen; schmalere, spitzere Schnauze und
  größere Ohren als die Wölfin, breiter weißer Backenbart; dickere, buschige Rute; die ganze Robe in der
  Stammesfarbe (Kittel mit V-Ausschnitt bis zur Mitte der Oberschenkel, Schlitz hinten für die Rute),
  dunkelviolette Borten und Gürtel mit Knoten vorn links.
  **Natürliche Fuchsmagierin (Nutzervorgabe 2026-12-23), ersetzt dieses Aussehen im ganzen Spiel:** realistischer wie die
  wilde Werwölfin, aber **„nicht ganz so wild“**: wacher Blick, **Augen 15 % größer** als im ersten Entwurf, in Ruhe geschlossenes
  Maul ohne sichtbare Zähne, weiche Fellübergänge, kürzere Krallen. Statur, Robe und Stammesfarbe bleiben, Werte und Gaben auch.
  Am selben Tag nachgebessert: **Beinform der wilden Werwölfin**, für sie schlanker, mit schmalen Pfoten und glattem Lauf; **Hinterkopf größer**.
  `UnitSpriteLibrary.ART_FOLDERS` (Kennung bleibt `shaman_fox_mage`); für das Kampagnenmenü liegt ihr 3D-Modell bereit
  (`ShamanStage.MODELS`, Geste: sie zaubert), zu sehen, sobald ihre Kampagne Missionen hat. Baukette `tools\einheiten\fuchs_natur.py`.

### Hirschkrieger (Nutzervorgabe 2026-12-29, gebaut 2026-12-29)

`StagWarrior` (`unit_kind` `stag_warrior`), Werte `Balance.STAG_WARRIOR_*`.

- **Werte:** 200 LP (`_HP`; zuerst 160 vorgesehen, auf 200 gesetzt, damit er gegen Kriegermassen besteht), 6 m/s
  (`_SPEED`), Nahkampf ×4 (`_MELEE_STRENGTH`), nur Schlag und Tritt (`_KICK_CHANCE` wie der Krieger), kein Schubser.
  Aggro, Befehle, Jagd und Fahrzeugbesatzung wie beim Krieger.
- **Größeres Ziel:** `target_radius()` und `body_hit_radius()` sind 0,45 m (`_BODY_RADIUS`): Nahkämpfer und Geschosse
  erreichen ihn am Rand des Körpers. `hit_radius` bleibt 0, Flächenzauber messen wie bei allen Fußeinheiten zur Mitte.
- **Bekehrungsresistent** (Nutzervorgabe 2026-12-29): dauerhaft wie ein Techniker, der ein Bodenfahrzeug bemannt
  (§6 „Buff-System“, `is_conversion_resistant()`): ein Prediger muss 3 s auf ihn einreden, bevor er sich setzt; so lange
  kämpft er weiter. Danach läuft die Bekehrung normal. Kein Buff-Symbol. Feuerresistenz
  war kurz vorgesehen und ist verworfen (zusammen zu stark).
- **Bevölkerung:** zählt als **ein** Anhänger. Zwei Braves werden zu einem, jeder Hirschkrieger kostet also einen Kopf.
- **Optik:** 1,5-mal so groß wie die übrigen Fußeinheiten (`_SIZE`, Sprite und Auswahlring). Stammesfarbe an Geweih,
  Unterarmen und Wangen, kein Lendenschurz. Das Schubsen fehlt als Sheet (`UnitSpriteLibrary.SHARED_ANIMS`: `shove`
  zeigt `punch`). Baukette `tools/einheiten/hirschkrieger.py`. Tests: `tests/test_stag_warrior.gd`.

### Tiere (Nutzervorgabe 2026-12-21)

- Neutrale Tiere beleben die Welt: **Rehe** (Hirschkühe `Animal.Kind.DEER` und je Rudel genau ein **Hirsch**
  `STAG` mit Geweih; Rudel aus Nachwuchs und Teilung können auch keinen oder mehrere haben) und **Affen** (`MONKEY`). Sie gehören keinem Stamm, keine Einheit nimmt sie
  von sich aus ins Ziel, und man kann ihnen nichts befehlen. Lebenspunkte (Nutzervorgabe 2026-12-21: `Balance.ANIMAL_HP_DEER`
  30, `ANIMAL_HP_STAG` 30, `ANIMAL_HP_MONKEY` 20; vorher 50/80/35). Schaden kommt nur über
  `AnimalManager.hurt(a, amount, attacker, from)`: Ein überlebendes Tier flieht vom Angreifer bzw. vom Ort des Schadens
  und steckt sein Rudel an; **wilde Tiere wehren sich nicht** (Plagetiere schon, siehe unten). Ein getötetes Tier bricht ein Fressen ab (der Baum behält sein
  Holz) und wird einmal über `animal_killed(a, killer)` gemeldet (`killer` = die Einheit, die zuschlug, sonst `null`;
  daran hängt später das Jagdfleisch, plans/10p). Es verlässt sein Rudel sofort und bleibt als Leiche liegen
  (siehe „Brennen, Fliegen, Rollen, Sterben“). Flächenschaden, Jagd und
  Angriffsbefehl rufen `hurt` auf (unten).
- **Flächen- und Trampelschaden (Nutzervorgabe 2026-12-21, plans/10p Stufe 2):** Tiere sind niemandes Ziel, nehmen
  aber jeden Flächenschaden mit, auch ohne Angriffsbefehl, an derselben Stelle und mit denselben Werten wie die
  Einheiten dort. Jede Quelle ruft dafür neben ihrer Einheitenabfrage `AnimalHarm` (`scripts/core/animal_harm.gd`,
  statische Weiche auf den laufenden `AnimalManager`; ohne Tiere wirkungslos). Freund und Feind zählen bei Tieren
  nicht; Würfel gibt es für sie keine (der globale Zufallsstrom bleibt unberührt): wo Einheiten nur mit einer
  Chance fliegen oder rollen, fliegen bzw. rollen Tiere, sobald die Chance über 0 liegt (Katapultschock: Rollen erst ab
  50 % Chance, also nicht auf flachem Boden).
  - **Zauber:** Blitz (ohne Einheit am Einschlag trifft er das nächste Tier in 3 m und tötet es, Nachbarn fliegen;
    der Zauber gilt dann als gewirkt), Feuerball und Feuersturm (Schaden, Brand, Wirbel wie bei Einheiten), Schwarm
    (sticht und vertreibt sie, auch Plagetiere; Tiere locken ihn an wie Menschen, seit 2026-12-22), Erdbeben (Schaden, Rollen), Lava (Fluss, Welle, Vulkankrater, `LavaCommon.ignite_all`: Brand, fliegende
    Tiere ausgenommen), Tornado und Supertornado (seit 2026-12-22, Nutzervorgabe, wie bei Einheiten:
    Tiere kreisen am Trichter bis zur Spitze und werden dann hinausgeschleudert, `AnimalManager.carry`,
    `Animal.carrier`, `FALL_DAMAGE` bei der Landung; vorher schleuderte er sie sofort fort), Einebnen (Wurf wie bei Einheiten).
  - **Einheiten und Fahrzeuge:** Feuerball der Feuerkrieger (Flächenanteil, nur Schaden), Flammenstoß von
    Feuerramme und Drachenmaid (einmal je Stoß der Stoßschaden, dann Brand), Katapult- und Panzerschock,
    Flakbolzen (Treffer und Streifschuss wie Einheiten, zählt zu den Treffern des Bolzens, keine Reaktion),
    Fahrzeugexplosion (Schaden, Wurf), Dampfpanzer überrollt, **Nahkampf:** jeder Schlag trifft auch Tiere in
    `MELEE_RANGE` um den Getroffenen mit demselben Schaden.
  - **Golems:** Trampeln im Gehen (`AnimalManager.trample`, je Tier höchstens alle `GOLEM_TRAMPLE_INTERVAL`,
    `Animal.trample_left`; außerhalb ihrer Zielhöchstzahl — sie trampelt ein ganzes Rudel nieder), stehende
    Angriffe (Tritt wirft, Schlag hebt oder rollt, Trommel rollt beim letzten Schlag, Stampfen schadet nur),
    Sitzangriffe und Sitzschaden — alles ebenfalls außerhalb der Zielhöchstzahl.
  - Nicht für Tiere: Heilung, Hypnose, Bekehrung, Auren, Buffs, Panik durch Zauber.
  - Den Vertrag prüft `tests/test_animal_damage_contract.gd`: jedes Skript, das per `get_units_in_radius` gefundene
    Einheiten schädigt, wirft, rollt oder anzündet, muss `AnimalHarm` rufen oder steht mit Begründung in `EXEMPT`.
  - Kosten (gemessen 2026-12-21, 80 Tiere): eine Abfrage in Nahkampfweite rund 2 µs, mit 10 m rund 4 µs (Raster
    `AnimalManager.HARM_CELL` 16 m, je Tick neu aufgebaut).
- **Jagd- und Angriffsauftrag (Nutzervorgabe 2026-12-21, plans/10p Stufe 3; `Unit.State.HUNT`):** Tiere bleiben
  niemandes automatisches Ziel. **Rechtsklick auf ein Tier** (Klickkörper auf Ebene 16,
  `SelectionManager.ANIMAL_MASK`, nur sichtbare Tiere) schickt die Auswahl hinterher
  (`TribeCommands.order_attack_animal`, `Unit.order_attack_animal`):
  - **Braves jagen.** Wer das Tier mit seinem Schlag tötet, trägt die Beute (Holztrage-Sheet) zum eigenen
    Reinkarnationsplatz, ohne Platz zur nächsten eigenen Hütte; in `HUNT_DELIVER_RADIUS` (2 m) um den
    Abgabepunkt gilt sie als abgegeben (`Tribe.deliver_hunt_meat`, gezählt in `hunt_meat_delivered`) und
    wird zum Jagdfleisch-Buff (unten). Wer mitgejagt hat und dessen Tier ein anderer erlegt, nimmt das nächste
    desselben Rudels in `HUNT_NEXT_RADIUS` (16 m), sonst steht er still. Der Jagdauftrag legt Holz in
    der Hand ab und beendet jede Arbeit.
  - **Alle anderen Einheiten mit Angriff** greifen mit ihrem normalen Angriff an, ohne Fleisch: Nahkampf
    mit `melee_damage` und der normalen Abklingzeit in `HUNT_MELEE_REACH` (1,5 m), Feuerkrieger aus
    ihrer Wurfweite mit dem Feuerball (`Fireball.setup_animal`: Direkttreffer, die Splash-Fläche spart
    das Ziel aus, keine Würfe oder Rollen).
  - **Golems, Fahrzeuge, Drachenmaid (Stufe 3b):** jede mit ihrer eigenen Waffe. Die Golemin tritt, wenn
    das Tier in der Spur eines Beins steht, sonst stampft sie, wenn es im Stampfkreis steht (die Landung
    trifft alle Tiere der Zone, `_strike_animals`; ihr Trampeln wirkt unterwegs weiter); im Sitzen nimmt
    sie den Auftrag nicht an. Katapult (Stein auf die Stelle, Schock), Feuerramme (Flammenstoß),
    Bolzenwerfer (setzt ab, Bolzen), Dampfpanzer und Bolzenwerfer Ausf. B (der Turm nimmt das Tier, sobald
    es in Reichweite ist) fahren auf ihrem Fahrzeugraster heran; ohne fahrfähige Besatzung endet die Jagd.
    Die Drachenmaid haucht aus ihrer Atemreichweite. Das Luftschiff nimmt den Auftrag nicht an (seine
    Deckbesatzung kämpft) und fliegt zur Stelle.
  - **Verfolgen:** geradeaus, solange der Weg frei ist (`AnimalManager.line_free`), sonst ein neuer Weg
    höchstens alle `HUNT_REPATH_INTERVAL` (0,5 s); keine Kampfgruppe, kein SoA-Halt. Fliegt das Tier,
    folgt der Nahkämpfer darunter. Im Nebel folgt die Einheit der Fährte bis
    `HUNT_TRACK_RADIUS` (30 m) auch ohne Sicht (seit Stufe 5: ein Reh gewinnt im Sprint über 20 m, ein Brave
    sieht 10 m; vorher gelang im Nebel keine Rehjagd). Weiter weg und außer Sicht: zur letzten bekannten
    Stelle, dann Schluss.
  - **Abbruch:** jeder Wechsel aus der Jagd (neuer Befehl, Tod, Panik, Wurf, Kampfrollen, Bekehrung)
    verwirft die Beute, Fleisch liegt nie herum. Ein harmloser Stolperer behält Jagd und Beute.
  - **Spielstand (Stufe 6):** laufende Jagd, Beute in der Hand und Gebietsauftrag werden gespeichert und nach
    den Tieren wiederhergestellt (`GameSnapshot.restore_hunts`, Tier über `Animal.id`).
  - **Quittung (Nutzervorgabe 2026-12-21):** Um ein Tier, dessen Jagd- oder Angriffsbefehl angenommen wurde, blinkt
    der weiße Ring wie bei Bäumen, auch bei Militär (`TreeMarkRenderer.flash_animals`); er läuft mit dem Tier mit.
    Über einem Tier zeigt der Mauszeiger das Schwert. Mit Umschalt reiht sich der Auftrag ein.
  - **Fleischtrage-Sheet (Nutzervorgabe 2026-12-21):** Beute trägt der Brave als Keule mit Knochen auf der rechten
    Schulter (`carry_meat`, `carry_meat_walk`; auch der Techniker), nicht mehr als Holzstamm.
- **„Tiere jagen“ im Gebiet (Nutzervorgabe 2026-12-21; Taste `L`, `hunt_area_arm`, `Brave.order_hunt_area`):** wie das
  Holzfäll-Rechteck, in Orange. Die gewählten Braves (keine Techniker, kein Militär) jagen die Tiere darin,
  tragen jedes heim und kommen wieder, bis keins mehr da ist. Weiße Ringe zeigen die gemeinten Tiere.
  - **Ziele:** Tiere, die der Stamm im Gebiet sieht, und die Rudel, die beim Befehl darin standen, bis
    `HUNT_AREA_STRAY` (70 m) darum herum, weil sie hinausfliehen (mit 40 m entkam rund jedes dritte Tier).
  - **Verteilung:** das nächste Tier, jeder andere Jäger daran zählt wie `HUNT_SHARE_PENALTY` (30 m) Weg
    (`Animal.hunters`).
  - Ohne Tier in Sicht gehen sie zur Mitte des Gebiets, sehen sich um und hören dort auf. Jeder andere Befehl
    beendet den Auftrag, ein Umschalt-Befehl wartet dahinter.
  - **Keine Pause (Nutzervorgabe 2026-12-22):** solange der Auftrag besteht, wird Fleisch beschafft, auch wenn
    alle Hüttenleute versorgt sind oder die Bevölkerung voll ist; überzähliges Fleisch erneuert die Jagdbuffs
    (unten). Vom 2026-12-21 bis dahin warteten die Jäger, solange kein Fleisch gebraucht wurde. Der Auftrag kann
    ein Rudel deshalb ganz ausrotten.
- **Jagdfleisch-Buff (Nutzervorgabe 2026-12-21, plans/10p Stufe 4):** ein abgegebenes Tier ist **1 Fleisch**, egal
  wie groß. Es wirkt sofort, ohne Vorrat und ohne Lager: **10 Hüttenbewohner** vermehren sich **90 s** lang um
  **+25 %** schneller (`HUNT_MEAT_BONUS`; Dauer und Kopfzahl wie beim Zuchtfleisch, `MEAT_BUFF_TIME`,
  `MEAT_BUFF_PEOPLE`), unabhängig von der Bevölkerungsgröße.
  - **Verrechnung mit der Tierzucht (§5):** nichts stapelt. Zuchtfleisch deckt zuerst ab, Jagdfleisch den Rest:
    `Bonus = Farmanteil × 0,75 (ab 200: 0,5) + Jagdanteil × 0,25`. Jagdfleisch hält kein Zuchtfleisch auf dem Gestell
    zurück: wer nur Jagdfleisch hat, bekommt das bessere Zuchtfleisch, sobald welches da ist; die verdrängten
    Jagdbuffs laufen im Hintergrund ab.
  - **Erneuern (Nutzervorgabe 2026-12-22, `Tribe.deliver_hunt_meat`):** decken die laufenden Buffs (Farm und Jagd)
    schon alle Hüttenbewohner, setzt das abgegebene Fleisch den **ältesten Jagdbuff** (kleinste Restzeit) wieder auf
    volle **90 s**; mehr Buffs oder ein höherer Bonus entstehen nicht.
  - **Verfall:** nur noch, wenn Zuchtfleisch allein alle Hüttenbewohner versorgt oder niemand in Hütten wohnt. Bei
    voller Bevölkerung (`Tribe.meat_paused`) steht die Uhr der Jagdbuffs, abgegebenes Fleisch zählt trotzdem
    (neuer Buff oder Erneuerung; bis 2026-12-22 verfiel es).
  - **Umsetzung:** `Tribe.hunt_buffs` (Restzeiten, neben `meat_buffs`), `farm_meat_bonus` + `hunt_meat_bonus` =
    `meat_breeding_bonus`; `Hut._spawn_rate_factor` unverändert. Im Spielstand (`hunt_buffs`; ältere Spielstände laden
    ohne). Anzeige „Jagdfleisch-Bonus +x % für a/b Leute“ als eigene Zeile bei Tierzucht und Reinkarnationsplatz, bei
    Hütten nur, solange ein Jagdbuff läuft; x ist wie beim Zuchtfleisch der Beitrag zur Rate aller Hüttenbewohner.
    Tests: `tests/test_animal_farm.gd`, `tests/test_animal_hunt.gd`, `tests/test_save_game.gd`.
- **Debugschlacht (Nutzervorgabe 2026-12-21):** dort stehen immer **40 Tiere** in Rudeln (`Main.DEBUG_ANIMALS`),
  unabhängig von der Welt, im Streifen zwischen den Fronten (Mitte ± 9 m quer, ± 28 m längs, `DEBUG_ANIMAL_AREA`;
  `AnimalManager.spawn_herds_in_area` ohne Baum-, Gebäude- und Einheitenregeln, Platz für genau 40).
- **Eigenes System, keine Einheiten:** `AnimalManager` (`scripts/core/animal_manager.gd`, Kind von Main) hält die
  Tiere als `Animal` (`scripts/core/animal.gd`, RefCounted) in Rudeln (`herds`). Sie stehen nicht in
  `UnitManager.units`; Kampf-Scans, KI, Zauber, Bevölkerung und Sicht sehen sie deshalb nicht. Getickt wird mit
  30 Hz, die Entscheidungen verteilt auf 8 Scheiben.
- **Verhalten:** Sie grasen auf der Stelle (`State.GRAZE`, 6 bis 16 s) und ziehen dann 3 bis 9 m weiter
  (`WANDER`, im Schritt 1,1 bzw. 0,9 m/s). Den nächsten Platz wählen sie unter 10 Versuchen nach Bäumen in 8 m
  (`TreeManager.count_trees_near`; Affen gewichten sie stärker), Gras (nur Rehe), Nähe zur Rudelmitte
  (`ANIMAL_HERD_KEEP` 6 m) und Heimatradius (`ANIMAL_ROAM_RADIUS` 18 m). Ein Gebäude in
  `ANIMAL_BUILDING_AVOID` (20 m) schließt einen Platz aus; steht eines zu nahe, ziehen sie davon weg und die Heimat
  wandert mit.
- **Flucht:** Kommt eine lebende Einheit **irgendeines** Stammes (auch Schamanin, Golem, Fahrzeug) näher als
  `ANIMAL_FLEE_RADIUS_DEER` 11 m bzw. `_MONKEY` 8 m, fliehen sie (`State.FLEE`, 6,5 bzw. 4,5 m/s) bis zu 16 m
  vom Bedroher weg; ist der Weg verstellt, nehmen sie den freiesten von neun Winkeln, eingekesselt bleiben sie
  stehen. Das Rudel in `ANIMAL_ALARM_RADIUS` (14 m) flieht mit. Nach `ANIMAL_CALM_TIME` (4 s) ohne Bedrohung grasen
  sie wieder; ihre Heimat ist dann dort, wo sie stehen. Die Sicht einer Einheit (10 m) ist kürzer als die
  Fluchtweite der Rehe: Braves sehen Rehe meist erst flüchtend, die Schamanin (15 m) sieht sie grasen.
- **Erschöpfung (Nutzervorgabe 2026-12-21):** Ein fliehendes Tier sprintet höchstens `ANIMAL_SPRINT_TIME` (5 s) am
  Stück (`Animal.sprint_left`, zählt nur, solange es schneller als im Ruhelauf läuft). Danach ist es
  `ANIMAL_EXHAUST_TIME` (30 s) erschöpft (`exhausted_left`, `is_exhausted()`) und flieht nur im Ruhelauf
  (`flight_speed()`: Reh und Hirsch 1,1 m/s, Affe 0,9 m/s, ein Brave läuft 4 m/s). Danach ist der Sprint wieder voll;
  beruhigt es sich vorher, ohne erschöpft zu sein, ebenso. Damit holen Jäger ein Tier ein (plans/10p).
- **Brennen, Fliegen, Rollen, Sterben (Nutzervorgabe 2026-12-21, plans/10p Stufe 1b):** Tiere nehmen dieselben
  Schäden wie Einheiten, mit deren Werten, aber eigenem Code im `AnimalManager`:
  - **Brennen** (`ignite(a, quelle, angreifer, contact)`; `contact = false` wie `Unit.scorch`): die erste Berührung
    kostet `LAVA_CONTACT_DAMAGE` (20), dann brennt das Tier `BURN_DURATION` (4 s) für `BURN_TOTAL_DAMAGE` (60) —
    mehr, als ein Tier hat. Es rennt dabei mit vollem Tempo von der Quelle weg, auch erschöpft (der Sprint zählt
    nicht), und steckt sein Rudel an. Erneute Berührung frischt nur auf; wer es anzündete, gilt als Töter. Ein
    brennendes Tier entzündet nichts. Flammen zeichnet der `StatusFxRenderer` (wie bei Bäumen, ohne Brennton).
  - **Fliegen** (`throw_animal(a, geschwindigkeit, fallschaden)`, `State.FLY`): Bogen mit `Unit.THROW_GRAVITY`
    über `Animal.lift`, gedeckelt bei `LIFT_MAX_HEIGHT`, höchstens 30 s. Ein weiterer Wurf in der Luft addiert sich.
    Bei der Landung Fallschaden, dann rollt es mit dem Schwung weiter (`MINI_ROLL_DURATION`). Landung im Wasser:
    ertrunken. Über den Scheibenrand: fällt ins All, sofort weg, ohne Leiche.
  - **Rollen** (`start_roll(a, richtung, dauer, anfangstempo)`, `State.ROLL`): wie `Unit.start_roll` —
    am steilen Hang (Gefälle über 0,5) die Falllinie hinab mit `ROLL_SPEED`, Schwung bremst mit
    `Unit.ROLL_FRICTION`, `ROLL_DPS` Schaden; erneut getroffen verlängert es sich. Ende auf flachem Boden, an einem
    Gebäude, nach 30 s oder wenn es in 2 s keinen Meter vorankommt; Wasser ertränkt, der Rand wird zum Wurf. Danach
    steht es auf, sieht sich um (`FLEE` im Stand) und flieht oder beruhigt sich.
  - **Sterben** (`State.DEAD`): das tote Tier verlässt sofort sein Rudel (zählt nicht mehr bei Geburten und
    Tragfähigkeit), verliert seinen Klickkörper und liegt `CORPSE_DURATION` (6 s), sinkt dann in
    `CORPSE_SINK_DURATION` (1 s) um `CORPSE_SINK_DEPTH` ein und verlässt die Welt (`animal_removed`). Ertrunkene
    sinken sofort. Wer in der Luft oder rollend stirbt, liegt erst dort, wo er zur Ruhe kommt. Die Leiche ist keine
    Beute (Jagdfleisch trägt nur der Jäger davon, plans/10p Stufe 3/4).
  - Fliegende, rollende und brennende Tiere fliehen nicht vor Einheiten und bekommen kein Junges.
- **Boden:** Sie stehen und laufen nur auf begehbaren Zellen (`NavGrid.is_cell_walkable`; Dornbüsche sperren
  3 × 3 Zellen). Jeder Weg wird vorab in 0,5-m-Schritten geprüft (`line_free`, `free_run`); wird der Boden unter
  ihnen gesperrt oder verformt (`Events.terrain_deformed`), bleiben sie stehen bzw. springen auf die nächste
  begehbare Zelle.
- **Verteilung:** Je Welt eine Dichte `WorldLook.animal_density` (Rudel je m² Scheibe); die Dornwildnis
  0,00018 (rund 11 Rudel, 37 Tiere bei Seed 1337), Skirmish-Karten siehe unten. Ob eine Partie Tiere bekommt, entscheidet
  `AnimalManager.animals_wanted`: Missionen immer, wenn ihre Welt eine Dichte hat, Skirmish mit `MatchConfig.animals`, die
  Debugschlacht immer; andere Modi nie.
- **Skirmish (Nutzervorgabe 2026-12-21, im Spiel seit plans/10p Stufe 5):** Alle Skirmish-Karten außer
  der Vulkanwelt tragen `Balance.ANIMAL_DENSITY_SKIRMISH` (0,00015: rund 2 Rudel auf 144er, 10 auf 288er, 22 auf 432er Karten; Kontinent: 59 Tiere in 17 Rudeln).
  `MatchConfig.animals` ist im Skirmish an und wird mit dem Spielstand gespeichert; im Skirmish-Menü schaltet
  „Wilde Tiere“ sie ab (auf der Vulkanwelt ausgegraut), im Direktstart `no_animals`. Spielstände von vorher
  bleiben ohne Tiere. Keine Zuwanderung: sind alle tot, bleiben sie tot.
- `spawn_herds` setzt Rudel nur mit Bäumen in der Nähe (Rehe 2, Affen 4, bis 2026-12-22 5), 32 m von Gebäuden,
  26 m von Einheiten und 24 m voneinander; Rehe 2 bis 4, Affen 3 bis 6 (bis 2026-12-22 5) je Rudel, jedes Rudel mit 45 % ein Affentrupp, nur
  bis zur Obergrenze nach Bäumen (unten). Der Zufall kommt aus einem eigenen RNG (`GameState.ISLAND_SEED` mit Salz); der globale
  Zufallsstrom bleibt unberührt.
- **Tiere im Nebel (seit 2026-12-21):** Ein Stamm bemerkt Tiere `ANIMAL_SIGHT_BONUS` (8 m) weiter als alles andere
  (`FogOfWar.sees_animal`, gilt für Bild, Rechtsklick und KI): Rehe fliehen bei 11 m, Einheiten sehen 10 m,
  sonst wären sie kaum anzuklicken.
- **Jagd der KI (Nutzervorgabe 2026-12-21, Stufe 5; `AIController._tick_hunt`):** Alle `AI_HUNT_TICK_INTERVAL` (5) s
  schickt die KI einzelne Braves auf Tiere in `AI_HUNT_RADIUS` (60 m) um ihren Reinkarnationsplatz, je Tier
  einen, höchstens `AI_HUNT_MAX_HUNTERS` (3) zugleich. Bedingungen: mehr Braves als der Wirtschaftsstamm
  (`_min_economy`), mindestens 5 Hüttenleute ohne Fleisch (laufende Jagden zählen als versorgt), Buff steht
  nicht still, kein Angriff aufs Dorf, kein gesehener Feind in 20 m um das Tier. Sie kennt nur Tiere, die
  ihr Stamm sieht, und lässt jedem Rudel zwei erwachsene Tiere; ihre Jäger nehmen kein Folgetier
  (`Brave.hunt_follow_herd`). Bei Gefahr und nach 60 s ohne Beute ruft sie die Jäger zurück.
- **Obergrenze nach Bäumen (Nutzervorgabe 2026-12-22):** Die Welt trägt **ein Tier je zwei Bäume**
  (`ANIMAL_TREES_PER_ANIMAL`, `AnimalManager.animal_cap`); gezählt wird die ganze Karte, auch Setzlinge,
  Dornbüsche und (Nutzervorgabe 2026-12-22) Farne jeder Größe. Farne zählen auch als Deckung bei der Wahl des
  Standorts; gefressen werden nur ausgewachsene, die Holz tragen. Sie bremst nur Geburten, Ansiedeln und Zuwanderung: schwindet der Wald, bleiben die lebenden Tiere.
  Gelesen wird die Länge der Baumliste, das kostet nichts. Vorher 4 Tiere je Rudel, höchstens 80. Die
  Debugschlacht behält ihre festen 40 (`fixed_capacity`).
- **Plagetiere (Nutzervorgabe 2026-12-22, Zauber Stampede §6; `Animal.plague`, Werte `Balance.PLAGUE_*`):**
  - **Vierfache Obergrenze** (zwei Tiere je Baum; gezählt werden alle Tiere zusammen, eine Plage nimmt den wilden
    also den Platz), **siebenfache Vermehrung** (ein Versuch je Rudel alle 13 bis 21 s, `PLAGUE_BIRTH_FACTOR`) und **siebenfaches
    Wachstum** (erwachsen nach gut 21 s, `PLAGUE_GROWTH_FACTOR`; beides am selben Tag vorher 4/4 und 8/10 bei langsameren
    Grundraten), **doppelte Lebenspunkte** (60, Affe 40).
  - **Keine Scheu:** sie fliehen nur, wenn sie brennen, lassen sich vom Rudel nicht anstecken und meiden keine Gebäude.
  - **Der nächste Baum mit Holz**, egal wo, wem er dient und ob ihn ein Holzfäller beansprucht (`_to_nearest_food`:
    Suchringe 8 und 32 m, dann die ganze Karte), im Trab und auf einem Weg um Hindernisse (`Animal.path`).
  - **Auch Holzstapel (Nutzervorgabe 2026-12-28):** liegt ein Stapel mit Holz näher als der nächste Baum, fressen sie
    davon (`Animal.feed_pile`, `AnimalManager.wood_pile_manager`), ebenfalls zwei Holz je Jungem. Es zählt jeder Stapel, ob lose, vor Baustelle,
    Fabrik oder Sägewerk oder als Vorrat in Holzstation und Tierzucht. **Bretter fressen sie nicht**: aus einem gemischten Stapel nur das Holz,
    reine Bretterstapel lassen sie liegen. Brennende Stapel meiden sie; ist der Stapel weg, bevor sie fertig sind, gibt es kein Junges. Wilde Tiere
    fressen weiter nur von Bäumen. Die Obergrenze hängt weiter allein an den Bäumen.
  - **Junge sind Plage, wenn ein Elternteil es ist** (`plague_birth`): die Mutter, ein Erwachsenes ihres Rudels
    oder ein erwachsenes Plagetier ihrer Art in 12 m (`PLAGUE_MATE_RADIUS`). So stecken sie auch wilde Rudel an.
  - **Zwei Holz je Jungem** (Nutzervorgabe 2026-12-22, `PLAGUE_WOOD_PER_BIRTH`; wilde Tiere eins). Hat der Baum nur
    noch eins, genügt das auch.
  - Ihre Rudel teilen sich an Ort und Stelle (`_split_plague`, ab vier Erwachsenen).
  - **Gegenwehr** (`Animal.State.FIGHT`, `_tick_fight`): wer eines angreift, wird verfolgt und gebissen, **6 Schaden
    alle 0,8 s** wie ein Brave, der nur mit der Faust schlägt; Affen **8** wie ein Tritt (Nutzervorgabe 2026-12-22,
    `PLAGUE_DAMAGE`, `PLAGUE_DAMAGE_MONKEY`). Es wehrt sich nur das getroffene Tier. Es lässt ab,
    wenn der Gegner über 20 m weg ist oder 8 s lang kein Schlag fällt. Keine Gegner sind Luftschiffe samt Insassen, wer
    im Turm oder Gebäude steht, und Zauber ohne Schützen.
    Kämpfe stehen nicht im Spielstand (danach grasen sie).
    Eigenes Sheet `attack` (8 Bilder, 0,8 s = ein Schlagtakt, startet mit jedem Schlag): die Hirschkuh steigt und
    schlägt mit den Vorderhufen, der Hirsch stößt mit dem Geweih, der Affe drischt mit beiden Händen.
  - **Gegenwehr gegen Fahrzeuge (Nutzervorgabe 2026-12-28, vorher gar nicht):** Trifft ein Katapult, eine Feuerramme oder ein
    Bolzenwerfer, geht das Tier auf das nächste Mitglied der äußeren Mannschaft los (`AnimalManager._foe_for`), nach dessen Tod auf das
    nächste (`Animal.foe_vehicle`). Dampfpanzer haben keine äußere Mannschaft, dort beißt es den Rumpf (`nearest_hull_point`).
  - **Angreifende Plagetiere sind Gegner (Nutzervorgabe 2026-12-28, `Unit.defend_against_animal`):** Das Ziel wehrt sich nach den Regeln wie gegen
    feindliche Einheiten. Wer untätig ist, auf Angriffsmarsch ist oder ein Gebäude angreift, kämpft und macht danach weiter; wer nur
    marschiert, erst beim dritten Biss; wer arbeitet, arbeitet weiter; wer schon ein Ziel hat, behält es. Fleisch bringt die Gegenwehr nicht.
    **Fahrzeuge** feuern, sobald das Tier auf die Mannschaft zuläuft und in Reichweite ist (`GroundVehicle.fires_at_attacker`), fahren ihm aber
    nicht nach. Vorrang haben Fahrbefehl, befohlenes Gebäude und vorhandenes Ziel; bei „Feuer einstellen“ schießen sie nicht. Das gebissene Mitglied
    kämpft von Hand; kann das Fahrzeug nicht feuern (Tier zu nah), helfen die übrigen mit (`crew_helps_against`), danach kehren alle auf ihre Posten
    zurück. Der Dampfpanzer schießt auch in Fahrt auf ein Tier an seinem Rumpf, wenn kein feindliches Ziel in Reichweite ist (`_animal_threat`).
  - Jagd und Flächenschaden wie bei wilden Tieren, **Fleisch aber nur in einem von zehn Fällen** (Nutzervorgabe
    2026-12-22, `PLAGUE_MEAT_CHANCE`, `AnimalManager.yields_meat`): sonst nimmt der Brave gleich das nächste Tier.
    Gezeichnet mit denselben Sprites, rötlich getönt.
- **Leistung** (gemessen 2026-12-22, `AnimalManager.tick`, Budget 33 ms): 240 Plagetiere 1,4 ms, 1000 7 ms, 2000 12 ms;
  wilde Tiere mitten unter 1000 Einheiten 250 → 4,4 ms, 500 → 8,9 ms. Seit die großen Karten mehr als
  1000 Bäume tragen (2026-12-22, §5 „Obergrenzen“), deckelt `ANIMAL_CAP_MAX` bei **500** wilden und 2000 Plagetieren.
- **Vermehrung (Nutzervorgabe 2026-12-21):** Solange weniger leben, versucht jedes Rudel alle 90 bis
  150 s (bis 2026-12-22: 180 s) ein Junges (`AnimalManager.start_feeding`): nur wenn keines flieht oder schon frisst, zwei erwachsen sind,
  es nicht schon über seiner Höchstgröße liegt und kein Gebäude in 20 m steht (`birth_mother`).
- **Zweite und dritte Mutter (Nutzervorgabe 2026-12-22):** Bricht eine Mutter auf, geht zugleich eine zweite los, nach
  Rudelgröße (Junge zählen mit): bis 3 Tiere nie, bei 4 zu **20 %**, ab 5 **immer**; dazu eine dritte bei 5 Tieren zu
  **50 %**, ab 6 **immer** (`ANIMAL_SECOND_MOTHER_CHANCE`, `ANIMAL_THIRD_MOTHER_CHANCE`). Eine Tabelle für beide Arten;
  Rehrudel haben höchstens 4 Tiere und kommen nur auf die 20 %. Jede braucht einen eigenen Baum und bekommt ihr Junges. Gilt auch für Plagetiere.
  Ziel: bei viel Wald vermehren sich Affen stärker als Rehe (gerechnet 39 gegen 34 % Zuwachs je Geburtstakt), bei wenig
  bremst sie, dass ein neuer Platz 4 Bäume braucht. Am selben Tag vorher: nur eine zweite, 30/50/80 % bei 4/5/6.
- **Gemessen** (288er-Fläche, ungestört, 10 Rudel angefragt): 250 Bäume → 19 Tiere am Anfang, 79 nach 12 min, voll (118)
  nach 16 min; 600 Bäume → 30, 126 nach 12 min, voll (288) nach 24 min.
- **Tiere als Kill (Bugfix und Nutzervorgabe 2026-12-22):** Ein erlegtes Tier zählt für die **Schamanin** als Kill
  (`Unit.on_animal_kill`, `Animal.last_attacker`, auch wenn es später an ihrem Treffer stirbt): die Werwölfin heilt sich
  daran wie an einer Einheit. Vorher zählten nur Einheiten. Für **Goleminnen** ist es kein Kill.
- **Holz fressen vor dem Jungen (Nutzervorgabe 2026-12-21):** Die Mutter (eine Hirschkuh vor dem Hirsch) geht zum
  nächsten Baum mit Holz in `ANIMAL_FEED_RADIUS` (8 m), den kein Holzfäller beansprucht und der nicht brennt, auf
  ein begehbares Feld daneben (beim Dornbusch außerhalb seiner gesperrten Felder, höchstens
  `ANIMAL_FEED_REACH` 1,6 m vom Rand), und frisst dort `ANIMAL_FEED_TIME` (8 s) mit dem Fress-Sprite
  (`Animal.State.FEED`, `feed_tree`). Danach nimmt `TreeManager.browse_tree` dem Baum **ein Holz**: er wird eine
  Wuchsstufe kleiner, das letzte Holz fällt ihn (wie beim Holzfäller, ohne Holzstapel). Erst dann kommt das Junge
  (`give_birth`, prüft Platz und Rudelgröße erneut). Flucht, ein verschwundener, brennender oder inzwischen
  beanspruchter Baum oder ein Halt vor dem Baum brechen ab: kein Junges, der Baum behält sein Holz; das Rudel
  versucht es beim nächsten Geburtstakt wieder. Ohne Baum mit Holz in der Nähe gibt es keinen Nachwuchs — wer den
  Wald rodet oder neben die Tiere baut, hat weniger Tiere, und viele Tiere zehren den Wald an. Ein Junges eines
  Hirschrudels ist zur Hälfte Hirsch, zur Hälfte Hirschkuh. Jungtiere (`Animal.age`) wachsen in
  `ANIMAL_GROW_TIME` (150 s, bis 2026-12-22 300 s) von 0,6 auf volle Größe, pflanzen sich erst danach fort, und ein junger Hirsch trägt
  bis dahin kein Geweih (gezeichnet mit den Sprites der Hirschkuh).
- **Rudelteilung:** Liegt ein Rudel nach einer Geburt über seiner Höchstgröße (Rehe 4, Affen 6, bis 2026-12-22 5), ziehen die Hälfte
  seiner Erwachsenen (mindestens zwei) als neues Rudel 30 bis 60 m weiter (`split_herd`): auf einen Platz mit
  Bäumen, ohne Gebäude, 24 m von anderen Rudeln, in gerader Linie erreichbar. Findet sich keiner, bleibt das Rudel
  zusammen und bekommt keine Jungen, versucht die Teilung aber bei jedem Geburtstakt wieder (Nutzervorgabe 2026-12-22,
  `_tick_population`; vorher nur einmal bei der Geburt, volle Rudel blieben dann stecken).
- **Zuwanderung (Nutzervorgabe 2026-12-21: Standard aus, im Skirmish nie):** Neue Tiere entstehen nur durch
  Vermehrung; sind alle tot, bleiben sie tot. Nur eine Partie mit `MatchConfig.animal_immigration` (für spätere
  Kampagnenmissionen, mit dem Spielstand gespeichert; `AnimalManager.immigration_wanted`, im Skirmish immer aus)
  setzt `AnimalManager.immigration`: Leben dann weniger als die Hälfte der tragbaren Tiere
  (`ANIMAL_IMMIGRATION_BELOW`), wandert alle 240 s ein kleines Rudel ein (`immigrate`, Mindestgröße), wo der Spieler
  es nicht sieht (Nebel), mit den Abständen des Kartenstarts.
- **Spielstand:** Tiere werden mitgespeichert (`AnimalManager.save_state`/`load_state`, Abschnitt `animals` in
  `GameSnapshot`, auch im Fingerabdruck des Rundlaufs): jedes Tier mit Zustand, Alter, Leben, Sprint und Erschöpfung,
  Brand (ohne den Anzünder), Flug, Rollen und Leichenzeit
  (Leben über dem neuen Höchstwert älterer Spielstände werden gekappt), die Rudel, die
  Geburts- und Zuwanderungsuhren, die Tragfähigkeit und der Zustand des eigenen Zufallsgenerators; geladene Tiere
  leben genau so weiter. Ein Spielstand ohne Tiere setzt sie aus dem Seed neu. (Missionen lassen sich noch nicht
  speichern, Skirmish schon.)
- **Darstellung:** `AnimalRenderer` (`scripts/ui/animal_renderer.gd`) zeichnet je Art ein MultiMesh mit eigenem
  Atlas (der `UnitRenderer` kennt nur eine Zellgröße und ein festes Quad). Sheets in `assets/animals/<deer|stag|
  monkey>/` (`eat`, `walk`, `fly`, `roll`, `dead` als PNG, `manifest.json` mit `foot_px`), Zellen 96 × 96
  (Hirschkuh), 112 × 112 (Hirsch, wegen des Geweihs im Flug) bzw. 64 × 64 (Affen), acht Blickrichtungen, derselbe
  Maßstab wie die Einheiten (0,015 m/px). `eat` läuft beim Grasen und Stehen, `walk` beim Gehen und schneller beim
  Fliehen, `fly` im Wurf, `roll` beim Rollen, `dead` (ein Bild) als Leiche; die liegenden Sheets sind schon liegend
  gerendert. Ein Tier im Flug behält seinen Schatten am Boden, eine Leiche hat keinen. Im Nebel des Krieges sind Tiere nur in Sicht des Spielers zu sehen
  (`FogOfWar.player_sees`). Erzeugt in Blender aus Code (`tools/einheiten/tiere.py`, `tiere_clips.py`, Abschnitt
  „Tiere“ in `tools/einheiten/LIESMICH.md`). Ohne Fenster (headless) entsteht kein Renderer.
- **Anklicken:** Jedes Tier hat einen `StaticBody3D` auf eigener Kollisionsebene `AnimalManager.COLLISION_LAYER`
  (16, Ebene 5) mit Metadaten `animal`; Auswahl und Befehle nutzen ihn noch nicht.
- **Für später vorgesehen:** Fliegen, Rollen, Sterben, Ertrinken. `Animal.State` wird erweitert, `anim_name()`
  liefert dann weitere Clips, der Renderer lädt jede Animation, die im Manifest steht (`ROLLED_ANIMS` für gekippt
  gezeichnete), `Animal.lift` hebt ein Tier über den Boden.
- Prüfung: `tests/test_animals.gd` (Flucht vor jedem Stamm, Ruhe danach, Rudel flieht mit und hält zusammen, nur
  begehbare Zellen auch zwischen Dickichten und am Wasser, meidet neue Gebäude, sucht Bäume, Spawnregeln und
  Determinismus, niemand greift sie an, Lebenspunkte, Kollisionsebene, Dichte je Welt und Skirmish-Schalter,
  Sheets im Renderer; Geburt und ihre Bedingungen, Wachsen, Teilung, Tragfähigkeit über 30 min, Tote verlassen die
  Welt samt Renderplatz, Zuwanderung, Speichern und Weiterleben nach dem Laden);
  Bilder im Spiel `tests/diag_animals_look.gd` (ohne `--headless`, Aufruf im Kopf der Datei).

## 5. Gebäude & Wirtschaft

- **Holz** ist die **einzige physische Ressource**. Braves sammeln es von **wilden Bäumen**;
  es wird für Bau und Ausbau von Gebäuden benötigt.
- **Einheitliche Holzfuhren (Nutzervorgabe 2026-12-20):** ein Arbeiter (Brave, Techniker) trägt
  höchstens **2 Holz** je Gang (`Balance.WORKER_CARRY_CAPACITY`, `Brave.CARRY_CAPACITY`; vorher 3),
  später ebenso 2 Bretter. Die Ladung wird **immer ausgenutzt**: Bauholz und normales Sammeln
  unterscheiden sich in der Fuhrengröße nicht mehr.
  - **Baustelle, Ausbau, Reparatur, Werkstatt:** der Arbeiter hackt weiter, bis die Ladung voll ist
    oder der Bau nicht mehr braucht, als er schon trägt (`Brave._job_wants_more_from_me`). Vorher
    fragte er nach jedem Hieb `_job_wants_wood`, und die Baustelle zählte dabei seinen **eigenen**
    restlichen Baum (`claimed_tree_yield`) schon als unterwegs: mit mehreren Arbeitern gingen die
    letzten mit je einem Holz los. Ist der Baum vor voller Ladung leer, oder liegt nur ein kleiner
    Stapel, holt er sich den Rest am nächsten Stapel oder Baum beim Bau (`_top_up_for_job`), statt
    eine halbe Fuhre zu tragen. Bäume auf dem Bauplatz werden wie bisher ganz gefällt.
  - **Einzelbaum-Rechtsklick:** füllt die Ladung jetzt ebenfalls (vorher ein Stück je Gang) und nimmt
    dafür den Nachbarbaum, wenn der erste leer ist. Flächenauftrag und Nachschub wie bisher, nur mit 2.
  - Die KI rechnet ihre Trupps über `Brave.CARRY_CAPACITY` und passt sich damit von selbst an.
  - Prüfung: `tests/test_wood_loads.gd`.
- **Keine Obergrenze für Holz-Braves (Nutzervorgabe 2026-12-21):** schickt der Spieler mehr Braves
  per Rechtsklick an ein Gebäude, als es Arbeitsplätze hat, werden die übrigen **Zulieferer**
  (`Brave.order_supply_wood`) statt nur hinzulaufen. Das gilt für Baustelle, Ausbau und Reparatur
  (`Building.MAX_WORKERS`, 10) und für Werkstätten aller Art (Werkstattplätze). Zulieferer holen aus
  Holzstation, Stapel oder Baum und tragen zu genau diesem Gebäude, solange es noch Holz braucht.
  Dabei zählen sie die Ladungen der anderen Zulieferer mit (`Brave._supply_open_demand`, jetzt für
  alle Zielarten, vorher nur für Baustellen); ein bezahlter Bau bekommt keine. Eine
  Werkstatt-Baustelle zählt als Baustelle (vorher lehnte `_target_wants_wood` sie ab, weil sie
  noch nicht nutzbar ist).
  - **Rechtsklick auf einen Holzstapel mit vielen Braves:** ein Stapel trägt höchstens 5 Holz, also
    3 Ladungen. Die Braves verteilen sich auf die Stapel im Umkreis von
    `Balance.PILE_PICKUP_SPREAD_RADIUS` (8 m) um den geklickten, je Stapel so viele, wie er
    Ladungen hat (`TribeCommands.order_pickup`, `Brave.pickup_heap`). Wer einen leer gewordenen
    Stapel erreicht oder nur eine halbe Ladung bekam, nimmt den nächsten dieses Haufens
    (`Brave._next_heap_pile`). Stapel an einem eigenen Gebäude gehören nur dann dazu, wenn auch
    der geklickte dort liegt. Danach halten sie das Holz wie bisher, bis ein Ablege-Befehl kommt.
  - Prüfung: `tests/test_wood_crews.gd`, Messung `tests/diag_wood_crew.gd`.
- **Hütten (Huts):** **7 Holz**, Platz für **10** Bevölkerung — und **ausbaubar in vier
  Stufen bis zum Wohnpalast** (Phase 10f):

  | | Stufe 0 „Hütte" | Stufe 1 | Stufe 2 | Stufe 3 | Stufe 4 „Wohnpalast" |
  |---|---|---|---|---|---|
  | Holz (kumuliert) | **7** | 11 | 15 | 19 | **23** |
  | Bevölkerungsplätze | **10** | 18 | 26 | 34 | **45** |
  | Arbeiterplätze | **2** | 3 | 4 | 5 | **6** |

  - **Ausbau:** Ein Timer (90 s nach Fertigstellung bzw. nach dem letzten Ausbau) macht
    die nächste Stufe **fällig**; ist sie erlaubt und liegt Holz in Reichweite, verlässt
    die **gesamte Besatzung** die Hütte, holt **4 Holz** und baut aus. Eine ausbauende
    Hütte produziert deshalb **nichts**, **behält aber ihren Wohnraum**. Der Fortschritt
    läuft über den vorhandenen Balken, beim Ausbau **blau** (Produktion gold, Abriss rot).
    Gesperrt wird der Ausbau stammweit über die Schaltfläche **„Ausbau erlauben"** beim
    Wachstumsregler oder pro Hütte über deren **Pause-Knopf**; ein fälliger Ausbau wartet
    dann sichtbar. Reparatur hat Vorrang — Schaden bricht einen laufenden Ausbau ab und
    gibt sein Holz zurück, ebenso ein Ausbau, der **2 min** keinen Fortschritt macht
    (etwa weil die Bauarbeiter getötet wurden). Das Ausbauholz zählt zur
    **Abriss-Erstattung**. Hat die Arbeit das gelieferte Holz eingeholt, wählen die
    Arbeiter ihre nächste Aufgabe erst nach `Brave.TASK_RETRY` (0,6 s) neu
    (`Brave._tick_upgrade`, 2026-12-07) — vorher suchten sie ohne erreichbaren Baum jeden Tick
    zweimal `TreeManager.best_tree`.
  - **Bemannung (Phase 7i):** Eine Hütte produziert nur **mit Besatzung** (Braves, im
    Gebäude versteckt, zählen weiter zur Bevölkerung, **kein Mana**). Leere Hütte = keine
    Produktion; die Rate ist **linear in der Besatzung** (30 s je Brave und Arbeiter, also
    15 s auf Stufe 0 und 5 s im Wohnpalast). Bemannung manuell (Braves + Rechtsklick auf
    die Hütte) oder automatisch per **Wachstumsregler** (pro Stamm, UI bei Bevölkerung/
    Mana): **Kein** (leert alle Hütten), **Minimal** (1 Besatzung je Hütte), **Maximum**
    (füllt Hütten bis zur Stufen-Kapazität). Automatisch werden nur **nahe idle** Braves
    eingezogen.
- **Trainingsgebäude:** **Kaserne** (Krieger, 5 Holz/2 s), **Feuertempel** (Feuerkrieger,
  **18 Holz**/3 s, großer vieleckiger Bau, 8×8), **Tempel** (Prediger, **15 Holz**/4 s,
  doppelt so groß, 6×6), **Ausbildungshalle** (Techniker, **10 Holz**/**7 s**, 4×4 —
  die langsamste Ausbildung im Spiel; der Techniker ist über seine Fahrzeugboni bezahlt,
  nicht über seine Werte). Ablauf: Brave betritt das Gebäude → kommt nach Ausbildungszeit als
  entsprechende Kampfeinheit heraus → läuft zum Rally Point. **Die Schlange endet nach der dritten
  Windung** um das Gebäude (Nutzervorgabe 2026-11-23, `TrainingBuilding.queue_capacity()`; vorher lief
  die Platzsuche dort aus und alle weiteren Braves ballten sich auf dem letzten Punkt): wer nicht mehr
  hineinpasst, geht zum nächsten Gebäude derselben Art mit Platz (`TribeCommands.order_train`) oder
  macht weiter, was er tat; ein Hütten-Sammelpunkt auf einem vollen Lager lässt den neuen Brave an
  der Hütte. Ein Besitzer kann die Schlange zusätzlich kürzen (`queue_limit`, die KI tut das).
- **Ritualkammer (Nutzervorgabe 2026-11-16, `RitualChamber`):** seit 2026-11-22 **immer**
  im Baumenü (der Schalter „Ritualkammer (experimentell)“ in den Optionen ist entfallen; ein alter
  Eintrag `ritual_chamber` in `user://settings.cfg` wird beim nächsten Speichern entfernt);
  die KI baut sie nie (seit Phase 10n die Fuchsmagierin, seit 2026-12-20 jede KI eine als Schlüssel der
  Golemzauber, die ohne fertige Kammer nicht laden; §6 „Zaubersperre“). **25 Holz** (bis 2026-12-21 20, `RITUAL_CHAMBER_WOOD_COST`), **3×3**, Ablauf wie ein Ausbildungsgebäude, aber **heraus
  kommt niemand** — der Brave ist nach **1,5 s** weg (Nutzervorgabe 2026-12-29, vorher 1 s). Mana: **nach Zeit wie jedes Ausbildungsgebäude, mal
  `RITUAL_CHAMBER_MANA_MULT` 2** = 1,2/s (Nutzervorgabe 2026-12-11), also 1,8 je Opfer (1,2 bei 1 s); eine
  schnellere Kammer macht das Opfer billiger (0,75 s: 0,9). Bis dahin war die Rate so skaliert, dass ein
  Opfer unabhängig von der Zeit so viel kostete wie ein Krieger in der Kaserne (0,6/s × 2 s; bis
  2026-11-21 1,8 bei 3 s). **Je zwei Opfer**
  (je Stamm gezählt, `Tribe.ritual_sacrifices`, über alle Kammern) bekommt ein **zufälliger
  eigener Golem oder Dämonengolem einen Kill** (`_credit_kill`, mit allem, was ein Kill
  bringt); ohne lebenden Golem gehen **20 Mana** (seit 2026-11-18, vorher 10) in einen zufälligen der drei Golemzauber
  (Golem, Dämonengolem, seit 2026-11-18 auch Genesisgolem), der **aktiv** (eingeschaltet) und nicht voll ist; ist keiner aktiv und offen, in einen
  zufälligen nicht vollen (alle voll: verfällt). Werte `Balance.RITUAL_CHAMBER_*`; das Leben
  (450 wie die Ausbildungshalle) ist eine Annahme.
  **Seit 2026-12-06 (Nutzervorgabe):** ein **Stammesschalter** für alle Kammern
  (`Tribe.ritual_feeds_golems`, Knopf „Opfer für: Golemin / Mana“ im Besatzungsreiter, gespeichert im
  Spielstand, Befehl `TribeCommands.set_ritual_feeds_golems`). Golemin-Kills gibt es nur, wenn der
  Schalter darauf steht **und** eine Golemin oder Dämonengolemin lebt (`RitualChamber.feeds_golems_now`,
  `kill_targets`); sonst automatisch Mana, und mit einer neu beschworenen wieder Kills (der Schalter
  merkt sich die Wahl). Das Mana geht nicht mehr nur in die Golemin-Zauber, sondern in **jeden Zauber mit
  höchstens 2 Ladungen** (`RITUAL_CHAMBER_MANA_MAX_CHARGES`: Erdbeben, Vulkan, Feuerregen, Supertornado,
  die drei Golemin-Zauber), zufällig unter den eingeschalteten und nicht vollen; ist keiner davon
  eingeschaltet, in einen nicht vollen. Die Infozeile zeigt Opferzahl und aktuelle Wirkung.
- **Bauabstand (Nutzervorgabe 2026-11-16, `Balance.BUILDING_MIN_GAP` = 1):** ein neuer Bauplatz
  muss von jedem anderen Gebäude und jeder Baustelle mindestens so viele Zellen (= Meter)
  Abstand halten (`TribeCommands.keeps_building_gap` in `can_place_at`) — für Spieler,
  KI und die Platzsuche der Szenarien. 0 = dicht an dicht wie vorher.
  **Vor dem Eingang 1 m mehr** (Nutzervorgabe 2026-11-23, `BUILDING_ENTRANCE_EXTRA_GAP` = 1): in
  einem Streifen Türzelle ± 1 (`BUILDING_ENTRANCE_APRON_HALF_WIDTH`) bleiben vor der Tür 2 m frei
  (`Building.entrance_apron_rect`) — für die Tür des neuen Bauplatzes **und** die Türen der stehenden
  Gebäude; vorher ließ sich ein Eingang durch enges Bauen versperren.
- **Bauzeit (Nutzervorgabe 2026-12-15):** Bisher brauchte jedes Gebäude pauschal 5
  Arbeitersekunden (`Brave.BUILD_RATE` 0,2), gleich wie viel Holz es kostet; 5 Arbeiter bauten
  alles in 1 s. Jetzt hängt die Bauzeit am Holz und hat zwei Teile hintereinander:
  **Holzanteil** `BUILD_WORK_PER_WOOD` (2) Arbeitersekunden je Holz der Baukosten, den sich die
  Arbeiter teilen (mehr Braves = schneller, begrenzt wie bisher durch das gelieferte Holz), danach
  der **Abschluss** `BUILD_FINISH_TIME` (4 s), der erst beginnt, wenn alles Holz da und der
  Holzanteil fertig ist. Er läuft, solange mindestens ein Arbeiter baut, und wird durch mehr
  Arbeiter **nicht** kürzer — man kann nicht 20 Braves hineinstecken und das Gebäude steht sofort.
  Bauzeit = 4 s + 2 s × Holz / Arbeiter: Wachturm (5 Holz, bis 2026-12-21 4) mit 1 / 5 / 20 Arbeitern
  14 / 6 / 4,5 s, Kaserne (10) 24 / 8 / 5 s, Ritualkammer (25, bis 2026-12-21 20) 54 / 14 / 6,5 s. `build_progress` bleibt
  0..1 und umfasst beide Teile in Sekunden eines Arbeiters (`Building.build_total_seconds`,
  Holzanteil `build_wood_share`, `progress_cap` füllt nur ihn); die Arbeiter rufen
  `Building.add_build_work`, der Abschluss läuft im Tick der Baustelle (`_tick_build_finish`,
  `in_build_finish`). **Hausausbauten** zählen nur den Holzanteil ohne Abschluss:
  `HUT_UPGRADE_WOOD_COST` × 2 = 8 Arbeitersekunden (`Hut.upgrade_work_seconds`). Der **Abriss**
  bleibt unverändert (`Brave.BUILD_RATE` × `DEMOLISH_RATE_FACTOR` auf den Fortschritt). Tests:
  `tests/test_build_time.gd`.
- **Baustellen-Optik und Angreifbarkeit (Nutzervorgabe 2026-11-23):** Eine Baustelle **ohne
  verbautes Holz** (`build_progress` = 0, `Building.is_bare_plot()`) zeigt kein Gebäude, nur einen
  leicht weiß hervorgehobenen Grundriss mit Pfeil an der Tür (folgt dem Gelände beim Planieren); sie
  ist **kein Angriffsziel** (`is_attackable()`) und nimmt **keinen Schaden** (Einheiten, Zauber,
  Katapult, Lava — nur ein Geländebruch räumt sie ab). Geliefertes, aber noch nicht verbautes Holz
  ändert daran nichts. Ab dem ersten verbauten Holz steht ein **Gerüst** (`Scaffold`, so groß wie
  Grundriss und Modellhöhe) und die Baustelle ist angreifbar: Baustufe 1–3 (Fortschritt < ¼, < ½,
  < ¾) = Gerüst mit 1/2/3 Höhenstufen, **Baustufe 4** (ab ¾) = das fertige Gebäude im vollen Gerüst,
  fertig = Gebäude allein (`construction_visual_stage`, `VIS_FINISHED`). Kein Herauswachsen aus dem
  Boden mehr; ein Abriss läuft die Stufen rückwärts. Das Gerüst ist austauschbar:
  `assets/models/buildings/<kind>_scaffold.glb` oder `scaffold.glb` (1×1 m Grundfläche, 1 m hoch,
  Tür Süd, Kinder `Tier1`–`Tier3`), sonst prozedural. Prüfbilder: `tests/diag_construction_look.gd`
  (ohne `--headless`).
- **Innenskelett: Bau- und Zerstörungsstufen** (Nutzervorgabe 2026-12-07, Pilot
  Feuerrammenwerkstatt): Gebäude mit `assets/models/buildings/<kind>_skelett.json` (aus
  `tools/gebaeude`) haben statt Außengerüst ein **inneres Balkenskelett**, das die Form nachbildet
  (`BuildingSkeleton`). Bau und Zerstörung teilen die Stufen: **fertig** = unverändert (die
  Hülle behält ihre Originalmaterialien); **Zerstörungsstufe 1** = einige Texturkacheln (seit 2026-12-21
  Dreiecke, siehe unten) fehlen und zeigen das Skelett; **Stufe 2** = mehr Kacheln fehlen, Skelett heil; **Stufe 3** = Hülle
  ganz weg, das obere Drittel der Balken fehlt (von oben, kein Balken schwebt). Der **Bau** läuft
  rückwärts in vier Stufen: reduziertes Skelett → volles Skelett ohne Hülle → wie Stufe 2 → wie
  Stufe 1 → fertig; kein Gerüst. Verlorene Kacheln und gesplitterte Balken (je zwei Hälften) werden
  leicht abgesprengt, fallen, liegen kurz und versinken (`BuildingShards`); bei Zerstörung zerfällt
  der Rest so, statt im Boden zu versinken (ins Wasser rutschende Gebäude versinken weiter).
  Kachelzerfall: `shaders/building_decay.gdshaderinc` (Instanzparameter `decay`, Schwellen
  `BuildingSkeleton.DECAY_BY_STAGE`). Seit 2026-12-21 (Nutzervorgabe) bricht die Hülle in
  **Dreiecken unterschiedlicher Größe** statt in 0,6-m-Würfeln auf: Jede Fläche wird entlang
  ihrer Hauptachse auf ein Dreiecksraster mit 1 m Kante projiziert (`decay_tile` =
  `BuildingSkeleton.TILE`), die Gitterpunkte sind per Hash leicht verschoben
  (`TILE_JITTER` 0,06 Kanten), etwa 45 % der Dreiecke sind von einer Ecke zur Mitte der
  Gegenseite halbiert (`TILE_HALVED`). Das größte Stück hat **höchstens die vierfache Fläche**
  des kleinsten (Vorgabe; gemessen etwa 1:3, `test_shell_pieces_are_triangles_of_mixed_size`).
  Parallele Flächen in verschiedener Tiefe bekommen eigene Stücke (Tiefenschicht 1,5 Kanten,
  am Dreiecksmittelpunkt genommen). Die abfliegenden Splitter sind dieselben Dreiecke
  (`BuildingSkeleton.tile_at()`/`tile_corners()`, CPU-Zwilling des Shaders); die Schwellen
  je Stufe blieben unverändert. Seit 2026-12-07 (Nutzervorgabe) auch **Wachturm** (Holzgerüst
  innen, „Balken reichen“: Ringe je Geschoss, Treppen-Diagonalen, Deckstreben) und
  **Ritualkammer** als **Steinkreis**: keine Balken, die Plattform bleibt ganz, stattdessen
  fallen die **Steine** nach festem Rang (Zerstörung 0/2/4/6 von 7 weg, Bau 1–4 mit 1/3/5/6
  Steinen); verlorene Steine zerbrechen in drei Brocken, bei Zerstörung zerfallen die letzten
  Steine und die Plattform versinkt wie bisher (`BuildingSkeleton.collapses_completely()`).
  Das **violette Leuchten** der Ritualkammer (Altarglut, Kugel, Runenkreis, Feuerschalen; Material
  `violett`) brennt nur, solange sie **benutzbar** ist (`is_usable()`); ab Zerstörungsstufe 1, als
  Baustelle und beim Abriss ist es erloschen (dunkles Violett ohne Emission,
  `RitualChamber._update_glow`, Nutzervorgabe 2026-12-07: man soll sehen, wann sie benutzbar ist). Gebäude ohne Skelettdatei behalten Gerüst und alte
  Schadensdarstellung; Holzstation und Ritualkammer bekommen kein Balkenskelett (Ritualkammer:
  später weniger vollständiger Steinkreis). Prüfbilder: `tests/diag_building_decay.gd`.
  Seit 2026-12-10 (Nutzerauftrag: Zerstörungsmodelle für die übrigen Gebäude) haben **alle
  Dorfgebäude** ein Innenskelett: Hütte in allen fünf Stufen (eigenes Skelett je Stufe, 32–59
  Balken), Kaserne (Mannschaftshütte, Wehrturm, Palisadenpfosten mit Riegel, Tor; 111),
  Feuertempel (Achteck-Pfostenkranz, Ring- und Zeltdachrippen, Torhaus; 108), Tempel (Pfostenkranz,
  Glockenrippen, Laterne, Vorbau; 107), Försterei (35), Katapultwerkstatt (Halle, Torhaus,
  Zwerchgiebel; 104), Luftschiffwerft (Schuppen, Helling-Unterbau, Streben zur Gondel, Kranmast;
  90) und Ausbildungshalle (62). Kleinkram (Fässer, Beete, Zäune, Stapel, Werkbänke) hat keine
  Balken und zerfällt mit der Hülle. Die **Reinkarnationsstätte** ist wie die Ritualkammer ein
  Steinkreis: ihre vier Zähne fallen einzeln (Zerstörung 0/1/2/3 von 4 weg, Bau 1–4 mit 0/1/2/3
  Zähnen; vorn links zuerst, der höchste hinten links zuletzt), die Schale bleibt ganz. Ohne
  Skelett bleibt nur die Holzstation (Nutzervorgabe).
- **Stammeszeichen an Gebäudemodellen** (Nutzervorgabe 2026-12-06): Feuerrammenwerkstatt,
  Wachturm und Ritualkammer sind eigene Modelle aus `tools/gebaeude` (≤ rund 400 Dreiecke,
  64-px-Texturen, im Stil der alten Gebäude). Jedes trägt sein Zeichen (Flamme, Auge, Spirale) als
  bemalten Rundschild auf einem Material mit dem Präfix `stamm_` (`Building.EMBLEM_MATERIAL_PREFIX`):
  Fläche und Ring hell, das Zeichen dunkel ausgespart. Auf Nutzerwunsch vom 2026-12-06 sind die
  Schilde größer und mehrfach angebracht (Werkstatt an Giebel, Apsis und Langseiten, Turm am Schaft
  und rundum an der Brüstung, Ritualkammer an Stele und zwei Menhiren). Dazu kommt ein **Anstrich**
  in Stammesfarbe nach dem Vorbild alter Hüttendächer mit farbiger Spitze: der First der Werkstatt
  (`stamm_dach`; seit 2026-12-06 abends nach dem Vorbild der alten Katapultwerkstatt nur eine
  dunkle Strohkappe mit schmaler farbiger Bogenlinie, der voll bemalte Streifen war dem Nutzer „zu
  sehr on the nose“), ein paar Farbkleckse an der Turmbrüstung (`stamm_bruestung`) und das Zeichen auf
  der Altarstufe der Ritualkammer, das als farbiger Ring um den Altar sichtbar bleibt. Große
  Zusatzzeichen auf Deckboden, Dachflanken und Altarplatte waren dem Nutzer zu heftig. Beim Laden färbt `Building.tint_emblem_surfaces()` diese
  Flächen in der Stammesfarbe (`shaders/tribe_emblem.gdshader`): Maske aus der Helligkeit, nur die
  helle Farbe nimmt den Stammeston an, Holz und Eisen bleiben, Maserung und Abrieb bleiben
  sichtbar. Der Shader rendert beide Seiten (`cull_disabled`), weil Brüstung und Dach einfache
  Flächen sind. Gesetzt wird ein Oberflächen-Override, damit Bau- und Schadenstextur
  (`material_override`) das ganze Modell weiter überdecken. Das Zeichen **ist der Farbmarker**:
  diese Modelle haben kein `Flag`, und ein Gebäude mit mindestens einer `stamm_`-Fläche bekommt
  auch keine prozedurale Flagge (`_try_load_custom_model`, Nutzervorgabe 2026-12-06). Gebäude ohne
  Zeichen behalten `Flag` bzw. die Ersatzflagge.
- **Holzstation-Modell** (Nutzervorgabe 2026-12-06): `assets/models/buildings/wood_depot.glb`
  aus `tools/gebaeude` (`-- stapel`) ersetzt Platzhalterbalken und Ersatzflagge. Offene Holzlege
  ohne Dach (der Vorrat sind die echten Stapel-Sprites auf den fünf Plätzen und muss aus der
  Spielkamera sichtbar bleiben): Pfosten, Riegel, Rückwand aus liegenden Stämmen, Spänefleck am
  Boden (Hackklotz mit Axt auf Nutzerwunsch 2026-12-06 entfernt). Farbmarker sind bemalte Pfostenkappen (`stamm_pfosten`) und ein
  kleines Schild mit drei Stammenden (`stamm_stapel`); damit keine Flagge.
- **Dorfgebäude-Modelle** (Nutzervorgabe 2026-12-09): alle Gebäude, die noch Platzhalter hatten,
  sind eigene Low-Poly-Modelle aus `tools/gebaeude` (je Gebäude ein Modul `modelle/<modul>.py`):
  Hütte mit allen fünf Ausbaustufen (`hut.glb`, `hut1.glb` … `hut4.glb`, Grundriss in allen Stufen
  gleich, es wächst nur nach oben; ein niedriger Flechtzaun hält die Familie zusammen), Kaserne,
  Feuertempel, Tempel, Försterei, Katapultwerkstatt, Luftschiffwerft, Reinkarnationsstätte und
  Ausbildungshalle. Die Modelle aus dem Download des Nutzers dienten nur als Vorlage für Rolle und
  Dorfcharakter; Form und Texturen sind eigen (gemeinsame Palette des Kerns: Feldstein,
  Lehm/Fachwerk, Holz, Stroh, Schindel, Moos). 196–499 Dreiecke, 64-px-Texturen. Farbmarker wie
  bei der Rammenwerkstatt: je Gebäude ein eigenes Stammeszeichen als Rundschild (Haus, Axt,
  Feuerschale, Sonne, Baum, Rad, Ballon, Mond, Hammer), aus jeder Kamerarichtung mindestens eins
  sichtbar, dazu die dunkle Firstkappe mit schmaler Bogenlinie (`stamm_dach`) an allen Dächern und
  vereinzelt bemalte Knäufe (`stamm_pfosten`). Kein `Flag`, keine Ersatzflagge. Seit 2026-12-10
  haben sie Innenskelette für Bau und Zerstörung (oben, „Innenskelett“).
  Prüfbilder: `tests/diag_village_models.gd`. Nachträge 2026-12-10 (Nutzer): Schornsteine ohne
  Glut (dunkler Schlund, auch an der Esse der Feuerrammenwerkstatt), keine Bäume auf dem Dach
  der Försterei, an der Ausbildungshalle ein Podest mit dem heiligen Hammer statt des
  Schleifsteins, Reinkarnationsstätte ohne Grasfleck (sie muss auf jedem Boden passen).
  **Ausbildungshalle neu (Nutzervorgabe 2026-12-22):** sie sah aus wie eine Schmiede. Jetzt eine kleine Bretterhalle
  mit Strohdach wie Tempel und Feuertempel, vorn ein hoher Torbogen mit Holzkämmen (ein halbes Zahnrad), rechts ein
  Gerüst mit zwei ineinandergreifenden Zahnrädern, im Hof eine Sonnenuhr und eine Werkbank. Der Hammer bleibt das
  Zeichen (Scheitel des Bogens, Nabe je eines Kammrads an drei Wänden). Kein Schornstein, keine Esse, kein
  Steinpflaster, kein Podest mehr.
  **Feuertempel aus Holz (Nutzervorgabe 2026-12-28):** Feuertempel, Tempel und Kaserne sollen weniger aus Stein und mehr
  aus Holz sein; der Feuertempel ist der erste. Wände aus Bohlen mit dunklen Eckpfosten und Balkenkreuzen, Torhaus als
  Balkenrahmen, niedrige Blockwände statt der Steinmauern, Feuerpfeiler aus Holz, Bohlenweg statt Pflaster; Stein nur
  noch als niedriger Sockel und unter den Pfeilern. Keine Glut im Tor, zwischen den Dächern 16 Fenster statt der
  Lehmwand (gemalt, leuchten nicht), Torflügel 9 cm dick, auf jeder Schale eine einzelne große Flamme. Grundfläche,
  Dächer, Schilde, Effekte und Innenskelett unverändert; mit der Flamme 5,58 m hoch (vorher 4,95 m), 1004 Dreiecke.
  **Tempel aus Holz (2026-12-28):** helles Holz, damit er friedlich wirkt und sich vom dunklen Feuertempel abhebt.
  Dielenterrasse auf kurzen Stützen statt der Steinplatte, Wände aus hellen Brettern statt Lehm, Türbogen mit
  geschnitztem Rautenband, niedriges Geländer hinten und an den Seiten, vorn offen. Kirchenfenster, Dächer, Schilde,
  Knauf, Effekte, Maße und Innenskelett unverändert; kein Stein mehr, 544 Dreiecke.
  **Kaserne aus Holz (2026-12-28):** Turm als Blockbau aus liegenden Stämmen auf einer Schwelle, mit acht Eckpfosten und
  fünf dunklen Luken im Holzkragen; Hütte mit Blockwänden statt Lehm auf Steinsockel; Torflügel 8 cm dick; im
  Feuerbecken (als Einziges noch aus Stein) dunkle Kohle und eine einzelne Flamme wie am Feuertempel. Palisade, Dächer,
  Schilde, Hof, Effekte, Maße und Innenskelett unverändert, 590 Dreiecke (vorher 382).
- **Holzstapel-Sprite** (Nutzervorgabe 2026-12-06, `WoodPile`): der volle Stapel (5 Holz) ist
  knapp unter 1 m lang (0,95 m) und passt auf eine Kachel; vorher 1,3 m. Ein kleiner Stapel
  bleibt so groß wie bisher (ein Stamm 0,24 m), der Stapel wächst nur langsamer
  (`SCALE_MIN` 0,8 → `SCALE_MAX` 1,05, vorher bis 1,45). Die Stämme sind mit 32 statt 16 px
  gezeichnet (Rinde mit Licht oben und Schatten unten, ein paar Furchen, helle Schnittfläche mit
  Ring), gleiche Weltgröße des Sprites; die Bilder werden je Menge einmal erzeugt und geteilt.
  Stapel mit 1–2 Holz liegen mittig im Sprite (vorher am linken Rand). Die Holzstation stellt
  neue Stapel auf den ersten freien Platz (`WoodDepot._free_slot`), nicht mehr auf Platz Nr.
  „Anzahl Stapel“, der nach einem verbrauchten Stapel noch belegt sein konnte.
- **Baumvariationen** (Nutzervorgabe 2026-12-28): Der Nadelbaum (`TreeType.STANDARD`) ist eine **Fichte** (`tree.glb`) oder
  **Kiefer** (`tree_pine.glb`), der Laubbaum (`LEAF`) eine **Linde** (`tree_leaf.glb`) oder **Birke** (`tree_birch.glb`). Die
  bisherige Tanne und der bisherige Laubbaum sind entfernt. Variationen sind nur Optik: Wachstum, Holz, Abstand und
  Vermehrung gehören zum Baumtyp. Welche ein Baum zeigt und wie er gedreht steht, entscheidet seine Kachel
  (`Balance.TREE_TYPE_PARAMS.variants`, `TreeResource.model_path()`, Hash statt `randf()`), je zur Hälfte; nach dem
  Laden sieht der Wald gleich aus. Die Planeten im Kampagnenmenü mischen sie ebenso (`DiscPlanet._scatter_trees`).
  Gebaut von `tools/gebaeude/modelle/wald.py`, 148 bis 192 Dreiecke. Im Handbuch heißt die Tanne jetzt „Nadelbaum“;
  wo diese Spezifikation „Tanne“ sagt, ist der Nadelbaum gemeint.
  Am selben Tag (Nutzervorgabe) auch für **Bambus** (grüner Horst oder Goldrohrbambus, `tree_bamboo_gold.glb`), **Palme**
  (Kokospalme oder Fächerpalme, `tree_palm_fan.glb`) und **Farn** (Wurmfarn aus `ferns.glb` oder Adlerfarn,
  `decor/ferns_bracken.glb`, je zwei Größen). Hier bleiben die bisherigen Modelle und die neuen kommen dazu. Die Farne der
  Dornwildnis (Bodendeko) zeigen weiter nur den Wurmfarn.
- **Baummodelle** (Nutzervorgabe 2026-12-06; Tanne und Laubbaum seit 2026-12-28 ersetzt, siehe oben): Tanne, Laubbaum und Bambus
  (`assets/models/trees/tree.glb`, `tree_leaf.glb`, `tree_bamboo.glb`) baut ebenfalls
  `tools/gebaeude/gebaeude_bauen.py` (`-- baeume`), mit eigenen 64-px-Texturen, Low-Poly
  (80–116 Dreiecke). Gegenüber den alten Bäumen: Bambus schmaler (vier dünne Rohre mit
  Blattfächern, gut 1,3 m statt 1,6 m breit), Tanne mit dickerem Stamm und zwei Nadelstufen,
  Laubkrone unregelmäßig, aber ruhig (11 Ecken je Ring, leicht gewürfelt, gelappte Unterkante;
  Textur warmes Oliv mit dunklen Furchen wie die alten Bäume). Die alten Kacheln trugen bunte
  Markierungspixel in den Ecken, die als helle Punkte an den Modellkanten zu sehen waren.
  Prüfbilder: `tests/diag_tree_models.gd`. Seit 2026-12-11 kommt die Palme dazu
  (`tree_palm.glb`, `-- palme`, 154 Dreiecke): schlanker gebogener Stamm mit Blattnarben, acht
  gefaltete Wedel, drei Kokosnüsse.
- **Luftschiff-Modell** (Nutzervorgabe 2026-12-07): `assets/models/units/airship.glb` baut
  `tools/fahrzeuge/fahrzeuge_bauen.py` (`-- luftschiff`) aus dem gelieferten Rohmodell
  (kantiger Ballon über offener Gondel, 32-px-Texturen). Der Ballon soll **in der Stammesfarbe**
  sein, nicht fest blau: das Bauskript trennt die Hülle als Knoten `Flag` ab und macht ihre beiden
  blauen Texturen zu Graustufen (Helligkeit, hellstes Zwanzigstel = weiß, Gamma 0,8);
  `CrewedVehicle._paint_flag()` multipliziert eine texturierte `Flag` je Fläche mit der Farbe, so
  bleibt das Wellenmuster sichtbar (eine Flagge ohne Textur wird weiter flach eingefärbt).
  Unbemannt ist der Ballon grau wie jede neutrale Fahrzeugflagge. Größe wie geliefert
  (2,4 × 2,85 m, 3,85 m hoch, Deck 1,37 × 2,7 m) — kleiner als der Platzhalter, die Passagierplätze
  (±0,44 m, Ränge 0,85 m) passen; Deckboden auf `Airship.DECK_Y` gehoben (geliefert 0,5 m). Der
  Bodenschatten richtet sich nach dem Modell (`Airship._model_footprint`). Prüfbilder:
  `tests/diag_vehicle_models.gd` (`7_luftschiff`, `8_luftschiff_nah`).
- **Weitere Gebäude:** **Förster** (Setzlinge/Holzwirtschaft, Phase 7d),
  **Katapultwerkstatt** (**12 Holz**, 7×4; Katapult **6 Holz**, bis 2026-12-29 5) und **Feuerrammenwerkstatt** (**8 Holz**,
  **3×6** — schmale Front, tiefe Halle, beide Phase 7f; Feuerramme **3 Holz**; jeder ihrer Feuerstöße macht seit 2026-11-21 jeder getroffenen Einheit **einmal 5 Schaden flach** — auch wer aus dem Strahl läuft und zurückkommt, erst der nächste Stoß trifft wieder —, dazu der Brand wie bisher, `FIRERAM_BURST_DAMAGE`; eigene Einheiten seit 2026-12-12 ohne Flachschaden, nur der Brand), **Luftschiffwerft** (18 Holz;
  Luftschiff **7 Holz**; Werte vom 2026-11-21, vorher Rammenwerkstatt 10, Werft 20, Katapult 6, Ramme 4, Luftschiff 8),
  **Wachturm** (4 Holz, seit 2026-12-21 5, 2 Besatzungsplätze mit Reichweitenbonus, Phase 7h),
  **Holzstation** (1 Holz, 1×1, Lager für 25 Holz = fünf Stapel, seit 2026-12-06; vorher 20).
  - **Genesisgolem-Holz einlagern** (Nutzervorgabe 2026-12-06): liegt der Holzstapel eines eigenen
    Genesisgolems höchstens **24 m** vom Rand einer eigenen Holzstation mit freiem Platz
    (`GENESIS_GOLEM_DEPOT_HAUL_RANGE`), schickt der `BuildingManager` jede Sekunde **untätige Braves**
    im Umkreis von 30 m um die Station los (`_recruit_golem_haulers`, `Brave.order_golem_haul`): sie
    holen je 3 Holz beim Golem und legen es in die Station — so viele, wie Gänge fehlen, höchstens **4**
    je Station (`GENESIS_GOLEM_DEPOT_HAULERS`) —, bis der Golem leer, die Station voll oder er außer
    Reichweite ist. **Rang unter Baustellen, Ausbauten und Werkstätten:** der Baustellen-Ruf läuft
    vorher, Schlepper ohne Last zählen für ihn und für die KI als frei (`Brave.is_free_worker`), und
    solange eine Baustelle, ein Hüttenausbau oder eine besetzte Werkstatt in 24 m um den Golemstapel
    Holz braucht, ruht das Einlagern (`GenesisGolem.wood_wanted_nearby`; Reparaturen zählen nicht).
    Jedes Abholen setzt seine 30-s-Frist bis zum Holzessen zurück. Der Gang wird nicht gespeichert:
    nach dem Laden ruft der nächste Durchlauf neu.
- **Schutz der Turmbesatzung** (2026-12-29). In beiden Wachtürmen bleibt die Besatzung
  auf der Plattform sichtbar. Sie nimmt dort keinerlei Schaden, auch durch Flächenangriffe,
  Katapultdruckwellen, Lava oder Flammen. Beim Einzug erlischt ein bestehender Brand.
  Die Besatzung kann weder in Panik geraten noch umgeworfen, bekehrt oder hypnotisiert werden.
  Der Schutz beginnt mit der Aufnahme in den Turm (`Unit.is_tower_crew()`) und endet beim
  Verlassen. Schon der Treffer, der sie hinauswirft, kann sie verletzen oder töten.
- **Zauberbann des Wachturms** (Nutzervorgabe 2026-12-07, Phase 10m,
  `plans/10m_watchtower_spell_ward.md`): ein **bemannter** Wachturm — egal mit wem (Krieger,
  Feuerkrieger, Prediger, Schamanin) — verbietet **gegnerischen** Schamaninnen jeden Zauber,
  dessen **Zielpunkt** im Umkreis von **12 m** um die Turmmitte liegt
  (`Balance.WATCHTOWER_SPELL_WARD_RADIUS` = Feuerkrieger-Reichweite 9 m + Turmbonus 3 m, flach
  gemessen, Grenze inklusive). Bei Flächenzaubern zählt **nur der Mittelpunkt**: eine Wirkfläche,
  die von außen in den Kreis reicht, ist erlaubt. Es gilt für **alle** Zauber (auch Golems,
  Landbrücke, Baumwachstum) und jeden fremden Stamm; eigene Türme bannen nie.
  „Bemannt“ heißt nutzbar und mit Besatzung (`Watchtower.wards_spells`): eine Baustelle nimmt
  keine Besatzung, und ab Schadensstufe 2 (`WATCHTOWER_EJECT_STAGE`, bis 2026-12-28 Stufe 1; verstärkter Turm 3) wird sie ohnehin ausgeworfen — der Bann fällt damit
  weg, ebenso sobald die letzte Besatzung aussteigt. Abfrage `BuildingManager.spell_ward_at` /
  `TribeCommands.spell_ward_at` (Turmregister `BuildingManager.watchtowers`).
  - **Befehl:** Ein Zauber mit Ziel im Bann wird verweigert (`TribeCommands.cast_spell` und
    `Shaman.order_cast`): kein Mana, keine Ladung, die Schamanin wird nicht unterbrochen. Das
    gilt auch für Zauber aus dem eigenen Turm und vom Luftschiffdeck.
  - **Unterwegs:** `Shaman._tick_cast` prüft **jeden Tick bis zur Abgabe**, also auch im
    Wind-up. Wird ein Turm fertig und bemannt, während sie hinläuft, oder fährt ein verfolgtes
    Ziel in einen Bann, bricht der Zauber ab (Zustand IDLE, `Events.spell_warded`) — ohne
    Ladungsverlust, denn die Ladung geht erst bei der Abgabe weg. Nach der Abgabe tritt ein
    verzögerter Effekt (`Spell.DelayedEffect`) noch ein. Wandernde Effekte (Tornado, Schwarm,
    Lava) dürfen in einen Bann hineinlaufen.
  - **Anzeige beim Zielen** (`SpellTargeting`): rote Kreise um jeden bemannten Gegnerturm,
    über einem gebannten Punkt werden Zielring und Wirkflächenringe rot (auch bei den
    Quadrat-Zaubern) und das Label „Wachturm bannt Zauber“ erscheint. Ein abgelehnter Klick lässt
    den Kreis blinken, der Zielmodus bleibt scharf; ein unterwegs abgebrochener Zauber lässt
    den Kreis ebenfalls blinken.
  - **Folge:** Ein bemannter Turm ist selbst kein Zauberziel. Gegenmittel: Katapult (16 m),
    Sturmangriff (wirft die Besatzung raus), Flächenzauber von außen.
- **Reinkarnationsplatz:** Respawn-Ort der Schamanin (siehe §4). **Gelände beim Erscheinen (Nutzervorgabe 2026-12-06):** erscheint die Schamanin, wird der Kreis zuerst aus dem Wasser gehoben — auf mindestens **1 m über dem Meeresspiegel**, falls er tiefer abgesunken ist (`ReincarnationSite.level_height`, `Balance.REINCARNATION_MIN_ABOVE_WATER`) —, dann wird alles im **Umkreis von 7 m** um seine Mitte auf diese Höhe gebracht, gehoben oder gesenkt (`level_plan`, `REINCARNATION_LEVEL_RADIUS`); ringsum schließt eine Böschung von höchstens 1 m je Meter an (`REINCARNATION_LEVEL_SLOPE`, höchstens 20 m weit), andere Gebäude (Grundfläche + 1 Zelle) bleiben unberührt. Das Einebnen läuft als `TerrainMorph` über die letzte Sekunde vor dem Erscheinen (`REINCARNATION_LEVEL_DURATION`), damit sie auf dem fertigen Boden steht; die Respawn-Zeit bleibt 20 s. Die Welt reicht der Kreis über `BuildingManager.spell_context` (von `Main` gesetzt; in nackten Testwelten fehlt er, dann bleibt das Gelände). **Kartenstart (Nutzervorgabe 2026-12-12):** in jedem Modus, in dem die Schamanin an ihrem Kreis beginnt (Skirmish, Überleben, Startmission), steht sie nicht vom ersten Bild an da, sondern erscheint aus dem Kreis wie nach einem Tod: `Main._spawn_shaman_near` startet den Countdown mit `ReincarnationSite.summon_shaman()` auf `Balance.SHAMAN_START_SPAWN_DELAY` = 2 s, in der letzten Sekunde wird der Boden eingeebnet, dann steht sie am Rand. Die Seitenleiste zeigt so lange „Wiederkehr in 2 s“. Ohne Kreis (Golem-Überleben, Debug-Schlacht) bleibt es beim direkten Erscheinen.
- **Gebäude-Lebenspunkte (2026-09-08):** alle Werte in `Balance` sind gegenüber der
  Vorversion **um 50 % erhöht** (Hütte 450 bis 720 je Ausbaustufe, Kaserne 600,
  Tempel 660, Feuertempel 900, Förster 375, beide Werkstätten 525, Luftschiffwerft 750,
  Holzstation 180, Wachturm 300). **Belagerungswaffen sind davon unberührt:** eine
  Zerstörungsstufe ist `ceil(30 % × max_health)`, also bleibt es bei genau **einer Stufe
  pro Katapult-/Rammentreffer** (vier Treffer = zerstört). Ebenso relativ: Blitz (+2),
  Erdbeben (+2), Tornado, Golem, Lava und die Reparaturkosten in Holz. **Nicht**
  nachgezogen wurden bewusst die Quellen mit festem HP-Betrag — Feuerkrieger-Beschuss
  (5), Feuerregen (20 je Ball) und der Nahkampf-Abriss (6 HP/s je Abreißer) brauchen
  jetzt 50 % länger.
- **Gebäudezerstörung (4 Zerstörungsstufen):** Stufe 0 = intakt. Stufen 1–3 (ab 30 % /
  60 % / 90 % Schaden): Gebäude **nicht nutzbar (keinerlei Produktion)**, per Rechtsklick
  durch Arbeiter **reparierbar** — die Reparatur kostet **Holz proportional zum
  reparierten Schaden** (`floor(Schadensanteil × Holzkosten)`, z. B. 90 % Schaden an der
  Hütte → 90 % der Hütten-Holzkosten, abgerundet); visuell brechen mit steigendem Schaden
  mehr Stücke aus dem Modell (Gebäude mit Innenskelett: Kacheln fallen ab, siehe §5
  „Innenskelett“). Stufe 4 (100 %): Gebäude **versinkt im Boden** (mit Innenskelett: zerfällt
  in Splitter) und ist zerstört, der Bauplatz ist wieder normal betretbar/bebaubar.
  Details: `plans\06_shaman_spells.md`.
- **Abriss (`Entf`, Phase 10d):** Eigene Gebäude sind abreißbar, der Auftrag ist
  **endgültig** (kein Abbrechen). Eine Baustelle **ohne Baufortschritt** ist sofort weg
  und gibt **100 %** des eingesetzten Holzes zurück; alles andere wird eine
  **Arbeiter-Aufgabe** mit **75 %** Erstattung — der Baufortschritt läuft rückwärts, die
  Baustufen (Gebäude im Gerüst, dann Gerüststufen) laufen sichtbar zurück und das Holz kommt **portionsweise** als Bodenstapel am
  Bauplatz an. Ein abzureißendes Gebäude ist **nicht nutzbar** (Besatzung/Trainees werden
  lebend ausgeworfen) und zeigt seinen Abriss über den **roten** Fortschrittsbalken.
  Der **Reinkarnationsplatz ist nicht abreißbar**.
- **Bauverfall (Phase 10d):** Eine Baustelle, die **2 Minuten** keinerlei Fortschritt macht
  (kein Holz, keine Planierung, kein Aufbau), **verfällt** und gibt ihr geliefertes Holz
  am Platz zurück. Das räumt unerreichbare und vergessene Bauplätze wieder ab.
- **Erreichbarkeit (Phase 10d):** Bauarbeiter werden **nur** für Baustellen angeworben, die
  sie zu Fuß erreichen können (gleiche Navigationsinsel). Ein Arbeiter, dem das Gelände
  seine Baustelle wegnimmt (Landbrücke, Erdbeben, Absinken), legt sein Holz ab und
  beendet den Auftrag statt hängen zu bleiben.

### Palme und größere Bäume (Nutzervorgabe 2026-12-11)

- **Palme** (`TreeResource.TreeType.PALM`, `Balance.TREE_TYPE_PARAMS[3]`): wächst nur auf Sand
  (`TerrainData.is_sand`: über dem Meer, unter dem Grasband), dort 1,5-mal so schnell wie die Tanne,
  höchstens Stufe 3 = 3 Holz. Abseits vom Sand pausiert sie und sprosst nicht; Abstand, Dichtegrenze
  und Vermehrung sind wie beim Standardbaum. Die Försterei pflanzt weiter nur Standardbäume.
- Jede Art hat seitdem einen **Heimatboden** (`home`: `grass` oder `sand`); die Schlüssel heißen
  `growth_home`/`repro_home`/`home_only` (vorher `*_grass`/`grass_only`), das Merkmal am Baum
  `on_home` (vorher `on_grass`).
- **Kartenstart**: auf Sandzellen ist ein wilder Baum zu 75 % eine Palme (`TREE_PALM_SHARE`), sonst
  eine Tanne. Dazu je Standardkarte drei Palmengruppen am Strand mit 3–6 Palmen
  (`TreeManager.spawn_palm_groves`, `TREE_PALM_GROVE_*`), skaliert wie die Haine.
- **Baumgröße**: ausgewachsene Bäume sind doppelt so groß (`TREE_FULL_SCALE = 2,0`): Nadelbaum 4,6 m,
  Laubbaum 4,9 bis 5,2 m, Palme 5,5 m, neben 1,44 m hohen Einheiten und 3–5 m hohen Hütten. Der Bambus
  wächst nur auf das 1,5-Fache (`TREE_BAMBOO_FULL_SCALE`, 2,9 m; Nutzervorgabe 2026-12-11).
  Vorher waren sie mit 2,0–2,5 m kaum größer als eine Einheit. Der Setzling bleibt klein, die
  Zwischenstufen verteilen sich neu (`stage_scales`). Der Laubbaum wird dabei in der Breite auf 75 %
  gestaucht (`girth`): doppelt so groß wäre er 5,1 m breit und ein Hain ein geschlossenes Dach, unter
  dem keine Einheit zu sehen ist. Größere Kronen verdecken Einheiten trotzdem mehr als vorher.
  Der Markierungsring rechnet jetzt mit `TREE_RING_PER_SCALE = 1,0` (ausgewachsen 2,0 m, vorher 1,6 m).
- Prüfung: `tests/test_trees.gd`, Optik `tests/diag_tree_models.gd`.

### Dornbusch (Nutzervorgabe 2026-12-21)

- „Dornbüsche können sogar angreifbare Hindernisse sein“: eigene Baumart `TreeResource.TreeType.THORN`
  (`Balance.TREE_TYPE_PARAMS[4]`, Modell `assets/models/decor/thorn_bush.glb`, 2,7 m breit, 1,2 m hoch). Er wächst
  und vermehrt sich nicht (alle Faktoren 0), steht voll da (Stufe 2 = 2 Holz) und wird von Welten oder
  Missionen gesetzt (`MissionDirector.place_thorns`), seit 2026-12-22 auch beim Start einiger Skirmish-Karten
  (`MapFlora`, §3 „Abschnitte der Skirmish-Karten“), nie von der Försterei. Jeder Busch steht nach seinem Ort
  gedreht und leicht versetzt.
- Als einzige Baumart **sperrt** er Boden: die 3 × 3 Zellen um ihn (`blocks` 1) gehen über
  `NavGrid.fill_solid_region` zu wie ein Grundriss. Niemand läuft hindurch, nichts wird darauf gebaut. Die
  Sperre zählt je Zelle (`TreeManager._blocked`), überlappende Büsche eines Dickichts öffnen eine Zelle erst,
  wenn der letzte fort ist.
- **Wegräumen:** Braves roden ihn wie einen Baum (Rechtsklick, auch Holzholen der KI): Sie stehen dabei außerhalb
  der gesperrten Zellen (`TreeResource.reach_extra`), der erste Hieb lässt ihn schrumpfen, der zweite räumt ihn
  ab, die 2 Holz bleiben liegen. Feuer (Zauber, Lava) brennt ihn wie jeden Baum nieder. Danach ist der Weg frei.
  Kampfeinheiten greifen ihn nicht an (dafür wäre er ein neutrales Gebäude geworden, das an rund 77 Stellen
  der Gebäude-Logik berücksichtigt werden müsste).
- **Geschlossene Hecken (2026-12-24):** Die nächste freie Zelle eines Busches kann jenseits der Hecke liegen; früher galt er dann als
  unerreichbar, und eine Gruppe rodete nur die erste Reihe. Jetzt sucht `TreeManager.approach` einen Platz am Busch auf der Seite des
  Arbeiters. Ein Klick auf einen Busch mitten in der Hecke beginnt mit dem nächsten erreichbaren (`first_bush`, bis 12 m). Beim
  Flächenauftrag wartet, wer gerade keinen Platz findet, solange andere dort noch roden (`is_hedge_worked`).
- Handbuch: Eintrag „Dornbusch“ unter „Bäume“.
- Prüfung: `tests/test_trees.gd` (Sperre, Überlappung, kein Wachstum), `tests/test_economy.gd`
  (`test_brave_clears_a_thorn_bush`), `tests/test_mission.gd` (`test_wolf1_thickets_and_logs`),
  `tests/test_harvest_area.gd` (Hecke von beiden Seiten, Klick in die Mitte).

### Magische Dornen und die Feuerramme (Nutzervorgabe 2026-12-24, Mission I.5)

- Vorgabe: „undurchdringliche Dornen“, die nur die Feuerramme vernichtet; sie sehen etwas anders aus als normale, und die
  Ramme greift sie mit Rechtsklick an.
- Eigene Baumart `TreeResource.TreeType.MAGIC_THORN` (`Balance.TREE_TYPE_PARAMS[6]`, `ram_only`, Modell
  `assets/models/decor/magic_thorn_bush.glb`, 2,3 m hoch: fast schwarzes Laub, violett leuchtende Ranken und Beeren). Sie sperrt
  3 × 3 Zellen wie der Dornbusch, wächst nicht, gibt **kein Holz** und zählt nirgends als Baum in der Nähe oder als Hain
  (`TreeResource.is_wood_tree`). Gesetzt wird sie nur von Missionen (`MissionDirector.place_thorns` mit `type`).
- **Nichts anderes schadet ihr:** Braves und Genesisgolem können sie nicht fällen, Tiere nicht fressen, der Wirbelsturm reißt sie
  nicht aus, Bolzen prallen ab. Feuerball, Blitz, Lava, Vulkan und der Atem der Drachenmaid züngeln kurz an ihr hoch
  und gehen aus (`singe`, `SINGE_TIME` 0,7 s). Nur steigendes Meer nimmt sie mit.
- **Flamme der Feuerramme:** jeder Flammenstoß nimmt jedem getroffenen Busch eine Stufe, sichtbar am Schrumpfen, der dritte
  entzündet ihn (`TreeManager.sear_in_radius`, `TreeResource.sear`); je Stoß zählt ein Busch einmal. Der Boden wird frei, wenn
  er niedergebrannt ist.
- **Rechtsklick mit der Feuerramme auf Dornen**, magische und normale (`FireRam.order_burn_thorns`): Sie fährt an die Hecke heran,
  brennt den nächsten Busch nieder und nimmt dann von selbst den nächsten, bis im Umkreis von 5 m um den angeklickten
  Busch (`FIRERAM_THORN_CLEAR_RADIUS`) keiner mehr steht. Durch eine drei Büsche tiefe Hecke gibt das eine Bresche, durch die ein
  Fahrzeug passt. Jeder andere Befehl beendet das. Mit Umschalt kommt der Auftrag in die Warteschlange. Normale Dornen
  brennen beim ersten Stoß und lassen kein Holz übrig.
- Ist eine Ramme in der Auswahl, bekommt nur sie den Befehl; die anderen bleiben stehen, weil die Flamme auch eigene Leute trifft.
  Der Mauszeiger zeigt dann das Schwert. Ohne Ramme ist der Klick auf magische Dornen ein Laufbefehl.
- Handbuch: Eintrag „Magische Dornen“ unter „Bäume“.
- Prüfung: `tests/test_trees.gd` und `tests/test_fire_ram.gd` (Abschnitte „Magic thorns“ und „Thorns“), Bilder mit
  `tests/diag_thorns_look.gd`.

### Farn (Nutzervorgabe 2026-12-22)

- Eigene Baumart `TreeResource.TreeType.FERN` (`Balance.TREE_TYPE_PARAMS[5]`, Netze aus `ferns.glb`, ausgewachsen rund
  2,4 m breit). Wächst überall **außer auf Sand**, also auf Gras und Fels (auch
  beim Kartenstart), aber nicht am Fuß des Grasbands, der noch wie Sand aussieht.
- **Holz** nur auf der höchsten von vier Wachstumsstufen, und zwar **1**. Darunter ist er kein Holz: Fällaufträge
  lassen ihn stehen, er bekommt keinen weißen Ring, Klicks gehen durch ihn hindurch auf den Boden
  (`is_fellable`, `_sync_click_body`). Setzlinge der Försterei verhalten sich wie bisher.
- **Vernichtet** wird er auf jeder Stufe: ein Bolzen räumt ihn ganz ab (und fliegt ohne Verlust weiter), Feuer, Lava
  und Wirbelstürme wie bei jedem Baum.
- **Wachstum** immer doppelt so schnell wie die Tanne. **Vermehrung** doppelt so schnell; steht ein anderer Baum
  höchstens `FERN_TREE_RADIUS` (5) Zellen entfernt, halbiert sich die Chance (`TreeManager.repro_chance`).
- **Ohne Mutterfarn** (Nutzervorgabe 2026-12-28: „auch spontan wachsen auf den Flächen, wo er sonst wächst“): Im Skirmish
  und im Überleben keimt Farn von selbst in den Farnabschnitten der Karte (`MapFlora.share`, dieselben wie beim Start; §3
  „Abschnitte der Skirmish-Karten“). Er kommt also wieder, wo Feuer oder Arbeiter den letzten genommen haben. Die Zelle muss einen Spross
  tragen können: freier Boden, kein Sand, kein Bauplatz, nicht verbrannt, Abstand, höchstens 6 Farne in der Nachbarschaft, Platz unter
  der Obergrenze. Neben Bäumen halbe Chance, Regen und „Baumwachstum“ wirken mit (`TreeManager.wild_fern_chance`). Tempo:
  je passende Zelle im Mittel alle `FERN_WILD_SECONDS_PER_CELL` (90 000 s), das sind auf der Insel einer in rund 90 s,
  auf dem Seenland drei und auf dem Kontinent dreizehn je Minute. Auf dem Plateau (kein Farn vorgesehen) und in der Kampagne keimt keiner.
- **Kein Hindernis:** Einheiten laufen hindurch, auch die KI baut darüber. Auf einem **Bauplatz** räumen die Arbeiter
  alle Farne jeder Stufe ab (`TreeManager.clear_tree`, 0,8 s je jungem Farn), Holz gibt nur der ausgewachsene. Das
  gilt seitdem auch für Setzlinge auf dem Bauplatz: ein Hieb, kein Holz.
- **Unterwuchs** (eigene Entscheidung, damit Farne den Wald nicht verdrängen; `is_undergrowth`): Farne zählen nicht
  als Baum für Abstand, Dichte und Vermehrung der anderen Arten, für die Försterei, für „Holz in der Nähe“ der KI
  und auf der Minimap. Für die Tiere zählen sie mit (§4 „Obergrenze nach Bäumen“). Sie haben eine eigene Obergrenze
  neben der der Bäume (`fern_cap`, unten).
- Die Farne der Dornwildnis (Kampagne I.1) sind weiter reine Bodendeko.
- Prüfung: `tests/test_fern.gd`.

### Obergrenzen für Bäume und Farne (Nutzervorgabe 2026-12-22)

| Skirmish-Karte | Wilde Bäume (`MapGenerator.max_trees`) | Farne (`TreeManager.fern_cap`) |
|---|---|---|
| klein (Insel, Plateau) | **1000** | 474 |
| mittel (Seenland, Große Insel, Flusstal, Vulkanwelt) | **4000** | 949 |
| riesig (Kontinent, Inselreich, Vier Rampen) | **8000** | 1342 |

- Farne = Wurzel der Baumobergrenze × 15 (`FERN_CAP_FACTOR`). Vorher galten überall 1000 Bäume. Kampagnenwelten bleiben
  vorerst bei `TreeManager.MAX_TREES` (1000); die Zahlen gelten dort als Richtwert (`set_max_trees`).
- **Anteil je Gebiet:** auf mittleren und riesigen Karten ist die Obergrenze auf Felder von 72 × 72 Zellen verteilt
  (`TREE_REGION_CELLS`), nach deren begehbarer Fläche. Ein Spross braucht Platz in seinem Feld (`has_room_at`): Wald
  wächst dort nach, wo gefällt wurde, nicht irgendwo. Kleine Karten sind ein einziges Feld. Setzlinge der
  Försterei fragen nicht nach der Obergrenze.
- **Gemessen** (`tests/benchmark_tree_cap.gd`, 60 Minuten, niemand fällt): die Dichteregel stoppt den Wald von selbst bei
  8 bis 10 % der begehbaren Zellen. Insel 971, Plateau 1000, Seenland 3672, Große Insel 3733, Flusstal 4000, Vulkanwelt
  4000, Kontinent 8000, Inselreich 7347, Vier Rampen 1523 (viel Fels ohne Vermehrungspartner). Farne bleiben neben so viel
  Wald weit unter ihrer Grenze (Insel 64, Kontinent 522).
- **Rechenzeit:** nur wachsende und brennende Bäume kosten je Takt etwas (`_growing`, `_burning`; die Bäume melden sich
  selbst), höchstens 600 je Takt reihum, jeder mit der seit seinem letzten Zug vergangenen Zeit. Die Vermehrung ist
  gleichmäßig über die 5 s verteilt. Kontinent: 0,6 bis 0,7 ms je Takt nach 10 Minuten, unter 0,1 ms im fertigen Wald (vorher rund
  1 ms bei 1000 Bäumen). Feuer, Stürme, Verformung, Hain- und Baumsuche der KI fragen nur noch die Bäume in der Nähe, die
  Minimap zeichnet alle Bäume als ein Bild (`Minimap.tree_image`, höchstens alle 2 s neu).
- Prüfung: `tests/test_tree_cap.gd`.

### Bauen über Bäumen (Nutzervorgabe 2026-12-10)

- Ein Bauplatz darf dort gesetzt werden, wo Bäume stehen (`TribeCommands.place_building` und der Geist im Baumenü
  rufen `can_place_at(..., allow_trees = true)`). Die Startbasen und die Platzsuche der KI verlangen weiter freien
  Boden (Vorgabe `allow_trees = false`).
- Die Bäume auf dem Grundriss werden **zuerst gefällt**, erst dann wird eingeebnet: `Building.needs_flatten()` ist
  falsch, solange `has_site_trees()` gilt. Die Arbeiter der Baustelle fällen sie selbst (`Brave._claim_site_tree`,
  Baum mit den wenigsten Händen zuerst, dann der nächste) und tragen das Holz wie jedes andere zur Baustelle. Sie
  fällen auch dann, wenn die Baustelle kein Holz mehr braucht.
- Ein brennender Baum wird nicht gefällt, blockiert das Einebnen aber, bis er abgebrannt ist. Solange Arbeiter an den
  Bäumen sind, läuft die Verfallsuhr der Baustelle nicht.
- Prüfung: `tests/test_trees.gd` (Teil „Aus test_build_over_trees.gd“).

### Offener Bauplatz beim Einebnen (Nutzerbericht 2026-12-11)

- Ein Bauplatz ist begehbar, solange er eingeebnet wird: von der Platzierung bis das Fundament eben ist
  (`Building._wants_open_plot`, `NavGrid.set_plot_open`). Die Zellen bleiben für andere Gebäude reserviert
  (`is_cell_blocked_by_building`), und es wächst oder wird dort kein Baum gepflanzt (`NavGrid.is_cell_free_ground`).
  Ist das Fundament eben, wird der Platz wieder gesperrt; ab dem ersten Holz hält `_clear_footprint` Fremde fern.
- Vorher war der Platz von Anfang an gesperrt, und die Arbeiter erreichten ihre Zellen nur im direkten Lauf vom
  Rand. Lag der Eingang an einem Hang, wurde die eingeebnete Kante zu einer Stufe, die niemand mehr umlief; die
  restlichen Zellen blieben liegen, bis sie nach `FLATTEN_CELL_TIMEOUT` verfielen.
- Ein Arbeiter auf dem eigenen Platz gilt weiter als erreichbar (`Building.worker_can_reach`), und zwischen zwei
  Zellen desselben Platzes läuft er direkt, wenn halb eingeebneter Boden den Weg kurz abschneidet (`Brave._seek`).
- **Weg zum Eingang (Nutzervorgabe 2026-12-11):** Die Tür muss nach dem Einebnen vom Umland aus erreichbar
  sein. Beim Platzieren sucht die Baustelle ab der Eingangszelle den kürzesten Weg aus Zellen (Breitensuche,
  höchstens `Balance.ENTRANCE_PATH_MAX_CELLS` = 12), dessen eingeebnetes Ende an begehbaren Boden des Gebiets grenzt,
  von dem aus der Platz bedient wird (`Building._plan_entrance_path`). Entlang des Wegs wird der Boden auf die
  Fundamenthöhe hin abgetragen oder aufgeschüttet, je Schritt Abstand vom Platz höchstens
  `ENTRANCE_PATH_SLOPE` = 0,9 m Abweichung: eine Rampe den Hang hinauf oder ein Graben an der Wand entlang, je
  nachdem, was kürzer ist. Boden, der schon passt, bleibt unberührt; auf ebenem Boden ist der Weg nur die
  Eingangszelle (bündig wie bisher). Die Wegzellen gehören zur Einebnung (`_flatten_remaining`, Zielhöhe je Ecke in
  `_vertex_goal`), ihre Arbeiter zählen dort als auf der Baustelle (`Building.work_rect`).
- **Bauplan:** Ist kein Weg möglich (Klippe, Meer, ein anderes Gebäude im Weg, dessen Fundament verformt würde,
  Tür über Wasser), lehnt `TribeCommands.can_place_at` den Platz ab; der Bauplan wird rot. Das gilt für Spieler,
  KI-Platzsuche und Startbasen gleich. Planung und Prüfung teilen sich `EntrancePath`
  (`scripts/buildings/entrance_path.gd`) und kommen auf demselben Gelände zum selben Weg. Hat sich das Gelände bis
  zum Bauen verändert und es gibt keinen Weg mehr, wird außerhalb des Grundrisses nichts eingeebnet. Vorher wurde
  die Eingangszelle immer bündig gemacht und war am Hang eine Mulde zwischen dem fertigen Gebäude und einer zu
  hohen Stufe.
- Kosten: Die Suche bricht Zweige ab, die sich nicht begehbar einebnen lassen. Gemessen auf einer erzeugten Karte
  (3000 zufällige Plätze): im Mittel 20 µs (4 × 4) bzw. 54 µs (8 × 8), höchstens 1,2 ms.
- **Hängende Braves vor der Tür (2026-12-12):** Ab `Unit.COMBAT_DIRECT_RANGE` (2,5 m) gehen Einheiten gerade
  auf ihren Punkt zu (`Unit._approach`). Neben einer eingeebneten Tür ist die Nachbarzelle oft zu steil; Braves
  auf dem Weg in eine Hütte blieben dort stehen (im Spielstand-Rundlauf als verlorener Hüttenauftrag sichtbar).
  Ist der gerade Schritt blockiert, nimmt die Einheit jetzt den Pfad und folgt ihm bis zum Ende
  (`_approach_detour`).
- **Startgebäude (Nutzervorgabe 2026-12-12):** Alle Gebäude, die eine Karte beim Start fertig mitbringt
  (Reinkarnationsplatz, Hütte, Totem, die Hütten im Überleben, Startmission samt Wachtürmen), stehen auf
  ebenem Fundament mit erreichbarer Tür, als hätte ein Bautrupp sie gebaut: `BuildingManager.place_start`
  plant wie eine Baustelle (`init_construction`, also Fundament und Weg zum Eingang) und ebnet alles sofort ein
  (`Building.level_foundation_now`), dann ist das Gebäude fertig. `place(..., pre_built)` allein lässt das
  Gelände unberührt; so stellt der Spielstand seine Gebäude wieder her.
- Prüfung: `tests/test_open_plot.gd`, `tests/test_start_buildings.gd`; im laufenden Spiel
  `tests/diag_start_spawn.gd -- skirmish|survival|chamber`.

### Totem (Vulkanwelt, Nutzervorgabe 2026-12-10)

- Eigenes Gebäude `Totem` (`scenes/buildings/totem.tscn`, 3 × 3), nur auf der Karte Vulkanwelt: jeder Stamm hat von
  Beginn an genau eines. Es steht nicht im Baumenü, niemand baut es. Bis 2026-12-11 stand es neben der Basis
  (`TOTEM_BASE_OFFSET`, entfallen); Lage seit 2026-12-12 siehe unten.
- **Unzerstörbar** wie der Reinkarnationsplatz: kein Angriffsziel (`is_attackable()` falsch), kein Schaden durch
  Einheiten, Zauber, Lava oder Geländeverformung (`SpellContext.check_terrain_integrity` überspringt es), kein Abriss
  (`TribeCommands.demolish_building`). Es geht nur mit seinem Stamm unter (`Tribe.eliminate`).
- Gefolgsleute werden hineingeschickt wie in die Ritualkammer (Rechtsklick, sie stellen sich an, einer geht hinein)
  und **verschwinden** nach `TOTEM_SACRIFICE_TIME`. Das Opfer kostet kein Mana; gezählt wird in
  `Tribe.totem_sacrifices`. Nur eigene Braves.
- **Nachtrag 2026-12-12 (Nutzervorgabe):**
  - **Lage:** Das Totem rückt an die Mitte. Es steht auf der Linie von der Kartenmitte zur eigenen Basis,
    sein Mittelpunkt `Balance.TOTEM_PLAIN_GAP` (4 m) außerhalb des Randes der Ascheebene
    (`MapGenerator.volcano_totem_site` / `volcano_totem_cell`, gesetzt in `Main._setup_skirmish_base`). Die
    Grundfläche liegt ganz außerhalb der Ebene, der Generator legt darunter eine ebene Fläche auf Ebenenhöhe
    (`VOLC_TOTEM_PAD_R` = 6 Zellen). Die Ausbrüche der Mitte halten weiter `TOTEM_SAFE_RADIUS` (13 m) Abstand,
    ihre Lavabomben (12–19 m um den Kegel) erreichen aber das Totem und die Wartenden: dort kann man Schaden
    nehmen. Wer getroffen und umgeworfen wird, verlässt die Schlange und muss neu geschickt werden.
  - **„Ausbildungszeit“ 3:50:** `TOTEM_SACRIFICE_TIME` = 230 s (vorher 2 s). So lange bleibt der Gefolgsmann im
    Totem, dann ist er fort. Das Gebäudetempo der Schamanin verkürzt sie nicht (`Totem.work_speed` = 1).
  - **Das Opfer zählt beim Eintritt:** `Totem._admit_front` zählt `Tribe.totem_sacrifices` hoch, sobald einer
    hineingeht, nicht erst am Ende. Während er drin ist, stellen sich die nächsten an; weil 230 s < 240 s Ruhe,
    hält eine Schlange die Welt ohne Lücke ruhig.
  - **KI:** `TotemWorld._tick_ai_duty` schickt ab `TOTEM_AI_LEAD` Restzeit den nächsten Brave, sobald niemand
    *wartet*; der eine im Totem zählt nicht mehr als „unterwegs“. So steht der Nachfolger bereit, wenn der
    Vorgänger fertig ist.
  - Anzeige: der Besatzungsreiter zeigt „Wartend“, „Opfer“ und „Im Totem noch m:ss“ (`Totem.sacrifice_time_left`).
  - Prüfung: `tests/test_totem_world.gd` (`test_totem_stands_at_the_edge_of_the_middle`,
    `test_a_line_at_the_totem_keeps_the_world_calm`, `test_ai_queues_behind_the_one_inside` u. a.).
- **Modell** seit 2026-12-25 (Nutzervorgabe: „etwas besser“, ohne die Geometrie aufzublasen): `totem.glb` aus
  `tools/gebaeude/modelle/totem.py`, 458 Dreiecke (das Quader-Totem davor: 696). Achteckiger Steinsockel, darauf ein Tier mit
  offenem Maul, ein Vogel mit Hakenschnabel und Federflügeln, eine Maske mit Hörnern; Federspitzen und Stirnband in Stammesfarbe.
  Ohne die Datei baut `Totem._create_visuals` weiter die Quader. Die Augen zeigen den Zustand: ruhig, Warnung in der letzten
  Minute, Zorn (`Totem.Mood`).
- **Animation bei der Arbeit** (Nutzervorgabe 2026-12-25, `TotemLook`): Solange ein Gefolgsmann im Totem ist
  (`Totem.is_working`), heben sich die beiden oberen Köpfe um je `LIFT` (0,24 m), in den Fugen glüht es in der Farbe der
  Stimmung, die Flügel schlagen langsam, die Maske schaut nach links und rechts und die Augen pulsieren. Dazu Feuer im Maul und Glutpunkte
  um den Sockel (`totem_effekte.json`). Aufwachen und Zurücksinken dauern `WAKE_TIME` (2,5 s); wer nur ansteht, weckt es nicht.
  Reine Optik. In den Missionen der Werwölfin opfert niemand, dort ruht das Totem.
  Bilder: `tests/diag_totem_look.gd -- <ordner>`.

### Kombiwerkstätten, Technikerwerft, Bauvoraussetzungen (Nutzervorgabe 2026-12-11)
- **Werkstatt** (vorher Katapultwerkstatt): baut **Katapulte und Feuerrammen**.
  **Luftschiffwerft**: baut **Luftschiffe und Bolzenwerfer** (`Workshop.product_kinds`).
- **Fertigungsschalter je Fahrzeugtyp:**
  - Sie gelten für den ganzen Stamm (`Tribe.produce_*`, `Tribe.produces`). Standard: alle an.
  - Seit 2026-12-11 abends erreicht man sie über die Werkstatt selbst: Wählt man eine eigene Werkstatt
    oder Werft aus, zeigt ihr Reiter je Produkt einen Schalter „<Typ> fertigen“
    (`Sidebar._crew_produce_checks`). Ein Klick schaltet den Typ für alle Werkstätten bzw. Werften des
    Stammes. Vorher standen die Schalter als Kästchen vor den Limit-Zeilen im Gefolge-Reiter; dort
    bleiben nur die Limits.
  - Eine Werkstatt wählt vor dem Holzholen das nächste Produkt (`Workshop.pick_product`). Sind
    beide Typen an, wechselt sie ab; ein Typ am Stammeslimit wird übersprungen.
  - Ist keiner frei, wartet sie. Das gewählte Produkt bleibt bis zur Fertigstellung (`current_product`).
  - Der Besatzungsreiter zeigt das nächste Produkt und beide Zählstände.
- **Feuerrammenwerkstatt ausgemustert:** Sie steht nicht mehr im Baumenü und wird von der KI nicht
  mehr gebaut. Klasse, Szene und Modell bleiben; bestehende Werkstätten (Spielstände) bauen weiter
  Feuerrammen, nach Schalter und Limit. In der Startmission steht an ihrer Stelle eine Ausbildungshalle.
- **Werft nur mit Technikern:**
  - Nur Techniker nehmen dort einen Arbeitsplatz (`Workshop.accepts_worker`, `AirshipWharf`).
    Braves werden abgewiesen und laufen nur hin.
  - Als Werftarbeiter fällen Techniker auch Bäume für den Vorrat (`Technician.can_gather_wood`);
    sonst bleibt es dabei, dass sie kein Holz schlagen.
  - Die Werkstatt bleibt Sache der Braves.
- **Bauvoraussetzungen („muss stehen“, `Tribe.BUILDING_PREREQUISITES`, `Tribe.building_unlocked`):**
  - Die Luftschiffwerft braucht eine fertige Ausbildungshalle, seit 2026-12-20 die Försterei eine
    fertige Kaserne (Nutzervorgabe, Naturzweig Kaserne → Försterei; §6 „Zaubersperre“).
  - **Manazweig (Nutzervorgabe 2026-12-21):** Tempel oder Feuertempel → **Wachturm** → **Ritualkammer**.
    Der Wachturm braucht einen fertigen Tempel oder Feuertempel, die Ritualkammer einen fertigen
    Wachturm (vorher direkt Tempel oder Feuertempel); der Zauberbann des Turms passt zum Thema. Der
    Wachturm kostet seitdem 5 statt 4 Holz (`WATCHTOWER_WOOD_COST`) und hat 375 statt 300 LP
    (`WATCHTOWER_HP`, weiter 75 LP je Holz, damit der verstärkte Wachturm bei 1500 bleibt). KI: ohne Freischaltung plant sie
    keinen Wachturm (`watchtower_unlocked`); will sie eine Ritualkammer und hat keinen Turm, baut sie
    zuerst einen (`AIState.next_building_kind`).
  - Fällt die Voraussetzung, ist der Bau wieder gesperrt; bereits stehende Gebäude arbeiten weiter.
  - Das Baumenü graut den Knopf aus (Tooltip „Gesperrt — benötigt …“), `TribeCommands.place_building`
    lehnt ab.
- **KI:**
  - Sie baut die Werkstatt und vor der ersten Werft eine Ausbildungshalle; die Werft erst, wenn diese
    steht (`AIState.wharf_rung`).
  - Für fehlende Werftarbeiter schickt sie untätige Braves zur Ausbildung (`_train_technicians`) und
    besetzt die Werft mit untätigen Technikern.
  - Sie setzt auch ein Bolzenwerfer-Limit (`vehicle_caps`).
- **Spielstand:** Schalter, `max_flaks` und die Produktwahl jeder Werkstatt werden gespeichert.

### Arbeitseffekte der Gebäude (Nutzervorgabe 2026-12-11)
Ein Gebäude zeigt, dass es **besetzt ist und gerade arbeitet** (`Building.is_working()`, dazu
benutzbar und nicht gestürmt). Die Effekte sind reine Optik und ändern keine Regel.

| Gebäude | arbeitet, solange | Effekt |
|---|---|---|
| Hütte (alle fünf Stufen) | Besatzung drin ist und Braves entstehen (nicht pausiert, nicht am Bevölkerungs- oder Einheitenlimit) | Rauch aus Dachspitze, Rauchhaube, First oder Kamin |
| Kaserne | ein Brave drin ausgebildet wird | Flamme und dünner Rauch am Feuerbecken, Staub am Übungspfahl |
| Feuertempel | wie Kaserne | Flammen auf den fünf Feuerschalen, Funken aus der großen Schale |
| Tempel | wie Kaserne | seit 2026-12-20 abends: ruhiges blau-goldenes Licht (`glanz`) fällt aus den vier Kirchenfenstern der Laterne (bunt verglast mit Bleiruten, an allen Fenstern gleich; vorher Glutfenster mit aufsteigenden Lichtpunkten), goldene Lichtpunkte am Knauf |
| Ausbildungshalle | wie Kaserne | seit 2026-12-22 Späne an der Werkbank und unter den Zahnrädern (vorher Rauch und Funken) |
| Ritualkammer | wie Kaserne | violette Lichtpunkte über dem Altar |
| Totem | ein Gefolgsmann drin ist (seit 2026-12-25) | Flamme im Maul, Glutpunkte um den Sockel; dazu bewegt es sich (`TotemLook`) |
| Försterei | bezahlte Arbeiter einen Setzling ziehen oder pflanzen (nicht, wenn das Gebiet voll ist) | Blätter und grüne Lichtpunkte über dem Beet |
| Werkstatt | ein Fahrzeug im Bau ist und mindestens ein Arbeiter drin ist (nicht beim Holzholen) | Rauch aus der Esse, Sägestaub am Katapult, Funken an der Ramme |
| Luftschiffwerft | wie Werkstatt | Flamme und Funken in der Feuerschale der Gondel, weißer Dampf am Kessel des Bolzenwerfers, Sägestaub am Bogen |

- Wachturm, Holzstation und Reinkarnationsstätte haben keine Effekte (Nutzervorgabe). Die
  ausgemusterte Feuerrammenwerkstatt raucht aus ihrer Esse.
- Wo die Effekte sitzen, liefert das Modell mit: `assets/models/buildings/<kind>_effekte.json`
  aus `tools/gebaeude` (`effekt()`). Ohne Datei, also auch bei jedem Platzhalter, gibt es keine.
- `BuildingWorkFx` zeichnet je Effektart ein MultiMesh aus Billboards; die Bewegung rechnet
  `shaders/building_work_fx.gdshaderinc` aus `TIME`, nichts tickt je Bild und nichts würfelt mit
  `randf()`. Beim Start wächst die Säule über eine Partikellebensdauer aus ihrem Ursprung, beim
  Ende zieht sie ab (`gate`). Nach dem letzten Arbeitstick laufen die Effekte noch 2 s weiter
  (`BuildingWorkFx.LINGER`), damit zwischen zwei Auszubildenden nichts flackert.
- Aussehen je Art in `BuildingWorkFx.KINDS` (Rauch, Staub, Blatt, Funken, Flamme, Licht); aller
  Rauch der Karte neigt sich in dieselbe Richtung (`WIND`).
- **Modelle dazu angepasst:** Die Werkstatt hat seit der Kombiwerkstatt eine Esse im Dach und im
  Hof vorn eine Feuerramme im Bau (das Katapult steht dahinter). Die Werft hat vorn links einen
  Bolzenwerfer im Bau mit Dampfkessel; das Trockengestell steht mit einer Tuchbahn hinter der Helling.

### Bretter, Sägewerk und verstärkter Wachturm (Nutzervorgabe 2026-12-20, Paket 2)
Technik-Richtung: nach der Ausbildungshalle sägt ein Sägewerk Bretter aus Holz, das zweite Baumaterial.
- **Bretter als Material:** sie liegen in denselben Stapeln wie Holz (`WoodPile.amount` = Holz, neu
  `WoodPile.boards`), **gemischt**, zusammen höchstens `WoodPile.MAX_AMOUNT` (5) Stück. Das Sprite zeichnet je Brett
  zwei flache helle Planken mit Stirnholz unter die Stämme (`WoodPile._draw_board`). Bretter **brennen** mit dem
  Stapel und **fliegen mit dem Wirbelsturm** (`TornadoDebris.boards`). Jede Stapel-API des `WoodPileManager`
  (`deposit`, `take_from_radius`, `take_from_pile`, `add_to_pile`, `wood_in_radius`, `nearest_pile`,
  `wood_near_positions`) hat einen optionalen Schalter `boards`; ohne ihn ist alles wie vorher (Holz). Die Holzstation
  lagert beides gemischt (`store_wood(n, boards)`, `stored_boards`, `stored_total`, Kapazität 25 Stück).
  HUD: „Holz: n   Bretter: m“, sobald Bretter an der Basis liegen (`Events.boards_changed`).
- **Tragen:** höchstens 2 Bretter je Gang wie beim Holz, **nie Holz und Bretter zugleich** (`Brave.carries_boards`,
  `carried_of`, `_begin_load` legt eine Ladung der anderen Sorte vorher ab). Eigene Tragebilder `carry_boards` und
  `carry_boards_walk` (Brave und Techniker). Ein Rechtsklick auf einen Stapel nimmt zuerst Holz, aus einem reinen
  Bretterstapel Bretter.
- **Baumaterial je Gebäude** (`Building.builds_with_boards`): ein Gebäude kostet entweder Holz oder Bretter, nie
  beides. Bei einem Brettergebäude zählen `wood_cost`, `wood_delivered`, `repair_wood`, die Rückgabe beim Abriss und
  `wood_incoming()` Bretter; die Arbeiter holen sie nur aus Stapeln mit Brettern im Umkreis von
  `Balance.BOARD_FETCH_RADIUS` (60 m) um die Baustelle — Sägewerkslager und Holzstationen eingeschlossen — und
  fällen dafür keinen Baum (`Brave._best_board_pile`). Ohne Bretter steht die Baustelle still wie ohne Holz. Holz an
  der Tür zählt nicht. Ausbauten gibt es für Brettergebäude nicht.
- **Sägewerk** (`Sawmill` erbt von `Workshop`, `asset_kind` `sawmill`): 7 × 7 (bis 2026-12-20 abends 6 × 4; Nutzervorgabe: knapp unter dem Feuertempel mit 8 × 8), **12 Holz**, 450 LP, baubar mit
  fertiger **Ausbildungshalle** (`Tribe.BUILDING_PREREQUISITES`). **4 Plätze für Braves** (wohnen drin wie in der
  Werkstatt). **2 Holz → 1 Brett**, **20 Arbeitersekunden** je Brett (4 Arbeiter 5 s). Die Arbeiter halten 4 Holz
  am Eingang bereit; während gesägt wird, holen die übrigen schon Holz nach (einer bleibt an der Säge,
  `wants_outside_fetch`). Fertige Bretter kommen ins **Lager (20)**: echte Stapel auf vier festen Plätzen auf dem
  Bretterstapel des Modells (nicht anklickbar, `no_merge`: Lieferungen am Eingang mischen sich nicht hinein). Lager
  voll = die Säge ruht. **„Sägen an/aus“** ist der Pausenschalter im Besatzungsreiter (`Building.paused`).
  Zerstört bleibt das Lager als normale Stapel liegen. Werte `Balance.SAWMILL_*`.
  Die Besatzung sucht sichere, erreichbare Holzstapel bis 24 m ab Gebäudemitte (`Brave.best_safe_pile`).
  Fehlt Holz, prüft sie seit 2027-01-01 einmal pro Sekunde auf neue Stapel. Eine eigene Holzstation
  versorgt auch mehrere Sägewerke. Jedes Sägewerk verbraucht das Holz im Umkreis von 5 m um seinen
  Eingang direkt, weiter entfernt holen die Arbeiter es ab (`Sawmill.pile_reserved_by_peer`).
  Lose Stapel reserviert die nächste besetzte Werkstatt, die den jeweiligen Rohstoff verarbeitet.
  Bei gleichem Abstand entscheidet die kleinere Bauplatzkoordinate (`Workshop.pile_reserved_by_peer`).
- **Verstärkter Wachturm** (`ReinforcedWatchtower` erbt von `Watchtower`, eigenes Gebäude und Modell): 3 × 3,
  **7 Bretter** (bis 2026-12-28 4), LP nach Brettern (§5 „Lebenspunkte“, 2100), **3 Plätze** (auf 5,6 m Höhe), **18 m Sicht** statt
  15, **Zauberbann 15 m** statt 12, Abreißer bleiben 5, Reichweitenbonus +3 m bleibt. Baubar mit fertigem
  Sägewerk. Die Turmwerte sind dafür virtuell geworden (`crew_capacity`, `spell_ward_radius`, `sight_radius`,
  `platform_stand_y`); die Infoleiste steht über dem gut 7 m hohen Turm (`Building.overlay_y`).
  Maße des alten Wachturms zum Vergleich: 2 × 2, runder Steinschaft Ø ≈ 2 m bis 3,95 m, Plattform 4,45–4,75 m
  (Ø ≈ 2,1 m), Brüstung und Pfosten bis ≈ 5,4 m. Neuer Turm: Schaft Ø 2,9 m, Plattform-Oberkante 5,6 m (Ø 3,0 m),
  Zinnen bis 6,45 m, Pfosten mit Spitzkappen bis 7,05 m; kein Spitzdach (es verdeckte aus der Spielkamera die
  hintere Besatzung).
- **Verstärkter Wachturm: Besatzung und Bolzenwerfer (Nutzervorgabe 2026-12-28):**
  - Die **Besatzung bleibt in den Zerstörungsstufen 1 und 2** im Turm und kämpft weiter (auch der Zauberbann hält); erst
    in **Stufe 3** fliegt sie hinaus (`REINFORCED_WATCHTOWER_EJECT_STAGE`, `Watchtower.eject_stage`,
    Katapulttreffer über `Building.holds_occupants_after`). Beim **normalen Wachturm** fliegt sie eine Stufe früher,
    also in **Stufe 2** (`WATCHTOWER_EJECT_STAGE`, Nutzervorgabe 2026-12-28; vorher Stufe 1). Dringen Feinde im **Nahkampf** ein, purzelt sie **sofort**
    hinaus, auch aus dem heilen Turm und auch beim zweiten Sturm (`Watchtower.begin_storm`; gilt für beide Türme).
    Goleminnen stürmen nicht, ihre Schläge zählen als Schaden. Beschädigt und bemannt: Braves reparieren per Rechtsklick,
    Kämpfer ziehen ein.
  - Oben dreht sich die ganze **Plattform mit einem Bolzenwerfer** (`TowerBallista`, kein Fahrzeug). Die **ersten beiden**
    der Besatzung (`crew[0]`, `crew[1]`) bedienen ihn und tun sonst nichts (keine Feuerbälle, keine Predigt; eine
    Schamanin zaubert weiter); der dritte kämpft wie auf dem Wachturm samt +3 m Reichweite. Feuerrate, Magazin und Nachladen
    zu zweit wie Ausf. B (150/min, 25, 3 s); **einer allein** schafft die **halbe** Feuer- und Nachladerate (75/min, 6 s,
    `TOWER_BALLISTA_SINGLE_RATE`, Nutzervorgabe 2026-12-28); **Reichweite 15 m**, **Mindestreichweite 1 m** ab der Turmachse, rundum schwenkbar
    (3 rad/s), bis 88° nach unten neigbar. Ziele: Bodeneinheiten, Goleminnen, Panzer; keine Luftschiffe, keine
    sitzenden Bekehrten, keine Gebäude. Steht ein Hang oder Gebäude in der Bahn, nimmt er ein anderes Ziel.
  - **Bolzen** (`TowerBolt`): fliegt in gerader Linie schräg hinab; wen er dabei durchschlägt, der bekommt den normalen
    Treffer (20). Trifft er **flacher als 25°** auf (`TOWER_BOLT_GLIDE_ANGLE`, auf ebenem Boden ab gut 12 m), gleitet er
    wie gewohnt bis zur vollen Reichweite. **Steiler** schlägt er ein: **10 Schaden im Umkreis von 1 m** mit der
    Trefferreaktion des Volltreffers (wegstoßen, umwerfen), wer schon getroffen ist, nicht noch einmal. Eigene Leute
    trifft er wie jeder Bolzen mit halbem Schaden. Werte `Balance.TOWER_BALLISTA_*`, `TOWER_BOLT_*`.
  - Modell: Knoten `turm_plattform` dreht sich (`TowerBallistaLook`), die Armbrust ist die des Bolzenwerfers Ausf. B. Die
    Plattform bleibt in Stufe 1 und 2 ganz und geht in Stufe 3 auf einmal. Magazin und Ausrichtung stehen im
    Spielstand. Prüfung: `tests/test_tower_ballista.gd`, Bilder `tests/diag_tower_ballista_look.gd`.
- **Modelle** aus `tools/gebaeude` (`modelle/saegewerk.py` Aufruf `saege`, `modelle/wachturm2.py` Aufruf `turm2`):
  Sägewerk mit stehendem Kessel, liegendem Zylinder, Schwungrad und Pleuel auf ein **Bundgatter mit geraden
  Blättern** (keine Kreissäge), Blochwagen mit Stamm; Effekte Rauch, Dampf, Sägestaub; beide mit Innenskelett.
  Seit 2026-12-20 abends ist das Sägewerk 7 × 7: die Halle steht um 1,15 vergrößert hinten
  (6,8 × 6,9 × 4,8 m, Schornstein 4,77 m, knapp unter dem Feuertempel mit 7,6 × 7,8 × 4,95 m, seit 2026-12-28 mit größerer Flamme 5,58 m), davor ein Holzplatz
  mit verlängerten Schienen, Stammholz-Polter und Sägebock (`_holzplatz`). Die Lagerplätze `Sawmill.BOARD_SLOTS`
  liegen weiter auf dem Bretterstapel (Oberkante `BOARD_STACK_TOP` 0,47 m).
- **Säge in Bewegung, sichtbarer Arbeiter** (Nutzervorgabe 2026-12-20 abends): solange `Sawmill.is_working()`,
  dreht die Dampfmaschine das Schwungrad, die Kurbel treibt das Gatter auf und ab, Kreuzkopf und Pleuel laufen mit
  (`SawmillLook`, Kind „Look“ des Sägewerks; 1,1 Umdrehungen/s, läuft in gut einer Sekunde an und aus). Ein Brave
  geht dabei eine feste Runde: Stamm am Polter holen, am Blochwagen schieben (4 s), Bretter zum Stapel tragen,
  zurück. Er steht für einen der Arbeiter drinnen, ist nur im `UnitRenderer` angemeldet (Stammesfarbe, Blickrichtungen,
  Nebel wie eine echte Einheit) und weder im Stamm noch im `UnitManager`: nicht wählbar, nicht angreifbar, nicht
  gezählt, nicht gespeichert, ohne Zufall. Die Teile sind eigene Knoten im Modell (`saege_gatter`, `saege_welle`,
  `saege_pleuel_gatter`, `saege_kreuzkopf`, `saege_pleuel_dampf`).
- **Stamm fährt zur Säge (Nutzervorgabe 2026-12-20 nachts):** der Stamm auf dem Blochwagen ist kürzer (1,50 m
  Hallenmaß statt 2,14, Ø 0,50) und liegt auf Lagerböcken 0,66 m hoch, so dass er durch das Gatterfenster läuft.
  Er erscheint, wenn der Arbeiter mit dem Stamm am Wagen ankommt (`SawmillLook.DELIVERY_LEG`), und fährt bis kurz
  vor der nächsten Lieferung 2,047 m Richtung Säge, bis sein Ende hinter den Blättern ist; dann ist er gesägt und
  verschwindet (`LOG_SPARE` 2 s vor der nächsten). Der Wagen schiebt bis an die Speisewalze (0,661 m), wartet dort,
  bis der Stamm durch die Säge ist, und rollt erst dann in 1,8 s zurück (Nutzervorgabe 2026-12-21: vorher fuhr er
  zu früh zurück; `SawmillLook.log_state`, Knoten `saege_stamm`, `saege_wagen`). Eine Runde des Arbeiters dauert gut
  12 s (`loop_duration`). Ohne sichtbaren Arbeiter kommen die Stämme im selben Takt.
- **KI:** ein Sägewerk mit der Dampf-Linie (§7 „Ausbaulinien der KI“; bis 2026-12-21 fest ab `AI_FIRST_SHOPS_POP`),
  sobald eine Ausbildungshalle steht (`AI_TARGET_SAWMILLS`);
  besetzt und beliefert wie eine Werkstatt. Ohne Bretterbaustelle sägt sie nur bis `AI_SAWMILL_BOARD_RESERVE` (8)
  Bretter (schaltet „Sägen aus“). Bis zu `AI_TARGET_REINFORCED_WATCHTOWERS` (2) verstärkte Türme zusätzlich zu den
  normalen, aber nur mit 7 Brettern auf Lager. Holztrupps zählen Brettergebäude nicht als Holzbedarf.
- Prüfung: `tests/test_boards.gd`.

- **Auslieferung der Bretter (Nutzervorgabe 2026-12-20 spät):** ist das Lager voll, steigt **ein Arbeiter** aus und
  trägt es **ganz leer** (`Sawmill.emptying`, `_tick_emptying`, `Brave._tick_board_haul`), die übrigen sägen
  weiter; danach geht er wieder hinein. **Rechtsklick mit Braves auf ein volles Sägewerk** lässt sie die Bretter
  ebenso hinaustragen (`TribeCommands.order_workshop` → `Brave.order_board_haul`), statt einzusteigen; danach
  stehen sie. Seit 2026-12-21 (Nutzerreport: Abholen per Rechtsklick ging nicht) auch bei **nicht vollem**
  Lager: wer keinen freien Arbeitsplatz mehr bekommt, trägt die Bretter hinaus; freie Plätze werden zuerst
  besetzt. Ziel (`Sawmill.board_drop_point`): ein vom Spieler gesetzter **Sammelpunkt** (Rechtsklick mit
  gewähltem Sägewerk; `rally_set`, Abstand > 1,5 m vom Standardpunkt an der Tür), sonst die nächste
  **Holzstation** mit Platz bzw. der nächste **Holzstapel** in `SAWMILL_BOARD_HAUL_RANGE` (25 m) vom Eingang (nicht
  das eigene Lager, nicht der Holzvorrat am Eingang), sonst `SAWMILL_FRONT_DROP` (3 m) **vor dem Eingang**. Die
  Sammelpunkt-Fahne des gewählten Sägewerks zeigt dieses Ziel (`Building.rally_marker_point`). Spielstand:
  `emptying` am Sägewerk, `board_haul` am Brave (Rechtsklick-Träger).
- **Zerstörung (Nutzervorgabe 2026-12-20 spät):** Holz und Bretter der internen Lager gehen nicht verloren. Das
  Bretterlager bleibt als normale Stapel **auf dem Boden** liegen (sie lagen auf dem Bretterstapel des Modells);
  das Material eines gerade entstehenden Produkts liegt wieder am Eingang (`Workshop.returns_material_on_destroy`:
  Sägewerk, Dampfmaschinenhalle, Tierzucht; die alten Werkstätten behalten ihre Regel). Das Fleischlager der Tierzucht
  geht mit der Farm verloren.

### Dampfmaschinenhalle und Dampfpanzer (Nutzervorgabe 2026-12-20 nachts, Paket 3)
- **Namen (Nutzervorgabe 2026-12-21):** der Panzer mit Kanone heißt im Spiel nur **Dampfpanzer** (vorher
  Kanonenpanzer), der Panzer mit Bolzenwerfer **Bolzenwerfer Ausf. B** (vorher Bolzenpanzer), der fahrbare
  Bolzenwerfer der Werft **Bolzenwerfer Ausf. A**. Nur die angezeigten Namen (`Workshop.kind_label`, Handbuch,
  Seitenleiste, `MatchConfig.vehicle_label`); Klassen und Kennungen bleiben (`SteamTankCannon`/`steam_tank_cannon`,
  `SteamTankCrossbow`/`steam_tank_crossbow`, `CrossbowFlak`/`flak`). Ältere Abschnitte nutzen die alten Namen.
Technik-Richtung, Fortsetzung von Paket 2.
- **Debugschlacht (Nutzervorgabe 2026-12-21):** je Seite ein Dampfpanzer (`Main.DEBUG_STEAM_TANKS`) in der
  Nachhut, mit seinen vier Technikern besetzt. Sie deckte auf, dass das Geschütz an einem inzwischen freigegebenen
  Gelegenheitsziel abstürzte (`SteamTank._opportunity_ok` nimmt das Ziel deshalb untypisiert).
- **Bauzeit der Brettergebäude:** der Materialanteil ist je Brett **halb so lang** wie je Holz
  (`BUILD_WORK_PER_BOARD` = `BUILD_WORK_PER_WOOD` / 2); der feste Abschluss (`BUILD_FINISH_TIME`) bleibt gleich.
  Gilt für alle Brettergebäude (verstärkter Wachturm, Dampfmaschinenhalle).
- **Dampfmaschinenhalle** (`SteamFactory`, `asset_kind` `steam_factory`, Modell `steam_factory.glb`): 8 × 10,
  **13 Bretter** (bis 2026-12-21: 15), baubar mit fertigem **Sägewerk**, **3 Arbeiterplätze, nur Techniker** (bis 2026-12-21: 4). Baut die beiden
  Dampfpanzer aus Brettern. Die Halle braucht pro Brett 5 Arbeitersekunden (`STEAM_WORK_PER_BOARD`).
  Der Bolzenwerfer Ausf. B braucht 20, der Dampfpanzer
  mit Kanone 35 Arbeitersekunden. Bei 3 Technikern dauert die Fertigung rund 6,7 s bzw. 11,7 s.
  Kein Stückzahl-Limit (`Tribe.vehicle_cap` = `TRIBE_MAX_UNITS`). Fertigungsschalter je Panzer
  (`produce_tank_crossbows`, `produce_tank_cannons`, Spielstand „produce“ mit 6 Einträgen).
- **Umsetzung (2026-12-20 nachts):** Die Halle erbt von `Workshop`; Vorrat und Produktion zählen Bretter
  (`Workshop.stock_uses_boards`). Ein fertiger Panzer nimmt freie Techniker am Tor auf
  (`SteamFactory._recruit_auto_crew`) und sperrt das Tor nicht (`exit_blocked` false: Fußvolk geht hindurch, der
  nächste Panzer wird vom Fahrzeugabstand weggeschoben). Bewegte Teile beim Bauen: `SteamFactoryLook`
  (Schwungrad, Balancier aus der Viergelenkkette, Pleuel, Kolben, Dampfhammer).
- **Runde Schornsteine (Nutzervorgabe 2026-12-25):** alle drei Schornsteine sind rund, aus dem normalen Bruchstein
  des Spiels, ausdrücklich kein Ziegel. Der Schornstein am Dampfkessel ist mit 9,0 m der höchste (vorher 8,2 m), die
  beiden Hallenessen bleiben bei 7,0 und 7,6 m; der Rauch steigt an den neuen Oberkanten auf. Nur Optik. Bau:
  `tools/gebaeude/LIESMICH.md` „Dampfmaschinenhalle“.
- **Dampfpanzer mit Bolzenwerfer** (`SteamTankCrossbow`): **4 Bretter**, **500 LP**, Turm **±100°**, Neigung
  −15 … +10°, **150 Schuss/min**, Magazin **25**, **3 s** Nachladen, Reichweite **13 m**, Schaden wie die Bolzen des
  Bolzenwerfers.
- **Dampfpanzer mit Kanone** (`SteamTankCannon`): **7 Bretter**, **700 LP**, Turm **±80°**, Neigung −15 … +10°,
  **1 Schuss alle 1,9 s**, Magazin **3** (Kugelmagazin am Rohr, nach 3 Schuss Nachladen mit Animation), **3 s**
  Nachladen, Reichweite **15 m**, Schaden wie das Katapultgeschoss.
- **Beide:** Tempo **3 m/s**. Sie fahren und schießen zugleich (das Fahrzeug selbst schießt, Turm schwenkt).
- **Hänge und Klippen (Fehlerbehebung 2027-01-01).** Ein Höhenunterschied von mehr als 3,5 m
  zwischen den Ecken des Fahrwerks kommt auch auf befahrbaren Rampen vor. `CrewedVehicle._ground_ripped`
  prüft bei Bodenfahrzeugen, ob das Gelände auch an den vier vorherigen Messpunkten neu aufgerissen ist.
  Eine Fahrt oder Drehung auf unverändertem Boden löst keine Explosion mehr aus.
- **Nachbesserungen (Nutzervorgaben 2026-12-21):**
  - **Keine Techniker-Boni:** die Techniker sind die Besatzung, kein Bonus wie bei den anderen Fahrzeugen: kein
    Tempozuschlag (`SteamTank.technician_speed_bonus` 0), keine Resistenzen (`crew_aura_for` leer), kein Hinweis
    in der Seitenleiste.
  - **Kanonenpanzer greift Fahrzeuge direkt an** wie das Katapult (`SteamTank.hits_vehicles`, nur die Kanone):
    ein Angriffsbefehl auf Katapult, Feuerramme oder Bolzenwerfer geht auf die Maschine selbst statt auf die
    Besatzung, und die Suche nimmt bemannte feindliche Fahrzeuge (`_vehicle_target_ok`, `_may_target_vehicle`).
    Unbemannte bleiben neutral und kein Ziel. Der Bolzenpanzer schießt weiter auf die Besatzung.
  - **Bolzenpanzer trifft sich nicht mehr selbst:** der Bolzen startet innerhalb des eigenen Rumpfkreises und traf
    den Panzer; `FlakBolt._consider` überspringt jetzt den Schützen selbst (eigene Besatzung wie bisher).
  - **Gebäude am Weg:** ohne Einheit in Reichweite nimmt das Geschütz beim Fahren das nächste feindliche Gebäude,
    das der Turm ohne Wenden erreicht (`_nearest_enemy_building`, `_opportunity_building`); der Bewegungsbefehl
    bleibt.
  - **Fahren nach der Wanne, Drehrate 2,5 rad/s (seit 2026-12-21: 1,5 rad/s):** bisher drehte nur das Modell mit `STEAM_TANK_TURN_RATE`, die
    Fahrt folgte dem Weg sofort. Jetzt fährt der Panzer nur in Richtung der Wanne, vorwärts oder rückwärts: Tempo ×
    Ausrichtung (`SteamTank._slope_speed`), quer zum Weg dreht er zuerst.
  - **Rückwärtsfahren** (`reversing`, `_pick_drive_direction`): mit Ziel fürs Geschütz (Zielpunkt oder
    Angriffsziel, bis 30 m Weg) die Richtung, in der der Turm es erreicht, also beim Absetzen vom Feind rückwärts;
    sonst rückwärts nur für kurze Wege nach hinten (bis 12 m, `STEAM_TANK_REVERSE_*`), lange Wege wendet er.
    Rückwärts 60 % Tempo, eine Wahl hält 1,5 s; nach dem Anhalten bleibt die Wanne, wie sie steht. Die Maschine
    läuft rückwärts mit. Spielstand: Wannenrichtung und `reversing` im Eintrag „tank“.
- **Besatzung:** genau **4 Techniker**, nur Techniker steigen ein. Ohne 4 Mann weder Fahren noch Schießen. Knöpfe
  „Techniker auffüllen“ und „Techniker aussteigen“. Die Besatzung ist **geschützt und unsichtbar** (wie in einem
  Gebäude einquartiert): sie kann nicht angegriffen werden, Treffer am Panzer treffen sie nicht.
- **Leben und Zerstörung wie bei Gebäuden:** Lebenspunkte und **3 Zerstörungsstufen**, gezeigt wie bei der
  Feuerramme durch Flammen; mit der 3. Stufe (0 LP) **explodiert** der Panzer, die Besatzung wird
  herausgeschleudert und erleidet **tödlichen Schaden**.
  **Explosion wie die Feuerramme** (Nutzervorgabe 2026-12-21): 30 Schaden mit Wegschleudern, Gebäude eine
  Zerstörungsstufe, Fahrzeuge ein Feuertreffer (andere Panzer eine Stufe), **Friendly Fire** eingeschlossen. Die
  Abstände der Ramme (2 m vor, 4 m hinter, 1,5 m neben) gelten **ab den Rumpfkanten** statt ab der Mitte
  (`SteamTank.blast_reach`, Kanonenpanzer 3,85 / 5,85 / 2,8 m, Bolzenwerfer Ausf. B 3,65 / 5,65 / 2,65 m);
  ein anderes Fahrzeug trifft es, sobald sein Rumpf hineinreicht (`SteamTank._blast_body_margin`). Vorher lag das
  Feld fast ganz im eigenen Rumpf.
- **Angreifbar wie die Golemin** von allen Einheiten, höchstens **4 Nahkämpfer gleichzeitig**. **Halber Schaden**
  durch Feuerkrieger und Bolzenwerfer (bzw. wie an Gebäuden festgelegt). **Feuerramme, Kanonentreffer und
  Katapulttreffer** ziehen je eine **Schadensstufe** ab (wie an Gebäuden). **Goleminnen, die Fahrzeuge zertrümmern**
  (`Golem.crushes_vehicle`: Golemin ab Stufe 7, die anderen ab 30 m), kosten ihn mit jedem Angriff **eine Schadensstufe und
  keine Lebenspunkte obendrauf** (Nutzervorgabe 2026-12-29), im Stand, im Sitzen, beim Trampeln (alle 2 s) und beim Draufsetzen, beim
  Trommeln erst mit dem letzten Schlag. Kleinere Goleminnen machen normalen Schaden. Panzer
  machen gegen Golems **doppelten** Schaden.
- **Trampeln:** flach **8 Schaden je Sekunde** an Einheiten unter dem Panzer. Keine Kollision mit Einheiten, aber
  mit Gebäuden und Fahrzeugen.
- **Umsetzung (2026-12-20 nachts):** `SteamTank` erbt von `GroundVehicle` (Besatzung, Räder, Wegsuche, Werkstatt)
  und meldet sich mit `has_hull_health()` / `houses_crew()` als Panzer; an den fahrzeugtypischen Stellen
  (Angriff auf die Besatzung umlenken, Golem-Zielfilter `Golem.plain_vehicle`, Bolzen-Treffer) gilt er damit als
  gewöhnliches Ziel. Die Besatzung verlässt beim Einsteigen die Welt (`UnitManager.remove_from_world`) und kommt
  beim Aussteigen neben dem Rumpf zurück (`remove_crew`); der Waisen-Abgleich lässt sie in Ruhe
  (`Unit.is_held_out_of_world`). Schaden: `SteamTank.take_damage` (Katapult/Kanone → `take_stage_hit` = ein
  Drittel der LP, höchstens einmal je Einschlag; Feuerkrieger ×0,5). Bolzen verursachen 10 LP Schaden über `take_bolt_hit`. Feuer
  (`ignite`/`scorch`, je Quelle) und Golem-Zerquetschen kosten eine Stufe. Bugfix 2026-12-29: der Panzer stand bei
  einem Schlag der Riesin als Einheit **und** als Fahrzeug auf der Trefferliste; jetzt nur noch als Einheit, und
  `Golem._crush_vehicle` nimmt ihm die Stufe (Wert in der Angriffswahl: `Golem.blow_worth`). Golemin nimmt ×2 vom Panzer
  (`STEAM_TANK_GOLEM_DAMAGE_MULT`). Fußvolk geht durch den Panzer (`passes_foot_units`,
  `UnitManager.FLAG_NO_UNIT_PUSH`), Fahrzeuge halten Abstand. Turm: `_slew_heading`, Ziel nach Gelegenheit alle
  0,3 s, Vorhalt mit Geschossgeschwindigkeit. Die Kanone schießt eine Eisenkugel (`SiegeShot` mit `iron_ball`,
  ohne Lava). Knöpfe im Besatzungsreiter: „Techniker auffüllen“ (`crew_with_technicians`) und „Techniker
  aussteigen“ (`TribeCommands.order_tank_dismount`). KI: eine Halle, sobald Sägewerk und genug Bretter (`STEAM_FACTORY_BOARD_COST`) da sind
  (`AI_TARGET_STEAM_FACTORIES`), Arbeiter und Besatzung nur Techniker (`AIController._crew_tank`). Tests:
  `tests/test_steam_tank.gd`.
- **Fahren und Schießen (Fehlerbehebung 2026-12-20 spät):** Im Spiel blieben die Panzer bei der Angriffsbewegung
  (Taste F, Marsch der KI) für jeden gesichteten Feind stehen und schossen auf der Anfahrt zu einem fernen
  Angriffsziel nicht auf Feinde am Weg. Jetzt: in Bewegung hält `SteamTank._engage_on_sight` den Panzer nicht an
  (er fährt weiter, der Turm nimmt, was er im Schwenkbereich erreicht); ist das Angriffsziel noch außer Reichweite,
  schießt `_tick_gun` auf Gelegenheitsziele im Schwenkbereich (`_nearest_enemy_unit(..., in_arc)`). Stehend greift
  er weiter wie andere Fahrzeuge an. Die Tests ticken seitdem über `UnitManager.tick_units` wie das Spiel.
- **Rauch (Nutzervorgabe 2026-12-20 spät):** nur mit voller Besatzung (4 Techniker; ohne sie steht auch die
  Maschine). Stehend mindestens so stark wie der stationäre Bolzenwerfer beim Feuern (dort 14 rad/s = 2,2 Wolken/s,
  0,16 → 0,55 m, weiß): `SMOKE_CALM_*` 2,6 Wolken/s je Schornstein, 0,22 → 0,75 m, hellgrau. Beim **Fahren oder
  Feuern** schwarz und stärker: `SMOKE_HOT_*` 4,2 Wolken/s, 0,32 → 1,1 m, fast schwarz, 2 s Lebensdauer.
  Übergang weich (`SteamTank._smoke_heat`, rauf 4/s, runter 0,8/s); jede Wolke behält ihre Farbe.
  `SteamTankParts.tick_smoke` (zeitgesteuert statt je Schwungradumdrehung); das Luftschiff behält `tick_puffs`.
- **Kanonenpanzer schießt auf Luftschiffe (Nutzervorgabe 2026-12-20 nachts):** wie das Katapult.
  `SteamTank.hits_airships` (nur `SteamTankCannon`): die Suche nimmt feindliche bemannte Luftschiffe auf, ein Befehl
  auf einen Passagier an Deck und jede Zielaufschaltung gehen auf den Rumpf (`_hull_for`, `_begin_attack`,
  `_may_target_vehicle`); gezielt wird auf die Flughöhe, die Kugel ist ein `air_shot` (platzt am Rumpf, ein Fehlschuss
  verpufft in der Luft, keine Bodenwirkung). Zwei Treffer holen das Schiff herunter. Der Bolzenpanzer lässt
  Luftschiffe weiter in Ruhe.
- **Kanonenpanzer: Laden durch die Ladeluke (Nutzervorgabe 2026-12-20 spät):** die Kugeln liegen in einer
  **unten offenen Rinne**; die unterste liegt auf der **Ladeluke** im Rohr (`BreechHatch`, Fallklappe ins Rohr,
  Scharnier längs, offen `rotation.z` +1,05). Nach jedem Schuss: Luke auf (0,15–0,3 s), Kugel fällt ins Rohr
  (0,3–0,45 s), Luke zu (0,45–0,6 s), die übrigen rutschen nach (0,6–0,95 s) (`SteamTankCannon._pose_loading`,
  `LOAD_*`). Die Rinne zeigt deshalb Munition − 1 Kugeln (eine liegt im Rohr). Beim Nachladen füllt sich die Rinne
  bei offenem Deckel, danach wird die erste Kugel ebenso geladen. Die beiden Schornsteine kommen seitlich schräg
  aus dem Kessel, knicken und steigen senkrecht auf 3 m (Mündungen bei x ±0,40, z −1,43, weiter hinten als zuvor).

### Balancing Bretter, Panzer und Fahrzeuglimits (Nutzervorgabe 2026-12-21)
- **Kosten:** Dampfmaschinenhalle **13 Bretter** (vorher 15, `STEAM_FACTORY_BOARD_COST`), Dampfpanzer
  **7 Bretter** (vorher 6, `STEAM_TANK_CANNON_BOARDS`).
- **Lebenspunkte aller Gebäude (Nutzervorgabe 2026-12-21, ersetzt die Regel darunter):** LP = Kosten ×
  Satz × Faktor; 60 je Holz, 150 je Brett, Faktor 0,5 / 1 / 2 (`BUILDING_HP_PER_WOOD`, `BUILDING_HP_PER_BOARD`,
  `HP_FRAGILE` / `HP_NORMAL` / `HP_REINFORCED`, je Gebäude `<NAME>_HP_FACTOR`). Fragil: Ausbildungshalle,
  Försterei, Ritualkammer, Tierzucht; verstärkt: Kaserne, Holzstation, verstärkter Wachturm; sonst normal. Die
  Hütte zählt ihre Ausbaustufen zum Vollpreis (420 / 660 / 900 / 1140 / 1380). Ergebnis: Holzstation 120,
  Wachturm 300, Kaserne 1200, Ausbildungshalle 300, Werkstatt und Sägewerk 720, Tempel 900, Försterei 450,
  Feuertempel und Werft 1080, Ritualkammer 750, Tierzucht 600 (bis 2026-12-29 750), Naturhain 1200, verstärkter Wachturm 2100 (bis 2026-12-28 1200),
  Dampfmaschinenhalle 1950. Geprüft in `test_boards.gd` (`test_building_hp_rule`).
- **Bis 2026-12-21, Lebenspunkte der Brettergebäude:** das **2,5-Fache** dessen, was das Holzgebäude gleicher Rolle für die gleichen
  Kosten in Holz hätte (1 Brett = `SAWMILL_WOOD_PER_BOARD` = 2 Holz, `BOARD_BUILDING_HP_MULT`). Die LP je Holz der
  Holzgebäude sind uneinheitlich, deshalb gilt je Gebäude das Gegenstück: verstärkter Wachturm ← Wachturm (375 LP /
  5 Holz, seit 2026-12-21; vorher 300 / 4 — beides 75 LP je Holz): 8 × 75 × 2,5 = **1500** (vorher 600); Dampfmaschinenhalle ← Luftschiffwerft (ebenfalls nur Techniker,
  schon Bezug der Arbeitszeit; 750 / 18): 26 × 41,67 × 2,5 = **2708** (vorher 750). Die Werte stehen als Zahl in
  `balance.gd`; `test_boards.gd` (`test_board_building_hp_rule`) prüft die Regel.
- **Kein Eigenschaden:** die eigene Waffe trifft den Panzer nie (`SteamTank.take_damage`, `take_stage_hit`,
  `ignite` übergehen `self`; die Schockwelle der Kugel übersprang den Schützen schon). Friendly Fire bleibt: Kugeln
  anderer eigener Panzer und eigene Katapulte treffen weiter.
- **Selbstheilung** (Bolzenwerfer Ausf. B und Dampfpanzer; vorher heilten sie nie): `REGEN_DELAY` (8 s) nach dem
  letzten Treffer, eigenen Schuss (`_fire`) oder Überfahren (`_tick_trample`), dann **5 LP/s**
  (`STEAM_TANK_REGEN_RATE`), **nur mit Besatzung an Bord** (`boarded_count() > 0`; unbesetzte Panzer heilen nicht).
  Die Flammen der Schadensstufen gehen mit den LP von selbst aus.
- **Halb besetzte Panzer** sind auswählbar (Klick und Rahmen; Besatzungsreiter mit Slots zum Rauswerfen und „Techniker
  aussteigen“). Das war im Code schon so; nachgestellt mit 0, 1, 2 und 4 Technikern (Klick wählt den Panzer jedes Mal).
  Eine Rückmeldung, wo es im Spiel hakt, steht aus.
- **Fahrzeuglimits zählen nur besetzte Fahrzeuge:** Katapult, Feuerramme, Luftschiff und Bolzenwerfer Ausf. A
  zählen für `max_catapults` usw. nur mit eigener Besatzung, an Bord oder auf dem Weg
  (`Tribe._crewed` → `CrewedVehicle.has_own_crew`, ohne `_prune_crew`). Ein frisch gebautes Fahrzeug, zu dem die
  Besatzung schon läuft, hält seinen Platz; ein leeres zählt nicht und blockiert die Werkstatt nicht (sie wartet
  weiter, solange es die Ausfahrt versperrt). Panzer haben kein Limit und zählen unverändert.

### Schwerfällige Panzer und Angriffsbewegung (Nutzervorgabe 2026-12-21)
- **Drehrate 1,5 rad/s** (vorher 2,5, `STEAM_TANK_TURN_RATE`).
- **Gerade Wege wie die Golemin:** der Panzer fährt die gerade Linie, solange der Boden auf jedem Meter weniger als
  **2 m** Stufe hat (`STEAM_TANK_STRAIGHT_MAX_STEP`, `Golem.giant_line_clear`), kein Wasser liegt und unter der
  Wanne (Mittellinie und beide Seiten, `chassis_half_width`) kein Gebäude und kein geparktes Fahrzeug steht
  (`NavGrid.is_cell_hard_blocked`). Hänge, die das Laufgitter sperrt, Bäume und Einheiten halten ihn nicht auf.
  Ist die Linie nicht frei, plant er auf dem Fahrzeuggitter und zieht den Weg gerade (`SteamTank._plan_path_to`,
  `_straighten`); die letzten Meter zum Ziel prüft `_step_toward` mit derselben Regel. Die Zellen unter dem
  Startpunkt zählen nie als Hindernis (Ausfahrt aus der Halle).
- **Mindestreichweite:** liegt das Ziel näher am Turm als `min_range` (Dampfpanzer 3 m), setzt der Panzer zurück,
  bis es `min_range + 2 m` (`STEAM_TANK_MIN_RANGE_BACKOFF`) entfernt ist, zuerst gerade weg, sonst bis 1,8 rad
  zur Seite (`_back_off_from`); die Fahrtrichtungswahl hält das Geschütz dabei am Ziel (rückwärts). Ein Nahkämpfer,
  der hinterherläuft, bleibt allerdings nah (offen).
- **Angriffsbewegung** (Panzer und Luftschiffe; vorher fuhr der Panzer durch und schoss nur nebenbei, das Luftschiff
  hielt bei 80 % der Reichweite): das nächste Ziel wird bis **Reichweite − 1 m** angefahren
  (`ATTACK_MOVE_RANGE_MARGIN`, Panzer `CLOSE_IN_MARGIN`, Luftschiff `stop_reach` in `_tick_auto_engage`), dort
  hält er, solange das Ziel in Reichweite ist. Ist es tot, geht es weiter; verlässt es die Reichweite, wird es
  **8 s** übergangen (`ATTACK_MOVE_FLED_IGNORE_TIME`, `CrewedVehicle.ignore_fled_target`/`is_fled_target`) und die
  Fahrt geht auf dem gesetzten Weg weiter (`waypoint_queue`), mit dem nächsten Ziel am Weg. Das Geschütz schießt
  auf übergangene Ziele trotzdem, wenn sie im Bogen liegen. Ein einfacher Bewegungsbefehl hält weiter nie an.
- **Rechtsklick auf die Besatzung eines Bodenfahrzeugs** (Katapult, Feuerramme, Bolzenwerfer Ausf. A): ist in der
  Auswahl eine Einheit, die das Fahrzeug selbst beschießen darf (`_may_target_vehicle`: Katapult, Feuerramme,
  Dampfpanzer), wird das Fahrzeug das Ziel (`SelectionManager._crew_hull_for_selection`). Vorher gewann der
  Besatzungs-Pick vor dem Fahrzeug-Pick, und der Dampfpanzer schoss auf die Besatzung; das war kein Einzelfall.

### Tierzucht (Nutzervorgabe 2026-12-20 nachts, Natur-Richtung)
Hieß bis 2026-12-25 „Tierfarm“ (Nutzervorgabe); im Code weiter `AnimalFarm`, `animal_farm`.

Natur-Richtung: Kaserne → Försterei → Tierzucht → Naturhain (seit 2026-12-29).
- `AnimalFarm`, `asset_kind` `animal_farm`, Modell `animal_farm.glb`, **7 × 5** (breiter als tief), **20 Holz**
  (Nutzervorgabe 2026-12-29, vorher 25; damit 600 statt 750 LP),
  baubar mit fertiger **Försterei**. **3 Arbeiter** (Braves, `ANIMAL_FARM_WORKER_SLOTS`; bis 2026-12-21 6, dann 5; seit 2026-12-21 3, Nutzervorgabe: eine Farm versorgte rund 100 Hüttenbewohner, jetzt rund 60 bei Holz in etwa 20 m, mit Feenkönigin rund 90). Vor dem Gebäude lagern bis zu **25 Holz**.
- **Produktion:** **3 Holz → 1 Fleisch**, **30 Arbeitersekunden** je Fleisch. Fleisch ist keine eigene Ressource:
  es liegt sichtbar im Fleischlager des Modells, **höchstens 10** (Lager voll = die Arbeit ruht).
- **Buff:** jedes Fleisch gibt **10 einquartierten Leuten** (Hüttenbesatzung) für **1,5 min** mehr
  Vermehrungsrate: **+75 %** bei unter 200 Bevölkerung, **+50 %** ab 200 (bis 2026-12-21 +50/+35 %,
  `MEAT_BONUS_SMALL_TRIBE` / `MEAT_BONUS_LARGE_TRIBE`). Der Buff **stapelt nicht** (ein Bewohner
  ist höchstens einmal gebufft). Läuft ein Buff aus und sind noch Bewohner ungebufft, wird das nächste Fleisch
  automatisch **zuerst aus den Lagern der Tierzuchten** genommen.
- **Fleisch ruht bei voller Bevölkerung (Nutzervorgabe 2026-12-21):** ist der Wohnraum voll oder das
  Einheitenlimit erreicht, machen die Hütten keine Braves; dann laufen die Buffs nicht ab und es wird kein neues
  Fleisch genommen (`Tribe.meat_paused`, früher Ausstieg in `Tribe.tick_meat`). Die Infozeile zeigt „(ruht,
  Bevölkerung voll)“.
- **Jagdfleisch** (+25 %, §4 „Tiere“) deckt nur Hüttenbewohner ab, die kein Zuchtfleisch haben.
- **Umsetzung (2026-12-20 nachts):** `AnimalFarm` erbt von `Workshop` (Arbeiter, Holz holen) und produziert wie
  das Sägewerk. Das Holz, das die Arbeiter am Eingang ablegen, kommt auf die fünf Stapelplätze des Modells
  (`WOOD_SLOTS`, 5 × 5 Holz). Das Fleisch ist ein Zähler `meat` und zeigt die Knoten `meat_01..meat_10`. Der Buff
  liegt beim Stamm: `Tribe.meat_buffs` (Restzeiten), `Tribe.tick_meat` nimmt Fleisch vom vollsten Gestell, solange
  `10 × Buffs < Hüttenbewohner`; `meat_breeding_bonus` = Bonus × abgedeckter Anteil, `Hut._spawn_rate_factor` =
  Besatzung × (1 + Bonus). „Ab 200“ heißt Bevölkerung ≥ 200 → +35 %. KI: eine Farm mit fertiger Försterei
  (`AI_TARGET_ANIMAL_FARMS`). Tests: `tests/test_animal_farm.gd`.
- **Tiere (Nutzervorgabe 2026-12-20 nachts):** solange die Farm arbeitet (`is_working`, 2 s Nachlauf zwischen zwei
  Fleisch), grasen Hirsch und Rehe mit dem Kopf (Kopf runter 0,8 s, fressen 3 s mit kleinem Nicken, hoch 0,7 s,
  umschauen 2,2 s; je Tier versetzt), ein Affe hüpft zweimal auf dem Kletterbaum (0,25 m) und ruht, dem anderen
  pendelt der Schwanz (±20°). Ohne Betrieb oder pausiert liegen alle Tiere und schlafen, ohne Bewegung
  (`<tier>_schlaf`-Knoten). `AnimalFarmLook` (Kind „Look“, rein optisch, ohne Zufall). Weil das Innenskelett beim
  Stufenwechsel alle Teile wieder einblendet, setzen Look und `_refresh_meat` die Sichtbarkeit jedes Bild neu und
  richten sich nach dem Hauptmodell (ist die Hülle weg, sind auch Tiere und Fleisch weg). Modell: Affen ohne
  Löcher, schlanker, mit Schnauze (`tools/gebaeude/modelle/tierfarm.py`).

### Naturhain (Nutzervorgabe 2026-12-29, gebaut 2026-12-29)

- `NatureGrove` (erbt von `TrainingBuilding`), `asset_kind` `nature_grove`, **5 × 5**, **20 Holz**, **1200 LP** (normal),
  baubar mit fertiger **Tierzucht** (`Tribe.BUILDING_PREREQUISITES`). Werte `Balance.NATURE_GROVE_*`.
- **Zwei Braves, ein Hirschkrieger, 5 s.** Die vorderen zwei der Schlange gehen **zusammen** hinein, sobald beide am
  Eingang stehen. Ein einzelner wartet draußen: er bleibt angreifbar und lässt sich wegschicken. Verschwindet einer der
  beiden drinnen, ruht die Ausbildung, bis der nächste nachrückt; sie beginnt dann von vorn.
- **Umsetzung:** `partner` neben `trainee`; `TrainingBuilding` hat dafür die Haken `inside`, `holds_trainee`,
  `_release_place`, `_bay_ready`, `_may_enter` und `_walk_in`. Die anderen Ausbildungsgebäude verhalten sich wie
  vorher. Der Spielstand sichert beide (`GameSnapshot`, `training.partner`).
- **Modell:** das Geweih über dem Eingang ist ein eigenes Teil (`geweih`), das bei Bau und Schaden ganz bleibt
  (steht ab Baustufe 3, fällt in Schadensstufe 3). Technologiebaum: Band „Ausbau III“.
  Tests: `tests/test_stag_warrior.gd`.

## 6. Magiesystem

- **Zaubern in engen Basen und vom Luftschiff (Fehlerbehebung 2026-12-10, Nutzerreport Vier Rampen):**
  Zu Fuß läuft die Schamanin nicht mehr blind zum Punkt auf der Geraden zum Ziel. Liegt er auf Grund, auf
  dem sie nicht stehen oder den sie nicht erreichen kann (Grundriss einer Hütte, Klippe, zugebaute Ecke),
  geht sie zur nächsten erreichbaren begehbaren Zelle in Reichweite (`Shaman._cast_approach_point`).
  Vorher schob die Wegsuche das Ziel auf die nächste begehbare Zelle. Zwischen Hütten lag die oft knapp
  außerhalb der Reichweite, und der Zauber brach nach 3 s ohne Hinweis ab. In einer dichten Basis traf
  das 23 von 192 Golemin-Zaubern. Bleibt sie trotzdem stecken, zaubert sie noch bis 0,75 m außerhalb der
  Reichweite (`CAST_STALL_RANGE_SLACK`). Vom Luftschiff aus hält ein Anflug, den die Deckbesatzung
  selbst begonnen hat, für den Zauber an (`Airship.halt_for_deck_cast`). Eine Route des Spielers fliegt
  weiter, und der Zauber wird abgelehnt. Jede abgelehnte Zauberwahl ohne Zauberbann spielt jetzt den
  Ablehnungston (`SpellTargeting._refused`).
- **Mana** wird **passiv** generiert; die Rate skaliert mit der **eigenen
  Bevölkerungszahl**, aber **gedämpft** (Phase 10k): bis 100 Anhänger zählt jeder voll,
  darüber nur noch etwa **ein Viertel** je weiterem Kopf. 500 Anhänger liefern damit
  genau das **Doppelte** von 100. **Ab 500** zählt jeder weitere fest **0,15** eines Kopfes
  (Nutzervorgabe 2026-12-29, `MANA_LATE_CAP`, `MANA_LATE_SHARE`; vorher lief die Kurve mit rund 0,24
  weiter): 1000 liefern das **2,75-Fache** statt des 3,2-Fachen. Die Kurve bis 500 ist `1 + ln(1 + (n−100)/10000) / ln(1,04)`; die Konstanten sind nicht gefittet,
  sondern fallen aus den Zielwerten heraus (`400/10000 = 0,04`).
- **Mana kostet auch Unterhalt:** eine voll besetzte **Försterei** 2,4 Mana/s (0,6 je
  Arbeiter) und jedes **aktiv ausbildende** Trainingsgebäude 0,6 Mana/s. Beides wird vom
  Einkommen abgezogen, **bevor** geladen wird. **Fahrzeugbau und die Brave-Produktion
  der Hütte kosten kein Mana** — die Buchung hängt bewusst an `TrainingBuilding.trainee`,
  nicht an `Building`. Wer in der Warteschlange steht, kostet nichts. Zusatzmana durch
  Beten gibt es nicht (mit 10c entfallen).
- **Mehrere Förstereien teilen gleichmäßig** (Nutzervorgabe 2026-12-24, `Forester._paid_workers`): Reicht das
  Einkommen nicht für alle Förster, bekommen die Förstereien reihum je einen Arbeiter bezahlt, bis es aufgebraucht ist;
  was nicht aufgeht, geht an die älteren. Vorher nahm die erste alles, die letzte bekam den Rest, oft nichts. Pausierte
  und leere zählen nicht mit. Die Kosten je Arbeiter sind gleich geblieben. Anzeige: im Besatzungsreiter „2 von 4 arbeiten (zu wenig Mana)“,
  über dem Gebäude sind untätige Förster matt statt golden (`crew_display_working`). Abgerechnet wird je Rechenschritt
  (`Tribe._open_upkeep_round`), nicht je gezeichnetem Bild; vorher standen die Förster unter 60 Bildern je Sekunde zeitweise still.
  Die Mana-Zeile, die Ladeprognose der Zauber und die Ladeplanung der KI rechnen seitdem mit dem Einkommen nach Unterhalt
  (`charging_income`); vorher war der Unterhalt beim Ablesen schon gelöscht, und sie sahen das volle Einkommen.
- **Ladungssystem:** Mana wird automatisch in **Zauber-Ladungen** umgewandelt (je Zauber
  `charge_cost` und `max_charges`); Casts verbrauchen gespeicherte Ladungen, es gibt
  keinen separaten Cooldown. Anzeige als Ladungs-Pips **plus zwei Ladebalken** je Zauber:
  **blau** der echte Fortschritt, **gold** dahinter ein Ratenbalken, der immer wieder
  durchläuft und nur im offenen Teil sichtbar ist (Original-Populous-Muster). Seine
  Umlaufzeit ist logarithmisch aus der Restzeit abgeleitet, weil die Restzeiten drei
  Größenordnungen überspannen. Ab 30 s steht die Restzeit zusätzlich als Zahl da — sie
  ist eine **Momentaufnahme** und springt, sobald ein anderer Zauber voll wird.
- **Alle aktiven Zauber laden gleichzeitig** und teilen sich das Einkommen zu gleichen
  Teilen. Da die Zauber unterschiedlich viel pro Ladung kosten, ergeben sich daraus
  von selbst individuelle Aufladezeiten — **billige Zauber sind schneller wieder da**.
- **Zauber sind per Rechtsklick abschaltbar.** Ein abgeschalteter Zauber wird nicht mehr
  geladen (sein Anteil geht an die übrigen), seine **gespeicherten Ladungen bleiben
  nutzbar** und sein angefangener Ladebalken bleibt erhalten. Zu Spielbeginn sind alle
  Zauber aktiv. Ein **voller** Zauber wird ebenfalls nicht mehr geladen und kostet nichts.
- **Kein Mana-Banking:** Einkommen, das keinen Abnehmer findet (alles voll oder
  abgeschaltet), **verfällt**. Der Förster-Unterhalt wird vom Einkommen abgezogen,
  bevor geladen wird.
- **Zauberzeit 0,5 s für alle Zauber** (`Balance.SHAMAN_CAST_TIME`): In diesem Wind-up
  spricht die Schamanin die **Zauberformel** (`spell_voice_<id>`). Der Sound des Zaubers
  selbst (`spell_<id>`) kommt getrennt davon, erst **wenn der Effekt eintritt**
  (Einschlag/Ausbruch/Bodenbewegung). Aus Wachturm und Luftschiff zaubert sie ohne Wind-up.
  Ein begonnenes Wind-up brechen sonst nur Tod und Tornado ab (`Shaman.cast_locked`); **Ausnahme
  seit 2026-12-07:** der **Zauberbann** eines bemannten gegnerischen Wachturms (§5) bricht es
  ebenfalls ab, ohne Ladungsverlust.
- **Kommt sie nicht in Reichweite** (Ziel jenseits des Wassers, kein Weg), bricht sie den
  Zauber ab, sobald sie `Shaman.CAST_STALL_SECONDS` (3 s) lang nicht um `CAST_PROGRESS_STEP`
  (0,5 m) näher kommt — Ladung bleibt (2026-12-07). Vorher stand sie für immer im Zustand CAST.
- **Der Effekt kann später eintreten als das Wind-up** (`Spell.effect_delay`): Feuerball,
  Blitz, Schwarm, Hypnose, Tornado, Landbrücke und Ebene wirken **sofort**; Feuerregen und
  Absinken **0,5 s später** (also insgesamt wie vor der Verkürzung); Vulkan, Erdbeben und
  Supertornado **1,0 s später**. Die Schamanin ist nach ihren 0,5 s in jedem Fall wieder
  frei — die **Ladung ist mit dem Wind-up verbraucht**, und den verzögerten Effekt zündet
  ein kleiner Träger auf der Projektilliste (`Spell.DelayedEffect`), der auch ihren Tod
  überlebt.
- **Zaubersprüche:** Grundset (1–5) aus Phase 6, erweitertes Set (6–10) aus Phase 7c,
  Supertornado (11) und **Hypnose (12)** aus Phase 10k. „Ladungen" = `max_charges`; der
  **Mana-Bedarf pro Ladung** (`charge_cost`) steigt stark mit der Mächtigkeit.
- **Kein Zauber unter 9 m Reichweite** (Nutzervorgabe 2026-09-07): der Feuerball war
der einzige mit 8 m und zwang die Schamanin unnoetig nah heran; alle uebrigen lagen
schon bei 9-12 m. Neue Zauber halten diese Untergrenze ein.

**Die Kosten wurden in Phase 10k neu gesetzt** und der Gesamtspeicher wuchs von 2460
  auf 10 310 Mana. Damit ist der **An/Aus-Schalter der Zauberleiste die zentrale
  strategische Entscheidung**: bei voller Leiste braucht ein Vulkan über 14 Minuten,
  allein geladen 45–80 s. Auch die **KI schaltet ab** — sie hält aktiv, was in ~120 s
  ladbar ist, und schaltet teure Zauber zu, sobald alles Aktive voll ist (Einkommen ohne
  Abnehmer verfällt, es gibt kein Mana-Banking).

**Neue Kosten (Nutzervorgabe 2026-12-29):** Feuerball 25 → 30, Ebene 280 → 200, Feuerregen 775 → 700, Supertornado
1100 → 900, Vulkan 1500 → 1400, Dämonengolem 600 → 580, Genesisgolem 650 → 720 (`Balance.SPELL_*_CHARGE_COST`).

| # | Zauber | Mana/Ladung | Ladungen | Reichweite | Effekt |
|---|---|---|---|---|---|
| 1 | **Feuerball** | 30 | 4 | 10 m | Fliegt seit 2026-12-12 mit **22,4 m/s**, 40 % schneller als die Feuerregen-Bolts (Nutzervorgabe, `Balance.FIREBALL_SPELL_SPEED`, `FireballBolt.speed`; vorher 16 m/s). **Störwaffe, kein Killer** (10k): 20 HP Direkttreffer (r ≤ 1,0 m), 15 HP Splash (r ≤ 3,0 m), Schub ohne Schaden bis 3,5 m (Nutzervorgabe 2026-12-11; vorher 0,8 / 2,5 / 3,2 m und 10 HP Splash; der Feuerregen behält eigene Radien `FIRESTORM_*_RADIUS` 0,8 / 2,5 / 3,2 m) — dazu wird der Direkttreffer **4 m hochgewirbelt**, Splash-Opfer 2 m. Sturzschaden nach der spielweiten Regel je Meter, Landung rollt aus wie jeder Sturz. Der Ball **verfolgt** das beim Auslösen erfasste Ziel, solange es nicht weiter als 6 m vom Zielpunkt wegläuft. Nahe dem Scheibenrand wird er dadurch zum Gruppentöter. |
| 2 | **Lightning (Blitz)** | 200 | 4 | 13 m | Trifft Einheiten (**4 × Brave-Leben** Schaden; angrenzende Einheiten kommen kurz ins Rollen) oder Gebäude (**+2 Zerstörungsstufen**). Das Opfer wird zum **Rand** seines Zielkreises gemessen (2026-11-23): ein Klick auf den Körper eines großen Golems trifft ihn. Zielt man mit dem Blitz auf einen feindlichen Golem, rastet der Zauber auf ihn ein und sein Ring **blinkt rot** wie bei Fahrzeugen und Zeppelinen (`SpellTargeting.GOLEM_SPELLS`, `SelectionManager.enemy_golem_at`). |
| 3 | **Swarm (Insektenschwarm)** | 90 | 4 | 10 m | Spawnt einen **Schwarm (10 s)**, der mit `SWARM_SPEED` **3 m/s** (Nutzervorgabe 2026-12-11, vorher 1,5) zur **größten Menge aus Menschen und Tieren** (Tiere seit 2026-12-22, sie gelten als Gegner) im Umkreis `SWARM_SEEK_RADIUS` (10 m) zieht — **egal welchen Stammes**, auch zu den eigenen Leuten, die er weiter nicht sticht (`SwarmCloud.find_crowd`: mind. `SWARM_SEEK_MIN_UNITS` = 3 Leute zu Fuß im Stichradius, keine Golems/Fahrzeuge/Flieger; Kurs zu 75 % zur Menge, Rest Zufall, neu alle 0,6–1,0 s); ohne Menge treibt er zufällig. Optik seit 2026-12-11 `SwarmLook` (Insekten-MultiMesh, dunkler Kern, flackernder Schatten in Stichradius-Größe, zieht beim Fliegen eine Schleppe; `tests/diag_swarm_look.gd`); Gegner in der Nähe geraten in **Panik (6 s)** und erleiden **10 Schaden je Sekunde** (`SWARM_DPS`, seit 2026-12-22, vorher 5), solange sie im Schwarm stehen; Tiere fliehen, auch Plagetiere (`AnimalManager.scare_in_radius`); Fahrzeuge samt Dampfpanzer bleiben unberührt. Schamanin ist gegen den Panikeffekt immun. |
| 4 | **Landbridge (Landbrücke)** | 140 | 4 | 10 m | Kein Schaden. Hebt Terrain in **breiter Linie** an: über Wasser auf Küstenniveau, sonst auf das Niveau des Zielpunkts; bei Höhendifferenz entsteht eine **begehbare Schräge** (→ Laufzeit-Terrainverformung, §3). |
| 5 | **Tornado** | 220 | 3 | 11 m | Windhose (8 s), wandert zufällig; der Wirkbereich ist ein **Trichter**: am Boden 2,2 m, zur Spitze hin auf das **1,7-Fache** aufgeweitet (`TornadoVortex.TOP_WIDEN`, also 3,7 m Mündung) — fliegende Ziele und Luftschiffe fängt er also deutlich weiter außen als Fußtruppen, und die Hochgewirbelten kreisen oben auf dem breiteren Radius; über Gebäuden **+1 Zerstörungsstufe alle 2 s**. Einheiten im Weg werden zur Spitze **hochgewirbelt**, kurz mitgetragen und mit hoher Geschwindigkeit **weggeschleudert** (Sturzschaden ½ Brave-Leben + Rollschaden; ins Wasser = Sofort-Tod). Ungehärtete Golems, deren Trefferkreis den Bodenkreis berührt, verlieren **20 LP/s** (`TORNADO_GOLEM_DPS`, 2026-12-22). |
| 6 | **Erdbeben** | 360 | 2 | 12 m | Hebt/senkt das Terrain entlang einer zufälligen Verwerfung (Laufzeit-Verformung), beschädigt Gebäude. |
| 7 | **Vulkan** | 1400 | 1 | 12 m | Hebt einen **Vulkan mit echtem Krater** (10k): Radius 7 m, höchster Ring ist der Kraterrand bei 0,55 × Radius, innen eine 1,5 m tiefe Mulde. Die Lava quillt in der Mulde hoch, tritt über den Rand und läuft außen hinunter — **ein** großer Schwall mit längerer Lebensdauer. Seit 2026-12-28 (Nutzervorgabe) läuft er bis 3,5 m über den Bergfuß hinaus (`VOLCANO_LAVA_RANGE`, vorher 0,5), also 10,5 m ab der Mitte, und lebt 12 statt 8 s (`VOLCANO_LAVA_LIFETIME`). Danach füllt sich die Mulde zum kleinen runden Gipfelplateau. Ab dem Ausbruch spuckt der Krater zusätzlich **14 Feuerbälle** über rund 7 s (Nutzervorgabe 2026-12-11, bis 2026-12-28 waren es 9 über rund 4 s; `VolcanoZone._spit_fireball`, `VOLCANO_BOMB_*`): echte Katapultgeschosse (`SiegeShot`, gleicher Einschlag mit Schockwelle, Lavapfütze und Gebäudeschaden, Look des Katapultsteins) aus der Gipfelmitte in zufällige Richtungen, alle 0,25–0,75 s einer. Die Weite zählt waagerecht **ab dem Bergfuß** (`VOLCANO_RADIUS`), der Hang beansprucht keine Reichweite: 5–12 m außerhalb des Hangs, also 12–19 m ab der Mitte, flächengleich verteilt; jeder Ball fliegt in seinen eigenen Sektor (Vollkreis geteilt durch die Zahl der Bälle, Reihenfolge und Winkel darin zufällig), damit keine Seite leer bleibt; Landepunkte außerhalb der Scheibe werden neu gewürfelt. Ohne Schützen: eigene Gebäude des Zaubernden bleiben verschont (Katapultregel), die Schockwelle trifft alle Einheiten. Gilt auch für die herrenlosen Vulkane der Vulkanwelt. Teuerster Zauber. |
| 8 | **Feuerregen** | 700 | 2 | 12 m | **Dauerregen statt Salve** (10k): 20 s lang fallen Bälle in zufälligen Abständen (Ø 0,3 s) auf zufällige Punkte im Umkreis von 7,2 m. Je Ball 20/10 HP, **kein** Hochwirbeln, dafür **Brand** und **20 HP Gebäudeschaden** (= ein Kriegerschlag). **Kennt keine Freunde** (2026-09-06, `FireballBolt.friendly_fire`): Schaden, Brand, Rückstoß und Gebäudeschaden treffen **auch eigene Einheiten und Gebäude** — nur der **Panik-Ring** für Zuschauer außerhalb der Einschläge bleibt gegnerisch (Brennende panieren ohnehin). Die KI lässt die Salve aus, wenn eine eigene Einheit im Zielgebiet steht. Über ~100 Bälle fallen Gebäude — gewollt (waren ~67, bis die Gebäude-HP am 2026-09-08 um 50 % stiegen; der Ballschaden blieb bewusst fest). |
| 9 | **Ebene** | 200 | 3 | 10 m | Ebnet das Zielquadrat exakt ein (harte Kanten). |
| 10 | **Absinken** | 320 | 3 | 11 m | Senkt das Zielgebiet ab (nie unter den Meeresboden). |
| 11 | **Supertornado** | 900 | 1 | 12 m | Doppelt so breiter Trichter (4,4 m am Boden, **7,5 m an der Mündung**), 12 m hoch, 16 s, dazu zwei normale Tornados als Satelliten. Die Trichter-Aufweitung ist dieselbe Regel wie beim Tornado und wächst damit automatisch mit. Ungehärtete Golems verlieren am großen Trichter **30 LP/s** (`SUPERTORNADO_GOLEM_DPS`), an jedem Satelliten 20. |
| 12 | **Hypnose** | 240 (seit 2026-12-22, vorher 220) | 2 (vorher 3) | 10 m | Bekehrt gegnerische Anhänger im **4 × 4 m**-Quadrat **vorübergehend (30 s, seit 2026-12-11 auch beim Laufen und Kämpfen genau 30 s)** zum eigenen Stamm: sie sind normal steuerbar und kämpfen für den Kontrolleur, Bevölkerung und Manaerzeugung wandern mit. Ein Zeichen über dem Kopf (Spirale, 2,25 m) zeigt die Fremdkontrolle — bei **allen** hypnotisierten Einheiten, egal wessen, und es ist das **einzige** Statussymbol, das der Brand nicht verdrängt (es sagt, wessen Einheit das ist). **Nur die Schamanin ist immun** — Prediger nicht; ein **Ragdoll** (in der Luft tödlich getroffen) ist ebenfalls kein Ziel, sonst holte der Stammeswechsel ihn aus seinem Sturz und er stürbe nie. Eine Bekehrung durch einen Prediger gewinnt und ist endgültig. Wer damit die **letzten** Einheiten eines Stammes nimmt, beendet ihn. |
| 13 | **Golem beschwören** | 800 | 1 (seit 2026-12-20, vorher 2; nur mit Ritualkammer) | 10 m | Beschwört am Zielpunkt (auf die nächste begehbare Zelle geschnappt) einen **Golem** (siehe §4). Kein Platz oder Einheiten-Hardcap erreicht → der Zauber schlägt fehl und die **Ladung bleibt**. Hotkey **X** (`cast_spell_13`). Die KI beschwört ihn 3 m vor ihrer Schamanin in Richtung des Ziels — an einem Feindgebäude, in einem großen Gefecht oder gegen einen feindlichen Golem (seit 2026-11-21 mit allen drei Golemzaubern, s. §7 „KI und Golems“). Sounds `spell_voice_golem`/`spell_golem`, dazu je Aufschlag ein eigener Sound je Angriff — `golem_kick`, `golem_slam`, `golem_drum` (je Trommelschlag), `golem_swat` (2026-11-16, `Golem.strike_sfx_key`); fehlt die Datei, spielt wie bisher `golem_strike` —, **seit 2026-12-05 auch je Sitzangriff ein eigener Sound und Kategorien als Rückfall** (`Golem.STRIKE_SFX`, `strike_sfx_chain`): fehlt die eigene Datei, spielt die der Kategorie, zuletzt `golem_strike` — **Tritt** `golem_kick` (dazu der Schlag gegen Luftschiffe `golem_swat`), **Handschlag** `golem_slam` (Trommeln `golem_drum`, Handschlag seitlich im Sitzen `golem_sit_hand_slam`, Handstampfer hinten `golem_sit_clap`), **Stampfer** `golem_stomp` (Fuß-Stampfer `golem_sit_stomp`, Doppelstampfer `golem_sit_double_stomp`, Po-Klatscher `golem_sit_hop`), **Wischer** `golem_sit_wipe` (Bein strecken im Sitzen `golem_sit_kick`, ebenso das Strecken beim Wachsen im Sitz); **Schritte** (2026-12-05, `GolemSteps`, `Golem._tick_steps`): jeder Aufsetzer eines Fußes im Gang (`golem_step`) und eines Fußes oder einer Hand im Krebsgang (`golem_crab_step` / `golem_crab_hand`, Rückfall `golem_crab_step` → `golem_step`; Drehen bleibt stumm). Wann ein Glied aufsetzt, liest das Spiel aus dem Clip selbst (Knochen `leftFoot`/`rightFoot`/`leftHand`/`rightHand`, je Modell und Clip einmal; Hand und Gegenfuß zugleich klingen als ein Schritt). Lautstärke nach der Höhe: **unter 30 m stumm, linear bis 80 m auf 1, darüber nicht lauter** (`Balance.GOLEM_STEP_SILENT_HEIGHT`/`GOLEM_STEP_FULL_HEIGHT`, `GolemSteps.volume`, `AudioManager.play_sfx(…, volume)`) —, und `golem_death` beim Zerfall. **Eigene Stimme in der Bedienung** (`SelectionManager.voice_key`, UI-Sounds): `select_golem` bei der Anwahl, `move_golem` beim Bewegungsbefehl (ein **Luftschiff mit der Schamanin an Deck** spricht mit ihrer Stimme, egal wer sonst an Bord ist — `SelectionManager.airship_carries_shaman`, 2026-11-26), `attack_golem` beim Angriffsbefehl auf Einheit, Luftschiff oder Gebäude (andere Einheiten haben dafür keinen Sound); die Schamanin in der Gruppe geht vor, und solange eine Datei fehlt, spielt der allgemeine Sound (`select_unit`/`move_unit`, für den Angriffsbefehl `move_golem`). |
| 14 | **Dämonengolem beschwören** | 580 | 1 (seit 2026-12-20, vorher 2; nur mit Ritualkammer) | 10 m | Beschwört am Zielpunkt einen **Dämonengolem** (siehe §4) — Ladungen, Reichweite und Ablauf wie Zauber 13, die Ladung kostet 580 (`SPELL_DEMON_GOLEM_CHARGE_COST`, bis 2026-12-29 600; der Golem seit 2026-11-18 800) (`DemonGolemSpell` erbt von `GolemSpell`). Hotkey **C** (`cast_spell_14`). **Seit 2026-11-21 bei allen Stämmen** (`Spell.create_player_set()` ist der volle Satz, den `Main` jedem Stamm gibt; bis dahin nur beim menschlichen Spieler, Nutzervorgabe 2026-11-16: erst testen). `Spell.create_default_set()` (13 Zauber) bleibt die Grundlage der headless Tests. Sounds `spell_voice_demon_golem` / `spell_demon_golem` (fehlen: stumm). |
| 15 | **Genesisgolem beschwören** | 720 | 1 (seit 2026-12-20, vorher 2; nur mit Ritualkammer) | 10 m | Beschwört einen **Genesisgolem** (siehe §4) — Ablauf wie Zauber 13 (`GenesisGolemSpell` erbt von `GolemSpell`). Hotkey **Y** (`cast_spell_15`). Wie der Dämonengolem seit 2026-11-21 bei allen Stämmen. Sounds `spell_voice_genesis_golem` / `spell_genesis_golem` (fehlen: stumm). |
| 16 | **Baumwachstum** (2026-12-06) | 180 (seit 2026-12-29, vorher 210) | 3 (seit 2026-12-29 nur mit Sägewerk, vorher Försterei) | 12 m (seit 2026-12-29, vorher 10 m) | Öffnet einen Wachstumskreis (12 m Durchmesser seit 2026-12-29, vorher 10 m; 60 s, `TreeManager.add_growth_zone`, grüner Ring am Boden; seit 2026-12-12 nach Nutzervorgabe ein Ring statt zwei, der Rand läuft nach innen weich aus (`TerrainRing.add_band_fade`, 0,45 m), und im Kreis steigen grüne Funken auf, schwellen an und verglühen (`GrowthZoneLook`, `shaders/growth_motes.gdshader`, 36 je Kreis, ~2,8 s Lebenszeit, ohne `randf()`; blenden 1 s ein und in den letzten 2 s aus). Optik-Diagnose `tests/diag_growth_zone_look.gd`). Bäume darin wachsen **dreimal so schnell** (`TREE_GROWTH_SPELL_FACTOR`, Nutzervorgabe 2026-12-29, vorher viermal, bis 2026-12-22 doppelt), und die Sprosschance eines Elternbaums im Kreis wird nach der 20-%-Kappung mit demselben Faktor multipliziert (höchstens 100 %). Überlappende Kreise **multiplizieren** sich (×3, ×9, ×27), jeder läuft für sich ab — die Dauer verlängert sich nicht. Taste **N** (`cast_spell_16`). Jeder Stamm hat ihn. **KI** (Nutzervorgabe 2026-12-06): jede Persönlichkeit hält eine Ladung vorrätig (`AIPersonality.spell_reserve`; der Ökonom seit 2026-12-29 drei, die er stapelt, §7 „Baumwachstum als Holzquelle“) und wirkt ihn nur, wenn kein Gegner in Zauberreichweite ist und die Schamanin innerhalb des Verteidigungsradius um die Basis steht (auch während eines Angriffs, wenn sie daheim blieb), alle 5 KI-Ticks geprüft (`AIController._cast_tree_growth`). Ziel ist im Umkreis von 30 m um die Basis der Kreis mit der höchsten Punktzahl: wachsender Baum 1 Punkt, ausgewachsener ½ (er sprosst nur schneller), mindestens 3 Punkte, nie in einen laufenden Kreis (`TreeManager.growth_spell_spot`, Werte `AI_TREE_GROWTH_*`). Grund für die Punkte: wegen des Baumabstands stehen selten mehr als 3 wachsende Bäume in einem Kreis von 4 m Radius (gemessen vor der Vergrößerung auf 5 m). Offene Kreise gehören seit 2026-12-06 auch zum Vergleich des Spielstand-Rundlaufs (`GameSnapshot.fingerprint`). Offene Kreise stehen im Spielstand (`tree_zones`). Werte `SPELL_TREE_GROWTH_*`, `TREE_GROWTH_SPELL_*`. |
| 18 | **Göttervision** (2026-12-22) | 300 (seit 2026-12-29, vorher 450) | 2 (nur mit verstärktem Wachturm) | unbegrenzt | Deckt am Zielpunkt **20 s** (seit 2026-12-29, vorher 10 s) lang einen Kreis von **20 m** Radius auf, als stünde dort eine eigene Einheit (`GodVisionSpell`, `FogOfWar.add_eye`). Taste **O** (`cast_spell_18`). Nur im Nebel des Krieges. Einzelheiten im Abschnitt „Göttervision“ unten. |
| 19 | **Stampede** (2026-12-22) | 170 (vorher 150) | 4 (vorher 3; seit 2026-12-29 nur mit Försterei) | 11 m | Beschwört **16 Plagetiere** (8 Affen, 8 Rehe), die sich siebenmal so schnell vermehren und dabei den Wald fressen (`StampedeSpell`). Taste **U** (`cast_spell_19`). Einzelheiten im Abschnitt „Stampede“ unten und §4 „Plagetiere“. |

**Nachtrag 2026-12-06 (Nutzervorgaben):**
- **Wirkbereich bei der Zielwahl** (`SpellTargeting.area_rings`): am Mauszeiger liegt zusätzlich ein
  geländetreuer Ring in echter Größe — Vulkan 7 m, Erdbeben 7 m, Feuerregen 7,2 m (blasser zweiter Ring:
  Panik bis 11,5 m), Supertornado 4,4 m (blasser Ring: Startabstand der Satelliten, 6 m), Absinken 6 m,
  Baumwachstum 6 m (grün). Ebene (15,6 × 15,6 m) und Hypnose (4 × 4 m) zeigen ein Quadrat.
- **Golemin:** die drei Golems heißen in allen sichtbaren Texten **Golemin, Dämonengolemin,
  Genesisgolemin** (Mehrzahl Goleminnen). Bezeichner im Code (`Golem`, `golem`, …) bleiben.
- **Handbuch** (`scripts/ui/handbook.gd`): Overlay mit den Reitern Spiel, Gelände, Gebäude, Einheiten, Tiere, Zauber,
  Technologiebaum, Steuerung; Eintrag „Handbuch“ im Hauptmenü und im Pausenmenü, Esc schließt. Alle Zahlen kommen live
  aus `Balance` und den Registern der Seitenleiste, nur die Beschreibungen sind von Hand.
  **Bilder und Tiere (Nutzervorgabe 2026-12-25):** jeder Zauber hat ein Bild (`Handbook.SPELL_IMAGES`; bei Hypnose
  Krieger unter dem Hypnosezeichen), ebenso alle Baumarten samt beiden Dornen, Wasser, Hänge, Bodendeko und das Wetter.
  Der Eintrag „Schamanin“ zeigt ein **Fragezeichen**, denn sie ist immer eine der sechs darunter. Der Reiter **Tiere**
  (`animals_page`) beschreibt Hirschkuh, Hirsch, Affe, Plagetiere, Jagd und Vermehrung. Alle Bilder erzeugt
  `tests/render_handbook_images.gd` (ohne `--headless`, Gruppen einzeln wählbar), danach einmal `--import`.
  **Technologiebaum (Nutzervorgabe 2026-12-21):** eigener Reiter vor „Steuerung“ (`TechTree`,
  `scripts/ui/tech_tree.gd`), gezeichnet wie ein Age-of-Empires-Baum: Gebäude in drei Bändern (sofort baubar,
  Ausbau I, Ausbau II nach Tiefe der Voraussetzung), darunter in einer Klammer, was sie ausbilden oder bauen,
  und die Zauber, die sie freischalten (`Tribe.SPELL_PREREQUISITES`); die Startzauber stehen nicht darin.
  Goldene Pfeile = Voraussetzung live aus `Tribe.BUILDING_PREREQUISITES` („oder“ bei mehreren). Lage der Kästen
  von Hand (`TechTree.NODES`). Rechts die Wahl der Schamanin: ihre Gaben (`Handbook.shaman_text`) und grün
  markierte Kästen mit Abzeichen (`Balance.SHAMAN_BUILDING_SPEED` als „×2“, dazu `SHAMAN_EXTRA_MARKS`:
  Overdrive der Fuchsmagierin, Panzerreparatur der Drachenmaid, Hüttenausbau der Feenkönigin). Tooltip je Kasten
  mit Kosten, Voraussetzung bzw. Ausbildungsort. Die übrigen Reiter blieben unverändert. Bilder:
  `tests/diag_tech_tree_look.gd` (ohne `--headless`).
  **Fahrzeugleben (Nutzervorgabe 2026-12-12):** die Fahrzeuge nennen in der Faktenzeile ihre Leben
  (`Handbook.lives_text`: Katapult 1, Feuerramme `FIRERAM_FIRE_LIVES`, Luftschiff `AIRSHIP_HULL_HITS`,
  Bolzenwerfer 1) und im Text, was sie kostet und ob es zurückkommt; die Einleitung
  (`Handbook.vehicle_lives_intro`) erklärt, dass nur Feuer ein Leben kostet und Fußtruppen nur die Besatzung
  treffen. Beim Luftschiff steht hervorgehoben, dass ein Blitz es sofort zerstört.
  **Gelände und Bäume, mehr Zauberbilder (Nutzervorgabe 2026-12-12):** neuer Reiter „Gelände“
  (`Handbook.terrain_page`) mit Wasser, Sand, Gras, Fels, verbranntem Boden, Hängen und der Bodendeko (nur zum
  Ansehen) sowie den Baumarten Tanne, Laubbaum, Bambus und Palme, dazu Dornbusch und seit 2026-12-22 Farn (Holz je Art und Wachstumsfaktoren aus
  `Balance.TREE_TYPE_PARAMS`, Grenzen aus `TerrainData`); der Holz-Abschnitt im Reiter „Spiel“ verweist dorthin.
  Bilder: Gelände von einer echten Karte aus Spielperspektive (`terrain_*.png`, Fels vom Plateau), Bäume als
  Modell (`tree_*.png`). Neue Zauberbilder für Vulkan, Blitz, Feuerregen und den grünen Kreis des
  Baumwachstums (`spell_*.png`): die echten Zauber, auf der Insel gewirkt und aufgenommen
  (`render_handbook_images.gd`, Gruppe `world`; beim Feuerregen startet das Skript einige Geschosse des
  Schauers kurz nacheinander, weil ein Stein nur Sekundenbruchteile in der Luft ist). Das Skript nimmt seitdem
  Gruppen (`-- <ordner> trees,world`), um nur neue Bilder zu rendern.
  **Bilder (Nutzervorgabe 2026-12-12):** Gebäude, Einheiten und einige Zauber zeigen links neben dem Text
  ein Bild in 3/4-Ansicht (140 px, `Handbook.IMAGE_SIZE`, zweispaltige BBCode-Tabelle in `_entry`):
  Gebäude, Goleminnen, Fahrzeuge, Feuerball, Schwarm, Tornado und Supertornado als 3D-Modell, Fußeinheiten
  und Schamaninnen als Sprite (Ansicht vorn rechts, Ruhepose, in Stammesfarbe). Die golemischen Zauber zeigen
  ihre Golemin (`SPELL_IMAGES`). Die PNGs (`assets/handbook/<id>.png`, 256 px, transparent) erzeugt
  `tests/render_handbook_images.gd` (ohne `--headless`) einmal vorab, nicht zur Laufzeit; nach Modell- oder
  Sprite-Änderungen neu laufen lassen. Fehlt ein Bild, steht der Eintrag ohne. Dazu am selben Tag: Fenster
  1080 × 780, Abschnitt „Schamaninnen im Skirmish“ mit den Gaben aus `Balance` (`shamans_section`),
  grüner Hinweis bei Gebäuden, die eine Schamanin beschleunigt (`shaman_speed_note` aus
  `SHAMAN_BUILDING_SPEED`), Eintrag Bolzenwerfer, Fahrzeuge mit ihrer Werkstatt, Harpien-Holz beim
  Reinkarnationsplatz. Tooltip der Werwölfin (`ShamanKind.description`) nennt jetzt auch die Försterei.
  Seit 2026-12-07 (Nutzervorgabe) stehen bei den Goleminnen Start- und Maximalgröße, Unterhalt,
  die 30-m-Schwelle, die Regel der geraden Wege, die Härtung und der Zerfall der Dämonengolemin bei
  120 m (`Handbook.golems_intro`, `golem_text`, `demon_golem_text`, `genesis_golem_text`; die
  Dämonengolemin wird mit `DEMON_GOLEM_START_STEPS` beschworen, also 5 m, nicht 2 m); dazu ein Abgleich
  aller Beschreibungen mit dem Code (Niederlage ohne Golems, Unterhalt, Wachturm-Bann am Zielpunkt,
  Zerfall unbemannter Fahrzeuge u. a.).
  **Entschlackt (Nutzervorgabe 2026-12-12):** Selbstverständliches ist raus (Brave nicht zur Schamanin
  ausbildbar, Trampeln „ab der ersten Stufe“, Unterhalt „vor den Zaubern“, halbes Mana bei schnellerer
  Ausbildung, Doppelungen wie Harpien-Holz beim Reinkarnationsplatz, Wasser bei Kampf, Unterhalt in den
  Golemzaubern). Die Goleminnen-Einleitung erklärt die gemeinsamen Riesinnen-Effekte in Blöcken: Grundregeln
  (darin: Blitze treffen doppelt, bis sie gehärtet sind), **ab 30 m** (Waten, Einebnen, Sitzen), **Gigantin**
  (trampelt Gebäude und Fahrzeuge nieder, läuft gerade Wege; die Stufenregel fällt weg), **Gehärtet** (einfacher
  Blitz, Brand `GOLEM_BURN_DPS`, Katapult-Volltreffer höchstens `GOLEM_SIEGE_DAMAGE_FULL_SIZE`) und Unterhalt.
  Die drei Einträge nennen nur noch „ist Gigantin“ / „gehärtet“ und ihre eigenen Abweichungen (die Golemin
  ausgewachsen zusätzlich `GOLEM_FULL_SIZE_MAX_HP` und `GOLEM_FULL_SIZE_REGEN`). Der Blitz-Zauber nennt den
  doppelten Schaden an ungehärteten Goleminnen.

**Neue Mechaniken durch die Zauber:** Panik, Umherschleudern von Einheiten
(Wurf-Parabel → Rollen bis zum Ausrollen), Gebäudezerstörung in Stufen (§5),
Laufzeit-Terrainverformung (Erdbeben/Vulkan/Ebene/Absinken).

**Wurfregeln (gelten für JEDEN Wurf, nicht nur Zauber):**
- **Flughöhen-Deckel** `Balance.LIFT_MAX_HEIGHT` (8 m über dem Boden darunter).
  Nur der Aufstieg wird gekappt — wer höher startet (vom Zeppelindeck
  geschleudert), fällt von dort. Was vom Hochschub nicht mehr unter den Deckel
  passt, wirkt stattdessen **seitlich**.
- **Über den Rand = Sturz ins All** (Phase 10j; ersetzt die unsichtbare Mauer aus
  10c). Wer geschleudert, gestoßen oder gerollt die Scheibe verlässt, **stirbt im
  Moment des Randübertritts** und fällt danach als Leiche mit erhaltener
  Geschwindigkeit weiter, bis er unter `Balance.VOID_FALL_DEPTH` entsorgt wird. Der
  Tod am Rand (und nicht in der Tiefe) ist Absicht: Mana-Bonus, Todesschrei und
  Respawn-Zähler laufen dort, wo man sie sieht. Der Tod ist **lautlos**
  (`death_sfx_key()` leer) — **außer bei der Schamanin**, die hörbar stirbt, deren
  Töter den Mana-Bonus bekommt und die am Reinkarnationsplatz respawnt.
  Laufende Einheiten erreichen den Void nie (unbegehbar), Fahrzeuge lassen sich
  nicht schleudern, und **Luftschiffe behalten ihren Clamp** — sie werden
  befehligt, nicht geworfen. Zwei Granularitäten: **verlassen** wird per ZELLE
  entschieden (`_leaves_the_disc`), **fallen** per PUNKT (`has_ground`).
- **Fliegende Ziele:** Nahkampf und Bekehrung kommen nicht an sie heran, Lava
  ignoriert sie, und Feuerkrieger-Feuerbälle machen **+10 % Schaden**
  (`FIREWARRIOR_AIRBORNE_MULT`, auch je Flächenschaden-Opfer) und
  **beschleunigen** bei der Verfolgung. Ein tödlicher Treffer in der Luft tötet
  nicht sofort: die Einheit fällt als Ragdoll zu Boden und stirbt bei der Landung.
  Sie schreit dabei **oben**, im Moment des Treffers (`unit_air_death`, gilt auch
  für die vom Luftschiffdeck geschossene Besatzung; die **Schamanin** hat ihren
  eigenen Schrei `shaman_air_death`, Hook `Unit.air_death_sfx_key()`) — **genau einmal je Einheit**
  und **nur bei einem echten Lufttreffer**: wer am **Sturzschaden** stirbt, bekommt
  den normalen Todes-Sound am Ende des Rollens,
  weitere Treffer auf denselben fallenden Körper bleiben stumm; der eigentliche
  Todes-Sound kommt Sekunden später beim Aufprall. Die Landung eines Ragdolls ist stumm.
- **Wer die Landung überlebt, ist zu hören** (`unit_land`, `Unit.land_sfx_key()`):
  jede Landung, nicht nur die aus Zaubern — Klippensturz, Rückstoß über eine
  Kante, Tornado-Auswurf, Feuerkrieger-Uppercut. Gemeint ist die **Landung
  selbst**: dass der Rollschaden danach noch tötet, ändert den Sound nicht.
- **Verletzte fliegen leichter:** Die Anhebe-Chance des Feuerkrieger-Feuerballs
  skaliert **invers zu den Lebenspunkten** des Ziels — bei voller Gesundheit die
  Basis, kurz vor dem Tod das **Doppelte** (`FW_FIREBALL_LIFT_HP_MAX_MULT`, also
  4 % → 8 %; rollendes Ziel 8 % → 16 %). Die Summe aus Anheben und Umwerfen ist
  damit zur **Laufzeit nicht mehr konstant** — und gegen **rollende** Ziele
  gewinnt bewusst das Umwerfen (**50 %**, Rolldauer **+0,5 s** je Treffer,
  Nachbarn im Umkreis von **1,0 m** stürzen mit 50 % mit).
- **Ein rollendes Ziel wird nicht gestoßen, sondern gelenkt und beschleunigt**
  (der 0,35-m-Schubser war neben ~2,75 m Rollstrecke bedeutungslos): jeder Treffer
  richtet die Rolle vom Schützen weg und legt **+2 m/s** drauf, **gedeckelt bei
  12 m/s** (Tornado-Auswurftempo; der Deckel ist zwingend, weil die Rollgeschwindigkeit
  am Scheibenrand direkt zum Wurf wird). Damit wird die Rolle zur **Impulsrolle** und
  endet erst beim Ausrollen unter 1 m/s — deutlich später als die 0,5 s Mindestdauer,
  bei durchlaufendem Rollschaden. Stehende Ziele werden weiterhin gestoßen.

**Nachladen ist zielunabhängig:** Der Angriffs-/Nachladezähler einer Einheit (und der eines
Turm- oder Deckschützen) wird bei einem **Zielwechsel im Kampf nicht** zurückgesetzt — ein
sterbendes Ziel ist keine nachgeladene Waffe. Nur die **frische** Aufnahme eines Kampfes
(aus Leerlauf/Marsch oder per Befehl) schlägt sofort zu. Bis 2026-09-02 gab jeder Kill einen
Gratisschuss, was massierte Feuerkrieger auf das 1,44-Fache ihrer Feuerrate brachte.

**Buff-System (2026-09-09, `Unit.BUFF_*`):** ein generisches Effektsystem für
Einheiten, gedacht als Grundlage für spätere Zauber; erster Nutzer sind die
Fahrzeugauren des Technikers. Fünf Effekte:
- **Feuerresistenz** — der Brand macht höchstens **5 HP/s** statt 15 und löst
  **keine Panik** aus (ein Insektenschwarm dagegen schon: Feuerresistenz gilt nur
  für Feuer).
- **Bekehrungsresistenz** — ein Prediger muss **3 s** auf das Ziel einreden, bevor
  es sich überhaupt hinsetzt; danach läuft die Bekehrung normal. Der **erste**
  Prediger belegt den Platz, ein zweiter wird abgewiesen, solange der erste
  weitermacht (sonst setzten zwei Prediger einander im Scan-Takt zurück und das
  Ziel wäre unbekehrbar). Bricht die Predigt **0,6 s** ab, verfällt der Vorlauf.
- **Panikresistenz** — der Panikeffekt greift nicht, der **Schaden zählt trotzdem**.
- **Regeneration** — heilt **auch im Kampf** (überspringt nur die 8-s-Wartezeit,
  die Rate bleibt).
- **Stärke** — Angriffsmultiplikator **×1,8 je Stapel, multiplikativ** (bis 2026-11-21 ×1,5) und **ohne
  Deckel**. Wirkt auf **Nahkampf UND Fernkampf**: der Feuerball des Feuerkriegers
  friert den Multiplikator **beim Abwurf** ein (der Schütze kann im Flug sterben).
  Katapult und Feuerramme sind bewusst außen vor — deren Schaden ist Stufen-/
  Flächenlogik, keine HP eines Angreifers.

Zwei Entwurfsentscheidungen, die man kennen muss, bevor man daran arbeitet:
**Auren haben keinen Timer** (`set_aura_buffs`, Replace-Semantik — das Fahrzeug
sagt jeden Tick neu, was es gibt; verschwindet der Techniker, ist der Buff im
selben Tick weg, es gibt keinen Aufräumpfad zum Vergessen), und **befristete
Buffs zählen im eigenen Tick herunter** statt gegen eine gemeinsame Uhr — fast
alle Tests ticken Einheiten direkt, eine Manager-Uhr stünde dort still. Preis
davon: eine Einheit mit Buff-Arbeit **verweigert den SoA-Hold**
(`_has_pending_buff_work`, wie schon `_burn_time`), sonst liefe „heilt im Kampf"
ausgerechnet im Kampf nie. Angezeigt wird **ein** Sammelsymbol über dem Kopf
(`StatusFxRenderer.FX_BUFF`) mit der **niedrigsten** Priorität — Brand, Panik und
die Hypnose-Spirale verdrängen es.

**Zustandsanzeigen werfen keinerlei Schatten** (Sterne bei kritischer
Verletzung, Panik, Brand, Hypnose): es sind UI-Glyphen über dem Kopf, und in der
Massenschlacht würden hunderte davon die Shadow-Map fluten. Weltgeometrie
(Gebäude, Bäume, Fahrzeuge) wirft weiterhin Schatten.

**Skirmish-Karten (Phase 7i, Kantenlängen in 10j gewachsen):** Auswahl im
Skirmish-Setup — **Insel** (Standard, 144), **Seenland** (288, See mittig, Start in
den Ecken), **Bergpass** (288, Gebirge mit 3 Pässen; **entfernt 2026-12-07**, siehe unten), **Plateau** (144, erhöhte
Start-Plateaus mit Rampe). Terrain-Kantenlänge ist pro Karte variabel
(`MapGenerator.STANDARD_SIZE` / `LARGE_SIZE`; `TerrainData.SIZE` = 128 ist nur noch
die Default-/Testgröße). Die Kanten wuchsen um **×1,128**, damit die **Fläche der
Scheibe der alten Quadratfläche entspricht** (99,4 %) — die Scheibenwelt kostet
also keine Spielfläche. Alle Karten sind rund.
**Neue Karten (Nutzervorgabe 2026-12-05):** **Große Insel** (288, `ISLAND_LARGE`, bisher nur im Überleben),
**Flusstal** (288, mäandernder Fluss West–Ost mit 3 Furten; Spieler Südufer West, KI 1+2 am Nordufer, KI 3 Südufer
Ost — die KIs sind einander näher als dem Spieler) und **Kontinent** (`HUGE_SIZE` = 432, dreifache Kante; Spieler im
Süden, KIs auf einem Bogen im Norden bei 210/270/330°, zwei Gebirgsgrate vom zentralen See zum Rand mit je zwei
Pässen trennen das Spielerdrittel — Grat als Spitzdach ohne begehbare Krone, `CONT_*`).
**Kartenwechsel (Nutzervorgabe 2026-12-07):** **Bergpass entfällt** (aus `MapGenerator.map_ids()` entfernt;
`map_size("bergpass")` bleibt 288, damit alte Spielstände ihre gespeicherten Höhen behalten; Lagtest,
`benchmark_earlygame` und `diag_ai_buildup` laufen jetzt auf Seenland). Neu, beide 432 (`HUGE_SIZE`):
**Inselreich** (`inselreich`, `ARCH_*`) — je Stamm eine runde, leicht hügelige Insel (Radius 0,19 · size, Mitte
0,285 · size vom Zentrum; Spieler Süd, dann Nord, West, Ost), dazu eine kleine neutrale Insel in der Mitte; ringsum
Wasser bis zum Rand. Keine Insel berührt eine andere: hinüber nur per **Landbrücke** (Meerengen etwa 12–22 Zellen,
2–3 Würfe; die KI baut die Brücke selbst über `AIController._tick_unblock_path`). Strand in festen Zellbreiten
(3 Zellen Schelf, 12 Zellen begehbarer Strand), Bauflächen um die Anker geglättet.
**Vier Rampen** (`rampen`, `RAMP_*`) — je Stamm ein ebenes, hohes Plateau (Höhe 38, Radius 0,111 · size, auf den
Achsen in 0,352 · size Abstand), von jedem eine lange (~90 Zellen), breite (24 Zellen) und steile Rampe
(0,37 m je Zelle ≈ 20°, begehbar, unter `STEEP_ROLL_SLOPE`) hinab zum ebenen Quadrat in der Mitte (28 × 28, Höhe 5),
wo sich alle vier treffen. Alles andere ist Wasser; jede Kante fällt als Klippe ab, die Rampen sind die einzigen
Landwege. Plateaus liegen über `GRASS_MAX` (Fels, nur Standardbäume).
**Vulkanwelt** (`vulkanwelt`, `VOLC_*`, Nutzervorgabe 2026-12-10) — doppelte Kante (288). Ein runder Kontinent mit
sanften Hügeln in einem **blutroten Meer** unter einem **lila-roten Sternennebel** (`WorldLook`: Texturen
`assets/textures/terrain/water_blood.png` und `assets/textures/sky/nebula_crimson.png`, beide erzeugt; Wasserfall und
Minimap-Wasser rot). Basen auf den Achsen in 0,30 · size Abstand (Spieler Süd, dann Nord, West, Ost), Bauflächen
geglättet, je ein See auf den Diagonalen, ringsum Küste und Wasserfall. In der Mitte eine ebene Ascheebene
(Radius 0,10 · size ≈ 29 m, Höhe `VOLC_CENTER_HEIGHT`).
Eigene Regeln (`TotemWorld`, Werte `Balance.TOTEM_*`):
- **Je Stamm eine Uhr.** Sie startet mit `TOTEM_CALM_TIME` (240 s). Jedes Opfer im eigenen Totem stellt sie wieder auf
  die volle Zeit; mehrere Opfer auf einmal bringen nicht mehr. Seit 2026-12-12 zählt das Opfer, sobald der
  Gefolgsmann hineingeht; er bleibt dann 3:50 darin (§5 „Totem“). Das Totem steht seitdem 4 m außerhalb der
  Ascheebene, auf der Linie zur Basis, in Reichweite der Lavabomben der Mitte.
- **Läuft sie ab, beginnt die Unruhe:** nach `TOTEM_UNREST_FIRST_DELAY` (15 s) bricht der erste Vulkan aus, danach
  alle `TOTEM_UNREST_INTERVAL` (40 s) ein weiterer. Sie stehen auf einem Ring um die Siedlungsmitte (Mittel der
  Gebäude des Stammes ohne Totem, `TotemWorld.settlement_center`), der mit der Dauer der Unruhe schrumpft: von
  `TOTEM_UNREST_START_DISTANCE` (52 m) auf `TOTEM_UNREST_MIN_DISTANCE` (8 m) in `TOTEM_UNREST_APPROACH_TIME` (300 s).
  Das nächste Opfer beendet die Unruhe; die nächste beginnt wieder außen.
- **Gilt für jeden Stamm**, auch für die Gegner. Eine KI opfert von selbst: ab `TOTEM_AI_LEAD` (60 s) Restzeit schickt
  `TotemWorld._tick_ai_duty` den nächsten freien Brave ins Totem. Hat sie keinen, trifft es auch sie.
- **Die Mitte** bricht unabhängig von allen Uhren aus: erstmals nach `TOTEM_CENTER_FIRST_DELAY` (60 s), danach alle
  `TOTEM_CENTER_INTERVAL_MIN`..`MAX` (70–110 s) an einem zufälligen Punkt der Ascheebene. `TOTEM_CENTER_SMOOTH_DELAY`
  (30 s) später wird die Ebene in `TOTEM_CENTER_SMOOTH_DURATION` (8 s) wieder eingeebnet (`TotemWorld.smooth_center`).
- Die Vulkane sind die des Zaubers (bleibender Berg, zwei Lavawellen, verbrannter Boden) und gehören niemandem. Kein
  Ausbruch steht näher als `TOTEM_SAFE_RADIUS` (13 m) an einem Totem, damit es erreichbar bleibt.
- Anzeige oben in der Mitte (`TotemHud`): Restzeit, Warnung in der letzten Minute, in der Unruhe Dauer und Abstand des
  nächsten Vulkans. Meldungen beim Beginn der Unruhe und nach dem Opfer.
- Prüfung: `tests/test_totem_world.gd`; Optik `tests/diag_volcano_world_look.gd` (Karte, Himmel, Meer, Totem) und
  `tests/diag_volcano_world_match.gd` (echte Partie bis in die Unruhe).
Reihenfolge im Menü: Insel, Plateau, Seenland, Große Insel, Flusstal, Kontinent, Inselreich, Vier Rampen, Vulkanwelt.
Prüfung: `tests/test_maps.gd`.

### Zaubersperre, eine Golem-Ladung, Försterei hinter der Kaserne (Nutzervorgabe 2026-12-20)
Erster Schritt zu drei Ausbaurichtungen (Magie → Goleminnen, Technik → Fahrzeuge, Natur → Försterei und
später Tierzucht) und etwas Balancing.
- **Eine Ladung je Golemzauber:** Golemin, Dämonen-, Genesis- und Engelsgolemin halten nur noch **1 Ladung**
  (`Balance.SPELL_GOLEM_MAX_CHARGES` 2 → 1, die anderen drei erben den Wert). Kosten bleiben.
- **Zaubersperre** (`Tribe.SPELL_PREREQUISITES`, `Tribe.spell_unlocked`, `Spell.locked`): ein Zauber **lädt
  nur**, solange ein **fertiges** Gebäude der genannten Art steht (gleiche Regel wie die Bauvoraussetzungen:
  lebt, keine Baustelle). Die vier Golemzauber brauchen eine **Ritualkammer**, Baumwachstum ein **Sägewerk**, Stampede eine
  **Försterei**. So hat jede Ausbaurichtung etwas mit Wachstum (Nutzervorgabe 2026-12-29): Natur den Nachwuchs der
  Tierzucht, Magie die Genesisgolemin, Technik das Baumwachstum. Vorher hing die Genesisgolemin seit 2026-12-21 an der
  Tierzucht und das Baumwachstum an der Försterei; Stampede war bis 2026-12-29 nicht gesperrt.
  - Gesperrt nimmt der Zauber kein Mana (`Spell.wants_mana`), sein Anteil geht an die übrigen wie bei einem
    abgeschalteten Zauber. **Schon gespeicherte Ladungen bleiben einsetzbar** und der angefangene Balken bleibt
    stehen; fällt die Kammer, ist also eine geladene Golemin nicht verloren.
  - `Tribe.refresh_spell_locks()` setzt die Sperren zu Beginn jedes `Tribe.tick` (ein Durchlauf über die Gebäude)
    und in `set_spells`; kippt eine, kommt `spell_charges_changed`. Nicht im Spielstand, sie ergibt sich nach dem
    Laden im ersten Tick neu.
  - Szenarien, die Ladungen direkt setzen (Überleben füllt sie je Welle auf, Debug-Schamanin, Menükampf), bleiben
    spielbar: Ladungen sind nicht gesperrt, nur das Laden.
  - **Zauberleiste:** ein gesperrter Zauber ist gedimmt wie ein abgeschalteter, ohne Ratenbalken und Restzeit;
    der Tooltip nennt „Gesperrt — lädt erst mit: Ritualkammer“ bzw. „Försterei“ (Eintrag `requires` in
    `Sidebar.default_spell_entries`). Das Handbuch nennt die Bedingung in der Faktenzeile und bei Försterei,
    Sägewerk und Ritualkammer.
- **Försterei hinter der Kaserne** (`Tribe.BUILDING_PREREQUISITES`): baubar nur, solange eine fertige Kaserne
  steht; Baumenü graut aus („Benötigt: Kaserne“).
- **KI:**
  - Jede KI baut **eine Ritualkammer** als Schlüssel für die Golemzauber (`Balance.AI_GOLEM_KEY_CHAMBERS`,
    `AIPersonality.ritual_target`), auf derselben Sprosse wie die Fuchsmagierin direkt nach dem Tempel; die
    Sprosse blockiert die Leiter nicht, solange kein Tempel oder Feuertempel fertig ist. **Opfern** tut die
    Fuchsmagierin immer, seit 2026-12-21 jede andere KI, sobald ihre Ritual-Linie läuft
    (`AIPersonality.sacrifices`, §7 „Ausbaulinien der KI“).
  - Die Försterei-Sprossen warten auf eine fertige Kaserne (`counts["forester_unlocked"]`), ohne die Leiter zu
    blockieren.
  - In der Ladeplanung (`_tick_spell_charging`) zählt ein gesperrter Zauber als voll: die KI spart nicht auf ihn
    und rechnet ihn nicht ins Zeitbudget.
- Prüfung: `tests/test_spell_locks.gd`.

### Göttervision (Nutzervorgabe 2026-12-21, gebaut 2026-12-22)

Zauber 18, Aufklärung ohne Einheit vor Ort (`scripts/spells/god_vision_spell.gd`, `GodVisionSpell`).
- **2 Ladungen**, **300 Mana** je Ladung (`Balance.SPELL_GOD_VISION_CHARGE_COST`; Nutzervorgabe 2026-12-29,
  vorher 450). Taste **O** (`cast_spell_18`), Symbol Auge mit Strahlen
  (`UiTheme._draw_god_vision`).
- **Lädt nur mit einem fertigen verstärkten Wachturm** (Nutzervorgabe 2026-12-22,
  `Tribe.SPELL_PREREQUISITES[&"god_vision"]`); es gilt die Zaubersperre wie bei den anderen gesperrten Zaubern
  (§6 „Zaubersperre“): gespeicherte Ladungen bleiben einsetzbar. Leiste: „Benötigt: Verstärkter Wachturm“,
  Technologiebaum: Kasten unter dem verstärkten Wachturm.
- **Reichweite unbegrenzt** (`SPELL_GOD_VISION_CAST_RANGE = INF`, `Spell.unlimited_range()`): jeder Punkt der
  Scheibe ist ein gültiges Ziel, auch unerkundeter. Die Schamanin läuft nicht los, sondern zaubert nach dem
  üblichen Wind-up, wo sie steht (auch aus Wachturm und Luftschiff). Bei der Zielwahl gibt es keinen
  Reichweitenring, nur den Wirkkreis von 20 m am Mauszeiger (`SpellTargeting.area_rings`); das Handbuch nennt
  „unbegrenzte Reichweite“.
- **Effekt:** am Zielpunkt wird **20 s** (`GOD_VISION_SECONDS`, bis 2026-12-29 10 s) lang ein Kreis mit **20 m Radius**
  (`GOD_VISION_RADIUS`) aufgedeckt, als stünde dort eine eigene Einheit. Gebaut auf dem Auge der Kampagnenszenen
  (`FogOfWar.add_eye`), es gelten die Regeln des Nebels (§3 „Nebel des Krieges“): das Gebiet ist danach erkundet,
  gesehene Feindgebäude bleiben im Gedächtnis, feindliche Einheiten sind während der 20 s sichtbar, anwählbar
  und angreifbar. Danach deckt sich der Nebel wieder zu. Nur der zaubernde Stamm sieht es.
- **Zauberbann:** ein bemannter feindlicher Wachturm verbietet wie bei jedem Zauber das Ziel in seinem Bann
  (unverändert, `TribeCommands.cast_spell`).
- **Ohne Nebel** (Überleben, Sandkästen, Fahrzeugszenarien, Menükampf) bekommt kein Stamm den Zauber (`Main`
  filtert ihn aus dem Satz); fehlt der Nebel trotzdem, schlägt er fehl und die Ladung bleibt.
- **Spielstand:** laufende Augen werden seit 2026-12-22 mit dem Nebel gespeichert (`FogOfWar.save_state`
  „eyes“, auch im Fingerabdruck), eine Vision läuft nach dem Laden zu Ende.
- **KI:** nutzt die Göttervision nicht (steht in keinem `spell_goals`, wird deshalb nicht geladen).
- Sounds `spell_voice_god_vision` / `spell_god_vision` (fehlen: stumm). Eine eigene Optik am Zielpunkt gibt es
  noch nicht; man sieht den Nebel aufgehen.
- Prüfung: `tests/test_god_vision.gd` (Werte, Sperre, Sicht 20 s und 20 m, Gedächtnis, Zaubern ohne Laufen,
  ohne Nebel, Spielstand).

### Stampede (Nutzervorgabe 2026-12-21, gebaut 2026-12-22)

Zauber 19 (`scripts/spells/stampede_spell.gd`, `StampedeSpell`), eine Tierplage, die den Wald frisst.
- **4 Ladungen**, **170 Mana** (`SPELL_STAMPEDE_*`; Nutzervorgabe 2026-12-22, vorher 3 und 150, anfangs 200 Mana), Reichweite **11 m**, Taste **U** (`cast_spell_19`). Lädt
  seit 2026-12-29 (Nutzervorgabe) **nur mit fertiger Försterei** (§6 „Zaubersperre“), vorher nicht gesperrt. Wirkkreis 15 m am Mauszeiger (anfangs 6 m), Symbol rennender Hirsch.
- **Effekt:** am Ziel erscheinen **16 Plagetiere** (`STAMPEDE_ANIMALS`, anfangs 20), 8 Affen und 8 Rehe, in vier Gruppen
  zufällig über das Feld verstreut (`_cluster_spot`, möglichst 8 m auseinander). **Jedes Tier läuft sofort zum nächsten
  Baum oder Holzstapel** (`_to_nearest_food`), nicht nur die Mütter (`AnimalManager.spawn_plague` über `AnimalHarm`). Die Beschwörung zählt nicht gegen die Obergrenze.
  Auf Wasser scheitert der Zauber, die Ladung bleibt.
- **Baumzerstörung kommt aus dem Vermehrungsdrang:** einen eigenen Schaden gibt es nicht, jedes Junge kostet zwei Holz.
  Verhalten, Obergrenze und Gegenwehr der Plagetiere: §4 „Plagetiere“.
- Wirkt in jeder Partie: der `AnimalManager` läuft seit 2026-12-22 immer mit (außer im Menükampf), notfalls leer.
- **KI:** setzt sie vorerst nicht ein (Nutzervorgabe: erst testen); sie steht in keinem `spell_goals`.
- Sounds `spell_voice_stampede` / `spell_stampede` (fehlen: stumm).
- **Gemessen** (288er-Fläche, ungestört, ohne nachwachsende Bäume): 250 Bäume → nach 6 min 260 Tiere und noch
  122 Bäume; 600 → nach 7 min 610 Tiere und 291 Bäume. Dann ist die Obergrenze erreicht. Im echten Skirmish (354 Bäume, gemessen mit 8/10 und 20 Tieren) wächst
  der Wald der Karte zuerst schneller nach, als die Plage frisst; ab etwa 5 min (222 Tiere, 539 Bäume) schrumpft er
  (6 min: 303 Tiere, 515 Bäume).
- Prüfung: `tests/test_stampede.gd`; im Spiel `tests/diag_stampede_look.gd` (ohne `--headless`).

### Schadenszauber an Goleminnen und Fahrzeugen, Lavakontakt (Nutzervorgabe 2026-12-22)

- **Trefferkreis statt Mitte:** Feuerball, Feuerregen, Blitz, Schwarm, Erdbeben, Tornado und Lava messen bei Golems zum
  Rand ihres Trefferkreises (`Golem.hit_radius` = Körperkreis, im Sitz und Krebsstand der größere Zielkreis;
  `UnitManager.get_units_touching`, `body_dist`). Ein auf sie gezielter Feuerball zerspringt an diesem Rand. Auf eine
  Riesin fällt damit fast jeder Stein des Feuerregens als Direkttreffer; das gilt auch für eigene.
- **Reichweite:** Zielt ein Schadenszauber (`Spell.reaches_body`: die genannten, Supertornado, Vulkan) auf eine
  gegnerische Golemin, zählt die Reichweite bis zu diesem Rand (`Shaman._cast_dist`), auch vom Turm und vom Luftschiff.
  Ein Klick auf ihren Körper wählt sie jetzt auch beim Feuerball fest an (`SpellTargeting.GOLEM_SPELLS`).
- **Lavakontakt** (`Unit.lava_contact`): solange der Kontakt dauert, ein Treffer je Sekunde (`LAVA_DAMAGE_INTERVAL`)
  ohne Obergrenze, 20 Schaden, bei Golems **40** (`LAVA_GOLEM_CONTACT_DAMAGE`, auch bei gehärteten). Währenddessen ruht
  der Brand; danach brennt die Einheit wie bisher 4 s für 60 (gehärtet 5/s). Feuerschutz (Buff, Drachenmaid): 20 bei der
  ersten Berührung, danach 5 je Sekunde. Vorher: 20 einmal, dann Brand mit 15/s.
- **Fahrzeuge in Lava:** es zählt der Rumpf (Rechteck aus `chassis_half_length`/`_width`, `body_covers`). Höchstens ein
  Treffer je Sekunde aus aller Lava zusammen, und weiter nur einer je Lavaquelle. Im Vulkankrater verliert die
  Feuerramme damit ein Leben je Sekunde statt fünf.
- Tiere brennen in Lava wie bisher (§4). Tests: `tests/test_spell_damage.gd`.

## 7. Skirmish-KI

- Im Gefecht gilt die gewählte **Schwierigkeit** für alle KI-Gegner. Sie wird mit der Partie gespeichert.
  Neue Partien und ältere Spielstände ohne diese Angabe starten auf **Schwer**.

| Stufe | Frühester Angriff | Pause nach einer Welle | Neue Baustelle frühestens alle | Zauberentscheidung alle | Gezielte Aufzucht |
| --- | --- | --- | --- | --- | --- |
| Leicht | 5 Minuten | 90 s | 8 s | 5 s | keine |
| Mittel | 2½ Minuten | 45 s | 4 s | 2 s | bis 15 m |
| Schwer | wie bisher | keine zusätzliche Pause | 1 s | 1 s | bis 30 m |

- Die Zeiten gelten in Spielsekunden. Die KI verteidigt ihr Dorf von Anfang an. Auf Leicht und Mittel
  bildet sie weniger Kämpfer aus. Auf Leicht entfallen auch die separaten Überfälle der Schamanin.
- Die KI nutzt **exakt dieselben Mechaniken** wie der Spieler (keine Cheats, gleiche
  Ressourcen-/Mana-/Trainingsregeln).
- **State-Machine** mit mindestens drei Zuständen:
  - **Build-State:** Hütten bauen, Holz sammeln lassen, Trainingslager errichten.
  - **Train-State:** Braves in Trainingsgebäude schicken, Armee aufbauen.
  - **Attack-State:** Truppen sammeln und mit Schamanin + Trupps die Spielerbasis angreifen.
- Übergänge z. B. nach Schwellwerten (Bevölkerung, Gebäudezahl, Armeegröße, Mana).

**Verstärkung und Überfälle (2026-12-29):**
- Alle zehn KI-Takte prüft `AIController._tick_hut_rallies`, ob nach Abzug der Braves auf dem Weg
  zur Ausbildung noch mehr Braves als die Wirtschaftsreserve des Wesens übrig sind. Bei Überschuss
  schicken 60 % der Hütten ihren Nachwuchs direkt in die Ausbildung, bei fehlender Armee bis zu 90 %
  (`AI_TRAINING_SURPLUS_BUILD`, `AI_TRAINING_SURPLUS_ARMY`). Die KI rundet ab und lässt immer mindestens
  eine Hütte frei. Ohne Überschuss gelten die normalen Anteile des Wesens.
- Ab 150 m zur nächsten bekannten Basis (`AI_DISTANT_BASE`) nutzt die KI während des Aufbaus die
  normalen Anteile, sobald die Hauswache steht. Unterhalb der Wachstärke oder ab 120 Anhängern
  (`AI_DISTANT_BUILDUP_POP`) kann sie den Überschuss auch dort zur Verstärkung nutzen.
- In einer laufenden Angriffswelle zählt der gemeinsame Befehlstimer für Angriff und Abwehr nur
  einmal pro Takt. Unter fünf Gegnern nach Kampfgewicht schickt `_intercept_raiders` die nächsten
  verfügbaren Fußtruppen im eigenen Verteidigungsradius zum Abfangen. Es sind höchstens die
  Bedrohungsstärke plus eins und höchstens die Hälfte der marschbereiten Truppe. Die Schamanin
  bleibt bei der Welle. Kennt der Stamm noch kein angreifbares Gebäude, erkundet die Welle den
  gemerkten Reinkarnationsplatz, solange er außer Sicht liegt. Ab `AI_ATTACK_ABORT_ENEMIES` (5)
  übernimmt die normale Dorfverteidigung. Neutrale Fahrzeuge zählen nicht als Angreifer.
- `tests/diag_ai_match.gd` prüft das Ausscheiden mit `GameState.is_tribe_defeated` und meldet Sieg,
  gleichzeitiges Ausscheiden oder Zeitlimit. `map=insel` ist ein Alias für `map=island`, damit
  auch der alte Aufruf die Tiere und den Unterwuchs der Insel lädt.

**KI-Ausbildung und Holz zu Baustellen (Nutzervorgabe 2026-11-23):**
- Seit 2027-01-01 eröffnet die KI nur dann eine neue Baustelle, wenn der Stamm mindestens einen
  lebenden Brave oder einen freien Techniker hat (`AIController._tick_build`). Bestehende Baustellen
  bleiben den bisherigen Regeln unterworfen.
- **Kurze Schlangen, mehr Lager:** höchstens `AI_TRAIN_QUEUE_PER_CAMP` (6) Braves je Ausbildungsgebäude
  (wartend + drinnen, als `queue_limit` auch für Hütten-Sammelpunkte); der Ausbildungsschub verteilt
  sich auf alle Lager einer Art (`_camp_with_room`). Stehen alle fertigen Lager einer Art
  `AI_CAMP_BACKLOG_TICKS` (15) KI-Takte am Limit und ist keines im Bau, plant die KI ein weiteres
  (`_camp_backlog` → counts `camp_backlog` → `AIState.missing_camp_kind`); Deckel je Art jetzt 6
  (`AI_MAX_CAMPS_PER_KIND`, vorher 4).
- **Holz gezielt zur Baustelle:** Bauarbeiter holen nie aus Holzstationen und Stapel nur bis 24 m um die
  Baustelle. Deshalb ist jetzt **jede** Baustelle, der Holz fehlt, ein Nachschubziel
  (`_supply_targets`, größte Lücke zuerst), sobald es einen solchen fernen Vorrat gibt
  (`_has_remote_stock`: Station mit Bestand außerhalb ihres Aufnahmeradius oder Stapel weiter als 24 m);
  so viele Träger, wie Gänge fehlen (bis 3), bis zu 4 Trupps (`AI_MAX_SUPPLY_CREWS`). Der Nachschub
  läuft jetzt auch, wenn die Fälltrupps vollzählig sind (vorher nur, solange welche fehlten). Zwei
  Fehler im Nachschub-Brave behoben: er holte nie aus einer Station (`_tick_haul_pickup` verlangte ein
  Depot als Ziel) und lieferte nicht an sein Ziel, sondern an das bedürftigste Gebäude neben der Quelle
  (`_tick_loose_deliver`); Mitträger zählen jetzt mit (`_supply_peers_load`).

**KI und Golems (Nutzervorgabe 2026-11-21, `scripts/ai/ai_golems.gd`, Werte `Balance.AI_GOLEM_*`):**
- **Aufzucht vor dem Angriff.** Auf Mittel und Schwer plant die KI ab 120 Einwohnern und aktivem Ritualzweig
  die erste Ritualkammer bevorzugt ein, sobald genug Wohnraum frei ist. Die Fuchsmagierin und der Ökonom
  bevorzugen die normale Golemin, der Aggressor die Dämonengolemin und der Verteidiger die Engelsgolemin.
  Die Schamanin beschwört im sicheren Dorf, sobald sie eine Ladung und der Stamm sechs Braves über der
  Wirtschaftsreserve hat. Eine vorhandene Golemin kann die KI direkt großziehen.
- Die KI schickt bis zu zwei freie Braves pro Sekunde zur Kammer und hält die Golemin für die Verteidigung
  im Dorf. Bei ernster Gefahr pausieren neue Opferaufträge. Mit der Zielgröße, nach 60 Sekunden ohne
  Fortschritt oder bei höchstens 75 Sekunden Restlebenszeit darf sie mit der Angriffswelle ausrücken.
- **Beschwörung im Gefecht.** Sie beschwört 3 m vor ihrer Schamanin in Richtung des Ziels, wenn ein Feindgebäude im
  Zauberradius steht (wie seit 2026-09-06), in einem großen Gefecht (mindestens 6 Bodenfeinde im Zauberradius,
  `AI_GOLEM_SUMMON_MIN_ENEMIES`) oder gegen einen feindlichen Golem — höchstens 3 eigene Golems zugleich
  (`AI_GOLEM_MAX`). Reihenfolge (`AIGolems.summon_order`, ein Zauber ohne Ladung fällt durch): **daheim** (Schamanin im
  Verteidigungsradius, Bedrohung oder nicht im Angriff) Genesis → Engel → Dämon → Golem, **draußen** Engel → Dämon → Golem → Genesis.
  Die Engelsgolemin kommt nur infrage, wenn die KI opfert und noch keine hat.
- **Der Genesisgolem ist vor allem Hauswache** (seit 2026-11-23 nicht mehr nur): er verteidigt, zieht aber mit der Angriffswelle und dem Zaubervorstoß, solange daheim keine Bedrohung ist, er mindestens 75 % seines Lebens hat (`AI_GENESIS_ATTACK_HP_SHARE`) und kein Holz ausliefert (`AIGolems.joins_wave`). **Holz:** untätig fällt er in einem Waldstück nahe der Basis (`_tick_genesis`, `order_chop_area`) und bringt sein Holz zur nächsten eigenen Baustelle, der noch Holz fehlt, sobald er `AI_GENESIS_DELIVER_MIN` (10) trägt, so viel, wie sie noch braucht, oder nicht mehr fällt (`GenesisGolem.order_deliver_wood`: er läuft zur Tür und legt dort ab, was ihr fehlt, als Stapel, den die Baustelle aufsaugt; den Rest behält er; nach 90 s ohne Ankunft gibt er auf). Ohne Bedarf isst er sein Holz wie bisher und wächst.
- **Rückzug** (Nutzervorgabe 2026-11-23, `AIGolems.retreat_decision`): fällt ein KI-Golem unter 30 % seines Lebens, während er weiter als der Verteidigungsradius von der Basis steht, marschiert er heim (einfacher Marsch, er wehrt sich unterwegs nicht; sitzend steht er erst auf) und ist aus allen Marschbefehlen heraus (`is_retreating`, `_marching_only`), bis er 80 % wieder hat (`AI_GOLEM_RETREAT/RETURN_HP_SHARE`).
- **Sitzen:** ein KI-Golem ab 30 m setzt sich, wenn mindestens 8 Feinde in Reichweite seiner Sitzangriffe stehen
  (`AI_GOLEM_SIT_MIN_ENEMIES`, `Golem.sit_reach_radius`), und steht nach 6 KI-Takten ohne Feind darin wieder auf
  (`AI_GOLEM_STAND_TICKS`) — über `TribeCommands.order_golem_sit/_stand` wie die Taste V. Sitzende werden in den
  Wellenbefehlen übergangen (sie nehmen ohnehin keine an).
- **Gewicht:** ein Golem zählt nach seinem Leben (`AIGolems.power_of`: Leben / 80, mindestens 1) — eigene in der Armee
  (Wellengröße, Verteidigungskraft), feindliche in der Bedrohung. Vorher zählte jeder Golem als ein Mann.
- **Kein schwächerer Gegengolem (Nutzervorgabe 2026-12-05):** steht ein feindlicher Golem im Zauberradius, überspringt
  `_summon_golem` jede Golemart, deren frischer Golem weniger Leben hat als er (`AIGolems.summon_holds_its_own`:
  Golem 800, Dämon 500, Genesis 1000) — gegen einen größeren bekäme er nur Schaden.
- **Blitz zuerst (Nutzervorgabe 2026-12-05):** steht ein feindlicher Golem mit mindestens
  `AI_LIGHTNING_PRIORITY_GOLEM_HP` (800) Leben im eigenen Gebiet (Bedrohung, `threat["golem"]`), lädt die KI
  `AI_LIGHTNING_PRIORITY_TICKS` (120) Takte lang nur Blitz, bis er voll ist (`_note_golem_threat`,
  `_tick_spell_charging`). Kleine Golems oder Golems außerhalb des eigenen Gebiets lösen das nicht aus.
- **Gegen feindliche Golems:** Blitz (doppelter Schaden), sonst Feuerregen (voller Brand), nie auf eigene Einheiten; im
  Dorf greifen die Feuerkrieger der Verteidigung den Golem gezielt an, die Miliz geht nur auf Feinde zu Fuß und nur so
  viele, wie dort Nahkampfplätze sind (ein Brave ohne Platz nähme sonst den Golem).
- Messung: `tests/diag_ai_match.gd` druckt je KI eine Golemzeile (Größe, Leben, was er tut, Holz, Zähler).

**KI-Persönlichkeiten (Nutzervorgabe 2026-11-22, `scripts/ai/ai_personality.gd`):** dieselben Regeln, derselbe
Controller, verschiedene Prioritäten. Auswahl im Skirmish-Menü je KI („Zufällig“ = verschiedene, solange welche übrig
sind; `AIPersonality.resolve_ids`), headless `-- personalities=aggressive,economic,defensive` (Stammreihenfolge).
Im Spiel zeigt der Tooltip der Stammesbalken in der Seitenleiste die Persönlichkeit (`Tribe.ai_personality_name`).
Seit Phase 10n heißt die Persönlichkeit im Menü **„Wesen“**; daneben wählt man je KI die Schamanin (§4 „Drei
Schamaninnen zur Wahl“).
- **Schamaninnen-Schicht (Phase 10n Schritt 6, 2026-12-12):** erst entsteht das Wesen, dann legt
  `AIPersonality.apply_shaman(kind)` die Schamanin darüber (einmal je Objekt; `AIController.apply_personality` beim
  Start, nach `setup` und beim Laden, gespeichert wird weiter nur das Wesen). Die drei Wesen bleiben erkennbar.
  - **Kasernenrechnung:** `AIState.camp_targets` teilt die Ausbildungszeit durch das Tempo des Stammes
    (`counts["camp_speeds"]` aus `Tribe.building_speed`), sonst plant die Werwölfin doppelt so viele Kasernen und die
    Lamia doppelt so viele Tempel wie nötig.
  - **Werwölfin:** Armee-Mix +0,1 Krieger zulasten der Feuerkrieger (`AI_SHAMAN_SHARE_SHIFT`), eine Försterei mehr
    (`extra_foresters`, auch über `AI_MAX_FORESTERS`).
  - **Harpie:** erste Werkstatt, Ausbildungshalle und erste Werft direkt nach dem ersten Tempel statt ab
    `AI_FIRST_SHOPS_POP` (`early_vehicles`), je Werkstattart eine mehr (`extra_shops`).
  - **Fuchsmagierin:** Ritualkammer als Sprosse nach dem Tempel, sobald ein Tempel oder Feuertempel fertig steht
    (`Tribe.building_unlocked`; die Sprosse blockiert die Bauordnung nicht), eine zweite ab `AI_RITUAL_SECOND_POP`
    (120) Anhängern. Opfertakt `AIController._tick_ritual` nach dem Ausbilden: nur Braves über der
    Wirtschaftsmannschaft, nie bei ernster Bedrohung, während eine Welle gesammelt wird (TRAIN) nur bei vollem
    Wohnraum (höchstens `AI_RITUAL_HOUSING_FULL_HEADROOM` freie Plätze), höchstens `AI_RITUAL_BATCH` je Tick und
    `AI_RITUAL_QUEUE_PER_CHAMBER` je Kammer in der Schlange (reine Regel `AIState.ritual_batch`). Die Belohnung wählt
    die Kammer selbst (Kills für eine lebende Golemin, sonst Mana). Zauberziele: Golem und Dämonengolem vorn.
  - **Lamia:** der Tempel direkt nach dem Feuertempel (`early_temple`), Armee-Mix je +0,1 Prediger und Feuerkrieger
    zulasten der Krieger (keiner unter `AI_SHAMAN_SHARE_MIN` 0,1).
  - Klassisch (Überleben, alte Spielstände) ändert nichts. Diagnose: `tests/diag_ai_match.gd -- shamans=…`.
- **Aggressiv** = das bisherige Verhalten; seine Werte SIND die alten Konstanten, ein Controller ohne Wahl spielt so.
- **Ökonom:** baut früh Verteidiger — eine **Hauswache** (6 + 12 % der Bevölkerung, `guard_size`), die auch im
  BUILD-Zustand ausgebildet wird —, aber **12 Hütten** vor dem Tempel, früherer Wohnungsdruck, 4 Hüttenbaustellen,
  mehr parallele Baustellen; greift erst ab 70 Anhängern mit 24er-Welle an (oder wenn die Armee die doppelte Welle
  erreicht, `AIState.next_state` `attack_min_pop`).
- **Verteidiger:** 10 Hütten, **1 Turm direkt nach dem Feuertempel**, die **Katapultwerkstatt gleich nach den
  Hütten**, nach dem Tempel die Feuerrammenwerkstatt; Türme wachsen mit dem Dorf (3 + 1 je 4 Hütten, max. 10),
  kompakteres Dorf (wenige Siedlungsanker), größerer Verteidigungsradius, mehr Feuerkrieger, Hauswache 6 + 15 %;
  greift ab 80 Anhängern an; **keine Zaubervorstöße**. (Zwei Türme + Werkstatt VOR den Hütten verhungerte die
  Wirtschaft: gemessen 32 Anhänger bei 300 s gegen 80 beim Ökonomen.)
- Der Weg in die Logik: `AIController.next_building_kind` reicht die Persönlichkeit als `counts`-Schlüssel an die
  reine Bauordnung (`target_huts`, `housing_*`, `max_hut_sites`, `early_towers`, `early_workshops`, `army_shares`);
  fehlen sie, gilt die alte Ladder. Die erste Welle kommt jetzt aus der Persönlichkeit (`first_wave_for(cramped)`) —
  `AIState.army_attack_size` war vorher toter Code, die enge Arena hatte nie eine kleinere erste Welle.

**KI-Zauber (2026-11-22):** vorher nutzte die KI praktisch nur Feuerball und Schwarm.
- **Zauberbann (2026-12-07, Phase 10m):** Die KI kennt den Bann bemannter gegnerischer Wachtürme
  (§5). `_cast_spells` sortiert Gegner im Bann schon bei der Zielsammlung aus, so dass Cluster,
  Hypnose-Quadrate und Klumpen nur aus erreichbaren Zielen entstehen; `_nearest_enemy_building`
  überspringt gebannte Gebäude; `_spell_worth` und der Trichter `_cast` lehnen jeden gebannten
  Punkt ab (Schwerpunkte, Landbrücken-/Ebene-Punkte, Golem-Beschwörungspunkt) — die Heuristik fällt
  zur nächsten Option durch. Zähler `dbg_ward_skips` (Ausgabe in `diag_ai_match`, „Bann“). Ein
  unterwegs abgebrochener Zauber wird nicht jeden Tick neu befohlen, weil das Ziel dann schon
  aussortiert ist.
  **Bann brechen (Taktik, 2026-12-07):** liegt das Ziel einer Angriffswelle
  (`_attack_target_position`) oder eines Zaubervorstoßes (`_raid_target_building`) im Bann, geht
  die KI zuerst auf den **bannenden Turm** (`_ward_tower` / `_raid_ward_tower`). Weil
  Gebäude beim Angriffsmarsch das niedrigste Selbstziel sind, gibt `_storm_warding_tower`
  ausdrückliche Befehle (`order_attack_building`): **Katapulte und Feuerrammen** nehmen den Turm
  unabhängig von der Entfernung ins Visier (das Katapult schießt mit 16 m über den Bann), die
  **nächsten Nahkämpfer** im Umkreis von `AI_WARD_STORM_RADIUS` (20 m) stürmen ihn, höchstens
  `AI_WARD_STORM_UNITS` (= 5 Sturmplätze, schon Stürmende zählen mit). Der Sturm wirft die
  Besatzung raus, der Bann fällt, die Zauber erreichen das Dorf wieder. Schamanin, Golems und
  Fernkämpfer marschieren normal mit. Zähler `dbg_ward_storms` („Sturm“ in `diag_ai_match`).
- **Ladeauswahl** `AIState.spell_charge_plan`: Alltagsvorrat (`spell_reserve` der Persönlichkeit, z. B. Feuerball 3,
  Blitz 2, Schwarm/Hypnose/Tornado/Landbrücke 1) lädt billigste-zuerst im Zeitbudget, und **ein großer Zauber als
  Sparziel lädt immer mit** (`spell_goal`: der erste aus `spell_goals` ohne Ladung, danach der erste nicht volle —
  so sammelt sie reihum je einen), sobald das Einkommen ihn in `AI_SPELL_GOAL_TIME_BUDGET` (600 s) füllen könnte.
  Ist alles voll, gilt die alte Regel über alle Zauber (kein Mana verfällt). Die alte `spells_to_charge` lud nur
  die billigsten — weil Feuerball/Schwarm ständig verbraucht werden, kamen teure Zauber nie dran.
- **Heuristik** `_cast_spells`: neu **Hypnose** (auf Predigergruppen ab 2, auf Trupps ab 3 im 4×4-Quadrat, bewertet
  mit `HypnosisSpell.units_in_square`), **Supertornado/Erdbeben/Feuerregen auf Menschenmengen** ab 8 Bodenfeinden
  (`_cast_on_crowd`), **Tornado auf Klumpen** ab 4, auf Dörfer Vulkan → Erdbeben (ab 2 Gebäuden) → Supertornado /
  Feuerregen (ab 3) → Absinken → Ebene → Tornado → Erdbeben → Blitz (`_cast_on_village`). Ein **voller**
  Feuerballvorrat wird auch auf Einzelziele verschossen. Stammesblinde Zauber (Tornado, Supertornado, Feuerregen)
  nie, wo eigene Einheiten **oder Gebäude** stehen (`_area_free_of_own`); Erdbeben schont zwar Eigenes, verformt aber
  den Boden — nicht neben eigenen Gebäuden.
- **Zaubervorstoß** (`_tick_raid`, Aggressiv/Ökonom): ist ein Belagerungszauber geladen (`AI_RAID_SPELLS`: Vulkan,
  Erdbeben, Supertornado, Feuerregen), zieht die Schamanin außerhalb der Angriffswelle mit der halben Armee
  (mind. 6) zum nächsten Feindgebäude; zurück, wenn die Zauber verbraucht sind, nach 90 Takten oder bei Bedrohung
  daheim (dann übernimmt die Verteidigung); danach 120 Takte Pause. Die Welle (ATTACK) übernimmt einen laufenden
  Vorstoß.
- Messwerkzeug: `tests/diag_ai_match.gd` (volle KI-Partie mit Zaubern, Zwischenstände je Stamm inkl. Zauber je
  Stamm, `AIController.casts`).
- **Lohnt der Zauber? (Nutzervorgabe 2026-12-05)** Jeder Zauber der Heuristik läuft über `_cast_worth`: der
  Gegnerwert im Wirkbereich (`_spell_value_at` — Einheiten nach Art, Gebäude nach Art/Ausbaustufe, Baustellen halb,
  Werte `Balance.AI_SPELL_VALUE_*`) muss `AIState.spell_worth_needed` übersteigen (seit 2026-12-11 strikt: Absinken mit 320 Mana lag daheim mit 4,0 genau auf einer Hütte) = Kosten /
  `AI_SPELL_MANA_PER_VALUE` (60), daheim ×0,75, **wenn alle Zauber voll sind** ×0,25 (Mana verfiele sonst).
  Brave 1, Soldat 2, Prediger 3,5, Schamanin 10, Hütte 4 (+1 je Stufe), Lager/Tempel/Werkstatt 6. Feuerregen braucht
  so rund 7 Soldaten statt 5 Braves, Vulkan ein halbes Dorf statt 2 Hütten, Golembeschwörung ~3 Gebäude statt einer
  Hütte. Ausgenommen sind Landbrücke und Absinken zum Wegebahnen sowie die Beschwörung zur Aufzucht im Dorf.
  Übersprungene Zauber zählt `AIController.dbg_spell_skips`.
- **Kommt die Schamanin hin? (2026-12-07)** Vor jedem Zauber prüft `AIController._shaman_reaches`, ob das Ziel
  auf ihrer Insel liegt oder vom nächsten Uferpunkt ihrer Insel (`NavGrid.nearest_cell_on_island`) in
  Zauberreichweite ist; sonst unterbleibt der Zauber (Zähler `AIController.dbg_reach_skips`). In einer Inselpartie
  stand sie vorher mit Feuerbällen auf die Nachbarinsel dauerhaft im Zustand CAST und schlug darum keine
  Landbrücken mehr (`_tick_unblock_path` wartet auf eine freie Schamanin) — die Armeen stauten sich am Ufer.

**Zielstamm (Nutzervorgabe 2026-12-05, `_update_target_tribe`):** vorher griff jede KI das feindliche Gebäude an, das
ihrem Anker am nächsten lag — bei vier Basen im Kreis fielen die beiden Nachbarn des Spielers erst über den Stamm
zwischen sich und danach gemeinsam über den Spieler her. Jetzt wählt jede KI einen Zielstamm nach
`AIState.target_tribe_score`: Abstand, verlängert um `AI_TARGET_GANGUP_PENALTY` (0,6) je ANDERER KI mit demselben
Ziel, ×0,85 fürs bisherige Ziel, ×0,75 für einen Angreifer der letzten 120 Takte. Neu bewertet alle 30 Takte, im
Angriff nur, wenn das Ziel ausscheidet. Veröffentlicht als `Tribe.ai_target_tribe` (gespeichert im KI-Zustand);
Welle (`_attack_target_position`) und Zaubervorstoß gehen dorthin, sonst wie bisher zum Nächsten.

**Erste Werkstätten (Nutzermeldung 2026-12-05 „nie Zeppeline"):** die Werft war die letzte Sprosse der Bauordnung;
gemessen baute in 20 min Seenland keine KI eine (auch nicht mit fast 1000 Anhängern). Ab `AI_FIRST_SHOPS_POP` (100)
Anhängern kommt die erste Werkstatt jeder Art (Katapult, Feuerramme, Werft) vor der Lager-Skalierung.

**Naturhain und Hirschkrieger (2026-12-29):** jede KI baut in der Farmlinie direkt hinter der Tierzucht einen Naturhain
(`AI_TARGET_NATURE_GROVES`). Weitere, höchstens `AI_MAX_NATURE_GROVES` (3), kommen nur bei Bedarf (Nutzervorgabe
2026-12-29): wenn alle Haine `AI_CAMP_BACKLOG_TICKS` lang arbeiten (Lücken zählen zurück statt auf null) und den Hirschkriegern trotzdem mehr als
`AI_GROVE_LAG` (10) je Hain zu ihrem Anteil fehlen (`AIState.groves_lag`), und erst nach fehlenden anderen Lagern
(`missing_camp_kind`). Hirschkrieger zählen zum Kriegeranteil und sollen die Hälfte davon stellen
(`AI_STAG_WARRIOR_SHARE`, `AIState.warrior_share_kinds`); ist die Schlange dort voll, bildet sie Krieger aus. Braves
schickt sie nur paarweise (`AIState.grove_braves_needed`); steht einer allein, bekommt er sofort einen Partner, ohne
überzählige Braves nach `AI_GROVE_LONE_TICKS` KI-Takten (`_tick_grove_pairs`). Fahrzeuge bemannt sie mit ihnen nicht.
Zauberwert 4 statt 2 (`AI_SPELL_VALUE_STAG_WARRIOR`).

**Baumwachstum als Holzquelle (2026-12-29):** einzelne Kreise bringen fast nichts, gestapelte multiplizieren sich.
Der Ökonom wartet deshalb auf alle drei Ladungen (`AIPersonality.tree_growth_stack`, `AI_TREE_GROWTH_STACK`), wirkt sie
auf denselben Hain im Verteidigungsradius, an dem noch kein Fälltrupp arbeitet, und schickt nach dem letzten Kreis einen Trupp
von `AI_WOOD_CREW_SIZE` Braves hin (`AIController._cast_tree_stack`). Ein gestörter Stapel verfällt nach 45 KI-Takten.
In Partien kommt er selten zum Zug, weil die Schamanin meist mit dem Heer zieht.
Gemessen (Trupp von 6 Braves, 80 s, drei Karten, je 5 Seeds) bringt eine Ladung +1 Holz, zwei +4, drei +11.
Ein **früheres Sägewerk** für den Ökonomen (ab 60 oder 100 Anhängern statt mit der Dampflinie ab 200) wurde geprüft
und verworfen: ab 60 nach 8 min 11 % mehr geschlagenes Holz, gleich viele Anhänger, 11 % weniger Heer (je 6 Stämme,
gemessen noch mit ×4 und 210 Mana). Die anderen Wesen wirken weiter einzelne Kreise.

**Ausbaulinien der KI (Nutzervorgabe 2026-12-21):** Tierzucht, Dampfmaschinenhalle mit Sägewerk und Ritualkammer
gehören alle zur KI, auch als Schlüssel der Zauber, die Engelsgolemin mit dabei. Die KI baut sie nicht auf einmal,
sondern setzt Prioritäten nach dem Wesen; im Endspiel stehen alle drei. Drei Linien (`AIPersonality.tech_order`):
**Dampf** (Sägewerk + Dampfmaschinenhalle), **Farm** (Tierzucht), **Ritual** (Opfern, Engelsgolemin).
- Reihenfolge je Wesen: Aggressiv Dampf → Ritual → Farm, Ökonom Farm → Ritual → Dampf, Verteidiger Dampf → Farm →
  Ritual. Die Linien starten nach ihrem Platz bei `AI_TECH_BRANCH_POPS` (100 / 150 / 200 Anhänger,
  `branch_active`). Die führende Linie baut ab `AI_TECH_LEAD_EXTRA_POP` (260) je Gebäude eines mehr (Ritual: eine
  zweite Kammer, `ritual_target`).
- Leiter: `AIPersonality.tech_rungs` liefert die Sprossen, `AIState.tech_rung` nimmt die erste offene (nicht
  freigeschaltete Gebäude überspringt sie, die Dampfhalle erst mit `STEAM_FACTORY_BOARD_COST` Brettern auf Lager).
  Solange eine Dampfhallen-Sprosse offen ist, sägt das Sägewerk über `AI_SAWMILL_BOARD_RESERVE` hinaus
  (`AIState.steam_factory_waits_for_boards`): die Halle kostet 13 Bretter, die Reserve ist 8 — sonst baute die KI
  nie eine Halle (gemessen 2026-12-21: 969 Anhänger, Sägewerk mit 8 Brettern, keine Dampfhalle).
  Ebenso baut die KI keine Druck-Hütte mehr, sobald ihr Wohnraum den Hardcap `TRIBE_MAX_UNITS` deckt
  (`next_building_kind`): vorher setzte ein Stamm nahe 1000 Hütte um Hütte und erreichte die Linien nie.
  Ohne die Angabe gelten die alten festen Sprossen ab `AI_FIRST_SHOPS_POP`.
- **Kein Bauplatz (Fehlerbehebung 2026-12-29):** findet die KI für eine Gebäudeart `AI_NO_PLOT_TRIES` (4) Suchen in Folge
  keinen Platz (ein Lager an Hütte oder Werkstatt: schon nach einer), überspringt die Leiter sie für
  `AI_NO_PLOT_HOLD_TICKS` (40) KI-Takte (`AIController._hold_kind`). Vorher fragte sie endlos dieselbe Sprosse ab: auf
  einer vollen Insel wartete der Stamm auf den Platz für die Werft und baute kein Sägewerk und keinen Naturhain mehr.
  Weitere Werkstätten und Werften (ab der zweiten) baut sie in dieser Zeit nicht (`plot_short`, `AIState._may_add_shop`).
- **Bauplatzsuche (Fehlerbehebung 2026-12-29):** auf dem Plateau scheiterten Suchen trotz Hunderter freier Plätze, weil das
  Zellbudget (`AI_MAX_PLOT_SCAN_CELLS`) im eigenen Dorf leer lief. Seitdem macht eine Suche an der Zelle weiter, an der die
  letzte aufhörte (`_ring_start`, vorher am Ringanfang), und merkt sich das je Grundfläche (`ring_memory_key`; was für eine
  kleinere nicht reicht, überspringt auch die größere, `_search_start`). Zellen in Gebäuden oder Wasser sortiert eine
  Schnellprüfung aus, acht davon kosten eine Zelle Budget (`_plot_surely_blocked`). Startpunkte näher als
  `PLOT_ANCHOR_MIN_DISTANCE` (12 Zellen) an einem anderen entfallen. Gemessen (Plateau, 400 s, zwei Partien zugleich): im
  Schnitt 9,8 ms je Suche statt 14,0.
- Ritualkammer: die eine Schlüsselkammer baut weiter jede KI nach dem Tempel (§6 „Zaubersperren“). **Opfern**
  beginnt, wenn die Ritual-Linie läuft (die Fuchsmagierin immer). Lebt eine Engelsgolemin der KI, füttert sie die
  Kammer auch beim Sammeln einer Welle ohne vollen Wohnraum (`AIState.ritual_batch`, `feed_angel`).
- Engelsgolemin: Zauberziel aller Wesen (Aggressiv nach dem Dämonengolem, Ökonom nach dem Golem, Verteidiger nach
  dem Erdbeben), aber nur, solange die KI opfert und weniger als `AI_ANGEL_MAX` (1) lebt (`goals_for`,
  `AIGolems.may_summon_angel`). Beschwören: im Feld vor Dämon, Golem, Genesis, zu Hause nach der Genesisgolemin.
- Schamaninnen schieben schwach (`favor_branch`, eine Linie einen Platz vor): Werwölfin und Feenkönigin Farm,
  Harpie und Drachenmaid Dampf, Fuchsmagierin Ritual (dazu wie bisher ihre zwei Kammern); die Lamia nichts. Die
  Gaben der Schamaninnen werden noch überarbeitet.
- Diagnose: `tests/diag_ai_match.gd` zeigt je KI „Linien … | Dampfhalle, Panzer | Tierzucht | Engelsgolemin“.
  Prüfung: `tests/test_ai_tech.gd`.

**Nebel des Krieges (Nutzervorgabe 2026-12-20, `AIController.fog`):** die KI schummelt bei der Sicht nicht. Ihre
Ziel-, Angriffs-, Zauber- und Golementscheidungen sehen feindliche Einheiten nur in der Sicht ihres Stammes
(`_sees`) und feindliche Gebäude nur, wenn sie sie einmal gesehen hat (`_knows`, Gedächtnis von `FogOfWar`, §3).
Betroffen: Bedrohung im Dorf (`_detect_threat`), Wellen- und Vorstoßziel (`_nearest_target_of`,
`_raid_target_raw`), Zielstamm (`_tribe_target_distances`), Arenagröße und Gegneranker (`_arena_span`, aus dem
Gedächtnis), Zauberziele und Zauberwert (`_cast_spells`, `_spell_value_at`, `_nearest_enemy_building`,
`_enemy_buildings_near`) und das Sitzen der Goleminnen (`AIGolems.foes_in_sit_reach`). Reihenfolge der Ziele:
bekannte angreifbare Gebäude und Geister zerstörter, dann sichtbare Einheiten, zuletzt der gemerkte
Reinkarnationsplatz — dorthin marschiert die Welle, wenn sie nichts anderes kennt, und sieht unterwegs mehr. Ohne
Nebel (Überleben, Tests mit `fog == null`) gilt alles wie vorher. Nicht gefiltert: der Zauberbann gegnerischer
Wachtürme (`_warded`, eine Spielregel, kein Ziel) und die eigene Zielsuche der Einheiten (ihre Aggro-Radien liegen
innerhalb ihrer Sicht). `tests/diag_ai_match.gd` läuft seitdem mit Nebel (`fog=0` schaltet ihn ab) und druckt die
gemerkten Gebäude je Stamm und die Sichtkosten.

**Siegbedingungen (Phase 10d):**

- Der **Reinkarnationsplatz ist unverwundbar** — kein Schaden von Einheiten, Zaubern,
  Katapulten, Lava oder Terrainverformung, und er ist nicht abreißbar.
- Er ist außerdem **kein gültiges Angriffsziel** (Phase 10g, `Building.is_attackable()`):
  weder Einheiten noch Katapulte/Feuerrammen (auch nicht über deren automatische
  Zielsuche), noch die Feuerkrieger auf dem Luftschiffdeck nehmen ihn an (deren
  **automatische** Gebäudesuche hat den Filter erst seit 2026-09-02), und die KI
  wählt ihn weder für Zauber noch als Ziel ihrer Angriffswelle. Das gilt **auch für den
  Spieler** — ein Rechtsklick darauf bleibt ein Bewegungsbefehl. Ihn zu beschießen war
  nie ein Weg zum Sieg; der Stamm fällt über seine **Anhänger** (siehe unten).
- **Sturm auf Gebäude, Festhängen (Bugfix 2026-11-23, `tests/diag_building_stuck_village.gd`):**
  Nahkämpfer gehen am begehbaren Zugang hinein (`Building.raid_entry_point()` = `delivery_point()`),
  nicht an der rohen Türzelle — eine Tür im Wasser/am Hang lag nie in `RAID_ENTER_RANGE`. Ein
  Verteidiger, an den man von der Tür aus nicht herankommt (`_reachable_from_door`: eigene Zelle
  oder ein Nachbar begehbar und auf der Insel des Zugangs), zählt nicht als Torwache. Ein Nahkämpfer
  gibt ein kleines Ziel ohne begehbaren Nachbarn auf seiner Insel auf (`Unit._melee_reachable`;
  find_path schnappte zum Ufer, der „Pfad“ gelang und er stand dort ewig), ebenso ein Gebäude, zu
  dem kein Pfad führt (Sturm und Feuerkrieger-Beschuss), und die Gebäudesuche überspringt für
  Nahkämpfer Gebäude auf anderen Inseln.
- Er **zerstört sich selbst**, sobald der Stamm außer der Schamanin **keinen Anhänger**
  mehr hat. Danach ist kein Respawn mehr möglich.
- Ein Stamm ist **besiegt, wenn er keine lebende Einheit mehr hat** — Gebäude retten ihn
  nicht (eine Hütte produziert nur mit Besatzung, und Besatzung sind selbst Einheiten).
- Beim Ausscheiden werden **alle** restlichen Gebäude und Fahrzeuge zerstört und Mana wie
  Zauberladungen geleert. Ein ausgeschiedener Stamm nimmt **keine Befehle** mehr an (UI
  **und** KI), produziert nichts und zaubert nicht. Das ist **irreversibel**; der Stamm
  bleibt nur als Datenobjekt für Siegauswertung und Statistik erhalten.

**Spielmodus „Überleben“ (2026-11-15):** Hauptmenü „Szenarios“ (seit 2026-12-12) → „Survivalszenarien“ → „Überleben (20 Wellen)“
(`MatchConfig.survival()`, Direktstart `-- survival`) — Testgelände für Zauber und Golem auf der Standardinsel. Der Spieler
hat eine kleine Basis auf der Kartenmitte (Reinkarnationsplatz, Schamanin, 3 voll bemannte
Hütten, 12 Braves, **alle Zauber voll geladen — und mit jeder neuen Welle wieder**,
`Balance.SURVIVAL_REFILL_SPELLS_EACH_WAVE`; das normale Einkommen der kleinen Basis brächte
sonst kaum einen Zauber nach). Stamm 1 hat **weder Gebäude noch Schamanin noch KI**.
`SurvivalMode` (`scripts/core/survival_mode.gd`) schickt **20 Wellen** aus Kriegern,
Feuerkriegern (30 %) und Predigern (10 %): die erste nach 30 s, jede weitere **45 s nach dem
Erscheinen der vorigen** (nicht nach ihrem Tod), jede größer als die davor
(`8 + 2k + 14k²/100`: Welle 1 = 8, Welle 10 = 37, Welle 20 = 96; zusammen 877, also unter dem
Einheiten-Hardcap). Größe, Mischung und Richtungen folgen **ohne RNG** aus der Wellennummer
(`wave_size`, `wave_composition`, `wave_spawn_slots`). Gespawnt wird an 8 Punkten am Ufer
(`find_spawn_cells`), je Welle aus 2, ab Welle 8 aus 3 Richtungen, die sich jede Welle
weiterdrehen; die Welle läuft im Angriffsmove auf die Basis, untätige Wellengegner bekommen
alle 6 s ein neues Ziel. **Sieg/Niederlage:** der Wellenstamm hat zwischen den Wellen keine
Einheit und würde nach der normalen Regel sofort ausscheiden — deshalb nimmt ihn
`GameState.set_defeat_exempt()` von der Siegprüfung aus, **bis die letzte Welle erschienen
ist**; danach gilt die normale Regel (letzter Wellengegner tot → Sieg). Die Niederlage ist
unverändert. Anzeige: `SurvivalHud` oben in der Mitte („Welle 3/20“, Countdown). Alle Werte:
`Balance.SURVIVAL_*`.
**Endlos-Überleben (Nutzervorgabe 2026-11-16):** zweiter Eintrag der Seite „Survivalszenarien“
(`MatchConfig.survival_endless()`, `endless = true`, Direktstart `-- survival_endless`). Dieselbe
Basis und dieselben Wellen, aber nach Welle 20 geht es weiter — die Größenformel läuft weiter
(Welle 30 = 183, Welle 40 = 298), jede Welle größer als die davor (`SurvivalMode.endless`:
`all_waves_spawned()` immer falsch). Der Schutz des Wellenstamms fällt nie, es gibt also
keinen Sieg — das Spiel endet mit der Niederlage. Anzeige „Welle 23“ ohne Gesamtzahl. Der
Einheiten-Hardcap des Wellenstamms (1000) kürzt späte Wellen, wenn der Spieler nicht genug
tötet.
**Überleben auf großer Karte (Nutzervorgabe 2026-11-19):** dritter Eintrag (`MatchConfig.survival_large()`,
Direktstart `-- survival_large`): dieselbe Basis und 20 Wellen auf der Insel mit doppelter Kantenlänge
(`MapGenerator.ISLAND_LARGE`, 288, nicht in der Skirmish-Liste), der Zuwachs je Welle verdoppelt
(`SurvivalMode.growth_mult`, `SURVIVAL_LARGE_GROWTH_MULT`; Welle 1 bleibt 8, Welle 10: 66, Welle 20: 184), die Pause
verdoppelt (90 s, `SURVIVAL_LARGE_INTERVAL_MULT`). Zusammen sind es mehr Einheiten als der Hardcap (1000) — späte
Wellen werden gekürzt, wenn der Spieler nicht genug tötet.
**Golem-Überleben (Nutzervorgabe 2026-11-19):** vierter Eintrag (`MatchConfig.survival_golems()`, `-- survival_golems`,
`Main._setup_golem_survival`): der Spieler hat nur **zwei normale Golems**, schon auf **31,3 m** gewachsen
(`GOLEM_SURVIVAL_HEIGHT`, über Kills wie im Spiel, ohne Strecken, und das Modell gleich in voller Größe —
`Golem.snap_shown_size`; vorher wuchs die Figur über ~20 s auf ihre Größe; die Startmission hatte bis
2026-12-10 ebenfalls zwei Golems, seitdem keine), 10 Zellen links und rechts der Mitte; keine Basis, keine Schamanin. **Endlose Wellen von allen
Seiten in kleinen Trupps** (`all_fronts`: jede Welle aus allen 8 Spawnpunkten), erste Welle 50 Einheiten nach 20 s,
dann **+14 je Welle alle 45 s** (`linear_first`/`linear_step`, `GOLEM_SURVIVAL_*`). **Verloren erst, wenn beide Golems
tot sind:** die Golems sind `SurvivalMode.guardians` — solange einer lebt, ist der Spielerstamm von der Siegprüfung
ausgenommen (Golems sind keine Anhänger), mit dem letzten fällt der Schutz. Untätige Wellengegner jagen ohne Anhänger
und Gebäude die Golems (`_hunt_target`).


## 11. Spielstand & Partiestatistik (2026-11-23)

- **Speichern/Laden:** **F5** = Schnellspeichern, **F8** = Schnellladen (feste Tasten, nicht
  umbelegbar), dieselben zwei Knöpfe im Pausemenü; im Hauptmenü „Spielstand laden" listet
  alle Spielstände (neueste zuerst). Speicherbar sind **Skirmish, alle Überleben-Szenarien
  und die Startmission** — nicht die Sandkästen (Debugschlacht, Stresstest) und keine
  entschiedene Partie. Laden baut die Szene neu auf (`GameState.pending_load` →
  `Main._ready` → `Main._setup_from_save`).
- **Dateien:** `user://saves/<slot>.sav`, Zstandard-komprimiert, zwei `store_var`-Werte:
  **Kopf** (Format-ID, `SaveGame.FORMAT_VERSION`, Titel, Datum, Modus, Karte, Spielzeit,
  Stammzahl — einzeln lesbar für eine Slotliste) und **Rumpf** (`GameSnapshot`,
  `DATA_VERSION`). Heute gibt es genau einen Slot (`quicksave`); Schema, `list_slots()`,
  `describe()` und die Ladeseite können schon mehrere benannte Slots. Neuere Versionen werden
  abgelehnt, Objekte nie dekodiert.
- **Was gespeichert wird** (`scripts/core/game_snapshot.gd`): Terrainhöhen (alle
  Verformungen), Bäume, Holzstapel (auch Regalbestand), Gebäude (Typ, Stamm, Zelle,
  Ausrichtung, LP, Bau-/Abriss-/Reparatur-/Ausbaufortschritt, Sammelpunkt, Pause, Hütten-
  stufe und -timer, Besatzung von Hütten/Türmen, Arbeiter von Werkstatt/Försterei,
  Ausbildungsschlange + Auszubildender mit Restzeit, Reinkarnationstimer), Einheiten aller Art
  (Position, Blickrichtung, LP, Laufweg, Fahrzeugsitz, Bauauftrag, getragenes Holz, Hypnose,
  Golem-Größe/Stufe/Kills/Einstellungen/Sitzen, Genesis-Stufe/Erfahrung/Holz,
  Fahrzeugschäden), Stämme (Mana, Schuld, Zauberladungen/-schalter, Wachstum, Fahrzeug-
  limits, Statistik, ausgeschieden), KI-Zustand + Persönlichkeit, MatchConfig, Spielzeit,
  Sieg-/Schutzstatus, Überleben-Wellenstand, Kamera; mit Nebel des Krieges (seit 2026-12-20, §3) je Stamm
  das Erkundet-Bild, das Gebäudegedächtnis samt Geistern und die Fälligkeit der nächsten Auffrischung (die
  Sicht wird beim Laden neu gestempelt, ohne das Erkundet-Bild zu verändern; der Fingerabdruck enthält eine
  Nebel-Zeile je Stamm).
- **Was bewusst NICHT** (vereinfacht): alles Fliegende/Brennende — Projektile, Zauber-
  wirkungen in der Luft (Tornado, Schwarm, Feuerregen, Lavaströme), Brand, Panik, Würfe/
  Rollen, Leichen, zeitlich begrenzte Buffs, laufende Kämpfe/Zielbindungen (Einheiten suchen
  sich ihre Kämpfe neu), KI-Logistiktrupps (die KI plant sie neu), Auswahl.
- **Prüfung:** `tests/test_save_game.gd` (Rundlauf über Datei, Fingerabdruck
  `GameSnapshot.fingerprint`) und der echte Ablauf über den Szenenwechsel:
  `& $GODOT --path D:\game\Populous-TheEnd --headless -- skirmish=3 save-roundtrip=240 roundtrip-run=120`
  (Exit 0 = identisch; geht auch mit `survival`, `survival_golems`, `survival_large` oder
  `res://scenes/main.tscn` für die Startmission).
- **Statistik am Endbildschirm** (`TribeStats`, Zähler auf `Tribe`): je Stamm Anhänger am
  Ende, Höchststand, Gefallene, **Kills durch Golems** (alle drei Arten) und **Kills sonst**,
  dazu die Spielzeit. Wer getötet hat, merkt sich jede Einheit beim Schaden
  (`Unit.note_harm`: Stamm + Golem ja/nein); Tod ohne neuen Treffer (Lava, Brand, Sturz,
  Ertrinken) zählt für den letzten Verursacher; eigene Tote, Fahrzeuge und zerfallende Golems
  sind kein Kill. Standbild: `& $GODOT --path D:\game\Populous-TheEnd res://scenes/main.tscn -- endscreen-shot=<png>`
  (ohne `--headless`).

- **Fehlerbehebung 2026-12-21 (Rundlauf wich sporadisch ab):** eine Einheit auf einem offenen Bauplatz (wird noch
  eingeebnet, `NavGrid.set_plot_open`, begehbar) sprang beim Laden auf die Mitte ihrer Zelle. Die Regel „wer auf
  einem Grundriss gespeichert wurde, tritt herunter“ (`GameSnapshot._restore_unit_bindings`) fragte nur
  `is_cell_blocked_by_building`; die Suche nach der nächsten begehbaren Zelle fand dann dieselbe Zelle. Jetzt nur bei
  einer nicht begehbaren Zelle. Test `test_unit_on_an_open_plot_keeps_its_place` (auch der Gegenfall auf dem Dach).
- **Ergänzung 2026-12-10:** Zum Spielstand gehören der verbrannte Boden (`terrain.scorch`, auch im Fingerabdruck),
  `Tribe.totem_sacrifices` und auf der Vulkanwelt die Uhren von `TotemWorld` (`totem_world`: Restzeiten, Unruhe,
  Zähler, Zeitgeber der Mitte, Zufallszustand). Laufende Ausbrüche sind wie alle Zaubereffekte nicht gespeichert.
  Rundlauf geprüft mit `-- skirmish=3 map=vulkanwelt save-roundtrip=270 roundtrip-run=60`.
