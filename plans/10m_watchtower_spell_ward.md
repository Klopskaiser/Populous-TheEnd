# 10m – Wachturm: Zauberbann (Plan, 2026-12-07)

> Architektur-Entscheidungen und Verifikations-Befehle: siehe [00_overview.md](00_overview.md).
> Vorgänger: [07h_watchtower.md](07h_watchtower.md) (Besatzung, +3 m Reichweite).

## Ziel (Nutzervorgabe 2026-12-07)

Ein **bemannter** Wachturm (egal welche Besatzung: Krieger, Feuerkrieger, Prediger, Schamanin)
legt einen **Zauberbann** um sich: **gegnerische** Schamaninnen können in diesem Kreis
nicht zaubern. Radius = Reichweite eines Feuerkriegers auf dem Turm
(`FIREWARRIOR_FIRE_RANGE 9 + WATCHTOWER_RANGE_BONUS 3 = 12 m`).

- Ein Zauberbefehl, dessen Ziel im Bann liegt, wird **verweigert**: kein Mana, keine Ladung weg.
- Der Spieler **sieht beim Zielen**, ob der Zauber an der Stelle möglich ist.
- Wird der Turm fertig und bemannt, **während die Schamanin zum Zielpunkt unterwegs ist**, bricht der
  Zauber ab, ohne dass eine Ladung verbraucht wird.
- Sobald keine Besatzung mehr im Turm ist, darf wieder gezaubert werden.
- Die **KI** kennt den Bann: sie befiehlt keine Zauber hinein und sucht sich Ziele außerhalb.

## Festlegungen (vom Nutzer bestätigt 2026-12-07: „bei Flächenzaubern zählt nur der Mittelpunkt“)

| # | Frage | Vorschlag | Alternative |
|---|---|---|---|
| E1 | Was zählt als „Zaubern im Bann“? | Der **Zielpunkt** (bzw. die Live-Position eines verfolgten Ziels) liegt im Kreis. Wo die Schamanin steht, ist egal. | Zusätzlich verweigern, wenn die Schamanin selbst im Bann steht. |
| E2 | Flächenzauber, deren Wirkradius von außen in den Bann reicht (Erdbeben 8 m, Vulkan, Feuerregen …) | **Erlaubt** — nur der Zielpunkt zählt. Einfach, gut lesbar, gleiche Regel für Spieler und KI. | Wirkfläche muss ganz außerhalb liegen (stärker, schwerer anzuzeigen, mehr KI-Arbeit). |
| E3 | Schwere Zauber mit verzögertem Effekt (`Spell.DelayedEffect`, 0,5–1 s): Turm wird zwischen Abgabe und Einschlag bemannt | Der Effekt **tritt ein**. Die Ladung ist mit der Abgabe verbraucht (bestehende Regel „Ladung mit dem Wind-up verbraucht“). Geprüft wird bis einschließlich Abgabe. | Effekt verfällt, Ladung wird zurückerstattet. |
| E4 | Wandernde Effekte (Tornado, Schwarm, Lava, Feuerball-Flug) | Laufen in den Bann hinein weiter — der Bann verhindert das **Zaubern**, nicht bestehende Effekte. | — |
| E5 | Welche Zauber? | **Alle 16**, auch Golem-Beschwörungen, Landbrücke und Baumwachstum. | Nur schädliche Zauber. |

**Weitere Auslegungen**

- **„Bemannt“** = `is_usable()` und `crew_count() > 0`. Ein unfertiger Turm hat keine Besatzung, und ein beschädigter Turm (Stufe ≥ 1) wirft
  seine Besatzung schon heute aus — der Bann fällt damit automatisch weg.
- **Gegnerisch** = jeder Turm eines **anderen** Stammes (bei 3 KIs bannt jeder jeden). Eigene Türme bannen nie.
- **Gemessen** wird flach (x/z) von `Watchtower.center_world()` zum Zielpunkt; Grenze inklusive (`≤ 12 m`).
  Der Feuerkrieger misst vom Plattformplatz (±0,45 m) zum Trefferrand. Diese Abweichung ist gewollt: Die Anzeige
  bleibt ein glatter Kreis um den Turm.
