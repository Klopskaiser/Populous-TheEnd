# Faktenblatt Populous-TheEnd (Stand Code/Doku 2026-12-19)

Hinweis vorab: Eine Funktion `_setup_start_mission` gibt es nicht. Die Startmission ist `MatchConfig.Mode.START_MISSION` und wird von `Main._setup_test_chamber` aufgebaut.

## Karten (`scripts/core/map_generator.gd`)
Jede Karte ist eine runde Scheibe im All, 1 Zelle = 1 m. Alle Karten haben 4 Startplätze; Slot 0 ist der Spieler. Wasser ist für Fußeinheiten tödlich.

| Karte | Kante | Eigenheiten |
|---|---|---|
| Insel (`island`, Standard) | 144 | Rauschinsel, Wasser ringsum; Basen auf einem Kreis um die Mitte, Spieler im Süden |
| Große Insel | 288 | wie Insel, doppelte Kante |
| Plateau | 144 | kein Wasser; jede Basis auf einem 12 m hohen Plateau mit harten Klippen und einer schmalen Rampe (6 Zellen) zur Mitte |
| Seenland | 288 | runder See in der Mitte (Radius 22 % der Kante), Basen auf erhöhten Ecken |
| Flusstal | 288 | mäandernder Fluss West–Ost; drei Furten (¼, ½, ¾) sind die einzigen trockenen Übergänge. Spieler am Südufer West, Slots 2 und 3 am Nordufer, Slot 4 am Südufer Ost |
| Kontinent | 432 | Hügel, See in der Mitte, zwei unbegehbare Bergrücken mit je zwei Pässen (14 Zellen breit) trennen das südliche Spielerdrittel vom Nordbogen der Gegner |
| Inselreich | 432 | vier Spielerinseln plus kleine neutrale Mittelinsel, keine Landverbindung; Übergang per Landbrücke (2–3 Zauber), die KI brückt selbst |
| Vier Rampen | 432 | je Spieler eine 38 m hohe Plattform; lange, 24 Zellen breite Rampen zu einem kleinen Platz in der Mitte; sonst Meer, alle Kanten Klippen |
| Vulkanwelt | 288 | runder Kontinent in blutrotem Meer unter karmesinrotem Nebelhimmel; Basen auf dem Achsenkreuz, vier Seen auf den Diagonalen, flache Ascheebene in der Mitte (Radius etwa 29 Zellen); einzige Karte mit Totem-Regeln |

Jede Basis bekommt mindestens 12 große Bäume im Umkreis; wilde Bäume skalieren mit der Fläche.

## Überleben (`survival_mode.gd`, `Main._setup_survival`)
- **Aufbau:** Spielerbasis in der Kartenmitte mit Reinkarnationsplatz, Schamanin, 3 voll besetzten Hütten, 12 Braves und allen Zaubern voll geladen. Der Wellenstamm hat weder Gebäude noch Schamanin noch KI.
- **Wellen:** 20 Stück, die erste nach 30 s, dann alle 45 s ab Erscheinen der vorigen. Größe 8 + 2k + 0,14k² (Welle 20 = 96).
- **Mix:** 30 % Feuerkrieger, 10 % Prediger, Rest Krieger.
- **Richtungen:** 8 Spawnpunkte am Ufer; je Welle 2 Fronten, ab Welle 8 drei, und sie rotieren.
- **Zauber:** Jede neue Welle lädt alle Spielerzauber voll auf.
- **Untätige Gegner:** Sie jagen alle 6 s den nächsten Anhänger, sonst Gebäude.
- **Sieg:** Der letzte Gegner der letzten Welle ist tot.
- **Varianten:**
  - Endlos: kein Sieg möglich.
  - Große Insel: doppeltes Wachstum, 90 s Pause (Welle 20 = 184).
  - Golemin-Überleben: nur 2 Goleminnen mit 31,3 m, ohne Basis und Schamanin. Endlose Wellen von allen Punkten zugleich (50, dann +14 alle 45 s). Verloren, wenn beide tot sind.
- **Stellschrauben im Code:** `wave_interval`, `first_wave_delay`, `growth_mult`, `linear_first`/`linear_step`, `all_fronts`, `guardians`, `endless`.

## Startmission (Menü „Kampagne“)
Sie ist eine Testkammer auf der Standardinsel und ein statischer Schießstand ohne KI, mit Siegprüfung.
- **Blau (West):** je ein Gebäude jeder Art: Hütte (sofort Wohnpalast, voll besetzt), Kaserne, Feuertempel, Tempel, Försterei, Werkstatt, Ausbildungshalle, Luftschiffwerft, Wachturm. Dazu je ein unbemanntes Katapult, Feuerramme und Luftschiff, ein voll bemannter Bolzenwerfer, 100 Braves und die Schamanin. Jeder Zauber hat eine Ladung.
- **Rot (Ost):** dieselben Gebäude mit 4 Palast-Hütten, 3 voll besetzte Wachtürme als Front (seit 2026-12-28 die beiden äußeren verstärkt, mit Bolzenwerfer). Dahinter Schamanin, je 2 voll bemannte Katapulte, Feuerrammen und Luftschiffe, 1 Bolzenwerfer und 100 Krieger/Feuerkrieger/Prediger.
- Goleminnen stehen dort seit 2026-12-10 nicht mehr.

