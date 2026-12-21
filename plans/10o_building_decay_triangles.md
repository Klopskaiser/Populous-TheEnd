# 10o — Bau- und Abrissstufen in Dreiecken (Vorschlag A umgesetzt 2026-12-21)

Nutzervorgabe 2026-12-21: Die Hülle eines Gebäudes soll in den Bau- und Zerstörungsstufen in
**Dreiecken** statt in Quadraten aufbrechen, wie die Teile eines explodierenden Fahrzeugs.

## Ist-Stand

- **Schnitt der Hülle (GPU):** `shaders/building_decay.gdshaderinc` teilt den Modellraum in
  **Würfel** mit `decay_tile` = 0,6 m Kante. Jeder Würfel bekommt aus einem Hash seiner Zelle eine
  feste Wertung 0..1 (hohe Würfel etwas niedriger, das Dach geht zuerst). Fragmente in Würfeln
  unter dem Schwellwert `decay` werden verworfen (`discard`). An der Wand erscheinen die Schnitte
  deshalb als Quadrate.
- **Fliegende Splitter (CPU):** `BuildingSkeleton` rechnet dieselbe Wertung nach (`tile_cell`,
  `tile_score`, „keep both in step“). `_tiles()` tastet die Modelldreiecke ab und merkt sich je
  Zelle eine Ebene. `_add_tile_shard` baut daraus ein **Quadrat** (zwei Dreiecke) mit der Textur
  der Wand (`_uv_at`), das `BuildingShards` fliegen lässt (`LIE_TILE`).
- **Fahrzeugexplosion zum Vergleich:** `VehicleWreck._chunks` gruppiert die **echten
  Modelldreiecke** nach Zellen über ihren Schwerpunkt. Bei groben Modellen sind die Teile deshalb
  einzelne Dreiecke mit ihren echten Kanten.

## Vorschlag A — Dreiecksraster auf der Oberfläche (empfohlen)

Gleiche Architektur wie heute: Nur die Zellform ändert sich, in Shader und CPU gleich.

1. **Projektion je Fläche:** Aus der Flächennormale (im Fragment `NORMAL` im Modellraum, als
   `varying` aus dem Vertex) die Hauptachse wählen, wie bei Triplanar-Texturen. Wände (Normale
   ±X oder ±Z) bekommen ein senkrechtes Raster, Dächer und Böden (±Y) ein waagerechtes. Der
   Punkt wird in 2D-Koordinaten (a, b) dieser Ebene umgerechnet, dazu die Tiefe d entlang der
   Achse als dritte Zellkoordinate, grob gerastert (`floor(d / tile)`), damit Vorder- und
   Rückseite einer Wand dieselben Löcher bekommen.
2. **Dreiecksraster:** Gleichseitiges Raster mit schiefen Achsen: `s = a - b / √3`,
   `t = 2b / √3`; Zelle `(floor(s), floor(t))`; Ober- oder Unterdreieck aus
   `fract(s) + fract(t) > 1`. Die Zell-ID ist `(i, j, oben/unten, Achse, Tiefe)`. Die Wertung
   kommt wie heute aus Hash und Höhe. Variante: ein Quadratraster, dessen Diagonale je Zelle
   per Hash wechselt. Das ergibt rechtwinklige Dreiecke in beiden Richtungen und wirkt
   splittriger. Welches Raster schöner aussieht, entscheidet die Optik-Diagnose.
3. **Kantenlänge:** Ein Dreieck hat die halbe Fläche eines Quadrats gleicher Kante. Damit die
   Stufen so viel Hülle wegnehmen wie heute, soll die Kante bei etwa 0,7–0,8 m liegen.
   `DECAY_BY_STAGE` bleibt, wird aber am Werkstattmodell nachgemessen (bisher: Stufe 1 etwa ein
   Viertel des Dachs).
4. **CPU nachziehen:** `tile_cell` und `tile_score` rechnen dasselbe Raster. `_sample_surface`
   bekommt Achse und Tiefe aus der Dreiecksnormale. `_add_tile_shard` baut statt des Quadrats
   das **Dreieck der Zelle** (drei Ecken in der Ebene, UV über `_uv_at`), etwas kleiner
   (`SHARD_TILE_SCALE`) und mit `LIE_TILE` wie heute.
5. **Konsistenz absichern:** Ein Test vergleicht für Stichpunkte die CPU-Zell-ID mit einer
   GDScript-Kopie der Shaderformel (die Shaderformel wird dafür in einem Kommentar zeilengleich
   gehalten). Die Optik prüft `tests/diag_construction_look.gd` (Bau- und Abrissstufen, ohne
   `--headless`).