- **Folge:** Ein bemannter Turm ist selbst kein Zauberziel. Gegenmittel sind das **Katapult** (16 m, schießt über
  den Bann hinweg), der **Sturmangriff** (wirft die Besatzung raus, damit fällt der Bann) und Flächenzauber
  von außen (E2). Das ist beabsichtigt und wird in Spec und Handbuch so beschrieben.
- Kein Spielstand-Feld nötig: Der Bann ergibt sich aus Turm und Besatzung.

## Umsetzung

### Schritt 1 — Datenebene: Bann-Abfrage

- `balance.gd`, Abschnitt Wachturm:
  `const WATCHTOWER_SPELL_WARD_RADIUS: float = FIREWARRIOR_FIRE_RANGE + WATCHTOWER_RANGE_BONUS`
  (abgeleitet, wandert beim Balancing mit).
- `watchtower.gd`: `func wards_spells() -> bool` (`is_usable() and crew_count() > 0`) und
  `func spell_ward_covers(point: Vector3) -> bool`.
- `building_manager.gd`: kleines Register `watchtowers: Array` (in `register()` eintragen, in
  `_on_building_destroyed()` austragen), dazu
  `func spell_ward_at(caster_tribe_id: int, point: Vector3) -> Watchtower` — liefert den ersten
  bannenden Gegnerturm oder `null`. Es läuft nur über die Türme, das kostet wenig, auch wenn die KI viele
  Zielkandidaten durchprobiert.
- `tribe_commands.gd`: `func spell_ward_at(tribe: Tribe, point: Vector3) -> Watchtower` als
  öffentliche Fassade für UI und KI.

### Schritt 2 — Befehl verweigern und laufenden Cast abbrechen

- `TribeCommands.cast_spell()`: Nach der Leere-Prüfung kommt die Bann-Prüfung (bei einem gesperrten Ziel die
  Live-Position). Im Bann → `false`, wie bei jeder anderen frühen Rückgabe: Ladung und Fortschritt
  (`charges`, `charge_mana`) bleiben unberührt, und die Schamanin wird **nicht** unterbrochen. Damit sind auch
  Zauber aus dem eigenen Wachturm und vom Luftschiffdeck abgedeckt (beide laufen über diesen Weg).
- `Shaman._tick_cast()`: **Jeden Tick** prüfen, ob `pending_target` im Bann liegt, während sie läuft **und**
  während des Wind-ups (vor der Abgabe ist noch keine Ladung weg). Trifft das zu: `_cancel_cast()`, Zustand
  IDLE, neues Signal `Events.spell_warded(tribe_id, spell_id, tower)`. Die Ladung bleibt, weil
  `consume_charge()` erst bei der Abgabe läuft. Der Bann zählt auch gegen `cast_locked()`, nicht nur Tod und
  Tornado brechen also ab (Ausnahme dokumentieren). Die Prüfung braucht `ctx.building_manager`, das in
  `pending_ctx` schon vorhanden ist.
- Ein verfolgtes Ziel (Gerät oder Golem unter dem Cursor), das in den Bann fährt, bricht über dieselbe Prüfung
  ab, denn `pending_target` wird jeden Tick auf die Live-Position gesetzt.

### Schritt 3 — Anzeige beim Zielen (`spell_targeting.gd`)

- Solange ein Zauber scharf ist: **rote Kreise** (`TerrainRing.add_band`, plus eine schwache Füllung über
  `add_band_triangles`) um jeden bannenden Gegnerturm, jedes Frame wie der Reichweitenring. Die
  Liste kommt aus `TribeCommands`.
- Cursor im Bann: Zielring und Wirkflächenringe werden **rot** statt gold, daneben das Label
  **„Wachturm bannt Zauber“** (Stil wie `CursorCountLabel`, eigenes kleines Label in SpellTargeting).