## Goleminnen
- **Gemeinsam:** Zählen nicht als Anhänger. Immun gegen Bekehrung, Hypnose, Panik, Wurf und Rollen. Ab Stufe 1 laufen sie durch Einheiten und trampeln. Unterhalt 8 % des Mana-Einkommens + 2 Mana/s (Genesis 5 %).
- **Golemin (800 Mana):** 800 LP, 4,7 m. Lebenszeit 180 s + 6 s je Kill, ab Stufe 6 unbegrenzt, dann auch Luftschlag (zwei Treffer zerstören ein Luftschiff). 7 Stufen über Kills; Stufe 7 (16,9 m, 62 Kills) ist Gigantin; wächst bis 80 m (912 Kills).
- **Dämonengolemin (600 Mana):** 520 LP, 5 m, keine Lebenszeit. Wächst je Kill-Schritt 3 m und heilt um das Leben des Opfers. Gigantin ab 30 m, nie gehärtet, zerfällt bei 120 m.
- **Genesisgolemin (650 Mana):** 1000 LP, 5 m. Wächst durch Braves aus den eigenen Hütten und durch gegessenes Holz bis 100 m. Fällt Bäume, bemerkt Gegner spät.
- **Gigantin:** Trampelt Gebäude und Fahrzeuge (Katapult sofort zerstört, Feuerramme −1 Leben) und läuft gerade Wege.
- **Ab 30 m:** Waten durchs Wasser, Boden einebnen, Sitzen (Taste V, nur von Hand). Hinsetzen dauert 3 s × √(Höhe/30) und sperrt sie so lange. Sitzfläche macht 4× Trampelschaden an allen Stämmen. Eigene Sitzangriffe; sitzend kein Trampeln und keine Luftschiffjagd.
- **Stehangriffe:** Tritt (Schneise), gebückt Handschlag und Trommeln (Fläche), Sprung.
- **Schwächen:**
  - Blitz trifft doppelt (480).
  - Feuer macht vollen Brand (15 LP/s).
  - Katapult-Volltreffer macht 20–80 Schaden, wachsend mit der Größe. Katapulte und Deck-Feuerkrieger reichen je 10 m Golemhöhe 2 m weiter.
  - Unter 30 m ertrinken sie durch Absenken (Boden 0,8 m unter Wasser).
  - Die normale Golemin stirbt an ihrer Lebenszeit, die Dämonin an ihrer Größe.
- **Gehärtet** (Golemin bei 80 m, Genesis bei 100 m): Blitz einfach, Feuer 5 LP/s, Katapult höchstens 40.
- **KI (`ai_golems.gd`):**
  - Sie hat alle drei Zauber und höchstens 3 Goleminnen.
  - Sie beschwört vor einem Feindgebäude, ab 6 Feinden oder gegen eine feindliche Golemin; nie eine schwächere als die gegnerische.
  - Reihenfolge daheim Genesis → Dämon → Golem, draußen Dämon → Golem → Genesis.
  - Rückzug unter 30 % Leben, bis 80 % erreicht sind.
  - Sie setzt sich ab 8 Feinden in Reichweite.
  - Gegen Goleminnen nutzt sie Blitz, sonst Feuerregen. Ab einer feindlichen Golemin mit 800 LP im eigenen Gebiet lädt sie zuerst nur Blitz.
- **KI-Wesen (`ai_personality.gd`):** aggressiv (frühe kleine Wellen), Ökonom (erst Wirtschaft, große erste Welle), defensiv (mehr Wachtürme, früher Fahrzeuge).

## Weltbruch (`world_break.gd`)
Er ist bisher nur über den Golem-Overdrive erreichbar, eine Gabe der Fuchsmagierin für die normale Golemin.
1. Ab 2000 Kills wächst sie alle 250 Kills um 8 % weiter (insgesamt 10 250 Kills bis 1 km). Ab 150 m trifft sie auch eigene Einheiten und Gebäude.
2. Bei 1 km fährt die Kamera hinaus und die Golemin explodiert ohne Schaden.
3. 3 s später sinkt ein gezackter Riss quer durch die Scheibenmitte in 4 s auf den Meeresgrund (12 m Kern, 8 m Randzone je Seite). Gebäude darauf bersten, Einheiten ertrinken.
4. 2 s danach endet die Partie mit „Unentschieden“ und dem Text „die Welt ist zerbrochen“.