**Vorteile:** keine Geometrieänderung, keine Mehrkosten im Rendering, und der Bau nutzt
automatisch dieselben Dreiecke, weil Bau- und Abrissstufen denselben Schnitt teilen.
**Risiko:** An Gebäudekanten, wo zwei Projektionen aufeinandertreffen, passen die Dreiecke nicht
nahtlos aneinander, und an schrägen Dächern sind sie leicht verzerrt. Das ist im Spielabstand
vermutlich unauffällig, muss aber im Bild geprüft werden.

## Vorschlag B — echte Modelldreiecke wie beim Fahrzeug

1. Beim ersten Bedarf je Gebäudeart eine **unterteilte Kopie** der Hülle bauen: jedes Dreieck so
   lange halbieren, bis keine Kante länger als etwa 0,6 m ist (UV, Normalen und Farben
   mitteilen). Gecacht je Art wie `_tile_cache`.
2. Jedes Dreieck bekommt seine Wertung (Hash seines Schwerpunkts plus Höhe) als
   Vertexattribut (`CUSTOM0`, flach). Der Shader verwirft nach diesem Wert statt nach der
   Position.
3. Die unterteilte Kopie wird nur getauscht, solange `decay != 0` ist. Ein ganzes Gebäude
   behält das schlanke Originalmodell, so wie heute schon die Materialien getauscht werden
   (`_set_view`).
4. Die Splitter sind die **echten Dreiecke**, auf Wunsch zu zweit oder dritt gruppiert. Das
   ist derselbe Weg wie `VehicleWreck._chunks` und kann ihn teilweise wiederverwenden.

**Vorteile:** Die Kanten folgen dem Modell, es gibt keine Projektionsnähte, Löcher und Splitter
passen exakt zusammen, und es sieht aus wie die Fahrzeugexplosion.
**Nachteile:** Die Unterteilung ist mehr Arbeit. Beschädigte Gebäude haben mehrere tausend
Dreiecke statt einiger hundert. Die Rautenform der Modelldreiecke bestimmt das Bild, die
Dreiecke sind also unterschiedlich groß.

## Empfehlung

Mit **A** beginnen: Das ist eine kleine, abgeschlossene Änderung an zwei Stellen, Shader und
`BuildingSkeleton`, und ändert nichts an Leistung und Ablauf. Erst wenn die Nähte an den Kanten
im Bild stören, auf **B** wechseln. Der Steinkreis der Ritualkammer bleibt in beiden Fällen
unberührt, weil er Steine statt Hülle verliert.

## Aufwand (Schätzung)

- A: Shader und CPU-Raster, Splitter als Dreieck, Test zur Übereinstimmung, Schwellwerte
  nachmessen, Optik-Diagnose: etwa ein halber Tag.
- B: zusätzlich Unterteilung, Vertexattribut, Mesh-Tausch und Leistungsmessung mit vielen
  beschädigten Gebäuden: etwa ein bis zwei Tage.

## Umsetzung (2026-12-21)

Vorschlag A ist umgesetzt, mit **unterschiedlich großen Dreiecken** (Nutzervorgabe: das größte
Stück höchstens viermal so groß wie das kleinste):

- Raster mit 1 m Kante (`TILE`, vorher 0,6-m-Würfel). Gitterpunkte je Achse um bis zu 0,06
  Kanten verschoben (`TILE_JITTER`), etwa 45 % der Dreiecke von einer Ecke zur Mitte der
  Gegenseite halbiert (`TILE_HALVED`). Rechnerische Grenze: Die Verschiebung ändert eine
  Dreiecksfläche um höchstens ein Drittel, also ganzes Dreieck zu halbem höchstens 4:1.
  Gemessen über eine große Wand etwa 3:1.
- Tiefenschicht 1,5 Kanten (`TILE_LAYER`), am Mittelpunkt des Rasterdreiecks genommen, damit
  eine Schichtgrenze nie durch ein Dreieck schneidet.
- Shader: Normale der Fläche aus `dFdx`/`dFdy`, Suche unter 18 Nachbardreiecken. CPU:
  `BuildingSkeleton.tile_at()` mit derselben Rechnung, `tile_corners()` legt das Stück in die
  Ebene des Modelldreiecks, der Splitter ist ein Dreieck.
- `DECAY_BY_STAGE` unverändert; am Werkstattmodell mit `tests/diag_building_decay.gd`
  nachgesehen (Stufe 2 etwa das halbe Dach).
- Tests: `test_tile_score_prefers_high_tiles` (neu auf `tile_at`),
  `test_shell_pieces_are_triangles_of_mixed_size` (Punkt liegt im Stück, Stück eindeutig,
  Flächen höchstens 4:1, Halbierte vorhanden).