- Linksklick in den Bann: `cast_spell` lehnt ab, der Zielmodus **bleibt scharf** (wie heute bei
  Fehlschlag), der Bannkreis dieses Turms blinkt kurz.
- Die Zustandslogik als statische, headless testbare Funktion
  (`static func ward_state(commands, tribe, point) -> Dictionary`), die Darstellung bleibt dünn.
- Abbruch unterwegs (`Events.spell_warded` des Spielerstamms): kurzes rotes Blinken des Bannkreises am Turm.
  Ein eigener Ablehnungston ist optional — es gibt noch keinen Sound-Slot dafür. Ein neuer Slot
  `spell_warded` in `audio_slots.gd` bleibt ohne Datei stumm (Eintrag in `assets/README.md`).
- Text im Baumenü und im Handbuch (`handbook.gd`) beim Wachturm: „Besetzt: gegnerische Schamaninnen können im
  Umkreis von 12 m nicht zaubern.“

### Schritt 4 — KI (`ai_controller.gd`)

1. **Ein Trichter:** `_cast()` fragt vor `commands.cast_spell` den Bann ab und zählt Treffer in
   `dbg_ward_skips` (Messinstrument wie `dbg_spell_skips`). `cast_spell` würde ohnehin ablehnen, aber so
   bleibt es sichtbar.
2. **Ziele außerhalb wählen:** In `_cast_spells()` werden Gegner im Bann gleich bei der Zusammenstellung von
   `enemies` aussortiert. Dadurch rechnen Cluster, Hypnose-Quadrat, Tornado-Klumpen usw. nur mit erreichbaren
   Zielen. `_nearest_enemy_building()` überspringt Gebäude, deren Mittelpunkt im Bann liegt.
3. **Berechnete Punkte absichern:** `_spell_worth()` gibt für einen Punkt im Bann `false` zurück. Das deckt
   Schwerpunkte, Landbrücken- und Ebene-Punkte und den Beschwörungspunkt (`_summon_golem`: Schamanin + 3 m)
   ab, und die Heuristik fällt einfach zur nächsten Option durch.
4. **Keine Befehlsschleife:** Ein unterwegs abgebrochener Cast (Schritt 2) setzt die Schamanin auf IDLE.
   Im nächsten Tick ist das Ziel schon aussortiert, die KI befiehlt es also nicht jeden Tick neu. Diese
   Schleife gab es 2026-11-22 schon einmal: hunderte Blitzbefehle auf unerreichbare Ziele.
5. **Taktik (optional, eigener Teilschritt, nach Rückmeldung):** Liegt das gewünschte Dorfziel im Bann, nimmt
   die Angriffswelle zuerst den bannenden Turm (Sturm wirft die Besatzung raus) oder lässt das Katapult
   ihn beschießen. Eigene Türme bemannt die KI heute schon (`_man_watchtowers`). Ohne diesen Teilschritt
   „weiß“ die KI vom Bann, nutzt ihn aber nicht gezielt.

### Schritt 5 — Tests (`tests/test_watchtower.gd`, Abschnitt „Zauberbann“)

- **Bann aktiv** nur bei usable und mindestens 1 Besatzung. Kein Bann: unbemannt, Baustelle, beschädigt
  (Besatzung ausgeworfen). Jeder Besatzungstyp (Krieger, Feuerkrieger, Prediger, Schamanin) bannt.
- **Grenze:** Ziel bei `12 − ε` verweigert, bei `12 + ε` erlaubt. Eigener Turm bannt nie. Ein Turm eines
  dritten Stammes bannt.
- **Verweigerung:** `cast_spell` liefert `false`, `charges` und `charge_mana` bleiben gleich, die Schamanin
  bleibt in ihrem Zustand.
- **Abbruch unterwegs:** Cast befohlen → Turm wird bemannt (`admit_crew`) → Abbruch, IDLE, Ladung gleich,
  `spell_warded` gesendet. Dasselbe im Wind-up.