## Totem (nur Vulkanwelt; `totem_world.gd`, `totem.gd`)
- Jeder Stamm hat ein unzerstörbares Totem am Rand der Ascheebene.
- Ein hineingeschickter Brave ist verloren (3:50 darin, die nächsten stehen an). Das Opfer zählt beim Eintritt, kostet kein Mana und gibt 4 min Ruhe; so viel Ruhe gibt es auch zum Start.
- Ohne Opfer beginnt Unruhe: nach 15 s, dann alle 40 s ein bleibender Vulkan um die eigene Siedlung. Der Ring schrumpft in 5 min von 52 m auf 8 m; nie näher als 13 m am Totem.
- Die Mitte bricht unabhängig davon alle 70–110 s aus und wird danach wieder eingeebnet. Lavabomben können die Wartenden treffen.
- Die KI opfert selbst, 60 s vor Ablauf.
- Die Anzeige warnt in den letzten 60 s.

## Fahrzeuge
- **Luftschiff:** Fliegt mit 5 m/s geradeaus über Wasser und Berge und trägt bis 6 Passagiere jeder Art, auch die Schamanin (keine Goleminnen). Nur im Stand kämpfen Feuerkrieger, Prediger und Schamanin vom Deck mit Reichweitenbonus. 2 Hüllentreffer (Feuerball-Zauber, Katapult, Golemschlag) zerstören es, Blitz und Tornado sofort; beim Absturz nehmen die Passagiere Schaden.
- **Feuerramme:** Langsamer Flammenwerfer (3 m/s, Besatzung 1–4, 5 m Reichweite). Setzt Einheiten, Gebäude und Bäume in Brand, auch eigene. 3 Leben gegen Feuer, mit Besatzung regenerierend; beim letzten explodiert sie.
- **Allgemein:** Ein leeres Fahrzeug kann jeder Stamm übernehmen.

## Hüttenstufen (`hut.gd`)
Hütte → Große Hütte → Langhaus → Wohnhaus → Wohnpalast. Plätze 10/18/26/34/45, Besatzung 2/3/4/5/6. Die Hütte baut sich nach Timer selbst aus; die Besatzung holt das Holz. Sie produziert nur mit Besatzung.

## Siegbedingungen
- Ein Stamm ist besiegt, wenn er keine lebende Einheit mehr hat. Fahrzeuge und Goleminnen zählen nicht; Gebäude retten ihn nicht.
- Der Reinkarnationsplatz ist unverwundbar und kein Ziel. Er versinkt, sobald außer der Schamanin kein Anhänger mehr lebt; danach gibt es keinen Respawn (sonst nach 20 s).
- Beim Ausscheiden werden alle Gebäude und Fahrzeuge des Stamms zerstört; das ist irreversibel.
- Sieg hat der letzte verbliebene Stamm.
- `GameState.set_defeat_exempt()` nimmt einen Stamm von der Prüfung aus (Wellenstamm, Guardians).
- Unentschieden gibt es nur per Weltbruch (`declare_draw`).
- Sandkästen (Debugschlacht, Fahrzeugszenarien) laufen ohne Siegprüfung.

## Lore und Namen
- Es gibt keine Lore, keine Stammes- oder Ortsnamen und keinen Welttext.
- Das Handbuch (`scripts/ui/handbook.gd`) ist rein mechanisch. Einziger Weltsatz: „Die Welt ist eine runde Scheibe im All; dahinter ist Leere.“
- Vorhandene Texte: „Das Totem ist besänftigt.“ und „Das Totem zürnt! Vulkane brechen aus.“
- Sichtbare Namen der Goleminnen: Golemin, Dämonengolemin, Genesisgolemin.
- Schamaninnen:
  - Werwölfin: Nahkampf, Krieger und Försterei doppelt so schnell.
  - Harpie: Werkstatt und Werft doppelt so schnell, Holzgabe, fliegt über Klippen, kein Fallschaden.
  - Fuchsmagierin: +1,5 Mana/s, Respawn nach 10 s, Overdrive.
  - Lamia: Tempel und Feuertempel doppelt so schnell, Heilung, Bekehrschutz, schwimmt.
  - Drachenmaid und Feenkönigin: Sprites vorhanden, nicht wählbar, ohne Gaben.
- Konzept für die beiden, nicht umgesetzt (`plans/10n_shaman_kinds.md`, Nachtrag 2026-12-16):
  - Drachenmaid: Flammenstoß statt Nahkampf, feuerimmun, Hüttenausbau 1 Holz billiger.
  - Feenkönigin: mehr Zauberreichweite, Bautempo +50 %.

## Stämme
- Höchstens 4 Stämme (Spieler + 1–3 KI, `MatchConfig.MAX_AI`).
- Farben und Namen: Blau (Spieler), Rot, Gelb, Grün (`Unit.TRIBE_COLORS`, `TribeStats.TRIBE_NAMES`).
- Höchstens 1000 Einheiten je Stamm.
- Alle Stämme haben denselben Zaubersatz. Im Skirmish starten sie ohne Ladungen, in den anderen Modi mit einer je Zauber.