# Kampagne: Roadmap

Stand 2026-12-20. Einstieg in den Ordner `docs/kampagne`. Konzept und Fahrplan. Gebaut ist
seit 2026-12-20 das kleinste Missionssystem mit Mission I.1 „Gejagt“ auf der Dornwildnis
(Spielstart: Hauptmenü, Kampagne; oder `-- mission=wolf_1`).

| Datei | Inhalt |
|---|---|
| `01_welt_und_rahmen.md` | die Geschichte, Schamaninnen und Göttinnen, Reisen zwischen den Welten, Aufbau in sechs Kampagnen, Techtree, Regeln für Missionen, Grenzen der Engine, Bausteine B01–B32, offene Annahmen |
| `02_missionen.md` | alle 31 Missionen im Umriss |
| `03_welten.md` | die 23 Welten: 16 neue, 7 vorhandene Karten, Wiederverwendung |
| `04_kampagne_1_woelfin.md` | Kampagne I in sechs Missionen (Vorgaben 2026-12-20), I.1 wie gebaut, Steckbrief Dornwildnis, Sprachausgabe |
| `05_deko_und_vegetation.md` | Deko, Vegetation und Props der Welten: Grundsätze, drei Schichten, was gebaut ist (Lagerfeuer, Sitzstamm, Farne), Katalog je Welt, Reihenfolge |
| `06_mission_1_2_funkenflug.md` | Mission I.2 nach der Fassung des Nutzers vom 2026-12-22, gebaut am selben Tag, vom Nutzer vorerst abgenommen 2026-12-26 (funktioniert; vor allem die Texte ändern sich noch) |
| `07_mission_1_3_dorf.md` | Mission I.3 nach der Fassung des Nutzers vom 2026-12-23, gebaut am selben Tag, vom Nutzer vorerst abgenommen 2026-12-26 (funktioniert; vor allem die Texte ändern sich noch) |
| `08_mission_1_4_hintertuer.md` | Mission I.4 nach der Fassung des Nutzers vom 2026-12-23, gebaut, vom Nutzer vorerst abgenommen 2026-12-26 (funktioniert; vor allem die Texte ändern sich noch) |
| `09_mission_1_5_drei_steine.md` | Mission I.5 als Konzept nach der Fassung des Nutzers vom 2026-12-24 (Arbeitstitel „Der Dornenring“); gebaut sind Schritt 1 (magische Dornen), Schritt 2 (Entscheidungsfenster), Schritt 3 (Welt) und Schritt 4 (spielbarer Kern, vom Nutzer angespielt; Stärke passt, Schritt 5 damit erledigt) und Schritt 6 (Szenen, Menütext, Planet); seit 2026-12-24 im Kampagnenmenü startbar, vom Nutzer vorerst abgenommen 2026-12-26 (funktioniert; vor allem die Texte ändern sich noch) |
| `10_mission_1_6_weiter_sprung.md` | Mission I.6 als Konzept mit Fahrplan nach der Fassung des Nutzers vom 2026-12-24; gebaut sind Schritt 1 (Welt Kahle Höhe), Schritt 2 (Bausteine), Schritt 3 (erste Hälfte) und Schritt 4 (Fährte, Totem, Sprung): von Anfang bis Ende spielbar, vom Nutzer abgenommen und im Menü seit 2026-12-25 |
| `11_mission_2_1_stimme_im_wasser.md` | Mission II.1 der Lamia als erster Entwurf (2026-12-25), nichts gebaut, offene Fragen am Ende der Datei |
| `anhang_technik_inventar.md` | was der Code für ein Missionssystem schon hergibt und was fehlt (am Code gelesen, 2026-12-19) |
| `anhang_faktenblatt.md` | Karten, Goleminnen, Totem, Wellen, Fahrzeuge in Kurzform |
| `alt_entwurf_1\` | erste Fassung mit anderer Geschichte; gilt nicht mehr, taugt als Ideenvorrat. Dazu `09_steine_aufforsten.md`, der abgelöste Entwurf für I.5 |

## Vorgabe 2026-12-22: sechs Missionen je Schamanin

Jede Kampagne hat immer **sechs** Missionen, zusammen 36. Die Dokumente hier planen für die Kampagnen II bis VI
noch je fünf; dort fehlt also je eine Mission, die noch entworfen werden muss. Das Kampagnenmenü (Sonnensystem,
`docs/game_spec.md` „Kampagnenmenü: das Sonnensystem“) ist für die Werwölfin gebaut, die Missionen schalten sich
nacheinander frei. Alle Kampagnen liegen im selben Sonnensystem mit 30 Bahnen: die Wölfin beginnt ganz außen (Bahnen 30
bis 25), jede folgende Kampagne liegt weiter innen. Welten, die mehrfach vorkommen, behalten ihre Bahn.

## Vorgabe 2026-12-24: Entscheidungen

Ab und zu stellt eine Mission den Spieler vor eine Wahl. Das Spiel pausiert und bietet zu einer Frage höchstens drei
Antworten. Die erste steht in I.5 (der Hauptmann: töten oder nicht) und hat noch keine Folgen; spätere sollen im Spiel wirken.
Der Baustein dafür ist in `09_mission_1_5_drei_steine.md` beschrieben.

## Was entsteht

Sechs Kampagnen, eine je Schamanin, je fünf Missionen (die Wölfin sechs), eine durchgehende Geschichte mit
wechselnder Sicht: Werwölfin, Lamia, Echse, Feenkönigin, Harpie, Fuchsmagierin. Die Schamaninnen
sind Feindinnen und finden erst zusammen, als die erste Göttin erscheint. Am Ende binden sie die
vier Göttinnen als Goleminnen; damit erklärt die Kampagne, woher die Goleminnen des Skirmish
kommen.

Von 31 Missionen kommen 13 ohne Basisbau aus, 8 drehen sich um Totemdienst, 6 um eine Göttin,
die man nicht bekämpfen darf. Nur III.5 ist eine Schlacht um eine Stellung, mit einem
Schonziel; I.4 ist seit 2026-12-23 ein Diebstahl mit Abwehrschlacht.

## Was dafür gebaut werden muss

Drei Stränge laufen nebeneinander.

**1. Das Missionssystem.** Ein eigener Spielmodus mit Missionsdatei, Zielen, Anzeige, Sperren
und Fortschritt. Die Engine bringt viel mit (Wellen, Wächter-Muster, Totem-Logik, herrenlose
Stämme, Weltbruch, handgesetzte Aufstellungen); es fehlen Ziele und Auslöser, die Zielanzeige,
Briefing und Dialog, die Sperren für Zauber, Gebäude und Fahrzeuge und der Kampagnenfortschritt.
Einzelheiten und Vorschlag zur Architektur stehen im Technik-Inventar.

**2. Die Welten.** Sechzehn neue Welten (gebaut: Dornwildnis, Spanwelt, Nebeltal, Furtwacht), je ein Generator mit eigenem Aussehen. Das ist der größte
Posten an Handarbeit und lässt sich gut vom Missionssystem getrennt erledigen. Vier der neuen
Welten eignen sich auch für den Skirmish, zwei weitere bedingt.

**3. Die Figuren.** Gaben der Drachenmaid und der Feenkönigin (beide sind wählbar, aber ohne
Gaben), Göttinnen als herrenlose Goleminnen mit Missionsregeln, die
fünfte Golemin für das Dunkle.

Bündnisse zwischen Stämmen und mehrere zaubernde Schamaninnen in einem Stamm braucht keine der
30 Missionen. Verbündete treten als Figuren im eigenen Stamm oder als abrufbare Hilfe auf. Das
war die wichtigste Folge deiner Geschichte für den Aufwand: Die teuersten Umbauten entfallen.

## Reihenfolge

Die Kampagnen werden in der Reihenfolge gebaut, in der man sie spielt. Jede Stufe endet mit
etwas Spielbarem.

| Stufe | Ergebnis | Neue Technik | Neue Welten |
|---|---|---|---|
| 1 | **I.1 läuft** (erledigt 2026-12-20). Missionsmodus, Katalog, Regie mit Zielen, Zielanzeige, Textzeilen mit Sprachausgabe (Platzhalter), Zwischensequenzen, Sperren für Gebäude und Zauber, Sieg und Niederlage. Noch offen aus dieser Stufe: Spielstand in der Mission. | B01, B05, B23, B24, B32, erste Fassung von B21 und B26 | Dornwildnis |
| 2 | **Kampagne I vollständig** (I.2 bis I.6). | Zauber als Ziel (B07), Mitnahme von Einheiten in die nächste Mission, Holzziel mit Zeitlimit (B04), Wellen als Missionsteil (B03), Kampagnenfortschritt und „weiter“ (B22), Schonziele (B08), Totem als Haltepunkt (B06), Sammelbalken für den weiten Sprung (B30), Spielstand | Spanwelt, Steinhain, Kahle Höhe |
| 3 | **Kampagne II.** | Totemdienst als Ziel mit neutralen Totems (B06), Bekehrungen zählen (B09), neutraler Stamm (B11), Gegnerin mit Skript statt Skirmish-KI (B10), Zauber als Ziel (B07), Geländeziele (B17) | Perlgrund, Totemgrund, Himmelsspiegel |
| 4 | **Kampagne III.** | Gaben der Drachenmaid (B27), Lava nach Zeitplan (B18), Eskorte mit Mindestzahl (B02) | Glutpfad, Schlackenweg |
| 5 | **Kampagne IV.** | Gaben der Feenkönigin (B27), zwei Figuren mit verschiedenen Regeln, Dialog im Spiel (B24) | Mondschale, Spiegelmoor |
| 6 | **Kampagne V.** | Göttin als herrenlose Golemin (B14), Weltbruch als Skript (B20), Konvoi (B16), abrufbare Hilfe (B31) | Kliffgang |
| 7 | **Kampagne VI.** | Opferziel in der Ritualkammer (B25), Golemin führen und übergeben (B15), das Dunkle am Himmel, Freischaltung der Goleminnen, Abspann | Stummwelt, Weltennabel |

Stufe 1 und 2 beweisen das System an der Kampagne, die am wenigsten Neues braucht: Die Wölfin
ist spielbar, ihre Gaben sind gebaut, und zwei ihrer sechs Missionen laufen auf vorhandenen
Karten. Kampagne III und IV hängen an den Gaben zweier Schamaninnen, die es noch nicht gibt;
deshalb liegen sie hinter II, obwohl die Geschichte II und III gleichzeitig erzählt.

### Wie oft jeder Baustein gebraucht wird

| Baustein | Missionen | Erstmals in |
|---|---|---|
| B07 Zauber als Ziel | 9 | I.2 |
| B03 Überleben, Wellen | 7 | I.6 |
| B06 Totemdienst als Ziel | 8 | II.2 |
| B01 Zielzone | 7 | I.1 |
| B02 Eskorte | 7 | III.4 |
| B10 Gegnerin mit Skript | 7 | II.3 |
| B26 Skriptereignisse | 7 | I.2 |
| B05 feste Truppe | 6 | I.1 |
| B14 Göttin | 6 | V.2 |
| B17 Terrain-Rätsel | 6 | II.4 |
| B25 Mengen- und Ausbauziele | 6 | I.5 |
| B11 neutraler Stamm | 3 | II.2 |
| B31 abrufbare Hilfe | 4 | V.4 |
| B32 Entdeckung und Alarm | 5 | I.1 |
| B08 Schützen, Schonen | 2 | II.4 |
| B04 Holzziel | 2 | offen (bis 2026-12-23 I.3, Vorschlag I.5) |
| B09 Bekehrungen | 2 | II.1 |
| B18 Lava nach Zeitplan | 2 | III.2 |
| B20 Weltbruch | 2 | V.2 |
| B30 weiter Sprung | 2 | I.6 |
| B15, B16, B24 | je 1 | VI.5, V.3, IV.3 |
| B12, B13, B19 | 0 | – |

B21 (Sperren), B22 (Fortschritt) und B23 (Briefing) braucht jede Mission, B27 (Gaben) jede
Mission der Kampagnen III und IV, B29 (neue Welt) zwölf Missionen.

## Was noch nicht geprüft ist

Die Missionen I.1 bis I.5 hat der Nutzer am 2026-12-26 vorerst abgenommen: Sie funktionieren, vor allem die Texte ändern sich noch (I.6 schon am 2026-12-25). Die
Bot-Zahlen unten beschreiben den Stand davor.

- Die Missionen sind Umrisse. Zahlen (Holz, Minuten, Kopfzahlen) sind aus den Spielwerten
  abgeleitet, aber nicht gespielt.
- Schleichen (I.1, IV.3) stützt sich nur auf die Aggro-Radien der Einheiten. In I.1 trägt das
  im Probelauf eines Bots zusammen mit dem Nebel des Krieges; von Hand gespielt ist es nicht.
- Eine Göttin, die man nur aufhalten darf, steht und fällt mit der Wegfindung großer Goleminnen
  in Schluchten und auf Rampen (V.2, V.3, VI.3). Auch das ist ungeprüft.
- Der Aufwand je Baustein (S, M, L) ist eine Einschätzung aus dem Code, nichts ist ausprobiert.
- Die Dornwildnis ist gebaut (Generator, Aussehen, benannte Orte, Test). Der Aufwand „M je
  Welt“ hat sich dabei bestätigt; am meisten Zeit kostet, Engstellen wirklich dicht zu bekommen.
- Mission I.1 ist von einem Bot durchgespielt (fünf von sieben Läufen gewonnen, 5 bis 7,5
  Minuten), nicht von Hand. Schwierigkeit, Texte und Kamerafahrten brauchen dein Urteil.
- Mission I.2 ist ebenso nur von einem Bot durchgespielt (acht von acht Läufen gewonnen, 10 bis 25
  Minuten, 7 bis 18 Gerettete) und in Bildern angesehen.
- Mission I.3 ebenso (dreizehn von dreizehn Läufen gewonnen, 5½ bis 8 Minuten) und in Bildern angesehen.
- Mission I.4 ebenso (Zahlen in `08_mission_1_4_hintertuer.md`) und in Bildern angesehen.

## Für später vorgemerkt

- Zwischensequenzen zwischen Missionen oder Kampagnen in 3D (Nutzer, 2026-12-24: „das kommt später“). Welche Figuren
  dafür mehr Skelett brauchen, steht in `tools/einheiten/LIESMICH.md`, „Später: mehr Skelett für Filmszenen“.

## Was du entscheiden müsstest

Die Annahmen stehen ausführlich in `01_welt_und_rahmen.md`, Abschnitt 8. Kurz:

1. Welche Göttin zu welcher Schamanin gehört (vorgeschlagen: Lamia und Engelsgolemin, Echse und
   Dämonengolemin, Fuchsmagierin und Genesisgolemin).
2. Ob die Feenkönigin Kampagne IV allein trägt oder sich mit der Wölfin abwechselt.
3. Ob die acht übrigen vorhandenen Karten als Welten dienen dürfen oder alle 21 Welten neu entstehen.
4. Wie das Dunkle im Finale zu sehen ist, und was die fünfte Golemin danach im Spiel wird.
5. Ob die Kampagnen streng nacheinander freigeschaltet werden oder II und III wählbar sind.

## Nächster Schritt

Kampagne I ist vorerst abgenommen; ihre Texte überarbeitet der Nutzer noch. Danach II.1 nach den Fragen in `11_mission_2_1_stimme_im_wasser.md`.
Dem Missionssystem fehlt noch der Spielstand.