- **Freigabe:** Besatzung steigt aus (`eject_crew`) → derselbe Cast gelingt.
- **Verfolgtes Ziel** fährt in den Bann → Abbruch.
- **Aus dem Turm und vom Luftschiff** in fremden Bann → verweigert.
- **E3:** Bannen nach der Abgabe hält den verzögerten Effekt nicht auf (bzw. die gewählte Alternative).
- **KI:** Gegnerklumpen im Bann → kein Cast-Befehl darauf, über viele Ticks keine wiederholten Befehle;
  derselbe Klumpen außerhalb → Cast. `_spell_worth` liefert im Bann `false`.
- **UI-Logik** (`test_ui_logic.gd`): `ward_state` meldet gebannt bzw. frei, für einen Punkt und den Turm.

### Schritt 6 — Verifikation und Doku

- Ladecheck `--headless --quit`, Testsuite `run_tests.gd`.
- `tests/diag_ai_match.gd`: eine volle KI-Partie, `dbg_ward_skips` und Cast-Zahlen gegen einen Lauf
  ohne Bann vergleichen (die KI darf nicht verstummen).
- Spielstand-Rundlauf (`save-roundtrip`) einmal mitlaufen lassen (es gibt kein neues Feld, nur zur Sicherheit).
- **Manuell (Nutzer):** Mit scharfem Zauber auf einen bemannten Gegnerturm zielen → roter Kreis, roter
  Cursor, Label, Klick wird verweigert. Schamanin losschicken, dann den Gegnerturm bemannen lassen →
  Abbruch, Ladung bleibt. Besatzung raus → Zauber geht. KI-Partie mit bemannten Spielertürmen: Die
  KI-Schamanin zaubert nicht hinein.
- Doku: `docs/game_spec.md` §5 (Wachturm) und §6 (Magiesystem, Ausnahme bei `cast_locked`), §7 (KI);
  `docs/game_mechanics.md` (Radius); `plans/PROGRESS.md`; Eintrag „Phase 10m“ in `00_overview.md`.

## Risiken

- **Balance:** KI-Dörfer mit 2–3 bemannten Türmen (die Persönlichkeit „defensiv“ baut mehr) sind für die
  Spielerin im Kern zauberfest. Die Gegenmittel (Katapult, Sturm, Flächenzauber von außen) müssen im Spiel
  spürbar bleiben. Erst nach dem Spieltest nachsteuern (Radius, oder E2 verschärfen).
- **KI-Stärke:** Die KI-Schamanin verliert Ziele in bemannten Spielerdörfern. Ohne Taktikschritt 4.5 kann sie
  dort passiver werden. Die Partiemessung zeigt, ob das so ist.
- **Ausnahme bei `cast_locked`:** Der Bann bricht auch einen schon begonnenen Wind-up ab. Das muss in der Spec stehen,
  sonst sieht es wie ein Fehler aus.

## Definition of Done

- [x] Testsuite grün (9981/0, 2026-12-07), `--headless --quit` fehlerfrei
- [~] KI-Partie gemessen (`diag_ai_match`, 2 Läufe): keine Fehler, KI zaubert normal — aber kaum Türme in
  KI-gegen-KI-Partien, der Bann trat nicht auf; KI-Verhalten im Bann nur per Test belegt
- [ ] Manuelle Prüfung durch den Nutzer bestanden
- [x] Spec, Werteübersicht, PROGRESS.md und Übersicht nachgetragen
- [x] KI-Taktik gegen bannende Türme (Schritt 4.5, umgesetzt 2026-12-07 auf Nutzerwunsch): Welle und
  Zaubervorstoß zielen auf den bannenden Turm, Katapulte/Feuerrammen nehmen ihn ins Visier, bis zu 5
  Nahkämpfer im Umkreis von 20 m stürmen ihn (`_storm_warding_tower`, `AI_WARD_STORM_*`)
